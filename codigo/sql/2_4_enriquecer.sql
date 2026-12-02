-- Etapa: 2 · Ingeniería (paso 6) y 3 · Actualización (paso 9g)
-- Descripción: Recalcula la capa de Enriquecimiento: importes y flete prorrateado en el hecho de ventas; totales y entrega en el hecho de pedidos; compras y segmento RFM del cliente; ventas, ranking y clase ABC del producto (solo pedidos activos); jefe y antigüedad del empleado.

-- Hecho de ventas: importes de la línea.
UPDATE DWA_FACT_VENTAS
SET importe_bruto = precio_unitario * cantidad,
    importe_neto  = precio_unitario * cantidad * (1 - descuento);

-- Hecho de pedidos: totales de sus líneas y entrega (fechas leídas de la dimensión tiempo;
-- la fila 0, fecha desconocida o no enviado, tiene fecha NULL).
UPDATE DWA_FACT_PEDIDOS AS fp
SET cantidad_lineas = coalesce(t.lineas, 0),
    unidades        = coalesce(t.unidades, 0),
    importe_bruto   = coalesce(t.bruto, 0),
    importe_total   = coalesce(t.neto, 0),
    dias_entrega    = CAST(julianday(te.fecha) - julianday(tp.fecha) AS INTEGER),
    entrega_tardia  = CASE WHEN te.fecha IS NULL OR tr.fecha IS NULL THEN NULL ELSE te.fecha > tr.fecha END
FROM (SELECT p.pedido_id, count(f.producto_sk) AS lineas, sum(f.cantidad) AS unidades,
             sum(f.importe_bruto) AS bruto, sum(f.importe_neto) AS neto
      FROM DWA_FACT_PEDIDOS p LEFT JOIN DWA_FACT_VENTAS f ON f.pedido_id = p.pedido_id
      GROUP BY p.pedido_id) t,
     DWA_DIM_TIEMPO tp, DWA_DIM_TIEMPO tr, DWA_DIM_TIEMPO te
WHERE t.pedido_id = fp.pedido_id
  AND tp.fecha_sk = fp.fecha_pedido_sk AND tr.fecha_sk = fp.fecha_requerida_sk AND te.fecha_sk = fp.fecha_envio_sk;

-- Hecho de ventas: flete del pedido repartido según el importe bruto, y entrega del pedido.
UPDATE DWA_FACT_VENTAS AS f
SET flete_asignado = fp.flete * f.importe_bruto / nullif(fp.importe_bruto, 0),
    dias_entrega   = fp.dias_entrega,
    entrega_tardia = fp.entrega_tardia
FROM DWA_FACT_PEDIDOS fp
WHERE fp.pedido_id = f.pedido_id;

-- Ventas que cuentan para los indicadores: líneas de pedidos activos.
DROP VIEW IF EXISTS ventas_activas;
CREATE TEMP VIEW ventas_activas AS
SELECT f.*, t.fecha AS fecha_pedido
FROM DWA_FACT_VENTAS f
JOIN DWA_FACT_PEDIDOS p ON p.pedido_id = f.pedido_id AND p.activo
JOIN DWA_DIM_TIEMPO t ON t.fecha_sk = f.fecha_pedido_sk;

-- Cliente: pedidos con líneas, ventas y primera y última compra.
UPDATE DWA_DIM_CLIENTE AS c
SET cantidad_pedidos = coalesce(t.pedidos, 0),
    ventas_totales   = coalesce(t.ventas, 0),
    primera_compra   = t.primera,
    ultima_compra    = t.ultima
FROM (SELECT c2.cliente_sk, count(DISTINCT v.pedido_id) AS pedidos, sum(v.importe_neto) AS ventas,
             min(v.fecha_pedido) AS primera, max(v.fecha_pedido) AS ultima
      FROM DWA_DIM_CLIENTE c2 LEFT JOIN ventas_activas v ON v.cliente_sk = c2.cliente_sk
      GROUP BY c2.cliente_sk) t
WHERE t.cliente_sk = c.cliente_sk;

-- Cliente: RFM. Recencia contra la última fecha de pedido del DWA (no la de hoy: los datos
-- terminan en 1998). Quintiles entre los clientes con compras; 5 es lo mejor en los tres.
-- El quintil sale del puesto: 1 + (puesto − 1) × 5 / clientes, con el puesto de rank(); así
-- dos clientes empatados (misma cantidad de pedidos, por ejemplo) quedan en el mismo quintil.
UPDATE DWA_DIM_CLIENTE AS c
SET recencia_dias = r.recencia, rfm_r = r.r, rfm_f = r.f, rfm_m = r.m,
    segmento_rfm = CASE
        WHEN r.r IS NULL                          THEN 'Sin compras'
        WHEN r.r >= 4 AND r.f >= 4 AND r.m >= 4   THEN 'Campeón'
        WHEN r.r >= 3 AND r.f >= 4                THEN 'Leal'
        WHEN r.r >= 4 AND r.f <= 2                THEN 'Nuevo'
        WHEN r.r <= 2 AND r.f >= 3                THEN 'En riesgo'
        WHEN r.r <= 2 AND r.f <= 2                THEN 'Perdido'
        ELSE 'Ocasional' END
FROM (SELECT c2.cliente_sk, x.recencia,
             1 + (rank() OVER (ORDER BY x.recencia DESC) - 1) * 5 / count(*) OVER () AS r,
             1 + (rank() OVER (ORDER BY c2.cantidad_pedidos) - 1) * 5 / count(*) OVER () AS f,
             1 + (rank() OVER (ORDER BY c2.ventas_totales) - 1) * 5 / count(*) OVER () AS m
      FROM DWA_DIM_CLIENTE c2,
           (SELECT CAST(julianday((SELECT max(fecha_pedido) FROM ventas_activas)) - julianday(c3.ultima_compra) AS INTEGER) AS recencia,
                   c3.cliente_sk
            FROM DWA_DIM_CLIENTE c3) x
      WHERE x.cliente_sk = c2.cliente_sk AND c2.cantidad_pedidos > 0
      UNION ALL
      SELECT cliente_sk, NULL, NULL, NULL, NULL FROM DWA_DIM_CLIENTE WHERE cantidad_pedidos = 0) r
WHERE r.cliente_sk = c.cliente_sk;

-- Producto: ventas netas, ranking y clase ABC (Pareto: A hasta el 80 % acumulado, B hasta el 95 %).
UPDATE DWA_DIM_PRODUCTO AS p
SET ventas_netas = a.ventas, ranking_ventas = a.puesto, participacion_acum = a.acum,
    clase_abc = CASE WHEN a.acum <= 0.80 THEN 'A' WHEN a.acum <= 0.95 THEN 'B' ELSE 'C' END
FROM (SELECT producto_sk, ventas,
             rank() OVER (ORDER BY ventas DESC) AS puesto,
             sum(ventas) OVER (ORDER BY ventas DESC, producto_id ROWS UNBOUNDED PRECEDING) / sum(ventas) OVER () AS acum
      FROM (SELECT p2.producto_sk, p2.producto_id, coalesce(sum(v.importe_neto), 0) AS ventas
            FROM DWA_DIM_PRODUCTO p2 LEFT JOIN ventas_activas v ON v.producto_sk = p2.producto_sk
            GROUP BY p2.producto_sk, p2.producto_id)) a
WHERE a.producto_sk = p.producto_sk;

DROP VIEW ventas_activas;

-- Empleado: nombre del jefe y antigüedad al cierre de los datos (31/12/1998).
UPDATE DWA_DIM_EMPLEADO AS e
SET jefe_nombre      = j.nombre || ' ' || j.apellido
FROM DWA_DIM_EMPLEADO j
WHERE j.empleado_id = e.jefe_id;
UPDATE DWA_DIM_EMPLEADO SET antiguedad_anios = 1998 - CAST(strftime('%Y', fecha_ingreso) AS INTEGER);

INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), '2_4_enriquecer.sql', origen, destino, 'RECALCULO', n, n, 0
FROM (
              SELECT 'DWA_FACT_PEDIDOS' origen, 'DWA_FACT_VENTAS' destino, (SELECT count(*) FROM DWA_FACT_VENTAS) n
    UNION ALL SELECT 'DWA_FACT_VENTAS, DWA_DIM_TIEMPO', 'DWA_FACT_PEDIDOS', (SELECT count(*) FROM DWA_FACT_PEDIDOS)
    UNION ALL SELECT 'DWA_FACT_VENTAS', 'DWA_DIM_CLIENTE', (SELECT count(*) FROM DWA_DIM_CLIENTE)
    UNION ALL SELECT 'DWA_FACT_VENTAS', 'DWA_DIM_PRODUCTO', (SELECT count(*) FROM DWA_DIM_PRODUCTO)
    UNION ALL SELECT 'DWA_DIM_EMPLEADO', 'DWA_DIM_EMPLEADO', (SELECT count(*) FROM DWA_DIM_EMPLEADO)
);

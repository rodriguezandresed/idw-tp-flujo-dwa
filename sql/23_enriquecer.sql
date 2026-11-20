-- Etapa: 2 · Ingeniería (paso 6) y 3 · Actualización (paso 9g)
-- Descripción: Recalcula la capa de Enriquecimiento: importes, flete prorrateado y entrega en el hecho; totales del pedido; compras del cliente; jefe y antigüedad del empleado.

-- Hecho: importes y entrega.
UPDATE DWA_FACT_VENTAS f
SET importe_bruto  = f.precio_unitario * f.cantidad,
    importe_neto   = f.precio_unitario * f.cantidad * (1 - f.descuento),
    dias_entrega   = date_diff('day', pe.fecha_pedido, pe.fecha_envio),
    entrega_tardia = CASE WHEN pe.fecha_envio IS NULL OR pe.fecha_requerida IS NULL THEN NULL
                          ELSE pe.fecha_envio > pe.fecha_requerida END
FROM DWA_DIM_PEDIDO pe
WHERE pe.pedido_sk = f.pedido_sk;

-- Flete del pedido repartido entre sus líneas según el importe bruto.
UPDATE DWA_FACT_VENTAS f
SET flete_asignado = pe.flete * f.importe_bruto / nullif(t.bruto, 0)
FROM DWA_DIM_PEDIDO pe,
     (SELECT pedido_sk, sum(importe_bruto) AS bruto FROM DWA_FACT_VENTAS GROUP BY pedido_sk) t
WHERE pe.pedido_sk = f.pedido_sk AND t.pedido_sk = f.pedido_sk;

-- Pedido: totales de sus líneas y entrega.
UPDATE DWA_DIM_PEDIDO pe
SET importe_total   = t.importe,
    cantidad_lineas = coalesce(t.lineas, 0),
    dias_entrega    = date_diff('day', pe.fecha_pedido, pe.fecha_envio),
    entrega_tardia  = CASE WHEN pe.fecha_envio IS NULL OR pe.fecha_requerida IS NULL THEN NULL
                           ELSE pe.fecha_envio > pe.fecha_requerida END
FROM (SELECT p.pedido_sk, sum(f.importe_neto) AS importe, count(f.producto_sk) AS lineas
      FROM DWA_DIM_PEDIDO p LEFT JOIN DWA_FACT_VENTAS f ON f.pedido_sk = p.pedido_sk
      GROUP BY p.pedido_sk) t
WHERE t.pedido_sk = pe.pedido_sk;

-- Cliente: pedidos con líneas, ventas y primera y última compra.
UPDATE DWA_DIM_CLIENTE c
SET cantidad_pedidos = coalesce(t.pedidos, 0),
    ventas_totales   = coalesce(t.ventas, 0),
    primera_compra   = t.primera,
    ultima_compra    = t.ultima
FROM (SELECT c2.cliente_sk,
             count(DISTINCT f.pedido_sk) AS pedidos, sum(f.importe_neto) AS ventas,
             min(pe.fecha_pedido) AS primera, max(pe.fecha_pedido) AS ultima
      FROM DWA_DIM_CLIENTE c2
      LEFT JOIN DWA_FACT_VENTAS f ON f.cliente_sk = c2.cliente_sk
      LEFT JOIN DWA_DIM_PEDIDO pe ON pe.pedido_sk = f.pedido_sk
      GROUP BY c2.cliente_sk) t
WHERE t.cliente_sk = c.cliente_sk;

-- Empleado: nombre del jefe y antigüedad al cierre de los datos (31/12/1998).
UPDATE DWA_DIM_EMPLEADO e
SET jefe_nombre      = j.nombre || ' ' || j.apellido
FROM DWA_DIM_EMPLEADO j
WHERE j.empleado_id = e.jefe_id;
UPDATE DWA_DIM_EMPLEADO SET antiguedad_anios = date_diff('year', fecha_ingreso, DATE '1998-12-31');

INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), '23_enriquecer.sql', origen, destino, 'RECALCULO', n, n, 0
FROM (
              SELECT 'DWA_DIM_PEDIDO' origen, 'DWA_FACT_VENTAS' destino, (SELECT count(*) FROM DWA_FACT_VENTAS) n
    UNION ALL SELECT 'DWA_FACT_VENTAS', 'DWA_DIM_PEDIDO', (SELECT count(*) FROM DWA_DIM_PEDIDO)
    UNION ALL SELECT 'DWA_FACT_VENTAS', 'DWA_DIM_CLIENTE', (SELECT count(*) FROM DWA_DIM_CLIENTE)
    UNION ALL SELECT 'DWA_DIM_EMPLEADO', 'DWA_DIM_EMPLEADO', (SELECT count(*) FROM DWA_DIM_EMPLEADO)
);

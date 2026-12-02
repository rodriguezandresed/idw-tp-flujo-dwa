-- Etapa: 3 · Actualización (paso 11)
-- Descripción: Agrega el score a DWA_DIM_CLIENTE desde TMP_CUSTOMERS_SCORE; los clientes sin score quedan NULL (faltante real).

ALTER TABLE DWA_DIM_CLIENTE ADD COLUMN score INTEGER;

-- Un cambio de score sobre un valor ya cargado es una modificación: va a la Memoria.
INSERT INTO DWM_HISTORIA (entidad, clave, campo, valor_anterior, valor_nuevo, ingesta)
SELECT 'DWA_DIM_CLIENTE', c.cliente_id, 'score', CAST(c.score AS VARCHAR), CAST(s.score AS VARCHAR),
       (SELECT ingesta FROM DQM_CONTEXTO)
FROM DWA_DIM_CLIENTE c JOIN TMP_CUSTOMERS_SCORE s ON s.customerID = c.cliente_id
WHERE c.score IS NOT NULL AND c.score IS NOT s.score AND 'customers_score' IN (SELECT tabla FROM V_INTEGRA);

UPDATE DWA_DIM_CLIENTE AS c
SET score = s.score, ingesta_modif = (SELECT ingesta FROM DQM_CONTEXTO)
FROM TMP_CUSTOMERS_SCORE s
WHERE s.customerID = c.cliente_id AND c.score IS NOT s.score AND 'customers_score' IN (SELECT tabla FROM V_INTEGRA);

INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), '3_5_vincular_score.sql', 'TMP_CUSTOMERS_SCORE', 'DWA_DIM_CLIENTE', 'MODIFICACION',
       (SELECT count(*) FROM TMP_CUSTOMERS_SCORE),
       (SELECT count(*) FROM DWA_DIM_CLIENTE WHERE score IS NOT NULL),
       (SELECT count(*) FROM TMP_CUSTOMERS_SCORE WHERE customerID NOT IN (SELECT cliente_id FROM DWA_DIM_CLIENTE));

-- Control de cobertura: clientes del DWA sin score.
INSERT INTO DQM_CONTROLES (ingesta, proposito, tabla, campo, tipo_control, regla, evaluadas, errores, pct_error)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), 'informativo', 'DWA_DIM_CLIENTE', 'score', 'COMPARACION',
       'clientes sin score (faltante)', count(*), count(*) FILTER (WHERE score IS NULL),
       round(100.0 * count(*) FILTER (WHERE score IS NULL) / count(*), 2)
FROM DWA_DIM_CLIENTE;

-- Componentes que dependen de las columnas de DWA_DIM_CLIENTE: se redefinen con el score.
DROP VIEW IF EXISTS V_FILAS_DIM;
CREATE VIEW V_FILAS_DIM AS
SELECT 'DWA_DIM_PAIS' AS entidad, d.pais AS clave, d.ingesta_alta, d.ingesta_modif, 1 AS activo,
       json_object(
        'pais_sk', d.pais_sk, 'pais', d.pais, 'ingesta_alta', d.ingesta_alta, 'ingesta_modif', d.ingesta_modif,
        'nombre_world', d.nombre_world, 'abreviatura', d.abreviatura, 'capital', d.capital, 'moneda', d.moneda,
        'poblacion', d.poblacion, 'superficie_km2', d.superficie_km2, 'densidad', d.densidad, 'pbi', d.pbi,
        'pbi_per_capita', d.pbi_per_capita, 'tasa_desempleo', d.tasa_desempleo, 'esperanza_vida', d.esperanza_vida, 'latitud', d.latitud,
        'longitud', d.longitud) AS fila
FROM DWA_DIM_PAIS d
UNION ALL SELECT 'DWA_DIM_TRANSPORTISTA' AS entidad, CAST(d.transportista_id AS VARCHAR) AS clave, d.ingesta_alta, d.ingesta_modif, d.activo AS activo,
       json_object(
        'transportista_sk', d.transportista_sk, 'transportista_id', d.transportista_id, 'nombre', d.nombre, 'telefono', d.telefono,
        'activo', d.activo, 'ingesta_alta', d.ingesta_alta, 'ingesta_modif', d.ingesta_modif) AS fila
FROM DWA_DIM_TRANSPORTISTA d
UNION ALL SELECT 'DWA_DIM_EMPLEADO' AS entidad, CAST(d.empleado_id AS VARCHAR) AS clave, d.ingesta_alta, d.ingesta_modif, d.activo AS activo,
       json_object(
        'empleado_sk', d.empleado_sk, 'empleado_id', d.empleado_id, 'apellido', d.apellido, 'nombre', d.nombre,
        'cargo', d.cargo, 'fecha_nacimiento', d.fecha_nacimiento, 'fecha_ingreso', d.fecha_ingreso, 'ciudad', d.ciudad,
        'pais', d.pais, 'jefe_id', d.jefe_id, 'jefe_nombre', d.jefe_nombre, 'antiguedad_anios', d.antiguedad_anios,
        'activo', d.activo, 'ingesta_alta', d.ingesta_alta, 'ingesta_modif', d.ingesta_modif) AS fila
FROM DWA_DIM_EMPLEADO d
UNION ALL SELECT 'DWA_DIM_PRODUCTO' AS entidad, CAST(d.producto_id AS VARCHAR) AS clave, d.ingesta_alta, d.ingesta_modif, d.activo AS activo,
       json_object(
        'producto_sk', d.producto_sk, 'producto_id', d.producto_id, 'nombre', d.nombre, 'categoria_id', d.categoria_id,
        'categoria', d.categoria, 'proveedor_id', d.proveedor_id, 'proveedor', d.proveedor, 'pais_proveedor', d.pais_proveedor,
        'cantidad_por_unidad', d.cantidad_por_unidad, 'precio_lista', d.precio_lista, 'discontinuado', d.discontinuado, 'ventas_netas', d.ventas_netas,
        'ranking_ventas', d.ranking_ventas, 'participacion_acum', d.participacion_acum, 'clase_abc', d.clase_abc, 'activo', d.activo,
        'ingesta_alta', d.ingesta_alta, 'ingesta_modif', d.ingesta_modif) AS fila
FROM DWA_DIM_PRODUCTO d
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS entidad, d.cliente_id AS clave, d.ingesta_alta, d.ingesta_modif, d.activo AS activo,
       json_object(
        'cliente_sk', d.cliente_sk, 'cliente_id', d.cliente_id, 'empresa', d.empresa, 'contacto', d.contacto,
        'cargo_contacto', d.cargo_contacto, 'direccion', d.direccion, 'ciudad', d.ciudad, 'region', d.region,
        'codigo_postal', d.codigo_postal, 'pais', d.pais, 'pais_sk', d.pais_sk, 'telefono', d.telefono,
        'cantidad_pedidos', d.cantidad_pedidos, 'ventas_totales', d.ventas_totales, 'primera_compra', d.primera_compra, 'ultima_compra', d.ultima_compra,
        'recencia_dias', d.recencia_dias, 'rfm_r', d.rfm_r, 'rfm_f', d.rfm_f, 'rfm_m', d.rfm_m,
        'segmento_rfm', d.segmento_rfm, 'activo', d.activo, 'ingesta_alta', d.ingesta_alta, 'ingesta_modif', d.ingesta_modif,
        'score', d.score) AS fila
FROM DWA_DIM_CLIENTE d
UNION ALL SELECT 'DWA_DIM_DESTINO' AS entidad, CAST(d.destino_sk AS VARCHAR) AS clave, d.ingesta_alta, d.ingesta_modif, 1 AS activo,
       json_object(
        'destino_sk', d.destino_sk, 'nombre_envio', d.nombre_envio, 'direccion_envio', d.direccion_envio, 'ciudad_envio', d.ciudad_envio,
        'region_envio', d.region_envio, 'codigo_postal_envio', d.codigo_postal_envio, 'pais_envio', d.pais_envio, 'pais_sk', d.pais_sk,
        'ingesta_alta', d.ingesta_alta, 'ingesta_modif', d.ingesta_modif) AS fila
FROM DWA_DIM_DESTINO d
UNION ALL SELECT 'DWA_FACT_PEDIDOS' AS entidad, CAST(d.pedido_id AS VARCHAR) AS clave, d.ingesta_alta, d.ingesta_modif, d.activo AS activo,
       json_object(
        'pedido_id', d.pedido_id, 'cliente_sk', d.cliente_sk, 'empleado_sk', d.empleado_sk, 'transportista_sk', d.transportista_sk,
        'destino_sk', d.destino_sk, 'pais_envio_sk', d.pais_envio_sk, 'fecha_pedido_sk', d.fecha_pedido_sk, 'fecha_requerida_sk', d.fecha_requerida_sk,
        'fecha_envio_sk', d.fecha_envio_sk, 'flete', d.flete, 'cantidad_lineas', d.cantidad_lineas, 'unidades', d.unidades,
        'importe_bruto', d.importe_bruto, 'importe_total', d.importe_total, 'dias_entrega', d.dias_entrega, 'entrega_tardia', d.entrega_tardia,
        'activo', d.activo, 'ingesta_alta', d.ingesta_alta, 'ingesta_modif', d.ingesta_modif) AS fila
FROM DWA_FACT_PEDIDOS d;

DROP VIEW IF EXISTS V_DWA_LARGO;
CREATE VIEW V_DWA_LARGO AS
SELECT 'DWA_DIM_TIEMPO' AS tabla, 'fecha_sk' AS campo, fecha_sk AS valor FROM DWA_DIM_TIEMPO
UNION ALL SELECT 'DWA_DIM_TIEMPO' AS tabla, 'fecha' AS campo, fecha AS valor FROM DWA_DIM_TIEMPO
UNION ALL SELECT 'DWA_DIM_TIEMPO' AS tabla, 'anio' AS campo, anio AS valor FROM DWA_DIM_TIEMPO
UNION ALL SELECT 'DWA_DIM_TIEMPO' AS tabla, 'trimestre' AS campo, trimestre AS valor FROM DWA_DIM_TIEMPO
UNION ALL SELECT 'DWA_DIM_TIEMPO' AS tabla, 'mes' AS campo, mes AS valor FROM DWA_DIM_TIEMPO
UNION ALL SELECT 'DWA_DIM_TIEMPO' AS tabla, 'nombre_mes' AS campo, nombre_mes AS valor FROM DWA_DIM_TIEMPO
UNION ALL SELECT 'DWA_DIM_TIEMPO' AS tabla, 'dia' AS campo, dia AS valor FROM DWA_DIM_TIEMPO
UNION ALL SELECT 'DWA_DIM_TIEMPO' AS tabla, 'dia_semana' AS campo, dia_semana AS valor FROM DWA_DIM_TIEMPO
UNION ALL SELECT 'DWA_DIM_TIEMPO' AS tabla, 'nombre_dia' AS campo, nombre_dia AS valor FROM DWA_DIM_TIEMPO
UNION ALL SELECT 'DWA_DIM_TIEMPO' AS tabla, 'fin_de_semana' AS campo, fin_de_semana AS valor FROM DWA_DIM_TIEMPO
UNION ALL SELECT 'DWA_DIM_PAIS' AS tabla, 'pais_sk' AS campo, pais_sk AS valor FROM DWA_DIM_PAIS
UNION ALL SELECT 'DWA_DIM_PAIS' AS tabla, 'pais' AS campo, pais AS valor FROM DWA_DIM_PAIS
UNION ALL SELECT 'DWA_DIM_PAIS' AS tabla, 'ingesta_alta' AS campo, ingesta_alta AS valor FROM DWA_DIM_PAIS
UNION ALL SELECT 'DWA_DIM_PAIS' AS tabla, 'ingesta_modif' AS campo, ingesta_modif AS valor FROM DWA_DIM_PAIS
UNION ALL SELECT 'DWA_DIM_PAIS' AS tabla, 'nombre_world' AS campo, nombre_world AS valor FROM DWA_DIM_PAIS
UNION ALL SELECT 'DWA_DIM_PAIS' AS tabla, 'abreviatura' AS campo, abreviatura AS valor FROM DWA_DIM_PAIS
UNION ALL SELECT 'DWA_DIM_PAIS' AS tabla, 'capital' AS campo, capital AS valor FROM DWA_DIM_PAIS
UNION ALL SELECT 'DWA_DIM_PAIS' AS tabla, 'moneda' AS campo, moneda AS valor FROM DWA_DIM_PAIS
UNION ALL SELECT 'DWA_DIM_PAIS' AS tabla, 'poblacion' AS campo, poblacion AS valor FROM DWA_DIM_PAIS
UNION ALL SELECT 'DWA_DIM_PAIS' AS tabla, 'superficie_km2' AS campo, superficie_km2 AS valor FROM DWA_DIM_PAIS
UNION ALL SELECT 'DWA_DIM_PAIS' AS tabla, 'densidad' AS campo, densidad AS valor FROM DWA_DIM_PAIS
UNION ALL SELECT 'DWA_DIM_PAIS' AS tabla, 'pbi' AS campo, pbi AS valor FROM DWA_DIM_PAIS
UNION ALL SELECT 'DWA_DIM_PAIS' AS tabla, 'pbi_per_capita' AS campo, pbi_per_capita AS valor FROM DWA_DIM_PAIS
UNION ALL SELECT 'DWA_DIM_PAIS' AS tabla, 'tasa_desempleo' AS campo, tasa_desempleo AS valor FROM DWA_DIM_PAIS
UNION ALL SELECT 'DWA_DIM_PAIS' AS tabla, 'esperanza_vida' AS campo, esperanza_vida AS valor FROM DWA_DIM_PAIS
UNION ALL SELECT 'DWA_DIM_PAIS' AS tabla, 'latitud' AS campo, latitud AS valor FROM DWA_DIM_PAIS
UNION ALL SELECT 'DWA_DIM_PAIS' AS tabla, 'longitud' AS campo, longitud AS valor FROM DWA_DIM_PAIS
UNION ALL SELECT 'DWA_DIM_TRANSPORTISTA' AS tabla, 'transportista_sk' AS campo, transportista_sk AS valor FROM DWA_DIM_TRANSPORTISTA
UNION ALL SELECT 'DWA_DIM_TRANSPORTISTA' AS tabla, 'transportista_id' AS campo, transportista_id AS valor FROM DWA_DIM_TRANSPORTISTA
UNION ALL SELECT 'DWA_DIM_TRANSPORTISTA' AS tabla, 'nombre' AS campo, nombre AS valor FROM DWA_DIM_TRANSPORTISTA
UNION ALL SELECT 'DWA_DIM_TRANSPORTISTA' AS tabla, 'telefono' AS campo, telefono AS valor FROM DWA_DIM_TRANSPORTISTA
UNION ALL SELECT 'DWA_DIM_TRANSPORTISTA' AS tabla, 'activo' AS campo, activo AS valor FROM DWA_DIM_TRANSPORTISTA
UNION ALL SELECT 'DWA_DIM_TRANSPORTISTA' AS tabla, 'ingesta_alta' AS campo, ingesta_alta AS valor FROM DWA_DIM_TRANSPORTISTA
UNION ALL SELECT 'DWA_DIM_TRANSPORTISTA' AS tabla, 'ingesta_modif' AS campo, ingesta_modif AS valor FROM DWA_DIM_TRANSPORTISTA
UNION ALL SELECT 'DWA_DIM_EMPLEADO' AS tabla, 'empleado_sk' AS campo, empleado_sk AS valor FROM DWA_DIM_EMPLEADO
UNION ALL SELECT 'DWA_DIM_EMPLEADO' AS tabla, 'empleado_id' AS campo, empleado_id AS valor FROM DWA_DIM_EMPLEADO
UNION ALL SELECT 'DWA_DIM_EMPLEADO' AS tabla, 'apellido' AS campo, apellido AS valor FROM DWA_DIM_EMPLEADO
UNION ALL SELECT 'DWA_DIM_EMPLEADO' AS tabla, 'nombre' AS campo, nombre AS valor FROM DWA_DIM_EMPLEADO
UNION ALL SELECT 'DWA_DIM_EMPLEADO' AS tabla, 'cargo' AS campo, cargo AS valor FROM DWA_DIM_EMPLEADO
UNION ALL SELECT 'DWA_DIM_EMPLEADO' AS tabla, 'fecha_nacimiento' AS campo, fecha_nacimiento AS valor FROM DWA_DIM_EMPLEADO
UNION ALL SELECT 'DWA_DIM_EMPLEADO' AS tabla, 'fecha_ingreso' AS campo, fecha_ingreso AS valor FROM DWA_DIM_EMPLEADO
UNION ALL SELECT 'DWA_DIM_EMPLEADO' AS tabla, 'ciudad' AS campo, ciudad AS valor FROM DWA_DIM_EMPLEADO
UNION ALL SELECT 'DWA_DIM_EMPLEADO' AS tabla, 'pais' AS campo, pais AS valor FROM DWA_DIM_EMPLEADO
UNION ALL SELECT 'DWA_DIM_EMPLEADO' AS tabla, 'jefe_id' AS campo, jefe_id AS valor FROM DWA_DIM_EMPLEADO
UNION ALL SELECT 'DWA_DIM_EMPLEADO' AS tabla, 'jefe_nombre' AS campo, jefe_nombre AS valor FROM DWA_DIM_EMPLEADO
UNION ALL SELECT 'DWA_DIM_EMPLEADO' AS tabla, 'antiguedad_anios' AS campo, antiguedad_anios AS valor FROM DWA_DIM_EMPLEADO
UNION ALL SELECT 'DWA_DIM_EMPLEADO' AS tabla, 'activo' AS campo, activo AS valor FROM DWA_DIM_EMPLEADO
UNION ALL SELECT 'DWA_DIM_EMPLEADO' AS tabla, 'ingesta_alta' AS campo, ingesta_alta AS valor FROM DWA_DIM_EMPLEADO
UNION ALL SELECT 'DWA_DIM_EMPLEADO' AS tabla, 'ingesta_modif' AS campo, ingesta_modif AS valor FROM DWA_DIM_EMPLEADO
UNION ALL SELECT 'DWA_DIM_PRODUCTO' AS tabla, 'producto_sk' AS campo, producto_sk AS valor FROM DWA_DIM_PRODUCTO
UNION ALL SELECT 'DWA_DIM_PRODUCTO' AS tabla, 'producto_id' AS campo, producto_id AS valor FROM DWA_DIM_PRODUCTO
UNION ALL SELECT 'DWA_DIM_PRODUCTO' AS tabla, 'nombre' AS campo, nombre AS valor FROM DWA_DIM_PRODUCTO
UNION ALL SELECT 'DWA_DIM_PRODUCTO' AS tabla, 'categoria_id' AS campo, categoria_id AS valor FROM DWA_DIM_PRODUCTO
UNION ALL SELECT 'DWA_DIM_PRODUCTO' AS tabla, 'categoria' AS campo, categoria AS valor FROM DWA_DIM_PRODUCTO
UNION ALL SELECT 'DWA_DIM_PRODUCTO' AS tabla, 'proveedor_id' AS campo, proveedor_id AS valor FROM DWA_DIM_PRODUCTO
UNION ALL SELECT 'DWA_DIM_PRODUCTO' AS tabla, 'proveedor' AS campo, proveedor AS valor FROM DWA_DIM_PRODUCTO
UNION ALL SELECT 'DWA_DIM_PRODUCTO' AS tabla, 'pais_proveedor' AS campo, pais_proveedor AS valor FROM DWA_DIM_PRODUCTO
UNION ALL SELECT 'DWA_DIM_PRODUCTO' AS tabla, 'cantidad_por_unidad' AS campo, cantidad_por_unidad AS valor FROM DWA_DIM_PRODUCTO
UNION ALL SELECT 'DWA_DIM_PRODUCTO' AS tabla, 'precio_lista' AS campo, precio_lista AS valor FROM DWA_DIM_PRODUCTO
UNION ALL SELECT 'DWA_DIM_PRODUCTO' AS tabla, 'discontinuado' AS campo, discontinuado AS valor FROM DWA_DIM_PRODUCTO
UNION ALL SELECT 'DWA_DIM_PRODUCTO' AS tabla, 'ventas_netas' AS campo, ventas_netas AS valor FROM DWA_DIM_PRODUCTO
UNION ALL SELECT 'DWA_DIM_PRODUCTO' AS tabla, 'ranking_ventas' AS campo, ranking_ventas AS valor FROM DWA_DIM_PRODUCTO
UNION ALL SELECT 'DWA_DIM_PRODUCTO' AS tabla, 'participacion_acum' AS campo, participacion_acum AS valor FROM DWA_DIM_PRODUCTO
UNION ALL SELECT 'DWA_DIM_PRODUCTO' AS tabla, 'clase_abc' AS campo, clase_abc AS valor FROM DWA_DIM_PRODUCTO
UNION ALL SELECT 'DWA_DIM_PRODUCTO' AS tabla, 'activo' AS campo, activo AS valor FROM DWA_DIM_PRODUCTO
UNION ALL SELECT 'DWA_DIM_PRODUCTO' AS tabla, 'ingesta_alta' AS campo, ingesta_alta AS valor FROM DWA_DIM_PRODUCTO
UNION ALL SELECT 'DWA_DIM_PRODUCTO' AS tabla, 'ingesta_modif' AS campo, ingesta_modif AS valor FROM DWA_DIM_PRODUCTO
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'cliente_sk' AS campo, cliente_sk AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'cliente_id' AS campo, cliente_id AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'empresa' AS campo, empresa AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'contacto' AS campo, contacto AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'cargo_contacto' AS campo, cargo_contacto AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'direccion' AS campo, direccion AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'ciudad' AS campo, ciudad AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'region' AS campo, region AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'codigo_postal' AS campo, codigo_postal AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'pais' AS campo, pais AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'pais_sk' AS campo, pais_sk AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'telefono' AS campo, telefono AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'cantidad_pedidos' AS campo, cantidad_pedidos AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'ventas_totales' AS campo, ventas_totales AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'primera_compra' AS campo, primera_compra AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'ultima_compra' AS campo, ultima_compra AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'recencia_dias' AS campo, recencia_dias AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'rfm_r' AS campo, rfm_r AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'rfm_f' AS campo, rfm_f AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'rfm_m' AS campo, rfm_m AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'segmento_rfm' AS campo, segmento_rfm AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'activo' AS campo, activo AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'ingesta_alta' AS campo, ingesta_alta AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'ingesta_modif' AS campo, ingesta_modif AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'score' AS campo, score AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_DESTINO' AS tabla, 'destino_sk' AS campo, destino_sk AS valor FROM DWA_DIM_DESTINO
UNION ALL SELECT 'DWA_DIM_DESTINO' AS tabla, 'nombre_envio' AS campo, nombre_envio AS valor FROM DWA_DIM_DESTINO
UNION ALL SELECT 'DWA_DIM_DESTINO' AS tabla, 'direccion_envio' AS campo, direccion_envio AS valor FROM DWA_DIM_DESTINO
UNION ALL SELECT 'DWA_DIM_DESTINO' AS tabla, 'ciudad_envio' AS campo, ciudad_envio AS valor FROM DWA_DIM_DESTINO
UNION ALL SELECT 'DWA_DIM_DESTINO' AS tabla, 'region_envio' AS campo, region_envio AS valor FROM DWA_DIM_DESTINO
UNION ALL SELECT 'DWA_DIM_DESTINO' AS tabla, 'codigo_postal_envio' AS campo, codigo_postal_envio AS valor FROM DWA_DIM_DESTINO
UNION ALL SELECT 'DWA_DIM_DESTINO' AS tabla, 'pais_envio' AS campo, pais_envio AS valor FROM DWA_DIM_DESTINO
UNION ALL SELECT 'DWA_DIM_DESTINO' AS tabla, 'pais_sk' AS campo, pais_sk AS valor FROM DWA_DIM_DESTINO
UNION ALL SELECT 'DWA_DIM_DESTINO' AS tabla, 'ingesta_alta' AS campo, ingesta_alta AS valor FROM DWA_DIM_DESTINO
UNION ALL SELECT 'DWA_DIM_DESTINO' AS tabla, 'ingesta_modif' AS campo, ingesta_modif AS valor FROM DWA_DIM_DESTINO
UNION ALL SELECT 'DWA_FACT_PEDIDOS' AS tabla, 'pedido_id' AS campo, pedido_id AS valor FROM DWA_FACT_PEDIDOS
UNION ALL SELECT 'DWA_FACT_PEDIDOS' AS tabla, 'cliente_sk' AS campo, cliente_sk AS valor FROM DWA_FACT_PEDIDOS
UNION ALL SELECT 'DWA_FACT_PEDIDOS' AS tabla, 'empleado_sk' AS campo, empleado_sk AS valor FROM DWA_FACT_PEDIDOS
UNION ALL SELECT 'DWA_FACT_PEDIDOS' AS tabla, 'transportista_sk' AS campo, transportista_sk AS valor FROM DWA_FACT_PEDIDOS
UNION ALL SELECT 'DWA_FACT_PEDIDOS' AS tabla, 'destino_sk' AS campo, destino_sk AS valor FROM DWA_FACT_PEDIDOS
UNION ALL SELECT 'DWA_FACT_PEDIDOS' AS tabla, 'pais_envio_sk' AS campo, pais_envio_sk AS valor FROM DWA_FACT_PEDIDOS
UNION ALL SELECT 'DWA_FACT_PEDIDOS' AS tabla, 'fecha_pedido_sk' AS campo, fecha_pedido_sk AS valor FROM DWA_FACT_PEDIDOS
UNION ALL SELECT 'DWA_FACT_PEDIDOS' AS tabla, 'fecha_requerida_sk' AS campo, fecha_requerida_sk AS valor FROM DWA_FACT_PEDIDOS
UNION ALL SELECT 'DWA_FACT_PEDIDOS' AS tabla, 'fecha_envio_sk' AS campo, fecha_envio_sk AS valor FROM DWA_FACT_PEDIDOS
UNION ALL SELECT 'DWA_FACT_PEDIDOS' AS tabla, 'flete' AS campo, flete AS valor FROM DWA_FACT_PEDIDOS
UNION ALL SELECT 'DWA_FACT_PEDIDOS' AS tabla, 'cantidad_lineas' AS campo, cantidad_lineas AS valor FROM DWA_FACT_PEDIDOS
UNION ALL SELECT 'DWA_FACT_PEDIDOS' AS tabla, 'unidades' AS campo, unidades AS valor FROM DWA_FACT_PEDIDOS
UNION ALL SELECT 'DWA_FACT_PEDIDOS' AS tabla, 'importe_bruto' AS campo, importe_bruto AS valor FROM DWA_FACT_PEDIDOS
UNION ALL SELECT 'DWA_FACT_PEDIDOS' AS tabla, 'importe_total' AS campo, importe_total AS valor FROM DWA_FACT_PEDIDOS
UNION ALL SELECT 'DWA_FACT_PEDIDOS' AS tabla, 'dias_entrega' AS campo, dias_entrega AS valor FROM DWA_FACT_PEDIDOS
UNION ALL SELECT 'DWA_FACT_PEDIDOS' AS tabla, 'entrega_tardia' AS campo, entrega_tardia AS valor FROM DWA_FACT_PEDIDOS
UNION ALL SELECT 'DWA_FACT_PEDIDOS' AS tabla, 'activo' AS campo, activo AS valor FROM DWA_FACT_PEDIDOS
UNION ALL SELECT 'DWA_FACT_PEDIDOS' AS tabla, 'ingesta_alta' AS campo, ingesta_alta AS valor FROM DWA_FACT_PEDIDOS
UNION ALL SELECT 'DWA_FACT_PEDIDOS' AS tabla, 'ingesta_modif' AS campo, ingesta_modif AS valor FROM DWA_FACT_PEDIDOS
UNION ALL SELECT 'DWA_FACT_VENTAS' AS tabla, 'pedido_id' AS campo, pedido_id AS valor FROM DWA_FACT_VENTAS
UNION ALL SELECT 'DWA_FACT_VENTAS' AS tabla, 'producto_sk' AS campo, producto_sk AS valor FROM DWA_FACT_VENTAS
UNION ALL SELECT 'DWA_FACT_VENTAS' AS tabla, 'cliente_sk' AS campo, cliente_sk AS valor FROM DWA_FACT_VENTAS
UNION ALL SELECT 'DWA_FACT_VENTAS' AS tabla, 'empleado_sk' AS campo, empleado_sk AS valor FROM DWA_FACT_VENTAS
UNION ALL SELECT 'DWA_FACT_VENTAS' AS tabla, 'transportista_sk' AS campo, transportista_sk AS valor FROM DWA_FACT_VENTAS
UNION ALL SELECT 'DWA_FACT_VENTAS' AS tabla, 'destino_sk' AS campo, destino_sk AS valor FROM DWA_FACT_VENTAS
UNION ALL SELECT 'DWA_FACT_VENTAS' AS tabla, 'pais_envio_sk' AS campo, pais_envio_sk AS valor FROM DWA_FACT_VENTAS
UNION ALL SELECT 'DWA_FACT_VENTAS' AS tabla, 'fecha_pedido_sk' AS campo, fecha_pedido_sk AS valor FROM DWA_FACT_VENTAS
UNION ALL SELECT 'DWA_FACT_VENTAS' AS tabla, 'fecha_envio_sk' AS campo, fecha_envio_sk AS valor FROM DWA_FACT_VENTAS
UNION ALL SELECT 'DWA_FACT_VENTAS' AS tabla, 'precio_unitario' AS campo, precio_unitario AS valor FROM DWA_FACT_VENTAS
UNION ALL SELECT 'DWA_FACT_VENTAS' AS tabla, 'cantidad' AS campo, cantidad AS valor FROM DWA_FACT_VENTAS
UNION ALL SELECT 'DWA_FACT_VENTAS' AS tabla, 'descuento' AS campo, descuento AS valor FROM DWA_FACT_VENTAS
UNION ALL SELECT 'DWA_FACT_VENTAS' AS tabla, 'importe_bruto' AS campo, importe_bruto AS valor FROM DWA_FACT_VENTAS
UNION ALL SELECT 'DWA_FACT_VENTAS' AS tabla, 'importe_neto' AS campo, importe_neto AS valor FROM DWA_FACT_VENTAS
UNION ALL SELECT 'DWA_FACT_VENTAS' AS tabla, 'flete_asignado' AS campo, flete_asignado AS valor FROM DWA_FACT_VENTAS
UNION ALL SELECT 'DWA_FACT_VENTAS' AS tabla, 'dias_entrega' AS campo, dias_entrega AS valor FROM DWA_FACT_VENTAS
UNION ALL SELECT 'DWA_FACT_VENTAS' AS tabla, 'entrega_tardia' AS campo, entrega_tardia AS valor FROM DWA_FACT_VENTAS
UNION ALL SELECT 'DWA_FACT_VENTAS' AS tabla, 'ingesta_alta' AS campo, ingesta_alta AS valor FROM DWA_FACT_VENTAS
UNION ALL SELECT 'DWA_FACT_VENTAS' AS tabla, 'ingesta_modif' AS campo, ingesta_modif AS valor FROM DWA_FACT_VENTAS;

-- Clientes sin score (los lee 4_3_incidencias.sql), solo si llegó algún score.
DROP VIEW V_SCORE_FALTANTE;
CREATE VIEW V_SCORE_FALTANTE AS
SELECT cliente_id FROM DWA_DIM_CLIENTE
WHERE score IS NULL AND EXISTS (SELECT 1 FROM DWA_DIM_CLIENTE x WHERE x.score IS NOT NULL);

INSERT INTO MET_DESCRIPCIONES VALUES
('DWA_DIM_CLIENTE','score','DWA','Score del cliente de 1 a 5 (customers_score); NULL si no tiene');

INSERT INTO MET_LINAJE (tabla, campo, origen_tabla, origen_campo, transformacion, script) VALUES
('DWA_DIM_CLIENTE','score','TMP_CUSTOMERS_SCORE','score','por customerID (fila fuera de dominio ya descartada)','3_5_vincular_score.sql');

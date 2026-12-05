-- Etapa: 4 · Publicación (paso 12)
-- Descripción: Publica DP01_VENTAS_CLIENTE_PAIS: ventas de 1998 por mes, cliente y país, con el score del cliente y el contexto económico del país (campos de Ingesta2).

-- Caso de negocio: qué clientes y mercados sostienen las ventas del último año, y si
-- el score del cliente y la riqueza del país acompañan lo que se vende.
DROP TABLE IF EXISTS DP01_VENTAS_CLIENTE_PAIS;
CREATE TABLE DP01_VENTAS_CLIENTE_PAIS AS
SELECT t.anio, t.mes, t.nombre_mes,
       c.cliente_id, c.empresa, c.ciudad,
       p.pais, p.abreviatura, p.latitud, p.longitud, p.poblacion, p.pbi_per_capita,
       c.score, c.segmento_rfm,
       count(DISTINCT f.pedido_id)                     AS pedidos,
       sum(f.cantidad)                                 AS unidades,
       sum(f.importe_bruto)                            AS importe_bruto,
       sum(f.importe_neto)                             AS importe_neto,
       sum(f.importe_bruto) - sum(f.importe_neto)      AS descuento_otorgado,
       sum(f.flete_asignado)                           AS flete,
       count(DISTINCT f.pedido_id) FILTER (WHERE f.entrega_tardia) AS pedidos_tardios
FROM DWA_FACT_VENTAS f
JOIN DWA_FACT_PEDIDOS pe ON pe.pedido_id = f.pedido_id
JOIN DWA_DIM_TIEMPO t   ON t.fecha_sk = f.fecha_pedido_sk
JOIN DWA_DIM_CLIENTE c  ON c.cliente_sk = f.cliente_sk
JOIN DWA_DIM_PAIS p     ON p.pais_sk = c.pais_sk
WHERE t.anio = 1998 AND pe.activo           -- un pedido dado de baja no cuenta como venta
GROUP BY t.anio, t.mes, t.nombre_mes, c.cliente_id, c.empresa, c.ciudad, p.pais, p.abreviatura, p.latitud,
         p.longitud, p.poblacion, p.pbi_per_capita, c.score, c.segmento_rfm
ORDER BY t.anio, t.mes, importe_neto DESC;

INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), '4_1_dp01_ventas_cliente_pais.sql',
       'DWA_FACT_VENTAS, DWA_FACT_PEDIDOS, DWA_DIM_TIEMPO, DWA_DIM_CLIENTE, DWA_DIM_PAIS', 'DP01_VENTAS_CLIENTE_PAIS', 'PUBLICACION',
       (SELECT count(*) FROM DWA_FACT_VENTAS f JOIN DWA_FACT_PEDIDOS pe ON pe.pedido_id = f.pedido_id
        JOIN DWA_DIM_TIEMPO t ON t.fecha_sk = f.fecha_pedido_sk WHERE t.anio = 1998 AND pe.activo),
       (SELECT count(*) FROM DP01_VENTAS_CLIENTE_PAIS), 0;

INSERT INTO MET_DESCRIPCIONES VALUES
('DP01_VENTAS_CLIENTE_PAIS','*','Producto de datos','Ventas de 1998 por mes, cliente y país, con score del cliente y PBI per cápita del país'),
('DP01_VENTAS_CLIENTE_PAIS','anio','Producto de datos','Año del pedido'),
('DP01_VENTAS_CLIENTE_PAIS','mes','Producto de datos','Mes del pedido'),
('DP01_VENTAS_CLIENTE_PAIS','nombre_mes','Producto de datos','Nombre del mes'),
('DP01_VENTAS_CLIENTE_PAIS','cliente_id','Producto de datos','Cliente'),
('DP01_VENTAS_CLIENTE_PAIS','empresa','Producto de datos','Razón social del cliente'),
('DP01_VENTAS_CLIENTE_PAIS','ciudad','Producto de datos','Ciudad del cliente'),
('DP01_VENTAS_CLIENTE_PAIS','pais','Producto de datos','País del cliente'),
('DP01_VENTAS_CLIENTE_PAIS','abreviatura','Producto de datos','Código ISO del país (para mapas)'),
('DP01_VENTAS_CLIENTE_PAIS','latitud','Producto de datos','Latitud del país'),
('DP01_VENTAS_CLIENTE_PAIS','longitud','Producto de datos','Longitud del país'),
('DP01_VENTAS_CLIENTE_PAIS','poblacion','Producto de datos','Población del país (Ingesta2)'),
('DP01_VENTAS_CLIENTE_PAIS','pbi_per_capita','Producto de datos','PBI per cápita del país (Ingesta2)'),
('DP01_VENTAS_CLIENTE_PAIS','score','Producto de datos','Score del cliente (Ingesta2)'),
('DP01_VENTAS_CLIENTE_PAIS','segmento_rfm','Producto de datos','Segmento RFM del cliente'),
('DP01_VENTAS_CLIENTE_PAIS','pedidos','Producto de datos','Pedidos del mes'),
('DP01_VENTAS_CLIENTE_PAIS','unidades','Producto de datos','Unidades vendidas'),
('DP01_VENTAS_CLIENTE_PAIS','importe_bruto','Producto de datos','Ventas antes de descuento'),
('DP01_VENTAS_CLIENTE_PAIS','importe_neto','Producto de datos','Ventas netas de descuento'),
('DP01_VENTAS_CLIENTE_PAIS','descuento_otorgado','Producto de datos','importe_bruto − importe_neto'),
('DP01_VENTAS_CLIENTE_PAIS','flete','Producto de datos','Flete asignado a las ventas'),
('DP01_VENTAS_CLIENTE_PAIS','pedidos_tardios','Producto de datos','Pedidos enviados después de la fecha requerida');

INSERT INTO MET_LINAJE (tabla, campo, origen_tabla, origen_campo, transformacion, script) VALUES
('DP01_VENTAS_CLIENTE_PAIS','anio','DWA_DIM_TIEMPO','anio','por fecha_pedido_sk; solo 1998','4_1_dp01_ventas_cliente_pais.sql'),
('DP01_VENTAS_CLIENTE_PAIS','mes','DWA_DIM_TIEMPO','mes','por fecha_pedido_sk','4_1_dp01_ventas_cliente_pais.sql'),
('DP01_VENTAS_CLIENTE_PAIS','nombre_mes','DWA_DIM_TIEMPO','nombre_mes','por fecha_pedido_sk','4_1_dp01_ventas_cliente_pais.sql'),
('DP01_VENTAS_CLIENTE_PAIS','cliente_id','DWA_DIM_CLIENTE','cliente_id','por cliente_sk','4_1_dp01_ventas_cliente_pais.sql'),
('DP01_VENTAS_CLIENTE_PAIS','empresa','DWA_DIM_CLIENTE','empresa','por cliente_sk','4_1_dp01_ventas_cliente_pais.sql'),
('DP01_VENTAS_CLIENTE_PAIS','ciudad','DWA_DIM_CLIENTE','ciudad','por cliente_sk','4_1_dp01_ventas_cliente_pais.sql'),
('DP01_VENTAS_CLIENTE_PAIS','pais','DWA_DIM_PAIS','pais','por DWA_DIM_CLIENTE.pais_sk','4_1_dp01_ventas_cliente_pais.sql'),
('DP01_VENTAS_CLIENTE_PAIS','abreviatura','DWA_DIM_PAIS','abreviatura','por DWA_DIM_CLIENTE.pais_sk','4_1_dp01_ventas_cliente_pais.sql'),
('DP01_VENTAS_CLIENTE_PAIS','latitud','DWA_DIM_PAIS','latitud','por DWA_DIM_CLIENTE.pais_sk','4_1_dp01_ventas_cliente_pais.sql'),
('DP01_VENTAS_CLIENTE_PAIS','longitud','DWA_DIM_PAIS','longitud','por DWA_DIM_CLIENTE.pais_sk','4_1_dp01_ventas_cliente_pais.sql'),
('DP01_VENTAS_CLIENTE_PAIS','poblacion','DWA_DIM_PAIS','poblacion','por DWA_DIM_CLIENTE.pais_sk','4_1_dp01_ventas_cliente_pais.sql'),
('DP01_VENTAS_CLIENTE_PAIS','pbi_per_capita','DWA_DIM_PAIS','pbi_per_capita','por DWA_DIM_CLIENTE.pais_sk','4_1_dp01_ventas_cliente_pais.sql'),
('DP01_VENTAS_CLIENTE_PAIS','score','DWA_DIM_CLIENTE','score','por cliente_sk','4_1_dp01_ventas_cliente_pais.sql'),
('DP01_VENTAS_CLIENTE_PAIS','segmento_rfm','DWA_DIM_CLIENTE','segmento_rfm','por cliente_sk','4_1_dp01_ventas_cliente_pais.sql'),
('DP01_VENTAS_CLIENTE_PAIS','pedidos','DWA_FACT_VENTAS','pedido_id','count(DISTINCT), pedidos activos','4_1_dp01_ventas_cliente_pais.sql'),
('DP01_VENTAS_CLIENTE_PAIS','unidades','DWA_FACT_VENTAS','cantidad','sum','4_1_dp01_ventas_cliente_pais.sql'),
('DP01_VENTAS_CLIENTE_PAIS','importe_bruto','DWA_FACT_VENTAS','importe_bruto','sum','4_1_dp01_ventas_cliente_pais.sql'),
('DP01_VENTAS_CLIENTE_PAIS','importe_neto','DWA_FACT_VENTAS','importe_neto','sum','4_1_dp01_ventas_cliente_pais.sql'),
('DP01_VENTAS_CLIENTE_PAIS','descuento_otorgado','DWA_FACT_VENTAS','importe_neto','sum(importe_bruto) − sum(importe_neto)','4_1_dp01_ventas_cliente_pais.sql'),
('DP01_VENTAS_CLIENTE_PAIS','flete','DWA_FACT_VENTAS','flete_asignado','sum','4_1_dp01_ventas_cliente_pais.sql'),
('DP01_VENTAS_CLIENTE_PAIS','pedidos_tardios','DWA_FACT_VENTAS','entrega_tardia','count(DISTINCT pedido_id) con entrega_tardia','4_1_dp01_ventas_cliente_pais.sql');

-- Etapa: 4 · Publicación (paso 12)
-- Descripción: Publica DP01_VENTAS_CLIENTE_PAIS: ventas de 1998 por mes, cliente y país, con el score del cliente y el contexto económico del país (campos de Ingesta2).

-- Caso de negocio: qué clientes y mercados sostienen las ventas del último año, y si
-- el score del cliente y la riqueza del país acompañan lo que se vende.
CREATE OR REPLACE TABLE DP01_VENTAS_CLIENTE_PAIS AS
SELECT t.anio, t.mes, t.nombre_mes,
       c.cliente_id, c.empresa, c.ciudad,
       p.pais, p.abreviatura, p.latitud, p.longitud, p.poblacion, p.pbi_per_capita,
       c.score,
       count(DISTINCT f.pedido_sk)                     AS pedidos,
       sum(f.cantidad)                                 AS unidades,
       sum(f.importe_bruto)                            AS importe_bruto,
       sum(f.importe_neto)                             AS importe_neto,
       sum(f.importe_bruto) - sum(f.importe_neto)      AS descuento_otorgado,
       sum(f.flete_asignado)                           AS flete,
       count(DISTINCT f.pedido_sk) FILTER (WHERE f.entrega_tardia) AS pedidos_tardios
FROM DWA_FACT_VENTAS f
JOIN DWA_DIM_TIEMPO t   ON t.fecha_sk = f.fecha_pedido_sk
JOIN DWA_DIM_CLIENTE c  ON c.cliente_sk = f.cliente_sk
JOIN DWA_DIM_PAIS p     ON p.pais_sk = c.pais_sk
WHERE t.anio = 1998
GROUP BY ALL
ORDER BY t.anio, t.mes, importe_neto DESC;

INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), '40_dp01_ventas_cliente_pais.sql',
       'DWA_FACT_VENTAS, DWA_DIM_TIEMPO, DWA_DIM_CLIENTE, DWA_DIM_PAIS', 'DP01_VENTAS_CLIENTE_PAIS', 'PUBLICACION',
       (SELECT count(*) FROM DWA_FACT_VENTAS f JOIN DWA_DIM_TIEMPO t ON t.fecha_sk = f.fecha_pedido_sk WHERE t.anio = 1998),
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
('DP01_VENTAS_CLIENTE_PAIS','pedidos','Producto de datos','Pedidos del mes'),
('DP01_VENTAS_CLIENTE_PAIS','unidades','Producto de datos','Unidades vendidas'),
('DP01_VENTAS_CLIENTE_PAIS','importe_bruto','Producto de datos','Ventas antes de descuento'),
('DP01_VENTAS_CLIENTE_PAIS','importe_neto','Producto de datos','Ventas netas de descuento'),
('DP01_VENTAS_CLIENTE_PAIS','descuento_otorgado','Producto de datos','importe_bruto − importe_neto'),
('DP01_VENTAS_CLIENTE_PAIS','flete','Producto de datos','Flete asignado a las ventas'),
('DP01_VENTAS_CLIENTE_PAIS','pedidos_tardios','Producto de datos','Pedidos enviados después de la fecha requerida');

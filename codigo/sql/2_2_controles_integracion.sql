-- Etapa: 2 · Ingeniería (paso 8b)
-- Descripción: Controles de integración del conjunto de tablas TMP_ contra TMP_ y DWA (integridad referencial e indicadores de comparación TXT vs TMP); decide aceptar o rechazar cada tabla y si la ingesta se procesa total, parcialmente o se cancela.

-- V_INTEGRA: tablas que pasaron los controles de integración de la ingesta en curso, si la
-- ingesta no fue cancelada. La carga del DWA solo lee las TMP_ que están acá.
DROP VIEW IF EXISTS V_INTEGRA;
CREATE VIEW V_INTEGRA AS
SELECT d.tabla FROM DQM_DECISIONES d
WHERE d.ingesta = (SELECT ingesta FROM DQM_CONTEXTO) AND d.etapa = 'INTEGRACION'
  AND d.decision = 'ACEPTADA'
  AND NOT EXISTS (
    SELECT 1 FROM DQM_DECISIONES g
    WHERE g.ingesta = (SELECT ingesta FROM DQM_CONTEXTO) AND g.etapa = 'INGESTA_GLOBAL' AND g.decision = 'CANCELADA');

-- Claves disponibles para referenciar: las de esta ingesta (TMP_) más las ya cargadas (DWA).
CREATE TEMP VIEW ref AS
          SELECT 'customers' tabla, customerID valor FROM TMP_CUSTOMERS
UNION ALL SELECT 'employees', CAST(employeeID AS VARCHAR) FROM TMP_EMPLOYEES
UNION ALL SELECT 'shippers', CAST(shipperid AS VARCHAR) FROM TMP_SHIPPERS
UNION ALL SELECT 'orders', CAST(orderID AS VARCHAR) FROM TMP_ORDERS
UNION ALL SELECT 'products', CAST(productID AS VARCHAR) FROM TMP_PRODUCTS
UNION ALL SELECT 'suppliers', CAST(supplierID AS VARCHAR) FROM TMP_SUPPLIERS
UNION ALL SELECT 'categories', CAST(categoryID AS VARCHAR) FROM TMP_CATEGORIES
UNION ALL SELECT tabla, valor FROM V_CLAVES_DWA;

-- Integridad referencial de integración, por clave foránea (solo tablas con datos).
INSERT INTO DQM_CONTROLES (ingesta, proposito, tabla, campo, tipo_control, regla, evaluadas, errores, pct_error)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), 'filtro', tabla, campo, 'RI_INTEGRACION', regla, evaluadas, errores,
       round(100.0 * errores / evaluadas, 2)
FROM (
    SELECT 'orders' tabla, 'customerID' campo, 'customers' regla, count(*) evaluadas,
           count(*) FILTER (WHERE customerID NOT IN (SELECT valor FROM ref WHERE tabla = 'customers')) errores FROM TMP_ORDERS
    UNION ALL SELECT 'orders', 'employeeID', 'employees', count(*),
           count(*) FILTER (WHERE CAST(employeeID AS VARCHAR) NOT IN (SELECT valor FROM ref WHERE tabla = 'employees')) FROM TMP_ORDERS
    UNION ALL SELECT 'orders', 'shipVia', 'shippers', count(*),
           count(*) FILTER (WHERE CAST(shipVia AS VARCHAR) NOT IN (SELECT valor FROM ref WHERE tabla = 'shippers')) FROM TMP_ORDERS
    UNION ALL SELECT 'order_details', 'orderID', 'orders', count(*),
           count(*) FILTER (WHERE CAST(orderID AS VARCHAR) NOT IN (SELECT valor FROM ref WHERE tabla = 'orders')) FROM TMP_ORDER_DETAILS
    UNION ALL SELECT 'order_details', 'productID', 'products', count(*),
           count(*) FILTER (WHERE CAST(productID AS VARCHAR) NOT IN (SELECT valor FROM ref WHERE tabla = 'products')) FROM TMP_ORDER_DETAILS
    UNION ALL SELECT 'products', 'supplierID', 'suppliers', count(*),
           count(*) FILTER (WHERE CAST(supplierID AS VARCHAR) NOT IN (SELECT valor FROM ref WHERE tabla = 'suppliers')) FROM TMP_PRODUCTS
    UNION ALL SELECT 'products', 'categoryID', 'categories', count(*),
           count(*) FILTER (WHERE CAST(categoryID AS VARCHAR) NOT IN (SELECT valor FROM ref WHERE tabla = 'categories')) FROM TMP_PRODUCTS
    UNION ALL SELECT 'employees', 'reportsTo', 'employees', count(*),
           count(*) FILTER (WHERE CAST(reportsTo AS VARCHAR) NOT IN (SELECT valor FROM ref WHERE tabla = 'employees')) FROM TMP_EMPLOYEES
)
WHERE evaluadas > 0;

-- Indicadores de comparación entre capas: filas y totales de control TXT_ vs TMP_.
INSERT INTO DQM_CONTROLES (ingesta, proposito, tabla, campo, tipo_control, regla, evaluadas, errores, pct_error)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), 'filtro', tabla, campo, 'COMPARACION', regla, evaluadas, errores,
       round(100.0 * errores / nullif(evaluadas, 0), 2)
FROM (
    SELECT p.origen tabla, '*' campo, 'filas TXT = filas TMP + rechazadas' regla, p.filas_leidas evaluadas,
           abs(p.filas_leidas - p.filas_escritas - p.filas_rechazadas) errores
    FROM DQM_PROCESOS p
    WHERE p.ingesta = (SELECT ingesta FROM DQM_CONTEXTO) AND p.script IN ('1_6_tmp.sql', '3_3_tmp_externas.sql')
    UNION ALL
    SELECT 'TXT_ORDER_DETAILS', 'quantity', 'suma de quantity TXT = TMP',
           (SELECT count(*) FROM TMP_ORDER_DETAILS),
           abs((SELECT coalesce(sum(CAST(quantity AS INTEGER)), 0) FROM TXT_ORDER_DETAILS
                WHERE fila NOT IN (SELECT e.fila FROM DQM_ERRORES e
                                   WHERE e.ingesta = (SELECT ingesta FROM DQM_CONTEXTO) AND e.proposito = 'filtro'
                                     AND e.tabla = 'order_details' AND e.fila IS NOT NULL))
             - (SELECT coalesce(sum(quantity), 0) FROM TMP_ORDER_DETAILS))
);

-- Pedidos sin líneas: se informan (en la Ingesta1 son 11078 a 11080), no bloquean.
INSERT INTO DQM_CONTROLES (ingesta, proposito, tabla, campo, tipo_control, regla, evaluadas, errores, pct_error)
SELECT * FROM (
    SELECT (SELECT ingesta FROM DQM_CONTEXTO), 'informativo', 'orders', 'orderID', 'COMPARACION', 'pedidos sin líneas',
           count(*) AS evaluadas, count(*) FILTER (WHERE orderID NOT IN (SELECT orderID FROM TMP_ORDER_DETAILS)),
           round(100.0 * count(*) FILTER (WHERE orderID NOT IN (SELECT orderID FROM TMP_ORDER_DETAILS)) / count(*), 2)
    FROM TMP_ORDERS) AS r
WHERE r.evaluadas > 0;

-- Aviso: pedido sin líneas cuya cabecera (cliente, vendedor, transportista, flete y envío)
-- copia la de otro pedido con líneas. En la Ingesta1 son 11078 a 11080, copias de 11075 a
-- 11077: se cargan (D9) y la Ingesta2 los reemplaza. Informativo, no bloquea.
CREATE TEMP VIEW copias AS
SELECT s.orderID AS pedido, min(o.orderID) AS original
FROM TMP_ORDERS s
JOIN TMP_ORDERS o ON o.orderID <> s.orderID
 AND o.customerID IS s.customerID AND o.employeeID IS s.employeeID
 AND o.shipVia IS s.shipVia AND o.freight IS s.freight
 AND o.shipName IS s.shipName AND o.shipAddress IS s.shipAddress
WHERE s.orderID NOT IN (SELECT orderID FROM TMP_ORDER_DETAILS)
  AND o.orderID IN (SELECT orderID FROM TMP_ORDER_DETAILS)
GROUP BY s.orderID;

INSERT INTO DQM_CONTROLES (ingesta, proposito, tabla, campo, tipo_control, regla, evaluadas, errores, pct_error)
SELECT * FROM (
    SELECT (SELECT ingesta FROM DQM_CONTEXTO), 'informativo', 'orders', 'orderID', 'COMPARACION',
           'cabecera copiada de otro pedido, sin líneas', count(*) AS evaluadas, (SELECT count(*) FROM copias),
           round(100.0 * (SELECT count(*) FROM copias) / count(*), 2)
    FROM TMP_ORDERS) AS r
WHERE r.evaluadas > 0;
INSERT INTO DQM_ERRORES (ingesta, proposito, tabla, fila, campo, valor, tipo_control, regla)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), 'informativo', 'orders', NULL, 'orderID',
       CAST(pedido AS VARCHAR) || ' = ' || CAST(original AS VARCHAR), 'COMPARACION', 'cabecera copiada de otro pedido, sin líneas'
FROM copias;
DROP VIEW copias;

-- Decisión de integración por tabla con datos:
--   pct_ri_ok              >= 99  % de referencias que existen
--   pct_filas_rechazadas   <= 5   % de filas que no pasaron a TMP_ por error residual
--   filas_sin_explicar      = 0   filas perdidas entre TXT_ y TMP_ que no son rechazos registrados
INSERT INTO DQM_DECISIONES (ingesta, etapa, tabla, indicador, valor, umbral, cumple, decision)
WITH tablas AS (
    SELECT lower(substr(destino, 5)) AS tabla, filas_leidas - filas_escritas - filas_rechazadas AS dif,
           round(100.0 * filas_rechazadas / nullif(filas_leidas, 0), 2) AS pct_rech
    FROM DQM_PROCESOS
    WHERE ingesta = (SELECT ingesta FROM DQM_CONTEXTO) AND script IN ('1_6_tmp.sql', '3_3_tmp_externas.sql')
),
ind AS (
    SELECT t.tabla, 'pct_ri_ok' AS indicador,
           coalesce((SELECT round(100.0 - 100.0 * sum(c.errores) / sum(c.evaluadas), 2) FROM DQM_CONTROLES c
                     WHERE c.ingesta = (SELECT ingesta FROM DQM_CONTEXTO) AND c.tipo_control = 'RI_INTEGRACION'
                       AND c.tabla = t.tabla), 100) AS valor,
           '>= 99' AS umbral
    FROM tablas t
    UNION ALL
    SELECT tabla, 'filas_sin_explicar', dif, '= 0' FROM tablas
    UNION ALL
    SELECT tabla, 'pct_filas_rechazadas', pct_rech, '<= 5' FROM tablas
),
evaluado AS (
    SELECT *, CASE WHEN umbral = '>= 99' THEN valor >= 99 WHEN umbral = '<= 5' THEN valor <= 5
                   ELSE valor = 0 END AS cumple FROM ind
)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), 'INTEGRACION', tabla, indicador, valor, umbral, cumple,
       CASE WHEN min(cumple) OVER (PARTITION BY tabla) = 1 THEN 'ACEPTADA' ELSE 'RECHAZADA' END
FROM evaluado;

-- Decisión sobre la ingesta completa (paso 9d):
--   CANCELADA  alguna tabla fue rechazada en ingesta o integración: las tablas dependen
--              entre sí (pedidos, líneas, clientes), así que no se carga nada
--   PARCIAL    todas las tablas pasan, pero hay filas rechazadas por error residual
--   TOTAL      todas las tablas y todas las filas pasan
INSERT INTO DQM_DECISIONES (ingesta, etapa, tabla, indicador, valor, umbral, cumple, decision)
WITH r AS (
    SELECT (SELECT count(DISTINCT tabla) FROM DQM_DECISIONES
            WHERE ingesta = (SELECT ingesta FROM DQM_CONTEXTO) AND decision = 'RECHAZADA') AS tablas_rech,
           (SELECT coalesce(sum(filas_rechazadas), 0) FROM DQM_PROCESOS
            WHERE ingesta = (SELECT ingesta FROM DQM_CONTEXTO) AND script IN ('1_6_tmp.sql', '3_3_tmp_externas.sql')) AS filas_rech
)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), 'INGESTA_GLOBAL', '*', indicador, valor, umbral, cumple,
       CASE WHEN (SELECT tablas_rech FROM r) > 0 THEN 'CANCELADA'
            WHEN (SELECT filas_rech FROM r) > 0 THEN 'PARCIAL'
            ELSE 'TOTAL' END
FROM (SELECT 'tablas_rechazadas' AS indicador, tablas_rech AS valor, '= 0' AS umbral, tablas_rech = 0 AS cumple FROM r
      UNION ALL
      SELECT 'filas_rechazadas', filas_rech, 'informativo', NULL FROM r);

DROP VIEW ref;

INSERT INTO MET_DESCRIPCIONES (tabla, campo, capa, descripcion)
SELECT 'V_INTEGRA', '*', 'DQM', 'Tablas que pasaron los controles de integración de la ingesta en curso (no cancelada)'
WHERE NOT EXISTS (SELECT 1 FROM MET_DESCRIPCIONES WHERE tabla = 'V_INTEGRA' AND campo = '*');

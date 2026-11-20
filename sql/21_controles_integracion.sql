-- Etapa: 2 · Ingeniería (paso 8b)
-- Descripción: Controles de integración del conjunto de tablas TMP_ contra TMP_ y DWA (integridad referencial e indicadores de comparación TXT vs TMP); decide aceptar o rechazar cada tabla para la carga.

-- integra(t): la tabla t pasó los controles de integración de la ingesta en curso.
CREATE OR REPLACE MACRO integra(t) AS EXISTS (
    SELECT 1 FROM DQM_DECISIONES d
    WHERE d.ingesta = (SELECT ingesta FROM DQM_CONTEXTO) AND d.etapa = 'INTEGRACION'
      AND d.tabla = t AND d.decision = 'ACEPTADA');

-- Claves disponibles para referenciar: las de esta ingesta (TMP_) más las ya cargadas (DWA).
CREATE OR REPLACE TEMP VIEW ref AS
          SELECT 'customers' tabla, customerID valor FROM TMP_CUSTOMERS
UNION ALL SELECT 'employees', CAST(employeeID AS VARCHAR) FROM TMP_EMPLOYEES
UNION ALL SELECT 'shippers', CAST(shipperid AS VARCHAR) FROM TMP_SHIPPERS
UNION ALL SELECT 'orders', CAST(orderID AS VARCHAR) FROM TMP_ORDERS
UNION ALL SELECT 'products', CAST(productID AS VARCHAR) FROM TMP_PRODUCTS
UNION ALL SELECT 'suppliers', CAST(supplierID AS VARCHAR) FROM TMP_SUPPLIERS
UNION ALL SELECT 'categories', CAST(categoryID AS VARCHAR) FROM TMP_CATEGORIES
UNION ALL SELECT tabla, valor FROM V_CLAVES_DWA;

-- Integridad referencial de integración, por clave foránea (solo tablas con datos).
INSERT INTO DQM_CONTROLES (ingesta, momento, tabla, campo, tipo_control, regla, evaluadas, errores, pct_error)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), 'despues', tabla, campo, 'RI_INTEGRACION', regla, evaluadas, errores,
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
INSERT INTO DQM_CONTROLES (ingesta, momento, tabla, campo, tipo_control, regla, evaluadas, errores, pct_error)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), 'despues', tabla, campo, 'COMPARACION', regla, evaluadas, errores,
       round(100.0 * errores / nullif(evaluadas, 0), 2)
FROM (
    SELECT p.origen tabla, '*' campo, 'filas TXT = filas TMP' regla, p.filas_leidas evaluadas,
           abs(p.filas_leidas - p.filas_escritas) errores
    FROM DQM_PROCESOS p
    WHERE p.ingesta = (SELECT ingesta FROM DQM_CONTEXTO) AND p.script IN ('15_tmp.sql', '32_tmp_externas.sql')
    UNION ALL
    SELECT 'TXT_ORDER_DETAILS', 'quantity', 'suma de quantity TXT = TMP',
           (SELECT count(*) FROM TMP_ORDER_DETAILS),
           abs((SELECT coalesce(sum(CAST(quantity AS INTEGER)), 0) FROM TXT_ORDER_DETAILS)
             - (SELECT coalesce(sum(quantity), 0) FROM TMP_ORDER_DETAILS))
);

-- Pedidos sin líneas: se informan (en la Ingesta1 son 11078 a 11080, LEDGER H3), no bloquean.
INSERT INTO DQM_CONTROLES (ingesta, momento, tabla, campo, tipo_control, regla, evaluadas, errores, pct_error)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), 'despues', 'orders', 'orderID', 'COMPARACION', 'pedidos sin líneas (informativo)',
       count(*), count(*) FILTER (WHERE orderID NOT IN (SELECT orderID FROM TMP_ORDER_DETAILS)),
       round(100.0 * count(*) FILTER (WHERE orderID NOT IN (SELECT orderID FROM TMP_ORDER_DETAILS)) / count(*), 2)
FROM TMP_ORDERS HAVING count(*) > 0;

-- Decisión de integración por tabla con datos (LEDGER D13):
--   pct_ri_ok              >= 99  % de referencias que existen
--   diferencia_txt_tmp      = 0   filas perdidas entre TXT_ y TMP_
INSERT INTO DQM_DECISIONES (ingesta, etapa, tabla, indicador, valor, umbral, cumple, decision)
WITH tablas AS (
    SELECT lower(substr(destino, 5)) AS tabla, filas_leidas - filas_escritas AS dif
    FROM DQM_PROCESOS
    WHERE ingesta = (SELECT ingesta FROM DQM_CONTEXTO) AND script IN ('15_tmp.sql', '32_tmp_externas.sql')
),
ind AS (
    SELECT t.tabla, 'pct_ri_ok' AS indicador,
           coalesce((SELECT round(100.0 - 100.0 * sum(c.errores) / sum(c.evaluadas), 2) FROM DQM_CONTROLES c
                     WHERE c.ingesta = (SELECT ingesta FROM DQM_CONTEXTO) AND c.tipo_control = 'RI_INTEGRACION'
                       AND c.tabla = t.tabla), 100) AS valor,
           '>= 99' AS umbral
    FROM tablas t
    UNION ALL
    SELECT tabla, 'diferencia_txt_tmp', dif, '= 0' FROM tablas
),
evaluado AS (
    SELECT *, CASE WHEN umbral = '>= 99' THEN valor >= 99 ELSE valor = 0 END AS cumple FROM ind
)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), 'INTEGRACION', tabla, indicador, valor, umbral, cumple,
       CASE WHEN bool_and(cumple) OVER (PARTITION BY tabla) THEN 'ACEPTADA' ELSE 'RECHAZADA' END
FROM evaluado;

DROP VIEW ref;

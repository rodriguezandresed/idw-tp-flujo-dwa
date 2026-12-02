-- Etapa: 1 · Adquisición (paso 3h)
-- Descripción: Valida la integridad referencial entre las tablas TMP_ de una carga completa (Ingesta1) y la persiste en DQM_CONTROLES.

-- Informativo: el control que decide es el de integración (2_2), que repite estas
-- referencias contra TMP_ y DWA. En una ingesta incremental las referencias apuntan también al DWA: ese caso lo
-- cubre 2_2_controles_integracion.sql, que corre en las dos ingestas.
INSERT INTO DQM_CONTROLES (ingesta, proposito, tabla, campo, tipo_control, regla, evaluadas, errores, pct_error)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), 'informativo', tabla, campo, 'RI_TMP', regla, evaluadas, errores,
       round(100.0 * errores / nullif(evaluadas, 0), 2)
FROM (
    SELECT 'orders' tabla, 'customerID' campo, 'customers.customerID' regla, count(*) evaluadas,
           count(*) FILTER (WHERE customerID NOT IN (SELECT customerID FROM TMP_CUSTOMERS)) errores FROM TMP_ORDERS
    UNION ALL SELECT 'orders', 'employeeID', 'employees.employeeID', count(*),
           count(*) FILTER (WHERE employeeID NOT IN (SELECT employeeID FROM TMP_EMPLOYEES)) FROM TMP_ORDERS
    UNION ALL SELECT 'orders', 'shipVia', 'shippers.shipperid', count(*),
           count(*) FILTER (WHERE shipVia NOT IN (SELECT shipperid FROM TMP_SHIPPERS)) FROM TMP_ORDERS
    UNION ALL SELECT 'order_details', 'orderID', 'orders.orderID', count(*),
           count(*) FILTER (WHERE orderID NOT IN (SELECT orderID FROM TMP_ORDERS)) FROM TMP_ORDER_DETAILS
    UNION ALL SELECT 'order_details', 'productID', 'products.productID', count(*),
           count(*) FILTER (WHERE productID NOT IN (SELECT productID FROM TMP_PRODUCTS)) FROM TMP_ORDER_DETAILS
    UNION ALL SELECT 'products', 'supplierID', 'suppliers.supplierID', count(*),
           count(*) FILTER (WHERE supplierID NOT IN (SELECT supplierID FROM TMP_SUPPLIERS)) FROM TMP_PRODUCTS
    UNION ALL SELECT 'products', 'categoryID', 'categories.categoryID', count(*),
           count(*) FILTER (WHERE categoryID NOT IN (SELECT categoryID FROM TMP_CATEGORIES)) FROM TMP_PRODUCTS
    UNION ALL SELECT 'employees', 'reportsTo', 'employees.employeeID', count(*),
           count(*) FILTER (WHERE reportsTo NOT IN (SELECT employeeID FROM TMP_EMPLOYEES)) FROM TMP_EMPLOYEES
    UNION ALL SELECT 'employee_territories', 'employeeid', 'employees.employeeID', count(*),
           count(*) FILTER (WHERE employeeid NOT IN (SELECT employeeID FROM TMP_EMPLOYEES)) FROM TMP_EMPLOYEE_TERRITORIES
    UNION ALL SELECT 'employee_territories', 'territoryid', 'territories.territoryid', count(*),
           count(*) FILTER (WHERE territoryid NOT IN (SELECT territoryid FROM TMP_TERRITORIES)) FROM TMP_EMPLOYEE_TERRITORIES
    UNION ALL SELECT 'territories', 'regionid', 'regions.regionid', count(*),
           count(*) FILTER (WHERE regionid NOT IN (SELECT regionid FROM TMP_REGIONS)) FROM TMP_TERRITORIES
);

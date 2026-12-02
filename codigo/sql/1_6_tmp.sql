-- Etapa: 1 · Adquisición (pasos 3b y 3g)
-- Descripción: Crea las tablas TMP_ con los tipos del DER y clave primaria, y pasa a ellas las TXT_ aceptadas por los controles de ingesta, sin las filas que conservan un error (procesamiento parcial).

-- Para cada campo: el texto 'NULL' o vacío del origen pasa a NULL y se recorta.
-- Una tabla pasa solo si quedó ACEPTADA en los controles de ingesta de la ingesta en curso
-- (DQM_DECISIONES). Una fila que todavía tiene un error después de corregir (DQM_ERRORES,
-- propósito 'filtro') no pasa: procesamiento parcial.
-- Las fechas se normalizan a 'AAAA-MM-DD HH:MM:SS'. picture y photo quedan como vienen, en
-- hexadecimal: SQLite 3.37 no tiene unhex() y el DWA no las usa.

-- Paso 3b. Tipos según el DER de Northwind.
CREATE TABLE IF NOT EXISTS TMP_CATEGORIES (categoryID INTEGER PRIMARY KEY, categoryName VARCHAR NOT NULL, description VARCHAR, picture BLOB);
CREATE TABLE IF NOT EXISTS TMP_CUSTOMERS (customerID VARCHAR PRIMARY KEY, companyName VARCHAR NOT NULL, contactName VARCHAR,
    contactTitle VARCHAR, address VARCHAR, city VARCHAR, region VARCHAR, postalCode VARCHAR, country VARCHAR NOT NULL,
    phone VARCHAR, fax VARCHAR);
CREATE TABLE IF NOT EXISTS TMP_EMPLOYEES (employeeID INTEGER PRIMARY KEY, lastName VARCHAR NOT NULL, firstName VARCHAR NOT NULL,
    title VARCHAR, titleOfCourtesy VARCHAR, birthDate TIMESTAMP, hireDate TIMESTAMP, address VARCHAR, city VARCHAR,
    region VARCHAR, postalCode VARCHAR, country VARCHAR, homePhone VARCHAR, extension VARCHAR, photo BLOB, notes VARCHAR,
    reportsTo INTEGER, photoPath VARCHAR);
CREATE TABLE IF NOT EXISTS TMP_EMPLOYEE_TERRITORIES (employeeid INTEGER, territoryid VARCHAR, PRIMARY KEY (employeeid, territoryid));
CREATE TABLE IF NOT EXISTS TMP_ORDER_DETAILS (orderID INTEGER, productID INTEGER, unitPrice DECIMAL(10, 2) NOT NULL,
    quantity INTEGER NOT NULL, discount DECIMAL(4, 2) NOT NULL, PRIMARY KEY (orderID, productID));
CREATE TABLE IF NOT EXISTS TMP_ORDERS (orderID INTEGER PRIMARY KEY, customerID VARCHAR NOT NULL, employeeID INTEGER NOT NULL,
    orderDate TIMESTAMP, requiredDate TIMESTAMP, shippedDate TIMESTAMP, shipVia INTEGER, freight DECIMAL(10, 2),
    shipName VARCHAR, shipAddress VARCHAR, shipCity VARCHAR, shipRegion VARCHAR, shipPostalCode VARCHAR, shipCountry VARCHAR);
CREATE TABLE IF NOT EXISTS TMP_PRODUCTS (productID INTEGER PRIMARY KEY, productName VARCHAR NOT NULL, supplierID INTEGER,
    categoryID INTEGER, quantityPerUnit VARCHAR, unitPrice DECIMAL(10, 2), unitsInStock INTEGER, unitsOnOrder INTEGER,
    reorderLevel INTEGER, discontinued BOOLEAN NOT NULL);
CREATE TABLE IF NOT EXISTS TMP_REGIONS (regionid INTEGER PRIMARY KEY, regiondescription VARCHAR NOT NULL);
CREATE TABLE IF NOT EXISTS TMP_SHIPPERS (shipperid INTEGER PRIMARY KEY, companyname VARCHAR NOT NULL, phone VARCHAR);
CREATE TABLE IF NOT EXISTS TMP_SUPPLIERS (supplierID INTEGER PRIMARY KEY, companyName VARCHAR NOT NULL, contactName VARCHAR,
    contactTitle VARCHAR, address VARCHAR, city VARCHAR, region VARCHAR, postalCode VARCHAR, country VARCHAR NOT NULL,
    phone VARCHAR, fax VARCHAR, homePage VARCHAR);
CREATE TABLE IF NOT EXISTS TMP_TERRITORIES (territoryid VARCHAR PRIMARY KEY, territorydescription VARCHAR NOT NULL, regionid INTEGER NOT NULL);

-- El área temporal guarda solo la ingesta en curso.
DELETE FROM TMP_CATEGORIES; DELETE FROM TMP_CUSTOMERS; DELETE FROM TMP_EMPLOYEES; DELETE FROM TMP_EMPLOYEE_TERRITORIES;
DELETE FROM TMP_ORDER_DETAILS; DELETE FROM TMP_ORDERS; DELETE FROM TMP_PRODUCTS; DELETE FROM TMP_REGIONS;
DELETE FROM TMP_SHIPPERS; DELETE FROM TMP_SUPPLIERS; DELETE FROM TMP_TERRITORIES;

-- Paso 3g. TXT_ → TMP_ con conversión de tipos, solo para tablas aceptadas.
INSERT INTO TMP_CATEGORIES
SELECT CAST(CASE WHEN categoryID IS NULL OR trim(categoryID) IN ('', 'NULL') THEN NULL ELSE trim(categoryID) END AS INTEGER),
       CASE WHEN categoryName IS NULL OR trim(categoryName) IN ('', 'NULL') THEN NULL ELSE trim(categoryName) END,
       CASE WHEN description IS NULL OR trim(description) IN ('', 'NULL') THEN NULL ELSE trim(description) END,
       CASE WHEN picture IS NULL OR trim(picture) IN ('', 'NULL') THEN NULL ELSE trim(picture) END
FROM TXT_CATEGORIES
WHERE EXISTS (SELECT 1 FROM DQM_DECISIONES d WHERE d.ingesta = (SELECT ingesta FROM DQM_CONTEXTO)
              AND d.etapa = 'INGESTA' AND d.tabla = 'categories' AND d.decision = 'ACEPTADA')
  AND fila NOT IN (SELECT e.fila FROM DQM_ERRORES e WHERE e.ingesta = (SELECT ingesta FROM DQM_CONTEXTO)
                   AND e.proposito = 'filtro' AND e.tabla = 'categories' AND e.fila IS NOT NULL);

INSERT INTO TMP_CUSTOMERS
SELECT CASE WHEN customerID IS NULL OR trim(customerID) IN ('', 'NULL') THEN NULL ELSE trim(customerID) END,
       CASE WHEN companyName IS NULL OR trim(companyName) IN ('', 'NULL') THEN NULL ELSE trim(companyName) END,
       CASE WHEN contactName IS NULL OR trim(contactName) IN ('', 'NULL') THEN NULL ELSE trim(contactName) END,
       CASE WHEN contactTitle IS NULL OR trim(contactTitle) IN ('', 'NULL') THEN NULL ELSE trim(contactTitle) END,
       CASE WHEN address IS NULL OR trim(address) IN ('', 'NULL') THEN NULL ELSE trim(address) END,
       CASE WHEN city IS NULL OR trim(city) IN ('', 'NULL') THEN NULL ELSE trim(city) END,
       CASE WHEN region IS NULL OR trim(region) IN ('', 'NULL') THEN NULL ELSE trim(region) END,
       CASE WHEN postalCode IS NULL OR trim(postalCode) IN ('', 'NULL') THEN NULL ELSE trim(postalCode) END,
       CASE WHEN country IS NULL OR trim(country) IN ('', 'NULL') THEN NULL ELSE trim(country) END,
       CASE WHEN phone IS NULL OR trim(phone) IN ('', 'NULL') THEN NULL ELSE trim(phone) END,
       CASE WHEN fax IS NULL OR trim(fax) IN ('', 'NULL') THEN NULL ELSE trim(fax) END
FROM TXT_CUSTOMERS
WHERE EXISTS (SELECT 1 FROM DQM_DECISIONES d WHERE d.ingesta = (SELECT ingesta FROM DQM_CONTEXTO)
              AND d.etapa = 'INGESTA' AND d.tabla = 'customers' AND d.decision = 'ACEPTADA')
  AND fila NOT IN (SELECT e.fila FROM DQM_ERRORES e WHERE e.ingesta = (SELECT ingesta FROM DQM_CONTEXTO)
                   AND e.proposito = 'filtro' AND e.tabla = 'customers' AND e.fila IS NOT NULL);

INSERT INTO TMP_EMPLOYEES
SELECT CAST(CASE WHEN employeeID IS NULL OR trim(employeeID) IN ('', 'NULL') THEN NULL ELSE trim(employeeID) END AS INTEGER),
       CASE WHEN lastName IS NULL OR trim(lastName) IN ('', 'NULL') THEN NULL ELSE trim(lastName) END,
       CASE WHEN firstName IS NULL OR trim(firstName) IN ('', 'NULL') THEN NULL ELSE trim(firstName) END,
       CASE WHEN title IS NULL OR trim(title) IN ('', 'NULL') THEN NULL ELSE trim(title) END,
       CASE WHEN titleOfCourtesy IS NULL OR trim(titleOfCourtesy) IN ('', 'NULL') THEN NULL ELSE trim(titleOfCourtesy) END,
       datetime(CASE WHEN birthDate IS NULL OR trim(birthDate) IN ('', 'NULL') THEN NULL ELSE trim(birthDate) END),
       datetime(CASE WHEN hireDate IS NULL OR trim(hireDate) IN ('', 'NULL') THEN NULL ELSE trim(hireDate) END),
       CASE WHEN address IS NULL OR trim(address) IN ('', 'NULL') THEN NULL ELSE trim(address) END,
       CASE WHEN city IS NULL OR trim(city) IN ('', 'NULL') THEN NULL ELSE trim(city) END,
       CASE WHEN region IS NULL OR trim(region) IN ('', 'NULL') THEN NULL ELSE trim(region) END,
       CASE WHEN postalCode IS NULL OR trim(postalCode) IN ('', 'NULL') THEN NULL ELSE trim(postalCode) END,
       CASE WHEN country IS NULL OR trim(country) IN ('', 'NULL') THEN NULL ELSE trim(country) END,
       CASE WHEN homePhone IS NULL OR trim(homePhone) IN ('', 'NULL') THEN NULL ELSE trim(homePhone) END,
       CASE WHEN extension IS NULL OR trim(extension) IN ('', 'NULL') THEN NULL ELSE trim(extension) END,
       CASE WHEN photo IS NULL OR trim(photo) IN ('', 'NULL') THEN NULL ELSE trim(photo) END,
       CASE WHEN notes IS NULL OR trim(notes) IN ('', 'NULL') THEN NULL ELSE trim(notes) END,
       CAST(CASE WHEN reportsTo IS NULL OR trim(reportsTo) IN ('', 'NULL') THEN NULL ELSE trim(reportsTo) END AS INTEGER),
       CASE WHEN photoPath IS NULL OR trim(photoPath) IN ('', 'NULL') THEN NULL ELSE trim(photoPath) END
FROM TXT_EMPLOYEES
WHERE EXISTS (SELECT 1 FROM DQM_DECISIONES d WHERE d.ingesta = (SELECT ingesta FROM DQM_CONTEXTO)
              AND d.etapa = 'INGESTA' AND d.tabla = 'employees' AND d.decision = 'ACEPTADA')
  AND fila NOT IN (SELECT e.fila FROM DQM_ERRORES e WHERE e.ingesta = (SELECT ingesta FROM DQM_CONTEXTO)
                   AND e.proposito = 'filtro' AND e.tabla = 'employees' AND e.fila IS NOT NULL);

INSERT INTO TMP_EMPLOYEE_TERRITORIES
SELECT CAST(CASE WHEN employeeid IS NULL OR trim(employeeid) IN ('', 'NULL') THEN NULL ELSE trim(employeeid) END AS INTEGER),
       CASE WHEN territoryid IS NULL OR trim(territoryid) IN ('', 'NULL') THEN NULL ELSE trim(territoryid) END
FROM TXT_EMPLOYEE_TERRITORIES
WHERE EXISTS (SELECT 1 FROM DQM_DECISIONES d WHERE d.ingesta = (SELECT ingesta FROM DQM_CONTEXTO)
              AND d.etapa = 'INGESTA' AND d.tabla = 'employee_territories' AND d.decision = 'ACEPTADA')
  AND fila NOT IN (SELECT e.fila FROM DQM_ERRORES e WHERE e.ingesta = (SELECT ingesta FROM DQM_CONTEXTO)
                   AND e.proposito = 'filtro' AND e.tabla = 'employee_territories' AND e.fila IS NOT NULL);

INSERT INTO TMP_ORDER_DETAILS
SELECT CAST(CASE WHEN orderID IS NULL OR trim(orderID) IN ('', 'NULL') THEN NULL ELSE trim(orderID) END AS INTEGER),
       CAST(CASE WHEN productID IS NULL OR trim(productID) IN ('', 'NULL') THEN NULL ELSE trim(productID) END AS INTEGER),
       CAST(CASE WHEN unitPrice IS NULL OR trim(unitPrice) IN ('', 'NULL') THEN NULL ELSE trim(unitPrice) END AS REAL),
       CAST(CASE WHEN quantity IS NULL OR trim(quantity) IN ('', 'NULL') THEN NULL ELSE trim(quantity) END AS INTEGER),
       CAST(CASE WHEN discount IS NULL OR trim(discount) IN ('', 'NULL') THEN NULL ELSE trim(discount) END AS REAL)
FROM TXT_ORDER_DETAILS
WHERE EXISTS (SELECT 1 FROM DQM_DECISIONES d WHERE d.ingesta = (SELECT ingesta FROM DQM_CONTEXTO)
              AND d.etapa = 'INGESTA' AND d.tabla = 'order_details' AND d.decision = 'ACEPTADA')
  AND fila NOT IN (SELECT e.fila FROM DQM_ERRORES e WHERE e.ingesta = (SELECT ingesta FROM DQM_CONTEXTO)
                   AND e.proposito = 'filtro' AND e.tabla = 'order_details' AND e.fila IS NOT NULL);

INSERT INTO TMP_ORDERS
SELECT CAST(CASE WHEN orderID IS NULL OR trim(orderID) IN ('', 'NULL') THEN NULL ELSE trim(orderID) END AS INTEGER),
       CASE WHEN customerID IS NULL OR trim(customerID) IN ('', 'NULL') THEN NULL ELSE trim(customerID) END,
       CAST(CASE WHEN employeeID IS NULL OR trim(employeeID) IN ('', 'NULL') THEN NULL ELSE trim(employeeID) END AS INTEGER),
       datetime(CASE WHEN orderDate IS NULL OR trim(orderDate) IN ('', 'NULL') THEN NULL ELSE trim(orderDate) END),
       datetime(CASE WHEN requiredDate IS NULL OR trim(requiredDate) IN ('', 'NULL') THEN NULL ELSE trim(requiredDate) END),
       datetime(CASE WHEN shippedDate IS NULL OR trim(shippedDate) IN ('', 'NULL') THEN NULL ELSE trim(shippedDate) END),
       CAST(CASE WHEN shipVia IS NULL OR trim(shipVia) IN ('', 'NULL') THEN NULL ELSE trim(shipVia) END AS INTEGER),
       CAST(CASE WHEN freight IS NULL OR trim(freight) IN ('', 'NULL') THEN NULL ELSE trim(freight) END AS REAL),
       CASE WHEN shipName IS NULL OR trim(shipName) IN ('', 'NULL') THEN NULL ELSE trim(shipName) END,
       CASE WHEN shipAddress IS NULL OR trim(shipAddress) IN ('', 'NULL') THEN NULL ELSE trim(shipAddress) END,
       CASE WHEN shipCity IS NULL OR trim(shipCity) IN ('', 'NULL') THEN NULL ELSE trim(shipCity) END,
       CASE WHEN shipRegion IS NULL OR trim(shipRegion) IN ('', 'NULL') THEN NULL ELSE trim(shipRegion) END,
       CASE WHEN shipPostalCode IS NULL OR trim(shipPostalCode) IN ('', 'NULL') THEN NULL ELSE trim(shipPostalCode) END,
       CASE WHEN shipCountry IS NULL OR trim(shipCountry) IN ('', 'NULL') THEN NULL ELSE trim(shipCountry) END
FROM TXT_ORDERS
WHERE EXISTS (SELECT 1 FROM DQM_DECISIONES d WHERE d.ingesta = (SELECT ingesta FROM DQM_CONTEXTO)
              AND d.etapa = 'INGESTA' AND d.tabla = 'orders' AND d.decision = 'ACEPTADA')
  AND fila NOT IN (SELECT e.fila FROM DQM_ERRORES e WHERE e.ingesta = (SELECT ingesta FROM DQM_CONTEXTO)
                   AND e.proposito = 'filtro' AND e.tabla = 'orders' AND e.fila IS NOT NULL);

INSERT INTO TMP_PRODUCTS
SELECT CAST(CASE WHEN productID IS NULL OR trim(productID) IN ('', 'NULL') THEN NULL ELSE trim(productID) END AS INTEGER),
       CASE WHEN productName IS NULL OR trim(productName) IN ('', 'NULL') THEN NULL ELSE trim(productName) END,
       CAST(CASE WHEN supplierID IS NULL OR trim(supplierID) IN ('', 'NULL') THEN NULL ELSE trim(supplierID) END AS INTEGER),
       CAST(CASE WHEN categoryID IS NULL OR trim(categoryID) IN ('', 'NULL') THEN NULL ELSE trim(categoryID) END AS INTEGER),
       CASE WHEN quantityPerUnit IS NULL OR trim(quantityPerUnit) IN ('', 'NULL') THEN NULL ELSE trim(quantityPerUnit) END,
       CAST(CASE WHEN unitPrice IS NULL OR trim(unitPrice) IN ('', 'NULL') THEN NULL ELSE trim(unitPrice) END AS REAL),
       CAST(CASE WHEN unitsInStock IS NULL OR trim(unitsInStock) IN ('', 'NULL') THEN NULL ELSE trim(unitsInStock) END AS INTEGER),
       CAST(CASE WHEN unitsOnOrder IS NULL OR trim(unitsOnOrder) IN ('', 'NULL') THEN NULL ELSE trim(unitsOnOrder) END AS INTEGER),
       CAST(CASE WHEN reorderLevel IS NULL OR trim(reorderLevel) IN ('', 'NULL') THEN NULL ELSE trim(reorderLevel) END AS INTEGER),
       (CASE WHEN discontinued IS NULL OR trim(discontinued) IN ('', 'NULL') THEN NULL ELSE trim(discontinued) END = '1')
FROM TXT_PRODUCTS
WHERE EXISTS (SELECT 1 FROM DQM_DECISIONES d WHERE d.ingesta = (SELECT ingesta FROM DQM_CONTEXTO)
              AND d.etapa = 'INGESTA' AND d.tabla = 'products' AND d.decision = 'ACEPTADA')
  AND fila NOT IN (SELECT e.fila FROM DQM_ERRORES e WHERE e.ingesta = (SELECT ingesta FROM DQM_CONTEXTO)
                   AND e.proposito = 'filtro' AND e.tabla = 'products' AND e.fila IS NOT NULL);

INSERT INTO TMP_REGIONS
SELECT CAST(CASE WHEN regionid IS NULL OR trim(regionid) IN ('', 'NULL') THEN NULL ELSE trim(regionid) END AS INTEGER),
       CASE WHEN regiondescription IS NULL OR trim(regiondescription) IN ('', 'NULL') THEN NULL ELSE trim(regiondescription) END
FROM TXT_REGIONS
WHERE EXISTS (SELECT 1 FROM DQM_DECISIONES d WHERE d.ingesta = (SELECT ingesta FROM DQM_CONTEXTO)
              AND d.etapa = 'INGESTA' AND d.tabla = 'regions' AND d.decision = 'ACEPTADA')
  AND fila NOT IN (SELECT e.fila FROM DQM_ERRORES e WHERE e.ingesta = (SELECT ingesta FROM DQM_CONTEXTO)
                   AND e.proposito = 'filtro' AND e.tabla = 'regions' AND e.fila IS NOT NULL);

INSERT INTO TMP_SHIPPERS
SELECT CAST(CASE WHEN shipperid IS NULL OR trim(shipperid) IN ('', 'NULL') THEN NULL ELSE trim(shipperid) END AS INTEGER),
       CASE WHEN companyname IS NULL OR trim(companyname) IN ('', 'NULL') THEN NULL ELSE trim(companyname) END,
       CASE WHEN phone IS NULL OR trim(phone) IN ('', 'NULL') THEN NULL ELSE trim(phone) END
FROM TXT_SHIPPERS
WHERE EXISTS (SELECT 1 FROM DQM_DECISIONES d WHERE d.ingesta = (SELECT ingesta FROM DQM_CONTEXTO)
              AND d.etapa = 'INGESTA' AND d.tabla = 'shippers' AND d.decision = 'ACEPTADA')
  AND fila NOT IN (SELECT e.fila FROM DQM_ERRORES e WHERE e.ingesta = (SELECT ingesta FROM DQM_CONTEXTO)
                   AND e.proposito = 'filtro' AND e.tabla = 'shippers' AND e.fila IS NOT NULL);

INSERT INTO TMP_SUPPLIERS
SELECT CAST(CASE WHEN supplierID IS NULL OR trim(supplierID) IN ('', 'NULL') THEN NULL ELSE trim(supplierID) END AS INTEGER),
       CASE WHEN companyName IS NULL OR trim(companyName) IN ('', 'NULL') THEN NULL ELSE trim(companyName) END,
       CASE WHEN contactName IS NULL OR trim(contactName) IN ('', 'NULL') THEN NULL ELSE trim(contactName) END,
       CASE WHEN contactTitle IS NULL OR trim(contactTitle) IN ('', 'NULL') THEN NULL ELSE trim(contactTitle) END,
       CASE WHEN address IS NULL OR trim(address) IN ('', 'NULL') THEN NULL ELSE trim(address) END,
       CASE WHEN city IS NULL OR trim(city) IN ('', 'NULL') THEN NULL ELSE trim(city) END,
       CASE WHEN region IS NULL OR trim(region) IN ('', 'NULL') THEN NULL ELSE trim(region) END,
       CASE WHEN postalCode IS NULL OR trim(postalCode) IN ('', 'NULL') THEN NULL ELSE trim(postalCode) END,
       CASE WHEN country IS NULL OR trim(country) IN ('', 'NULL') THEN NULL ELSE trim(country) END,
       CASE WHEN phone IS NULL OR trim(phone) IN ('', 'NULL') THEN NULL ELSE trim(phone) END,
       CASE WHEN fax IS NULL OR trim(fax) IN ('', 'NULL') THEN NULL ELSE trim(fax) END,
       CASE WHEN homePage IS NULL OR trim(homePage) IN ('', 'NULL') THEN NULL ELSE trim(homePage) END
FROM TXT_SUPPLIERS
WHERE EXISTS (SELECT 1 FROM DQM_DECISIONES d WHERE d.ingesta = (SELECT ingesta FROM DQM_CONTEXTO)
              AND d.etapa = 'INGESTA' AND d.tabla = 'suppliers' AND d.decision = 'ACEPTADA')
  AND fila NOT IN (SELECT e.fila FROM DQM_ERRORES e WHERE e.ingesta = (SELECT ingesta FROM DQM_CONTEXTO)
                   AND e.proposito = 'filtro' AND e.tabla = 'suppliers' AND e.fila IS NOT NULL);

INSERT INTO TMP_TERRITORIES
SELECT CASE WHEN territoryid IS NULL OR trim(territoryid) IN ('', 'NULL') THEN NULL ELSE trim(territoryid) END,
       CASE WHEN territorydescription IS NULL OR trim(territorydescription) IN ('', 'NULL') THEN NULL ELSE trim(territorydescription) END,
       CAST(CASE WHEN regionid IS NULL OR trim(regionid) IN ('', 'NULL') THEN NULL ELSE trim(regionid) END AS INTEGER)
FROM TXT_TERRITORIES
WHERE EXISTS (SELECT 1 FROM DQM_DECISIONES d WHERE d.ingesta = (SELECT ingesta FROM DQM_CONTEXTO)
              AND d.etapa = 'INGESTA' AND d.tabla = 'territories' AND d.decision = 'ACEPTADA')
  AND fila NOT IN (SELECT e.fila FROM DQM_ERRORES e WHERE e.ingesta = (SELECT ingesta FROM DQM_CONTEXTO)
                   AND e.proposito = 'filtro' AND e.tabla = 'territories' AND e.fila IS NOT NULL);

-- Huella: filas leídas de TXT_, escritas en TMP_ y rechazadas por error residual (solo tablas con datos).
INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), '1_6_tmp.sql', 'TXT_' || upper(t), 'TMP_' || upper(t), 'CARGA', l, e,
       (SELECT count(DISTINCT fila) FROM DQM_ERRORES
        WHERE ingesta = (SELECT ingesta FROM DQM_CONTEXTO) AND proposito = 'filtro' AND tabla = t)
FROM (
              SELECT 'categories' t, (SELECT count(*) FROM TXT_CATEGORIES) l, (SELECT count(*) FROM TMP_CATEGORIES) e
    UNION ALL SELECT 'customers', (SELECT count(*) FROM TXT_CUSTOMERS), (SELECT count(*) FROM TMP_CUSTOMERS)
    UNION ALL SELECT 'employees', (SELECT count(*) FROM TXT_EMPLOYEES), (SELECT count(*) FROM TMP_EMPLOYEES)
    UNION ALL SELECT 'employee_territories', (SELECT count(*) FROM TXT_EMPLOYEE_TERRITORIES), (SELECT count(*) FROM TMP_EMPLOYEE_TERRITORIES)
    UNION ALL SELECT 'order_details', (SELECT count(*) FROM TXT_ORDER_DETAILS), (SELECT count(*) FROM TMP_ORDER_DETAILS)
    UNION ALL SELECT 'orders', (SELECT count(*) FROM TXT_ORDERS), (SELECT count(*) FROM TMP_ORDERS)
    UNION ALL SELECT 'products', (SELECT count(*) FROM TXT_PRODUCTS), (SELECT count(*) FROM TMP_PRODUCTS)
    UNION ALL SELECT 'regions', (SELECT count(*) FROM TXT_REGIONS), (SELECT count(*) FROM TMP_REGIONS)
    UNION ALL SELECT 'shippers', (SELECT count(*) FROM TXT_SHIPPERS), (SELECT count(*) FROM TMP_SHIPPERS)
    UNION ALL SELECT 'suppliers', (SELECT count(*) FROM TXT_SUPPLIERS), (SELECT count(*) FROM TMP_SUPPLIERS)
    UNION ALL SELECT 'territories', (SELECT count(*) FROM TXT_TERRITORIES), (SELECT count(*) FROM TMP_TERRITORIES)
)
WHERE l > 0;

INSERT INTO MET_DESCRIPCIONES (tabla, campo, capa, descripcion)
SELECT column1, column2, column3, column4 FROM (VALUES
    ('TMP_CATEGORIES','*','Temporal tipada','categories con tipos del DER, validada'),
    ('TMP_CUSTOMERS','*','Temporal tipada','customers con tipos del DER, validada y corregida'),
    ('TMP_EMPLOYEES','*','Temporal tipada','employees con tipos del DER, validada'),
    ('TMP_EMPLOYEE_TERRITORIES','*','Temporal tipada','employee_territories con tipos del DER, validada'),
    ('TMP_ORDER_DETAILS','*','Temporal tipada','order_details con tipos del DER, validada'),
    ('TMP_ORDERS','*','Temporal tipada','orders con tipos del DER, validada y corregida'),
    ('TMP_PRODUCTS','*','Temporal tipada','products con tipos del DER, validada'),
    ('TMP_REGIONS','*','Temporal tipada','regions con tipos del DER, validada'),
    ('TMP_SHIPPERS','*','Temporal tipada','shippers con tipos del DER, validada'),
    ('TMP_SUPPLIERS','*','Temporal tipada','suppliers con tipos del DER, validada'),
    ('TMP_TERRITORIES','*','Temporal tipada','territories con tipos del DER, validada')) t
WHERE NOT EXISTS (SELECT 1 FROM MET_DESCRIPCIONES m WHERE m.tabla = t.column1 AND m.campo = t.column2);

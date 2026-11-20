-- Etapa: 1 · Adquisición (pasos 3b y 3g)
-- Descripción: Crea las tablas TMP_ con los tipos del DER y clave primaria, y pasa a ellas las TXT_ aceptadas por los controles de ingesta, sin las filas que conservan un error (procesamiento parcial).

-- nn(x): el texto 'NULL' o vacío del origen pasa a NULL (LEDGER H2).
CREATE OR REPLACE MACRO nn(x) AS CASE WHEN x IS NULL OR trim(x) IN ('', 'NULL') THEN NULL ELSE trim(x) END;
-- acepta(t): la tabla t pasó los controles de ingesta de la ingesta en curso.
CREATE OR REPLACE MACRO acepta(t) AS EXISTS (
    SELECT 1 FROM DQM_DECISIONES d
    WHERE d.ingesta = (SELECT ingesta FROM DQM_CONTEXTO) AND d.etapa = 'INGESTA'
      AND d.tabla = t AND d.decision = 'ACEPTADA');

-- rechazada(t, f): la fila f de la tabla t conserva un error después de corregir. No pasa
-- a TMP_ y queda registrada en DQM_ERRORES (momento 'despues'): procesamiento parcial.
CREATE OR REPLACE MACRO rechazada(t, f) AS f IN (
    SELECT e.fila FROM DQM_ERRORES e
    WHERE e.ingesta = (SELECT ingesta FROM DQM_CONTEXTO) AND e.momento = 'despues' AND e.tabla = t);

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
SELECT CAST(nn(categoryID) AS INTEGER), nn(categoryName), nn(description), from_hex(substr(nn(picture), 3))
FROM TXT_CATEGORIES WHERE acepta('categories') AND NOT rechazada('categories', fila);

INSERT INTO TMP_CUSTOMERS
SELECT nn(customerID), nn(companyName), nn(contactName), nn(contactTitle), nn(address), nn(city), nn(region),
       nn(postalCode), nn(country), nn(phone), nn(fax)
FROM TXT_CUSTOMERS WHERE acepta('customers') AND NOT rechazada('customers', fila);

INSERT INTO TMP_EMPLOYEES
SELECT CAST(nn(employeeID) AS INTEGER), nn(lastName), nn(firstName), nn(title), nn(titleOfCourtesy),
       CAST(nn(birthDate) AS TIMESTAMP), CAST(nn(hireDate) AS TIMESTAMP), nn(address), nn(city), nn(region),
       nn(postalCode), nn(country), nn(homePhone), nn(extension), from_hex(substr(nn(photo), 3)), nn(notes),
       CAST(nn(reportsTo) AS INTEGER), nn(photoPath)
FROM TXT_EMPLOYEES WHERE acepta('employees') AND NOT rechazada('employees', fila);

INSERT INTO TMP_EMPLOYEE_TERRITORIES
SELECT CAST(nn(employeeid) AS INTEGER), nn(territoryid)
FROM TXT_EMPLOYEE_TERRITORIES WHERE acepta('employee_territories') AND NOT rechazada('employee_territories', fila);

INSERT INTO TMP_ORDER_DETAILS
SELECT CAST(nn(orderID) AS INTEGER), CAST(nn(productID) AS INTEGER), CAST(nn(unitPrice) AS DECIMAL(10, 2)),
       CAST(nn(quantity) AS INTEGER), CAST(nn(discount) AS DECIMAL(4, 2))
FROM TXT_ORDER_DETAILS WHERE acepta('order_details') AND NOT rechazada('order_details', fila);

INSERT INTO TMP_ORDERS
SELECT CAST(nn(orderID) AS INTEGER), nn(customerID), CAST(nn(employeeID) AS INTEGER),
       CAST(nn(orderDate) AS TIMESTAMP), CAST(nn(requiredDate) AS TIMESTAMP), CAST(nn(shippedDate) AS TIMESTAMP),
       CAST(nn(shipVia) AS INTEGER), CAST(nn(freight) AS DECIMAL(10, 2)), nn(shipName), nn(shipAddress), nn(shipCity),
       nn(shipRegion), nn(shipPostalCode), nn(shipCountry)
FROM TXT_ORDERS WHERE acepta('orders') AND NOT rechazada('orders', fila);

INSERT INTO TMP_PRODUCTS
SELECT CAST(nn(productID) AS INTEGER), nn(productName), CAST(nn(supplierID) AS INTEGER), CAST(nn(categoryID) AS INTEGER),
       nn(quantityPerUnit), CAST(nn(unitPrice) AS DECIMAL(10, 2)), CAST(nn(unitsInStock) AS INTEGER),
       CAST(nn(unitsOnOrder) AS INTEGER), CAST(nn(reorderLevel) AS INTEGER), nn(discontinued) = '1'
FROM TXT_PRODUCTS WHERE acepta('products') AND NOT rechazada('products', fila);

INSERT INTO TMP_REGIONS
SELECT CAST(nn(regionid) AS INTEGER), nn(regiondescription) FROM TXT_REGIONS WHERE acepta('regions') AND NOT rechazada('regions', fila);

INSERT INTO TMP_SHIPPERS
SELECT CAST(nn(shipperid) AS INTEGER), nn(companyname), nn(phone) FROM TXT_SHIPPERS WHERE acepta('shippers') AND NOT rechazada('shippers', fila);

INSERT INTO TMP_SUPPLIERS
SELECT CAST(nn(supplierID) AS INTEGER), nn(companyName), nn(contactName), nn(contactTitle), nn(address), nn(city),
       nn(region), nn(postalCode), nn(country), nn(phone), nn(fax), nn(homePage)
FROM TXT_SUPPLIERS WHERE acepta('suppliers') AND NOT rechazada('suppliers', fila);

INSERT INTO TMP_TERRITORIES
SELECT nn(territoryid), nn(territorydescription), CAST(nn(regionid) AS INTEGER)
FROM TXT_TERRITORIES WHERE acepta('territories') AND NOT rechazada('territories', fila);

-- Huella: filas leídas de TXT_, escritas en TMP_ y rechazadas por error residual (solo tablas con datos).
INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), '15_tmp.sql', 'TXT_' || upper(t), 'TMP_' || upper(t), 'CARGA', l, e,
       (SELECT count(DISTINCT fila) FROM DQM_ERRORES
        WHERE ingesta = (SELECT ingesta FROM DQM_CONTEXTO) AND momento = 'despues' AND tabla = t)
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

INSERT INTO MET_DESCRIPCIONES
SELECT * FROM (VALUES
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
    ('TMP_TERRITORIES','*','Temporal tipada','territories con tipos del DER, validada')) t(a, b, c, d)
WHERE NOT EXISTS (SELECT 1 FROM MET_DESCRIPCIONES m WHERE m.tabla = t.a AND m.campo = t.b);

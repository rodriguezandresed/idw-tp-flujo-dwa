-- Etapa: 1 · Adquisición (pasos 1 a 3c)
-- Descripción: Fija la Ingesta1, crea las tablas TXT_ (todos los campos en texto) y registra en MET_ARCHIVOS los CSV de Ingesta1 que run.py baja a cada una.

UPDATE DQM_CONTEXTO SET ingesta = 1, inicio = current_timestamp;

-- Paso 3a. Tablas TXT_: mismos campos que el CSV, todos VARCHAR.
-- 'fila' es el número de línea del CSV: permite señalar el registro con error.
CREATE TABLE TXT_CATEGORIES (fila INTEGER, categoryID VARCHAR, categoryName VARCHAR, description VARCHAR, picture VARCHAR);
CREATE TABLE TXT_CUSTOMERS (fila INTEGER, customerID VARCHAR, companyName VARCHAR, contactName VARCHAR, contactTitle VARCHAR,
    address VARCHAR, city VARCHAR, region VARCHAR, postalCode VARCHAR, country VARCHAR, phone VARCHAR, fax VARCHAR);
CREATE TABLE TXT_EMPLOYEES (fila INTEGER, employeeID VARCHAR, lastName VARCHAR, firstName VARCHAR, title VARCHAR,
    titleOfCourtesy VARCHAR, birthDate VARCHAR, hireDate VARCHAR, address VARCHAR, city VARCHAR, region VARCHAR,
    postalCode VARCHAR, country VARCHAR, homePhone VARCHAR, extension VARCHAR, photo VARCHAR, notes VARCHAR,
    reportsTo VARCHAR, photoPath VARCHAR);
CREATE TABLE TXT_EMPLOYEE_TERRITORIES (fila INTEGER, employeeid VARCHAR, territoryid VARCHAR);
CREATE TABLE TXT_ORDER_DETAILS (fila INTEGER, orderID VARCHAR, productID VARCHAR, unitPrice VARCHAR, quantity VARCHAR, discount VARCHAR);
CREATE TABLE TXT_ORDERS (fila INTEGER, orderID VARCHAR, customerID VARCHAR, employeeID VARCHAR, orderDate VARCHAR,
    requiredDate VARCHAR, shippedDate VARCHAR, shipVia VARCHAR, freight VARCHAR, shipName VARCHAR, shipAddress VARCHAR,
    shipCity VARCHAR, shipRegion VARCHAR, shipPostalCode VARCHAR, shipCountry VARCHAR);
CREATE TABLE TXT_PRODUCTS (fila INTEGER, productID VARCHAR, productName VARCHAR, supplierID VARCHAR, categoryID VARCHAR,
    quantityPerUnit VARCHAR, unitPrice VARCHAR, unitsInStock VARCHAR, unitsOnOrder VARCHAR, reorderLevel VARCHAR,
    discontinued VARCHAR);
CREATE TABLE TXT_REGIONS (fila INTEGER, regionid VARCHAR, regiondescription VARCHAR);
CREATE TABLE TXT_SHIPPERS (fila INTEGER, shipperid VARCHAR, companyname VARCHAR, phone VARCHAR);
CREATE TABLE TXT_SUPPLIERS (fila INTEGER, supplierID VARCHAR, companyName VARCHAR, contactName VARCHAR, contactTitle VARCHAR,
    address VARCHAR, city VARCHAR, region VARCHAR, postalCode VARCHAR, country VARCHAR, phone VARCHAR, fax VARCHAR,
    homePage VARCHAR);
CREATE TABLE TXT_TERRITORIES (fila INTEGER, territoryid VARCHAR, territorydescription VARCHAR, regionid VARCHAR);
CREATE TABLE TXT_BAJAS (fila INTEGER, tabla VARCHAR, clave VARCHAR);

-- Paso 3c. Archivos de la Ingesta1 y su tabla TXT_. Separador por archivo: customers y orders usan ';'.
-- SQLite no lee CSV desde SQL: al terminar este script, run.py baja cada archivo a su TXT_
-- (texto tal como viene, 'fila' = número de línea) y deja la huella en DQM_PROCESOS.
-- bajas.csv es opcional: ninguna ingesta de la cátedra lo trae.
INSERT INTO MET_ARCHIVOS (ingesta, archivo, separador, tabla_txt, opcional) VALUES
(1, 'Datos-20261119/ingesta1/ingesta1/categories.csv', ',', 'TXT_CATEGORIES', 0),
(1, 'Datos-20261119/ingesta1/ingesta1/customers.csv', ';', 'TXT_CUSTOMERS', 0),
(1, 'Datos-20261119/ingesta1/ingesta1/employees.csv', ',', 'TXT_EMPLOYEES', 0),
(1, 'Datos-20261119/ingesta1/ingesta1/employee_territories.csv', ',', 'TXT_EMPLOYEE_TERRITORIES', 0),
(1, 'Datos-20261119/ingesta1/ingesta1/order_details.csv', ',', 'TXT_ORDER_DETAILS', 0),
(1, 'Datos-20261119/ingesta1/ingesta1/orders.csv', ';', 'TXT_ORDERS', 0),
(1, 'Datos-20261119/ingesta1/ingesta1/products.csv', ',', 'TXT_PRODUCTS', 0),
(1, 'Datos-20261119/ingesta1/ingesta1/regions.csv', ',', 'TXT_REGIONS', 0),
(1, 'Datos-20261119/ingesta1/ingesta1/shippers.csv', ',', 'TXT_SHIPPERS', 0),
(1, 'Datos-20261119/ingesta1/ingesta1/suppliers.csv', ',', 'TXT_SUPPLIERS', 0),
(1, 'Datos-20261119/ingesta1/ingesta1/territories.csv', ',', 'TXT_TERRITORIES', 0),
(1, 'Datos-20261119/ingesta1/ingesta1/bajas.csv', ',', 'TXT_BAJAS', 1);

-- Vista larga: una fila por (tabla, fila, campo, valor) de todas las TXT_.
-- Es la base de los scripts genéricos de perfilado, validación y corrección.
CREATE VIEW V_TXT_LARGO AS
SELECT 'categories' AS tabla, fila, 'categoryID' AS campo, coalesce(categoryID, '') AS valor FROM TXT_CATEGORIES
UNION ALL SELECT 'categories' AS tabla, fila, 'categoryName' AS campo, coalesce(categoryName, '') AS valor FROM TXT_CATEGORIES
UNION ALL SELECT 'categories' AS tabla, fila, 'description' AS campo, coalesce(description, '') AS valor FROM TXT_CATEGORIES
UNION ALL SELECT 'categories' AS tabla, fila, 'picture' AS campo, coalesce(picture, '') AS valor FROM TXT_CATEGORIES
UNION ALL SELECT 'customers' AS tabla, fila, 'customerID' AS campo, coalesce(customerID, '') AS valor FROM TXT_CUSTOMERS
UNION ALL SELECT 'customers' AS tabla, fila, 'companyName' AS campo, coalesce(companyName, '') AS valor FROM TXT_CUSTOMERS
UNION ALL SELECT 'customers' AS tabla, fila, 'contactName' AS campo, coalesce(contactName, '') AS valor FROM TXT_CUSTOMERS
UNION ALL SELECT 'customers' AS tabla, fila, 'contactTitle' AS campo, coalesce(contactTitle, '') AS valor FROM TXT_CUSTOMERS
UNION ALL SELECT 'customers' AS tabla, fila, 'address' AS campo, coalesce(address, '') AS valor FROM TXT_CUSTOMERS
UNION ALL SELECT 'customers' AS tabla, fila, 'city' AS campo, coalesce(city, '') AS valor FROM TXT_CUSTOMERS
UNION ALL SELECT 'customers' AS tabla, fila, 'region' AS campo, coalesce(region, '') AS valor FROM TXT_CUSTOMERS
UNION ALL SELECT 'customers' AS tabla, fila, 'postalCode' AS campo, coalesce(postalCode, '') AS valor FROM TXT_CUSTOMERS
UNION ALL SELECT 'customers' AS tabla, fila, 'country' AS campo, coalesce(country, '') AS valor FROM TXT_CUSTOMERS
UNION ALL SELECT 'customers' AS tabla, fila, 'phone' AS campo, coalesce(phone, '') AS valor FROM TXT_CUSTOMERS
UNION ALL SELECT 'customers' AS tabla, fila, 'fax' AS campo, coalesce(fax, '') AS valor FROM TXT_CUSTOMERS
UNION ALL SELECT 'employees' AS tabla, fila, 'employeeID' AS campo, coalesce(employeeID, '') AS valor FROM TXT_EMPLOYEES
UNION ALL SELECT 'employees' AS tabla, fila, 'lastName' AS campo, coalesce(lastName, '') AS valor FROM TXT_EMPLOYEES
UNION ALL SELECT 'employees' AS tabla, fila, 'firstName' AS campo, coalesce(firstName, '') AS valor FROM TXT_EMPLOYEES
UNION ALL SELECT 'employees' AS tabla, fila, 'title' AS campo, coalesce(title, '') AS valor FROM TXT_EMPLOYEES
UNION ALL SELECT 'employees' AS tabla, fila, 'titleOfCourtesy' AS campo, coalesce(titleOfCourtesy, '') AS valor FROM TXT_EMPLOYEES
UNION ALL SELECT 'employees' AS tabla, fila, 'birthDate' AS campo, coalesce(birthDate, '') AS valor FROM TXT_EMPLOYEES
UNION ALL SELECT 'employees' AS tabla, fila, 'hireDate' AS campo, coalesce(hireDate, '') AS valor FROM TXT_EMPLOYEES
UNION ALL SELECT 'employees' AS tabla, fila, 'address' AS campo, coalesce(address, '') AS valor FROM TXT_EMPLOYEES
UNION ALL SELECT 'employees' AS tabla, fila, 'city' AS campo, coalesce(city, '') AS valor FROM TXT_EMPLOYEES
UNION ALL SELECT 'employees' AS tabla, fila, 'region' AS campo, coalesce(region, '') AS valor FROM TXT_EMPLOYEES
UNION ALL SELECT 'employees' AS tabla, fila, 'postalCode' AS campo, coalesce(postalCode, '') AS valor FROM TXT_EMPLOYEES
UNION ALL SELECT 'employees' AS tabla, fila, 'country' AS campo, coalesce(country, '') AS valor FROM TXT_EMPLOYEES
UNION ALL SELECT 'employees' AS tabla, fila, 'homePhone' AS campo, coalesce(homePhone, '') AS valor FROM TXT_EMPLOYEES
UNION ALL SELECT 'employees' AS tabla, fila, 'extension' AS campo, coalesce(extension, '') AS valor FROM TXT_EMPLOYEES
UNION ALL SELECT 'employees' AS tabla, fila, 'photo' AS campo, coalesce(photo, '') AS valor FROM TXT_EMPLOYEES
UNION ALL SELECT 'employees' AS tabla, fila, 'notes' AS campo, coalesce(notes, '') AS valor FROM TXT_EMPLOYEES
UNION ALL SELECT 'employees' AS tabla, fila, 'reportsTo' AS campo, coalesce(reportsTo, '') AS valor FROM TXT_EMPLOYEES
UNION ALL SELECT 'employees' AS tabla, fila, 'photoPath' AS campo, coalesce(photoPath, '') AS valor FROM TXT_EMPLOYEES
UNION ALL SELECT 'employee_territories' AS tabla, fila, 'employeeid' AS campo, coalesce(employeeid, '') AS valor FROM TXT_EMPLOYEE_TERRITORIES
UNION ALL SELECT 'employee_territories' AS tabla, fila, 'territoryid' AS campo, coalesce(territoryid, '') AS valor FROM TXT_EMPLOYEE_TERRITORIES
UNION ALL SELECT 'order_details' AS tabla, fila, 'orderID' AS campo, coalesce(orderID, '') AS valor FROM TXT_ORDER_DETAILS
UNION ALL SELECT 'order_details' AS tabla, fila, 'productID' AS campo, coalesce(productID, '') AS valor FROM TXT_ORDER_DETAILS
UNION ALL SELECT 'order_details' AS tabla, fila, 'unitPrice' AS campo, coalesce(unitPrice, '') AS valor FROM TXT_ORDER_DETAILS
UNION ALL SELECT 'order_details' AS tabla, fila, 'quantity' AS campo, coalesce(quantity, '') AS valor FROM TXT_ORDER_DETAILS
UNION ALL SELECT 'order_details' AS tabla, fila, 'discount' AS campo, coalesce(discount, '') AS valor FROM TXT_ORDER_DETAILS
UNION ALL SELECT 'orders' AS tabla, fila, 'orderID' AS campo, coalesce(orderID, '') AS valor FROM TXT_ORDERS
UNION ALL SELECT 'orders' AS tabla, fila, 'customerID' AS campo, coalesce(customerID, '') AS valor FROM TXT_ORDERS
UNION ALL SELECT 'orders' AS tabla, fila, 'employeeID' AS campo, coalesce(employeeID, '') AS valor FROM TXT_ORDERS
UNION ALL SELECT 'orders' AS tabla, fila, 'orderDate' AS campo, coalesce(orderDate, '') AS valor FROM TXT_ORDERS
UNION ALL SELECT 'orders' AS tabla, fila, 'requiredDate' AS campo, coalesce(requiredDate, '') AS valor FROM TXT_ORDERS
UNION ALL SELECT 'orders' AS tabla, fila, 'shippedDate' AS campo, coalesce(shippedDate, '') AS valor FROM TXT_ORDERS
UNION ALL SELECT 'orders' AS tabla, fila, 'shipVia' AS campo, coalesce(shipVia, '') AS valor FROM TXT_ORDERS
UNION ALL SELECT 'orders' AS tabla, fila, 'freight' AS campo, coalesce(freight, '') AS valor FROM TXT_ORDERS
UNION ALL SELECT 'orders' AS tabla, fila, 'shipName' AS campo, coalesce(shipName, '') AS valor FROM TXT_ORDERS
UNION ALL SELECT 'orders' AS tabla, fila, 'shipAddress' AS campo, coalesce(shipAddress, '') AS valor FROM TXT_ORDERS
UNION ALL SELECT 'orders' AS tabla, fila, 'shipCity' AS campo, coalesce(shipCity, '') AS valor FROM TXT_ORDERS
UNION ALL SELECT 'orders' AS tabla, fila, 'shipRegion' AS campo, coalesce(shipRegion, '') AS valor FROM TXT_ORDERS
UNION ALL SELECT 'orders' AS tabla, fila, 'shipPostalCode' AS campo, coalesce(shipPostalCode, '') AS valor FROM TXT_ORDERS
UNION ALL SELECT 'orders' AS tabla, fila, 'shipCountry' AS campo, coalesce(shipCountry, '') AS valor FROM TXT_ORDERS
UNION ALL SELECT 'products' AS tabla, fila, 'productID' AS campo, coalesce(productID, '') AS valor FROM TXT_PRODUCTS
UNION ALL SELECT 'products' AS tabla, fila, 'productName' AS campo, coalesce(productName, '') AS valor FROM TXT_PRODUCTS
UNION ALL SELECT 'products' AS tabla, fila, 'supplierID' AS campo, coalesce(supplierID, '') AS valor FROM TXT_PRODUCTS
UNION ALL SELECT 'products' AS tabla, fila, 'categoryID' AS campo, coalesce(categoryID, '') AS valor FROM TXT_PRODUCTS
UNION ALL SELECT 'products' AS tabla, fila, 'quantityPerUnit' AS campo, coalesce(quantityPerUnit, '') AS valor FROM TXT_PRODUCTS
UNION ALL SELECT 'products' AS tabla, fila, 'unitPrice' AS campo, coalesce(unitPrice, '') AS valor FROM TXT_PRODUCTS
UNION ALL SELECT 'products' AS tabla, fila, 'unitsInStock' AS campo, coalesce(unitsInStock, '') AS valor FROM TXT_PRODUCTS
UNION ALL SELECT 'products' AS tabla, fila, 'unitsOnOrder' AS campo, coalesce(unitsOnOrder, '') AS valor FROM TXT_PRODUCTS
UNION ALL SELECT 'products' AS tabla, fila, 'reorderLevel' AS campo, coalesce(reorderLevel, '') AS valor FROM TXT_PRODUCTS
UNION ALL SELECT 'products' AS tabla, fila, 'discontinued' AS campo, coalesce(discontinued, '') AS valor FROM TXT_PRODUCTS
UNION ALL SELECT 'regions' AS tabla, fila, 'regionid' AS campo, coalesce(regionid, '') AS valor FROM TXT_REGIONS
UNION ALL SELECT 'regions' AS tabla, fila, 'regiondescription' AS campo, coalesce(regiondescription, '') AS valor FROM TXT_REGIONS
UNION ALL SELECT 'shippers' AS tabla, fila, 'shipperid' AS campo, coalesce(shipperid, '') AS valor FROM TXT_SHIPPERS
UNION ALL SELECT 'shippers' AS tabla, fila, 'companyname' AS campo, coalesce(companyname, '') AS valor FROM TXT_SHIPPERS
UNION ALL SELECT 'shippers' AS tabla, fila, 'phone' AS campo, coalesce(phone, '') AS valor FROM TXT_SHIPPERS
UNION ALL SELECT 'suppliers' AS tabla, fila, 'supplierID' AS campo, coalesce(supplierID, '') AS valor FROM TXT_SUPPLIERS
UNION ALL SELECT 'suppliers' AS tabla, fila, 'companyName' AS campo, coalesce(companyName, '') AS valor FROM TXT_SUPPLIERS
UNION ALL SELECT 'suppliers' AS tabla, fila, 'contactName' AS campo, coalesce(contactName, '') AS valor FROM TXT_SUPPLIERS
UNION ALL SELECT 'suppliers' AS tabla, fila, 'contactTitle' AS campo, coalesce(contactTitle, '') AS valor FROM TXT_SUPPLIERS
UNION ALL SELECT 'suppliers' AS tabla, fila, 'address' AS campo, coalesce(address, '') AS valor FROM TXT_SUPPLIERS
UNION ALL SELECT 'suppliers' AS tabla, fila, 'city' AS campo, coalesce(city, '') AS valor FROM TXT_SUPPLIERS
UNION ALL SELECT 'suppliers' AS tabla, fila, 'region' AS campo, coalesce(region, '') AS valor FROM TXT_SUPPLIERS
UNION ALL SELECT 'suppliers' AS tabla, fila, 'postalCode' AS campo, coalesce(postalCode, '') AS valor FROM TXT_SUPPLIERS
UNION ALL SELECT 'suppliers' AS tabla, fila, 'country' AS campo, coalesce(country, '') AS valor FROM TXT_SUPPLIERS
UNION ALL SELECT 'suppliers' AS tabla, fila, 'phone' AS campo, coalesce(phone, '') AS valor FROM TXT_SUPPLIERS
UNION ALL SELECT 'suppliers' AS tabla, fila, 'fax' AS campo, coalesce(fax, '') AS valor FROM TXT_SUPPLIERS
UNION ALL SELECT 'suppliers' AS tabla, fila, 'homePage' AS campo, coalesce(homePage, '') AS valor FROM TXT_SUPPLIERS
UNION ALL SELECT 'territories' AS tabla, fila, 'territoryid' AS campo, coalesce(territoryid, '') AS valor FROM TXT_TERRITORIES
UNION ALL SELECT 'territories' AS tabla, fila, 'territorydescription' AS campo, coalesce(territorydescription, '') AS valor FROM TXT_TERRITORIES
UNION ALL SELECT 'territories' AS tabla, fila, 'regionid' AS campo, coalesce(regionid, '') AS valor FROM TXT_TERRITORIES;

-- Vista larga con la regla de formato de cada campo y el valor ya interpretado:
--   valor_limpio: NULL si el origen dice 'NULL' o viene vacío
--   numero:       valor numérico para los campos numéricos (NUMERO_FMT quita $ , % y espacios);
--                 NULL si el texto no es un número (solo dígitos, un punto y un signo inicial)
CREATE VIEW V_TXT_TIPADO AS
SELECT tabla, fila, campo, valor, tipo, nulo_permitido, es_pk, ref_tabla, ref_campo, dominio, campo_pais, valor_limpio,
       CASE WHEN tipo IN ('INTEGER', 'DECIMAL', 'NUMERO_FMT')
             AND x <> '' AND x NOT GLOB '*[^0-9.-]*' AND x GLOB '*[0-9]*'
             AND x NOT GLOB '?*-*' AND x NOT GLOB '*.*.*'
            THEN CAST(x AS REAL) END AS numero
FROM (
    SELECT l.tabla, l.fila, l.campo, l.valor, f.tipo, f.nulo_permitido, f.es_pk, f.ref_tabla, f.ref_campo,
           f.dominio, f.campo_pais,
           CASE WHEN l.valor IS NULL OR trim(l.valor) IN ('', 'NULL') THEN NULL ELSE trim(l.valor) END AS valor_limpio,
           CASE WHEN f.tipo = 'NUMERO_FMT'
                THEN replace(replace(replace(replace(replace(replace(replace(l.valor, '$', ''), ',', ''), '%', ''),
                     ' ', ''), char(9), ''), char(10), ''), char(160), '')
                ELSE trim(l.valor) END AS x
    FROM V_TXT_LARGO l
    JOIN MET_FORMATO f ON f.tabla = l.tabla AND lower(f.campo) = lower(l.campo)
);

-- Foto de V_TXT_TIPADO que leen los controles (la toman 1_3_validar.sql y 1_5_revalidar_decidir.sql).
CREATE TABLE TXT_VALORES (
    tabla VARCHAR, fila INTEGER, campo VARCHAR, valor VARCHAR, tipo VARCHAR, nulo_permitido BOOLEAN, es_pk BOOLEAN,
    ref_tabla VARCHAR, ref_campo VARCHAR, dominio VARCHAR, campo_pais VARCHAR, valor_limpio VARCHAR, numero REAL
);
CREATE INDEX ix_txt_valores_campo ON TXT_VALORES (tabla, campo, valor_limpio);
CREATE INDEX ix_txt_valores_fila ON TXT_VALORES (tabla, fila);
INSERT INTO MET_LINAJE (tabla, campo, origen_tabla, origen_campo, transformacion, script)
SELECT 'TXT_VALORES', c.name, 'V_TXT_TIPADO', c.name, 'foto de la vista', '1_3_validar.sql'
FROM pragma_table_info('TXT_VALORES') c;

-- Claves ya cargadas en el DWA, para validar referencias de una ingesta incremental.
-- Vacía hasta que exista el DWA: 2_1_crear_dwa.sql la redefine.
CREATE VIEW V_CLAVES_DWA AS
SELECT CAST(NULL AS VARCHAR) AS tabla, CAST(NULL AS VARCHAR) AS campo, CAST(NULL AS VARCHAR) AS valor WHERE 0;

-- Clientes conocidos (para la regla CLIENTE_POR_ENVIO). 2_1_crear_dwa.sql le suma el DWA.
CREATE VIEW V_CLIENTES_REF AS
SELECT customerID AS cliente_id, companyName AS empresa, address AS direccion, city AS ciudad FROM TXT_CUSTOMERS;

INSERT INTO MET_DESCRIPCIONES VALUES
('TXT_CATEGORIES','*','Temporal sin formato','Copia textual de categories.csv'),
('TXT_CUSTOMERS','*','Temporal sin formato','Copia textual de customers.csv (en la Ingesta2, de las novedades)'),
('TXT_EMPLOYEES','*','Temporal sin formato','Copia textual de employees.csv'),
('TXT_EMPLOYEE_TERRITORIES','*','Temporal sin formato','Copia textual de employee_territories.csv'),
('TXT_ORDER_DETAILS','*','Temporal sin formato','Copia textual de order_details.csv (en la Ingesta2, de las novedades)'),
('TXT_ORDERS','*','Temporal sin formato','Copia textual de orders.csv (en la Ingesta2, de las novedades)'),
('TXT_PRODUCTS','*','Temporal sin formato','Copia textual de products.csv (en la Ingesta2, de las novedades)'),
('TXT_REGIONS','*','Temporal sin formato','Copia textual de regions.csv'),
('TXT_SHIPPERS','*','Temporal sin formato','Copia textual de shippers.csv'),
('TXT_SUPPLIERS','*','Temporal sin formato','Copia textual de suppliers.csv'),
('TXT_TERRITORIES','*','Temporal sin formato','Copia textual de territories.csv'),
('TXT_BAJAS','*','Temporal sin formato','Copia textual de bajas.csv de la ingesta (opcional; vacía si no viene)'),
('TXT_BAJAS','tabla','Temporal sin formato','Tabla de origen de la clave dada de baja (customers, orders, products, employees, shippers)'),
('TXT_BAJAS','clave','Temporal sin formato','Clave de negocio dada de baja'),
('V_TXT_LARGO','*','Temporal sin formato','Todas las TXT_ en formato largo (tabla, fila, campo, valor)'),
('V_TXT_TIPADO','*','Temporal sin formato','V_TXT_LARGO con la regla de MET_FORMATO y el valor interpretado (nulo, numérico)'),
('TXT_VALORES','*','Temporal sin formato','Foto de V_TXT_TIPADO que leen los controles; se toma antes y después de corregir'),
('TXT_VALORES','tipo','Temporal sin formato','Tipo destino en TMP_ (MET_FORMATO)'),
('TXT_VALORES','nulo_permitido','Temporal sin formato','El campo admite nulos (MET_FORMATO)'),
('TXT_VALORES','es_pk','Temporal sin formato','El campo integra la clave primaria (MET_FORMATO)'),
('TXT_VALORES','ref_tabla','Temporal sin formato','Tabla referida por la clave foránea (MET_FORMATO)'),
('TXT_VALORES','ref_campo','Temporal sin formato','Campo referido por la clave foránea (MET_FORMATO)'),
('TXT_VALORES','dominio','Temporal sin formato','Regla de dominio (MET_FORMATO)'),
('TXT_VALORES','campo_pais','Temporal sin formato','Para CP5, campo de la misma fila con el país'),
('TXT_VALORES','valor_limpio','Temporal sin formato','Valor sin espacios al borde; NULL si viene vacío o como el texto NULL'),
('TXT_VALORES','numero','Temporal sin formato','Valor numérico de los campos numéricos; NULL si no es un número'),
('V_CLAVES_DWA','*','DWA','Claves de negocio ya cargadas en el DWA, con el nombre de tabla y campo de origen'),
('V_CLIENTES_REF','*','Temporal sin formato','Clientes conocidos (TXT y DWA) para la regla CLIENTE_POR_ENVIO');

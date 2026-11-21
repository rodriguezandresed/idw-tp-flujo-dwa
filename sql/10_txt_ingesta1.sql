-- Etapa: 1 · Adquisición (pasos 1 a 3c)
-- Descripción: Fija la Ingesta1, crea las tablas TXT_ (todos los campos en texto) y baja los CSV de Ingesta1.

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

-- Paso 3c. Bajar los CSV. Separador por archivo: customers y orders usan ';'.
INSERT INTO TXT_CATEGORIES SELECT row_number() OVER (), * FROM read_csv('Datos-20261119/ingesta1/ingesta1/categories.csv', all_varchar = true, header = true, delim = ',');
INSERT INTO TXT_CUSTOMERS SELECT row_number() OVER (), * FROM read_csv('Datos-20261119/ingesta1/ingesta1/customers.csv', all_varchar = true, header = true, delim = ';');
INSERT INTO TXT_EMPLOYEES SELECT row_number() OVER (), * FROM read_csv('Datos-20261119/ingesta1/ingesta1/employees.csv', all_varchar = true, header = true, delim = ',');
INSERT INTO TXT_EMPLOYEE_TERRITORIES SELECT row_number() OVER (), * FROM read_csv('Datos-20261119/ingesta1/ingesta1/employee_territories.csv', all_varchar = true, header = true, delim = ',');
INSERT INTO TXT_ORDER_DETAILS SELECT row_number() OVER (), * FROM read_csv('Datos-20261119/ingesta1/ingesta1/order_details.csv', all_varchar = true, header = true, delim = ',');
INSERT INTO TXT_ORDERS SELECT row_number() OVER (), * FROM read_csv('Datos-20261119/ingesta1/ingesta1/orders.csv', all_varchar = true, header = true, delim = ';');
INSERT INTO TXT_PRODUCTS SELECT row_number() OVER (), * FROM read_csv('Datos-20261119/ingesta1/ingesta1/products.csv', all_varchar = true, header = true, delim = ',');
INSERT INTO TXT_REGIONS SELECT row_number() OVER (), * FROM read_csv('Datos-20261119/ingesta1/ingesta1/regions.csv', all_varchar = true, header = true, delim = ',');
INSERT INTO TXT_SHIPPERS SELECT row_number() OVER (), * FROM read_csv('Datos-20261119/ingesta1/ingesta1/shippers.csv', all_varchar = true, header = true, delim = ',');
INSERT INTO TXT_SUPPLIERS SELECT row_number() OVER (), * FROM read_csv('Datos-20261119/ingesta1/ingesta1/suppliers.csv', all_varchar = true, header = true, delim = ',');
INSERT INTO TXT_TERRITORIES SELECT row_number() OVER (), * FROM read_csv('Datos-20261119/ingesta1/ingesta1/territories.csv', all_varchar = true, header = true, delim = ',');

-- Huella de la carga: filas del CSV contra filas en TXT_.
INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
SELECT 1, '10_txt_ingesta1.sql', origen, destino, 'CARGA', leidas, escritas, leidas - escritas
FROM (
    SELECT 'categories.csv' origen, 'TXT_CATEGORIES' destino,
        (SELECT count(*) FROM read_csv('Datos-20261119/ingesta1/ingesta1/categories.csv', all_varchar = true, delim = ',')) leidas,
        (SELECT count(*) FROM TXT_CATEGORIES) escritas
    UNION ALL SELECT 'customers.csv', 'TXT_CUSTOMERS',
        (SELECT count(*) FROM read_csv('Datos-20261119/ingesta1/ingesta1/customers.csv', all_varchar = true, delim = ';')),
        (SELECT count(*) FROM TXT_CUSTOMERS)
    UNION ALL SELECT 'employees.csv', 'TXT_EMPLOYEES',
        (SELECT count(*) FROM read_csv('Datos-20261119/ingesta1/ingesta1/employees.csv', all_varchar = true, delim = ',')),
        (SELECT count(*) FROM TXT_EMPLOYEES)
    UNION ALL SELECT 'employee_territories.csv', 'TXT_EMPLOYEE_TERRITORIES',
        (SELECT count(*) FROM read_csv('Datos-20261119/ingesta1/ingesta1/employee_territories.csv', all_varchar = true, delim = ',')),
        (SELECT count(*) FROM TXT_EMPLOYEE_TERRITORIES)
    UNION ALL SELECT 'order_details.csv', 'TXT_ORDER_DETAILS',
        (SELECT count(*) FROM read_csv('Datos-20261119/ingesta1/ingesta1/order_details.csv', all_varchar = true, delim = ',')),
        (SELECT count(*) FROM TXT_ORDER_DETAILS)
    UNION ALL SELECT 'orders.csv', 'TXT_ORDERS',
        (SELECT count(*) FROM read_csv('Datos-20261119/ingesta1/ingesta1/orders.csv', all_varchar = true, delim = ';')),
        (SELECT count(*) FROM TXT_ORDERS)
    UNION ALL SELECT 'products.csv', 'TXT_PRODUCTS',
        (SELECT count(*) FROM read_csv('Datos-20261119/ingesta1/ingesta1/products.csv', all_varchar = true, delim = ',')),
        (SELECT count(*) FROM TXT_PRODUCTS)
    UNION ALL SELECT 'regions.csv', 'TXT_REGIONS',
        (SELECT count(*) FROM read_csv('Datos-20261119/ingesta1/ingesta1/regions.csv', all_varchar = true, delim = ',')),
        (SELECT count(*) FROM TXT_REGIONS)
    UNION ALL SELECT 'shippers.csv', 'TXT_SHIPPERS',
        (SELECT count(*) FROM read_csv('Datos-20261119/ingesta1/ingesta1/shippers.csv', all_varchar = true, delim = ',')),
        (SELECT count(*) FROM TXT_SHIPPERS)
    UNION ALL SELECT 'suppliers.csv', 'TXT_SUPPLIERS',
        (SELECT count(*) FROM read_csv('Datos-20261119/ingesta1/ingesta1/suppliers.csv', all_varchar = true, delim = ',')),
        (SELECT count(*) FROM TXT_SUPPLIERS)
    UNION ALL SELECT 'territories.csv', 'TXT_TERRITORIES',
        (SELECT count(*) FROM read_csv('Datos-20261119/ingesta1/ingesta1/territories.csv', all_varchar = true, delim = ',')),
        (SELECT count(*) FROM TXT_TERRITORIES)
);

-- Bajas (opcional): bajas.csv en la carpeta de la ingesta, con tabla de origen y clave de negocio.
-- Ninguna ingesta de la cátedra lo trae. Se lee junto con sql/bajas_plantilla.csv (solo encabezado)
-- para que la lectura no falle cuando el archivo no está.
SET VARIABLE bajas = (SELECT coalesce(list(file), []) FROM glob('Datos-20261119/ingesta1/ingesta1/bajas.csv'));
INSERT INTO TXT_BAJAS SELECT row_number() OVER (), tabla, clave
FROM read_csv(list_concat(['sql/bajas_plantilla.csv'], getvariable('bajas')), all_varchar = true, header = true, delim = ',');
INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
SELECT 1, '10_txt_ingesta1.sql', 'bajas.csv', 'TXT_BAJAS', 'CARGA', count(*), count(*), 0 FROM TXT_BAJAS;

-- Vista larga: una fila por (tabla, fila, campo, valor) de todas las TXT_.
-- Es la base de los scripts genéricos de perfilado, validación y corrección.
CREATE VIEW V_TXT_LARGO AS
          SELECT 'categories' AS tabla, * FROM (UNPIVOT (SELECT fila, coalesce(COLUMNS(* EXCLUDE (fila)), '') FROM TXT_CATEGORIES) ON COLUMNS(* EXCLUDE (fila)) INTO NAME campo VALUE valor)
UNION ALL SELECT 'customers', * FROM (UNPIVOT (SELECT fila, coalesce(COLUMNS(* EXCLUDE (fila)), '') FROM TXT_CUSTOMERS) ON COLUMNS(* EXCLUDE (fila)) INTO NAME campo VALUE valor)
UNION ALL SELECT 'employees', * FROM (UNPIVOT (SELECT fila, coalesce(COLUMNS(* EXCLUDE (fila)), '') FROM TXT_EMPLOYEES) ON COLUMNS(* EXCLUDE (fila)) INTO NAME campo VALUE valor)
UNION ALL SELECT 'employee_territories', * FROM (UNPIVOT (SELECT fila, coalesce(COLUMNS(* EXCLUDE (fila)), '') FROM TXT_EMPLOYEE_TERRITORIES) ON COLUMNS(* EXCLUDE (fila)) INTO NAME campo VALUE valor)
UNION ALL SELECT 'order_details', * FROM (UNPIVOT (SELECT fila, coalesce(COLUMNS(* EXCLUDE (fila)), '') FROM TXT_ORDER_DETAILS) ON COLUMNS(* EXCLUDE (fila)) INTO NAME campo VALUE valor)
UNION ALL SELECT 'orders', * FROM (UNPIVOT (SELECT fila, coalesce(COLUMNS(* EXCLUDE (fila)), '') FROM TXT_ORDERS) ON COLUMNS(* EXCLUDE (fila)) INTO NAME campo VALUE valor)
UNION ALL SELECT 'products', * FROM (UNPIVOT (SELECT fila, coalesce(COLUMNS(* EXCLUDE (fila)), '') FROM TXT_PRODUCTS) ON COLUMNS(* EXCLUDE (fila)) INTO NAME campo VALUE valor)
UNION ALL SELECT 'regions', * FROM (UNPIVOT (SELECT fila, coalesce(COLUMNS(* EXCLUDE (fila)), '') FROM TXT_REGIONS) ON COLUMNS(* EXCLUDE (fila)) INTO NAME campo VALUE valor)
UNION ALL SELECT 'shippers', * FROM (UNPIVOT (SELECT fila, coalesce(COLUMNS(* EXCLUDE (fila)), '') FROM TXT_SHIPPERS) ON COLUMNS(* EXCLUDE (fila)) INTO NAME campo VALUE valor)
UNION ALL SELECT 'suppliers', * FROM (UNPIVOT (SELECT fila, coalesce(COLUMNS(* EXCLUDE (fila)), '') FROM TXT_SUPPLIERS) ON COLUMNS(* EXCLUDE (fila)) INTO NAME campo VALUE valor)
UNION ALL SELECT 'territories', * FROM (UNPIVOT (SELECT fila, coalesce(COLUMNS(* EXCLUDE (fila)), '') FROM TXT_TERRITORIES) ON COLUMNS(* EXCLUDE (fila)) INTO NAME campo VALUE valor);

-- Vista larga con la regla de formato de cada campo y el valor ya interpretado:
--   valor_limpio: NULL si el origen dice 'NULL' o viene vacío
--   numero:       valor numérico para los campos numéricos (NUMERO_FMT quita $ , % y espacios)
CREATE VIEW V_TXT_TIPADO AS
SELECT l.tabla, l.fila, l.campo, l.valor, f.tipo, f.nulo_permitido, f.es_pk, f.ref_tabla, f.ref_campo,
       f.dominio, f.campo_pais,
       CASE WHEN l.valor IS NULL OR trim(l.valor) IN ('', 'NULL') THEN NULL ELSE trim(l.valor) END AS valor_limpio,
       CASE WHEN f.tipo IN ('INTEGER', 'DECIMAL') THEN TRY_CAST(trim(l.valor) AS DOUBLE)
            WHEN f.tipo = 'NUMERO_FMT' THEN TRY_CAST(regexp_replace(l.valor, '[$,%\s]', '', 'g') AS DOUBLE)
       END AS numero
FROM V_TXT_LARGO l
JOIN MET_FORMATO f ON f.tabla = l.tabla AND lower(f.campo) = lower(l.campo);

-- Claves ya cargadas en el DWA, para validar referencias de una ingesta incremental.
-- Vacía hasta que exista el DWA: 20_crear_dwa.sql la redefine.
CREATE VIEW V_CLAVES_DWA AS
SELECT CAST(NULL AS VARCHAR) AS tabla, CAST(NULL AS VARCHAR) AS campo, CAST(NULL AS VARCHAR) AS valor WHERE false;

-- Clientes conocidos (para la regla CLIENTE_POR_ENVIO). 20_crear_dwa.sql le suma el DWA.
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
('V_CLAVES_DWA','*','DWA','Claves de negocio ya cargadas en el DWA, con el nombre de tabla y campo de origen'),
('V_CLIENTES_REF','*','Temporal sin formato','Clientes conocidos (TXT y DWA) para la regla CLIENTE_POR_ENVIO');

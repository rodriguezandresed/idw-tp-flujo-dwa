-- Etapa: 3 · Actualización (pasos 9a, 10 y 11)
-- Descripción: Fija la Ingesta2, vacía el área temporal, crea las TXT_ de las dos tablas externas (customers_score y world-data-2023), registra en MET_ARCHIVOS las novedades y las externas que run.py baja a TXT_, y agrega sus reglas a la Metadata.

UPDATE DQM_CONTEXTO SET ingesta = 2, inicio = current_timestamp;

-- El área temporal guarda solo la ingesta en curso: la Ingesta1 ya está en el DWA y en el DQM.
DELETE FROM TXT_CATEGORIES; DELETE FROM TXT_CUSTOMERS; DELETE FROM TXT_EMPLOYEES; DELETE FROM TXT_EMPLOYEE_TERRITORIES;
DELETE FROM TXT_ORDER_DETAILS; DELETE FROM TXT_ORDERS; DELETE FROM TXT_PRODUCTS; DELETE FROM TXT_REGIONS;
DELETE FROM TXT_SHIPPERS; DELETE FROM TXT_SUPPLIERS; DELETE FROM TXT_TERRITORIES; DELETE FROM TXT_BAJAS;

-- Paso 11. Score de clientes.
CREATE TABLE TXT_CUSTOMERS_SCORE (fila INTEGER, customerID VARCHAR, score VARCHAR);

-- Paso 10. Datos de países. El encabezado original trae espacios, símbolos y un salto de
-- línea embebido: se renombran los campos; la equivalencia queda en MET_LINAJE.
CREATE TABLE TXT_WORLD_DATA (fila INTEGER, pais VARCHAR, densidad VARCHAR, abreviatura VARCHAR, tierra_agricola_pct VARCHAR,
    superficie_km2 VARCHAR, fuerzas_armadas VARCHAR, tasa_natalidad VARCHAR, codigo_telefonico VARCHAR, capital VARCHAR,
    emisiones_co2 VARCHAR, ipc VARCHAR, ipc_variacion_pct VARCHAR, moneda VARCHAR, tasa_fertilidad VARCHAR,
    superficie_forestal_pct VARCHAR, precio_nafta VARCHAR, pbi VARCHAR, matricula_primaria_pct VARCHAR,
    matricula_terciaria_pct VARCHAR, mortalidad_infantil VARCHAR, ciudad_mayor VARCHAR, esperanza_vida VARCHAR,
    mortalidad_materna VARCHAR, salario_minimo VARCHAR, idioma_oficial VARCHAR, gasto_salud_bolsillo_pct VARCHAR,
    medicos_por_mil VARCHAR, poblacion VARCHAR, participacion_laboral_pct VARCHAR, recaudacion_pct VARCHAR,
    tasa_impositiva_total VARCHAR, tasa_desempleo VARCHAR, poblacion_urbana VARCHAR, latitud VARCHAR, longitud VARCHAR);


-- Archivos de la Ingesta2. Las novedades usan ',' (también customers y orders); el score, ';'.
-- run.py los baja a su TXT_ al terminar este script; el encabezado original de world-data
-- queda en MET_ENCABEZADOS y de ahí sale el linaje de cada campo renombrado (9_1_metadata.sql).
INSERT INTO MET_ARCHIVOS (ingesta, archivo, separador, tabla_txt, opcional) VALUES
(2, 'Datos-20261119/ingesta2/ingesta2/customers - novedades.csv', ',', 'TXT_CUSTOMERS', 0),
(2, 'Datos-20261119/ingesta2/ingesta2/orders - novedades.csv', ',', 'TXT_ORDERS', 0),
(2, 'Datos-20261119/ingesta2/ingesta2/order_details - novedades.csv', ',', 'TXT_ORDER_DETAILS', 0),
(2, 'Datos-20261119/ingesta2/ingesta2/products - novedades.csv', ',', 'TXT_PRODUCTS', 0),
(2, 'Datos-20261119/ingesta2/ingesta2/customers_score.csv', ';', 'TXT_CUSTOMERS_SCORE', 0),
(2, 'Datos-20261119/ingesta2/ingesta2/world-data-2023.csv', ',', 'TXT_WORLD_DATA', 0),
(2, 'Datos-20261119/ingesta2/ingesta2/bajas.csv', ',', 'TXT_BAJAS', 1);

-- Reglas de validación de las tablas externas.
INSERT INTO MET_FORMATO VALUES
('customers_score','customerID','VARCHAR',false,true,'customers','customerID',NULL,NULL),
('customers_score','score','INTEGER',false,false,NULL,NULL,'SCORE_1_5',NULL),
('world_data','pais','VARCHAR',false,true,NULL,NULL,NULL,NULL),
('world_data','densidad','NUMERO_FMT',true,false,NULL,NULL,NULL,NULL),
('world_data','abreviatura','VARCHAR',true,false,NULL,NULL,NULL,NULL),
('world_data','tierra_agricola_pct','NUMERO_FMT',true,false,NULL,NULL,NULL,NULL),
('world_data','superficie_km2','NUMERO_FMT',true,false,NULL,NULL,NULL,NULL),
('world_data','fuerzas_armadas','NUMERO_FMT',true,false,NULL,NULL,NULL,NULL),
('world_data','tasa_natalidad','NUMERO_FMT',true,false,NULL,NULL,NULL,NULL),
('world_data','codigo_telefonico','VARCHAR',true,false,NULL,NULL,NULL,NULL),
('world_data','capital','VARCHAR',true,false,NULL,NULL,NULL,NULL),
('world_data','emisiones_co2','NUMERO_FMT',true,false,NULL,NULL,NULL,NULL),
('world_data','ipc','NUMERO_FMT',true,false,NULL,NULL,NULL,NULL),
('world_data','ipc_variacion_pct','NUMERO_FMT',true,false,NULL,NULL,NULL,NULL),
('world_data','moneda','VARCHAR',true,false,NULL,NULL,NULL,NULL),
('world_data','tasa_fertilidad','NUMERO_FMT',true,false,NULL,NULL,NULL,NULL),
('world_data','superficie_forestal_pct','NUMERO_FMT',true,false,NULL,NULL,NULL,NULL),
('world_data','precio_nafta','NUMERO_FMT',true,false,NULL,NULL,NULL,NULL),
('world_data','pbi','NUMERO_FMT',true,false,NULL,NULL,NULL,NULL),
('world_data','matricula_primaria_pct','NUMERO_FMT',true,false,NULL,NULL,NULL,NULL),
('world_data','matricula_terciaria_pct','NUMERO_FMT',true,false,NULL,NULL,NULL,NULL),
('world_data','mortalidad_infantil','NUMERO_FMT',true,false,NULL,NULL,NULL,NULL),
('world_data','ciudad_mayor','VARCHAR',true,false,NULL,NULL,NULL,NULL),
('world_data','esperanza_vida','NUMERO_FMT',true,false,NULL,NULL,NULL,NULL),
('world_data','mortalidad_materna','NUMERO_FMT',true,false,NULL,NULL,NULL,NULL),
('world_data','salario_minimo','NUMERO_FMT',true,false,NULL,NULL,NULL,NULL),
('world_data','idioma_oficial','VARCHAR',true,false,NULL,NULL,NULL,NULL),
('world_data','gasto_salud_bolsillo_pct','NUMERO_FMT',true,false,NULL,NULL,NULL,NULL),
('world_data','medicos_por_mil','NUMERO_FMT',true,false,NULL,NULL,NULL,NULL),
('world_data','poblacion','NUMERO_FMT',true,false,NULL,NULL,NULL,NULL),
('world_data','participacion_laboral_pct','NUMERO_FMT',true,false,NULL,NULL,NULL,NULL),
('world_data','recaudacion_pct','NUMERO_FMT',true,false,NULL,NULL,NULL,NULL),
('world_data','tasa_impositiva_total','NUMERO_FMT',true,false,NULL,NULL,NULL,NULL),
('world_data','tasa_desempleo','NUMERO_FMT',true,false,NULL,NULL,NULL,NULL),
('world_data','poblacion_urbana','NUMERO_FMT',true,false,NULL,NULL,NULL,NULL),
('world_data','latitud','NUMERO_FMT',true,false,NULL,NULL,NULL,NULL),
('world_data','longitud','NUMERO_FMT',true,false,NULL,NULL,NULL,NULL);

-- La vista larga suma las dos tablas nuevas (componente modificado por los pasos 10 y 11).
DROP VIEW V_TXT_LARGO;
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
UNION ALL SELECT 'territories' AS tabla, fila, 'regionid' AS campo, coalesce(regionid, '') AS valor FROM TXT_TERRITORIES
UNION ALL SELECT 'customers_score' AS tabla, fila, 'customerID' AS campo, coalesce(customerID, '') AS valor FROM TXT_CUSTOMERS_SCORE
UNION ALL SELECT 'customers_score' AS tabla, fila, 'score' AS campo, coalesce(score, '') AS valor FROM TXT_CUSTOMERS_SCORE
UNION ALL SELECT 'world_data' AS tabla, fila, 'pais' AS campo, coalesce(pais, '') AS valor FROM TXT_WORLD_DATA
UNION ALL SELECT 'world_data' AS tabla, fila, 'densidad' AS campo, coalesce(densidad, '') AS valor FROM TXT_WORLD_DATA
UNION ALL SELECT 'world_data' AS tabla, fila, 'abreviatura' AS campo, coalesce(abreviatura, '') AS valor FROM TXT_WORLD_DATA
UNION ALL SELECT 'world_data' AS tabla, fila, 'tierra_agricola_pct' AS campo, coalesce(tierra_agricola_pct, '') AS valor FROM TXT_WORLD_DATA
UNION ALL SELECT 'world_data' AS tabla, fila, 'superficie_km2' AS campo, coalesce(superficie_km2, '') AS valor FROM TXT_WORLD_DATA
UNION ALL SELECT 'world_data' AS tabla, fila, 'fuerzas_armadas' AS campo, coalesce(fuerzas_armadas, '') AS valor FROM TXT_WORLD_DATA
UNION ALL SELECT 'world_data' AS tabla, fila, 'tasa_natalidad' AS campo, coalesce(tasa_natalidad, '') AS valor FROM TXT_WORLD_DATA
UNION ALL SELECT 'world_data' AS tabla, fila, 'codigo_telefonico' AS campo, coalesce(codigo_telefonico, '') AS valor FROM TXT_WORLD_DATA
UNION ALL SELECT 'world_data' AS tabla, fila, 'capital' AS campo, coalesce(capital, '') AS valor FROM TXT_WORLD_DATA
UNION ALL SELECT 'world_data' AS tabla, fila, 'emisiones_co2' AS campo, coalesce(emisiones_co2, '') AS valor FROM TXT_WORLD_DATA
UNION ALL SELECT 'world_data' AS tabla, fila, 'ipc' AS campo, coalesce(ipc, '') AS valor FROM TXT_WORLD_DATA
UNION ALL SELECT 'world_data' AS tabla, fila, 'ipc_variacion_pct' AS campo, coalesce(ipc_variacion_pct, '') AS valor FROM TXT_WORLD_DATA
UNION ALL SELECT 'world_data' AS tabla, fila, 'moneda' AS campo, coalesce(moneda, '') AS valor FROM TXT_WORLD_DATA
UNION ALL SELECT 'world_data' AS tabla, fila, 'tasa_fertilidad' AS campo, coalesce(tasa_fertilidad, '') AS valor FROM TXT_WORLD_DATA
UNION ALL SELECT 'world_data' AS tabla, fila, 'superficie_forestal_pct' AS campo, coalesce(superficie_forestal_pct, '') AS valor FROM TXT_WORLD_DATA
UNION ALL SELECT 'world_data' AS tabla, fila, 'precio_nafta' AS campo, coalesce(precio_nafta, '') AS valor FROM TXT_WORLD_DATA
UNION ALL SELECT 'world_data' AS tabla, fila, 'pbi' AS campo, coalesce(pbi, '') AS valor FROM TXT_WORLD_DATA
UNION ALL SELECT 'world_data' AS tabla, fila, 'matricula_primaria_pct' AS campo, coalesce(matricula_primaria_pct, '') AS valor FROM TXT_WORLD_DATA
UNION ALL SELECT 'world_data' AS tabla, fila, 'matricula_terciaria_pct' AS campo, coalesce(matricula_terciaria_pct, '') AS valor FROM TXT_WORLD_DATA
UNION ALL SELECT 'world_data' AS tabla, fila, 'mortalidad_infantil' AS campo, coalesce(mortalidad_infantil, '') AS valor FROM TXT_WORLD_DATA
UNION ALL SELECT 'world_data' AS tabla, fila, 'ciudad_mayor' AS campo, coalesce(ciudad_mayor, '') AS valor FROM TXT_WORLD_DATA
UNION ALL SELECT 'world_data' AS tabla, fila, 'esperanza_vida' AS campo, coalesce(esperanza_vida, '') AS valor FROM TXT_WORLD_DATA
UNION ALL SELECT 'world_data' AS tabla, fila, 'mortalidad_materna' AS campo, coalesce(mortalidad_materna, '') AS valor FROM TXT_WORLD_DATA
UNION ALL SELECT 'world_data' AS tabla, fila, 'salario_minimo' AS campo, coalesce(salario_minimo, '') AS valor FROM TXT_WORLD_DATA
UNION ALL SELECT 'world_data' AS tabla, fila, 'idioma_oficial' AS campo, coalesce(idioma_oficial, '') AS valor FROM TXT_WORLD_DATA
UNION ALL SELECT 'world_data' AS tabla, fila, 'gasto_salud_bolsillo_pct' AS campo, coalesce(gasto_salud_bolsillo_pct, '') AS valor FROM TXT_WORLD_DATA
UNION ALL SELECT 'world_data' AS tabla, fila, 'medicos_por_mil' AS campo, coalesce(medicos_por_mil, '') AS valor FROM TXT_WORLD_DATA
UNION ALL SELECT 'world_data' AS tabla, fila, 'poblacion' AS campo, coalesce(poblacion, '') AS valor FROM TXT_WORLD_DATA
UNION ALL SELECT 'world_data' AS tabla, fila, 'participacion_laboral_pct' AS campo, coalesce(participacion_laboral_pct, '') AS valor FROM TXT_WORLD_DATA
UNION ALL SELECT 'world_data' AS tabla, fila, 'recaudacion_pct' AS campo, coalesce(recaudacion_pct, '') AS valor FROM TXT_WORLD_DATA
UNION ALL SELECT 'world_data' AS tabla, fila, 'tasa_impositiva_total' AS campo, coalesce(tasa_impositiva_total, '') AS valor FROM TXT_WORLD_DATA
UNION ALL SELECT 'world_data' AS tabla, fila, 'tasa_desempleo' AS campo, coalesce(tasa_desempleo, '') AS valor FROM TXT_WORLD_DATA
UNION ALL SELECT 'world_data' AS tabla, fila, 'poblacion_urbana' AS campo, coalesce(poblacion_urbana, '') AS valor FROM TXT_WORLD_DATA
UNION ALL SELECT 'world_data' AS tabla, fila, 'latitud' AS campo, coalesce(latitud, '') AS valor FROM TXT_WORLD_DATA
UNION ALL SELECT 'world_data' AS tabla, fila, 'longitud' AS campo, coalesce(longitud, '') AS valor FROM TXT_WORLD_DATA;

INSERT INTO MET_DESCRIPCIONES VALUES
('TXT_CUSTOMERS_SCORE','*','Temporal sin formato','Copia textual de customers_score.csv'),
('TXT_WORLD_DATA','*','Temporal sin formato','Copia textual de world-data-2023.csv con los encabezados renombrados');

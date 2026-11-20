-- Etapa: 2 · Ingeniería (paso 5)
-- Descripción: Crea el soporte de Metadata: inventario de scripts, entidades, atributos, reglas de formato por campo y equivalencias de país.

CREATE TABLE MET_SCRIPTS (
    script       VARCHAR PRIMARY KEY,
    etapa        VARCHAR,
    descripcion  VARCHAR
);

-- Descripción de cada tabla y vista de la base (la completa 90_metadata.sql).
CREATE TABLE MET_ENTIDADES (
    tabla                  VARCHAR PRIMARY KEY,
    capa                   VARCHAR,
    tipo                   VARCHAR,       -- TABLA | VISTA
    descripcion            VARCHAR,
    filas_estimadas        BIGINT,        -- estimación del catálogo de DuckDB (cuenta filas borradas)
    ingesta_actualizacion  INTEGER
);

-- Descripción de cada campo (la completa 90_metadata.sql).
CREATE TABLE MET_ATRIBUTOS (
    tabla                  VARCHAR,
    campo                  VARCHAR,
    tipo                   VARCHAR,
    capa                   VARCHAR,       -- capa del campo: un campo derivado es 'Enriquecimiento'
    descripcion            VARCHAR,
    ingesta_actualizacion  INTEGER,
    PRIMARY KEY (tabla, campo)
);

-- Descripciones escritas a mano al crear cada objeto. campo = '*' describe la tabla.
CREATE TABLE MET_DESCRIPCIONES (
    tabla        VARCHAR,
    campo        VARCHAR,
    capa         VARCHAR,
    descripcion  VARCHAR,
    PRIMARY KEY (tabla, campo)
);

-- Reglas de validación por campo de origen (tabla = nombre del CSV, sin prefijo).
--   tipo:        tipo destino en TMP (INTEGER, DECIMAL, TIMESTAMP, VARCHAR, BLOB, NUMERO_FMT)
--   dominio:     PAIS | CP5 | RANGO_0_1 | POSITIVO | NO_NEGATIVO | BOOL01 | SCORE_1_5
--   campo_pais:  para CP5, campo de la misma fila que dice el país
CREATE TABLE MET_FORMATO (
    tabla           VARCHAR,
    campo           VARCHAR,
    tipo            VARCHAR NOT NULL,
    nulo_permitido  BOOLEAN NOT NULL,
    es_pk           BOOLEAN NOT NULL,
    ref_tabla       VARCHAR,
    ref_campo       VARCHAR,
    dominio         VARCHAR,
    campo_pais      VARCHAR,
    PRIMARY KEY (tabla, campo)
);

INSERT INTO MET_FORMATO VALUES
-- categories
('categories','categoryID','INTEGER',false,true,NULL,NULL,NULL,NULL),
('categories','categoryName','VARCHAR',false,false,NULL,NULL,NULL,NULL),
('categories','description','VARCHAR',true,false,NULL,NULL,NULL,NULL),
('categories','picture','BLOB',true,false,NULL,NULL,NULL,NULL),
-- customers
('customers','customerID','VARCHAR',false,true,NULL,NULL,NULL,NULL),
('customers','companyName','VARCHAR',false,false,NULL,NULL,NULL,NULL),
('customers','contactName','VARCHAR',true,false,NULL,NULL,NULL,NULL),
('customers','contactTitle','VARCHAR',true,false,NULL,NULL,NULL,NULL),
('customers','address','VARCHAR',true,false,NULL,NULL,NULL,NULL),
('customers','city','VARCHAR',true,false,NULL,NULL,NULL,NULL),
('customers','region','VARCHAR',true,false,NULL,NULL,NULL,NULL),
('customers','postalCode','VARCHAR',true,false,NULL,NULL,'CP5','country'),
('customers','country','VARCHAR',false,false,NULL,NULL,'PAIS',NULL),
('customers','phone','VARCHAR',true,false,NULL,NULL,NULL,NULL),
('customers','fax','VARCHAR',true,false,NULL,NULL,NULL,NULL),
-- employees
('employees','employeeID','INTEGER',false,true,NULL,NULL,NULL,NULL),
('employees','lastName','VARCHAR',false,false,NULL,NULL,NULL,NULL),
('employees','firstName','VARCHAR',false,false,NULL,NULL,NULL,NULL),
('employees','title','VARCHAR',true,false,NULL,NULL,NULL,NULL),
('employees','titleOfCourtesy','VARCHAR',true,false,NULL,NULL,NULL,NULL),
('employees','birthDate','TIMESTAMP',true,false,NULL,NULL,NULL,NULL),
('employees','hireDate','TIMESTAMP',true,false,NULL,NULL,NULL,NULL),
('employees','address','VARCHAR',true,false,NULL,NULL,NULL,NULL),
('employees','city','VARCHAR',true,false,NULL,NULL,NULL,NULL),
('employees','region','VARCHAR',true,false,NULL,NULL,NULL,NULL),
('employees','postalCode','VARCHAR',true,false,NULL,NULL,'CP5','country'),
('employees','country','VARCHAR',true,false,NULL,NULL,'PAIS',NULL),
('employees','homePhone','VARCHAR',true,false,NULL,NULL,NULL,NULL),
('employees','extension','VARCHAR',true,false,NULL,NULL,NULL,NULL),
('employees','photo','BLOB',true,false,NULL,NULL,NULL,NULL),
('employees','notes','VARCHAR',true,false,NULL,NULL,NULL,NULL),
('employees','reportsTo','INTEGER',true,false,'employees','employeeID',NULL,NULL),
('employees','photoPath','VARCHAR',true,false,NULL,NULL,NULL,NULL),
-- employee_territories
('employee_territories','employeeid','INTEGER',false,true,'employees','employeeID',NULL,NULL),
('employee_territories','territoryid','VARCHAR',false,true,'territories','territoryid',NULL,NULL),
-- order_details
('order_details','orderID','INTEGER',false,true,'orders','orderID',NULL,NULL),
('order_details','productID','INTEGER',false,true,'products','productID',NULL,NULL),
('order_details','unitPrice','DECIMAL',false,false,NULL,NULL,'NO_NEGATIVO',NULL),
('order_details','quantity','INTEGER',false,false,NULL,NULL,'POSITIVO',NULL),
('order_details','discount','DECIMAL',false,false,NULL,NULL,'RANGO_0_1',NULL),
-- orders (orderDate admite nulo: la fecha centinela 1900-00-00 se corrige a "desconocida")
('orders','orderID','INTEGER',false,true,NULL,NULL,NULL,NULL),
('orders','customerID','VARCHAR',false,false,'customers','customerID',NULL,NULL),
('orders','employeeID','INTEGER',false,false,'employees','employeeID',NULL,NULL),
('orders','orderDate','TIMESTAMP',true,false,NULL,NULL,NULL,NULL),
('orders','requiredDate','TIMESTAMP',true,false,NULL,NULL,NULL,NULL),
('orders','shippedDate','TIMESTAMP',true,false,NULL,NULL,NULL,NULL),
('orders','shipVia','INTEGER',true,false,'shippers','shipperid',NULL,NULL),
('orders','freight','DECIMAL',true,false,NULL,NULL,'NO_NEGATIVO',NULL),
('orders','shipName','VARCHAR',true,false,NULL,NULL,NULL,NULL),
('orders','shipAddress','VARCHAR',true,false,NULL,NULL,NULL,NULL),
('orders','shipCity','VARCHAR',true,false,NULL,NULL,NULL,NULL),
('orders','shipRegion','VARCHAR',true,false,NULL,NULL,NULL,NULL),
('orders','shipPostalCode','VARCHAR',true,false,NULL,NULL,'CP5','shipCountry'),
('orders','shipCountry','VARCHAR',true,false,NULL,NULL,'PAIS',NULL),
-- products
('products','productID','INTEGER',false,true,NULL,NULL,NULL,NULL),
('products','productName','VARCHAR',false,false,NULL,NULL,NULL,NULL),
('products','supplierID','INTEGER',true,false,'suppliers','supplierID',NULL,NULL),
('products','categoryID','INTEGER',true,false,'categories','categoryID',NULL,NULL),
('products','quantityPerUnit','VARCHAR',true,false,NULL,NULL,NULL,NULL),
('products','unitPrice','DECIMAL',true,false,NULL,NULL,'NO_NEGATIVO',NULL),
('products','unitsInStock','INTEGER',true,false,NULL,NULL,'NO_NEGATIVO',NULL),
('products','unitsOnOrder','INTEGER',true,false,NULL,NULL,'NO_NEGATIVO',NULL),
('products','reorderLevel','INTEGER',true,false,NULL,NULL,'NO_NEGATIVO',NULL),
('products','discontinued','INTEGER',false,false,NULL,NULL,'BOOL01',NULL),
-- regions
('regions','regionid','INTEGER',false,true,NULL,NULL,NULL,NULL),
('regions','regiondescription','VARCHAR',false,false,NULL,NULL,NULL,NULL),
-- shippers
('shippers','shipperid','INTEGER',false,true,NULL,NULL,NULL,NULL),
('shippers','companyname','VARCHAR',false,false,NULL,NULL,NULL,NULL),
('shippers','phone','VARCHAR',true,false,NULL,NULL,NULL,NULL),
-- suppliers
('suppliers','supplierID','INTEGER',false,true,NULL,NULL,NULL,NULL),
('suppliers','companyName','VARCHAR',false,false,NULL,NULL,NULL,NULL),
('suppliers','contactName','VARCHAR',true,false,NULL,NULL,NULL,NULL),
('suppliers','contactTitle','VARCHAR',true,false,NULL,NULL,NULL,NULL),
('suppliers','address','VARCHAR',true,false,NULL,NULL,NULL,NULL),
('suppliers','city','VARCHAR',true,false,NULL,NULL,NULL,NULL),
('suppliers','region','VARCHAR',true,false,NULL,NULL,NULL,NULL),
('suppliers','postalCode','VARCHAR',true,false,NULL,NULL,'CP5','country'),
('suppliers','country','VARCHAR',false,false,NULL,NULL,'PAIS',NULL),
('suppliers','phone','VARCHAR',true,false,NULL,NULL,NULL,NULL),
('suppliers','fax','VARCHAR',true,false,NULL,NULL,NULL,NULL),
('suppliers','homePage','VARCHAR',true,false,NULL,NULL,NULL,NULL),
-- territories
('territories','territoryid','VARCHAR',false,true,NULL,NULL,NULL,NULL),
('territories','territorydescription','VARCHAR',false,false,NULL,NULL,NULL,NULL),
('territories','regionid','INTEGER',false,false,'regions','regionid',NULL,NULL);

-- Equivalencias de país: nombre de origen → nombre estándar del DWA → nombre en world-data.
-- Una fila con pais_origen distinto de pais_estandar es un sinónimo a corregir (MX).
CREATE TABLE MET_PAISES (
    pais_origen    VARCHAR PRIMARY KEY,
    pais_estandar  VARCHAR NOT NULL,
    pais_world     VARCHAR
);
INSERT INTO MET_PAISES VALUES
('Argentina','Argentina','Argentina'),
('Australia','Australia','Australia'),
('Austria','Austria','Austria'),
('Belgium','Belgium','Belgium'),
('Brazil','Brazil','Brazil'),
('Canada','Canada','Canada'),
('Denmark','Denmark','Denmark'),
('Finland','Finland','Finland'),
('France','France','France'),
('Germany','Germany','Germany'),
('Ireland','Ireland','Republic of Ireland'),
('Italy','Italy','Italy'),
('Japan','Japan','Japan'),
('Mexico','Mexico','Mexico'),
('MX','Mexico','Mexico'),
('Netherlands','Netherlands','Netherlands'),
('Norway','Norway','Norway'),
('Poland','Poland','Poland'),
('Portugal','Portugal','Portugal'),
('Singapore','Singapore','Singapore'),
('Spain','Spain','Spain'),
('Sweden','Sweden','Sweden'),
('Switzerland','Switzerland','Switzerland'),
('UK','UK','United Kingdom'),
('USA','USA','United States'),
('Venezuela','Venezuela','Venezuela');

-- Países cuyo código postal tiene 5 dígitos (regla CP5).
CREATE TABLE MET_PAISES_CP5 (pais VARCHAR PRIMARY KEY);
INSERT INTO MET_PAISES_CP5 VALUES ('Mexico'), ('Spain'), ('Germany');

INSERT INTO MET_DESCRIPCIONES VALUES
('DQM_CONTEXTO','*','DQM','Ingesta en proceso; la leen los scripts compartidos entre ingestas'),
('DQM_LOG','*','DQM','Una fila por ejecución de script: inicio, fin y resultado'),
('DQM_PROCESOS','*','DQM','Huella de cada copia o transformación: origen, destino, filas leídas, escritas y rechazadas'),
('DQM_CONTROLES','*','DQM','Resultado de cada control por tabla y campo, antes y después de corregir'),
('DQM_ERRORES','*','DQM','Detalle de cada valor que falló un control'),
('DQM_CORRECCIONES','*','DQM','Cada corrección aplicada con su regla, valor anterior, valor nuevo y evidencia'),
('DQM_PERFIL','*','DQM','Perfilado por tabla y campo: filas, nulos, distintos, mínimo, máximo, promedio, desvío y outliers'),
('DQM_DECISIONES','*','DQM','Indicadores de calidad, umbral y decisión de aceptar o rechazar cada tabla'),
('MET_SCRIPTS','*','Metadata','Inventario de scripts con etapa y descripción'),
('MET_ENTIDADES','*','Metadata','Descripción de cada tabla y vista de la base'),
('MET_ATRIBUTOS','*','Metadata','Descripción de cada campo'),
('MET_DESCRIPCIONES','*','Metadata','Descripciones escritas al crear cada objeto'),
('MET_FORMATO','*','Metadata','Reglas de validación por campo de origen: tipo, nulos, PK, FK y dominio'),
('MET_PAISES','*','Metadata','Equivalencias de nombre de país entre fuentes'),
('MET_PAISES_CP5','*','Metadata','Países con código postal de 5 dígitos');

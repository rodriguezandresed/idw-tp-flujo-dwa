-- Etapa: 2 · Ingeniería (paso 5)
-- Descripción: Crea el soporte de Metadata: inventario de scripts, entidades, atributos, reglas de formato por campo y equivalencias de país.

CREATE TABLE MET_SCRIPTS (
    script       VARCHAR PRIMARY KEY,
    etapa        VARCHAR,
    descripcion  VARCHAR
);

-- Descripción de cada tabla y vista de la base (la completa 9_1_metadata.sql).
CREATE TABLE MET_ENTIDADES (
    tabla                  VARCHAR PRIMARY KEY,
    capa                   VARCHAR,
    tipo                   VARCHAR,       -- TABLA | VISTA
    descripcion            VARCHAR,
    filas                  BIGINT,        -- filas al cierre de la ingesta (ANALYZE, sqlite_stat1)
    ingesta_actualizacion  INTEGER
);

-- Descripción de cada campo (la completa 9_1_metadata.sql).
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
--   dominio:     PAIS | CP5 | RANGO_0_1 | POSITIVO | NO_NEGATIVO | BOOL01 | SCORE_1_5 | CIUDAD (no empieza con dígitos)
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
('customers','city','VARCHAR',true,false,NULL,NULL,'CIUDAD',NULL),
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

-- Área dueña de cada tabla de origen: a quién se le avisa un problema del dato.
CREATE TABLE MET_RESPONSABLES (
    tabla_origen  VARCHAR PRIMARY KEY,
    area          VARCHAR NOT NULL
);
INSERT INTO MET_RESPONSABLES VALUES
('customers', 'Comercial (maestro de clientes)'),
('orders', 'Ventas (carga de pedidos)'),
('order_details', 'Ventas (carga de pedidos)'),
('products', 'Compras (maestro de productos)'),
('categories', 'Compras (maestro de productos)'),
('suppliers', 'Compras (maestro de productos)'),
('employees', 'RRHH'),
('employee_territories', 'RRHH'),
('territories', 'RRHH'),
('regions', 'RRHH'),
('shippers', 'Logística'),
('customers_score', 'Proveedor del score'),
('world_data', 'Proveedor de world-data');

-- Archivos de origen de cada ingesta y la tabla TXT_ a la que se bajan. SQLite no lee CSV
-- desde SQL: run.py baja cada archivo de esta tabla a su TXT_, en texto y por posición de
-- columna, y deja la huella en DQM_PROCESOS. opcional = el archivo puede no venir (bajas.csv).
CREATE TABLE MET_ARCHIVOS (
    ingesta    INTEGER NOT NULL,
    archivo    VARCHAR NOT NULL,
    separador  VARCHAR NOT NULL,
    tabla_txt  VARCHAR NOT NULL,
    opcional   BOOLEAN NOT NULL DEFAULT 0,
    PRIMARY KEY (ingesta, archivo)
);

-- Encabezado original de cada archivo, por posición (lo escribe run.py al bajarlo).
CREATE TABLE MET_ENCABEZADOS (
    archivo     VARCHAR NOT NULL,
    posicion    INTEGER NOT NULL,
    encabezado  VARCHAR NOT NULL,
    PRIMARY KEY (archivo, posicion)
);

-- Linaje campo por campo: de qué tabla y campo sale cada campo de TXT_, TMP_, DWA_ y DP01_.
-- TXT_ <- CSV y TMP_ <- TXT_ se generan del catálogo en 9_1_metadata.sql (mismos nombres);
-- DWA_ y DP01_ se escriben junto al script que los carga. origen_tabla NULL = lo genera el proceso.
CREATE TABLE MET_LINAJE (
    linaje_id       VARCHAR(36) PRIMARY KEY DEFAULT (lower(substr(printf('%012x', CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)), 1, 8) || '-' || substr(printf('%012x', CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)), 9, 4) || '-7' || substr(hex(randomblob(2)), 2, 3) || '-' || substr('89ab', 1 + abs(random()) % 4, 1) || substr(hex(randomblob(2)), 2, 3) || '-' || hex(randomblob(6)))),
    tabla           VARCHAR NOT NULL,
    campo           VARCHAR NOT NULL,
    origen_tabla    VARCHAR,
    origen_campo    VARCHAR,
    transformacion  VARCHAR NOT NULL,
    script          VARCHAR NOT NULL
);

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
('MET_PAISES_CP5','*','Metadata','Países con código postal de 5 dígitos'),
('MET_LINAJE','*','Metadata','Linaje de cada campo de TXT_, TMP_, DWA_ y DP01_: origen, transformación y script'),
('MET_ARCHIVOS','*','Metadata','Archivos de origen de cada ingesta, con separador y tabla TXT_ de destino'),
('MET_ENCABEZADOS','*','Metadata','Encabezado original de cada archivo de origen, por posición');

-- Campos del DQM y de la Metadata. tabla '*' = descripción común a todos los campos con ese nombre.
INSERT INTO MET_DESCRIPCIONES VALUES
('*','ingesta','DQM','Ingesta a la que corresponde la fila (1 o 2)'),
('DQM_CONTROLES','control_id','DQM','Identificador del control (UUID v7)'),
('DQM_ERRORES','error_id','DQM','Identificador del error (UUID v7)'),
('DQM_CORRECCIONES','correccion_id','DQM','Identificador de la corrección (UUID v7)'),
('DQM_INCIDENCIAS','incidencia_id','DQM','Identificador de la incidencia (UUID v7)'),
('DQM_PERFIL','perfil_id','DQM','Identificador de la fila de perfilado (UUID v7)'),
('DQM_DECISIONES','decision_id','DQM','Identificador de la decisión (UUID v7)'),
('MET_LINAJE','linaje_id','Metadata','Identificador de la fila de linaje (UUID v7)'),
('*','fecha','DQM','Momento en que se registró la fila'),
('*','tabla','DQM','Tabla a la que se refiere la fila'),
('*','campo','DQM','Campo al que se refiere la fila (* = la tabla completa)'),
('*','fila','Temporal sin formato','Número de línea en el CSV de origen'),
('*','regla','DQM','Regla de control o de corrección aplicada'),
('*','script','DQM','Script SQL que produjo la fila'),
('*','proposito','DQM','Para qué sirve el control. diagnostico: mide los datos tal como llegan, antes de corregir; no decide nada. filtro: corre después de corregir y decide; la fila que lo falla no pasa a TMP_ o al DWA, y la tabla que supera el umbral se rechaza. informativo: señala algo para revisar en el origen; nunca bloquea'),
('*','tipo_control','DQM','FORMATO, NULO, DOMINIO, TEXTO, PK, RI_TXT, RI_TMP, RI_INTEGRACION o COMPARACION'),
('*','valor','DQM','Valor observado'),
('*','etapa','DQM','Etapa del flujo'),
('*','descripcion','Metadata','Descripción en lenguaje natural'),
('*','capa','Metadata','Capa del DWA (temporal, DWA, Memoria, Enriquecimiento, DQM, Metadata, producto de datos)'),
('*','ingesta_actualizacion','Metadata','Última ingesta que agregó o modificó el objeto'),
('DQM_CONTEXTO','inicio','DQM','Inicio del procesamiento de la ingesta'),
('DQM_LOG','log_id','DQM','Identificador de la ejecución (UUID v7 con contador: ordena por momento de ejecución)'),
('DQM_LOG','inicio','DQM','Inicio de la ejecución del script'),
('DQM_LOG','fin','DQM','Fin de la ejecución del script'),
('DQM_LOG','resultado','DQM','OK o ERROR'),
('DQM_LOG','mensaje','DQM','Mensaje de error, si lo hubo'),
('DQM_PROCESOS','proceso_id','DQM','Identificador del proceso (UUID v7 con contador: ordena por momento de ejecución)'),
('DQM_PROCESOS','origen','DQM','Archivo o tablas leídas'),
('DQM_PROCESOS','destino','DQM','Tabla o archivo escrito'),
('DQM_PROCESOS','accion','DQM','CARGA, ALTA, MODIFICACION, RECALCULO o PUBLICACION'),
('DQM_PROCESOS','filas_leidas','DQM','Filas leídas del origen'),
('DQM_PROCESOS','filas_escritas','DQM','Filas escritas en el destino'),
('DQM_PROCESOS','filas_rechazadas','DQM','Filas que no pasaron por conservar un error'),
('DQM_CONTROLES','evaluadas','DQM','Valores o filas evaluados por el control'),
('DQM_CONTROLES','errores','DQM','Valores o filas que fallaron el control'),
('DQM_CONTROLES','pct_error','DQM','errores / evaluadas, en %'),
('DQM_CORRECCIONES','clave','DQM','Clave de negocio de la fila corregida'),
('DQM_CORRECCIONES','valor_anterior','DQM','Valor antes de corregir'),
('DQM_CORRECCIONES','valor_nuevo','DQM','Valor después de corregir (NULL = desconocido)'),
('DQM_CORRECCIONES','evidencia','DQM','Por qué la corrección es válida'),
('DQM_PERFIL','filas','DQM','Filas perfiladas'),
('DQM_PERFIL','nulos','DQM','Valores nulos o vacíos'),
('DQM_PERFIL','distintos','DQM','Valores distintos'),
('DQM_PERFIL','minimo','DQM','Mínimo (numérico si el campo es numérico)'),
('DQM_PERFIL','maximo','DQM','Máximo (numérico si el campo es numérico)'),
('DQM_PERFIL','promedio','DQM','Promedio de los campos numéricos'),
('DQM_PERFIL','desvio','DQM','Desvío estándar muestral de los campos numéricos'),
('DQM_PERFIL','outliers','DQM','Valores fuera de [Q1 - 1,5 RIC; Q3 + 1,5 RIC]'),
('DQM_DECISIONES','indicador','DQM','Nombre del indicador de calidad'),
('DQM_DECISIONES','umbral','DQM','Condición que debe cumplir el indicador (informativo = no decide)'),
('DQM_DECISIONES','cumple','DQM','El valor cumple el umbral'),
('DQM_DECISIONES','decision','DQM','ACEPTADA o RECHAZADA por tabla; TOTAL, PARCIAL o CANCELADA por ingesta'),
('DQM_ERRORES','campo','DQM','Campo con el error (en PK, los campos de la clave)'),
('MET_SCRIPTS','etapa','Metadata','Etapa de la consigna a la que pertenece el script'),
('MET_ENTIDADES','tipo','Metadata','TABLA o VISTA'),
('MET_ENTIDADES','filas','Metadata','Filas de la tabla al cierre de la ingesta (ANALYZE)'),
('MET_ARCHIVOS','archivo','Metadata','Ruta del archivo desde la carpeta del TP'),
('MET_ARCHIVOS','separador','Metadata','Separador de campos del archivo'),
('MET_ARCHIVOS','tabla_txt','Metadata','Tabla TXT_ a la que se baja'),
('MET_ARCHIVOS','opcional','Metadata','El archivo puede no venir en la ingesta'),
('MET_ENCABEZADOS','archivo','Metadata','Ruta del archivo'),
('MET_ENCABEZADOS','posicion','Metadata','Posición de la columna en el archivo, desde 1'),
('MET_ENCABEZADOS','encabezado','Metadata','Nombre de la columna en el archivo'),
('MET_ATRIBUTOS','tipo','Metadata','Tipo de dato del campo'),
('MET_FORMATO','tipo','Metadata','Tipo destino en TMP_'),
('MET_FORMATO','nulo_permitido','Metadata','El campo admite nulos'),
('MET_FORMATO','es_pk','Metadata','El campo integra la clave primaria'),
('MET_FORMATO','ref_tabla','Metadata','Tabla referida por la clave foránea'),
('MET_FORMATO','ref_campo','Metadata','Campo referido por la clave foránea'),
('MET_FORMATO','dominio','Metadata','Regla de dominio (PAIS, CP5, RANGO_0_1, POSITIVO, NO_NEGATIVO, BOOL01, SCORE_1_5, CIUDAD)'),
('MET_FORMATO','campo_pais','Metadata','Para CP5, campo de la misma fila con el país'),
('MET_PAISES','pais_origen','Metadata','Nombre del país en la fuente'),
('MET_PAISES','pais_estandar','Metadata','Nombre estándar en el DWA'),
('MET_PAISES','pais_world','Metadata','Nombre en world-data-2023'),
('MET_PAISES_CP5','pais','Metadata','País con código postal de 5 dígitos'),
('MET_TABLEROS','tablero','Metadata','Nombre del tablero'),
('MET_TABLEROS','archivo','Metadata','Archivo Streamlit del tablero'),
('MET_TABLEROS','fuentes','Metadata','Tablas que lee el tablero'),
('MET_LINAJE','tabla','Metadata','Tabla destino'),
('MET_LINAJE','campo','Metadata','Campo destino'),
('MET_LINAJE','origen_tabla','Metadata','Tabla o archivo CSV de origen; NULL si el campo lo genera el proceso'),
('MET_LINAJE','origen_campo','Metadata','Campo de origen; NULL si el valor no sale de un campo puntual'),
('MET_LINAJE','transformacion','Metadata','Regla que lleva del origen al destino'),
('MET_LINAJE','script','Metadata','Script que escribe el campo'),
('MET_RESPONSABLES','*','Metadata','Área dueña de cada tabla de origen, a la que se le avisan sus incidencias'),
('MET_RESPONSABLES','tabla_origen','Metadata','Tabla de origen'),
('MET_RESPONSABLES','area','Metadata','Área responsable del dato en el sistema de origen'),
('DQM_INCIDENCIAS','*','DQM','Incidencias por área: qué corregir o revisar en el origen, por ingesta'),
('DQM_INCIDENCIAS','ingesta','DQM','Ingesta en la que se detectó'),
('DQM_INCIDENCIAS','area','DQM','Área responsable (MET_RESPONSABLES)'),
('DQM_INCIDENCIAS','estado','DQM','Corregido en el DWA, A verificar, Rechazado o Falta el dato'),
('DQM_INCIDENCIAS','origen','DQM','De dónde sale: correccion (DQM_CORRECCIONES), error (DQM_ERRORES) o faltante (dato vacío en el DWA)'),
('DQM_INCIDENCIAS','tabla_origen','DQM','Tabla de origen del dato'),
('DQM_INCIDENCIAS','clave','DQM','Clave de negocio de la fila'),
('DQM_INCIDENCIAS','campo','DQM','Campo con el problema'),
('DQM_INCIDENCIAS','valor_origen','DQM','Valor recibido del origen'),
('DQM_INCIDENCIAS','valor_dwa','DQM','Valor que quedó en el DWA'),
('DQM_INCIDENCIAS','problema','DQM','Qué está mal'),
('DQM_INCIDENCIAS','accion','DQM','Qué tiene que hacer el área'),
('DQM_INCIDENCIAS','evidencia','DQM','Por qué se sabe');

-- Etapa: 3 · Actualización (pasos 9a, 10 y 11)
-- Descripción: Fija la Ingesta2, vacía el área temporal, baja las novedades y las dos tablas externas (customers_score y world-data-2023) a TXT_, y agrega sus reglas a la Metadata.

UPDATE DQM_CONTEXTO SET ingesta = 2, inicio = current_timestamp;

-- El área temporal guarda solo la ingesta en curso: la Ingesta1 ya está en el DWA y en el DQM.
DELETE FROM TXT_CATEGORIES; DELETE FROM TXT_CUSTOMERS; DELETE FROM TXT_EMPLOYEES; DELETE FROM TXT_EMPLOYEE_TERRITORIES;
DELETE FROM TXT_ORDER_DETAILS; DELETE FROM TXT_ORDERS; DELETE FROM TXT_PRODUCTS; DELETE FROM TXT_REGIONS;
DELETE FROM TXT_SHIPPERS; DELETE FROM TXT_SUPPLIERS; DELETE FROM TXT_TERRITORIES; DELETE FROM TXT_BAJAS;

-- Novedades: mismas columnas que Ingesta1; todas con separador ','.
INSERT INTO TXT_CUSTOMERS SELECT row_number() OVER (), * FROM read_csv('Datos-20261119/ingesta2/ingesta2/customers - novedades.csv', all_varchar = true, header = true, delim = ',');
INSERT INTO TXT_ORDERS SELECT row_number() OVER (), * FROM read_csv('Datos-20261119/ingesta2/ingesta2/orders - novedades.csv', all_varchar = true, header = true, delim = ',');
INSERT INTO TXT_ORDER_DETAILS SELECT row_number() OVER (), * FROM read_csv('Datos-20261119/ingesta2/ingesta2/order_details - novedades.csv', all_varchar = true, header = true, delim = ',');
INSERT INTO TXT_PRODUCTS SELECT row_number() OVER (), * FROM read_csv('Datos-20261119/ingesta2/ingesta2/products - novedades.csv', all_varchar = true, header = true, delim = ',');

-- Paso 11. Score de clientes (separador ';').
CREATE TABLE TXT_CUSTOMERS_SCORE (fila INTEGER, customerID VARCHAR, score VARCHAR);
INSERT INTO TXT_CUSTOMERS_SCORE SELECT row_number() OVER (), * FROM read_csv('Datos-20261119/ingesta2/ingesta2/customers_score.csv', all_varchar = true, header = true, delim = ';');

-- Paso 10. Datos de países. El encabezado original trae espacios, símbolos y un salto de
-- línea embebido: se renombran los campos; la equivalencia queda en MET_ATRIBUTOS.
CREATE TABLE TXT_WORLD_DATA (fila INTEGER, pais VARCHAR, densidad VARCHAR, abreviatura VARCHAR, tierra_agricola_pct VARCHAR,
    superficie_km2 VARCHAR, fuerzas_armadas VARCHAR, tasa_natalidad VARCHAR, codigo_telefonico VARCHAR, capital VARCHAR,
    emisiones_co2 VARCHAR, ipc VARCHAR, ipc_variacion_pct VARCHAR, moneda VARCHAR, tasa_fertilidad VARCHAR,
    superficie_forestal_pct VARCHAR, precio_nafta VARCHAR, pbi VARCHAR, matricula_primaria_pct VARCHAR,
    matricula_terciaria_pct VARCHAR, mortalidad_infantil VARCHAR, ciudad_mayor VARCHAR, esperanza_vida VARCHAR,
    mortalidad_materna VARCHAR, salario_minimo VARCHAR, idioma_oficial VARCHAR, gasto_salud_bolsillo_pct VARCHAR,
    medicos_por_mil VARCHAR, poblacion VARCHAR, participacion_laboral_pct VARCHAR, recaudacion_pct VARCHAR,
    tasa_impositiva_total VARCHAR, tasa_desempleo VARCHAR, poblacion_urbana VARCHAR, latitud VARCHAR, longitud VARCHAR);
INSERT INTO TXT_WORLD_DATA SELECT row_number() OVER (), * FROM read_csv('Datos-20261119/ingesta2/ingesta2/world-data-2023.csv',
    all_varchar = true, header = true, delim = ',', quote = '"', escape = '"', strict_mode = false);

INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
SELECT 2, '30_txt_ingesta2.sql', origen, destino, 'CARGA', leidas, escritas, leidas - escritas
FROM (
              SELECT 'customers - novedades.csv' origen, 'TXT_CUSTOMERS' destino, (SELECT count(*) FROM read_csv('Datos-20261119/ingesta2/ingesta2/customers - novedades.csv', all_varchar = true, delim = ',')) leidas, (SELECT count(*) FROM TXT_CUSTOMERS) escritas
    UNION ALL SELECT 'orders - novedades.csv', 'TXT_ORDERS',
        (SELECT count(*) FROM read_csv('Datos-20261119/ingesta2/ingesta2/orders - novedades.csv', all_varchar = true, delim = ',')),
        (SELECT count(*) FROM TXT_ORDERS)
    UNION ALL SELECT 'order_details - novedades.csv', 'TXT_ORDER_DETAILS',
        (SELECT count(*) FROM read_csv('Datos-20261119/ingesta2/ingesta2/order_details - novedades.csv', all_varchar = true, delim = ',')),
        (SELECT count(*) FROM TXT_ORDER_DETAILS)
    UNION ALL SELECT 'products - novedades.csv', 'TXT_PRODUCTS',
        (SELECT count(*) FROM read_csv('Datos-20261119/ingesta2/ingesta2/products - novedades.csv', all_varchar = true, delim = ',')),
        (SELECT count(*) FROM TXT_PRODUCTS)
    UNION ALL SELECT 'customers_score.csv', 'TXT_CUSTOMERS_SCORE',
        (SELECT count(*) FROM read_csv('Datos-20261119/ingesta2/ingesta2/customers_score.csv', all_varchar = true, delim = ';')),
        (SELECT count(*) FROM TXT_CUSTOMERS_SCORE)
    UNION ALL SELECT 'world-data-2023.csv', 'TXT_WORLD_DATA',
        (SELECT count(*) FROM read_csv('Datos-20261119/ingesta2/ingesta2/world-data-2023.csv', all_varchar = true, delim = ',', quote = '"', escape = '"', strict_mode = false)),
        (SELECT count(*) FROM TXT_WORLD_DATA)
);

-- Linaje de world-data: el campo renombrado y su encabezado original, por posición.
INSERT INTO MET_LINAJE
SELECT 'TXT_WORLD_DATA', t.column_name, 'world-data-2023.csv', o.column_name,
       'texto tal como viene; encabezado renombrado', '30_txt_ingesta2.sql'
FROM (SELECT column_name, column_index FROM duckdb_columns()
      WHERE table_name = 'TXT_WORLD_DATA' AND column_name <> 'fila') t
JOIN (SELECT column_name, row_number() OVER () + 1 AS column_index
      FROM (DESCRIBE SELECT * FROM read_csv('Datos-20261119/ingesta2/ingesta2/world-data-2023.csv',
            all_varchar = true, header = true, delim = ',', quote = '"', escape = '"', strict_mode = false))) o
  USING (column_index);

-- Bajas (opcional): bajas.csv en la carpeta de la ingesta, con tabla de origen y clave de negocio.
-- Ninguna ingesta de la cátedra lo trae. Se lee junto con sql/bajas_plantilla.csv (solo encabezado)
-- para que la lectura no falle cuando el archivo no está.
SET VARIABLE bajas = (SELECT coalesce(list(file), []) FROM glob('Datos-20261119/ingesta2/ingesta2/bajas.csv'));
INSERT INTO TXT_BAJAS SELECT row_number() OVER (), tabla, clave
FROM read_csv(list_concat(['sql/bajas_plantilla.csv'], getvariable('bajas')), all_varchar = true, header = true, delim = ',');
INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
SELECT 2, '30_txt_ingesta2.sql', 'bajas.csv', 'TXT_BAJAS', 'CARGA', count(*), count(*), 0 FROM TXT_BAJAS;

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
CREATE OR REPLACE VIEW V_TXT_LARGO AS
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
UNION ALL SELECT 'territories', * FROM (UNPIVOT (SELECT fila, coalesce(COLUMNS(* EXCLUDE (fila)), '') FROM TXT_TERRITORIES) ON COLUMNS(* EXCLUDE (fila)) INTO NAME campo VALUE valor)
UNION ALL SELECT 'customers_score', * FROM (UNPIVOT (SELECT fila, coalesce(COLUMNS(* EXCLUDE (fila)), '') FROM TXT_CUSTOMERS_SCORE) ON COLUMNS(* EXCLUDE (fila)) INTO NAME campo VALUE valor)
UNION ALL SELECT 'world_data', * FROM (UNPIVOT (SELECT fila, coalesce(COLUMNS(* EXCLUDE (fila)), '') FROM TXT_WORLD_DATA) ON COLUMNS(* EXCLUDE (fila)) INTO NAME campo VALUE valor);

INSERT INTO MET_DESCRIPCIONES VALUES
('TXT_CUSTOMERS_SCORE','*','Temporal sin formato','Copia textual de customers_score.csv'),
('TXT_WORLD_DATA','*','Temporal sin formato','Copia textual de world-data-2023.csv con los encabezados renombrados');

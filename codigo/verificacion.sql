-- Verificación del TP contra la consigna, cláusula por cláusula.
-- Uso, desde codigo/: python run.py && python verificacion.py; abrir verificacion.sqlite en SQLiteStudio,
-- pegar este archivo en el editor SQL y ejecutar cada consulta (cursor sobre ella y F9).
-- Las tablas CSV_* y CSV2_* son los archivos originales tal como vienen.


-- ==========================================================================================
-- Requisitos generales
-- ==========================================================================================

-- G1. Scripts e inventario
-- Consigna: Desarrollar scripts para cada tarea. Llevar un inventario de scripts en una tabla con
--           identificación.

-- [G1.0] El inventario tiene cada script con su etapa.
--   Tiene que dar: Los 24 scripts más la carga de CSV de run.py, cada uno con la etapa y el paso de la consigna
--   que cubre. Es el inventario con identificación (el nombre es la clave).
SELECT script, etapa
FROM MET_SCRIPTS
ORDER BY script;

-- G2. LOG de ejecución
-- Consigna: Toda ejecución de un scripts debe quedar registrada en una tabla de LOG con inicio, fin y
--           resultado.

-- [G2.0] Cuántas ejecuciones hubo por ingesta y cuántas terminaron OK.
--   Tiene que dar: 38 ejecuciones, las 38 OK: los scripts de cada ingesta más la carga de CSV de cada una. Las
--   2 sin ingesta son 0_1 y 0_2, que crean el DQM y la Metadata antes de fijar la Ingesta1.
SELECT ingesta, COUNT(*) AS ejecuciones,
       SUM(resultado = 'OK') AS ok,
       MIN(inicio) AS primera, MAX(fin) AS ultima
FROM DQM_LOG
GROUP BY ingesta;

-- [G2.1] Las primeras filas del LOG, con inicio, fin y resultado.
--   Tiene que dar: Cada ejecución tiene inicio, fin y resultado, que es lo que pide la consigna. log_id es un
--   UUID v7: empieza por la hora y sigue con un contador, así ordenar por log_id da el orden de
--   ejecución. Las horas y los identificadores son los de la corrida: al correr run.py de nuevo
--   cambian.
SELECT log_id, script, ingesta, inicio, fin, resultado
FROM DQM_LOG
ORDER BY log_id
LIMIT 8;

-- G3. Controles, perfilado y huella en el DQM
-- Consigna: Los controles de calidad de cada campo/tabla deben quedar persistidos en el DQM. También debe
--           persistirse un perfilado (totales de control) de cada tabla validada en el DQM. Todo proceso de
--           transformación o copia de datos debe persistir una huella en el DQM.

-- [G3.0] Controles persistidos por ingesta y propósito.
--   Tiene que dar: proposito dice para qué sirve cada control. diagnostico: mide los datos tal como llegan,
--   antes de corregir; no decide nada. filtro: la misma validación sobre los datos ya
--   corregidos, más los controles de integración; la fila que lo falla no pasa y la tabla que
--   supera el umbral se rechaza. informativo: señala algo para revisar en el origen y nunca
--   bloquea. Ingesta1: 128 errores de diagnóstico, 0 de filtro; los 6 informativos son 11078 a
--   11080, pedidos sin líneas que copian la cabecera de otro (3 + 3). Ingesta2: 28 de
--   diagnóstico; el único de filtro es la fila de world-data con el nombre ilegible, que se
--   rechaza; los 11 informativos son 8 clientes sin score, 2 clientes que cambian de ciudad y
--   conservan el código postal, y 1 cliente que cambia de razón social conservando contacto,
--   dirección y teléfono.
SELECT ingesta, proposito, COUNT(*) AS controles, SUM(errores) AS errores
FROM DQM_CONTROLES
GROUP BY ingesta, proposito;

-- [G3.1] Perfilado: tablas y campos perfilados por ingesta.
--   Tiene que dar: Se perfilaron 20 tablas en la Ingesta1 (11 CSV y 9 del DWA) y 15 en la Ingesta2.
SELECT ingesta, COUNT(DISTINCT tabla) AS tablas, COUNT(*) AS campos
FROM DQM_PERFIL
GROUP BY ingesta;

-- [G3.2] Huellas por script y acción, en orden de ejecución.
--   Tiene que dar: Cada paso que mueve datos dejó huella: carga de CSV (run.py), paso a TMP_, altas,
--   modificaciones y bajas en el DWA, recálculos, perfilado y publicaciones.
SELECT script, accion, COUNT(*) AS huellas
FROM DQM_PROCESOS
GROUP BY script, accion
ORDER BY MIN(proceso_id);

-- ==========================================================================================
-- Etapa 1 · Adquisición
-- ==========================================================================================

-- 1. Analizar los CSV de Ingesta1
-- Consigna: Analizar las tablas (.CSV) incluidas en Ingesta1.

-- [1.0] Filas de cada CSV de Ingesta1.
--   Tiene que dar: Las 11 tablas de Ingesta1 con sus filas.
SELECT 'categories' AS archivo, COUNT(*) AS filas FROM CSV_CATEGORIES
UNION ALL SELECT 'customers', COUNT(*) FROM CSV_CUSTOMERS
UNION ALL SELECT 'employees', COUNT(*) FROM CSV_EMPLOYEES
UNION ALL SELECT 'employee_territories', COUNT(*) FROM CSV_EMPLOYEE_TERRITORIES
UNION ALL SELECT 'order_details', COUNT(*) FROM CSV_ORDER_DETAILS
UNION ALL SELECT 'orders', COUNT(*) FROM CSV_ORDERS
UNION ALL SELECT 'products', COUNT(*) FROM CSV_PRODUCTS
UNION ALL SELECT 'regions', COUNT(*) FROM CSV_REGIONS
UNION ALL SELECT 'shippers', COUNT(*) FROM CSV_SHIPPERS
UNION ALL SELECT 'suppliers', COUNT(*) FROM CSV_SUPPLIERS
UNION ALL SELECT 'territories', COUNT(*) FROM CSV_TERRITORIES;

-- [1.1] Los nulos llegan como el texto NULL.
--   Tiene que dar: Los nulos vienen como el texto NULL (60 de 91 regiones de clientes). Por eso la validación
--   trata 'NULL' y vacío como nulo.
SELECT 'customers.region' AS campo, COUNT(*) AS filas,
       SUM(region = 'NULL') AS texto_NULL FROM CSV_CUSTOMERS
UNION ALL
SELECT 'orders.shipRegion', COUNT(*), SUM(shipRegion = 'NULL') FROM CSV_ORDERS
UNION ALL
SELECT 'customers.fax', COUNT(*), SUM(fax = 'NULL') FROM CSV_CUSTOMERS;

-- 2. Comparar con el DER y adecuar
-- Consigna: Comparar la estructura de las tablas y el modelo de entidad relación. Adecuar si fuera
--           necesario.

-- [2.0] La regla de cada campo de orders, como la usa la validación.
--   Tiene que dar: Tipo, nulos, clave primaria y referencias de cada campo de orders, como en el DER de
--   Northwind. orderDate admite nulo por la adecuación descripta.
SELECT campo, tipo, nulo_permitido, es_pk, ref_tabla, ref_campo, dominio
FROM MET_FORMATO
WHERE tabla = 'orders';

-- 3a. Tablas TXT_ en texto
-- Consigna: Crear un juego de tablas TXT con todos los campos en formato TEXT o equivalente.

-- [3a.0] Tipo de las columnas de cada TXT_.
--   Tiene que dar: En cada TXT_ todas las columnas son VARCHAR (texto) menos 'fila', el número de línea del
--   CSV.
SELECT m.name AS tabla, COUNT(*) AS columnas,
       SUM(p.type = 'VARCHAR') AS en_texto,
       SUM(p.name = 'fila') AS columna_fila
FROM sqlite_master m, pragma_table_info(m.name) p
WHERE m.type = 'table' AND m.name LIKE 'TXT\_%' ESCAPE '\' AND m.name <> 'TXT_VALORES'
GROUP BY m.name;

-- 3b. Tablas TMP_ con tipos y clave primaria
-- Consigna: Crear un juego de tablas TMP con los tipos de datos correspondientes al DER. Incluir claves
--           primarias.

-- [3b.0] Clave primaria de cada TMP_.
--   Tiene que dar: Cada TMP_ tiene clave primaria; order_details y employee_territories, compuesta.
SELECT m.name AS tabla, group_concat(p.name, ' + ') AS clave_primaria
FROM sqlite_master m, pragma_table_info(m.name) p
WHERE m.type = 'table' AND m.name LIKE 'TMP\_%' ESCAPE '\' AND p.pk > 0
GROUP BY m.name;

-- [3b.1] Tipos de TMP_ORDERS según el DER.
--   Tiene que dar: Tipos del DER: enteros, decimales y fechas, no texto.
SELECT campo, tipo
FROM MET_ATRIBUTOS
WHERE tabla = 'TMP_ORDERS';

-- 3c. Bajar los CSV a las TXT_
-- Consigna: Bajar los CSV a estas tablas TXT.

-- [3c.0] Huella de la carga: filas leídas del CSV contra filas escritas en TXT_.
--   Tiene que dar: Cada CSV se bajó entero: filas leídas = filas escritas, 0 rechazadas.
SELECT origen, destino, filas_leidas, filas_escritas, filas_rechazadas
FROM DQM_PROCESOS
WHERE ingesta = 1 AND script = 'run.py (carga de CSV)';

-- [3c.1] Las mismas cuentas, leídas directo de los CSV.
--   Tiene que dar: Las cuentas leídas del CSV coinciden con la huella (833, 2.155, 91).
SELECT (SELECT COUNT(*) FROM CSV_ORDERS)        AS orders_csv,
       (SELECT COUNT(*) FROM CSV_ORDER_DETAILS) AS order_details_csv,
       (SELECT COUNT(*) FROM CSV_CUSTOMERS)     AS customers_csv;

-- 3d. Validar el formato de cada campo
-- Consigna: Validar cada campo de cada tabla para verificar si su contenido es compatible con el formato, de
--           forma que pueda ser convertida en su totalidad en su correspondiente TMP. Desarrollar y ejecutar
--           los scripts de validación sobre TXT.

-- [3d.0] Errores encontrados en Ingesta1 antes de corregir, por control.
--   Tiene que dar: 128 errores en la Ingesta1. El mayor es el código postal de 4 dígitos (74).
SELECT tipo_control, regla, COUNT(*) AS errores
FROM DQM_ERRORES
WHERE ingesta = 1 AND proposito = 'diagnostico'
GROUP BY tipo_control, regla
ORDER BY errores DESC;

-- [3d.1] Errores antes y después de corregir, por ingesta.
--   Tiene que dar: Ingesta1: 128 errores de diagnóstico, ninguno de filtro. Ingesta2: 28 de diagnóstico y 1 de
--   filtro (la fila de world-data del paso 9d). Los informativos no bloquean.
SELECT ingesta, proposito, COUNT(*) AS errores
FROM DQM_ERRORES
GROUP BY ingesta, proposito;

-- [3d.2] Correcciones aplicadas, por regla.
--   Tiene que dar: Cada error tiene su regla de corrección: 129 en la Ingesta1 y 25 en la Ingesta2.
SELECT ingesta, regla, COUNT(*) AS correcciones
FROM DQM_CORRECCIONES
GROUP BY ingesta, regla
ORDER BY ingesta, correcciones DESC;

-- [3d.3] En el CSV: fechas 1900-00-00 (el día 0 no existe).
--   Tiene que dar: Tres pedidos traen la fecha 1900-00-00, que no existe. Son las 6 correcciones
--   FECHA_CENTINELA (fecha de pedido y requerida).
SELECT orderID, orderDate, requiredDate, shippedDate
FROM CSV_ORDERS
WHERE orderDate LIKE '1900-00-00%'
   OR requiredDate LIKE '1900-00-00%'
   OR shippedDate LIKE '1900-00-00%';

-- [3d.4] En el CSV: códigos postales de 4 dígitos en países de 5 (México, España, Alemania).
--   Tiene que dar: 8 códigos postales de 4 dígitos en clientes y 66 en pedidos: 74 en total.
SELECT 'customers' AS tabla, COUNT(*) AS cp_de_4 FROM CSV_CUSTOMERS
 WHERE country IN ('Mexico','MX','Spain','Germany') AND postalCode GLOB '[0-9][0-9][0-9][0-9]'
UNION ALL SELECT 'orders', COUNT(*) FROM CSV_ORDERS
 WHERE shipCountry IN ('Mexico','MX','Spain','Germany') AND shipPostalCode GLOB '[0-9][0-9][0-9][0-9]'
UNION ALL SELECT 'suppliers', COUNT(*) FROM CSV_SUPPLIERS
 WHERE country IN ('Mexico','MX','Spain','Germany') AND postalCode GLOB '[0-9][0-9][0-9][0-9]'
UNION ALL SELECT 'employees', COUNT(*) FROM CSV_EMPLOYEES
 WHERE country IN ('Mexico','MX','Spain','Germany') AND postalCode GLOB '[0-9][0-9][0-9][0-9]';

-- [3d.5] Lo mismo según el DQM: correcciones CP_CERO por tabla.
--   Tiene que dar: El DQM corrigió exactamente esas 74: 8 en clientes y 66 en pedidos.
SELECT tabla, COUNT(*) AS correcciones
FROM DQM_CORRECCIONES
WHERE regla = 'CP_CERO'
GROUP BY tabla;

-- [3d.6] En el CSV: país escrito MX.
--   Tiene que dar: Los dos clientes con país MX, que pasan a Mexico.
SELECT customerID, city, country FROM CSV_CUSTOMERS WHERE country = 'MX';

-- [3d.7] En el CSV: la razón social de BLONP contra lo que dicen sus pedidos.
--   Tiene que dar: El cliente dice 'Blondesddsl' y sus 11 pedidos a la misma dirección dicen 'Blondel'. El DWA
--   toma 'Blondel'.
SELECT 'cliente' AS fuente, companyName AS nombre, address AS direccion, 1 AS filas
FROM CSV_CUSTOMERS WHERE customerID = 'BLONP'
UNION ALL
SELECT 'pedidos', shipName, shipAddress, COUNT(*)
FROM CSV_ORDERS WHERE customerID = 'BLONP'
GROUP BY shipName, shipAddress;

-- [3d.8] En el CSV: dirección y ciudad de QUEDE contra sus pedidos.
--   Tiene que dar: El cliente tiene la dirección cortada y el número pegado a la ciudad; sus 9 pedidos dicen
--   'Rua da Panificadora 12', 'Rio de Janeiro'.
SELECT 'cliente' AS fuente, address, city, 1 AS filas
FROM CSV_CUSTOMERS WHERE customerID = 'QUEDE'
UNION ALL
SELECT 'pedidos', shipAddress, shipCity, COUNT(*)
FROM CSV_ORDERS WHERE customerID = 'QUEDE'
GROUP BY shipAddress, shipCity;

-- [3d.9] En el CSV: dirección de BOLID y COMMI contra sus pedidos.
--   Tiene que dar: Las direcciones del cliente tienen las mismas partes que las de sus pedidos, en otro orden.
SELECT customerID, 'cliente' AS fuente, address, 1 AS filas
FROM CSV_CUSTOMERS WHERE customerID IN ('BOLID', 'COMMI')
UNION ALL
SELECT customerID, 'pedidos', shipAddress, COUNT(*)
FROM CSV_ORDERS WHERE customerID IN ('BOLID', 'COMMI')
GROUP BY customerID, shipAddress
ORDER BY 1, 2;

-- [3d.10] En el CSV: la región de las filas de Sao Paulo.
--   Tiene que dar: El proveedor 10 no trae región; los cuatro clientes de Sao Paulo dicen SP.
SELECT 'suppliers' AS tabla, supplierID AS clave, city, region FROM CSV_SUPPLIERS WHERE city = 'Sao Paulo'
UNION ALL
SELECT 'customers', customerID, city, region FROM CSV_CUSTOMERS WHERE city = 'Sao Paulo';

-- [3d.11] Cada corrección con su valor anterior, nuevo y evidencia (las que no son CP ni espacios).
--   Tiene que dar: Cada corrección con su evidencia. Coincide con lo que muestran las consultas anteriores
--   sobre los CSV.
SELECT ingesta, regla, tabla, clave, campo, valor_anterior, valor_nuevo, evidencia
FROM DQM_CORRECCIONES
WHERE regla NOT IN ('CP_CERO', 'ESPACIOS_DOBLES', 'CARACTER_CORRUPTO')
ORDER BY ingesta, regla, clave, campo;

-- 3e. Validar que no va a fallar la clave primaria
-- Consigna: Validar que no va a fallar la clave primaria.

-- [3e.0] En el CSV: filas contra claves distintas.
--   Tiene que dar: En ningún CSV hay claves repetidas: filas = claves distintas.
SELECT 'orders' AS tabla, COUNT(*) AS filas, COUNT(DISTINCT orderID) AS claves FROM CSV_ORDERS
UNION ALL SELECT 'order_details', COUNT(*), COUNT(DISTINCT orderID || '|' || productID) FROM CSV_ORDER_DETAILS
UNION ALL SELECT 'customers', COUNT(*), COUNT(DISTINCT customerID) FROM CSV_CUSTOMERS
UNION ALL SELECT 'products', COUNT(*), COUNT(DISTINCT productID) FROM CSV_PRODUCTS
UNION ALL SELECT 'employee_territories', COUNT(*), COUNT(DISTINCT employeeid || '|' || territoryid) FROM CSV_EMPLOYEE_TERRITORIES;

-- [3e.1] Lo que registró el DQM: indicador pk_duplicadas.
--   Tiene que dar: El indicador pk_duplicadas da 0 en todas las tablas de las dos ingestas.
SELECT ingesta, tabla, valor AS pk_duplicadas, cumple
FROM DQM_DECISIONES
WHERE indicador = 'pk_duplicadas'
ORDER BY ingesta, tabla;

-- 3f. Perfilado y validación básica
-- Consigna: Realizar un perfilado de los datos y una validación básica (Outliers, faltantes, etc.).

-- [3f.0] Perfil de order_details en la Ingesta1.
--   Tiene que dar: Perfil de cada campo, con outliers por rango intercuartílico (98 en precio, 87 en cantidad:
--   pedidos grandes, se conservan).
SELECT campo, filas, nulos, distintos, minimo, maximo,
       ROUND(promedio, 2) AS promedio, ROUND(desvio, 2) AS desvio, outliers
FROM DQM_PERFIL
WHERE ingesta = 1 AND tabla = 'order_details'
ORDER BY campo;

-- [3f.1] Las mismas cuentas, calculadas sobre el CSV.
--   Tiene que dar: Filas, distintos, mínimo, máximo y promedio de quantity calculados sobre el CSV dan lo mismo
--   que el perfil.
SELECT COUNT(*) AS filas,
       COUNT(DISTINCT quantity) AS distintos,
       MIN(CAST(quantity AS INTEGER)) AS minimo,
       MAX(CAST(quantity AS INTEGER)) AS maximo,
       ROUND(AVG(CAST(quantity AS REAL)), 2) AS promedio
FROM CSV_ORDER_DETAILS;

-- [3f.2] Faltantes: region de customers en el perfil y en el CSV.
--   Tiene que dar: Los 60 faltantes de región del perfil son los 60 'NULL' del CSV.
SELECT 'perfil' AS fuente, nulos FROM DQM_PERFIL
 WHERE ingesta = 1 AND tabla = 'customers' AND campo = 'region'
UNION ALL
SELECT 'CSV', COUNT(*) FROM CSV_CUSTOMERS WHERE region IN ('NULL', '');

-- 3g. Si la validación da bien, pasar a TMP_
-- Consigna: Si la validación da bien, pasar las tablas TXT a las tablas TMP.

-- [3g.0] Decisión por tabla de la Ingesta1.
--   Tiene que dar: Las 11 tablas quedaron con 0 % de filas con error después de corregir y fueron aceptadas.
SELECT tabla, indicador, valor, umbral, cumple, decision
FROM DQM_DECISIONES
WHERE ingesta = 1 AND etapa = 'INGESTA' AND indicador = 'pct_filas_con_error'
ORDER BY tabla;

-- [3g.1] Huella del paso TXT_ a TMP_ en las dos ingestas.
--   Tiene que dar: Ingesta1: todas las filas pasan a TMP_. Ingesta2: world-data pasa 194 de 195; la fila
--   rechazada queda contada.
SELECT ingesta, origen, destino, filas_leidas, filas_escritas, filas_rechazadas
FROM DQM_PROCESOS
WHERE script IN ('1_6_tmp.sql', '3_3_tmp_externas.sql')
ORDER BY ingesta, origen;

-- 3h. Integridad referencial sobre TMP_
-- Consigna: Desarrollar y ejecutar scripts de validación de la integridad referencial sobre las tablas TMP.

-- [3h.0] Controles de referencia de la Ingesta1.
--   Tiene que dar: 11 controles de referencia, uno por clave foránea del DER, todos con 0 errores.
SELECT tabla, campo, regla, evaluadas, errores
FROM DQM_CONTROLES
WHERE tipo_control = 'RI_TMP';

-- [3h.1] En el CSV: líneas sin pedido, líneas sin producto y pedidos sin cliente.
--   Tiene que dar: Calculado sobre los CSV: no hay huérfanos, igual que el control.
SELECT (SELECT COUNT(*) FROM CSV_ORDER_DETAILS
         WHERE orderID NOT IN (SELECT orderID FROM CSV_ORDERS))     AS lineas_sin_pedido,
       (SELECT COUNT(*) FROM CSV_ORDER_DETAILS
         WHERE productID NOT IN (SELECT productID FROM CSV_PRODUCTS)) AS lineas_sin_producto,
       (SELECT COUNT(*) FROM CSV_ORDERS
         WHERE customerID NOT IN (SELECT customerID FROM CSV_CUSTOMERS)) AS pedidos_sin_cliente;

-- 4. Tablas DQM
-- Consigna: Crear las tablas DQM para que soporten lo anterior.

-- [4.0] Tablas del DQM con su descripción.
--   Tiene que dar: Las tablas del DQM y lo que guarda cada una.
SELECT tabla, descripcion
FROM MET_ENTIDADES
WHERE capa = 'DQM' AND tipo = 'TABLA'
ORDER BY tabla;

-- ==========================================================================================
-- Etapa 2 · Ingeniería
-- ==========================================================================================

-- 5. Metadata que describe las entidades
-- Consigna: Crear el soporte para la Metadata y utilizarlo para describir las entidades.

-- [5.0] Entidades descriptas, por capa.
--   Tiene que dar: Toda tabla y vista de la base está descripta en MET_ENTIDADES, agrupada por capa.
SELECT capa, tipo, COUNT(*) AS entidades
FROM MET_ENTIDADES
GROUP BY capa, tipo
ORDER BY capa;

-- [5.1] Descripción de cada campo del hecho de ventas.
--   Tiene que dar: Cada campo del hecho tiene tipo, capa (DWA o Enriquecimiento) y descripción.
SELECT campo, tipo, capa, descripcion
FROM MET_ATRIBUTOS
WHERE tabla = 'DWA_FACT_VENTAS';

-- [5.2] Linaje de las ventas netas, desde el producto de datos hasta el CSV.
--   Tiene que dar: El linaje lleva importe_neto del producto de datos al hecho, del hecho al precio, del precio
--   a TMP_, a TXT_ y al CSV.
SELECT tabla, campo, origen_tabla, origen_campo, transformacion, script
FROM MET_LINAJE
WHERE tabla || '.' || campo IN (
  'DP01_VENTAS_CLIENTE_PAIS.importe_neto', 'DWA_FACT_VENTAS.importe_neto',
  'DWA_FACT_VENTAS.precio_unitario', 'TMP_ORDER_DETAILS.unitPrice', 'TXT_ORDER_DETAILS.unitPrice');

-- 6. Modelo dimensional, Memoria y Enriquecimiento
-- Consigna: Definir y crear el Modelo Dimensional del DWA y documentarlo en la Metadata. Debe incluir una
--           capa de Memoria y una de Enriquecimiento (datos derivados).

-- [6.0] Tablas del DWA y de la Memoria, con sus filas.
--   Tiene que dar: Siete dimensiones, dos hechos y las dos tablas de Memoria.
SELECT tabla, capa, descripcion FROM MET_ENTIDADES
WHERE capa IN ('DWA', 'Memoria') AND tipo = 'TABLA'
ORDER BY capa, tabla;

-- [6.1] Filas de cada tabla del modelo.
--   Tiene que dar: 1.097 días (1996 a 1998 más el 0 de fecha desconocida), 836 pedidos y 2.169 líneas.
SELECT 'DWA_DIM_TIEMPO' AS tabla, COUNT(*) AS filas FROM DWA_DIM_TIEMPO
UNION ALL SELECT 'DWA_DIM_PAIS', COUNT(*) FROM DWA_DIM_PAIS
UNION ALL SELECT 'DWA_DIM_TRANSPORTISTA', COUNT(*) FROM DWA_DIM_TRANSPORTISTA
UNION ALL SELECT 'DWA_DIM_EMPLEADO', COUNT(*) FROM DWA_DIM_EMPLEADO
UNION ALL SELECT 'DWA_DIM_PRODUCTO', COUNT(*) FROM DWA_DIM_PRODUCTO
UNION ALL SELECT 'DWA_DIM_CLIENTE', COUNT(*) FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_DESTINO', COUNT(*) FROM DWA_DIM_DESTINO
UNION ALL SELECT 'DWA_FACT_PEDIDOS', COUNT(*) FROM DWA_FACT_PEDIDOS
UNION ALL SELECT 'DWA_FACT_VENTAS', COUNT(*) FROM DWA_FACT_VENTAS;

-- [6.2] Grano del hecho de ventas: una fila por pedido y producto, y todas apuntan a dimensiones existentes.
--   Tiene que dar: 2.169 filas y 2.169 combinaciones de pedido y producto: el grano es la línea. Ninguna apunta
--   a una dimensión inexistente.
SELECT COUNT(*) AS filas,
       COUNT(DISTINCT pedido_id || '|' || producto_sk) AS pedido_producto,
       SUM(cliente_sk NOT IN (SELECT cliente_sk FROM DWA_DIM_CLIENTE)) AS sin_cliente,
       SUM(producto_sk NOT IN (SELECT producto_sk FROM DWA_DIM_PRODUCTO)) AS sin_producto,
       SUM(fecha_pedido_sk NOT IN (SELECT fecha_sk FROM DWA_DIM_TIEMPO)) AS sin_fecha
FROM DWA_FACT_VENTAS;

-- [6.3] Enriquecimiento: el importe neto es precio × cantidad × (1 − descuento) y el flete repartido suma el flete del pedido.
--   Tiene que dar: Los campos derivados están bien calculados en todas las filas: 0 diferencias.
SELECT
  (SELECT COUNT(*) FROM DWA_FACT_VENTAS
    WHERE ABS(importe_neto - precio_unitario * cantidad * (1 - descuento)) > 0.001) AS importe_mal,
  (SELECT COUNT(*) FROM (
     SELECT p.flete, SUM(v.flete_asignado) AS repartido
     FROM DWA_FACT_PEDIDOS p JOIN DWA_FACT_VENTAS v ON v.pedido_id = p.pedido_id
     GROUP BY p.pedido_id, p.flete)
    WHERE ABS(flete - repartido) > 0.01) AS flete_mal;

-- [6.4] Enriquecimiento: segmentos RFM de clientes y clase ABC de productos.
--   Tiene que dar: Enriquecimiento de cliente (RFM) y de producto (ABC).
SELECT 'RFM' AS indicador, segmento_rfm AS valor, COUNT(*) AS filas FROM DWA_DIM_CLIENTE GROUP BY segmento_rfm
UNION ALL
SELECT 'ABC', clase_abc, COUNT(*) FROM DWA_DIM_PRODUCTO GROUP BY clase_abc
ORDER BY 1, 3 DESC;

-- [6.5] Clave primaria y tipo de cada tabla que genera el flujo.
--   Tiene que dar: Todas las claves son VARCHAR(36) con un UUID v7, salvo la fecha AAAAMMDD de DWA_DIM_TIEMPO.
--   DQM_CONTEXTO no aparece porque es una sola fila de configuración, sin clave. En los hechos,
--   pedido_sk y venta_sk son la clave; el número de pedido sigue como dimensión degenerada.
SELECT m.name AS tabla, c.name AS clave, c.type AS tipo
FROM sqlite_master m, pragma_table_info(m.name) c
WHERE m.type = 'table' AND c.pk > 0
  AND (m.name GLOB 'DWA_*' OR m.name GLOB 'DWM_*' OR m.name GLOB 'DQM_*' OR m.name = 'MET_LINAJE')
ORDER BY m.name;

-- 7. DQM del DWA
-- Consigna: Diseñar y crear el DQM para poder persistir los procesos ejecutados sobre el DWA, los
--           descriptivos de cada entidad procesada y los indicadores de calidad. Documentar el diseño en la
--           Metadata.

-- [7.0] Descriptivos del DWA por ingesta.
--   Tiene que dar: Las 9 tablas del DWA perfiladas después de cada carga; en la Ingesta2, DWA_DIM_PAIS tiene
--   más campos porque se le sumó world-data.
SELECT ingesta, tabla, COUNT(*) AS campos_perfilados, MAX(filas) AS filas
FROM DQM_PERFIL
WHERE tabla LIKE 'DWA\_%' ESCAPE '\'
GROUP BY ingesta, tabla
ORDER BY ingesta, tabla;

-- [7.1] Descripción del DQM en la Metadata.
--   Tiene que dar: El diseño del DQM está documentado en la Metadata, campo por campo.
SELECT tabla, campo, descripcion
FROM MET_ATRIBUTOS
WHERE tabla = 'DQM_DECISIONES';

-- 8a. Controles de ingesta con indicadores y límites
-- Consigna: Definir los controles de calidad de ingesta para cada tabla, los datos que se persistirán en el
--           DQM y los indicadores y límites para aceptar o rechazar los datasets. Realizar y ejecutar los
--           scripts correspondientes. Tener en cuenta: outliers, datos faltantes, valores que no respetan
--           los formatos, etc.

-- [8a.0] Indicadores, umbral y decisión por tabla, Ingesta1.
--   Tiene que dar: Antes de corregir había hasta 88,89 % de filas con error (employees, por espacios dobles en
--   notes); después, 0 en todas. Las 11 tablas cumplen los tres umbrales y se aceptan.
SELECT tabla,
  MAX(CASE indicador WHEN 'pct_filas_con_error_antes' THEN valor END) AS pct_error_antes,
  MAX(CASE indicador WHEN 'pct_filas_con_error' THEN valor END) AS pct_error_despues,
  MAX(CASE indicador WHEN 'pk_duplicadas' THEN valor END) AS pk_duplicadas,
  MAX(CASE indicador WHEN 'errores_en_clave' THEN valor END) AS errores_en_clave,
  MAX(decision) AS decision
FROM DQM_DECISIONES
WHERE ingesta = 1 AND etapa = 'INGESTA'
GROUP BY tabla;

-- 8b. Controles de integración
-- Consigna: Definir los controles de calidad de integración para el conjunto de tablas, los datos que se
--           persistirán en el DQM y los indicadores y límites para aceptar o rechazar los datasets. Realizar
--           y ejecutar los scripts correspondientes. Tener en cuenta: la integridad referencial e
--           indicadores de comparación.

-- [8b.0] Integridad referencial y comparación entre capas, Ingesta1.
--   Tiene que dar: Integridad referencial al 100 % y comparación entre capas sin diferencias. Los 3 pedidos sin
--   líneas se informan.
SELECT tipo_control, tabla, campo, regla, evaluadas, errores
FROM DQM_CONTROLES
WHERE ingesta = 1 AND tipo_control IN ('RI_INTEGRACION', 'COMPARACION')
ORDER BY tipo_control, tabla, campo, regla;

-- [8b.1] Informativo: pedidos sin líneas que copian la cabecera de otro.
--   Tiene que dar: 11078 a 11080 copian la cabecera de 11075 a 11077 y no tienen líneas: queda como
--   informativo, no bloquea.
SELECT ingesta, valor AS pedido_copia, regla
FROM DQM_ERRORES
WHERE proposito = 'informativo' AND tipo_control = 'COMPARACION';

-- [8b.2] Decisión de integración y de la ingesta completa.
--   Tiene que dar: Todas las tablas pasan integración. La Ingesta1 se procesa TOTAL y la Ingesta2 PARCIAL, por
--   una fila rechazada.
SELECT ingesta, etapa, tabla, indicador, valor, umbral, decision
FROM DQM_DECISIONES
WHERE etapa = 'INGESTA_GLOBAL'
   OR (etapa = 'INTEGRACION' AND indicador = 'pct_ri_ok')
ORDER BY ingesta, etapa, tabla;

-- 8c. Ingestar en el DWA desde las TMP_ validadas
-- Consigna: Ingestar los datos de Ingesta1 en el DWA definido. Las datos se deben insertar desde las tablas
--           TMP validadas. Actualizar todas las capas. Siempre y cuando se superen los umbrales de calidad.
--           Tener en cuenta el orden de prevalencia.

-- [8c.0] Orden de carga de la Ingesta1, según la huella.
--   Tiene que dar: El orden de la huella es el orden de prevalencia: tiempo, país, transportista, empleado,
--   producto, cliente, destino, pedidos y ventas.
SELECT proceso_id, origen, destino, accion, filas_leidas, filas_escritas
FROM DQM_PROCESOS
WHERE ingesta = 1 AND script = '2_3_cargar_dwa.sql'
ORDER BY proceso_id;

-- [8c.1] Ventas netas cargadas en la Ingesta1 contra las calculadas sobre order_details.csv.
--   Tiene que dar: Las ventas netas de las 2.155 líneas cargadas en la Ingesta1 son iguales a las calculadas a
--   mano sobre order_details.csv.
SELECT (SELECT ROUND(SUM(importe_neto), 2) FROM DWA_FACT_VENTAS WHERE ingesta_alta = 1) AS dwa,
       (SELECT ROUND(SUM(unitPrice * quantity * (1 - discount)), 2) FROM CSV_ORDER_DETAILS) AS csv,
       (SELECT COUNT(*) FROM DWA_FACT_VENTAS WHERE ingesta_alta = 1) AS lineas_dwa,
       (SELECT COUNT(*) FROM CSV_ORDER_DETAILS) AS lineas_csv;

-- ==========================================================================================
-- Etapa 3 · Actualización
-- ==========================================================================================

-- 9a. Persistir la Ingesta2 en el área temporal
-- Consigna: Persistir en área temporal las tablas entregadas como Ingesta2.

-- [9a.0] Huella de la carga de la Ingesta2.
--   Tiene que dar: Las 4 novedades y las 2 tablas externas, completas.
SELECT origen, destino, filas_leidas, filas_escritas
FROM DQM_PROCESOS
WHERE ingesta = 2 AND script = 'run.py (carga de CSV)';

-- [9a.1] Las mismas cuentas en los CSV.
--   Tiene que dar: Las cuentas de los CSV coinciden con la huella.
SELECT (SELECT COUNT(*) FROM CSV2_CUSTOMERS) AS customers, (SELECT COUNT(*) FROM CSV2_ORDERS) AS orders,
       (SELECT COUNT(*) FROM CSV2_ORDER_DETAILS) AS order_details, (SELECT COUNT(*) FROM CSV2_PRODUCTS) AS products,
       (SELECT COUNT(*) FROM CSV2_CUSTOMERS_SCORE) AS score, (SELECT COUNT(*) FROM CSV2_WORLD_DATA) AS world_data;

-- 9b. Repetir los pasos de la Ingesta1
-- Consigna: Repetir los pasos definidos para Ingesta1 que sean adecuados para Ingesta2.

-- [9b.0] Scripts ejecutados en la Ingesta2, en orden.
--   Tiene que dar: Se repiten la carga de CSV, el perfilado, la validación, la corrección, la decisión, el paso
--   a TMP_, la integración, la carga del DWA, el enriquecimiento, la Memoria y el perfil del
--   DWA, más los scripts de las tablas nuevas.
SELECT log_id, script, resultado
FROM DQM_LOG
WHERE ingesta = 2
ORDER BY log_id;

-- 9c. Altas, bajas y modificaciones
-- Consigna: Considerar altas, bajas y modificaciones. Tener en cuenta el orden de prevalencia para las
--           actualizaciones.

-- [9c.0] Altas y modificaciones de la Ingesta2, por tabla.
--   Tiene que dar: Ingesta2: 3 pedidos nuevos con 14 líneas (altas), 3 pedidos, 2 clientes y 3 productos
--   modificados.
SELECT destino, accion, filas_leidas, filas_escritas
FROM DQM_PROCESOS
WHERE ingesta = 2 AND script = '2_3_cargar_dwa.sql'
ORDER BY proceso_id;

-- [9c.1] En el CSV: qué pedidos de las novedades son nuevos y cuáles ya estaban.
--   Tiene que dar: En el CSV: 11081 a 11083 no existían (altas); 11078 a 11080 ya existían (modificaciones).
SELECT orderID, customerID, orderDate,
       CASE WHEN orderID IN (SELECT orderID FROM CSV_ORDERS) THEN 'modificación' ELSE 'alta' END AS tipo
FROM CSV2_ORDERS;

-- [9c.2] En el CSV: precio de los productos de las novedades contra la Ingesta1.
--   Tiene que dar: Los tres productos de las novedades cambian de precio: son las 3 modificaciones de producto.
SELECT n.productID, n.productName, v.unitPrice AS precio_ingesta1, n.unitPrice AS precio_ingesta2
FROM CSV2_PRODUCTS n JOIN CSV_PRODUCTS v ON v.productID = n.productID;

-- [9c.3] Bajas: el control existe aunque no lleguen bajas.
--   Tiene que dar: El paso de bajas corre en las dos ingestas; ninguna trae un bajas.csv, así que da 0.
SELECT ingesta, origen, destino, accion, filas_leidas, filas_escritas
FROM DQM_PROCESOS
WHERE accion = 'BAJA' OR destino = 'TXT_BAJAS';

-- 9d. Cancelar, procesar en parte o completa
-- Consigna: Si hubiera errores se debe decidir si se cancela toda la actualización, se procesa en parte o en
--           su totalidad. Lo que suceda debe quedar registrado en el DQM.

-- [9d.0] Decisión registrada para cada ingesta.
--   Tiene que dar: La decisión de cada ingesta queda en el DQM: Ingesta1 TOTAL, Ingesta2 PARCIAL.
SELECT ingesta, indicador, valor, decision
FROM DQM_DECISIONES
WHERE etapa = 'INGESTA_GLOBAL';

-- [9d.1] La fila que no pasó y por qué.
--   Tiene que dar: La fila rechazada: el nombre del país (la clave) llegó ilegible y no se puede corregir. No
--   es un país de Northwind.
SELECT ingesta, tabla, fila, campo, valor, tipo_control, regla
FROM DQM_ERRORES
WHERE proposito = 'filtro';

-- 9e. Corregir el CSV y volver a ingestar
-- Consigna: Para el caso del presente TP es válido corregir el CSV si este tuviera un error y volver a
--           realizar la ingesta hasta que pase los controles.

-- [9e.0] Correcciones de la Ingesta2.
--   Tiene que dar: Las correcciones de la Ingesta2 sin editar el CSV: el cliente XXXXX y el score duplicado de
--   MEREP.
SELECT regla, tabla, clave, campo, valor_anterior, valor_nuevo, evidencia
FROM DQM_CORRECCIONES
WHERE ingesta = 2 AND regla <> 'CARACTER_CORRUPTO';

-- [9e.1] En el CSV: el pedido 11078 trae un cliente que no existe.
--   Tiene que dar: Calculado sobre el CSV: los datos de envío del pedido 11078 coinciden solo con OLDWO.
SELECT o.orderID, o.customerID, o.shipName, o.shipAddress, o.shipCity,
       (SELECT customerID FROM CSV_CUSTOMERS c
         WHERE c.companyName = o.shipName AND c.address = o.shipAddress AND c.city = o.shipCity) AS cliente_que_coincide
FROM CSV2_ORDERS o
WHERE o.customerID NOT IN (SELECT customerID FROM CSV_CUSTOMERS);

-- 9f. Memoria de los campos modificados
-- Consigna: Se debe considerar además la capa de Memoria para persistir la historia de los campos que han
--           sido modificados.

-- [9f.0] Campos modificados por la Ingesta2 en clientes y productos.
--   Tiene que dar: Cada campo modificado con su valor anterior y nuevo.
SELECT entidad, clave, campo, valor_anterior, valor_nuevo
FROM DWM_HISTORIA
WHERE entidad IN ('DWA_DIM_CLIENTE', 'DWA_DIM_PRODUCTO')
ORDER BY entidad, clave, campo;

-- [9f.1] Cambios en pedidos, por pedido.
--   Tiene que dar: Los tres pedidos que en la Ingesta1 eran copias cambian sus 13 campos de cabecera.
SELECT clave AS pedido, COUNT(*) AS campos_cambiados, group_concat(campo, ', ') AS campos
FROM DWM_HISTORIA
WHERE entidad = 'DWA_FACT_PEDIDOS'
GROUP BY clave;

-- [9f.2] Versiones de ALFKI y ANATR con su vigencia.
--   Tiene que dar: Cada cliente tiene dos versiones; la primera vale desde la ingesta 1 hasta la 2, la segunda
--   está vigente.
SELECT clave, version, motivo, ingesta_desde, ingesta_hasta, vigente,
       json_extract(fila, '$.ciudad') AS ciudad,
       json_extract(fila, '$.empresa') AS empresa
FROM DWM_VERSIONES
WHERE entidad = 'DWA_DIM_CLIENTE' AND clave IN ('ALFKI', 'ANATR')
ORDER BY clave, version;

-- [9f.3] Los clientes como estaban al cierre de la Ingesta1.
--   Tiene que dar: La Memoria permite ver la dimensión como estaba en la Ingesta1: ALFKI en Berlin.
SELECT clave, json_extract(fila, '$.ciudad') AS ciudad, json_extract(fila, '$.codigo_postal') AS cp
FROM DWM_VERSIONES
WHERE entidad = 'DWA_DIM_CLIENTE' AND clave IN ('ALFKI', 'ANATR')
  AND ingesta_desde <= 1 AND (ingesta_hasta IS NULL OR ingesta_hasta > 1);

-- 9g. Actualizar el Enriquecimiento
-- Consigna: Se debe considerar además actualizar la capa de Enriquecimiento para persistir los datos
--           derivados que se vean afectados.

-- [9g.0] Recálculos de la Ingesta2.
--   Tiene que dar: Después de la Ingesta2 se recalculan los derivados de los dos hechos, de clientes, productos
--   y empleados.
SELECT origen, destino, accion, filas_escritas
FROM DQM_PROCESOS
WHERE ingesta = 2 AND accion = 'RECALCULO';

-- [9g.1] Las ventas totales de OLDWO incluyen el pedido 11078 reasignado.
--   Tiene que dar: OLDWO tiene el pedido 11078 y sus ventas totales son la suma de sus líneas: el
--   enriquecimiento tomó el cambio.
SELECT c.cliente_id, c.cantidad_pedidos, ROUND(c.ventas_totales, 2) AS ventas_totales,
       (SELECT ROUND(SUM(v.importe_neto), 2) FROM DWA_FACT_VENTAS v
         JOIN DWA_FACT_PEDIDOS p ON p.pedido_id = v.pedido_id
         WHERE v.cliente_sk = c.cliente_sk AND p.activo = 1) AS suma_de_sus_lineas,
       (SELECT COUNT(*) FROM DWA_FACT_PEDIDOS p
         WHERE p.cliente_sk = c.cliente_sk AND p.pedido_id = 11078) AS tiene_11078
FROM DWA_DIM_CLIENTE c
WHERE c.cliente_id = 'OLDWO';

-- 9h. Scripts de actualización
-- Consigna: Desarrollar y ejecutar los scripts correspondientes para actualizar el DWA con los nuevos datos.

-- [9h.0] Filas del DWA que entraron o cambiaron en la Ingesta2.
--   Tiene que dar: Lo que tocó la Ingesta2 en el DWA. Los 83 clientes y 25 países modificados son por el score
--   y world-data (pasos 10 y 11).
SELECT 'DWA_FACT_PEDIDOS' AS tabla, SUM(ingesta_alta = 2) AS altas, SUM(ingesta_modif = 2 AND ingesta_alta = 1) AS modificadas FROM DWA_FACT_PEDIDOS
UNION ALL SELECT 'DWA_FACT_VENTAS', SUM(ingesta_alta = 2), SUM(ingesta_modif = 2 AND ingesta_alta = 1) FROM DWA_FACT_VENTAS
UNION ALL SELECT 'DWA_DIM_CLIENTE', SUM(ingesta_alta = 2), SUM(ingesta_modif = 2 AND ingesta_alta = 1) FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_PRODUCTO', SUM(ingesta_alta = 2), SUM(ingesta_modif = 2 AND ingesta_alta = 1) FROM DWA_DIM_PRODUCTO
UNION ALL SELECT 'DWA_DIM_PAIS', SUM(ingesta_alta = 2), SUM(ingesta_modif = 2 AND ingesta_alta = 1) FROM DWA_DIM_PAIS;

-- 9i. Actualizar el DQM
-- Consigna: Actualizar el DQM.

-- [9i.0] Filas del DQM por ingesta.
--   Tiene que dar: El DQM tiene registros propios de la Ingesta2 en todas sus tablas.
SELECT 'DQM_CONTROLES' AS tabla, ingesta, COUNT(*) AS filas FROM DQM_CONTROLES GROUP BY ingesta
UNION ALL SELECT 'DQM_ERRORES', ingesta, COUNT(*) FROM DQM_ERRORES GROUP BY ingesta
UNION ALL SELECT 'DQM_CORRECCIONES', ingesta, COUNT(*) FROM DQM_CORRECCIONES GROUP BY ingesta
UNION ALL SELECT 'DQM_PERFIL', ingesta, COUNT(*) FROM DQM_PERFIL GROUP BY ingesta
UNION ALL SELECT 'DQM_PROCESOS', ingesta, COUNT(*) FROM DQM_PROCESOS GROUP BY ingesta
UNION ALL SELECT 'DQM_DECISIONES', ingesta, COUNT(*) FROM DQM_DECISIONES GROUP BY ingesta;

-- 9j. Actualizar la Metadata
-- Consigna: Actualizar la Metadata.

-- [9j.0] Entidades por última ingesta que las tocó.
--   Tiene que dar: Las entidades marcadas con 2 fueron creadas o cambiaron de tamaño en la Ingesta2.
SELECT ingesta_actualizacion, COUNT(*) AS entidades
FROM MET_ENTIDADES
GROUP BY ingesta_actualizacion;

-- [9j.1] Campos agregados por la Ingesta2 al DWA.
--   Tiene que dar: Los campos nuevos del DWA quedaron documentados con su capa.
SELECT tabla, campo, capa, descripcion
FROM MET_ATRIBUTOS
WHERE ingesta_actualizacion = 2 AND tabla LIKE 'DWA\_%' ESCAPE '\';

-- 10. Vincular world-data-2023
-- Consigna: Considerar la tabla de países (World-Data-2023) y vincularla con las tablas que correspondan.
--           Modificar todos los componentes afectados (DQM, DWA, Metadata).

-- [10.0] Países del DWA con sus datos de world-data.
--   Tiene que dar: Los 25 países vinculados con población y PBI per cápita. Las celdas vacías son datos que
--   world-data no trae o trae ilegibles.
SELECT pais, nombre_world, abreviatura, capital, moneda, poblacion,
       ROUND(pbi_per_capita) AS pbi_per_capita
FROM DWA_DIM_PAIS
ORDER BY pais;

-- [10.1] En el CSV: los países con nombre distinto, tal como vienen.
--   Tiene que dar: En el archivo, UK, USA e Ireland tienen otro nombre, y los números vienen con $ y comas.
SELECT Country, Abbreviation, Population, GDP
FROM CSV2_WORLD_DATA
WHERE Country IN ('United Kingdom', 'United States', 'Republic of Ireland', 'Germany');

-- [10.2] Equivalencias de nombre usadas para el vínculo.
--   Tiene que dar: La tabla de equivalencias resuelve esas diferencias de nombre.
SELECT pais_origen, pais_estandar, pais_world
FROM MET_PAISES
WHERE pais_origen <> pais_world;

-- [10.3] DQM: control de vinculación y textos ilegibles anulados.
--   Tiene que dar: 0 países sin vincular; 23 textos ilegibles anulados y registrados.
SELECT 'vinculación' AS control, evaluadas, errores FROM DQM_CONTROLES
 WHERE tabla = 'DWA_DIM_PAIS' AND campo = 'nombre_world'
UNION ALL
SELECT 'caracteres ilegibles', NULL, COUNT(*) FROM DQM_CORRECCIONES WHERE regla = 'CARACTER_CORRUPTO';

-- 11. Vincular customers_score
-- Consigna: Considerar la tabla customer_score y vincularla con la tabla customer. Modificar todos los
--           componentes afectados (DQM, DWA, Metadata).

-- [11.0] En el CSV: MEREP aparece dos veces.
--   Tiene que dar: MEREP aparece con 4 y con 0. El 0 está fuera de 1 a 5, así que se descarta esa fila.
SELECT fila, customerID, score FROM CSV2_CUSTOMERS_SCORE WHERE customerID = 'MEREP';

-- [11.1] En el CSV: clientes que no están en el archivo de score.
--   Tiene que dar: Los 8 clientes que no están en el archivo.
SELECT customerID FROM CSV_CUSTOMERS
WHERE customerID NOT IN (SELECT customerID FROM CSV2_CUSTOMERS_SCORE);

-- [11.2] En el DWA: clientes con y sin score.
--   Tiene que dar: 83 con score y 8 sin, que son los 8 de la consulta anterior.
SELECT COUNT(*) AS clientes, COUNT(score) AS con_score, COUNT(*) - COUNT(score) AS sin_score
FROM DWA_DIM_CLIENTE;

-- [11.3] Distribución del score: CSV (sin la fila descartada) contra DWA.
--   Tiene que dar: Cada valor de score tiene la misma cantidad de clientes en el CSV y en el DWA.
SELECT s.score, s.csv, d.dwa FROM
 (SELECT score, COUNT(*) AS csv FROM CSV2_CUSTOMERS_SCORE
   WHERE NOT (customerID = 'MEREP' AND score = '0') GROUP BY score) s
LEFT JOIN
 (SELECT CAST(score AS TEXT) AS score, COUNT(*) AS dwa FROM DWA_DIM_CLIENTE
   WHERE score IS NOT NULL GROUP BY score) d ON d.score = s.score
ORDER BY s.score;

-- ==========================================================================================
-- Etapa 4 · Publicación
-- ==========================================================================================

-- 12. Producto de datos
-- Consigna: Publicar un producto de datos resultante del DWA para un caso de negocio particular y un período
--           dado si corresponde. Desarrollar y ejecutar los scripts necesarios. Dejar huella en el DQM.
--           Dejar huella en la Metadata de ser necesario. Incluir los campos agregados a partir de Ingesta2
--           en algunos de los DP.

-- [12.0] Tamaño del producto y uso de los campos de la Ingesta2.
--   Tiene que dar: 189 filas de 1998, con el score y el PBI per cápita de la Ingesta2. 17 filas no tienen
--   score: son de clientes sin score.
SELECT COUNT(*) AS filas, ROUND(SUM(importe_neto), 2) AS ventas_netas,
       COUNT(score) AS filas_con_score, COUNT(pbi_per_capita) AS filas_con_pbi
FROM DP01_VENTAS_CLIENTE_PAIS;

-- [12.1] Las ventas de 1998 calculadas directo de los CSV de las dos ingestas.
--   Tiene que dar: Las ventas de 1998 calculadas directo de los CSV dan 445.509,07, igual que el producto de
--   datos.
WITH pedidos AS (
  SELECT orderID, orderDate FROM CSV2_ORDERS
  UNION ALL
  SELECT orderID, orderDate FROM CSV_ORDERS
  WHERE orderID NOT IN (SELECT orderID FROM CSV2_ORDERS)),
lineas AS (
  SELECT orderID, unitPrice, quantity, discount FROM CSV_ORDER_DETAILS
  UNION ALL
  SELECT orderID, unitPrice, quantity, discount FROM CSV2_ORDER_DETAILS)
SELECT ROUND(SUM(l.unitPrice * l.quantity * (1 - l.discount)), 2) AS ventas_1998_csv
FROM lineas l JOIN pedidos p ON p.orderID = l.orderID
WHERE substr(p.orderDate, 1, 4) = '1998';

-- [12.2] Huella en el DQM y descripción en la Metadata.
--   Tiene que dar: El producto dejó huella en el DQM y está descripto en la Metadata, con linaje de sus 21
--   campos.
SELECT 'DQM_PROCESOS' AS donde, accion AS que, filas_escritas AS filas FROM DQM_PROCESOS
 WHERE destino = 'DP01_VENTAS_CLIENTE_PAIS'
UNION ALL
SELECT 'MET_ENTIDADES', descripcion, NULL FROM MET_ENTIDADES WHERE tabla = 'DP01_VENTAS_CLIENTE_PAIS'
UNION ALL
SELECT 'MET_LINAJE', COUNT(*) || ' campos con linaje', NULL FROM MET_LINAJE WHERE tabla = 'DP01_VENTAS_CLIENTE_PAIS';

-- 13. Tableros
-- Consigna: Desarrollar y publicar un tablero para la visualización del producto de datos desarrollado.
--           Desarrollar y publicar un tablero de visualización que permita navegar por los datos persistidos
--           en el DQM. Dejar huella en el DQM y en Metadata de ser necesario.

-- [13.0] Tableros registrados en la Metadata.
--   Tiene que dar: Tablero del producto de datos, tablero del DQM y tablero de incidencias, registrados en la
--   Metadata.
SELECT tablero, archivo, fuentes FROM MET_TABLEROS;

-- [13.1] Huella de publicación en el DQM.
--   Tiene que dar: Huella de publicación de cada tablero en el DQM.
SELECT script, origen, destino, accion FROM DQM_PROCESOS
WHERE script = '4_2_tableros.sql';

-- [13.2] Incidencias por área y estado.
--   Tiene que dar: Lo que lee el tablero de incidencias: qué tiene que revisar cada área.
SELECT ingesta, area, estado, COUNT(*) AS incidencias
FROM DQM_INCIDENCIAS
GROUP BY ingesta, area, estado
ORDER BY ingesta, area, estado;

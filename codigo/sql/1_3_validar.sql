-- Etapa: 1 · Adquisición (pasos 3d y 3e)
-- Descripción: Valida cada campo de las TXT_ (formato, nulos, dominio, texto, completitud recuperable, clave primaria, referencias) y persiste el diagnóstico de los datos tal como llegan, antes de corregir, en DQM_CONTROLES y DQM_ERRORES.

-- Foto de V_TXT_TIPADO en TXT_VALORES: SQLite recalcula una vista cada vez que se la lee, y
-- los controles la leen muchas veces. 1_5_revalidar_decidir.sql la vuelve a tomar después de corregir.
DELETE FROM TXT_VALORES;
INSERT INTO TXT_VALORES SELECT * FROM V_TXT_TIPADO;

-- Ubicación de cada fila con región (clientes, proveedores, empleados y envíos): permite
-- detectar una región faltante que otra fila de la misma ciudad y país sí trae.
DROP VIEW IF EXISTS V_UBICACION;
CREATE VIEW V_UBICACION AS
SELECT tabla, fila, campo, valor,
       CASE WHEN trim(valor) IN ('', 'NULL') THEN NULL ELSE trim(valor) END AS region,
       trim(ciudad) AS ciudad, trim(pais) AS pais
FROM (
              SELECT 'customers' AS tabla, fila, 'region' AS campo, region AS valor, city AS ciudad, country AS pais FROM TXT_CUSTOMERS
    UNION ALL SELECT 'suppliers', fila, 'region', region, city, country FROM TXT_SUPPLIERS
    UNION ALL SELECT 'employees', fila, 'region', region, city, country FROM TXT_EMPLOYEES
    UNION ALL SELECT 'orders', fila, 'shipRegion', shipRegion, shipCity, shipCountry FROM TXT_ORDERS
);

-- Datos de envío unánimes de los pedidos de cada cliente (al menos dos pedidos): si todos
-- dicen lo mismo, son la referencia para la razón social y la dirección del cliente.
-- Los textos se comparan limpios: sin espacios al borde ni repetidos, y 'NULL' como nulo.
DROP VIEW IF EXISTS V_ENVIO_UNANIME;
CREATE VIEW V_ENVIO_UNANIME AS
SELECT cliente_id, count(*) AS pedidos,
       CASE WHEN count(DISTINCT nombre) = 1 THEN min(nombre) END AS nombre,
       CASE WHEN count(DISTINCT direccion) = 1 THEN min(direccion) END AS direccion,
       CASE WHEN count(DISTINCT ciudad) = 1 THEN min(ciudad) END AS ciudad,
       CASE WHEN count(DISTINCT cp) = 1 THEN min(cp) END AS cp
FROM (SELECT trim(customerID) AS cliente_id, nullif(replace(replace(replace(trim(coalesce(shipName, '')), '  ', ' '), '  ', ' '), '  ', ' '), 'NULL') AS nombre, nullif(replace(replace(replace(trim(coalesce(shipAddress, '')), '  ', ' '), '  ', ' '), '  ', ' '), 'NULL') AS direccion,
             nullif(replace(replace(replace(trim(coalesce(shipCity, '')), '  ', ' '), '  ', ' '), '  ', ' '), 'NULL') AS ciudad, nullif(replace(replace(replace(trim(coalesce(shipPostalCode, '')), '  ', ' '), '  ', ' '), '  ', ' '), 'NULL') AS cp
      FROM TXT_ORDERS)
GROUP BY cliente_id HAVING count(*) >= 2;

-- Cada cliente junto a lo que dicen todos sus pedidos, con los textos limpios.
DROP VIEW IF EXISTS V_CLIENTE_ENVIO;
CREATE VIEW V_CLIENTE_ENVIO AS
SELECT c.fila, c.companyName, c.address, nullif(replace(replace(replace(trim(coalesce(c.address, '')), '  ', ' '), '  ', ' '), '  ', ' '), 'NULL') AS direccion,
       nullif(replace(replace(replace(trim(coalesce(c.city, '')), '  ', ' '), '  ', ' '), '  ', ' '), 'NULL') AS ciudad, nullif(replace(replace(replace(trim(coalesce(c.postalCode, '')), '  ', ' '), '  ', ' '), '  ', ' '), 'NULL') AS cp,
       e.pedidos, e.nombre AS nombre_envio, e.direccion AS direccion_envio, e.ciudad AS ciudad_envio, e.cp AS cp_envio
FROM TXT_CUSTOMERS c JOIN V_ENVIO_UNANIME e ON e.cliente_id = trim(c.customerID);

-- Texto plegado: sin tildes, en minúsculas y sin espacios ni signos, para comparar nombres
-- que difieren solo en la escritura ("Galería" y "Galeria"). Los reemplazos van en etapas
-- (una subconsulta por cada doce) porque SQLite limita cuántas funciones se pueden anidar.
DROP VIEW IF EXISTS V_PLEGADO;
CREATE VIEW V_PLEGADO AS
SELECT texto, replace(replace(replace(replace(replace(replace(replace(plegado, '!', ''), '"', ''), ':', ''), ';', ''), '#', ''), '´', ''), '`', '') AS plegado FROM (
SELECT texto, replace(replace(replace(replace(replace(replace(replace(replace(replace(lower(replace(replace(plegado, 'Ñ', 'N'), 'Ç', 'C')), ' ', ''), '.', ''), ',', ''), '-', ''), '''', ''), '/', ''), '&', ''), '(', ''), ')', '') AS plegado FROM (
SELECT texto, replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(plegado, 'Ì', 'I'), 'Î', 'I'), 'Ï', 'I'), 'Ó', 'O'), 'Ò', 'O'), 'Ô', 'O'), 'Ö', 'O'), 'Õ', 'O'), 'Ú', 'U'), 'Ù', 'U'), 'Û', 'U'), 'Ü', 'U') AS plegado FROM (
SELECT texto, replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(plegado, 'ç', 'c'), 'Á', 'A'), 'À', 'A'), 'Â', 'A'), 'Ä', 'A'), 'Ã', 'A'), 'Å', 'A'), 'É', 'E'), 'È', 'E'), 'Ê', 'E'), 'Ë', 'E'), 'Í', 'I') AS plegado FROM (
SELECT texto, replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(plegado, 'î', 'i'), 'ï', 'i'), 'ó', 'o'), 'ò', 'o'), 'ô', 'o'), 'ö', 'o'), 'õ', 'o'), 'ú', 'u'), 'ù', 'u'), 'û', 'u'), 'ü', 'u'), 'ñ', 'n') AS plegado FROM (
SELECT texto, replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(plegado, 'á', 'a'), 'à', 'a'), 'â', 'a'), 'ä', 'a'), 'ã', 'a'), 'å', 'a'), 'é', 'e'), 'è', 'e'), 'ê', 'e'), 'ë', 'e'), 'í', 'i'), 'ì', 'i') AS plegado FROM (
SELECT texto, coalesce(texto, '') AS plegado FROM (SELECT companyName AS texto FROM V_CLIENTE_ENVIO UNION SELECT nombre_envio FROM V_CLIENTE_ENVIO UNION SELECT address FROM V_CLIENTE_ENVIO UNION SELECT direccion_envio FROM V_CLIENTE_ENVIO)
)
)
)
)
)
)
WHERE texto IS NOT NULL;

-- Letras de cada texto plegado, una fila por letra con la cantidad de veces que aparece:
-- dos direcciones con las mismas letras y cantidades tienen los mismos caracteres en otro orden.
DROP VIEW IF EXISTS V_LETRAS;
CREATE VIEW V_LETRAS AS
WITH RECURSIVE l (texto, resto, letra) AS (
    SELECT texto, plegado, '' FROM V_PLEGADO
    UNION ALL
    SELECT texto, substr(resto, 2), substr(resto, 1, 1) FROM l WHERE resto <> ''
)
SELECT texto, letra, count(*) AS veces FROM l WHERE letra <> '' GROUP BY texto, letra;

-- Clientes cuya razón social o dirección no coincide con lo que dicen todos sus pedidos:
--   empresa: el destinatario unánime difiere en letras (no solo en tildes, mayúsculas o
--            signos) y los pedidos van a la misma dirección, ciudad y CP del cliente.
--   dirección: la dirección de envío unánime tiene los mismos caracteres en otro orden y
--            la ciudad coincide.
DROP VIEW IF EXISTS V_COHERENCIA_CLIENTE;
CREATE VIEW V_COHERENCIA_CLIENTE AS
SELECT h.fila, 'companyName' AS campo, h.companyName AS valor, h.nombre_envio AS referencia, h.pedidos,
       'razón social = destinatario de sus pedidos' AS regla
FROM V_CLIENTE_ENVIO h
JOIN V_PLEGADO a ON a.texto = h.companyName
JOIN V_PLEGADO b ON b.texto = h.nombre_envio
WHERE h.nombre_envio IS NOT NULL AND h.direccion_envio = h.direccion AND h.ciudad_envio = h.ciudad
  AND h.cp_envio IS h.cp AND a.plegado <> b.plegado
UNION ALL
SELECT h.fila, 'address', h.address, h.direccion_envio, h.pedidos, 'dirección = dirección de envío de sus pedidos'
FROM V_CLIENTE_ENVIO h
WHERE h.direccion_envio IS NOT NULL AND h.ciudad_envio = h.ciudad AND h.direccion_envio <> h.direccion
  AND NOT EXISTS (SELECT letra, veces FROM V_LETRAS WHERE texto = h.address
                  EXCEPT SELECT letra, veces FROM V_LETRAS WHERE texto = h.direccion_envio)
  AND NOT EXISTS (SELECT letra, veces FROM V_LETRAS WHERE texto = h.direccion_envio
                  EXCEPT SELECT letra, veces FROM V_LETRAS WHERE texto = h.address);

-- Región única de cada (ciudad, país) entre las filas que la traen.
DROP VIEW IF EXISTS V_REGION_CIUDAD;
CREATE VIEW V_REGION_CIUDAD AS
SELECT ciudad, pais, min(region) AS region
FROM V_UBICACION WHERE region IS NOT NULL
GROUP BY ciudad, pais HAVING count(DISTINCT region) = 1;

-- Clave primaria de cada fila: los campos marcados es_pk en MET_FORMATO, en orden de nombre.
DROP VIEW IF EXISTS V_CLAVE_PK;
CREATE VIEW V_CLAVE_PK AS
SELECT tabla, fila, group_concat(campo, '+') AS campos_pk, group_concat(coalesce(valor_limpio, '<nulo>'), '|') AS clave
FROM (SELECT tabla, fila, campo, valor_limpio FROM TXT_VALORES WHERE es_pk ORDER BY tabla, fila, campo)
GROUP BY tabla, fila;

-- Errores vigentes sobre las TXT_ (según la foto de TXT_VALORES). 1_5_revalidar_decidir.sql la vuelve a leer después de corregir.
DROP VIEW IF EXISTS V_ERRORES;
CREATE VIEW V_ERRORES AS
-- Formato: el valor no se puede convertir al tipo de la TMP_ (paso 3d)
SELECT tabla, fila, campo, valor, 'FORMATO' AS tipo_control, 'convertible a ' || tipo AS regla
FROM TXT_VALORES
WHERE valor_limpio IS NOT NULL AND (
       (tipo = 'INTEGER'    AND (numero IS NULL OR instr(valor_limpio, '.') > 0))
    OR (tipo = 'DECIMAL'    AND numero IS NULL)
    OR (tipo = 'TIMESTAMP'  AND (valor_limpio NOT GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]*'
                                 OR date(substr(valor_limpio, 1, 10)) IS NOT substr(valor_limpio, 1, 10)))
    OR (tipo = 'BLOB'       AND valor_limpio NOT LIKE '0x%')
    OR (tipo = 'NUMERO_FMT' AND numero IS NULL))
UNION ALL
-- Nulo en un campo obligatorio
SELECT tabla, fila, campo, valor, 'NULO', 'obligatorio'
FROM TXT_VALORES
WHERE valor_limpio IS NULL AND NOT nulo_permitido
UNION ALL
-- Dominio de valores de un solo campo
SELECT tabla, fila, campo, valor, 'DOMINIO', dominio
FROM TXT_VALORES
WHERE valor_limpio IS NOT NULL AND (
       (dominio = 'PAIS'        AND valor_limpio NOT IN (SELECT pais_estandar FROM MET_PAISES))
    OR (dominio = 'RANGO_0_1'   AND NOT numero BETWEEN 0 AND 1)
    OR (dominio = 'POSITIVO'    AND numero <= 0)
    OR (dominio = 'NO_NEGATIVO' AND numero < 0)
    OR (dominio = 'BOOL01'      AND valor_limpio NOT IN ('0', '1'))
    OR (dominio = 'SCORE_1_5'   AND (numero IS NULL OR numero NOT IN (1, 2, 3, 4, 5)))
    OR (dominio = 'CIUDAD'      AND valor_limpio GLOB '[0-9]*'))
UNION ALL
-- Código postal de 5 dígitos según el país de la misma fila (el país se lee ya estandarizado)
SELECT cp.tabla, cp.fila, cp.campo, cp.valor, 'DOMINIO', 'CP5'
FROM TXT_VALORES cp
JOIN TXT_VALORES pa ON pa.tabla = cp.tabla AND pa.fila = cp.fila AND pa.campo = cp.campo_pais
JOIN MET_PAISES mp ON mp.pais_origen = pa.valor_limpio
WHERE cp.dominio = 'CP5' AND cp.valor_limpio IS NOT NULL
  AND mp.pais_estandar IN (SELECT pais FROM MET_PAISES_CP5)
  AND cp.valor_limpio NOT GLOB '[0-9][0-9][0-9][0-9][0-9]'
UNION ALL
-- Texto con caracteres corruptos: el carácter de reemplazo U+FFFD indica que el origen
-- perdió el carácter original al cambiar de codificación (world-data-2023)
SELECT tabla, fila, campo, valor, 'TEXTO', 'sin caracteres corruptos'
FROM TXT_VALORES
WHERE tipo = 'VARCHAR' AND instr(valor_limpio, char(65533)) > 0
UNION ALL
-- Espacios dobles dentro del texto (la exportación de origen los dejó en direcciones y nombres)
SELECT tabla, fila, campo, valor, 'TEXTO', 'sin espacios dobles'
FROM TXT_VALORES
WHERE tipo = 'VARCHAR' AND valor_limpio LIKE '%  %'
UNION ALL
-- Cliente que no coincide con lo que dicen todos sus pedidos (razón social, dirección)
SELECT 'customers', fila, campo, valor, 'COHERENCIA', regla FROM V_COHERENCIA_CLIENTE
UNION ALL
-- Región faltante que se puede recuperar: otra fila de la misma ciudad y país la trae
SELECT u.tabla, u.fila, u.campo, u.valor, 'COMPLETITUD', 'región recuperable por ciudad'
FROM V_UBICACION u JOIN V_REGION_CIUDAD r ON r.ciudad = u.ciudad AND r.pais = u.pais
WHERE u.region IS NULL
UNION ALL
-- Clave primaria duplicada (paso 3e): se marcan todas las filas de la clave repetida
SELECT k.tabla, k.fila, k.campos_pk, k.clave, 'PK', 'clave única'
FROM (SELECT V_CLAVE_PK.*, count(*) OVER (PARTITION BY tabla, clave) AS repeticiones FROM V_CLAVE_PK) AS k
WHERE k.repeticiones > 1
UNION ALL
-- Referencia inexistente: el valor no está ni en la TXT_ referida ni en el DWA
SELECT h.tabla, h.fila, h.campo, h.valor, 'RI_TXT', h.ref_tabla || '.' || h.ref_campo
FROM TXT_VALORES h
WHERE h.ref_tabla IS NOT NULL AND h.valor_limpio IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM TXT_VALORES p
                  WHERE p.tabla = h.ref_tabla AND p.campo = h.ref_campo AND p.valor_limpio = h.valor_limpio)
  AND NOT EXISTS (SELECT 1 FROM V_CLAVES_DWA d
                  WHERE d.tabla = h.ref_tabla AND d.campo = h.ref_campo AND d.valor = h.valor_limpio);

-- Controles aplicables a cada campo con datos, con sus errores vigentes.
DROP VIEW IF EXISTS V_CONTROLES;
CREATE VIEW V_CONTROLES AS
WITH aplicables AS (
    SELECT tabla, campo, 'FORMATO' AS tipo_control, 'convertible a ' || max(tipo) AS regla, count(*) AS evaluadas
    FROM TXT_VALORES GROUP BY tabla, campo
    UNION ALL
    SELECT tabla, campo, 'NULO', 'obligatorio', count(*)
    FROM TXT_VALORES WHERE NOT nulo_permitido GROUP BY tabla, campo
    UNION ALL
    SELECT tabla, campo, 'DOMINIO', max(dominio), count(*)
    FROM TXT_VALORES WHERE dominio IS NOT NULL GROUP BY tabla, campo
    UNION ALL
    SELECT tabla, campo, 'TEXTO', 'sin caracteres corruptos', count(*)
    FROM TXT_VALORES WHERE tipo = 'VARCHAR' GROUP BY tabla, campo
    UNION ALL
    SELECT tabla, campo, 'TEXTO', 'sin espacios dobles', count(*)
    FROM TXT_VALORES WHERE tipo = 'VARCHAR' GROUP BY tabla, campo
    UNION ALL
    SELECT tabla, campo, 'COMPLETITUD', 'región recuperable por ciudad', count(*)
    FROM V_UBICACION GROUP BY tabla, campo
    UNION ALL
    SELECT 'customers', r.campo, 'COHERENCIA', r.regla, (SELECT count(*) FROM TXT_CUSTOMERS)
    FROM (SELECT 'companyName' AS campo, 'razón social = destinatario de sus pedidos' AS regla
          UNION ALL SELECT 'address', 'dirección = dirección de envío de sus pedidos') r
    WHERE (SELECT count(*) FROM TXT_CUSTOMERS) > 0
    UNION ALL
    SELECT tabla, campo, 'RI_TXT', max(ref_tabla || '.' || ref_campo), count(*)
    FROM TXT_VALORES WHERE ref_tabla IS NOT NULL GROUP BY tabla, campo
    UNION ALL
    SELECT tabla, '*', 'PK', 'clave única', count(DISTINCT fila)
    FROM TXT_VALORES WHERE es_pk GROUP BY tabla
),
errores AS (
    SELECT tabla, CASE WHEN tipo_control = 'PK' THEN '*' ELSE campo END AS campo, tipo_control, regla,
           count(*) AS errores
    FROM V_ERRORES
    GROUP BY tabla, CASE WHEN tipo_control = 'PK' THEN '*' ELSE campo END, tipo_control, regla
)
SELECT a.tabla, a.campo, a.tipo_control, a.regla, a.evaluadas,
       coalesce(e.errores, 0) AS errores,
       round(100.0 * coalesce(e.errores, 0) / a.evaluadas, 2) AS pct_error
FROM aplicables a
LEFT JOIN errores e ON e.tabla = a.tabla AND lower(e.campo) = lower(a.campo) AND e.tipo_control = a.tipo_control
                    AND (e.tipo_control = 'PK' OR e.regla = a.regla);

INSERT INTO DQM_ERRORES (ingesta, proposito, tabla, fila, campo, valor, tipo_control, regla)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), 'diagnostico', tabla, fila, campo, valor, tipo_control, regla
FROM V_ERRORES;

INSERT INTO DQM_CONTROLES (ingesta, proposito, tabla, campo, tipo_control, regla, evaluadas, errores, pct_error)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), 'diagnostico', tabla, campo, tipo_control, regla, evaluadas, errores, pct_error
FROM V_CONTROLES;

INSERT INTO MET_DESCRIPCIONES (tabla, campo, capa, descripcion)
SELECT column1, column2, column3, column4 FROM (VALUES
    ('V_ERRORES','*','DQM','Errores vigentes sobre las TXT_ por formato, nulo, dominio, texto, completitud, PK y referencia'),
    ('V_UBICACION','*','DQM','Ciudad, país y región de cada fila de clientes, proveedores, empleados y envíos'),
    ('V_ENVIO_UNANIME','*','DQM','Destinatario, dirección, ciudad y CP de envío cuando todos los pedidos del cliente coinciden'),
    ('V_CLIENTE_ENVIO','*','DQM','Cada cliente junto a los datos de envío unánimes de sus pedidos'),
    ('V_PLEGADO','*','DQM','Razón social y direcciones sin tildes, mayúsculas, espacios ni signos'),
    ('V_LETRAS','*','DQM','Letras de cada dirección plegada, para detectar direcciones con las partes desordenadas'),
    ('V_COHERENCIA_CLIENTE','*','DQM','Clientes cuya razón social o dirección no coincide con la de todos sus pedidos'),
    ('V_REGION_CIUDAD','*','DQM','Región única de cada ciudad y país, para recuperar regiones faltantes'),
    ('V_CLAVE_PK','*','DQM','Clave primaria de cada fila de las TXT_'),
    ('V_CONTROLES','*','DQM','Controles aplicables por campo con sus errores vigentes')) t
WHERE NOT EXISTS (SELECT 1 FROM MET_DESCRIPCIONES m WHERE m.tabla = t.column1 AND m.campo = t.column2);

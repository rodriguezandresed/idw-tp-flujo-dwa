-- Etapa: 1 · Adquisición (pasos 3d y 3e)
-- Descripción: Valida cada campo de las TXT_ (formato, nulos, dominio, texto, completitud recuperable, clave primaria, referencias) y persiste el resultado "antes" de corregir en DQM_CONTROLES y DQM_ERRORES.

-- Ubicación de cada fila con región (clientes, proveedores, empleados y envíos): permite
-- detectar una región faltante que otra fila de la misma ciudad y país sí trae.
CREATE OR REPLACE VIEW V_UBICACION AS
WITH u AS (
              SELECT 'customers' AS tabla, fila, 'region' AS campo, region AS valor, city AS ciudad, country AS pais FROM TXT_CUSTOMERS
    UNION ALL SELECT 'suppliers', fila, 'region', region, city, country FROM TXT_SUPPLIERS
    UNION ALL SELECT 'employees', fila, 'region', region, city, country FROM TXT_EMPLOYEES
    UNION ALL SELECT 'orders', fila, 'shipRegion', shipRegion, shipCity, shipCountry FROM TXT_ORDERS
)
SELECT tabla, fila, campo, valor,
       CASE WHEN trim(valor) IN ('', 'NULL') THEN NULL ELSE trim(valor) END AS region,
       trim(ciudad) AS ciudad, trim(pais) AS pais
FROM u;

-- plegar(x): texto sin tildes, en minúsculas y solo con letras y dígitos, para comparar
-- nombres que difieren solo en la escritura.
CREATE OR REPLACE MACRO plegar(x) AS regexp_replace(lower(strip_accents(coalesce(x, ''))), '[^a-z0-9]', '', 'g');
CREATE OR REPLACE MACRO limpio(x) AS nullif(regexp_replace(trim(coalesce(x, '')), ' {2,}', ' ', 'g'), 'NULL');

-- Datos de envío unánimes de los pedidos de cada cliente (al menos dos pedidos): si todos
-- dicen lo mismo, son la referencia para la razón social y la dirección del cliente.
CREATE OR REPLACE VIEW V_ENVIO_UNANIME AS
SELECT trim(customerID) AS cliente_id, count(*) AS pedidos,
       CASE WHEN count(DISTINCT limpio(shipName)) = 1 THEN min(limpio(shipName)) END AS nombre,
       CASE WHEN count(DISTINCT limpio(shipAddress)) = 1 THEN min(limpio(shipAddress)) END AS direccion,
       CASE WHEN count(DISTINCT limpio(shipCity)) = 1 THEN min(limpio(shipCity)) END AS ciudad,
       CASE WHEN count(DISTINCT limpio(shipPostalCode)) = 1 THEN min(limpio(shipPostalCode)) END AS cp
FROM TXT_ORDERS GROUP BY trim(customerID) HAVING count(*) >= 2;

-- Clientes cuya razón social o dirección no coincide con lo que dicen todos sus pedidos:
--   empresa: el destinatario unánime difiere en letras (no solo en tildes, mayúsculas o
--            signos) y los pedidos van a la misma dirección, ciudad y CP del cliente.
--   dirección: la dirección de envío unánime tiene los mismos caracteres en otro orden y
--            la ciudad coincide.
CREATE OR REPLACE VIEW V_COHERENCIA_CLIENTE AS
SELECT c.fila, 'companyName' AS campo, c.companyName AS valor, e.nombre AS referencia, e.pedidos,
       'razón social = destinatario de sus pedidos' AS regla
FROM TXT_CUSTOMERS c JOIN V_ENVIO_UNANIME e ON e.cliente_id = trim(c.customerID)
WHERE e.nombre IS NOT NULL AND e.direccion = limpio(c.address) AND e.ciudad = limpio(c.city)
  AND e.cp IS NOT DISTINCT FROM limpio(c.postalCode) AND plegar(c.companyName) <> plegar(e.nombre)
UNION ALL
SELECT c.fila, 'address', c.address, e.direccion, e.pedidos, 'dirección = dirección de envío de sus pedidos'
FROM TXT_CUSTOMERS c JOIN V_ENVIO_UNANIME e ON e.cliente_id = trim(c.customerID)
WHERE e.direccion IS NOT NULL AND e.ciudad = limpio(c.city) AND e.direccion <> limpio(c.address)
  AND list_sort(string_split(plegar(c.address), '')) = list_sort(string_split(plegar(e.direccion), ''));

-- Región única de cada (ciudad, país) entre las filas que la traen.
CREATE OR REPLACE VIEW V_REGION_CIUDAD AS
SELECT ciudad, pais, min(region) AS region
FROM V_UBICACION WHERE region IS NOT NULL
GROUP BY ciudad, pais HAVING count(DISTINCT region) = 1;

-- Errores vigentes sobre las TXT_. Vista viva: 14_revalidar_decidir.sql la vuelve a leer después de corregir.
CREATE OR REPLACE VIEW V_ERRORES AS
-- Formato: el valor no se puede convertir al tipo de la TMP_ (paso 3d)
SELECT tabla, fila, campo, valor, 'FORMATO' AS tipo_control, 'convertible a ' || tipo AS regla
FROM V_TXT_TIPADO
WHERE valor_limpio IS NOT NULL AND (
       (tipo = 'INTEGER'    AND TRY_CAST(valor_limpio AS INTEGER) IS NULL)
    OR (tipo = 'DECIMAL'    AND TRY_CAST(valor_limpio AS DECIMAL(18, 4)) IS NULL)
    OR (tipo = 'TIMESTAMP'  AND TRY_CAST(valor_limpio AS TIMESTAMP) IS NULL)
    OR (tipo = 'BLOB'       AND valor_limpio NOT LIKE '0x%')
    OR (tipo = 'NUMERO_FMT' AND numero IS NULL))
UNION ALL
-- Nulo en un campo obligatorio
SELECT tabla, fila, campo, valor, 'NULO', 'obligatorio'
FROM V_TXT_TIPADO
WHERE valor_limpio IS NULL AND NOT nulo_permitido
UNION ALL
-- Dominio de valores de un solo campo
SELECT tabla, fila, campo, valor, 'DOMINIO', dominio
FROM V_TXT_TIPADO
WHERE valor_limpio IS NOT NULL AND (
       (dominio = 'PAIS'        AND valor_limpio NOT IN (SELECT pais_estandar FROM MET_PAISES))
    OR (dominio = 'RANGO_0_1'   AND NOT numero BETWEEN 0 AND 1)
    OR (dominio = 'POSITIVO'    AND numero <= 0)
    OR (dominio = 'NO_NEGATIVO' AND numero < 0)
    OR (dominio = 'BOOL01'      AND valor_limpio NOT IN ('0', '1'))
    OR (dominio = 'SCORE_1_5'   AND (numero IS NULL OR numero NOT IN (1, 2, 3, 4, 5)))
    OR (dominio = 'CIUDAD'      AND regexp_matches(valor_limpio, '^[0-9]')))
UNION ALL
-- Código postal de 5 dígitos según el país de la misma fila (el país se lee ya estandarizado)
SELECT cp.tabla, cp.fila, cp.campo, cp.valor, 'DOMINIO', 'CP5'
FROM V_TXT_TIPADO cp
JOIN V_TXT_TIPADO pa ON pa.tabla = cp.tabla AND pa.fila = cp.fila AND lower(pa.campo) = lower(cp.campo_pais)
JOIN MET_PAISES mp ON mp.pais_origen = pa.valor_limpio
WHERE cp.dominio = 'CP5' AND cp.valor_limpio IS NOT NULL
  AND mp.pais_estandar IN (SELECT pais FROM MET_PAISES_CP5)
  AND NOT regexp_full_match(cp.valor_limpio, '[0-9]{5}')
UNION ALL
-- Texto con caracteres corruptos: el carácter de reemplazo U+FFFD indica que el origen
-- perdió el carácter original al cambiar de codificación (world-data-2023)
SELECT tabla, fila, campo, valor, 'TEXTO', 'sin caracteres corruptos'
FROM V_TXT_TIPADO
WHERE tipo = 'VARCHAR' AND valor_limpio LIKE '%' || chr(65533) || '%'
UNION ALL
-- Espacios dobles dentro del texto (la exportación de origen los dejó en direcciones y nombres)
SELECT tabla, fila, campo, valor, 'TEXTO', 'sin espacios dobles'
FROM V_TXT_TIPADO
WHERE tipo = 'VARCHAR' AND valor_limpio LIKE '%  %'
UNION ALL
-- Cliente que no coincide con lo que dicen todos sus pedidos (razón social, dirección)
SELECT 'customers', fila, campo, valor, 'COHERENCIA', regla FROM V_COHERENCIA_CLIENTE
UNION ALL
-- Región faltante que se puede recuperar: otra fila de la misma ciudad y país la trae
SELECT u.tabla, u.fila, u.campo, u.valor, 'COMPLETITUD', 'región recuperable por ciudad'
FROM V_UBICACION u JOIN V_REGION_CIUDAD r USING (ciudad, pais)
WHERE u.region IS NULL
UNION ALL
-- Clave primaria duplicada (paso 3e): se marcan todas las filas de la clave repetida
SELECT k.tabla, k.fila, k.campos_pk, k.clave, 'PK', 'clave única'
FROM (SELECT tabla, fila,
             string_agg(campo, '+' ORDER BY campo) AS campos_pk,
             string_agg(coalesce(valor_limpio, '<nulo>'), '|' ORDER BY campo) AS clave
      FROM V_TXT_TIPADO WHERE es_pk GROUP BY tabla, fila) k
WHERE (k.tabla, k.clave) IN (
      SELECT tabla, clave FROM (
          SELECT tabla, fila, string_agg(coalesce(valor_limpio, '<nulo>'), '|' ORDER BY campo) AS clave
          FROM V_TXT_TIPADO WHERE es_pk GROUP BY tabla, fila)
      GROUP BY tabla, clave HAVING count(*) > 1)
UNION ALL
-- Referencia inexistente: el valor no está ni en la TXT_ referida ni en el DWA
SELECT h.tabla, h.fila, h.campo, h.valor, 'RI_TXT', h.ref_tabla || '.' || h.ref_campo
FROM V_TXT_TIPADO h
WHERE h.ref_tabla IS NOT NULL AND h.valor_limpio IS NOT NULL
  AND h.valor_limpio NOT IN (
      SELECT p.valor_limpio FROM V_TXT_TIPADO p
      WHERE p.tabla = h.ref_tabla AND lower(p.campo) = lower(h.ref_campo) AND p.valor_limpio IS NOT NULL
      UNION
      SELECT d.valor FROM V_CLAVES_DWA d
      WHERE d.tabla = h.ref_tabla AND lower(d.campo) = lower(h.ref_campo));

-- Controles aplicables a cada campo con datos, con sus errores vigentes.
CREATE OR REPLACE VIEW V_CONTROLES AS
WITH aplicables AS (
    SELECT tabla, campo, 'FORMATO' AS tipo_control, 'convertible a ' || max(tipo) AS regla, count(*) AS evaluadas
    FROM V_TXT_TIPADO GROUP BY tabla, campo
    UNION ALL
    SELECT tabla, campo, 'NULO', 'obligatorio', count(*)
    FROM V_TXT_TIPADO WHERE NOT nulo_permitido GROUP BY tabla, campo
    UNION ALL
    SELECT tabla, campo, 'DOMINIO', max(dominio), count(*)
    FROM V_TXT_TIPADO WHERE dominio IS NOT NULL GROUP BY tabla, campo
    UNION ALL
    SELECT tabla, campo, 'TEXTO', 'sin caracteres corruptos', count(*)
    FROM V_TXT_TIPADO WHERE tipo = 'VARCHAR' GROUP BY tabla, campo
    UNION ALL
    SELECT tabla, campo, 'TEXTO', 'sin espacios dobles', count(*)
    FROM V_TXT_TIPADO WHERE tipo = 'VARCHAR' GROUP BY tabla, campo
    UNION ALL
    SELECT tabla, campo, 'COMPLETITUD', 'región recuperable por ciudad', count(*)
    FROM V_UBICACION GROUP BY tabla, campo
    UNION ALL
    SELECT 'customers', campo, 'COHERENCIA', regla, (SELECT count(*) FROM TXT_CUSTOMERS)
    FROM (VALUES ('companyName', 'razón social = destinatario de sus pedidos'),
                 ('address', 'dirección = dirección de envío de sus pedidos')) r(campo, regla)
    WHERE (SELECT count(*) FROM TXT_CUSTOMERS) > 0
    UNION ALL
    SELECT tabla, campo, 'RI_TXT', max(ref_tabla || '.' || ref_campo), count(*)
    FROM V_TXT_TIPADO WHERE ref_tabla IS NOT NULL GROUP BY tabla, campo
    UNION ALL
    SELECT tabla, '*', 'PK', 'clave única', count(DISTINCT fila)
    FROM V_TXT_TIPADO WHERE es_pk GROUP BY tabla
),
errores AS (
    SELECT tabla, CASE WHEN tipo_control = 'PK' THEN '*' ELSE campo END AS campo, tipo_control, regla,
           count(*) AS errores
    FROM V_ERRORES GROUP BY ALL
)
SELECT a.tabla, a.campo, a.tipo_control, a.regla, a.evaluadas,
       coalesce(e.errores, 0) AS errores,
       round(100.0 * coalesce(e.errores, 0) / a.evaluadas, 2) AS pct_error
FROM aplicables a
LEFT JOIN errores e ON e.tabla = a.tabla AND lower(e.campo) = lower(a.campo) AND e.tipo_control = a.tipo_control
                    AND (e.tipo_control = 'PK' OR e.regla = a.regla);

INSERT INTO DQM_ERRORES (ingesta, momento, tabla, fila, campo, valor, tipo_control, regla)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), 'antes', tabla, fila, campo, valor, tipo_control, regla
FROM V_ERRORES;

INSERT INTO DQM_CONTROLES (ingesta, momento, tabla, campo, tipo_control, regla, evaluadas, errores, pct_error)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), 'antes', tabla, campo, tipo_control, regla, evaluadas, errores, pct_error
FROM V_CONTROLES;

INSERT INTO MET_DESCRIPCIONES
SELECT * FROM (VALUES
    ('V_ERRORES','*','DQM','Errores vigentes sobre las TXT_ por formato, nulo, dominio, texto, completitud, PK y referencia'),
    ('V_UBICACION','*','DQM','Ciudad, país y región de cada fila de clientes, proveedores, empleados y envíos'),
    ('V_ENVIO_UNANIME','*','DQM','Destinatario, dirección, ciudad y CP de envío cuando todos los pedidos del cliente coinciden'),
    ('V_COHERENCIA_CLIENTE','*','DQM','Clientes cuya razón social o dirección no coincide con la de todos sus pedidos'),
    ('V_REGION_CIUDAD','*','DQM','Región única de cada ciudad y país, para recuperar regiones faltantes'),
    ('V_CONTROLES','*','DQM','Controles aplicables por campo con sus errores vigentes')) t(a, b, c, d)
WHERE NOT EXISTS (SELECT 1 FROM MET_DESCRIPCIONES m WHERE m.tabla = t.a AND m.campo = t.b);

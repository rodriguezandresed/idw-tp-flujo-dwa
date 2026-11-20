-- Etapa: 1 · Adquisición (pasos 3d y 3e)
-- Descripción: Valida cada campo de las TXT_ (formato, nulos, dominio, clave primaria, referencias) y persiste el resultado "antes" de corregir en DQM_CONTROLES y DQM_ERRORES.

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
    OR (dominio = 'SCORE_1_5'   AND (numero IS NULL OR numero NOT IN (1, 2, 3, 4, 5))))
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
-- perdió el carácter original al cambiar de codificación (world-data-2023, LEDGER H18)
SELECT tabla, fila, campo, valor, 'TEXTO', 'sin caracteres corruptos'
FROM V_TXT_TIPADO
WHERE tipo = 'VARCHAR' AND valor_limpio LIKE '%' || chr(65533) || '%'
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
    SELECT tabla, campo, 'RI_TXT', max(ref_tabla || '.' || ref_campo), count(*)
    FROM V_TXT_TIPADO WHERE ref_tabla IS NOT NULL GROUP BY tabla, campo
    UNION ALL
    SELECT tabla, '*', 'PK', 'clave única', count(DISTINCT fila)
    FROM V_TXT_TIPADO WHERE es_pk GROUP BY tabla
),
errores AS (
    SELECT tabla, CASE WHEN tipo_control = 'PK' THEN '*' ELSE campo END AS campo, tipo_control,
           count(*) AS errores
    FROM V_ERRORES GROUP BY ALL
)
SELECT a.tabla, a.campo, a.tipo_control, a.regla, a.evaluadas,
       coalesce(e.errores, 0) AS errores,
       round(100.0 * coalesce(e.errores, 0) / a.evaluadas, 2) AS pct_error
FROM aplicables a
LEFT JOIN errores e ON e.tabla = a.tabla AND lower(e.campo) = lower(a.campo) AND e.tipo_control = a.tipo_control;

INSERT INTO DQM_ERRORES (ingesta, momento, tabla, fila, campo, valor, tipo_control, regla)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), 'antes', tabla, fila, campo, valor, tipo_control, regla
FROM V_ERRORES;

INSERT INTO DQM_CONTROLES (ingesta, momento, tabla, campo, tipo_control, regla, evaluadas, errores, pct_error)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), 'antes', tabla, campo, tipo_control, regla, evaluadas, errores, pct_error
FROM V_CONTROLES;

INSERT INTO MET_DESCRIPCIONES
SELECT * FROM (VALUES
    ('V_ERRORES','*','DQM','Errores vigentes sobre las TXT_ por formato, nulo, dominio, PK y referencia'),
    ('V_CONTROLES','*','DQM','Controles aplicables por campo con sus errores vigentes')) t(a, b, c, d)
WHERE NOT EXISTS (SELECT 1 FROM MET_DESCRIPCIONES m WHERE m.tabla = t.a AND m.campo = t.b);

-- Etapa: 3 · Actualización (pasos 9e y 11, recomendación 19)
-- Descripción: Corrige las tablas externas: el score fuera de dominio de customers_score (se elimina la fila si la clave tiene otra válida, si no queda NULL) y el texto con caracteres corruptos de world-data (pasa a NULL). Registra cada corrección.

-- R10 · SCORE_FUERA_DOMINIO. MEREP aparece con 4 y con 0; 0 es el único valor fuera de
-- 1 a 5 en todo el archivo: vale el 4.
INSERT INTO DQM_CORRECCIONES (ingesta, tabla, fila, clave, campo, regla, valor_anterior, valor_nuevo, evidencia)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), 'customers_score', v.fila, v.customerID, 'score', 'SCORE_FUERA_DOMINIO', v.score,
       CASE WHEN v.n > 0 THEN '(fila eliminada)' ELSE NULL END,
       CASE WHEN v.n > 0 THEN 'score fuera de 1 a 5 y la clave tiene otra fila con score válido'
            ELSE 'score fuera de 1 a 5; sin otro valor disponible' END
FROM (SELECT s.*,
             (SELECT count(*) FROM TXT_CUSTOMERS_SCORE o
              WHERE o.customerID = s.customerID AND o.fila <> s.fila AND trim(o.score) IN ('1', '2', '3', '4', '5')) AS n
      FROM TXT_CUSTOMERS_SCORE s) AS v
JOIN V_ERRORES e ON e.tabla = 'customers_score' AND e.fila = v.fila AND e.campo = 'score' AND e.tipo_control = 'DOMINIO';

DELETE FROM TXT_CUSTOMERS_SCORE
WHERE fila IN (SELECT fila FROM DQM_CORRECCIONES
               WHERE ingesta = (SELECT ingesta FROM DQM_CONTEXTO) AND tabla = 'customers_score' AND regla = 'SCORE_FUERA_DOMINIO'
                 AND valor_nuevo = '(fila eliminada)');

UPDATE TXT_CUSTOMERS_SCORE SET score = NULL
WHERE fila IN (SELECT fila FROM DQM_CORRECCIONES
               WHERE ingesta = (SELECT ingesta FROM DQM_CONTEXTO) AND tabla = 'customers_score' AND regla = 'SCORE_FUERA_DOMINIO'
                 AND valor_nuevo IS NULL);

-- R11 · CARACTER_CORRUPTO. world-data-2023.csv trae 82 caracteres de reemplazo (U+FFFD) en
-- 24 celdas (23 que no son clave más el nombre de un país): el original se perdió antes
-- de llegar y no se puede reconstruir
-- desde los datos. Un nombre ilegible se anula: es preferible "desconocido" a un valor falso.
-- Si el campo corrupto es la clave (el nombre del país) no hay corrección posible: la fila
-- queda con su error y la rechaza el paso a TMP_ (procesamiento parcial, paso 9d).
INSERT INTO DQM_CORRECCIONES (ingesta, tabla, fila, clave, campo, regla, valor_anterior, valor_nuevo, evidencia)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), e.tabla, e.fila, k.clave, e.campo, 'CARACTER_CORRUPTO', e.valor, NULL,
       'texto con U+FFFD: el carácter original se perdió en el origen'
FROM V_ERRORES e
LEFT JOIN V_CLAVE_FILA k USING (tabla, fila)
JOIN MET_FORMATO m ON m.tabla = e.tabla AND lower(m.campo) = lower(e.campo)
WHERE e.tipo_control = 'TEXTO' AND e.regla = 'sin caracteres corruptos' AND e.tabla = 'world_data' AND NOT m.es_pk;

DROP VIEW IF EXISTS c;
CREATE TEMP VIEW c AS
SELECT * FROM DQM_CORRECCIONES
WHERE ingesta = (SELECT ingesta FROM DQM_CONTEXTO) AND regla = 'CARACTER_CORRUPTO' AND tabla = 'world_data';
UPDATE TXT_WORLD_DATA AS t SET capital = NULL FROM c WHERE c.campo = 'capital' AND c.fila = t.fila;
UPDATE TXT_WORLD_DATA AS t SET ciudad_mayor = NULL FROM c WHERE c.campo = 'ciudad_mayor' AND c.fila = t.fila;
UPDATE TXT_WORLD_DATA AS t SET idioma_oficial = NULL FROM c WHERE c.campo = 'idioma_oficial' AND c.fila = t.fila;
UPDATE TXT_WORLD_DATA AS t SET abreviatura = NULL FROM c WHERE c.campo = 'abreviatura' AND c.fila = t.fila;
UPDATE TXT_WORLD_DATA AS t SET moneda = NULL FROM c WHERE c.campo = 'moneda' AND c.fila = t.fila;
UPDATE TXT_WORLD_DATA AS t SET codigo_telefonico = NULL FROM c WHERE c.campo = 'codigo_telefonico' AND c.fila = t.fila;
DROP VIEW c;

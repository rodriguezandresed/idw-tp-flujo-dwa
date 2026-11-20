-- Etapa: 3 · Actualización (pasos 9e y 11, recomendación 19)
-- Descripción: Corrige el score fuera de dominio de customers_score: si la clave tiene otra fila con un score válido se elimina la fila inválida; si no, el score queda NULL. Registra cada corrección.

-- R5 · SCORE_FUERA_DOMINIO. MEREP aparece con 4 y con 0; 0 es el único valor fuera de
-- 1 a 5 en todo el archivo (LEDGER H9): vale el 4.
INSERT INTO DQM_CORRECCIONES (ingesta, tabla, fila, clave, campo, regla, valor_anterior, valor_nuevo, evidencia)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), 'customers_score', s.fila, s.customerID, 'score', 'SCORE_FUERA_DOMINIO', s.score,
       CASE WHEN v.n > 0 THEN '(fila eliminada)' ELSE NULL END,
       CASE WHEN v.n > 0 THEN 'score fuera de 1 a 5 y la clave tiene otra fila con score válido'
            ELSE 'score fuera de 1 a 5; sin otro valor disponible' END
FROM TXT_CUSTOMERS_SCORE s
JOIN V_ERRORES e ON e.tabla = 'customers_score' AND e.fila = s.fila AND e.campo = 'score' AND e.tipo_control = 'DOMINIO'
CROSS JOIN LATERAL (
    SELECT count(*) AS n FROM TXT_CUSTOMERS_SCORE o
    WHERE o.customerID = s.customerID AND o.fila <> s.fila AND TRY_CAST(o.score AS INTEGER) BETWEEN 1 AND 5) v;

DELETE FROM TXT_CUSTOMERS_SCORE
WHERE fila IN (SELECT fila FROM DQM_CORRECCIONES
               WHERE ingesta = (SELECT ingesta FROM DQM_CONTEXTO) AND regla = 'SCORE_FUERA_DOMINIO'
                 AND valor_nuevo = '(fila eliminada)');

UPDATE TXT_CUSTOMERS_SCORE SET score = NULL
WHERE fila IN (SELECT fila FROM DQM_CORRECCIONES
               WHERE ingesta = (SELECT ingesta FROM DQM_CONTEXTO) AND regla = 'SCORE_FUERA_DOMINIO'
                 AND valor_nuevo IS NULL);

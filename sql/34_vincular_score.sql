-- Etapa: 3 · Actualización (paso 11)
-- Descripción: Agrega el score a DWA_DIM_CLIENTE desde TMP_CUSTOMERS_SCORE; los clientes sin score quedan NULL (faltante real).

ALTER TABLE DWA_DIM_CLIENTE ADD COLUMN IF NOT EXISTS score INTEGER;

-- Un cambio de score sobre un valor ya cargado es una modificación: va a la Memoria.
INSERT INTO DWM_HISTORIA (entidad, clave, campo, valor_anterior, valor_nuevo, ingesta)
SELECT 'DWA_DIM_CLIENTE', c.cliente_id, 'score', CAST(c.score AS VARCHAR), CAST(s.score AS VARCHAR),
       (SELECT ingesta FROM DQM_CONTEXTO)
FROM DWA_DIM_CLIENTE c JOIN TMP_CUSTOMERS_SCORE s ON s.customerID = c.cliente_id
WHERE c.score IS NOT NULL AND c.score IS DISTINCT FROM s.score AND integra('customers_score');

UPDATE DWA_DIM_CLIENTE c
SET score = s.score, ingesta_modif = (SELECT ingesta FROM DQM_CONTEXTO)
FROM TMP_CUSTOMERS_SCORE s
WHERE s.customerID = c.cliente_id AND c.score IS DISTINCT FROM s.score AND integra('customers_score');

INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), '34_vincular_score.sql', 'TMP_CUSTOMERS_SCORE', 'DWA_DIM_CLIENTE', 'MODIFICACION',
       (SELECT count(*) FROM TMP_CUSTOMERS_SCORE),
       (SELECT count(*) FROM DWA_DIM_CLIENTE WHERE score IS NOT NULL),
       (SELECT count(*) FROM TMP_CUSTOMERS_SCORE WHERE customerID NOT IN (SELECT cliente_id FROM DWA_DIM_CLIENTE));

-- Control de cobertura: clientes del DWA sin score.
INSERT INTO DQM_CONTROLES (ingesta, momento, tabla, campo, tipo_control, regla, evaluadas, errores, pct_error)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), 'despues', 'DWA_DIM_CLIENTE', 'score', 'COMPARACION',
       'clientes sin score (faltante, informativo)', count(*), count(*) FILTER (WHERE score IS NULL),
       round(100.0 * count(*) FILTER (WHERE score IS NULL) / count(*), 2)
FROM DWA_DIM_CLIENTE;

INSERT INTO MET_DESCRIPCIONES VALUES
('DWA_DIM_CLIENTE','score','DWA','Score del cliente de 1 a 5 (customers_score); NULL si no tiene');

INSERT INTO MET_LINAJE VALUES
('DWA_DIM_CLIENTE','score','TMP_CUSTOMERS_SCORE','score','por customerID (fila fuera de dominio ya descartada)','34_vincular_score.sql');

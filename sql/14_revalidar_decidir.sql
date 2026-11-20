-- Etapa: 2 · Ingeniería (paso 8a)
-- Descripción: Repite la validación después de corregir, calcula los indicadores de calidad de ingesta por tabla y decide aceptar o rechazar cada una según los umbrales.

INSERT INTO DQM_ERRORES (ingesta, momento, tabla, fila, campo, valor, tipo_control, regla)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), 'despues', tabla, fila, campo, valor, tipo_control, regla
FROM V_ERRORES;

INSERT INTO DQM_CONTROLES (ingesta, momento, tabla, campo, tipo_control, regla, evaluadas, errores, pct_error)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), 'despues', tabla, campo, tipo_control, regla, evaluadas, errores, pct_error
FROM V_CONTROLES;

-- Indicadores y umbrales de ingesta (LEDGER D13):
--   pct_filas_con_error   <= 5   % de filas con al menos un error vigente
--   pk_duplicadas          = 0   filas con clave primaria repetida
--   errores_en_clave       = 0   errores de formato o nulo en campos de la clave primaria
-- Una tabla se acepta si cumple los tres. Las filas que todavía tienen un error no pasan
-- a TMP_ (15_tmp.sql): una tabla aceptada con errores residuales se procesa en parte.
-- pct_filas_con_error_antes es informativo: muestra cuánto había antes de corregir.
INSERT INTO DQM_DECISIONES (ingesta, etapa, tabla, indicador, valor, umbral, cumple, decision)
WITH filas AS (
    SELECT tabla, count(DISTINCT fila) AS n FROM V_TXT_TIPADO GROUP BY tabla
),
ind AS (
    SELECT f.tabla, 'pct_filas_con_error_antes' AS indicador,
           round(100.0 * (SELECT count(DISTINCT e.fila) FROM DQM_ERRORES e
                          WHERE e.ingesta = (SELECT ingesta FROM DQM_CONTEXTO) AND e.momento = 'antes'
                            AND e.tabla = f.tabla) / f.n, 2) AS valor,
           'informativo' AS umbral
    FROM filas f
    UNION ALL
    SELECT f.tabla, 'pct_filas_con_error',
           round(100.0 * (SELECT count(DISTINCT e.fila) FROM V_ERRORES e WHERE e.tabla = f.tabla) / f.n, 2) AS valor,
           '<= 5' AS umbral
    FROM filas f
    UNION ALL
    SELECT f.tabla, 'pk_duplicadas',
           (SELECT count(*) FROM V_ERRORES e WHERE e.tabla = f.tabla AND e.tipo_control = 'PK'), '= 0'
    FROM filas f
    UNION ALL
    SELECT f.tabla, 'errores_en_clave',
           (SELECT count(*) FROM V_ERRORES e JOIN MET_FORMATO m ON m.tabla = e.tabla AND lower(m.campo) = lower(e.campo)
            WHERE e.tabla = f.tabla AND m.es_pk AND e.tipo_control IN ('FORMATO', 'NULO')), '= 0'
    FROM filas f
),
evaluado AS (
    SELECT *, CASE WHEN umbral = '<= 5' THEN valor <= 5 WHEN umbral = '= 0' THEN valor = 0 END AS cumple FROM ind
)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), 'INGESTA', tabla, indicador, valor, umbral, cumple,
       CASE WHEN bool_and(cumple) OVER (PARTITION BY tabla) THEN 'ACEPTADA' ELSE 'RECHAZADA' END
FROM evaluado;

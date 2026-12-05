-- Etapa: 2 · Ingeniería (paso 8a)
-- Descripción: Repite la validación después de corregir, calcula los indicadores de calidad de ingesta por tabla y decide aceptar o rechazar cada una según los umbrales.

-- Nueva foto de los valores, ya corregidos: V_ERRORES y V_CONTROLES la leen.
DELETE FROM TXT_VALORES;
INSERT INTO TXT_VALORES SELECT * FROM V_TXT_TIPADO;

INSERT INTO DQM_ERRORES (ingesta, proposito, tabla, fila, campo, valor, tipo_control, regla)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), 'filtro', tabla, fila, campo, valor, tipo_control, regla
FROM V_ERRORES;

INSERT INTO DQM_CONTROLES (ingesta, proposito, tabla, campo, tipo_control, regla, evaluadas, errores, pct_error)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), 'filtro', tabla, campo, tipo_control, regla, evaluadas, errores, pct_error
FROM V_CONTROLES;

-- Indicadores y umbrales de ingesta:
--   pct_filas_con_error   <= 5   % de filas con al menos un error vigente
--   pk_duplicadas          = 0   filas con clave primaria repetida
--   errores_en_clave       = 0   errores de formato o nulo en campos de la clave primaria
-- Una tabla se acepta si cumple los tres. Las filas que todavía tienen un error no pasan
-- a TMP_ (1_6_tmp.sql): una tabla aceptada con errores residuales se procesa en parte.
-- pct_filas_con_error_antes es informativo: muestra cuánto había antes de corregir.
INSERT INTO DQM_DECISIONES (ingesta, etapa, tabla, indicador, valor, umbral, cumple, decision)
-- Los errores vigentes son los recién guardados con propósito 'filtro'.
WITH despues AS (
    SELECT * FROM DQM_ERRORES WHERE ingesta = (SELECT ingesta FROM DQM_CONTEXTO) AND proposito = 'filtro'
),
filas AS (
    SELECT v.tabla,
           count(DISTINCT v.fila) AS n,
           coalesce((SELECT p.filas_leidas FROM DQM_PROCESOS p
                     WHERE p.ingesta = (SELECT ingesta FROM DQM_CONTEXTO)
                       AND p.accion = 'CARGA'
                       AND upper(p.destino) = 'TXT_' || upper(v.tabla)),
                    count(DISTINCT v.fila)) AS n_antes
    FROM TXT_VALORES v
    GROUP BY v.tabla
),
ind AS (
    SELECT f.tabla, 'pct_filas_con_error_antes' AS indicador,
           round(100.0 * (SELECT count(DISTINCT e.fila) FROM DQM_ERRORES e
                          WHERE e.ingesta = (SELECT ingesta FROM DQM_CONTEXTO) AND e.proposito = 'diagnostico'
                            AND e.tabla = f.tabla) / f.n_antes, 2) AS valor,
           'informativo' AS umbral
    FROM filas f
    UNION ALL
    SELECT f.tabla, 'pct_filas_con_error',
           round(100.0 * (SELECT count(DISTINCT e.fila) FROM despues e WHERE e.tabla = f.tabla) / f.n, 2) AS valor,
           '<= 5' AS umbral
    FROM filas f
    UNION ALL
    SELECT f.tabla, 'pk_duplicadas',
           (SELECT count(*) FROM despues e WHERE e.tabla = f.tabla AND e.tipo_control = 'PK'), '= 0'
    FROM filas f
    UNION ALL
    SELECT f.tabla, 'errores_en_clave',
           (SELECT count(*) FROM despues e JOIN MET_FORMATO m ON m.tabla = e.tabla AND lower(m.campo) = lower(e.campo)
            WHERE e.tabla = f.tabla AND m.es_pk AND e.tipo_control IN ('FORMATO', 'NULO')), '= 0'
    FROM filas f
),
evaluado AS (
    SELECT ind.*, CASE WHEN umbral = '<= 5' THEN valor <= 5 WHEN umbral = '= 0' THEN valor = 0 END AS cumple FROM ind
)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), 'INGESTA', tabla, indicador, valor, umbral, cumple,
       CASE WHEN min(cumple) OVER (PARTITION BY tabla) = 1 THEN 'ACEPTADA' ELSE 'RECHAZADA' END
FROM evaluado;

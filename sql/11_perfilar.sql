-- Etapa: 1 · Adquisición (paso 3f)
-- Descripción: Perfila cada campo de las TXT_ con datos (filas, nulos, distintos, mínimo, máximo, promedio, desvío, outliers) y lo persiste en DQM_PERFIL.

INSERT INTO DQM_PERFIL (ingesta, tabla, campo, filas, nulos, distintos, minimo, maximo, promedio, desvio, outliers)
WITH base AS (
    SELECT * FROM V_TXT_TIPADO
),
cuartiles AS (
    SELECT tabla, campo,
           quantile_cont(numero, 0.25) AS q1,
           quantile_cont(numero, 0.75) AS q3
    FROM base
    WHERE numero IS NOT NULL
    GROUP BY tabla, campo
)
SELECT (SELECT ingesta FROM DQM_CONTEXTO),
       b.tabla, b.campo,
       count(*)                                   AS filas,
       count(*) FILTER (WHERE b.valor_limpio IS NULL) AS nulos,
       count(DISTINCT b.valor_limpio)             AS distintos,
       CASE WHEN max(b.tipo) IN ('INTEGER', 'DECIMAL', 'NUMERO_FMT') THEN CAST(min(b.numero) AS VARCHAR)
            ELSE min(b.valor_limpio) END          AS minimo,
       CASE WHEN max(b.tipo) IN ('INTEGER', 'DECIMAL', 'NUMERO_FMT') THEN CAST(max(b.numero) AS VARCHAR)
            ELSE max(b.valor_limpio) END          AS maximo,
       avg(b.numero)                              AS promedio,
       stddev_samp(b.numero)                      AS desvio,
       CASE WHEN max(b.tipo) IN ('INTEGER', 'DECIMAL', 'NUMERO_FMT')
            THEN count(*) FILTER (WHERE b.numero < c.q1 - 1.5 * (c.q3 - c.q1)
                                     OR b.numero > c.q3 + 1.5 * (c.q3 - c.q1))
       END                                        AS outliers
FROM base b
LEFT JOIN cuartiles c ON c.tabla = b.tabla AND c.campo = b.campo
GROUP BY b.tabla, b.campo;

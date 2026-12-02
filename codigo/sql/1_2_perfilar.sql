-- Etapa: 1 · Adquisición (paso 3f)
-- Descripción: Perfila cada campo de las TXT_ con datos (filas, nulos, distintos, mínimo, máximo, promedio, desvío, outliers) y lo persiste en DQM_PERFIL.

-- Cuartiles con interpolación lineal: posición p = q * (n - 1) sobre los valores ordenados
-- (desde 0); con k = parte entera de p, el cuartil es x[k] + (p - k) * (x[k + 1] - x[k]).
INSERT INTO DQM_PERFIL (ingesta, tabla, campo, filas, nulos, distintos, minimo, maximo, promedio, desvio, outliers)
WITH base AS (
    SELECT * FROM V_TXT_TIPADO
),
ordenados AS (
    SELECT tabla, campo, numero,
           row_number() OVER (PARTITION BY tabla, campo ORDER BY numero) - 1 AS pos,
           count(*) OVER (PARTITION BY tabla, campo) AS n
    FROM base
    WHERE numero IS NOT NULL
),
cuartiles AS (
    SELECT tabla, campo,
           sum(CASE WHEN pos = CAST(0.25 * (n - 1) AS INTEGER) THEN numero * (1 - (0.25 * (n - 1) - CAST(0.25 * (n - 1) AS INTEGER)))
                    WHEN pos = CAST(0.25 * (n - 1) AS INTEGER) + 1 THEN numero * (0.25 * (n - 1) - CAST(0.25 * (n - 1) AS INTEGER))
                    ELSE 0 END) AS q1,
           sum(CASE WHEN pos = CAST(0.75 * (n - 1) AS INTEGER) THEN numero * (1 - (0.75 * (n - 1) - CAST(0.75 * (n - 1) AS INTEGER)))
                    WHEN pos = CAST(0.75 * (n - 1) AS INTEGER) + 1 THEN numero * (0.75 * (n - 1) - CAST(0.75 * (n - 1) AS INTEGER))
                    ELSE 0 END) AS q3
    FROM ordenados
    GROUP BY tabla, campo
)
SELECT (SELECT ingesta FROM DQM_CONTEXTO),
       b.tabla, b.campo,
       count(*)                                                   AS filas,
       sum(CASE WHEN b.valor_limpio IS NULL THEN 1 ELSE 0 END)    AS nulos,
       count(DISTINCT b.valor_limpio)                             AS distintos,
       CASE WHEN max(b.tipo) IN ('INTEGER', 'DECIMAL', 'NUMERO_FMT') THEN CAST(min(b.numero) AS VARCHAR)
            ELSE min(b.valor_limpio) END                          AS minimo,
       CASE WHEN max(b.tipo) IN ('INTEGER', 'DECIMAL', 'NUMERO_FMT') THEN CAST(max(b.numero) AS VARCHAR)
            ELSE max(b.valor_limpio) END                          AS maximo,
       avg(b.numero)                                              AS promedio,
       -- desvío estándar muestral
       CASE WHEN count(b.numero) > 1
            THEN sqrt((sum(b.numero * b.numero) - sum(b.numero) * sum(b.numero) * 1.0 / count(b.numero)) / (count(b.numero) - 1.0))
       END                                                        AS desvio,
       CASE WHEN max(b.tipo) IN ('INTEGER', 'DECIMAL', 'NUMERO_FMT')
            THEN sum(CASE WHEN b.numero < c.q1 - 1.5 * (c.q3 - c.q1) OR b.numero > c.q3 + 1.5 * (c.q3 - c.q1) THEN 1 ELSE 0 END)
       END                                                        AS outliers
FROM base b
LEFT JOIN cuartiles c ON c.tabla = b.tabla AND c.campo = b.campo
GROUP BY b.tabla, b.campo;

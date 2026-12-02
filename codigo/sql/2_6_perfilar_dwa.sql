-- Etapa: 2 · Ingeniería (paso 7) y 3 · Actualización (paso 9i)
-- Descripción: Perfila las tablas del DWA después de cada carga (descriptivos de cada entidad procesada) y lo persiste en DQM_PERFIL con el nombre de la tabla del DWA.

-- Base: V_DWA_LARGO (2_1_crear_dwa.sql, redefinida en 3_4 y 3_5), una fila por tabla, campo y valor.
-- Un campo es numérico si todos sus valores no nulos son números y no está declarado BOOLEAN.
-- Cuartiles con interpolación lineal, igual que en 1_2_perfilar.sql.
INSERT INTO DQM_PERFIL (ingesta, tabla, campo, filas, nulos, distintos, minimo, maximo, promedio, desvio, outliers)
WITH base AS (
    SELECT tabla, campo, valor AS v,
           CASE WHEN typeof(valor) IN ('integer', 'real') THEN valor END AS x
    FROM V_DWA_LARGO
),
tipo AS (
    SELECT tabla, campo,
           count(v) > 0 AND count(v) = count(x)
           -- un BOOLEAN se guarda como 0 o 1, pero no es una medida
           AND NOT EXISTS (SELECT 1 FROM pragma_table_info(base.tabla) p WHERE p.name = base.campo AND p.type = 'BOOLEAN')
           AS numerico
    FROM base GROUP BY tabla, campo
),
ordenados AS (
    SELECT tabla, campo, x,
           row_number() OVER (PARTITION BY tabla, campo ORDER BY x) - 1 AS pos,
           count(*) OVER (PARTITION BY tabla, campo) AS n
    FROM base WHERE x IS NOT NULL
),
cuartiles AS (
    SELECT tabla, campo,
           sum(CASE WHEN pos = CAST(0.25 * (n - 1) AS INTEGER) THEN x * (1 - (0.25 * (n - 1) - CAST(0.25 * (n - 1) AS INTEGER)))
                    WHEN pos = CAST(0.25 * (n - 1) AS INTEGER) + 1 THEN x * (0.25 * (n - 1) - CAST(0.25 * (n - 1) AS INTEGER))
                    ELSE 0 END) AS q1,
           sum(CASE WHEN pos = CAST(0.75 * (n - 1) AS INTEGER) THEN x * (1 - (0.75 * (n - 1) - CAST(0.75 * (n - 1) AS INTEGER)))
                    WHEN pos = CAST(0.75 * (n - 1) AS INTEGER) + 1 THEN x * (0.75 * (n - 1) - CAST(0.75 * (n - 1) AS INTEGER))
                    ELSE 0 END) AS q3
    FROM ordenados GROUP BY tabla, campo
)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), b.tabla, b.campo,
       count(*), sum(CASE WHEN b.v IS NULL THEN 1 ELSE 0 END),
       count(DISTINCT CASE WHEN b.x IS NOT NULL THEN round(b.x, 6) ELSE b.v END),  -- sin ruido de coma flotante
       CASE WHEN t.numerico THEN CAST(min(b.x) AS VARCHAR) ELSE CAST(min(b.v) AS VARCHAR) END,
       CASE WHEN t.numerico THEN CAST(max(b.x) AS VARCHAR) ELSE CAST(max(b.v) AS VARCHAR) END,
       CASE WHEN t.numerico THEN avg(b.x) END,
       CASE WHEN t.numerico AND count(b.x) > 1
            THEN sqrt((sum(b.x * b.x) - sum(b.x) * sum(b.x) * 1.0 / count(b.x)) / (count(b.x) - 1.0)) END,
       CASE WHEN t.numerico
            THEN sum(CASE WHEN b.x < c.q1 - 1.5 * (c.q3 - c.q1) OR b.x > c.q3 + 1.5 * (c.q3 - c.q1) THEN 1 ELSE 0 END) END
FROM base b
JOIN tipo t ON t.tabla = b.tabla AND t.campo = b.campo
LEFT JOIN cuartiles c ON c.tabla = b.tabla AND c.campo = b.campo
GROUP BY b.tabla, b.campo, t.numerico;

INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), '2_6_perfilar_dwa.sql', 'DWA_DIM_*, DWA_FACT_PEDIDOS, DWA_FACT_VENTAS', 'DQM_PERFIL', 'PERFILADO',
       NULL, count(*), 0
FROM DQM_PERFIL WHERE ingesta = (SELECT ingesta FROM DQM_CONTEXTO) AND tabla LIKE 'DWA\_%' ESCAPE '\';

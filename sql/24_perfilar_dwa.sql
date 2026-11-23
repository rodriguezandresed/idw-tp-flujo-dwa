-- Etapa: 2 · Ingeniería (paso 7) y 3 · Actualización (paso 9i)
-- Descripción: Perfila las tablas del DWA después de cada carga (descriptivos de cada entidad procesada) y lo persiste en DQM_PERFIL con el nombre de la tabla del DWA.

-- Todas las columnas como texto; '<NULL>' marca el nulo para que UNPIVOT no lo descarte.
CREATE OR REPLACE TEMP VIEW dwa_largo AS
          SELECT 'DWA_DIM_TIEMPO' AS tabla, * FROM (UNPIVOT (SELECT coalesce(CAST(COLUMNS(*) AS VARCHAR), '<NULL>') FROM DWA_DIM_TIEMPO) ON COLUMNS(*) INTO NAME campo VALUE valor)
UNION ALL SELECT 'DWA_DIM_PAIS', * FROM (UNPIVOT (SELECT coalesce(CAST(COLUMNS(*) AS VARCHAR), '<NULL>') FROM DWA_DIM_PAIS) ON COLUMNS(*) INTO NAME campo VALUE valor)
UNION ALL SELECT 'DWA_DIM_TRANSPORTISTA', * FROM (UNPIVOT (SELECT coalesce(CAST(COLUMNS(*) AS VARCHAR), '<NULL>') FROM DWA_DIM_TRANSPORTISTA) ON COLUMNS(*) INTO NAME campo VALUE valor)
UNION ALL SELECT 'DWA_DIM_EMPLEADO', * FROM (UNPIVOT (SELECT coalesce(CAST(COLUMNS(*) AS VARCHAR), '<NULL>') FROM DWA_DIM_EMPLEADO) ON COLUMNS(*) INTO NAME campo VALUE valor)
UNION ALL SELECT 'DWA_DIM_PRODUCTO', * FROM (UNPIVOT (SELECT coalesce(CAST(COLUMNS(*) AS VARCHAR), '<NULL>') FROM DWA_DIM_PRODUCTO) ON COLUMNS(*) INTO NAME campo VALUE valor)
UNION ALL SELECT 'DWA_DIM_CLIENTE', * FROM (UNPIVOT (SELECT coalesce(CAST(COLUMNS(*) AS VARCHAR), '<NULL>') FROM DWA_DIM_CLIENTE) ON COLUMNS(*) INTO NAME campo VALUE valor)
UNION ALL SELECT 'DWA_DIM_DESTINO', * FROM (UNPIVOT (SELECT coalesce(CAST(COLUMNS(*) AS VARCHAR), '<NULL>') FROM DWA_DIM_DESTINO) ON COLUMNS(*) INTO NAME campo VALUE valor)
UNION ALL SELECT 'DWA_FACT_PEDIDOS', * FROM (UNPIVOT (SELECT coalesce(CAST(COLUMNS(*) AS VARCHAR), '<NULL>') FROM DWA_FACT_PEDIDOS) ON COLUMNS(*) INTO NAME campo VALUE valor)
UNION ALL SELECT 'DWA_FACT_VENTAS', * FROM (UNPIVOT (SELECT coalesce(CAST(COLUMNS(*) AS VARCHAR), '<NULL>') FROM DWA_FACT_VENTAS) ON COLUMNS(*) INTO NAME campo VALUE valor);

-- Un campo es numérico si todos sus valores no nulos se pueden leer como número.
INSERT INTO DQM_PERFIL (ingesta, tabla, campo, filas, nulos, distintos, minimo, maximo, promedio, desvio, outliers)
WITH base AS (
    SELECT tabla, campo, nullif(valor, '<NULL>') AS v, TRY_CAST(nullif(valor, '<NULL>') AS DOUBLE) AS x
    FROM dwa_largo
),
tipo AS (
    SELECT tabla, campo, count(v) > 0 AND count(v) = count(x) AS numerico,
           quantile_cont(x, 0.25) AS q1, quantile_cont(x, 0.75) AS q3
    FROM base GROUP BY tabla, campo
)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), b.tabla, b.campo,
       count(*), count(*) FILTER (WHERE b.v IS NULL), count(DISTINCT b.v),
       CASE WHEN any_value(t.numerico) THEN CAST(min(b.x) AS VARCHAR) ELSE min(b.v) END,
       CASE WHEN any_value(t.numerico) THEN CAST(max(b.x) AS VARCHAR) ELSE max(b.v) END,
       CASE WHEN any_value(t.numerico) THEN avg(b.x) END,
       CASE WHEN any_value(t.numerico) THEN stddev_samp(b.x) END,
       CASE WHEN any_value(t.numerico)
            THEN count(*) FILTER (WHERE b.x < t.q1 - 1.5 * (t.q3 - t.q1) OR b.x > t.q3 + 1.5 * (t.q3 - t.q1)) END
FROM base b JOIN tipo t USING (tabla, campo)
GROUP BY b.tabla, b.campo;

INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), '24_perfilar_dwa.sql', 'DWA_DIM_*, DWA_FACT_PEDIDOS, DWA_FACT_VENTAS', 'DQM_PERFIL', 'PERFILADO',
       NULL, count(*), 0
FROM DQM_PERFIL WHERE ingesta = (SELECT ingesta FROM DQM_CONTEXTO) AND tabla LIKE 'DWA\_%' ESCAPE '\';

DROP VIEW dwa_largo;

-- Etapa: 2 · Ingeniería (paso 6) y 3 · Actualización (paso 9f)
-- Descripción: Versiona en DWM_VERSIONES cada fila de dimensión y cada pedido dados de alta, modificados o dados de baja en la ingesta en curso: cierra la versión anterior (ingesta y momento hasta) y abre la nueva con la fila completa.

-- Base: V_FILAS_DIM (2_1_crear_dwa.sql, redefinida en 3_4 y 3_5 cuando se agregan columnas), con
-- las dimensiones y el hecho de pedidos (la cabecera del pedido cambia entre ingestas) como
-- (entidad, clave, fila JSON). DWA_DIM_TIEMPO no se versiona: es un calendario fijo. El
-- destino tampoco cambia (otra dirección es otro destino), pero se versiona su alta.

-- Filas que cambian de versión: sin versión todavía (alta) o cuya fila actual (datos propios,
-- derivados o columnas nuevas) difiere de la versión vigente de una ingesta anterior.
DROP TABLE IF EXISTS nuevas;
CREATE TEMP TABLE nuevas AS
SELECT f.entidad, f.clave, f.fila, f.activo, v.version AS version_anterior,
       CASE WHEN v.version IS NULL THEN 'ALTA'
            WHEN NOT f.activo AND json_extract(v.fila, '$.activo') = 1 THEN 'BAJA'
            ELSE 'MODIFICACION' END AS motivo
FROM V_FILAS_DIM f
LEFT JOIN DWM_VERSIONES v ON v.entidad = f.entidad AND v.clave = f.clave AND v.vigente
WHERE v.version IS NULL
   OR (v.ingesta_desde < (SELECT ingesta FROM DQM_CONTEXTO)
       AND (f.fila <> v.fila OR f.ingesta_modif = (SELECT ingesta FROM DQM_CONTEXTO)));

-- Cierra la versión vigente de las filas que cambian.
UPDATE DWM_VERSIONES AS v
SET ingesta_hasta = (SELECT ingesta FROM DQM_CONTEXTO), vigente_hasta = (SELECT inicio FROM DQM_CONTEXTO), vigente = 0
FROM nuevas n
WHERE v.entidad = n.entidad AND v.clave = n.clave AND v.vigente AND n.version_anterior IS NOT NULL;

-- Abre la versión nueva.
INSERT INTO DWM_VERSIONES (entidad, clave, version, motivo, fila, ingesta_desde, ingesta_hasta, vigente_desde, vigente_hasta, vigente)
SELECT entidad, clave, coalesce(version_anterior, 0) + 1, motivo, fila,
       (SELECT ingesta FROM DQM_CONTEXTO), NULL, (SELECT inicio FROM DQM_CONTEXTO), NULL, 1
FROM nuevas;

INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), '2_5_memoria.sql', 'DWA_DIM_* (V_FILAS_DIM)', 'DWM_VERSIONES', 'ALTA',
       (SELECT count(*) FROM V_FILAS_DIM), (SELECT count(*) FROM nuevas), 0;

DROP TABLE nuevas;

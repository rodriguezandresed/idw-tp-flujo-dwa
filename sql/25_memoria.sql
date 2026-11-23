-- Etapa: 2 · Ingeniería (paso 6) y 3 · Actualización (paso 9f)
-- Descripción: Versiona en DWM_VERSIONES cada fila de dimensión y cada pedido dados de alta, modificados o dados de baja en la ingesta en curso: cierra la versión anterior (ingesta y momento hasta) y abre la nueva con la fila completa.

-- Las dimensiones y el hecho de pedidos (la cabecera del pedido cambia entre ingestas), como
-- (entidad, clave, fila JSON). DWA_DIM_TIEMPO no se versiona: es un calendario fijo. El
-- destino tampoco cambia (otra dirección es otro destino), pero se versiona su alta. La fila
-- se lee completa en cada ingesta, así las columnas agregadas después (score, world-data)
-- entran en la versión siguiente.
CREATE OR REPLACE VIEW V_FILAS_DIM AS
          SELECT 'DWA_DIM_PAIS' AS entidad, pais AS clave, to_json(d) AS fila, ingesta_alta, ingesta_modif, true AS activo FROM DWA_DIM_PAIS d
UNION ALL SELECT 'DWA_DIM_TRANSPORTISTA', CAST(transportista_id AS VARCHAR), to_json(d), ingesta_alta, ingesta_modif, activo FROM DWA_DIM_TRANSPORTISTA d
UNION ALL SELECT 'DWA_DIM_EMPLEADO', CAST(empleado_id AS VARCHAR), to_json(d), ingesta_alta, ingesta_modif, activo FROM DWA_DIM_EMPLEADO d
UNION ALL SELECT 'DWA_DIM_PRODUCTO', CAST(producto_id AS VARCHAR), to_json(d), ingesta_alta, ingesta_modif, activo FROM DWA_DIM_PRODUCTO d
UNION ALL SELECT 'DWA_DIM_CLIENTE', cliente_id, to_json(d), ingesta_alta, ingesta_modif, activo FROM DWA_DIM_CLIENTE d
UNION ALL SELECT 'DWA_DIM_DESTINO', CAST(destino_sk AS VARCHAR), to_json(d), ingesta_alta, ingesta_modif, true FROM DWA_DIM_DESTINO d
UNION ALL SELECT 'DWA_FACT_PEDIDOS', CAST(pedido_id AS VARCHAR), to_json(d), ingesta_alta, ingesta_modif, activo FROM DWA_FACT_PEDIDOS d;

-- Filas que cambian de versión: sin versión todavía (alta) o tocadas por esta ingesta
-- (modificación o baja) y con una versión vigente de una ingesta anterior.
CREATE OR REPLACE TEMP VIEW cambios AS
SELECT f.entidad, f.clave, f.fila, f.activo, v.version AS version_anterior,
       CASE WHEN v.version IS NULL THEN 'ALTA'
            WHEN NOT f.activo AND CAST(v.fila->>'activo' AS BOOLEAN) THEN 'BAJA'
            ELSE 'MODIFICACION' END AS motivo
FROM V_FILAS_DIM f
LEFT JOIN DWM_VERSIONES v ON v.entidad = f.entidad AND v.clave = f.clave AND v.vigente
WHERE v.version IS NULL
   OR (f.ingesta_modif = (SELECT ingesta FROM DQM_CONTEXTO) AND v.ingesta_desde < (SELECT ingesta FROM DQM_CONTEXTO));

CREATE OR REPLACE TEMP TABLE nuevas AS SELECT * FROM cambios;

-- Cierra la versión vigente de las filas que cambian.
UPDATE DWM_VERSIONES v
SET ingesta_hasta = (SELECT ingesta FROM DQM_CONTEXTO), vigente_hasta = (SELECT inicio FROM DQM_CONTEXTO), vigente = false
FROM nuevas n
WHERE v.entidad = n.entidad AND v.clave = n.clave AND v.vigente AND n.version_anterior IS NOT NULL;

-- Abre la versión nueva.
INSERT INTO DWM_VERSIONES (entidad, clave, version, motivo, fila, ingesta_desde, ingesta_hasta, vigente_desde, vigente_hasta, vigente)
SELECT entidad, clave, coalesce(version_anterior, 0) + 1, motivo, fila,
       (SELECT ingesta FROM DQM_CONTEXTO), NULL, (SELECT inicio FROM DQM_CONTEXTO), NULL, true
FROM nuevas;

INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), '25_memoria.sql', 'DWA_DIM_* (V_FILAS_DIM)', 'DWM_VERSIONES', 'ALTA',
       (SELECT count(*) FROM V_FILAS_DIM), (SELECT count(*) FROM nuevas), 0;

DROP TABLE nuevas;
DROP VIEW cambios;

INSERT INTO MET_DESCRIPCIONES
SELECT * FROM (VALUES ('V_FILAS_DIM','*','Memoria','Cada fila de dimensión y cada pedido como (entidad, clave, fila JSON), base del versionado de DWM_VERSIONES')) t
WHERE NOT EXISTS (SELECT 1 FROM MET_DESCRIPCIONES WHERE tabla = 'V_FILAS_DIM');

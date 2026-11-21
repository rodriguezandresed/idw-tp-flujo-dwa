-- Etapa: 2 · Ingeniería (pasos 5, 6, 7) y 3 · Actualización (paso 9j)
-- Descripción: Actualiza MET_ENTIDADES y MET_ATRIBUTOS con todas las tablas, vistas y campos de la base, sus capas y descripciones; marca lo nuevo o cambiado en la ingesta en curso; completa el linaje que sale del catálogo (TXT_, TMP_ y campos de control del DWA).

CREATE OR REPLACE TEMP VIEW objetos AS
SELECT table_name AS tabla, 'TABLA' AS tipo, estimated_size AS filas_estimadas FROM duckdb_tables() WHERE NOT temporary
UNION ALL
SELECT view_name, 'VISTA', NULL FROM duckdb_views() WHERE NOT internal AND NOT temporary;

CREATE OR REPLACE TEMP VIEW capa_por_prefijo AS
SELECT tabla,
       CASE WHEN tabla LIKE 'TXT\_%' ESCAPE '\' THEN 'Temporal sin formato'
            WHEN tabla LIKE 'TMP\_%' ESCAPE '\' THEN 'Temporal tipada'
            WHEN tabla LIKE 'DWA\_%' ESCAPE '\' THEN 'DWA'
            WHEN tabla LIKE 'DWM\_%' ESCAPE '\' THEN 'Memoria'
            WHEN tabla LIKE 'DQM\_%' ESCAPE '\' THEN 'DQM'
            WHEN tabla LIKE 'MET\_%' ESCAPE '\' THEN 'Metadata'
            WHEN tabla LIKE 'DP%' THEN 'Producto de datos'
            ELSE 'Vista auxiliar' END AS capa
FROM objetos;

-- Entidades nuevas.
INSERT INTO MET_ENTIDADES (tabla, capa, tipo, descripcion, filas_estimadas, ingesta_actualizacion)
SELECT o.tabla, coalesce(d.capa, c.capa), o.tipo, d.descripcion, o.filas_estimadas, (SELECT ingesta FROM DQM_CONTEXTO)
FROM objetos o
JOIN capa_por_prefijo c USING (tabla)
LEFT JOIN MET_DESCRIPCIONES d ON d.tabla = o.tabla AND d.campo = '*'
WHERE o.tabla NOT IN (SELECT tabla FROM MET_ENTIDADES);

-- Entidades existentes cuyo volumen cambió: se actualizan y se marcan con la ingesta en curso.
UPDATE MET_ENTIDADES e
SET filas_estimadas = o.filas_estimadas, ingesta_actualizacion = (SELECT ingesta FROM DQM_CONTEXTO)
FROM objetos o
WHERE o.tabla = e.tabla AND o.filas_estimadas IS DISTINCT FROM e.filas_estimadas;

-- Descripciones agregadas después del alta de la entidad.
UPDATE MET_ENTIDADES e SET descripcion = d.descripcion
FROM MET_DESCRIPCIONES d
WHERE d.tabla = e.tabla AND d.campo = '*' AND e.descripcion IS DISTINCT FROM d.descripcion;

-- Atributos nuevos (campos de tablas y vistas). Descripción propia o común ('*').
INSERT INTO MET_ATRIBUTOS (tabla, campo, tipo, capa, descripcion, ingesta_actualizacion)
SELECT c.table_name, c.column_name, c.data_type,
       coalesce(d.capa, cp.capa),          -- la capa de una descripción común no se hereda
       coalesce(d.descripcion, g.descripcion,
                CASE WHEN o.tipo = 'VISTA' THEN 'Columna de la vista ' || c.table_name || ' (ver la descripción de la vista)' END),
       (SELECT ingesta FROM DQM_CONTEXTO)
FROM duckdb_columns() c
JOIN objetos o ON o.tabla = c.table_name
JOIN capa_por_prefijo cp ON cp.tabla = c.table_name
LEFT JOIN MET_DESCRIPCIONES d ON d.tabla = c.table_name AND lower(d.campo) = lower(c.column_name)
LEFT JOIN MET_DESCRIPCIONES g ON g.tabla = '*' AND lower(g.campo) = lower(c.column_name)
WHERE NOT EXISTS (SELECT 1 FROM MET_ATRIBUTOS a WHERE a.tabla = c.table_name AND lower(a.campo) = lower(c.column_name));

-- Campos de origen (TXT_ y TMP_): la regla de formato hace de descripción.
UPDATE MET_ATRIBUTOS a
SET descripcion = 'Campo ' || f.campo || ' de ' || f.tabla || '.csv; tipo ' || f.tipo
                  || CASE WHEN f.es_pk THEN '; clave primaria' ELSE '' END
                  || CASE WHEN f.ref_tabla IS NOT NULL THEN '; referencia a ' || f.ref_tabla || '.' || f.ref_campo ELSE '' END
                  || CASE WHEN f.dominio IS NOT NULL THEN '; dominio ' || f.dominio ELSE '' END
FROM MET_FORMATO f
WHERE a.descripcion IS NULL AND (a.tabla LIKE 'TXT\_%' ESCAPE '\' OR a.tabla LIKE 'TMP\_%' ESCAPE '\')
  AND lower(substr(a.tabla, 5)) = f.tabla AND lower(a.campo) = lower(f.campo);

-- Linaje generado del catálogo (paso 5): TXT_ <- CSV, TMP_ <- TXT_ (mismos nombres) y los
-- campos de control del DWA. Lo escrito a mano junto a cada carga no se pisa.
INSERT INTO MET_LINAJE
SELECT c.table_name, c.column_name, o.archivos, CASE WHEN c.column_name <> 'fila' THEN c.column_name END,
       CASE WHEN c.column_name = 'fila' THEN 'número de línea del CSV (row_number al leer)' ELSE 'texto tal como viene' END,
       o.script
FROM duckdb_columns() c
JOIN (SELECT destino, string_agg(DISTINCT origen, ' / ' ORDER BY origen) AS archivos, min(script) AS script
      FROM DQM_PROCESOS WHERE destino LIKE 'TXT\_%' ESCAPE '\' AND accion = 'CARGA' GROUP BY destino) o
  ON o.destino = c.table_name
WHERE NOT EXISTS (SELECT 1 FROM MET_LINAJE l WHERE l.tabla = c.table_name AND l.campo = c.column_name);

INSERT INTO MET_LINAJE
SELECT c.table_name, c.column_name, 'TXT_' || substr(c.table_name, 5), c.column_name,
       CASE WHEN f.tipo IS NULL THEN 'directo'
            ELSE 'nn() (''NULL'' y vacío → NULL) y CAST a ' || f.tipo END, p.script
FROM duckdb_columns() c
JOIN (SELECT destino, min(script) AS script FROM DQM_PROCESOS
      WHERE destino LIKE 'TMP\_%' ESCAPE '\' GROUP BY destino) p ON p.destino = c.table_name
LEFT JOIN MET_FORMATO f ON f.tabla = lower(substr(c.table_name, 5)) AND lower(f.campo) = lower(c.column_name)
WHERE NOT EXISTS (SELECT 1 FROM MET_LINAJE l WHERE l.tabla = c.table_name AND l.campo = c.column_name);

INSERT INTO MET_LINAJE
SELECT c.table_name, c.column_name, NULL, NULL,
       CASE c.column_name WHEN 'ingesta_alta' THEN 'ingesta en curso al dar de alta (DQM_CONTEXTO)'
                          WHEN 'ingesta_modif' THEN 'ingesta en curso al modificar o dar de baja (DQM_CONTEXTO)'
                          WHEN 'activo' THEN 'true al alta; false con una baja de TXT_BAJAS'
                          ELSE 'uuidv7() al dar de alta' END,
       '22_cargar_dwa.sql'
FROM duckdb_columns() c
WHERE c.table_name LIKE 'DWA\_%' ESCAPE '\'
  AND (c.column_name IN ('ingesta_alta', 'ingesta_modif', 'activo')
       OR (c.table_name LIKE 'DWA\_DIM\_%' ESCAPE '\' AND c.column_index = 1 AND c.column_name LIKE '%\_sk' ESCAPE '\'))
  AND NOT EXISTS (SELECT 1 FROM MET_LINAJE l WHERE l.tabla = c.table_name AND l.campo = c.column_name);

DROP VIEW objetos;
DROP VIEW capa_por_prefijo;

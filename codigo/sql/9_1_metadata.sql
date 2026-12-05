-- Etapa: 2 · Ingeniería (pasos 5, 6, 7) y 3 · Actualización (paso 9j)
-- Descripción: Actualiza MET_ENTIDADES y MET_ATRIBUTOS con todas las tablas, vistas y campos de la base, sus capas y descripciones; marca lo nuevo o cambiado en la ingesta en curso; completa el linaje que sale del catálogo (TXT_, TMP_ y campos de control del DWA).

-- Tablas y vistas de la base (sin las internas de SQLite ni las temporales de cada script).
DROP VIEW IF EXISTS objetos;
CREATE TEMP VIEW objetos AS
SELECT m.name AS tabla, 'TABLA' AS tipo
FROM sqlite_master m WHERE m.type = 'table' AND m.name NOT LIKE 'sqlite\_%' ESCAPE '\'
UNION ALL
SELECT m.name, 'VISTA' FROM sqlite_master m WHERE m.type = 'view';

DROP VIEW IF EXISTS capa_por_prefijo;
CREATE TEMP VIEW capa_por_prefijo AS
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

-- Columnas de cada tabla y vista, del catálogo (pragma_table_info): posición desde 0, nombre y tipo.
DROP VIEW IF EXISTS columnas;
CREATE TEMP VIEW columnas AS
SELECT o.tabla, o.tipo AS tipo_objeto, c.cid AS posicion, c.name AS campo, c.type AS tipo
FROM objetos o, pragma_table_info(o.tabla) c;

-- Entidades nuevas (filas se completa al final tras ANALYZE).
INSERT INTO MET_ENTIDADES (tabla, capa, tipo, descripcion, filas, ingesta_actualizacion)
SELECT o.tabla, coalesce(d.capa, c.capa), o.tipo, d.descripcion, NULL, (SELECT ingesta FROM DQM_CONTEXTO)
FROM objetos o
JOIN capa_por_prefijo c ON c.tabla = o.tabla
LEFT JOIN MET_DESCRIPCIONES d ON d.tabla = o.tabla AND d.campo = '*'
WHERE o.tabla NOT IN (SELECT tabla FROM MET_ENTIDADES);

-- Descripciones agregadas después del alta de la entidad.
UPDATE MET_ENTIDADES AS e SET descripcion = d.descripcion
FROM MET_DESCRIPCIONES d
WHERE d.tabla = e.tabla AND d.campo = '*' AND e.descripcion IS NOT d.descripcion;

-- Atributos nuevos (campos de tablas y vistas). Descripción propia o común ('*').
INSERT INTO MET_ATRIBUTOS (tabla, campo, tipo, capa, descripcion, ingesta_actualizacion)
SELECT c.tabla, c.campo, c.tipo,
       coalesce(d.capa, cp.capa),          -- la capa de una descripción común no se hereda
       coalesce(d.descripcion, g.descripcion,
                CASE WHEN c.tipo_objeto = 'VISTA' THEN 'Columna de la vista ' || c.tabla || ' (ver la descripción de la vista)' END),
       (SELECT ingesta FROM DQM_CONTEXTO)
FROM columnas c
JOIN capa_por_prefijo cp ON cp.tabla = c.tabla
LEFT JOIN MET_DESCRIPCIONES d ON d.tabla = c.tabla AND lower(d.campo) = lower(c.campo)
LEFT JOIN MET_DESCRIPCIONES g ON g.tabla = '*' AND lower(g.campo) = lower(c.campo)
WHERE NOT EXISTS (SELECT 1 FROM MET_ATRIBUTOS a WHERE a.tabla = c.tabla AND lower(a.campo) = lower(c.campo));

-- Campos de origen (TXT_ y TMP_): la regla de formato hace de descripción.
UPDATE MET_ATRIBUTOS AS a
SET descripcion = 'Campo ' || f.campo || ' de ' || f.tabla || '.csv; tipo ' || f.tipo
                  || CASE WHEN f.es_pk THEN '; clave primaria' ELSE '' END
                  || CASE WHEN f.ref_tabla IS NOT NULL THEN '; referencia a ' || f.ref_tabla || '.' || f.ref_campo ELSE '' END
                  || CASE WHEN f.dominio IS NOT NULL THEN '; dominio ' || f.dominio ELSE '' END
FROM MET_FORMATO f
WHERE a.descripcion IS NULL AND (a.tabla LIKE 'TXT\_%' ESCAPE '\' OR a.tabla LIKE 'TMP\_%' ESCAPE '\')
  AND lower(substr(a.tabla, 5)) = f.tabla AND lower(a.campo) = lower(f.campo);

-- Linaje generado del catálogo (paso 5). Lo escrito a mano junto a cada carga no se pisa.
-- TXT_ <- archivo: el campo de origen es el encabezado del archivo en la misma posición
-- (MET_ENCABEZADOS), así se ve el renombre de world-data.
INSERT INTO MET_LINAJE (tabla, campo, origen_tabla, origen_campo, transformacion, script)
SELECT c.tabla, c.campo,
       (SELECT group_concat(origen, ' / ') FROM (SELECT DISTINCT p.origen FROM DQM_PROCESOS p
                                                WHERE p.destino = c.tabla AND p.accion = 'CARGA' ORDER BY p.origen)),
       CASE WHEN c.campo <> 'fila' THEN
            (SELECT min(h.encabezado) FROM MET_ENCABEZADOS h JOIN MET_ARCHIVOS a ON a.archivo = h.archivo
             WHERE a.tabla_txt = c.tabla AND h.posicion = c.posicion) END,
       CASE WHEN c.campo = 'fila' THEN 'número de línea del archivo (lo asigna run.py al bajarlo)' ELSE 'texto tal como viene' END,
       'run.py'
FROM columnas c
WHERE c.tabla IN (SELECT destino FROM DQM_PROCESOS WHERE destino LIKE 'TXT\_%' ESCAPE '\' AND accion = 'CARGA')
  AND NOT EXISTS (SELECT 1 FROM MET_LINAJE l WHERE l.tabla = c.tabla AND l.campo = c.campo);

-- TMP_ <- TXT_ (mismos nombres).
INSERT INTO MET_LINAJE (tabla, campo, origen_tabla, origen_campo, transformacion, script)
SELECT c.tabla, c.campo, 'TXT_' || substr(c.tabla, 5), c.campo,
       CASE WHEN f.tipo IS NULL THEN 'directo'
            ELSE '''NULL'' y vacío → NULL, y CAST a ' || f.tipo END,
       (SELECT min(p.script) FROM DQM_PROCESOS p WHERE p.destino = c.tabla)
FROM columnas c
LEFT JOIN MET_FORMATO f ON f.tabla = lower(substr(c.tabla, 5)) AND lower(f.campo) = lower(c.campo)
WHERE c.tabla IN (SELECT destino FROM DQM_PROCESOS WHERE destino LIKE 'TMP\_%' ESCAPE '\')
  AND NOT EXISTS (SELECT 1 FROM MET_LINAJE l WHERE l.tabla = c.tabla AND l.campo = c.campo);

-- Campos de control del DWA y claves subrogadas propias.
INSERT INTO MET_LINAJE (tabla, campo, origen_tabla, origen_campo, transformacion, script)
SELECT c.tabla, c.campo, NULL, NULL,
       CASE c.campo WHEN 'ingesta_alta' THEN 'ingesta en curso al dar de alta (DQM_CONTEXTO)'
                    WHEN 'ingesta_modif' THEN 'ingesta en curso al modificar o dar de baja (DQM_CONTEXTO)'
                    WHEN 'activo' THEN 'verdadero al alta; falso con una baja de TXT_BAJAS'
                    ELSE 'UUID v7 generado al dar de alta (valor por defecto de la clave)' END,
       '2_3_cargar_dwa.sql'
FROM columnas c
WHERE c.tabla LIKE 'DWA\_%' ESCAPE '\' AND c.tipo_objeto = 'TABLA'
  AND (c.campo IN ('ingesta_alta', 'ingesta_modif', 'activo')
       OR (c.tabla LIKE 'DWA\_%' ESCAPE '\' AND c.tabla <> 'DWA_DIM_TIEMPO' AND c.posicion = 0 AND c.campo LIKE '%\_sk' ESCAPE '\'))
  AND NOT EXISTS (SELECT 1 FROM MET_LINAJE l WHERE l.tabla = c.tabla AND l.campo = c.campo);

-- Cantidad de filas de cada tabla al cierre: ANALYZE corre al final (después de poblar
-- MET_ENTIDADES, MET_ATRIBUTOS y MET_LINAJE) para que sqlite_stat1 refleje el volumen real.
-- Nota: DQM_LOG suma una fila adicional inmediatamente después, cuando run.py cierra este script.
ANALYZE;

UPDATE MET_ENTIDADES AS e
SET filas = coalesce((SELECT CAST(s.stat AS INTEGER) FROM sqlite_stat1 s WHERE s.tbl = e.tabla LIMIT 1), 0),
    ingesta_actualizacion = (SELECT ingesta FROM DQM_CONTEXTO)
WHERE e.tipo = 'TABLA'
  AND e.filas IS NOT coalesce((SELECT CAST(s.stat AS INTEGER) FROM sqlite_stat1 s WHERE s.tbl = e.tabla LIMIT 1), 0);

DROP VIEW columnas;
DROP VIEW capa_por_prefijo;
DROP VIEW objetos;

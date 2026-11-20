-- Etapa: 3 · Actualización (paso 10)
-- Descripción: Agrega a DWA_DIM_PAIS los indicadores de world-data-2023, vinculados por la tabla de equivalencias MET_PAISES, y calcula el PBI per cápita (enriquecimiento).

ALTER TABLE DWA_DIM_PAIS ADD COLUMN IF NOT EXISTS nombre_world VARCHAR;
ALTER TABLE DWA_DIM_PAIS ADD COLUMN IF NOT EXISTS abreviatura VARCHAR;
ALTER TABLE DWA_DIM_PAIS ADD COLUMN IF NOT EXISTS capital VARCHAR;
ALTER TABLE DWA_DIM_PAIS ADD COLUMN IF NOT EXISTS moneda VARCHAR;
ALTER TABLE DWA_DIM_PAIS ADD COLUMN IF NOT EXISTS poblacion BIGINT;
ALTER TABLE DWA_DIM_PAIS ADD COLUMN IF NOT EXISTS superficie_km2 DOUBLE;
ALTER TABLE DWA_DIM_PAIS ADD COLUMN IF NOT EXISTS densidad DOUBLE;
ALTER TABLE DWA_DIM_PAIS ADD COLUMN IF NOT EXISTS pbi DOUBLE;
ALTER TABLE DWA_DIM_PAIS ADD COLUMN IF NOT EXISTS pbi_per_capita DOUBLE;
ALTER TABLE DWA_DIM_PAIS ADD COLUMN IF NOT EXISTS tasa_desempleo DOUBLE;
ALTER TABLE DWA_DIM_PAIS ADD COLUMN IF NOT EXISTS esperanza_vida DOUBLE;
ALTER TABLE DWA_DIM_PAIS ADD COLUMN IF NOT EXISTS latitud DOUBLE;
ALTER TABLE DWA_DIM_PAIS ADD COLUMN IF NOT EXISTS longitud DOUBLE;

-- Nombre en world-data según MET_PAISES (UK → United Kingdom, USA → United States,
-- Ireland → Republic of Ireland; LEDGER H11).
UPDATE DWA_DIM_PAIS p
SET nombre_world = m.pais_world
FROM (SELECT DISTINCT pais_estandar, pais_world FROM MET_PAISES) m
WHERE m.pais_estandar = p.pais;

UPDATE DWA_DIM_PAIS p
SET abreviatura = w.abreviatura, capital = w.capital, moneda = w.moneda, poblacion = w.poblacion,
    superficie_km2 = w.superficie_km2, densidad = w.densidad, pbi = w.pbi,
    pbi_per_capita = w.pbi / nullif(w.poblacion, 0),
    tasa_desempleo = w.tasa_desempleo, esperanza_vida = w.esperanza_vida, latitud = w.latitud, longitud = w.longitud,
    ingesta_modif = (SELECT ingesta FROM DQM_CONTEXTO)
FROM TMP_WORLD_DATA w
WHERE w.pais = p.nombre_world AND integra('world_data');

INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), '33_vincular_paises.sql', 'TMP_WORLD_DATA', 'DWA_DIM_PAIS', 'MODIFICACION',
       (SELECT count(*) FROM TMP_WORLD_DATA), count(*) FILTER (WHERE poblacion IS NOT NULL OR pbi IS NOT NULL),
       count(*) FILTER (WHERE nombre_world IS NULL OR nombre_world NOT IN (SELECT pais FROM TMP_WORLD_DATA))
FROM DWA_DIM_PAIS;

-- Control: países del DWA que quedaron sin vincular con world-data.
INSERT INTO DQM_CONTROLES (ingesta, momento, tabla, campo, tipo_control, regla, evaluadas, errores, pct_error)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), 'despues', 'DWA_DIM_PAIS', 'nombre_world', 'RI_INTEGRACION',
       'world_data.pais', count(*),
       count(*) FILTER (WHERE nombre_world IS NULL OR nombre_world NOT IN (SELECT pais FROM TMP_WORLD_DATA)),
       round(100.0 * count(*) FILTER (WHERE nombre_world IS NULL OR nombre_world NOT IN (SELECT pais FROM TMP_WORLD_DATA)) / count(*), 2)
FROM DWA_DIM_PAIS;

INSERT INTO MET_DESCRIPCIONES VALUES
('DWA_DIM_PAIS','nombre_world','DWA','Nombre del país en world-data-2023 (vínculo)'),
('DWA_DIM_PAIS','abreviatura','DWA','Código ISO de dos letras'),
('DWA_DIM_PAIS','capital','DWA','Capital o ciudad principal'),
('DWA_DIM_PAIS','moneda','DWA','Código de moneda'),
('DWA_DIM_PAIS','poblacion','DWA','Población (world-data-2023)'),
('DWA_DIM_PAIS','superficie_km2','DWA','Superficie en km²'),
('DWA_DIM_PAIS','densidad','DWA','Habitantes por km²'),
('DWA_DIM_PAIS','pbi','DWA','PBI en dólares'),
('DWA_DIM_PAIS','pbi_per_capita','Enriquecimiento','pbi / poblacion'),
('DWA_DIM_PAIS','tasa_desempleo','DWA','Tasa de desempleo (%)'),
('DWA_DIM_PAIS','esperanza_vida','DWA','Esperanza de vida al nacer (años)'),
('DWA_DIM_PAIS','latitud','DWA','Latitud'),
('DWA_DIM_PAIS','longitud','DWA','Longitud');

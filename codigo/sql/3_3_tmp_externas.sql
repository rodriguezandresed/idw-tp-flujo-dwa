-- Etapa: 3 · Actualización (pasos 10 y 11)
-- Descripción: Crea y carga TMP_CUSTOMERS_SCORE y TMP_WORLD_DATA con tipos, a partir de las TXT_ aceptadas; de world-data se toman solo los indicadores que usa el DWA.

CREATE TABLE IF NOT EXISTS TMP_CUSTOMERS_SCORE (customerID VARCHAR PRIMARY KEY, score INTEGER);

-- Recomendación 21: no hace falta pasar todos los atributos. Se eligen los que sirven
-- para contextualizar ventas por país: tamaño (población, superficie), riqueza (PBI),
-- mercado laboral (desempleo), bienestar (esperanza de vida) y ubicación (mapa).
CREATE TABLE IF NOT EXISTS TMP_WORLD_DATA (
    pais            VARCHAR PRIMARY KEY,
    abreviatura     VARCHAR,
    poblacion       INTEGER,
    superficie_km2  DOUBLE,
    densidad        DOUBLE,
    pbi             DOUBLE,
    tasa_desempleo  DOUBLE,
    esperanza_vida  DOUBLE,
    latitud         DOUBLE,
    longitud        DOUBLE,
    capital         VARCHAR,
    moneda          VARCHAR
);

-- Números con formato ($, separador de miles, %, espacios): se quitan esos signos y se lee el número.
-- Pasan solo las tablas aceptadas y las filas sin error residual, como en 1_6_tmp.sql.
DELETE FROM TMP_CUSTOMERS_SCORE;
DELETE FROM TMP_WORLD_DATA;

INSERT INTO TMP_CUSTOMERS_SCORE
SELECT CASE WHEN customerID IS NULL OR trim(customerID) IN ('', 'NULL') THEN NULL ELSE trim(customerID) END, CAST(CASE WHEN score IS NULL OR trim(score) IN ('', 'NULL') THEN NULL ELSE trim(score) END AS INTEGER)
FROM TXT_CUSTOMERS_SCORE
WHERE EXISTS (SELECT 1 FROM DQM_DECISIONES d WHERE d.ingesta = (SELECT ingesta FROM DQM_CONTEXTO)
              AND d.etapa = 'INGESTA' AND d.tabla = 'customers_score' AND d.decision = 'ACEPTADA')
  AND fila NOT IN (SELECT e.fila FROM DQM_ERRORES e WHERE e.ingesta = (SELECT ingesta FROM DQM_CONTEXTO)
                   AND e.proposito = 'filtro' AND e.tabla = 'customers_score' AND e.fila IS NOT NULL);

INSERT INTO TMP_WORLD_DATA
SELECT CASE WHEN pais IS NULL OR trim(pais) IN ('', 'NULL') THEN NULL ELSE trim(pais) END,
       CASE WHEN abreviatura IS NULL OR trim(abreviatura) IN ('', 'NULL') THEN NULL ELSE trim(abreviatura) END,
       CAST(CAST(nullif(replace(replace(replace(replace(replace(trim(poblacion), '$', ''), ',', ''), '%', ''), ' ', ''), char(160), ''), '') AS REAL) AS INTEGER),
       CAST(nullif(replace(replace(replace(replace(replace(trim(superficie_km2), '$', ''), ',', ''), '%', ''), ' ', ''), char(160), ''), '') AS REAL),
       CAST(nullif(replace(replace(replace(replace(replace(trim(densidad), '$', ''), ',', ''), '%', ''), ' ', ''), char(160), ''), '') AS REAL),
       CAST(nullif(replace(replace(replace(replace(replace(trim(pbi), '$', ''), ',', ''), '%', ''), ' ', ''), char(160), ''), '') AS REAL),
       CAST(nullif(replace(replace(replace(replace(replace(trim(tasa_desempleo), '$', ''), ',', ''), '%', ''), ' ', ''), char(160), ''), '') AS REAL),
       CAST(nullif(replace(replace(replace(replace(replace(trim(esperanza_vida), '$', ''), ',', ''), '%', ''), ' ', ''), char(160), ''), '') AS REAL),
       CAST(nullif(replace(replace(replace(replace(replace(trim(latitud), '$', ''), ',', ''), '%', ''), ' ', ''), char(160), ''), '') AS REAL),
       CAST(nullif(replace(replace(replace(replace(replace(trim(longitud), '$', ''), ',', ''), '%', ''), ' ', ''), char(160), ''), '') AS REAL),
       CASE WHEN capital IS NULL OR trim(capital) IN ('', 'NULL') THEN NULL ELSE trim(capital) END,
       CASE WHEN moneda IS NULL OR trim(moneda) IN ('', 'NULL') THEN NULL ELSE trim(moneda) END
FROM TXT_WORLD_DATA
WHERE EXISTS (SELECT 1 FROM DQM_DECISIONES d WHERE d.ingesta = (SELECT ingesta FROM DQM_CONTEXTO)
              AND d.etapa = 'INGESTA' AND d.tabla = 'world_data' AND d.decision = 'ACEPTADA')
  AND fila NOT IN (SELECT e.fila FROM DQM_ERRORES e WHERE e.ingesta = (SELECT ingesta FROM DQM_CONTEXTO)
                   AND e.proposito = 'filtro' AND e.tabla = 'world_data' AND e.fila IS NOT NULL);

INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), '3_3_tmp_externas.sql', o, d, 'CARGA', l, e,
       (SELECT count(DISTINCT fila) FROM DQM_ERRORES
        WHERE ingesta = (SELECT ingesta FROM DQM_CONTEXTO) AND proposito = 'filtro' AND tabla = lower(substr(o, 5)))
FROM (
              SELECT 'TXT_CUSTOMERS_SCORE' o, 'TMP_CUSTOMERS_SCORE' d, (SELECT count(*) FROM TXT_CUSTOMERS_SCORE) l, (SELECT count(*) FROM TMP_CUSTOMERS_SCORE) e
    UNION ALL SELECT 'TXT_WORLD_DATA', 'TMP_WORLD_DATA', (SELECT count(*) FROM TXT_WORLD_DATA), (SELECT count(*) FROM TMP_WORLD_DATA)
);

INSERT INTO MET_DESCRIPCIONES VALUES
('TMP_CUSTOMERS_SCORE','*','Temporal tipada','Score de clientes validado y corregido'),
('TMP_WORLD_DATA','*','Temporal tipada','Indicadores de país seleccionados de world-data-2023, tipados');

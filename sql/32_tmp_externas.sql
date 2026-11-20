-- Etapa: 3 · Actualización (pasos 10 y 11)
-- Descripción: Crea y carga TMP_CUSTOMERS_SCORE y TMP_WORLD_DATA con tipos, a partir de las TXT_ aceptadas; de world-data se toman solo los indicadores que usa el DWA.

CREATE TABLE IF NOT EXISTS TMP_CUSTOMERS_SCORE (customerID VARCHAR PRIMARY KEY, score INTEGER);

-- Recomendación 21: no hace falta pasar todos los atributos. Se eligen los que sirven
-- para contextualizar ventas por país: tamaño (población, superficie), riqueza (PBI),
-- mercado laboral (desempleo), bienestar (esperanza de vida) y ubicación (mapa).
CREATE TABLE IF NOT EXISTS TMP_WORLD_DATA (
    pais            VARCHAR PRIMARY KEY,
    abreviatura     VARCHAR,
    poblacion       BIGINT,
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

-- num(x): texto con formato ($, separador de miles, %, espacios) a número.
CREATE OR REPLACE MACRO num(x) AS TRY_CAST(regexp_replace(nn(x), '[$,%\s]', '', 'g') AS DOUBLE);

DELETE FROM TMP_CUSTOMERS_SCORE;
DELETE FROM TMP_WORLD_DATA;

INSERT INTO TMP_CUSTOMERS_SCORE
SELECT nn(customerID), CAST(nn(score) AS INTEGER) FROM TXT_CUSTOMERS_SCORE WHERE acepta('customers_score') AND NOT rechazada('customers_score', fila);

INSERT INTO TMP_WORLD_DATA
SELECT nn(pais), nn(abreviatura), CAST(num(poblacion) AS BIGINT), num(superficie_km2), num(densidad), num(pbi),
       num(tasa_desempleo), num(esperanza_vida), num(latitud), num(longitud), nn(capital), nn(moneda)
FROM TXT_WORLD_DATA WHERE acepta('world_data') AND NOT rechazada('world_data', fila);

INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), '32_tmp_externas.sql', o, d, 'CARGA', l, e,
       (SELECT count(DISTINCT fila) FROM DQM_ERRORES
        WHERE ingesta = (SELECT ingesta FROM DQM_CONTEXTO) AND momento = 'despues' AND tabla = lower(substr(o, 5)))
FROM (
              SELECT 'TXT_CUSTOMERS_SCORE' o, 'TMP_CUSTOMERS_SCORE' d, (SELECT count(*) FROM TXT_CUSTOMERS_SCORE) l, (SELECT count(*) FROM TMP_CUSTOMERS_SCORE) e
    UNION ALL SELECT 'TXT_WORLD_DATA', 'TMP_WORLD_DATA', (SELECT count(*) FROM TXT_WORLD_DATA), (SELECT count(*) FROM TMP_WORLD_DATA)
);

INSERT INTO MET_DESCRIPCIONES VALUES
('TMP_CUSTOMERS_SCORE','*','Temporal tipada','Score de clientes validado y corregido'),
('TMP_WORLD_DATA','*','Temporal tipada','Indicadores de país seleccionados de world-data-2023, tipados');

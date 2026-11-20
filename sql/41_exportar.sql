-- Etapa: 4 · Publicación (paso 13)
-- Descripción: Exporta el producto de datos y las tablas del DQM a CSV en export/ para los tableros (Power BI no lee DuckDB sin driver ODBC, LEDGER D16).

COPY DP01_VENTAS_CLIENTE_PAIS TO 'export/DP01_VENTAS_CLIENTE_PAIS.csv' (HEADER, DELIMITER ',');
COPY DQM_LOG          TO 'export/DQM_LOG.csv'          (HEADER, DELIMITER ',');
COPY DQM_PROCESOS     TO 'export/DQM_PROCESOS.csv'     (HEADER, DELIMITER ',');
COPY DQM_CONTROLES    TO 'export/DQM_CONTROLES.csv'    (HEADER, DELIMITER ',');
COPY DQM_ERRORES      TO 'export/DQM_ERRORES.csv'      (HEADER, DELIMITER ',');
COPY DQM_CORRECCIONES TO 'export/DQM_CORRECCIONES.csv' (HEADER, DELIMITER ',');
COPY DQM_PERFIL       TO 'export/DQM_PERFIL.csv'       (HEADER, DELIMITER ',');
COPY DQM_DECISIONES   TO 'export/DQM_DECISIONES.csv'   (HEADER, DELIMITER ',');
COPY DWM_HISTORIA     TO 'export/DWM_HISTORIA.csv'     (HEADER, DELIMITER ',');

INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), '41_exportar.sql', t, 'export/' || t || '.csv', 'EXPORT', n, n, 0
FROM (
              SELECT 'DP01_VENTAS_CLIENTE_PAIS' t, (SELECT count(*) FROM DP01_VENTAS_CLIENTE_PAIS) n
    UNION ALL SELECT 'DQM_LOG', (SELECT count(*) FROM DQM_LOG)
    UNION ALL SELECT 'DQM_PROCESOS', (SELECT count(*) FROM DQM_PROCESOS)
    UNION ALL SELECT 'DQM_CONTROLES', (SELECT count(*) FROM DQM_CONTROLES)
    UNION ALL SELECT 'DQM_ERRORES', (SELECT count(*) FROM DQM_ERRORES)
    UNION ALL SELECT 'DQM_CORRECCIONES', (SELECT count(*) FROM DQM_CORRECCIONES)
    UNION ALL SELECT 'DQM_PERFIL', (SELECT count(*) FROM DQM_PERFIL)
    UNION ALL SELECT 'DQM_DECISIONES', (SELECT count(*) FROM DQM_DECISIONES)
    UNION ALL SELECT 'DWM_HISTORIA', (SELECT count(*) FROM DWM_HISTORIA)
);

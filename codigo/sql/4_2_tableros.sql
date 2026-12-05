-- Etapa: 4 · Publicación (paso 13)
-- Descripción: Registra los tres tableros Streamlit (producto de datos, DQM e incidencias por área) en la Metadata y deja su huella de publicación en el DQM. Los tableros leen dwa.sqlite directamente.

CREATE TABLE IF NOT EXISTS MET_TABLEROS (
    tablero      VARCHAR PRIMARY KEY,
    archivo      VARCHAR NOT NULL,
    fuentes      VARCHAR NOT NULL,
    descripcion  VARCHAR NOT NULL
);

INSERT INTO MET_TABLEROS VALUES
('Ventas por cliente y país', 'tablero/ventas.py', 'DP01_VENTAS_CLIENTE_PAIS, DWA_FACT_PEDIDOS, DWA_DIM_TIEMPO',
 'Explotación del DP01: ventas por mes, país y score, ventas por habitante vs PBI per cápita, mapa y clientes (paso 13a)'),
('Calidad de datos', 'tablero/calidad.py',
 'DQM_DECISIONES, DQM_ERRORES, DQM_CORRECCIONES, DQM_CONTROLES, DQM_PERFIL, DQM_LOG, DQM_PROCESOS, DWM_HISTORIA',
 'Navegación del DQM por ingesta: decisiones, errores, correcciones, controles, perfilado, ejecuciones y Memoria (paso 13b)'),
('Incidencias por área', 'tablero/incidencias.py', 'DQM_INCIDENCIAS, MET_RESPONSABLES',
 'Qué tiene que corregir o revisar cada área dueña del dato en su sistema, con descarga en CSV (paso 13b)');

INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), '4_2_tableros.sql', fuentes, archivo, 'PUBLICACION', NULL, NULL, 0
FROM MET_TABLEROS;

INSERT INTO MET_DESCRIPCIONES VALUES
('MET_TABLEROS','*','Metadata','Tableros publicados: archivo, tablas que leen y descripción');

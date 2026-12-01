-- Etapa: 1 · Adquisición (paso 4)
-- Descripción: Crea el Data Quality Mart: contexto de ejecución, log, procesos, controles, errores, correcciones, perfilado y decisiones.

-- Contexto de la corrida: qué ingesta se está procesando (1 o 2).
-- Los scripts compartidos entre ingestas leen este valor.
CREATE TABLE DQM_CONTEXTO (
    ingesta  INTEGER,
    inicio   TIMESTAMP
);
INSERT INTO DQM_CONTEXTO VALUES (NULL, current_timestamp);

-- Una fila por ejecución de script (la escribe run.py).
CREATE SEQUENCE seq_dqm_log;
CREATE TABLE DQM_LOG (
    log_id     INTEGER DEFAULT nextval('seq_dqm_log') PRIMARY KEY,
    script     VARCHAR NOT NULL,
    ingesta    INTEGER,
    inicio     TIMESTAMP NOT NULL,
    fin        TIMESTAMP NOT NULL,
    resultado  VARCHAR NOT NULL,          -- OK | ERROR
    mensaje    VARCHAR
);

-- Huella de cada copia o transformación de datos entre capas.
CREATE SEQUENCE seq_dqm_proceso;
CREATE TABLE DQM_PROCESOS (
    proceso_id        INTEGER DEFAULT nextval('seq_dqm_proceso') PRIMARY KEY,
    ingesta           INTEGER,
    script            VARCHAR NOT NULL,
    origen            VARCHAR NOT NULL,
    destino           VARCHAR NOT NULL,
    accion            VARCHAR NOT NULL,   -- CARGA | ALTA | MODIFICACION | RECALCULO | PERFILADO | PUBLICACION
    filas_leidas      BIGINT,
    filas_escritas    BIGINT,
    filas_rechazadas  BIGINT,
    fecha             TIMESTAMP DEFAULT current_timestamp
);

-- Resultado agregado de cada control por tabla y campo.
CREATE TABLE DQM_CONTROLES (
    ingesta          INTEGER NOT NULL,
    momento          VARCHAR NOT NULL,    -- antes | despues (de las correcciones)
    tabla            VARCHAR NOT NULL,
    campo            VARCHAR NOT NULL,    -- '*' para controles de tabla
    tipo_control     VARCHAR NOT NULL,    -- FORMATO | NULO | DOMINIO | TEXTO | PK | RI_TXT | RI_TMP | RI_INTEGRACION | COMPARACION
    regla            VARCHAR,
    evaluadas        BIGINT,
    errores          BIGINT,
    pct_error        DOUBLE,
    fecha            TIMESTAMP DEFAULT current_timestamp
);

-- Detalle de cada valor que falló un control.
CREATE TABLE DQM_ERRORES (
    ingesta       INTEGER NOT NULL,
    momento       VARCHAR NOT NULL,
    tabla         VARCHAR NOT NULL,
    fila          INTEGER,
    campo         VARCHAR NOT NULL,
    valor         VARCHAR,
    tipo_control  VARCHAR NOT NULL,
    regla         VARCHAR
);

-- Cada corrección aplicada: regla, valor anterior y nuevo.
CREATE TABLE DQM_CORRECCIONES (
    ingesta         INTEGER NOT NULL,
    tabla           VARCHAR NOT NULL,
    fila            INTEGER,
    clave           VARCHAR,
    campo           VARCHAR NOT NULL,
    regla           VARCHAR NOT NULL,
    valor_anterior  VARCHAR,
    valor_nuevo     VARCHAR,
    evidencia       VARCHAR,
    fecha           TIMESTAMP DEFAULT current_timestamp
);

-- Incidencias para el área dueña de cada dato: qué corregir o revisar en el sistema de origen.
CREATE TABLE DQM_INCIDENCIAS (
    ingesta        INTEGER NOT NULL,
    area           VARCHAR NOT NULL,
    estado         VARCHAR NOT NULL,      -- Corregido en el DWA | A verificar | Rechazado | Falta el dato
    origen         VARCHAR NOT NULL,      -- correccion | error | faltante
    tabla_origen   VARCHAR NOT NULL,
    clave          VARCHAR,
    campo          VARCHAR NOT NULL,
    valor_origen   VARCHAR,
    valor_dwa      VARCHAR,
    problema       VARCHAR NOT NULL,
    accion         VARCHAR NOT NULL,
    evidencia      VARCHAR
);

-- Perfilado: totales de control por tabla y campo.
CREATE TABLE DQM_PERFIL (
    ingesta     INTEGER NOT NULL,
    tabla       VARCHAR NOT NULL,
    campo       VARCHAR NOT NULL,
    filas       BIGINT,
    nulos       BIGINT,
    distintos   BIGINT,
    minimo      VARCHAR,
    maximo      VARCHAR,
    promedio    DOUBLE,
    desvio      DOUBLE,
    outliers    BIGINT,                   -- fuera de [Q1 - 1,5 RIC; Q3 + 1,5 RIC], solo numéricos
    fecha       TIMESTAMP DEFAULT current_timestamp
);

-- Indicadores de calidad y decisión de aceptar o rechazar cada tabla.
CREATE TABLE DQM_DECISIONES (
    ingesta     INTEGER NOT NULL,
    etapa       VARCHAR NOT NULL,         -- INGESTA | INTEGRACION | INGESTA_GLOBAL
    tabla       VARCHAR NOT NULL,
    indicador   VARCHAR NOT NULL,
    valor       DOUBLE,
    umbral      VARCHAR,
    cumple      BOOLEAN,
    decision    VARCHAR NOT NULL,         -- ACEPTADA | RECHAZADA (tabla); TOTAL | PARCIAL | CANCELADA (ingesta)
    fecha       TIMESTAMP DEFAULT current_timestamp
);

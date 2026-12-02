-- Etapa: 1 · Adquisición (paso 4)
-- Descripción: Crea el Data Quality Mart: contexto de ejecución, log, procesos, controles, errores, correcciones, perfilado y decisiones.

-- Contexto de la corrida: qué ingesta se está procesando (1 o 2).
-- Los scripts compartidos entre ingestas leen este valor.
CREATE TABLE DQM_CONTEXTO (
    ingesta  INTEGER,
    inicio   TIMESTAMP
);
INSERT INTO DQM_CONTEXTO VALUES (NULL, current_timestamp);

-- Identificadores: UUID v7 (RFC 9562) en todas las tablas del DQM, como las claves del DWA.
-- Se generan sin coordinación, así dos bases se pueden unir sin choques de claves. SQLite
-- no tiene una función UUID: el valor por defecto lo arma con la hora en milisegundos y
-- randomblob(). En DQM_LOG y DQM_PROCESOS, que se leen en orden de ejecución, un trigger
-- reemplaza los bits que siguen a la hora por un contador de la tabla (método 1 de la RFC 9562,
-- sección 6.2): dos filas del mismo milisegundo, incluso de una misma sentencia, quedan
-- ordenadas, y los últimos 32 bits siguen al azar.

-- Una fila por ejecución de script (la escribe run.py).
CREATE TABLE DQM_LOG (
    log_id     VARCHAR(36) PRIMARY KEY DEFAULT (lower(substr(printf('%012x', CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)), 1, 8) || '-' || substr(printf('%012x', CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)), 9, 4) || '-7' || substr(hex(randomblob(2)), 2, 3) || '-' || substr('89ab', 1 + abs(random()) % 4, 1) || substr(hex(randomblob(2)), 2, 3) || '-' || hex(randomblob(6)))),
    script     VARCHAR NOT NULL,
    ingesta    INTEGER,
    inicio     TIMESTAMP NOT NULL,
    fin        TIMESTAMP NOT NULL,
    resultado  VARCHAR NOT NULL,          -- OK | ERROR
    mensaje    VARCHAR
);

CREATE TRIGGER tr_dqm_log_orden AFTER INSERT ON DQM_LOG
BEGIN
    UPDATE DQM_LOG
    SET log_id = substr(NEW.log_id, 1, 15) || printf('%03x', (NEW.rowid >> 30) & 4095) || '-'
             || printf('%x', 8 + ((NEW.rowid >> 28) & 3)) || printf('%03x', (NEW.rowid >> 16) & 4095) || '-'
             || printf('%04x', NEW.rowid & 65535) || substr(NEW.log_id, 29, 8)
    WHERE rowid = NEW.rowid;
END;

-- Huella de cada copia o transformación de datos entre capas.
CREATE TABLE DQM_PROCESOS (
    proceso_id        VARCHAR(36) PRIMARY KEY DEFAULT (lower(substr(printf('%012x', CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)), 1, 8) || '-' || substr(printf('%012x', CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)), 9, 4) || '-7' || substr(hex(randomblob(2)), 2, 3) || '-' || substr('89ab', 1 + abs(random()) % 4, 1) || substr(hex(randomblob(2)), 2, 3) || '-' || hex(randomblob(6)))),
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

CREATE TRIGGER tr_dqm_procesos_orden AFTER INSERT ON DQM_PROCESOS
BEGIN
    UPDATE DQM_PROCESOS
    SET proceso_id = substr(NEW.proceso_id, 1, 15) || printf('%03x', (NEW.rowid >> 30) & 4095) || '-'
             || printf('%x', 8 + ((NEW.rowid >> 28) & 3)) || printf('%03x', (NEW.rowid >> 16) & 4095) || '-'
             || printf('%04x', NEW.rowid & 65535) || substr(NEW.proceso_id, 29, 8)
    WHERE rowid = NEW.rowid;
END;

-- Resultado agregado de cada control por tabla y campo.
CREATE TABLE DQM_CONTROLES (
    control_id  VARCHAR(36) PRIMARY KEY DEFAULT (lower(substr(printf('%012x', CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)), 1, 8) || '-' || substr(printf('%012x', CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)), 9, 4) || '-7' || substr(hex(randomblob(2)), 2, 3) || '-' || substr('89ab', 1 + abs(random()) % 4, 1) || substr(hex(randomblob(2)), 2, 3) || '-' || hex(randomblob(6)))),
    ingesta          INTEGER NOT NULL,
    proposito        VARCHAR NOT NULL,    -- diagnostico | filtro | informativo (ver MET_DESCRIPCIONES)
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
    error_id  VARCHAR(36) PRIMARY KEY DEFAULT (lower(substr(printf('%012x', CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)), 1, 8) || '-' || substr(printf('%012x', CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)), 9, 4) || '-7' || substr(hex(randomblob(2)), 2, 3) || '-' || substr('89ab', 1 + abs(random()) % 4, 1) || substr(hex(randomblob(2)), 2, 3) || '-' || hex(randomblob(6)))),
    ingesta       INTEGER NOT NULL,
    proposito     VARCHAR NOT NULL,
    tabla         VARCHAR NOT NULL,
    fila          INTEGER,
    campo         VARCHAR NOT NULL,
    valor         VARCHAR,
    tipo_control  VARCHAR NOT NULL,
    regla         VARCHAR
);

-- Cada corrección aplicada: regla, valor anterior y nuevo.
CREATE TABLE DQM_CORRECCIONES (
    correccion_id  VARCHAR(36) PRIMARY KEY DEFAULT (lower(substr(printf('%012x', CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)), 1, 8) || '-' || substr(printf('%012x', CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)), 9, 4) || '-7' || substr(hex(randomblob(2)), 2, 3) || '-' || substr('89ab', 1 + abs(random()) % 4, 1) || substr(hex(randomblob(2)), 2, 3) || '-' || hex(randomblob(6)))),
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
    incidencia_id  VARCHAR(36) PRIMARY KEY DEFAULT (lower(substr(printf('%012x', CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)), 1, 8) || '-' || substr(printf('%012x', CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)), 9, 4) || '-7' || substr(hex(randomblob(2)), 2, 3) || '-' || substr('89ab', 1 + abs(random()) % 4, 1) || substr(hex(randomblob(2)), 2, 3) || '-' || hex(randomblob(6)))),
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
    perfil_id  VARCHAR(36) PRIMARY KEY DEFAULT (lower(substr(printf('%012x', CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)), 1, 8) || '-' || substr(printf('%012x', CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)), 9, 4) || '-7' || substr(hex(randomblob(2)), 2, 3) || '-' || substr('89ab', 1 + abs(random()) % 4, 1) || substr(hex(randomblob(2)), 2, 3) || '-' || hex(randomblob(6)))),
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
    decision_id  VARCHAR(36) PRIMARY KEY DEFAULT (lower(substr(printf('%012x', CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)), 1, 8) || '-' || substr(printf('%012x', CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)), 9, 4) || '-7' || substr(hex(randomblob(2)), 2, 3) || '-' || substr('89ab', 1 + abs(random()) % 4, 1) || substr(hex(randomblob(2)), 2, 3) || '-' || hex(randomblob(6)))),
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

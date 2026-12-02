-- Etapa: 2 · Ingeniería (pasos 6 y 7)
-- Descripción: Crea el modelo dimensional del DWA (constelación de dos hechos, línea de pedido y pedido, con dimensiones compartidas y el pedido como dimensión degenerada), la capa de Memoria (historia por campo y versiones con vigencia) y las vistas de claves del DWA; documenta todo y su linaje en Metadata.

-- Dos hechos con las mismas dimensiones (constelación):
--   DWA_FACT_VENTAS   grano línea de pedido (pedido × producto)
--   DWA_FACT_PEDIDOS  grano pedido: flete y totales, que son del pedido y no de la línea
-- El número de pedido es una dimensión degenerada: vive en los hechos (pedido_id), sin tabla
-- propia, porque todo lo descriptivo del pedido ya es otra dimensión (cliente, vendedor,
-- transportista, fechas, destino). DWA_DIM_CLIENTE y DWA_DIM_DESTINO apuntan a DWA_DIM_PAIS
-- (pais_sk): en ese tramo el modelo es copo de nieve.
-- Claves subrogadas (_sk) UUID v7 en las dimensiones y en los hechos: 48 bits de milisegundos y el resto al
-- azar, así se generan sin coordinación y quedan ordenadas por momento de alta. SQLite no tiene
-- una función UUID: el valor por defecto de cada clave lo arma con randomblob() y la hora
-- (ver uuid7 en la definición de DWA_DIM_PAIS). La clave de negocio (_id) se conserva.
-- ingesta_alta / ingesta_modif: en qué ingesta entró o cambió por última vez la fila.
-- activo: baja lógica (Ingesta2 no trae bajas).

CREATE TABLE DWA_DIM_TIEMPO (
    fecha_sk          INTEGER PRIMARY KEY,   -- AAAAMMDD; 0 = fecha desconocida
    fecha             DATE,
    anio              INTEGER,
    trimestre         INTEGER,
    mes               INTEGER,
    nombre_mes        VARCHAR,
    dia               INTEGER,
    dia_semana        INTEGER,               -- 1 = lunes
    nombre_dia        VARCHAR,
    fin_de_semana     BOOLEAN
);

CREATE TABLE DWA_DIM_PAIS (
    pais_sk        VARCHAR(36) PRIMARY KEY DEFAULT (lower(substr(printf('%012x', CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)), 1, 8) || '-' || substr(printf('%012x', CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)), 9, 4) || '-7' || substr(hex(randomblob(2)), 2, 3) || '-' || substr('89ab', 1 + abs(random()) % 4, 1) || substr(hex(randomblob(2)), 2, 3) || '-' || hex(randomblob(6)))),
    pais           VARCHAR NOT NULL UNIQUE,
    ingesta_alta   INTEGER,
    ingesta_modif  INTEGER
);

CREATE TABLE DWA_DIM_TRANSPORTISTA (
    transportista_sk  VARCHAR(36) PRIMARY KEY DEFAULT (lower(substr(printf('%012x', CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)), 1, 8) || '-' || substr(printf('%012x', CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)), 9, 4) || '-7' || substr(hex(randomblob(2)), 2, 3) || '-' || substr('89ab', 1 + abs(random()) % 4, 1) || substr(hex(randomblob(2)), 2, 3) || '-' || hex(randomblob(6)))),
    transportista_id  INTEGER NOT NULL UNIQUE,
    nombre            VARCHAR,
    telefono          VARCHAR,
    activo            BOOLEAN DEFAULT true,
    ingesta_alta      INTEGER,
    ingesta_modif     INTEGER
);

CREATE TABLE DWA_DIM_EMPLEADO (
    empleado_sk       VARCHAR(36) PRIMARY KEY DEFAULT (lower(substr(printf('%012x', CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)), 1, 8) || '-' || substr(printf('%012x', CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)), 9, 4) || '-7' || substr(hex(randomblob(2)), 2, 3) || '-' || substr('89ab', 1 + abs(random()) % 4, 1) || substr(hex(randomblob(2)), 2, 3) || '-' || hex(randomblob(6)))),
    empleado_id       INTEGER NOT NULL UNIQUE,
    apellido          VARCHAR,
    nombre            VARCHAR,
    cargo             VARCHAR,
    fecha_nacimiento  DATE,
    fecha_ingreso     DATE,
    ciudad            VARCHAR,
    pais              VARCHAR,
    jefe_id           INTEGER,
    jefe_nombre       VARCHAR,               -- enriquecimiento
    antiguedad_anios  INTEGER,               -- enriquecimiento: años al 31/12/1998
    activo            BOOLEAN DEFAULT true,
    ingesta_alta      INTEGER,
    ingesta_modif     INTEGER
);

CREATE TABLE DWA_DIM_PRODUCTO (
    producto_sk          VARCHAR(36) PRIMARY KEY DEFAULT (lower(substr(printf('%012x', CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)), 1, 8) || '-' || substr(printf('%012x', CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)), 9, 4) || '-7' || substr(hex(randomblob(2)), 2, 3) || '-' || substr('89ab', 1 + abs(random()) % 4, 1) || substr(hex(randomblob(2)), 2, 3) || '-' || hex(randomblob(6)))),
    producto_id          INTEGER NOT NULL UNIQUE,
    nombre               VARCHAR,
    categoria_id         INTEGER,
    categoria            VARCHAR,
    proveedor_id         INTEGER,
    proveedor            VARCHAR,
    pais_proveedor       VARCHAR,
    cantidad_por_unidad  VARCHAR,
    precio_lista         DECIMAL(10, 2),
    discontinuado        BOOLEAN,
    ventas_netas         DOUBLE,             -- enriquecimiento
    ranking_ventas       INTEGER,            -- enriquecimiento
    participacion_acum   DOUBLE,             -- enriquecimiento: % acumulado de ventas
    clase_abc            VARCHAR,            -- enriquecimiento: A, B o C
    activo               BOOLEAN DEFAULT true,
    ingesta_alta         INTEGER,
    ingesta_modif        INTEGER
);

CREATE TABLE DWA_DIM_CLIENTE (
    cliente_sk        VARCHAR(36) PRIMARY KEY DEFAULT (lower(substr(printf('%012x', CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)), 1, 8) || '-' || substr(printf('%012x', CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)), 9, 4) || '-7' || substr(hex(randomblob(2)), 2, 3) || '-' || substr('89ab', 1 + abs(random()) % 4, 1) || substr(hex(randomblob(2)), 2, 3) || '-' || hex(randomblob(6)))),
    cliente_id        VARCHAR NOT NULL UNIQUE,
    empresa           VARCHAR,
    contacto          VARCHAR,
    cargo_contacto    VARCHAR,
    direccion         VARCHAR,
    ciudad            VARCHAR,
    region            VARCHAR,
    codigo_postal     VARCHAR,
    pais              VARCHAR,
    pais_sk           VARCHAR(36),
    telefono          VARCHAR,
    cantidad_pedidos  INTEGER,               -- enriquecimiento
    ventas_totales    DOUBLE,                -- enriquecimiento
    primera_compra    DATE,                  -- enriquecimiento
    ultima_compra     DATE,                  -- enriquecimiento
    recencia_dias     INTEGER,               -- enriquecimiento: RFM
    rfm_r             INTEGER,               -- enriquecimiento: RFM, quintil 1 a 5
    rfm_f             INTEGER,               -- enriquecimiento: RFM
    rfm_m             INTEGER,               -- enriquecimiento: RFM
    segmento_rfm      VARCHAR,               -- enriquecimiento: RFM
    activo            BOOLEAN DEFAULT true,
    ingesta_alta      INTEGER,
    ingesta_modif     INTEGER
);

-- Destino del envío: una fila por combinación distinta de destinatario y dirección. No
-- cambia: otra dirección es otro destino. Un pedido que cambia de destino cambia de destino_sk.
CREATE TABLE DWA_DIM_DESTINO (
    destino_sk           VARCHAR(36) PRIMARY KEY DEFAULT (lower(substr(printf('%012x', CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)), 1, 8) || '-' || substr(printf('%012x', CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)), 9, 4) || '-7' || substr(hex(randomblob(2)), 2, 3) || '-' || substr('89ab', 1 + abs(random()) % 4, 1) || substr(hex(randomblob(2)), 2, 3) || '-' || hex(randomblob(6)))),
    nombre_envio         VARCHAR,
    direccion_envio      VARCHAR,
    ciudad_envio         VARCHAR,
    region_envio         VARCHAR,
    codigo_postal_envio  VARCHAR,
    pais_envio           VARCHAR,
    pais_sk              VARCHAR(36),
    ingesta_alta         INTEGER,
    ingesta_modif        INTEGER
);

-- Hecho de pedidos: una fila por pedido, también los que todavía no tienen líneas
-- (11078 a 11080 en la Ingesta1, con cantidad_lineas = 0). pedido_id es la dimensión
-- degenerada y la clave.
CREATE TABLE DWA_FACT_PEDIDOS (
    pedido_sk           VARCHAR(36) PRIMARY KEY DEFAULT (lower(substr(printf('%012x', CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)), 1, 8) || '-' || substr(printf('%012x', CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)), 9, 4) || '-7' || substr(hex(randomblob(2)), 2, 3) || '-' || substr('89ab', 1 + abs(random()) % 4, 1) || substr(hex(randomblob(2)), 2, 3) || '-' || hex(randomblob(6)))),
    pedido_id           INTEGER NOT NULL UNIQUE,   -- dimensión degenerada (orderID)
    cliente_sk          VARCHAR(36),
    empleado_sk         VARCHAR(36),
    transportista_sk    VARCHAR(36),
    destino_sk          VARCHAR(36),
    pais_envio_sk       VARCHAR(36),
    fecha_pedido_sk     INTEGER,
    fecha_requerida_sk  INTEGER,
    fecha_envio_sk      INTEGER,
    flete               DECIMAL(10, 2),
    cantidad_lineas     INTEGER,             -- enriquecimiento
    unidades            INTEGER,             -- enriquecimiento
    importe_bruto       DOUBLE,              -- enriquecimiento
    importe_total       DOUBLE,              -- enriquecimiento
    dias_entrega        INTEGER,             -- enriquecimiento
    entrega_tardia      BOOLEAN,             -- enriquecimiento
    activo              BOOLEAN DEFAULT true,
    ingesta_alta        INTEGER,
    ingesta_modif       INTEGER
);

CREATE TABLE DWA_FACT_VENTAS (
    venta_sk          VARCHAR(36) PRIMARY KEY DEFAULT (lower(substr(printf('%012x', CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)), 1, 8) || '-' || substr(printf('%012x', CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)), 9, 4) || '-7' || substr(hex(randomblob(2)), 2, 3) || '-' || substr('89ab', 1 + abs(random()) % 4, 1) || substr(hex(randomblob(2)), 2, 3) || '-' || hex(randomblob(6)))),
    pedido_id         INTEGER NOT NULL,      -- dimensión degenerada
    producto_sk       VARCHAR(36) NOT NULL,
    cliente_sk        VARCHAR(36),
    empleado_sk       VARCHAR(36),
    transportista_sk  VARCHAR(36),
    destino_sk        VARCHAR(36),
    pais_envio_sk     VARCHAR(36),
    fecha_pedido_sk   INTEGER,
    fecha_envio_sk    INTEGER,
    precio_unitario   DECIMAL(10, 2),
    cantidad          INTEGER,
    descuento         DECIMAL(4, 2),
    importe_bruto     DOUBLE,                -- enriquecimiento
    importe_neto      DOUBLE,                -- enriquecimiento
    flete_asignado    DOUBLE,                -- enriquecimiento
    dias_entrega      INTEGER,               -- enriquecimiento
    entrega_tardia    BOOLEAN,               -- enriquecimiento
    ingesta_alta      INTEGER,
    ingesta_modif     INTEGER,
    UNIQUE (pedido_id, producto_sk)
);

-- Capa de Memoria: historia de cada campo modificado (identificador UUID v7, como las claves).
CREATE TABLE DWM_HISTORIA (
    historia_id     VARCHAR(36) PRIMARY KEY DEFAULT (lower(substr(printf('%012x', CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)), 1, 8) || '-' || substr(printf('%012x', CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)), 9, 4) || '-7' || substr(hex(randomblob(2)), 2, 3) || '-' || substr('89ab', 1 + abs(random()) % 4, 1) || substr(hex(randomblob(2)), 2, 3) || '-' || hex(randomblob(6)))),
    entidad         VARCHAR NOT NULL,
    clave           VARCHAR NOT NULL,
    campo           VARCHAR NOT NULL,
    valor_anterior  VARCHAR,
    valor_nuevo     VARCHAR,
    ingesta         INTEGER NOT NULL,
    fecha_cambio    TIMESTAMP DEFAULT current_timestamp
);

-- Capa de Memoria: versiones con vigencia (SCD tipo 2 fuera del DWA). Una fila por versión
-- de cada fila de dimensión; la fila completa va en JSON para que las columnas que se
-- agregan después (score, datos de world-data) no cambien la estructura. El DWA guarda
-- el valor vigente; esta tabla permite ver una dimensión como estaba en una ingesta.
CREATE TABLE DWM_VERSIONES (
    version_id      VARCHAR(36) PRIMARY KEY DEFAULT (lower(substr(printf('%012x', CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)), 1, 8) || '-' || substr(printf('%012x', CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)), 9, 4) || '-7' || substr(hex(randomblob(2)), 2, 3) || '-' || substr('89ab', 1 + abs(random()) % 4, 1) || substr(hex(randomblob(2)), 2, 3) || '-' || hex(randomblob(6)))),
    entidad         VARCHAR NOT NULL,
    clave           VARCHAR NOT NULL,
    version         INTEGER NOT NULL,
    motivo          VARCHAR NOT NULL,        -- ALTA | MODIFICACION | BAJA
    fila            TEXT NOT NULL,           -- JSON
    ingesta_desde   INTEGER NOT NULL,
    ingesta_hasta   INTEGER,                 -- NULL = vigente
    vigente_desde   TIMESTAMP NOT NULL,
    vigente_hasta   TIMESTAMP,
    vigente         BOOLEAN NOT NULL,
    UNIQUE (entidad, clave, version)
);

-- La dimensión como estaba al cierre de una ingesta N se lee así (ejemplo con N = 1):
--   SELECT clave, version, motivo, fila FROM DWM_VERSIONES
--   WHERE entidad = 'DWA_DIM_CLIENTE' AND ingesta_desde <= 1 AND (ingesta_hasta IS NULL OR ingesta_hasta > 1);

-- Cada fila de dimensión y cada pedido como (entidad, clave, fila JSON): base del versionado
-- de DWM_VERSIONES (2_5_memoria.sql). 3_4 y 3_5 la redefinen cuando agregan columnas.
DROP VIEW IF EXISTS V_FILAS_DIM;
CREATE VIEW V_FILAS_DIM AS
SELECT 'DWA_DIM_PAIS' AS entidad, d.pais AS clave, d.ingesta_alta, d.ingesta_modif, 1 AS activo,
       json_object(
        'pais_sk', d.pais_sk, 'pais', d.pais, 'ingesta_alta', d.ingesta_alta, 'ingesta_modif', d.ingesta_modif) AS fila
FROM DWA_DIM_PAIS d
UNION ALL SELECT 'DWA_DIM_TRANSPORTISTA' AS entidad, CAST(d.transportista_id AS VARCHAR) AS clave, d.ingesta_alta, d.ingesta_modif, d.activo AS activo,
       json_object(
        'transportista_sk', d.transportista_sk, 'transportista_id', d.transportista_id, 'nombre', d.nombre, 'telefono', d.telefono,
        'activo', d.activo, 'ingesta_alta', d.ingesta_alta, 'ingesta_modif', d.ingesta_modif) AS fila
FROM DWA_DIM_TRANSPORTISTA d
UNION ALL SELECT 'DWA_DIM_EMPLEADO' AS entidad, CAST(d.empleado_id AS VARCHAR) AS clave, d.ingesta_alta, d.ingesta_modif, d.activo AS activo,
       json_object(
        'empleado_sk', d.empleado_sk, 'empleado_id', d.empleado_id, 'apellido', d.apellido, 'nombre', d.nombre,
        'cargo', d.cargo, 'fecha_nacimiento', d.fecha_nacimiento, 'fecha_ingreso', d.fecha_ingreso, 'ciudad', d.ciudad,
        'pais', d.pais, 'jefe_id', d.jefe_id, 'jefe_nombre', d.jefe_nombre, 'antiguedad_anios', d.antiguedad_anios,
        'activo', d.activo, 'ingesta_alta', d.ingesta_alta, 'ingesta_modif', d.ingesta_modif) AS fila
FROM DWA_DIM_EMPLEADO d
UNION ALL SELECT 'DWA_DIM_PRODUCTO' AS entidad, CAST(d.producto_id AS VARCHAR) AS clave, d.ingesta_alta, d.ingesta_modif, d.activo AS activo,
       json_object(
        'producto_sk', d.producto_sk, 'producto_id', d.producto_id, 'nombre', d.nombre, 'categoria_id', d.categoria_id,
        'categoria', d.categoria, 'proveedor_id', d.proveedor_id, 'proveedor', d.proveedor, 'pais_proveedor', d.pais_proveedor,
        'cantidad_por_unidad', d.cantidad_por_unidad, 'precio_lista', d.precio_lista, 'discontinuado', d.discontinuado, 'ventas_netas', d.ventas_netas,
        'ranking_ventas', d.ranking_ventas, 'participacion_acum', d.participacion_acum, 'clase_abc', d.clase_abc, 'activo', d.activo,
        'ingesta_alta', d.ingesta_alta, 'ingesta_modif', d.ingesta_modif) AS fila
FROM DWA_DIM_PRODUCTO d
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS entidad, d.cliente_id AS clave, d.ingesta_alta, d.ingesta_modif, d.activo AS activo,
       json_object(
        'cliente_sk', d.cliente_sk, 'cliente_id', d.cliente_id, 'empresa', d.empresa, 'contacto', d.contacto,
        'cargo_contacto', d.cargo_contacto, 'direccion', d.direccion, 'ciudad', d.ciudad, 'region', d.region,
        'codigo_postal', d.codigo_postal, 'pais', d.pais, 'pais_sk', d.pais_sk, 'telefono', d.telefono,
        'cantidad_pedidos', d.cantidad_pedidos, 'ventas_totales', d.ventas_totales, 'primera_compra', d.primera_compra, 'ultima_compra', d.ultima_compra,
        'recencia_dias', d.recencia_dias, 'rfm_r', d.rfm_r, 'rfm_f', d.rfm_f, 'rfm_m', d.rfm_m,
        'segmento_rfm', d.segmento_rfm, 'activo', d.activo, 'ingesta_alta', d.ingesta_alta, 'ingesta_modif', d.ingesta_modif) AS fila
FROM DWA_DIM_CLIENTE d
UNION ALL SELECT 'DWA_DIM_DESTINO' AS entidad, CAST(d.destino_sk AS VARCHAR) AS clave, d.ingesta_alta, d.ingesta_modif, 1 AS activo,
       json_object(
        'destino_sk', d.destino_sk, 'nombre_envio', d.nombre_envio, 'direccion_envio', d.direccion_envio, 'ciudad_envio', d.ciudad_envio,
        'region_envio', d.region_envio, 'codigo_postal_envio', d.codigo_postal_envio, 'pais_envio', d.pais_envio, 'pais_sk', d.pais_sk,
        'ingesta_alta', d.ingesta_alta, 'ingesta_modif', d.ingesta_modif) AS fila
FROM DWA_DIM_DESTINO d
UNION ALL SELECT 'DWA_FACT_PEDIDOS' AS entidad, CAST(d.pedido_id AS VARCHAR) AS clave, d.ingesta_alta, d.ingesta_modif, d.activo AS activo,
       json_object(
        'pedido_id', d.pedido_id, 'cliente_sk', d.cliente_sk, 'empleado_sk', d.empleado_sk, 'transportista_sk', d.transportista_sk,
        'destino_sk', d.destino_sk, 'pais_envio_sk', d.pais_envio_sk, 'fecha_pedido_sk', d.fecha_pedido_sk, 'fecha_requerida_sk', d.fecha_requerida_sk,
        'fecha_envio_sk', d.fecha_envio_sk, 'flete', d.flete, 'cantidad_lineas', d.cantidad_lineas, 'unidades', d.unidades,
        'importe_bruto', d.importe_bruto, 'importe_total', d.importe_total, 'dias_entrega', d.dias_entrega, 'entrega_tardia', d.entrega_tardia,
        'activo', d.activo, 'ingesta_alta', d.ingesta_alta, 'ingesta_modif', d.ingesta_modif) AS fila
FROM DWA_FACT_PEDIDOS d;

-- Todas las columnas del DWA en formato largo (tabla, campo, valor): base del perfilado del
-- DWA (2_6_perfilar_dwa.sql). 3_4 y 3_5 la redefinen cuando agregan columnas.
DROP VIEW IF EXISTS V_DWA_LARGO;
CREATE VIEW V_DWA_LARGO AS
SELECT 'DWA_DIM_TIEMPO' AS tabla, 'fecha_sk' AS campo, fecha_sk AS valor FROM DWA_DIM_TIEMPO
UNION ALL SELECT 'DWA_DIM_TIEMPO' AS tabla, 'fecha' AS campo, fecha AS valor FROM DWA_DIM_TIEMPO
UNION ALL SELECT 'DWA_DIM_TIEMPO' AS tabla, 'anio' AS campo, anio AS valor FROM DWA_DIM_TIEMPO
UNION ALL SELECT 'DWA_DIM_TIEMPO' AS tabla, 'trimestre' AS campo, trimestre AS valor FROM DWA_DIM_TIEMPO
UNION ALL SELECT 'DWA_DIM_TIEMPO' AS tabla, 'mes' AS campo, mes AS valor FROM DWA_DIM_TIEMPO
UNION ALL SELECT 'DWA_DIM_TIEMPO' AS tabla, 'nombre_mes' AS campo, nombre_mes AS valor FROM DWA_DIM_TIEMPO
UNION ALL SELECT 'DWA_DIM_TIEMPO' AS tabla, 'dia' AS campo, dia AS valor FROM DWA_DIM_TIEMPO
UNION ALL SELECT 'DWA_DIM_TIEMPO' AS tabla, 'dia_semana' AS campo, dia_semana AS valor FROM DWA_DIM_TIEMPO
UNION ALL SELECT 'DWA_DIM_TIEMPO' AS tabla, 'nombre_dia' AS campo, nombre_dia AS valor FROM DWA_DIM_TIEMPO
UNION ALL SELECT 'DWA_DIM_TIEMPO' AS tabla, 'fin_de_semana' AS campo, fin_de_semana AS valor FROM DWA_DIM_TIEMPO
UNION ALL SELECT 'DWA_DIM_PAIS' AS tabla, 'pais_sk' AS campo, pais_sk AS valor FROM DWA_DIM_PAIS
UNION ALL SELECT 'DWA_DIM_PAIS' AS tabla, 'pais' AS campo, pais AS valor FROM DWA_DIM_PAIS
UNION ALL SELECT 'DWA_DIM_PAIS' AS tabla, 'ingesta_alta' AS campo, ingesta_alta AS valor FROM DWA_DIM_PAIS
UNION ALL SELECT 'DWA_DIM_PAIS' AS tabla, 'ingesta_modif' AS campo, ingesta_modif AS valor FROM DWA_DIM_PAIS
UNION ALL SELECT 'DWA_DIM_TRANSPORTISTA' AS tabla, 'transportista_sk' AS campo, transportista_sk AS valor FROM DWA_DIM_TRANSPORTISTA
UNION ALL SELECT 'DWA_DIM_TRANSPORTISTA' AS tabla, 'transportista_id' AS campo, transportista_id AS valor FROM DWA_DIM_TRANSPORTISTA
UNION ALL SELECT 'DWA_DIM_TRANSPORTISTA' AS tabla, 'nombre' AS campo, nombre AS valor FROM DWA_DIM_TRANSPORTISTA
UNION ALL SELECT 'DWA_DIM_TRANSPORTISTA' AS tabla, 'telefono' AS campo, telefono AS valor FROM DWA_DIM_TRANSPORTISTA
UNION ALL SELECT 'DWA_DIM_TRANSPORTISTA' AS tabla, 'activo' AS campo, activo AS valor FROM DWA_DIM_TRANSPORTISTA
UNION ALL SELECT 'DWA_DIM_TRANSPORTISTA' AS tabla, 'ingesta_alta' AS campo, ingesta_alta AS valor FROM DWA_DIM_TRANSPORTISTA
UNION ALL SELECT 'DWA_DIM_TRANSPORTISTA' AS tabla, 'ingesta_modif' AS campo, ingesta_modif AS valor FROM DWA_DIM_TRANSPORTISTA
UNION ALL SELECT 'DWA_DIM_EMPLEADO' AS tabla, 'empleado_sk' AS campo, empleado_sk AS valor FROM DWA_DIM_EMPLEADO
UNION ALL SELECT 'DWA_DIM_EMPLEADO' AS tabla, 'empleado_id' AS campo, empleado_id AS valor FROM DWA_DIM_EMPLEADO
UNION ALL SELECT 'DWA_DIM_EMPLEADO' AS tabla, 'apellido' AS campo, apellido AS valor FROM DWA_DIM_EMPLEADO
UNION ALL SELECT 'DWA_DIM_EMPLEADO' AS tabla, 'nombre' AS campo, nombre AS valor FROM DWA_DIM_EMPLEADO
UNION ALL SELECT 'DWA_DIM_EMPLEADO' AS tabla, 'cargo' AS campo, cargo AS valor FROM DWA_DIM_EMPLEADO
UNION ALL SELECT 'DWA_DIM_EMPLEADO' AS tabla, 'fecha_nacimiento' AS campo, fecha_nacimiento AS valor FROM DWA_DIM_EMPLEADO
UNION ALL SELECT 'DWA_DIM_EMPLEADO' AS tabla, 'fecha_ingreso' AS campo, fecha_ingreso AS valor FROM DWA_DIM_EMPLEADO
UNION ALL SELECT 'DWA_DIM_EMPLEADO' AS tabla, 'ciudad' AS campo, ciudad AS valor FROM DWA_DIM_EMPLEADO
UNION ALL SELECT 'DWA_DIM_EMPLEADO' AS tabla, 'pais' AS campo, pais AS valor FROM DWA_DIM_EMPLEADO
UNION ALL SELECT 'DWA_DIM_EMPLEADO' AS tabla, 'jefe_id' AS campo, jefe_id AS valor FROM DWA_DIM_EMPLEADO
UNION ALL SELECT 'DWA_DIM_EMPLEADO' AS tabla, 'jefe_nombre' AS campo, jefe_nombre AS valor FROM DWA_DIM_EMPLEADO
UNION ALL SELECT 'DWA_DIM_EMPLEADO' AS tabla, 'antiguedad_anios' AS campo, antiguedad_anios AS valor FROM DWA_DIM_EMPLEADO
UNION ALL SELECT 'DWA_DIM_EMPLEADO' AS tabla, 'activo' AS campo, activo AS valor FROM DWA_DIM_EMPLEADO
UNION ALL SELECT 'DWA_DIM_EMPLEADO' AS tabla, 'ingesta_alta' AS campo, ingesta_alta AS valor FROM DWA_DIM_EMPLEADO
UNION ALL SELECT 'DWA_DIM_EMPLEADO' AS tabla, 'ingesta_modif' AS campo, ingesta_modif AS valor FROM DWA_DIM_EMPLEADO
UNION ALL SELECT 'DWA_DIM_PRODUCTO' AS tabla, 'producto_sk' AS campo, producto_sk AS valor FROM DWA_DIM_PRODUCTO
UNION ALL SELECT 'DWA_DIM_PRODUCTO' AS tabla, 'producto_id' AS campo, producto_id AS valor FROM DWA_DIM_PRODUCTO
UNION ALL SELECT 'DWA_DIM_PRODUCTO' AS tabla, 'nombre' AS campo, nombre AS valor FROM DWA_DIM_PRODUCTO
UNION ALL SELECT 'DWA_DIM_PRODUCTO' AS tabla, 'categoria_id' AS campo, categoria_id AS valor FROM DWA_DIM_PRODUCTO
UNION ALL SELECT 'DWA_DIM_PRODUCTO' AS tabla, 'categoria' AS campo, categoria AS valor FROM DWA_DIM_PRODUCTO
UNION ALL SELECT 'DWA_DIM_PRODUCTO' AS tabla, 'proveedor_id' AS campo, proveedor_id AS valor FROM DWA_DIM_PRODUCTO
UNION ALL SELECT 'DWA_DIM_PRODUCTO' AS tabla, 'proveedor' AS campo, proveedor AS valor FROM DWA_DIM_PRODUCTO
UNION ALL SELECT 'DWA_DIM_PRODUCTO' AS tabla, 'pais_proveedor' AS campo, pais_proveedor AS valor FROM DWA_DIM_PRODUCTO
UNION ALL SELECT 'DWA_DIM_PRODUCTO' AS tabla, 'cantidad_por_unidad' AS campo, cantidad_por_unidad AS valor FROM DWA_DIM_PRODUCTO
UNION ALL SELECT 'DWA_DIM_PRODUCTO' AS tabla, 'precio_lista' AS campo, precio_lista AS valor FROM DWA_DIM_PRODUCTO
UNION ALL SELECT 'DWA_DIM_PRODUCTO' AS tabla, 'discontinuado' AS campo, discontinuado AS valor FROM DWA_DIM_PRODUCTO
UNION ALL SELECT 'DWA_DIM_PRODUCTO' AS tabla, 'ventas_netas' AS campo, ventas_netas AS valor FROM DWA_DIM_PRODUCTO
UNION ALL SELECT 'DWA_DIM_PRODUCTO' AS tabla, 'ranking_ventas' AS campo, ranking_ventas AS valor FROM DWA_DIM_PRODUCTO
UNION ALL SELECT 'DWA_DIM_PRODUCTO' AS tabla, 'participacion_acum' AS campo, participacion_acum AS valor FROM DWA_DIM_PRODUCTO
UNION ALL SELECT 'DWA_DIM_PRODUCTO' AS tabla, 'clase_abc' AS campo, clase_abc AS valor FROM DWA_DIM_PRODUCTO
UNION ALL SELECT 'DWA_DIM_PRODUCTO' AS tabla, 'activo' AS campo, activo AS valor FROM DWA_DIM_PRODUCTO
UNION ALL SELECT 'DWA_DIM_PRODUCTO' AS tabla, 'ingesta_alta' AS campo, ingesta_alta AS valor FROM DWA_DIM_PRODUCTO
UNION ALL SELECT 'DWA_DIM_PRODUCTO' AS tabla, 'ingesta_modif' AS campo, ingesta_modif AS valor FROM DWA_DIM_PRODUCTO
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'cliente_sk' AS campo, cliente_sk AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'cliente_id' AS campo, cliente_id AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'empresa' AS campo, empresa AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'contacto' AS campo, contacto AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'cargo_contacto' AS campo, cargo_contacto AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'direccion' AS campo, direccion AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'ciudad' AS campo, ciudad AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'region' AS campo, region AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'codigo_postal' AS campo, codigo_postal AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'pais' AS campo, pais AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'pais_sk' AS campo, pais_sk AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'telefono' AS campo, telefono AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'cantidad_pedidos' AS campo, cantidad_pedidos AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'ventas_totales' AS campo, ventas_totales AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'primera_compra' AS campo, primera_compra AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'ultima_compra' AS campo, ultima_compra AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'recencia_dias' AS campo, recencia_dias AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'rfm_r' AS campo, rfm_r AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'rfm_f' AS campo, rfm_f AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'rfm_m' AS campo, rfm_m AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'segmento_rfm' AS campo, segmento_rfm AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'activo' AS campo, activo AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'ingesta_alta' AS campo, ingesta_alta AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_CLIENTE' AS tabla, 'ingesta_modif' AS campo, ingesta_modif AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'DWA_DIM_DESTINO' AS tabla, 'destino_sk' AS campo, destino_sk AS valor FROM DWA_DIM_DESTINO
UNION ALL SELECT 'DWA_DIM_DESTINO' AS tabla, 'nombre_envio' AS campo, nombre_envio AS valor FROM DWA_DIM_DESTINO
UNION ALL SELECT 'DWA_DIM_DESTINO' AS tabla, 'direccion_envio' AS campo, direccion_envio AS valor FROM DWA_DIM_DESTINO
UNION ALL SELECT 'DWA_DIM_DESTINO' AS tabla, 'ciudad_envio' AS campo, ciudad_envio AS valor FROM DWA_DIM_DESTINO
UNION ALL SELECT 'DWA_DIM_DESTINO' AS tabla, 'region_envio' AS campo, region_envio AS valor FROM DWA_DIM_DESTINO
UNION ALL SELECT 'DWA_DIM_DESTINO' AS tabla, 'codigo_postal_envio' AS campo, codigo_postal_envio AS valor FROM DWA_DIM_DESTINO
UNION ALL SELECT 'DWA_DIM_DESTINO' AS tabla, 'pais_envio' AS campo, pais_envio AS valor FROM DWA_DIM_DESTINO
UNION ALL SELECT 'DWA_DIM_DESTINO' AS tabla, 'pais_sk' AS campo, pais_sk AS valor FROM DWA_DIM_DESTINO
UNION ALL SELECT 'DWA_DIM_DESTINO' AS tabla, 'ingesta_alta' AS campo, ingesta_alta AS valor FROM DWA_DIM_DESTINO
UNION ALL SELECT 'DWA_DIM_DESTINO' AS tabla, 'ingesta_modif' AS campo, ingesta_modif AS valor FROM DWA_DIM_DESTINO
UNION ALL SELECT 'DWA_FACT_PEDIDOS' AS tabla, 'pedido_id' AS campo, pedido_id AS valor FROM DWA_FACT_PEDIDOS
UNION ALL SELECT 'DWA_FACT_PEDIDOS' AS tabla, 'cliente_sk' AS campo, cliente_sk AS valor FROM DWA_FACT_PEDIDOS
UNION ALL SELECT 'DWA_FACT_PEDIDOS' AS tabla, 'empleado_sk' AS campo, empleado_sk AS valor FROM DWA_FACT_PEDIDOS
UNION ALL SELECT 'DWA_FACT_PEDIDOS' AS tabla, 'transportista_sk' AS campo, transportista_sk AS valor FROM DWA_FACT_PEDIDOS
UNION ALL SELECT 'DWA_FACT_PEDIDOS' AS tabla, 'destino_sk' AS campo, destino_sk AS valor FROM DWA_FACT_PEDIDOS
UNION ALL SELECT 'DWA_FACT_PEDIDOS' AS tabla, 'pais_envio_sk' AS campo, pais_envio_sk AS valor FROM DWA_FACT_PEDIDOS
UNION ALL SELECT 'DWA_FACT_PEDIDOS' AS tabla, 'fecha_pedido_sk' AS campo, fecha_pedido_sk AS valor FROM DWA_FACT_PEDIDOS
UNION ALL SELECT 'DWA_FACT_PEDIDOS' AS tabla, 'fecha_requerida_sk' AS campo, fecha_requerida_sk AS valor FROM DWA_FACT_PEDIDOS
UNION ALL SELECT 'DWA_FACT_PEDIDOS' AS tabla, 'fecha_envio_sk' AS campo, fecha_envio_sk AS valor FROM DWA_FACT_PEDIDOS
UNION ALL SELECT 'DWA_FACT_PEDIDOS' AS tabla, 'flete' AS campo, flete AS valor FROM DWA_FACT_PEDIDOS
UNION ALL SELECT 'DWA_FACT_PEDIDOS' AS tabla, 'cantidad_lineas' AS campo, cantidad_lineas AS valor FROM DWA_FACT_PEDIDOS
UNION ALL SELECT 'DWA_FACT_PEDIDOS' AS tabla, 'unidades' AS campo, unidades AS valor FROM DWA_FACT_PEDIDOS
UNION ALL SELECT 'DWA_FACT_PEDIDOS' AS tabla, 'importe_bruto' AS campo, importe_bruto AS valor FROM DWA_FACT_PEDIDOS
UNION ALL SELECT 'DWA_FACT_PEDIDOS' AS tabla, 'importe_total' AS campo, importe_total AS valor FROM DWA_FACT_PEDIDOS
UNION ALL SELECT 'DWA_FACT_PEDIDOS' AS tabla, 'dias_entrega' AS campo, dias_entrega AS valor FROM DWA_FACT_PEDIDOS
UNION ALL SELECT 'DWA_FACT_PEDIDOS' AS tabla, 'entrega_tardia' AS campo, entrega_tardia AS valor FROM DWA_FACT_PEDIDOS
UNION ALL SELECT 'DWA_FACT_PEDIDOS' AS tabla, 'activo' AS campo, activo AS valor FROM DWA_FACT_PEDIDOS
UNION ALL SELECT 'DWA_FACT_PEDIDOS' AS tabla, 'ingesta_alta' AS campo, ingesta_alta AS valor FROM DWA_FACT_PEDIDOS
UNION ALL SELECT 'DWA_FACT_PEDIDOS' AS tabla, 'ingesta_modif' AS campo, ingesta_modif AS valor FROM DWA_FACT_PEDIDOS
UNION ALL SELECT 'DWA_FACT_VENTAS' AS tabla, 'pedido_id' AS campo, pedido_id AS valor FROM DWA_FACT_VENTAS
UNION ALL SELECT 'DWA_FACT_VENTAS' AS tabla, 'producto_sk' AS campo, producto_sk AS valor FROM DWA_FACT_VENTAS
UNION ALL SELECT 'DWA_FACT_VENTAS' AS tabla, 'cliente_sk' AS campo, cliente_sk AS valor FROM DWA_FACT_VENTAS
UNION ALL SELECT 'DWA_FACT_VENTAS' AS tabla, 'empleado_sk' AS campo, empleado_sk AS valor FROM DWA_FACT_VENTAS
UNION ALL SELECT 'DWA_FACT_VENTAS' AS tabla, 'transportista_sk' AS campo, transportista_sk AS valor FROM DWA_FACT_VENTAS
UNION ALL SELECT 'DWA_FACT_VENTAS' AS tabla, 'destino_sk' AS campo, destino_sk AS valor FROM DWA_FACT_VENTAS
UNION ALL SELECT 'DWA_FACT_VENTAS' AS tabla, 'pais_envio_sk' AS campo, pais_envio_sk AS valor FROM DWA_FACT_VENTAS
UNION ALL SELECT 'DWA_FACT_VENTAS' AS tabla, 'fecha_pedido_sk' AS campo, fecha_pedido_sk AS valor FROM DWA_FACT_VENTAS
UNION ALL SELECT 'DWA_FACT_VENTAS' AS tabla, 'fecha_envio_sk' AS campo, fecha_envio_sk AS valor FROM DWA_FACT_VENTAS
UNION ALL SELECT 'DWA_FACT_VENTAS' AS tabla, 'precio_unitario' AS campo, precio_unitario AS valor FROM DWA_FACT_VENTAS
UNION ALL SELECT 'DWA_FACT_VENTAS' AS tabla, 'cantidad' AS campo, cantidad AS valor FROM DWA_FACT_VENTAS
UNION ALL SELECT 'DWA_FACT_VENTAS' AS tabla, 'descuento' AS campo, descuento AS valor FROM DWA_FACT_VENTAS
UNION ALL SELECT 'DWA_FACT_VENTAS' AS tabla, 'importe_bruto' AS campo, importe_bruto AS valor FROM DWA_FACT_VENTAS
UNION ALL SELECT 'DWA_FACT_VENTAS' AS tabla, 'importe_neto' AS campo, importe_neto AS valor FROM DWA_FACT_VENTAS
UNION ALL SELECT 'DWA_FACT_VENTAS' AS tabla, 'flete_asignado' AS campo, flete_asignado AS valor FROM DWA_FACT_VENTAS
UNION ALL SELECT 'DWA_FACT_VENTAS' AS tabla, 'dias_entrega' AS campo, dias_entrega AS valor FROM DWA_FACT_VENTAS
UNION ALL SELECT 'DWA_FACT_VENTAS' AS tabla, 'entrega_tardia' AS campo, entrega_tardia AS valor FROM DWA_FACT_VENTAS
UNION ALL SELECT 'DWA_FACT_VENTAS' AS tabla, 'ingesta_alta' AS campo, ingesta_alta AS valor FROM DWA_FACT_VENTAS
UNION ALL SELECT 'DWA_FACT_VENTAS' AS tabla, 'ingesta_modif' AS campo, ingesta_modif AS valor FROM DWA_FACT_VENTAS;

-- Datos que faltan en el DWA y ninguna fuente trae (los lee 4_3_incidencias.sql). Vacías hasta
-- la Ingesta2: 3_4 y 3_5 las redefinen cuando agregan los datos de world-data y el score.
CREATE VIEW V_PAIS_FALTANTE AS SELECT CAST(NULL AS VARCHAR) AS pais, CAST(NULL AS VARCHAR) AS campo WHERE 0;
CREATE VIEW V_SCORE_FALTANTE AS SELECT CAST(NULL AS VARCHAR) AS cliente_id WHERE 0;

-- Desde ahora las validaciones de una ingesta también buscan las referencias en el DWA.
DROP VIEW IF EXISTS V_CLAVES_DWA;
CREATE VIEW V_CLAVES_DWA AS
          SELECT 'customers' AS tabla, 'customerID' AS campo, cliente_id AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'employees', 'employeeID', CAST(empleado_id AS VARCHAR) FROM DWA_DIM_EMPLEADO
UNION ALL SELECT 'shippers', 'shipperid', CAST(transportista_id AS VARCHAR) FROM DWA_DIM_TRANSPORTISTA
UNION ALL SELECT 'orders', 'orderID', CAST(pedido_id AS VARCHAR) FROM DWA_FACT_PEDIDOS
UNION ALL SELECT 'products', 'productID', CAST(producto_id AS VARCHAR) FROM DWA_DIM_PRODUCTO
UNION ALL SELECT DISTINCT 'suppliers', 'supplierID', CAST(proveedor_id AS VARCHAR) FROM DWA_DIM_PRODUCTO
UNION ALL SELECT DISTINCT 'categories', 'categoryID', CAST(categoria_id AS VARCHAR) FROM DWA_DIM_PRODUCTO;

DROP VIEW IF EXISTS V_CLIENTES_REF;
CREATE VIEW V_CLIENTES_REF AS
SELECT customerID AS cliente_id, companyName AS empresa, address AS direccion, city AS ciudad FROM TXT_CUSTOMERS
UNION
SELECT cliente_id, empresa, direccion, ciudad FROM DWA_DIM_CLIENTE;

INSERT INTO MET_DESCRIPCIONES VALUES
-- tablas
('DWA_DIM_TIEMPO','*','DWA','Dimensión calendario 1996 a 1998; fecha_sk 0 = desconocida'),
('DWA_DIM_PAIS','*','DWA','Dimensión país con el nombre estándar del DWA'),
('DWA_DIM_TRANSPORTISTA','*','DWA','Dimensión transportista (shippers)'),
('DWA_DIM_EMPLEADO','*','DWA','Dimensión empleado (vendedor que tomó el pedido)'),
('DWA_DIM_PRODUCTO','*','DWA','Dimensión producto, con categoría y proveedor desnormalizados'),
('DWA_DIM_CLIENTE','*','DWA','Dimensión cliente'),
('DWM_HISTORIA','*','Memoria','Historia de cada campo modificado en el DWA: valor anterior, nuevo e ingesta'),
('DWM_VERSIONES','*','Memoria','Versiones de cada fila de dimensión con su vigencia (ingesta y momento desde/hasta)'),
('V_FILAS_DIM','*','Memoria','Cada fila de dimensión y cada pedido como (entidad, clave, fila JSON), base del versionado de DWM_VERSIONES'),
('V_DWA_LARGO','*','DWA','Todas las columnas del DWA en formato largo (tabla, campo, valor), base del perfilado del DWA'),
('V_PAIS_FALTANTE','*','DQM','Datos de world-data vacíos en los países del DWA (desde la Ingesta2)'),
('V_SCORE_FALTANTE','*','DQM','Clientes del DWA sin score (desde la Ingesta2)'),
-- campos comunes a varias tablas (tabla '*')
('*','ingesta_alta','DWA','Ingesta en la que entró la fila'),
('*','ingesta_modif','DWA','Última ingesta que modificó la fila'),
('*','activo','DWA','Baja lógica: false si la fila fue dada de baja'),
('*','pais_sk','DWA','Clave subrogada del país (DWA_DIM_PAIS)'),
-- DWA_DIM_TIEMPO
('DWA_DIM_TIEMPO','fecha_sk','DWA','Clave AAAAMMDD; 0 = desconocida'),
('DWA_DIM_TIEMPO','fecha','DWA','Fecha'),
('DWA_DIM_TIEMPO','anio','DWA','Año'),
('DWA_DIM_TIEMPO','trimestre','DWA','Trimestre (1 a 4)'),
('DWA_DIM_TIEMPO','mes','DWA','Mes (1 a 12)'),
('DWA_DIM_TIEMPO','nombre_mes','DWA','Nombre del mes'),
('DWA_DIM_TIEMPO','dia','DWA','Día del mes'),
('DWA_DIM_TIEMPO','dia_semana','DWA','Día de la semana, 1 = lunes'),
('DWA_DIM_TIEMPO','nombre_dia','DWA','Nombre del día'),
('DWA_DIM_TIEMPO','fin_de_semana','DWA','Sábado o domingo'),
-- DWA_DIM_PAIS
('DWA_DIM_PAIS','pais','DWA','Nombre estándar del país (MET_PAISES)'),
-- DWA_DIM_TRANSPORTISTA
('DWA_DIM_TRANSPORTISTA','transportista_sk','DWA','Clave subrogada (UUID v7)'),
('DWA_DIM_TRANSPORTISTA','transportista_id','DWA','Clave de negocio (shipperid)'),
('DWA_DIM_TRANSPORTISTA','nombre','DWA','Razón social'),
('DWA_DIM_TRANSPORTISTA','telefono','DWA','Teléfono'),
-- DWA_DIM_EMPLEADO
('DWA_DIM_EMPLEADO','empleado_sk','DWA','Clave subrogada (UUID v7)'),
('DWA_DIM_EMPLEADO','empleado_id','DWA','Clave de negocio (employeeID)'),
('DWA_DIM_EMPLEADO','apellido','DWA','Apellido'),
('DWA_DIM_EMPLEADO','nombre','DWA','Nombre'),
('DWA_DIM_EMPLEADO','cargo','DWA','Cargo'),
('DWA_DIM_EMPLEADO','fecha_nacimiento','DWA','Fecha de nacimiento'),
('DWA_DIM_EMPLEADO','fecha_ingreso','DWA','Fecha de ingreso a la empresa'),
('DWA_DIM_EMPLEADO','ciudad','DWA','Ciudad'),
('DWA_DIM_EMPLEADO','pais','DWA','País'),
('DWA_DIM_EMPLEADO','jefe_id','DWA','Empleado al que reporta'),
('DWA_DIM_EMPLEADO','jefe_nombre','Enriquecimiento','Nombre y apellido del jefe'),
('DWA_DIM_EMPLEADO','antiguedad_anios','Enriquecimiento','Años de antigüedad al 31/12/1998'),
-- DWA_DIM_PRODUCTO
('DWA_DIM_PRODUCTO','producto_sk','DWA','Clave subrogada (UUID v7)'),
('DWA_DIM_PRODUCTO','producto_id','DWA','Clave de negocio (productID)'),
('DWA_DIM_PRODUCTO','nombre','DWA','Nombre del producto'),
('DWA_DIM_PRODUCTO','categoria_id','DWA','Clave de la categoría'),
('DWA_DIM_PRODUCTO','categoria','DWA','Nombre de la categoría'),
('DWA_DIM_PRODUCTO','proveedor_id','DWA','Clave del proveedor'),
('DWA_DIM_PRODUCTO','proveedor','DWA','Razón social del proveedor'),
('DWA_DIM_PRODUCTO','pais_proveedor','DWA','País del proveedor'),
('DWA_DIM_PRODUCTO','cantidad_por_unidad','DWA','Presentación'),
('DWA_DIM_PRODUCTO','precio_lista','DWA','Precio de lista vigente (su historia está en DWM_HISTORIA)'),
('DWA_DIM_PRODUCTO','discontinuado','DWA','Producto discontinuado'),
-- DWA_DIM_CLIENTE
('DWA_DIM_CLIENTE','cliente_sk','DWA','Clave subrogada (UUID v7)'),
('DWA_DIM_CLIENTE','cliente_id','DWA','Clave de negocio (customerID)'),
('DWA_DIM_CLIENTE','empresa','DWA','Razón social'),
('DWA_DIM_CLIENTE','contacto','DWA','Nombre del contacto'),
('DWA_DIM_CLIENTE','cargo_contacto','DWA','Cargo del contacto'),
('DWA_DIM_CLIENTE','direccion','DWA','Dirección'),
('DWA_DIM_CLIENTE','ciudad','DWA','Ciudad'),
('DWA_DIM_CLIENTE','region','DWA','Región o estado (nulo estructural en muchos países)'),
('DWA_DIM_CLIENTE','codigo_postal','DWA','Código postal'),
('DWA_DIM_CLIENTE','pais','DWA','País estándar'),
('DWA_DIM_CLIENTE','telefono','DWA','Teléfono'),
('DWA_DIM_CLIENTE','cantidad_pedidos','Enriquecimiento','Pedidos con líneas del cliente'),
('DWA_DIM_CLIENTE','ventas_totales','Enriquecimiento','Suma de importe_neto del cliente'),
('DWA_DIM_CLIENTE','primera_compra','Enriquecimiento','Fecha del primer pedido'),
('DWA_DIM_CLIENTE','ultima_compra','Enriquecimiento','Fecha del último pedido'),
('DWA_DIM_DESTINO','*','DWA','Destino del envío: destinatario y dirección, una fila por combinación distinta'),
('DWA_FACT_PEDIDOS','*','DWA','Hecho de pedidos, una fila por pedido: flete y totales; pedido_id es dimensión degenerada'),
('DWA_FACT_VENTAS','*','DWA','Hecho de ventas, una fila por línea de pedido'),
-- DWA_DIM_DESTINO
('DWA_DIM_DESTINO','destino_sk','DWA','Clave subrogada (UUID v7)'),
('DWA_DIM_DESTINO','nombre_envio','DWA','Destinatario'),
('DWA_DIM_DESTINO','direccion_envio','DWA','Dirección de envío'),
('DWA_DIM_DESTINO','ciudad_envio','DWA','Ciudad de envío'),
('DWA_DIM_DESTINO','region_envio','DWA','Región de envío'),
('DWA_DIM_DESTINO','codigo_postal_envio','DWA','Código postal de envío'),
('DWA_DIM_DESTINO','pais_envio','DWA','País de envío'),
-- RFM y ABC
('DWA_DIM_CLIENTE','recencia_dias','Enriquecimiento','Días entre la última compra y la última fecha de pedido del DWA'),
('DWA_DIM_CLIENTE','rfm_r','Enriquecimiento','Quintil de recencia (5 = compró más recientemente)'),
('DWA_DIM_CLIENTE','rfm_f','Enriquecimiento','Quintil de frecuencia (5 = más pedidos)'),
('DWA_DIM_CLIENTE','rfm_m','Enriquecimiento','Quintil de monto (5 = más ventas)'),
('DWA_DIM_CLIENTE','segmento_rfm','Enriquecimiento','Campeón, Leal, Nuevo, En riesgo, Perdido, Ocasional o Sin compras'),
('DWA_DIM_PRODUCTO','ventas_netas','Enriquecimiento','Suma de importe_neto de pedidos activos'),
('DWA_DIM_PRODUCTO','ranking_ventas','Enriquecimiento','Puesto por ventas netas (1 = el que más vende)'),
('DWA_DIM_PRODUCTO','participacion_acum','Enriquecimiento','Participación acumulada en las ventas, de mayor a menor'),
('DWA_DIM_PRODUCTO','clase_abc','Enriquecimiento','A hasta el 80 % acumulado, B hasta el 95 %, C el resto'),
-- DWA_FACT_PEDIDOS
('DWA_FACT_PEDIDOS','pedido_sk','DWA','Clave subrogada del pedido (UUID v7)'),
('DWA_FACT_PEDIDOS','pedido_id','DWA','Número de pedido (dimensión degenerada; orderID)'),
('DWA_FACT_PEDIDOS','cliente_sk','DWA','Cliente (DWA_DIM_CLIENTE)'),
('DWA_FACT_PEDIDOS','empleado_sk','DWA','Vendedor (DWA_DIM_EMPLEADO)'),
('DWA_FACT_PEDIDOS','transportista_sk','DWA','Transportista (DWA_DIM_TRANSPORTISTA)'),
('DWA_FACT_PEDIDOS','destino_sk','DWA','Destino del envío (DWA_DIM_DESTINO)'),
('DWA_FACT_PEDIDOS','pais_envio_sk','DWA','País de envío (DWA_DIM_PAIS)'),
('DWA_FACT_PEDIDOS','fecha_pedido_sk','DWA','Fecha del pedido (DWA_DIM_TIEMPO); 0 = desconocida'),
('DWA_FACT_PEDIDOS','fecha_requerida_sk','DWA','Fecha requerida (DWA_DIM_TIEMPO); 0 = desconocida'),
('DWA_FACT_PEDIDOS','fecha_envio_sk','DWA','Fecha de envío (DWA_DIM_TIEMPO); 0 = no enviado'),
('DWA_FACT_PEDIDOS','flete','DWA','Costo del flete del pedido'),
('DWA_FACT_PEDIDOS','cantidad_lineas','Enriquecimiento','Cantidad de líneas del pedido'),
('DWA_FACT_PEDIDOS','unidades','Enriquecimiento','Unidades del pedido'),
('DWA_FACT_PEDIDOS','importe_bruto','Enriquecimiento','Suma de importe_bruto de las líneas'),
('DWA_FACT_PEDIDOS','importe_total','Enriquecimiento','Suma de importe_neto de las líneas'),
('DWA_FACT_PEDIDOS','dias_entrega','Enriquecimiento','Días entre pedido y envío'),
('DWA_FACT_PEDIDOS','entrega_tardia','Enriquecimiento','Enviado después de la fecha requerida'),
-- DWA_FACT_VENTAS
('DWA_FACT_VENTAS','venta_sk','DWA','Clave subrogada de la línea de venta (UUID v7)'),
('DWA_FACT_VENTAS','pedido_id','DWA','Número de pedido (dimensión degenerada)'),
('DWA_FACT_VENTAS','producto_sk','DWA','Producto (DWA_DIM_PRODUCTO)'),
('DWA_FACT_VENTAS','cliente_sk','DWA','Cliente (DWA_DIM_CLIENTE)'),
('DWA_FACT_VENTAS','empleado_sk','DWA','Vendedor (DWA_DIM_EMPLEADO)'),
('DWA_FACT_VENTAS','transportista_sk','DWA','Transportista (DWA_DIM_TRANSPORTISTA)'),
('DWA_FACT_VENTAS','destino_sk','DWA','Destino del envío (DWA_DIM_DESTINO)'),
('DWA_FACT_VENTAS','pais_envio_sk','DWA','País de envío (DWA_DIM_PAIS)'),
('DWA_FACT_VENTAS','fecha_pedido_sk','DWA','Fecha del pedido (DWA_DIM_TIEMPO)'),
('DWA_FACT_VENTAS','fecha_envio_sk','DWA','Fecha de envío (DWA_DIM_TIEMPO); 0 = no enviado'),
('DWA_FACT_VENTAS','precio_unitario','DWA','Precio unitario de la línea'),
('DWA_FACT_VENTAS','cantidad','DWA','Unidades'),
('DWA_FACT_VENTAS','descuento','DWA','Descuento (0 a 1)'),
('DWA_FACT_VENTAS','importe_bruto','Enriquecimiento','precio_unitario × cantidad'),
('DWA_FACT_VENTAS','importe_neto','Enriquecimiento','precio_unitario × cantidad × (1 − descuento)'),
('DWA_FACT_VENTAS','flete_asignado','Enriquecimiento','Flete del pedido prorrateado por importe bruto'),
('DWA_FACT_VENTAS','dias_entrega','Enriquecimiento','Días entre pedido y envío'),
('DWA_FACT_VENTAS','entrega_tardia','Enriquecimiento','Enviado después de la fecha requerida'),
-- DWM_HISTORIA
('DWM_HISTORIA','historia_id','Memoria','Identificador'),
('DWM_HISTORIA','entidad','Memoria','Tabla del DWA modificada'),
('DWM_HISTORIA','clave','Memoria','Clave de negocio de la fila'),
('DWM_HISTORIA','campo','Memoria','Campo modificado'),
('DWM_HISTORIA','valor_anterior','Memoria','Valor antes del cambio'),
('DWM_HISTORIA','valor_nuevo','Memoria','Valor después del cambio'),
('DWM_HISTORIA','ingesta','Memoria','Ingesta que produjo el cambio'),
('DWM_HISTORIA','fecha_cambio','Memoria','Momento del cambio'),
-- DWM_VERSIONES
('DWM_VERSIONES','version_id','Memoria','Identificador (UUID v7)'),
('DWM_VERSIONES','entidad','Memoria','Dimensión del DWA'),
('DWM_VERSIONES','clave','Memoria','Clave de negocio de la fila'),
('DWM_VERSIONES','version','Memoria','Número de versión de la fila, desde 1'),
('DWM_VERSIONES','motivo','Memoria','ALTA, MODIFICACION o BAJA'),
('DWM_VERSIONES','fila','Memoria','Fila completa de la dimensión en esa versión (JSON)'),
('DWM_VERSIONES','ingesta_desde','Memoria','Ingesta desde la que vale la versión'),
('DWM_VERSIONES','ingesta_hasta','Memoria','Ingesta que la reemplazó; NULL si está vigente'),
('DWM_VERSIONES','vigente_desde','Memoria','Inicio de la ingesta que creó la versión'),
('DWM_VERSIONES','vigente_hasta','Memoria','Inicio de la ingesta que la reemplazó'),
('DWM_VERSIONES','vigente','Memoria','Versión vigente');

-- Linaje de los campos del DWA (origen en las TMP_ o en el propio DWA). ingesta_alta,
-- ingesta_modif, activo y las claves subrogadas propias los completa 9_1_metadata.sql.
INSERT INTO MET_LINAJE (tabla, campo, origen_tabla, origen_campo, transformacion, script) VALUES
-- DWA_DIM_TIEMPO: calendario generado, sin origen
('DWA_DIM_TIEMPO','fecha_sk',NULL,NULL,'strftime(fecha, ''%Y%m%d''); 0 = desconocida','2_3_cargar_dwa.sql'),
('DWA_DIM_TIEMPO','fecha',NULL,NULL,'calendario 1996-01-01 a 1998-12-31','2_3_cargar_dwa.sql'),
('DWA_DIM_TIEMPO','anio','DWA_DIM_TIEMPO','fecha','year(fecha)','2_3_cargar_dwa.sql'),
('DWA_DIM_TIEMPO','trimestre','DWA_DIM_TIEMPO','fecha','quarter(fecha)','2_3_cargar_dwa.sql'),
('DWA_DIM_TIEMPO','mes','DWA_DIM_TIEMPO','fecha','month(fecha)','2_3_cargar_dwa.sql'),
('DWA_DIM_TIEMPO','nombre_mes','DWA_DIM_TIEMPO','fecha','nombre del mes en castellano','2_3_cargar_dwa.sql'),
('DWA_DIM_TIEMPO','dia','DWA_DIM_TIEMPO','fecha','day(fecha)','2_3_cargar_dwa.sql'),
('DWA_DIM_TIEMPO','dia_semana','DWA_DIM_TIEMPO','fecha','isodow(fecha)','2_3_cargar_dwa.sql'),
('DWA_DIM_TIEMPO','nombre_dia','DWA_DIM_TIEMPO','fecha','nombre del día en castellano','2_3_cargar_dwa.sql'),
('DWA_DIM_TIEMPO','fin_de_semana','DWA_DIM_TIEMPO','fecha','isodow(fecha) >= 6','2_3_cargar_dwa.sql'),
-- DWA_DIM_PAIS
('DWA_DIM_PAIS','pais','TMP_CUSTOMERS','country','pais_std (MET_PAISES); distintos de las cuatro fuentes','2_3_cargar_dwa.sql'),
('DWA_DIM_PAIS','pais','TMP_SUPPLIERS','country','pais_std (MET_PAISES)','2_3_cargar_dwa.sql'),
('DWA_DIM_PAIS','pais','TMP_EMPLOYEES','country','pais_std (MET_PAISES)','2_3_cargar_dwa.sql'),
('DWA_DIM_PAIS','pais','TMP_ORDERS','shipCountry','pais_std (MET_PAISES)','2_3_cargar_dwa.sql'),
-- DWA_DIM_TRANSPORTISTA
('DWA_DIM_TRANSPORTISTA','transportista_id','TMP_SHIPPERS','shipperid','directo','2_3_cargar_dwa.sql'),
('DWA_DIM_TRANSPORTISTA','nombre','TMP_SHIPPERS','companyname','directo','2_3_cargar_dwa.sql'),
('DWA_DIM_TRANSPORTISTA','telefono','TMP_SHIPPERS','phone','directo','2_3_cargar_dwa.sql'),
-- DWA_DIM_EMPLEADO
('DWA_DIM_EMPLEADO','empleado_id','TMP_EMPLOYEES','employeeID','directo','2_3_cargar_dwa.sql'),
('DWA_DIM_EMPLEADO','apellido','TMP_EMPLOYEES','lastName','directo','2_3_cargar_dwa.sql'),
('DWA_DIM_EMPLEADO','nombre','TMP_EMPLOYEES','firstName','directo','2_3_cargar_dwa.sql'),
('DWA_DIM_EMPLEADO','cargo','TMP_EMPLOYEES','title','directo','2_3_cargar_dwa.sql'),
('DWA_DIM_EMPLEADO','fecha_nacimiento','TMP_EMPLOYEES','birthDate','CAST a DATE','2_3_cargar_dwa.sql'),
('DWA_DIM_EMPLEADO','fecha_ingreso','TMP_EMPLOYEES','hireDate','CAST a DATE','2_3_cargar_dwa.sql'),
('DWA_DIM_EMPLEADO','ciudad','TMP_EMPLOYEES','city','directo','2_3_cargar_dwa.sql'),
('DWA_DIM_EMPLEADO','pais','TMP_EMPLOYEES','country','pais_std (MET_PAISES)','2_3_cargar_dwa.sql'),
('DWA_DIM_EMPLEADO','jefe_id','TMP_EMPLOYEES','reportsTo','directo','2_3_cargar_dwa.sql'),
('DWA_DIM_EMPLEADO','jefe_nombre','DWA_DIM_EMPLEADO','nombre','nombre || '' '' || apellido del empleado jefe_id','2_4_enriquecer.sql'),
('DWA_DIM_EMPLEADO','antiguedad_anios','DWA_DIM_EMPLEADO','fecha_ingreso','años entre fecha_ingreso y 1998-12-31','2_4_enriquecer.sql'),
-- DWA_DIM_PRODUCTO
('DWA_DIM_PRODUCTO','producto_id','TMP_PRODUCTS','productID','directo','2_3_cargar_dwa.sql'),
('DWA_DIM_PRODUCTO','nombre','TMP_PRODUCTS','productName','directo','2_3_cargar_dwa.sql'),
('DWA_DIM_PRODUCTO','categoria_id','TMP_PRODUCTS','categoryID','directo','2_3_cargar_dwa.sql'),
('DWA_DIM_PRODUCTO','categoria','TMP_CATEGORIES','categoryName','por categoryID (desnormalizado)','2_3_cargar_dwa.sql'),
('DWA_DIM_PRODUCTO','proveedor_id','TMP_PRODUCTS','supplierID','directo','2_3_cargar_dwa.sql'),
('DWA_DIM_PRODUCTO','proveedor','TMP_SUPPLIERS','companyName','por supplierID (desnormalizado)','2_3_cargar_dwa.sql'),
('DWA_DIM_PRODUCTO','pais_proveedor','TMP_SUPPLIERS','country','por supplierID; pais_std (MET_PAISES)','2_3_cargar_dwa.sql'),
('DWA_DIM_PRODUCTO','cantidad_por_unidad','TMP_PRODUCTS','quantityPerUnit','directo','2_3_cargar_dwa.sql'),
('DWA_DIM_PRODUCTO','precio_lista','TMP_PRODUCTS','unitPrice','directo','2_3_cargar_dwa.sql'),
('DWA_DIM_PRODUCTO','discontinuado','TMP_PRODUCTS','discontinued','directo','2_3_cargar_dwa.sql'),
-- DWA_DIM_CLIENTE
('DWA_DIM_CLIENTE','cliente_id','TMP_CUSTOMERS','customerID','directo','2_3_cargar_dwa.sql'),
('DWA_DIM_CLIENTE','empresa','TMP_CUSTOMERS','companyName','directo','2_3_cargar_dwa.sql'),
('DWA_DIM_CLIENTE','contacto','TMP_CUSTOMERS','contactName','directo','2_3_cargar_dwa.sql'),
('DWA_DIM_CLIENTE','cargo_contacto','TMP_CUSTOMERS','contactTitle','directo','2_3_cargar_dwa.sql'),
('DWA_DIM_CLIENTE','direccion','TMP_CUSTOMERS','address','directo','2_3_cargar_dwa.sql'),
('DWA_DIM_CLIENTE','ciudad','TMP_CUSTOMERS','city','directo','2_3_cargar_dwa.sql'),
('DWA_DIM_CLIENTE','region','TMP_CUSTOMERS','region','directo','2_3_cargar_dwa.sql'),
('DWA_DIM_CLIENTE','codigo_postal','TMP_CUSTOMERS','postalCode','directo (ya corregido CP_CERO en 1_4_corregir.sql)','2_3_cargar_dwa.sql'),
('DWA_DIM_CLIENTE','pais','TMP_CUSTOMERS','country','pais_std (MET_PAISES)','2_3_cargar_dwa.sql'),
('DWA_DIM_CLIENTE','pais_sk','DWA_DIM_PAIS','pais_sk','por pais','2_3_cargar_dwa.sql'),
('DWA_DIM_CLIENTE','telefono','TMP_CUSTOMERS','phone','directo','2_3_cargar_dwa.sql'),
('DWA_DIM_CLIENTE','cantidad_pedidos','DWA_FACT_PEDIDOS','pedido_id','count(DISTINCT) de pedidos activos del cliente','2_4_enriquecer.sql'),
('DWA_DIM_CLIENTE','ventas_totales','DWA_FACT_VENTAS','importe_neto','sum de pedidos activos del cliente','2_4_enriquecer.sql'),
('DWA_DIM_CLIENTE','primera_compra','DWA_DIM_TIEMPO','fecha','min de pedidos activos del cliente','2_4_enriquecer.sql'),
('DWA_DIM_CLIENTE','ultima_compra','DWA_DIM_TIEMPO','fecha','max de pedidos activos del cliente','2_4_enriquecer.sql'),
('DWA_DIM_DESTINO','nombre_envio','TMP_ORDERS','shipName','distintos por combinación de envío','2_3_cargar_dwa.sql'),
('DWA_DIM_DESTINO','direccion_envio','TMP_ORDERS','shipAddress','directo','2_3_cargar_dwa.sql'),
('DWA_DIM_DESTINO','ciudad_envio','TMP_ORDERS','shipCity','directo','2_3_cargar_dwa.sql'),
('DWA_DIM_DESTINO','region_envio','TMP_ORDERS','shipRegion','directo','2_3_cargar_dwa.sql'),
('DWA_DIM_DESTINO','codigo_postal_envio','TMP_ORDERS','shipPostalCode','directo (ya corregido CP_CERO)','2_3_cargar_dwa.sql'),
('DWA_DIM_DESTINO','pais_envio','TMP_ORDERS','shipCountry','pais_std (MET_PAISES)','2_3_cargar_dwa.sql'),
('DWA_DIM_DESTINO','pais_sk','DWA_DIM_PAIS','pais_sk','por pais_envio','2_3_cargar_dwa.sql'),
('DWA_DIM_CLIENTE','recencia_dias','DWA_DIM_CLIENTE','ultima_compra','max(fecha de pedido activo del DWA) − ultima_compra','2_4_enriquecer.sql'),
('DWA_DIM_CLIENTE','rfm_r','DWA_DIM_CLIENTE','recencia_dias','quintil por puesto (rank), menor recencia = 5','2_4_enriquecer.sql'),
('DWA_DIM_CLIENTE','rfm_f','DWA_DIM_CLIENTE','cantidad_pedidos','quintil por puesto (rank)','2_4_enriquecer.sql'),
('DWA_DIM_CLIENTE','rfm_m','DWA_DIM_CLIENTE','ventas_totales','quintil por puesto (rank)','2_4_enriquecer.sql'),
('DWA_DIM_CLIENTE','segmento_rfm','DWA_DIM_CLIENTE','rfm_r','reglas sobre rfm_r, rfm_f y rfm_m','2_4_enriquecer.sql'),
('DWA_DIM_PRODUCTO','ventas_netas','DWA_FACT_VENTAS','importe_neto','sum por producto, pedidos activos','2_4_enriquecer.sql'),
('DWA_DIM_PRODUCTO','ranking_ventas','DWA_DIM_PRODUCTO','ventas_netas','rank() de mayor a menor','2_4_enriquecer.sql'),
('DWA_DIM_PRODUCTO','participacion_acum','DWA_DIM_PRODUCTO','ventas_netas','suma acumulada / total','2_4_enriquecer.sql'),
('DWA_DIM_PRODUCTO','clase_abc','DWA_DIM_PRODUCTO','participacion_acum','A <= 80 %, B <= 95 %, C resto','2_4_enriquecer.sql'),
('DWA_FACT_PEDIDOS','pedido_id','TMP_ORDERS','orderID','directo (dimensión degenerada)','2_3_cargar_dwa.sql'),
('DWA_FACT_PEDIDOS','cliente_sk','DWA_DIM_CLIENTE','cliente_sk','por TMP_ORDERS.customerID (ya corregido CLIENTE_POR_ENVIO)','2_3_cargar_dwa.sql'),
('DWA_FACT_PEDIDOS','empleado_sk','DWA_DIM_EMPLEADO','empleado_sk','por TMP_ORDERS.employeeID','2_3_cargar_dwa.sql'),
('DWA_FACT_PEDIDOS','transportista_sk','DWA_DIM_TRANSPORTISTA','transportista_sk','por TMP_ORDERS.shipVia','2_3_cargar_dwa.sql'),
('DWA_FACT_PEDIDOS','destino_sk','DWA_DIM_DESTINO','destino_sk','por los seis campos de envío de TMP_ORDERS','2_3_cargar_dwa.sql'),
('DWA_FACT_PEDIDOS','pais_envio_sk','DWA_DIM_DESTINO','pais_sk','por destino_sk','2_3_cargar_dwa.sql'),
('DWA_FACT_PEDIDOS','fecha_pedido_sk','TMP_ORDERS','orderDate','fecha_sk(); centinela 1900-00-00 → 0 (desconocida)','2_3_cargar_dwa.sql'),
('DWA_FACT_PEDIDOS','fecha_requerida_sk','TMP_ORDERS','requiredDate','fecha_sk(); 0 = desconocida','2_3_cargar_dwa.sql'),
('DWA_FACT_PEDIDOS','fecha_envio_sk','TMP_ORDERS','shippedDate','fecha_sk(); 0 = no enviado','2_3_cargar_dwa.sql'),
('DWA_FACT_PEDIDOS','flete','TMP_ORDERS','freight','directo','2_3_cargar_dwa.sql'),
('DWA_FACT_PEDIDOS','cantidad_lineas','DWA_FACT_VENTAS','producto_sk','count por pedido','2_4_enriquecer.sql'),
('DWA_FACT_PEDIDOS','unidades','DWA_FACT_VENTAS','cantidad','sum por pedido','2_4_enriquecer.sql'),
('DWA_FACT_PEDIDOS','importe_bruto','DWA_FACT_VENTAS','importe_bruto','sum por pedido','2_4_enriquecer.sql'),
('DWA_FACT_PEDIDOS','importe_total','DWA_FACT_VENTAS','importe_neto','sum por pedido','2_4_enriquecer.sql'),
('DWA_FACT_PEDIDOS','dias_entrega','DWA_DIM_TIEMPO','fecha','fecha de envío − fecha de pedido en días','2_4_enriquecer.sql'),
('DWA_FACT_PEDIDOS','entrega_tardia','DWA_DIM_TIEMPO','fecha','fecha de envío > fecha requerida','2_4_enriquecer.sql'),
('DWA_FACT_VENTAS','pedido_id','TMP_ORDER_DETAILS','orderID','directo (dimensión degenerada)','2_3_cargar_dwa.sql'),
('DWA_FACT_VENTAS','producto_sk','DWA_DIM_PRODUCTO','producto_sk','por TMP_ORDER_DETAILS.productID','2_3_cargar_dwa.sql'),
('DWA_FACT_VENTAS','cliente_sk','DWA_FACT_PEDIDOS','cliente_sk','copiado del pedido','2_3_cargar_dwa.sql'),
('DWA_FACT_VENTAS','empleado_sk','DWA_FACT_PEDIDOS','empleado_sk','copiado del pedido','2_3_cargar_dwa.sql'),
('DWA_FACT_VENTAS','transportista_sk','DWA_FACT_PEDIDOS','transportista_sk','copiado del pedido','2_3_cargar_dwa.sql'),
('DWA_FACT_VENTAS','destino_sk','DWA_FACT_PEDIDOS','destino_sk','copiado del pedido','2_3_cargar_dwa.sql'),
('DWA_FACT_VENTAS','pais_envio_sk','DWA_FACT_PEDIDOS','pais_envio_sk','copiado del pedido','2_3_cargar_dwa.sql'),
('DWA_FACT_VENTAS','fecha_pedido_sk','DWA_FACT_PEDIDOS','fecha_pedido_sk','copiado del pedido','2_3_cargar_dwa.sql'),
('DWA_FACT_VENTAS','fecha_envio_sk','DWA_FACT_PEDIDOS','fecha_envio_sk','copiado del pedido','2_3_cargar_dwa.sql'),
('DWA_FACT_VENTAS','precio_unitario','TMP_ORDER_DETAILS','unitPrice','directo','2_3_cargar_dwa.sql'),
('DWA_FACT_VENTAS','cantidad','TMP_ORDER_DETAILS','quantity','directo','2_3_cargar_dwa.sql'),
('DWA_FACT_VENTAS','descuento','TMP_ORDER_DETAILS','discount','directo','2_3_cargar_dwa.sql'),
('DWA_FACT_VENTAS','importe_bruto','DWA_FACT_VENTAS','precio_unitario','precio_unitario × cantidad','2_4_enriquecer.sql'),
('DWA_FACT_VENTAS','importe_neto','DWA_FACT_VENTAS','precio_unitario','precio_unitario × cantidad × (1 − descuento)','2_4_enriquecer.sql'),
('DWA_FACT_VENTAS','flete_asignado','DWA_FACT_PEDIDOS','flete','flete × importe_bruto de la línea / importe_bruto del pedido','2_4_enriquecer.sql'),
('DWA_FACT_VENTAS','dias_entrega','DWA_FACT_PEDIDOS','dias_entrega','copiado del pedido','2_4_enriquecer.sql'),
('DWA_FACT_VENTAS','entrega_tardia','DWA_FACT_PEDIDOS','entrega_tardia','copiado del pedido','2_4_enriquecer.sql');

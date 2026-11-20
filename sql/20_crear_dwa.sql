-- Etapa: 2 · Ingeniería (pasos 6 y 7)
-- Descripción: Crea el modelo dimensional del DWA (estrella de ventas por línea de pedido), la capa de Memoria y las vistas de claves del DWA; documenta todo en Metadata.

-- Grano del hecho: una línea de pedido (pedido × producto). LEDGER D3.
-- Claves subrogadas (_sk) UUID v7 en las dimensiones (ordenables por momento de alta);
-- la clave de negocio (_id) se conserva. DWA_DIM_TIEMPO usa clave inteligente AAAAMMDD. D5.
-- ingesta_alta / ingesta_modif: en qué ingesta entró o cambió por última vez la fila.
-- activo: baja lógica (Ingesta2 no trae bajas, D14).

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
    pais_sk        UUID DEFAULT uuidv7() PRIMARY KEY,
    pais           VARCHAR NOT NULL UNIQUE,
    ingesta_alta   INTEGER,
    ingesta_modif  INTEGER
);

CREATE TABLE DWA_DIM_TRANSPORTISTA (
    transportista_sk  UUID DEFAULT uuidv7() PRIMARY KEY,
    transportista_id  INTEGER NOT NULL UNIQUE,
    nombre            VARCHAR,
    telefono          VARCHAR,
    activo            BOOLEAN DEFAULT true,
    ingesta_alta      INTEGER,
    ingesta_modif     INTEGER
);

CREATE TABLE DWA_DIM_EMPLEADO (
    empleado_sk       UUID DEFAULT uuidv7() PRIMARY KEY,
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
    producto_sk          UUID DEFAULT uuidv7() PRIMARY KEY,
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
    activo               BOOLEAN DEFAULT true,
    ingesta_alta         INTEGER,
    ingesta_modif        INTEGER
);

CREATE TABLE DWA_DIM_CLIENTE (
    cliente_sk        UUID DEFAULT uuidv7() PRIMARY KEY,
    cliente_id        VARCHAR NOT NULL UNIQUE,
    empresa           VARCHAR,
    contacto          VARCHAR,
    cargo_contacto    VARCHAR,
    direccion         VARCHAR,
    ciudad            VARCHAR,
    region            VARCHAR,
    codigo_postal     VARCHAR,
    pais              VARCHAR,
    pais_sk           UUID,
    telefono          VARCHAR,
    cantidad_pedidos  INTEGER,               -- enriquecimiento
    ventas_totales    DOUBLE,                -- enriquecimiento
    primera_compra    DATE,                  -- enriquecimiento
    ultima_compra     DATE,                  -- enriquecimiento
    activo            BOOLEAN DEFAULT true,
    ingesta_alta      INTEGER,
    ingesta_modif     INTEGER
);

-- Cabecera del pedido como dimensión: guarda los pedidos aunque todavía no tengan
-- líneas (11078 a 11080 en la Ingesta1, LEDGER D9) y el flete, que es por pedido.
CREATE TABLE DWA_DIM_PEDIDO (
    pedido_sk            UUID DEFAULT uuidv7() PRIMARY KEY,
    pedido_id            INTEGER NOT NULL UNIQUE,
    cliente_id           VARCHAR,
    empleado_id          INTEGER,
    transportista_id     INTEGER,
    fecha_pedido         DATE,
    fecha_requerida      DATE,
    fecha_envio          DATE,
    flete                DECIMAL(10, 2),
    nombre_envio         VARCHAR,
    direccion_envio      VARCHAR,
    ciudad_envio         VARCHAR,
    region_envio         VARCHAR,
    codigo_postal_envio  VARCHAR,
    pais_envio           VARCHAR,
    pais_envio_sk        UUID,
    importe_total        DOUBLE,             -- enriquecimiento
    cantidad_lineas      INTEGER,            -- enriquecimiento
    dias_entrega         INTEGER,            -- enriquecimiento
    entrega_tardia       BOOLEAN,            -- enriquecimiento
    activo               BOOLEAN DEFAULT true,
    ingesta_alta         INTEGER,
    ingesta_modif        INTEGER
);

CREATE TABLE DWA_FACT_VENTAS (
    pedido_sk         UUID NOT NULL,
    producto_sk       UUID NOT NULL,
    cliente_sk        UUID,
    empleado_sk       UUID,
    transportista_sk  UUID,
    pais_envio_sk     UUID,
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
    PRIMARY KEY (pedido_sk, producto_sk)
);

-- Capa de Memoria: historia de cada campo modificado (D6).
CREATE TABLE DWM_HISTORIA (
    historia_id     UUID DEFAULT uuidv7() PRIMARY KEY,
    entidad         VARCHAR NOT NULL,
    clave           VARCHAR NOT NULL,
    campo           VARCHAR NOT NULL,
    valor_anterior  VARCHAR,
    valor_nuevo     VARCHAR,
    ingesta         INTEGER NOT NULL,
    fecha_cambio    TIMESTAMP DEFAULT current_timestamp
);

-- Desde ahora las validaciones de una ingesta también buscan las referencias en el DWA.
CREATE OR REPLACE VIEW V_CLAVES_DWA AS
          SELECT 'customers' AS tabla, 'customerID' AS campo, cliente_id AS valor FROM DWA_DIM_CLIENTE
UNION ALL SELECT 'employees', 'employeeID', CAST(empleado_id AS VARCHAR) FROM DWA_DIM_EMPLEADO
UNION ALL SELECT 'shippers', 'shipperid', CAST(transportista_id AS VARCHAR) FROM DWA_DIM_TRANSPORTISTA
UNION ALL SELECT 'orders', 'orderID', CAST(pedido_id AS VARCHAR) FROM DWA_DIM_PEDIDO
UNION ALL SELECT 'products', 'productID', CAST(producto_id AS VARCHAR) FROM DWA_DIM_PRODUCTO
UNION ALL SELECT DISTINCT 'suppliers', 'supplierID', CAST(proveedor_id AS VARCHAR) FROM DWA_DIM_PRODUCTO
UNION ALL SELECT DISTINCT 'categories', 'categoryID', CAST(categoria_id AS VARCHAR) FROM DWA_DIM_PRODUCTO;

CREATE OR REPLACE VIEW V_CLIENTES_REF AS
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
('DWA_DIM_PEDIDO','*','DWA','Cabecera del pedido: cliente, vendedor, fechas, flete y envío'),
('DWA_FACT_VENTAS','*','DWA','Hecho de ventas, una fila por línea de pedido'),
('DWM_HISTORIA','*','Memoria','Historia de cada campo modificado en el DWA: valor anterior, nuevo e ingesta'),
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
-- DWA_DIM_PEDIDO
('DWA_DIM_PEDIDO','pedido_sk','DWA','Clave subrogada (UUID v7)'),
('DWA_DIM_PEDIDO','pedido_id','DWA','Clave de negocio (orderID)'),
('DWA_DIM_PEDIDO','cliente_id','DWA','Cliente del pedido'),
('DWA_DIM_PEDIDO','empleado_id','DWA','Vendedor'),
('DWA_DIM_PEDIDO','transportista_id','DWA','Transportista'),
('DWA_DIM_PEDIDO','fecha_pedido','DWA','Fecha del pedido (NULL = desconocida)'),
('DWA_DIM_PEDIDO','fecha_requerida','DWA','Fecha comprometida de entrega'),
('DWA_DIM_PEDIDO','fecha_envio','DWA','Fecha de envío (NULL = no enviado)'),
('DWA_DIM_PEDIDO','flete','DWA','Costo del flete del pedido'),
('DWA_DIM_PEDIDO','nombre_envio','DWA','Destinatario'),
('DWA_DIM_PEDIDO','direccion_envio','DWA','Dirección de envío'),
('DWA_DIM_PEDIDO','ciudad_envio','DWA','Ciudad de envío'),
('DWA_DIM_PEDIDO','region_envio','DWA','Región de envío'),
('DWA_DIM_PEDIDO','codigo_postal_envio','DWA','Código postal de envío'),
('DWA_DIM_PEDIDO','pais_envio','DWA','País de envío'),
('DWA_DIM_PEDIDO','pais_envio_sk','DWA','Clave subrogada del país de envío'),
('DWA_DIM_PEDIDO','importe_total','Enriquecimiento','Suma de importe_neto de las líneas'),
('DWA_DIM_PEDIDO','cantidad_lineas','Enriquecimiento','Cantidad de líneas'),
('DWA_DIM_PEDIDO','dias_entrega','Enriquecimiento','Días entre pedido y envío'),
('DWA_DIM_PEDIDO','entrega_tardia','Enriquecimiento','Enviado después de la fecha requerida'),
-- DWA_FACT_VENTAS
('DWA_FACT_VENTAS','pedido_sk','DWA','Pedido (DWA_DIM_PEDIDO)'),
('DWA_FACT_VENTAS','producto_sk','DWA','Producto (DWA_DIM_PRODUCTO)'),
('DWA_FACT_VENTAS','cliente_sk','DWA','Cliente (DWA_DIM_CLIENTE)'),
('DWA_FACT_VENTAS','empleado_sk','DWA','Vendedor (DWA_DIM_EMPLEADO)'),
('DWA_FACT_VENTAS','transportista_sk','DWA','Transportista (DWA_DIM_TRANSPORTISTA)'),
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
('DWM_HISTORIA','fecha_cambio','Memoria','Momento del cambio');

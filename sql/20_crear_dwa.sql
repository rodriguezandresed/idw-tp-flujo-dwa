-- Etapa: 2 · Ingeniería (pasos 6 y 7)
-- Descripción: Crea el modelo dimensional del DWA (constelación de dos hechos, línea de pedido y pedido, con dimensiones compartidas), la capa de Memoria (historia por campo y versiones con vigencia) y las vistas de claves del DWA; documenta todo y su linaje en Metadata.

-- Dos hechos con las mismas dimensiones (constelación):
--   DWA_FACT_VENTAS   grano línea de pedido (pedido × producto)
--   DWA_FACT_PEDIDOS  grano pedido: flete y totales, que son del pedido y no de la línea
-- DWA_DIM_CLIENTE apunta a DWA_DIM_PAIS (pais_sk): en ese tramo el modelo es copo de nieve.
-- Claves subrogadas (_sk) UUID v7 en las dimensiones (ordenables por momento de alta);
-- la clave de negocio (_id) se conserva. DWA_DIM_TIEMPO usa clave inteligente AAAAMMDD.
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

-- Cabecera del pedido como dimensión: solo atributos descriptivos (fechas, envío y las
-- claves de negocio con que se derivan las _sk de los hechos). Las medidas del pedido
-- están en DWA_FACT_PEDIDOS.
CREATE TABLE DWA_DIM_PEDIDO (
    pedido_sk            UUID DEFAULT uuidv7() PRIMARY KEY,
    pedido_id            INTEGER NOT NULL UNIQUE,
    cliente_id           VARCHAR,
    empleado_id          INTEGER,
    transportista_id     INTEGER,
    fecha_pedido         DATE,
    fecha_requerida      DATE,
    fecha_envio          DATE,
    nombre_envio         VARCHAR,
    direccion_envio      VARCHAR,
    ciudad_envio         VARCHAR,
    region_envio         VARCHAR,
    codigo_postal_envio  VARCHAR,
    pais_envio           VARCHAR,
    pais_envio_sk        UUID,
    activo               BOOLEAN DEFAULT true,
    ingesta_alta         INTEGER,
    ingesta_modif        INTEGER
);

-- Hecho de pedidos: una fila por pedido, también los que todavía no tienen líneas
-- (11078 a 11080 en la Ingesta1, con cantidad_lineas = 0).
CREATE TABLE DWA_FACT_PEDIDOS (
    pedido_sk           UUID PRIMARY KEY,
    cliente_sk          UUID,
    empleado_sk         UUID,
    transportista_sk    UUID,
    pais_envio_sk       UUID,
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
    ingesta_alta        INTEGER,
    ingesta_modif       INTEGER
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

-- Capa de Memoria: historia de cada campo modificado.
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

-- Capa de Memoria: versiones con vigencia (SCD tipo 2 fuera del DWA). Una fila por versión
-- de cada fila de dimensión; la fila completa va en JSON para que las columnas que se
-- agregan después (score, datos de world-data) no cambien la estructura. El DWA guarda
-- el valor vigente; esta tabla permite ver una dimensión como estaba en una ingesta.
CREATE TABLE DWM_VERSIONES (
    version_id      UUID DEFAULT uuidv7() PRIMARY KEY,
    entidad         VARCHAR NOT NULL,
    clave           VARCHAR NOT NULL,
    version         INTEGER NOT NULL,
    motivo          VARCHAR NOT NULL,        -- ALTA | MODIFICACION | BAJA
    fila            JSON NOT NULL,
    ingesta_desde   INTEGER NOT NULL,
    ingesta_hasta   INTEGER,                 -- NULL = vigente
    vigente_desde   TIMESTAMP NOT NULL,
    vigente_hasta   TIMESTAMP,
    vigente         BOOLEAN NOT NULL,
    UNIQUE (entidad, clave, version)
);

-- La dimensión como estaba al cierre de una ingesta.
CREATE OR REPLACE MACRO dwm_al(ent, ing) AS TABLE
SELECT clave, version, motivo, fila FROM DWM_VERSIONES
WHERE entidad = ent AND ingesta_desde <= ing AND (ingesta_hasta IS NULL OR ingesta_hasta > ing);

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
('DWA_DIM_PEDIDO','*','DWA','Cabecera del pedido: cliente, vendedor, fechas y envío (sin medidas)'),
('DWA_FACT_PEDIDOS','*','DWA','Hecho de pedidos, una fila por pedido: flete y totales del pedido'),
('DWA_FACT_VENTAS','*','DWA','Hecho de ventas, una fila por línea de pedido'),
('DWM_HISTORIA','*','Memoria','Historia de cada campo modificado en el DWA: valor anterior, nuevo e ingesta'),
('DWM_VERSIONES','*','Memoria','Versiones de cada fila de dimensión con su vigencia (ingesta y momento desde/hasta)'),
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
('DWA_DIM_PEDIDO','nombre_envio','DWA','Destinatario'),
('DWA_DIM_PEDIDO','direccion_envio','DWA','Dirección de envío'),
('DWA_DIM_PEDIDO','ciudad_envio','DWA','Ciudad de envío'),
('DWA_DIM_PEDIDO','region_envio','DWA','Región de envío'),
('DWA_DIM_PEDIDO','codigo_postal_envio','DWA','Código postal de envío'),
('DWA_DIM_PEDIDO','pais_envio','DWA','País de envío'),
('DWA_DIM_PEDIDO','pais_envio_sk','DWA','Clave subrogada del país de envío'),
-- DWA_FACT_PEDIDOS
('DWA_FACT_PEDIDOS','pedido_sk','DWA','Pedido (DWA_DIM_PEDIDO)'),
('DWA_FACT_PEDIDOS','cliente_sk','DWA','Cliente (DWA_DIM_CLIENTE)'),
('DWA_FACT_PEDIDOS','empleado_sk','DWA','Vendedor (DWA_DIM_EMPLEADO)'),
('DWA_FACT_PEDIDOS','transportista_sk','DWA','Transportista (DWA_DIM_TRANSPORTISTA)'),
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
-- ingesta_modif, activo y las claves subrogadas propias los completa 90_metadata.sql.
INSERT INTO MET_LINAJE VALUES
-- DWA_DIM_TIEMPO: calendario generado, sin origen
('DWA_DIM_TIEMPO','fecha_sk',NULL,NULL,'strftime(fecha, ''%Y%m%d''); 0 = desconocida','22_cargar_dwa.sql'),
('DWA_DIM_TIEMPO','fecha',NULL,NULL,'calendario 1996-01-01 a 1998-12-31','22_cargar_dwa.sql'),
('DWA_DIM_TIEMPO','anio','DWA_DIM_TIEMPO','fecha','year(fecha)','22_cargar_dwa.sql'),
('DWA_DIM_TIEMPO','trimestre','DWA_DIM_TIEMPO','fecha','quarter(fecha)','22_cargar_dwa.sql'),
('DWA_DIM_TIEMPO','mes','DWA_DIM_TIEMPO','fecha','month(fecha)','22_cargar_dwa.sql'),
('DWA_DIM_TIEMPO','nombre_mes','DWA_DIM_TIEMPO','fecha','nombre del mes en castellano','22_cargar_dwa.sql'),
('DWA_DIM_TIEMPO','dia','DWA_DIM_TIEMPO','fecha','day(fecha)','22_cargar_dwa.sql'),
('DWA_DIM_TIEMPO','dia_semana','DWA_DIM_TIEMPO','fecha','isodow(fecha)','22_cargar_dwa.sql'),
('DWA_DIM_TIEMPO','nombre_dia','DWA_DIM_TIEMPO','fecha','nombre del día en castellano','22_cargar_dwa.sql'),
('DWA_DIM_TIEMPO','fin_de_semana','DWA_DIM_TIEMPO','fecha','isodow(fecha) >= 6','22_cargar_dwa.sql'),
-- DWA_DIM_PAIS
('DWA_DIM_PAIS','pais','TMP_CUSTOMERS','country','pais_std (MET_PAISES); distintos de las cuatro fuentes','22_cargar_dwa.sql'),
('DWA_DIM_PAIS','pais','TMP_SUPPLIERS','country','pais_std (MET_PAISES)','22_cargar_dwa.sql'),
('DWA_DIM_PAIS','pais','TMP_EMPLOYEES','country','pais_std (MET_PAISES)','22_cargar_dwa.sql'),
('DWA_DIM_PAIS','pais','TMP_ORDERS','shipCountry','pais_std (MET_PAISES)','22_cargar_dwa.sql'),
-- DWA_DIM_TRANSPORTISTA
('DWA_DIM_TRANSPORTISTA','transportista_id','TMP_SHIPPERS','shipperid','directo','22_cargar_dwa.sql'),
('DWA_DIM_TRANSPORTISTA','nombre','TMP_SHIPPERS','companyname','directo','22_cargar_dwa.sql'),
('DWA_DIM_TRANSPORTISTA','telefono','TMP_SHIPPERS','phone','directo','22_cargar_dwa.sql'),
-- DWA_DIM_EMPLEADO
('DWA_DIM_EMPLEADO','empleado_id','TMP_EMPLOYEES','employeeID','directo','22_cargar_dwa.sql'),
('DWA_DIM_EMPLEADO','apellido','TMP_EMPLOYEES','lastName','directo','22_cargar_dwa.sql'),
('DWA_DIM_EMPLEADO','nombre','TMP_EMPLOYEES','firstName','directo','22_cargar_dwa.sql'),
('DWA_DIM_EMPLEADO','cargo','TMP_EMPLOYEES','title','directo','22_cargar_dwa.sql'),
('DWA_DIM_EMPLEADO','fecha_nacimiento','TMP_EMPLOYEES','birthDate','CAST a DATE','22_cargar_dwa.sql'),
('DWA_DIM_EMPLEADO','fecha_ingreso','TMP_EMPLOYEES','hireDate','CAST a DATE','22_cargar_dwa.sql'),
('DWA_DIM_EMPLEADO','ciudad','TMP_EMPLOYEES','city','directo','22_cargar_dwa.sql'),
('DWA_DIM_EMPLEADO','pais','TMP_EMPLOYEES','country','pais_std (MET_PAISES)','22_cargar_dwa.sql'),
('DWA_DIM_EMPLEADO','jefe_id','TMP_EMPLOYEES','reportsTo','directo','22_cargar_dwa.sql'),
('DWA_DIM_EMPLEADO','jefe_nombre','DWA_DIM_EMPLEADO','nombre','nombre || '' '' || apellido del empleado jefe_id','23_enriquecer.sql'),
('DWA_DIM_EMPLEADO','antiguedad_anios','DWA_DIM_EMPLEADO','fecha_ingreso','años entre fecha_ingreso y 1998-12-31','23_enriquecer.sql'),
-- DWA_DIM_PRODUCTO
('DWA_DIM_PRODUCTO','producto_id','TMP_PRODUCTS','productID','directo','22_cargar_dwa.sql'),
('DWA_DIM_PRODUCTO','nombre','TMP_PRODUCTS','productName','directo','22_cargar_dwa.sql'),
('DWA_DIM_PRODUCTO','categoria_id','TMP_PRODUCTS','categoryID','directo','22_cargar_dwa.sql'),
('DWA_DIM_PRODUCTO','categoria','TMP_CATEGORIES','categoryName','por categoryID (desnormalizado)','22_cargar_dwa.sql'),
('DWA_DIM_PRODUCTO','proveedor_id','TMP_PRODUCTS','supplierID','directo','22_cargar_dwa.sql'),
('DWA_DIM_PRODUCTO','proveedor','TMP_SUPPLIERS','companyName','por supplierID (desnormalizado)','22_cargar_dwa.sql'),
('DWA_DIM_PRODUCTO','pais_proveedor','TMP_SUPPLIERS','country','por supplierID; pais_std (MET_PAISES)','22_cargar_dwa.sql'),
('DWA_DIM_PRODUCTO','cantidad_por_unidad','TMP_PRODUCTS','quantityPerUnit','directo','22_cargar_dwa.sql'),
('DWA_DIM_PRODUCTO','precio_lista','TMP_PRODUCTS','unitPrice','directo','22_cargar_dwa.sql'),
('DWA_DIM_PRODUCTO','discontinuado','TMP_PRODUCTS','discontinued','directo','22_cargar_dwa.sql'),
-- DWA_DIM_CLIENTE
('DWA_DIM_CLIENTE','cliente_id','TMP_CUSTOMERS','customerID','directo','22_cargar_dwa.sql'),
('DWA_DIM_CLIENTE','empresa','TMP_CUSTOMERS','companyName','directo','22_cargar_dwa.sql'),
('DWA_DIM_CLIENTE','contacto','TMP_CUSTOMERS','contactName','directo','22_cargar_dwa.sql'),
('DWA_DIM_CLIENTE','cargo_contacto','TMP_CUSTOMERS','contactTitle','directo','22_cargar_dwa.sql'),
('DWA_DIM_CLIENTE','direccion','TMP_CUSTOMERS','address','directo','22_cargar_dwa.sql'),
('DWA_DIM_CLIENTE','ciudad','TMP_CUSTOMERS','city','directo','22_cargar_dwa.sql'),
('DWA_DIM_CLIENTE','region','TMP_CUSTOMERS','region','directo','22_cargar_dwa.sql'),
('DWA_DIM_CLIENTE','codigo_postal','TMP_CUSTOMERS','postalCode','directo (ya corregido CP_CERO en 13_corregir.sql)','22_cargar_dwa.sql'),
('DWA_DIM_CLIENTE','pais','TMP_CUSTOMERS','country','pais_std (MET_PAISES)','22_cargar_dwa.sql'),
('DWA_DIM_CLIENTE','pais_sk','DWA_DIM_PAIS','pais_sk','por pais','22_cargar_dwa.sql'),
('DWA_DIM_CLIENTE','telefono','TMP_CUSTOMERS','phone','directo','22_cargar_dwa.sql'),
('DWA_DIM_CLIENTE','cantidad_pedidos','DWA_FACT_VENTAS','pedido_sk','count(DISTINCT) de pedidos activos del cliente','23_enriquecer.sql'),
('DWA_DIM_CLIENTE','ventas_totales','DWA_FACT_VENTAS','importe_neto','sum de pedidos activos del cliente','23_enriquecer.sql'),
('DWA_DIM_CLIENTE','primera_compra','DWA_DIM_PEDIDO','fecha_pedido','min de pedidos activos del cliente','23_enriquecer.sql'),
('DWA_DIM_CLIENTE','ultima_compra','DWA_DIM_PEDIDO','fecha_pedido','max de pedidos activos del cliente','23_enriquecer.sql'),
-- DWA_DIM_PEDIDO
('DWA_DIM_PEDIDO','pedido_id','TMP_ORDERS','orderID','directo','22_cargar_dwa.sql'),
('DWA_DIM_PEDIDO','cliente_id','TMP_ORDERS','customerID','directo (ya corregido CLIENTE_POR_ENVIO)','22_cargar_dwa.sql'),
('DWA_DIM_PEDIDO','empleado_id','TMP_ORDERS','employeeID','directo','22_cargar_dwa.sql'),
('DWA_DIM_PEDIDO','transportista_id','TMP_ORDERS','shipVia','directo','22_cargar_dwa.sql'),
('DWA_DIM_PEDIDO','fecha_pedido','TMP_ORDERS','orderDate','CAST a DATE (centinela 1900-00-00 → NULL)','22_cargar_dwa.sql'),
('DWA_DIM_PEDIDO','fecha_requerida','TMP_ORDERS','requiredDate','CAST a DATE','22_cargar_dwa.sql'),
('DWA_DIM_PEDIDO','fecha_envio','TMP_ORDERS','shippedDate','CAST a DATE','22_cargar_dwa.sql'),
('DWA_DIM_PEDIDO','nombre_envio','TMP_ORDERS','shipName','directo','22_cargar_dwa.sql'),
('DWA_DIM_PEDIDO','direccion_envio','TMP_ORDERS','shipAddress','directo','22_cargar_dwa.sql'),
('DWA_DIM_PEDIDO','ciudad_envio','TMP_ORDERS','shipCity','directo','22_cargar_dwa.sql'),
('DWA_DIM_PEDIDO','region_envio','TMP_ORDERS','shipRegion','directo','22_cargar_dwa.sql'),
('DWA_DIM_PEDIDO','codigo_postal_envio','TMP_ORDERS','shipPostalCode','directo (ya corregido CP_CERO)','22_cargar_dwa.sql'),
('DWA_DIM_PEDIDO','pais_envio','TMP_ORDERS','shipCountry','pais_std (MET_PAISES)','22_cargar_dwa.sql'),
('DWA_DIM_PEDIDO','pais_envio_sk','DWA_DIM_PAIS','pais_sk','por pais_envio','22_cargar_dwa.sql'),
-- DWA_FACT_PEDIDOS
('DWA_FACT_PEDIDOS','pedido_sk','DWA_DIM_PEDIDO','pedido_sk','por orderID','22_cargar_dwa.sql'),
('DWA_FACT_PEDIDOS','cliente_sk','DWA_DIM_CLIENTE','cliente_sk','por DWA_DIM_PEDIDO.cliente_id','22_cargar_dwa.sql'),
('DWA_FACT_PEDIDOS','empleado_sk','DWA_DIM_EMPLEADO','empleado_sk','por DWA_DIM_PEDIDO.empleado_id','22_cargar_dwa.sql'),
('DWA_FACT_PEDIDOS','transportista_sk','DWA_DIM_TRANSPORTISTA','transportista_sk','por DWA_DIM_PEDIDO.transportista_id','22_cargar_dwa.sql'),
('DWA_FACT_PEDIDOS','pais_envio_sk','DWA_DIM_PEDIDO','pais_envio_sk','directo','22_cargar_dwa.sql'),
('DWA_FACT_PEDIDOS','fecha_pedido_sk','DWA_DIM_PEDIDO','fecha_pedido','fecha_sk(); 0 = desconocida','22_cargar_dwa.sql'),
('DWA_FACT_PEDIDOS','fecha_requerida_sk','DWA_DIM_PEDIDO','fecha_requerida','fecha_sk(); 0 = desconocida','22_cargar_dwa.sql'),
('DWA_FACT_PEDIDOS','fecha_envio_sk','DWA_DIM_PEDIDO','fecha_envio','fecha_sk(); 0 = no enviado','22_cargar_dwa.sql'),
('DWA_FACT_PEDIDOS','flete','TMP_ORDERS','freight','directo','22_cargar_dwa.sql'),
('DWA_FACT_PEDIDOS','cantidad_lineas','DWA_FACT_VENTAS','producto_sk','count por pedido','23_enriquecer.sql'),
('DWA_FACT_PEDIDOS','unidades','DWA_FACT_VENTAS','cantidad','sum por pedido','23_enriquecer.sql'),
('DWA_FACT_PEDIDOS','importe_bruto','DWA_FACT_VENTAS','importe_bruto','sum por pedido','23_enriquecer.sql'),
('DWA_FACT_PEDIDOS','importe_total','DWA_FACT_VENTAS','importe_neto','sum por pedido','23_enriquecer.sql'),
('DWA_FACT_PEDIDOS','dias_entrega','DWA_DIM_PEDIDO','fecha_envio','fecha_envio − fecha_pedido en días','23_enriquecer.sql'),
('DWA_FACT_PEDIDOS','entrega_tardia','DWA_DIM_PEDIDO','fecha_requerida','fecha_envio > fecha_requerida','23_enriquecer.sql'),
-- DWA_FACT_VENTAS
('DWA_FACT_VENTAS','pedido_sk','DWA_DIM_PEDIDO','pedido_sk','por TMP_ORDER_DETAILS.orderID','22_cargar_dwa.sql'),
('DWA_FACT_VENTAS','producto_sk','DWA_DIM_PRODUCTO','producto_sk','por TMP_ORDER_DETAILS.productID','22_cargar_dwa.sql'),
('DWA_FACT_VENTAS','cliente_sk','DWA_DIM_CLIENTE','cliente_sk','por DWA_DIM_PEDIDO.cliente_id','22_cargar_dwa.sql'),
('DWA_FACT_VENTAS','empleado_sk','DWA_DIM_EMPLEADO','empleado_sk','por DWA_DIM_PEDIDO.empleado_id','22_cargar_dwa.sql'),
('DWA_FACT_VENTAS','transportista_sk','DWA_DIM_TRANSPORTISTA','transportista_sk','por DWA_DIM_PEDIDO.transportista_id','22_cargar_dwa.sql'),
('DWA_FACT_VENTAS','pais_envio_sk','DWA_DIM_PEDIDO','pais_envio_sk','directo','22_cargar_dwa.sql'),
('DWA_FACT_VENTAS','fecha_pedido_sk','DWA_DIM_PEDIDO','fecha_pedido','fecha_sk(); 0 = desconocida','22_cargar_dwa.sql'),
('DWA_FACT_VENTAS','fecha_envio_sk','DWA_DIM_PEDIDO','fecha_envio','fecha_sk(); 0 = no enviado','22_cargar_dwa.sql'),
('DWA_FACT_VENTAS','precio_unitario','TMP_ORDER_DETAILS','unitPrice','directo','22_cargar_dwa.sql'),
('DWA_FACT_VENTAS','cantidad','TMP_ORDER_DETAILS','quantity','directo','22_cargar_dwa.sql'),
('DWA_FACT_VENTAS','descuento','TMP_ORDER_DETAILS','discount','directo','22_cargar_dwa.sql'),
('DWA_FACT_VENTAS','importe_bruto','DWA_FACT_VENTAS','precio_unitario','precio_unitario × cantidad','23_enriquecer.sql'),
('DWA_FACT_VENTAS','importe_neto','DWA_FACT_VENTAS','precio_unitario','precio_unitario × cantidad × (1 − descuento)','23_enriquecer.sql'),
('DWA_FACT_VENTAS','flete_asignado','DWA_FACT_PEDIDOS','flete','flete × importe_bruto de la línea / importe_bruto del pedido','23_enriquecer.sql'),
('DWA_FACT_VENTAS','dias_entrega','DWA_DIM_PEDIDO','fecha_envio','fecha_envio − fecha_pedido en días','23_enriquecer.sql'),
('DWA_FACT_VENTAS','entrega_tardia','DWA_DIM_PEDIDO','fecha_requerida','fecha_envio > fecha_requerida','23_enriquecer.sql');

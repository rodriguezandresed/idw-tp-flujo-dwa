-- Etapa: 2 · Ingeniería (paso 8c) y 3 · Actualización (pasos 9c, 9f, 9h)
-- Descripción: Carga el DWA desde las TMP_ aceptadas en orden de prevalencia (tiempo, país, transportista, empleado, producto, cliente, destino, hecho de pedidos, hecho de ventas): altas, modificaciones y bajas con historia en DWM_HISTORIA y huella en DQM_PROCESOS.

-- Mismo script para la carga inicial y para la actualización. Para cada entidad:
--   s_<entidad>: valores nuevos desde las TMP_ que pasaron integración (V_INTEGRA); k = clave de negocio
--   o_<entidad>: lo que ya está en el DWA, con las mismas columnas
--   1. cada campo que cambió entre s y o va a la Memoria (DWM_HISTORIA) con su valor anterior
--   2. se actualizan las filas que tienen cambios en esta ingesta
--   3. se dan de alta las claves nuevas
-- Los importes se comparan con dos decimales (printf) para que 25.00 y 25 no cuenten como cambio.
-- País estándar: MET_PAISES. Fecha → clave AAAAMMDD de DWA_DIM_TIEMPO; 0 = desconocida.

-- ============================================================ 1. Tiempo
INSERT INTO DWA_DIM_TIEMPO
WITH RECURSIVE dias (d) AS (
    SELECT '1996-01-01'
    UNION ALL
    SELECT date(d, '+1 day') FROM dias WHERE d < '1998-12-31'
),
partes AS (
    SELECT d, CAST(strftime('%m', d) AS INTEGER) AS m,
           CASE strftime('%w', d) WHEN '0' THEN 7 ELSE CAST(strftime('%w', d) AS INTEGER) END AS dsem
    FROM dias
)
SELECT CAST(strftime('%Y%m%d', d) AS INTEGER), d, CAST(strftime('%Y', d) AS INTEGER), (m + 2) / 3, m,
       CASE m WHEN 1 THEN 'enero' WHEN 2 THEN 'febrero' WHEN 3 THEN 'marzo' WHEN 4 THEN 'abril'
              WHEN 5 THEN 'mayo' WHEN 6 THEN 'junio' WHEN 7 THEN 'julio' WHEN 8 THEN 'agosto'
              WHEN 9 THEN 'septiembre' WHEN 10 THEN 'octubre' WHEN 11 THEN 'noviembre' ELSE 'diciembre' END,
       CAST(strftime('%d', d) AS INTEGER), dsem,
       CASE dsem WHEN 1 THEN 'lunes' WHEN 2 THEN 'martes' WHEN 3 THEN 'miércoles' WHEN 4 THEN 'jueves'
                 WHEN 5 THEN 'viernes' WHEN 6 THEN 'sábado' ELSE 'domingo' END,
       dsem >= 6
FROM partes
WHERE NOT EXISTS (SELECT 1 FROM DWA_DIM_TIEMPO);
INSERT INTO DWA_DIM_TIEMPO (fecha_sk, nombre_mes, nombre_dia)
SELECT 0, 'desconocida', 'desconocida' WHERE NOT EXISTS (SELECT 1 FROM DWA_DIM_TIEMPO WHERE fecha_sk = 0);

INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
-- Solo en la Ingesta1: el calendario no se vuelve a cargar. (Un agregado sin GROUP BY devuelve
-- una fila aunque el WHERE no deje ninguna, por eso la condición va afuera del conteo.)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), '2_3_cargar_dwa.sql', 'calendario 1996-1998', 'DWA_DIM_TIEMPO', 'ALTA', n, n, 0
FROM (SELECT count(*) AS n FROM DWA_DIM_TIEMPO)
WHERE (SELECT ingesta FROM DQM_CONTEXTO) = 1;

-- ============================================================ 2. País
-- Países estándar que aparecen en clientes, proveedores, empleados y envíos.
INSERT INTO DWA_DIM_PAIS (pais, ingesta_alta, ingesta_modif)
SELECT DISTINCT p, (SELECT ingesta FROM DQM_CONTEXTO), (SELECT ingesta FROM DQM_CONTEXTO) FROM (
              SELECT coalesce((SELECT m.pais_estandar FROM MET_PAISES m WHERE m.pais_origen = country), country) AS p FROM TMP_CUSTOMERS WHERE 'customers' IN (SELECT tabla FROM V_INTEGRA)
    UNION ALL SELECT coalesce((SELECT m.pais_estandar FROM MET_PAISES m WHERE m.pais_origen = country), country) FROM TMP_SUPPLIERS WHERE 'suppliers' IN (SELECT tabla FROM V_INTEGRA)
    UNION ALL SELECT coalesce((SELECT m.pais_estandar FROM MET_PAISES m WHERE m.pais_origen = country), country) FROM TMP_EMPLOYEES WHERE 'employees' IN (SELECT tabla FROM V_INTEGRA)
    UNION ALL SELECT coalesce((SELECT m.pais_estandar FROM MET_PAISES m WHERE m.pais_origen = shipCountry), shipCountry) FROM TMP_ORDERS WHERE 'orders' IN (SELECT tabla FROM V_INTEGRA))
WHERE p IS NOT NULL AND p NOT IN (SELECT pais FROM DWA_DIM_PAIS);

INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), '2_3_cargar_dwa.sql', 'TMP_CUSTOMERS, TMP_SUPPLIERS, TMP_EMPLOYEES, TMP_ORDERS', 'DWA_DIM_PAIS', 'ALTA',
       NULL, count(*), 0
FROM DWA_DIM_PAIS WHERE ingesta_alta = (SELECT ingesta FROM DQM_CONTEXTO);

-- ============================================================ 3. Transportista
DROP VIEW IF EXISTS s_transportista;
CREATE TEMP VIEW s_transportista AS
SELECT CAST(shipperid AS VARCHAR) AS k, companyname AS nombre, phone AS telefono FROM TMP_SHIPPERS WHERE 'shippers' IN (SELECT tabla FROM V_INTEGRA);
DROP VIEW IF EXISTS o_transportista;
CREATE TEMP VIEW o_transportista AS
SELECT CAST(transportista_id AS VARCHAR) AS k, nombre, telefono FROM DWA_DIM_TRANSPORTISTA;

INSERT INTO DWM_HISTORIA (entidad, clave, campo, valor_anterior, valor_nuevo, ingesta)
SELECT 'DWA_DIM_TRANSPORTISTA', k, campo, valor_anterior, valor_nuevo, (SELECT ingesta FROM DQM_CONTEXTO)
FROM (
SELECT s.k AS k, 'nombre' AS campo, CAST(o.nombre AS VARCHAR) AS valor_anterior, CAST(s.nombre AS VARCHAR) AS valor_nuevo FROM s_transportista s JOIN o_transportista o ON o.k = s.k
WHERE CAST(s.nombre AS VARCHAR) IS NOT CAST(o.nombre AS VARCHAR)
UNION ALL SELECT s.k, 'telefono', CAST(o.telefono AS VARCHAR), CAST(s.telefono AS VARCHAR) FROM s_transportista s JOIN o_transportista o ON o.k = s.k
WHERE CAST(s.telefono AS VARCHAR) IS NOT CAST(o.telefono AS VARCHAR)
) AS cambios;
UPDATE DWA_DIM_TRANSPORTISTA AS d SET nombre = s.nombre, telefono = s.telefono, ingesta_modif = (SELECT ingesta FROM DQM_CONTEXTO)
FROM s_transportista s
WHERE CAST(d.transportista_id AS VARCHAR) = s.k AND s.k IN (SELECT clave FROM DWM_HISTORIA WHERE ingesta = (SELECT ingesta FROM DQM_CONTEXTO) AND entidad = 'DWA_DIM_TRANSPORTISTA');
INSERT INTO DWA_DIM_TRANSPORTISTA (transportista_id, nombre, telefono, ingesta_alta, ingesta_modif)
SELECT CAST(k AS INTEGER), nombre, telefono, (SELECT ingesta FROM DQM_CONTEXTO), (SELECT ingesta FROM DQM_CONTEXTO) FROM s_transportista
WHERE k NOT IN (SELECT k FROM o_transportista);

INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), '2_3_cargar_dwa.sql', 'TMP_SHIPPERS', 'DWA_DIM_TRANSPORTISTA', accion, (SELECT count(*) FROM s_transportista), n, 0
FROM (SELECT 'ALTA' AS accion, (SELECT count(*) FROM DWA_DIM_TRANSPORTISTA WHERE ingesta_alta = (SELECT ingesta FROM DQM_CONTEXTO)) AS n
      UNION ALL
      SELECT 'MODIFICACION', (SELECT count(*) FROM DWA_DIM_TRANSPORTISTA WHERE ingesta_modif = (SELECT ingesta FROM DQM_CONTEXTO) AND ingesta_alta <> (SELECT ingesta FROM DQM_CONTEXTO)))
WHERE (SELECT count(*) FROM s_transportista) > 0 AND (accion = 'ALTA' OR n > 0);

-- ============================================================ 4. Empleado
DROP VIEW IF EXISTS s_empleado;
CREATE TEMP VIEW s_empleado AS
SELECT CAST(employeeID AS VARCHAR) AS k, lastName AS apellido, firstName AS nombre, title AS cargo,
       date(birthDate) AS fecha_nacimiento, date(hireDate) AS fecha_ingreso, city AS ciudad,
       coalesce((SELECT m.pais_estandar FROM MET_PAISES m WHERE m.pais_origen = country), country) AS pais, reportsTo AS jefe_id
FROM TMP_EMPLOYEES WHERE 'employees' IN (SELECT tabla FROM V_INTEGRA);
DROP VIEW IF EXISTS o_empleado;
CREATE TEMP VIEW o_empleado AS
SELECT CAST(empleado_id AS VARCHAR) AS k, apellido, nombre, cargo, fecha_nacimiento, fecha_ingreso, ciudad, pais, jefe_id
FROM DWA_DIM_EMPLEADO;

INSERT INTO DWM_HISTORIA (entidad, clave, campo, valor_anterior, valor_nuevo, ingesta)
SELECT 'DWA_DIM_EMPLEADO', k, campo, valor_anterior, valor_nuevo, (SELECT ingesta FROM DQM_CONTEXTO)
FROM (
SELECT s.k AS k, 'apellido' AS campo, CAST(o.apellido AS VARCHAR) AS valor_anterior, CAST(s.apellido AS VARCHAR) AS valor_nuevo FROM s_empleado s JOIN o_empleado o ON o.k = s.k
WHERE CAST(s.apellido AS VARCHAR) IS NOT CAST(o.apellido AS VARCHAR)
UNION ALL SELECT s.k, 'nombre', CAST(o.nombre AS VARCHAR), CAST(s.nombre AS VARCHAR) FROM s_empleado s JOIN o_empleado o ON o.k = s.k
WHERE CAST(s.nombre AS VARCHAR) IS NOT CAST(o.nombre AS VARCHAR)
UNION ALL SELECT s.k, 'cargo', CAST(o.cargo AS VARCHAR), CAST(s.cargo AS VARCHAR) FROM s_empleado s JOIN o_empleado o ON o.k = s.k
WHERE CAST(s.cargo AS VARCHAR) IS NOT CAST(o.cargo AS VARCHAR)
UNION ALL SELECT s.k, 'fecha_nacimiento', CAST(o.fecha_nacimiento AS VARCHAR), CAST(s.fecha_nacimiento AS VARCHAR) FROM s_empleado s JOIN o_empleado o ON o.k = s.k
WHERE CAST(s.fecha_nacimiento AS VARCHAR) IS NOT CAST(o.fecha_nacimiento AS VARCHAR)
UNION ALL SELECT s.k, 'fecha_ingreso', CAST(o.fecha_ingreso AS VARCHAR), CAST(s.fecha_ingreso AS VARCHAR) FROM s_empleado s JOIN o_empleado o ON o.k = s.k
WHERE CAST(s.fecha_ingreso AS VARCHAR) IS NOT CAST(o.fecha_ingreso AS VARCHAR)
UNION ALL SELECT s.k, 'ciudad', CAST(o.ciudad AS VARCHAR), CAST(s.ciudad AS VARCHAR) FROM s_empleado s JOIN o_empleado o ON o.k = s.k
WHERE CAST(s.ciudad AS VARCHAR) IS NOT CAST(o.ciudad AS VARCHAR)
UNION ALL SELECT s.k, 'pais', CAST(o.pais AS VARCHAR), CAST(s.pais AS VARCHAR) FROM s_empleado s JOIN o_empleado o ON o.k = s.k
WHERE CAST(s.pais AS VARCHAR) IS NOT CAST(o.pais AS VARCHAR)
UNION ALL SELECT s.k, 'jefe_id', CAST(o.jefe_id AS VARCHAR), CAST(s.jefe_id AS VARCHAR) FROM s_empleado s JOIN o_empleado o ON o.k = s.k
WHERE CAST(s.jefe_id AS VARCHAR) IS NOT CAST(o.jefe_id AS VARCHAR)
) AS cambios;
UPDATE DWA_DIM_EMPLEADO AS d
SET apellido = s.apellido, nombre = s.nombre, cargo = s.cargo, fecha_nacimiento = s.fecha_nacimiento,
    fecha_ingreso = s.fecha_ingreso, ciudad = s.ciudad, pais = s.pais, jefe_id = s.jefe_id, ingesta_modif = (SELECT ingesta FROM DQM_CONTEXTO)
FROM s_empleado s
WHERE CAST(d.empleado_id AS VARCHAR) = s.k AND s.k IN (SELECT clave FROM DWM_HISTORIA WHERE ingesta = (SELECT ingesta FROM DQM_CONTEXTO) AND entidad = 'DWA_DIM_EMPLEADO');
INSERT INTO DWA_DIM_EMPLEADO (empleado_id, apellido, nombre, cargo, fecha_nacimiento, fecha_ingreso, ciudad, pais,
                              jefe_id, ingesta_alta, ingesta_modif)
SELECT CAST(k AS INTEGER), apellido, nombre, cargo, fecha_nacimiento, fecha_ingreso, ciudad, pais, jefe_id, (SELECT ingesta FROM DQM_CONTEXTO), (SELECT ingesta FROM DQM_CONTEXTO)
FROM s_empleado WHERE k NOT IN (SELECT k FROM o_empleado);

INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), '2_3_cargar_dwa.sql', 'TMP_EMPLOYEES', 'DWA_DIM_EMPLEADO', accion, (SELECT count(*) FROM s_empleado), n, 0
FROM (SELECT 'ALTA' AS accion, (SELECT count(*) FROM DWA_DIM_EMPLEADO WHERE ingesta_alta = (SELECT ingesta FROM DQM_CONTEXTO)) AS n
      UNION ALL
      SELECT 'MODIFICACION', (SELECT count(*) FROM DWA_DIM_EMPLEADO WHERE ingesta_modif = (SELECT ingesta FROM DQM_CONTEXTO) AND ingesta_alta <> (SELECT ingesta FROM DQM_CONTEXTO)))
WHERE (SELECT count(*) FROM s_empleado) > 0 AND (accion = 'ALTA' OR n > 0);

-- ============================================================ 5. Producto
-- Categoría y proveedor: los de esta ingesta o, si no vinieron, los ya cargados.
DROP VIEW IF EXISTS s_producto;
CREATE TEMP VIEW s_producto AS
WITH cat AS (
    SELECT categoryID AS id, categoryName AS nombre FROM TMP_CATEGORIES WHERE 'categories' IN (SELECT tabla FROM V_INTEGRA)
    UNION SELECT DISTINCT categoria_id, categoria FROM DWA_DIM_PRODUCTO
    WHERE categoria_id NOT IN (SELECT categoryID FROM TMP_CATEGORIES)
),
prov AS (
    SELECT supplierID AS id, companyName AS nombre, coalesce((SELECT m.pais_estandar FROM MET_PAISES m WHERE m.pais_origen = country), country) AS pais FROM TMP_SUPPLIERS WHERE 'suppliers' IN (SELECT tabla FROM V_INTEGRA)
    UNION SELECT DISTINCT proveedor_id, proveedor, pais_proveedor FROM DWA_DIM_PRODUCTO
    WHERE proveedor_id NOT IN (SELECT supplierID FROM TMP_SUPPLIERS)
)
SELECT CAST(p.productID AS VARCHAR) AS k, p.productName AS nombre, p.categoryID AS categoria_id, cat.nombre AS categoria,
       p.supplierID AS proveedor_id, prov.nombre AS proveedor, prov.pais AS pais_proveedor,
       p.quantityPerUnit AS cantidad_por_unidad, p.unitPrice AS precio_lista, p.discontinued AS discontinuado
FROM TMP_PRODUCTS p
LEFT JOIN cat ON cat.id = p.categoryID
LEFT JOIN prov ON prov.id = p.supplierID
WHERE 'products' IN (SELECT tabla FROM V_INTEGRA);
DROP VIEW IF EXISTS o_producto;
CREATE TEMP VIEW o_producto AS
SELECT CAST(producto_id AS VARCHAR) AS k, nombre, categoria_id, categoria, proveedor_id, proveedor, pais_proveedor,
       cantidad_por_unidad, precio_lista, discontinuado
FROM DWA_DIM_PRODUCTO;

INSERT INTO DWM_HISTORIA (entidad, clave, campo, valor_anterior, valor_nuevo, ingesta)
SELECT 'DWA_DIM_PRODUCTO', k, campo, valor_anterior, valor_nuevo, (SELECT ingesta FROM DQM_CONTEXTO)
FROM (
SELECT s.k AS k, 'nombre' AS campo, CAST(o.nombre AS VARCHAR) AS valor_anterior, CAST(s.nombre AS VARCHAR) AS valor_nuevo FROM s_producto s JOIN o_producto o ON o.k = s.k
WHERE CAST(s.nombre AS VARCHAR) IS NOT CAST(o.nombre AS VARCHAR)
UNION ALL SELECT s.k, 'categoria_id', CAST(o.categoria_id AS VARCHAR), CAST(s.categoria_id AS VARCHAR) FROM s_producto s JOIN o_producto o ON o.k = s.k
WHERE CAST(s.categoria_id AS VARCHAR) IS NOT CAST(o.categoria_id AS VARCHAR)
UNION ALL SELECT s.k, 'categoria', CAST(o.categoria AS VARCHAR), CAST(s.categoria AS VARCHAR) FROM s_producto s JOIN o_producto o ON o.k = s.k
WHERE CAST(s.categoria AS VARCHAR) IS NOT CAST(o.categoria AS VARCHAR)
UNION ALL SELECT s.k, 'proveedor_id', CAST(o.proveedor_id AS VARCHAR), CAST(s.proveedor_id AS VARCHAR) FROM s_producto s JOIN o_producto o ON o.k = s.k
WHERE CAST(s.proveedor_id AS VARCHAR) IS NOT CAST(o.proveedor_id AS VARCHAR)
UNION ALL SELECT s.k, 'proveedor', CAST(o.proveedor AS VARCHAR), CAST(s.proveedor AS VARCHAR) FROM s_producto s JOIN o_producto o ON o.k = s.k
WHERE CAST(s.proveedor AS VARCHAR) IS NOT CAST(o.proveedor AS VARCHAR)
UNION ALL SELECT s.k, 'pais_proveedor', CAST(o.pais_proveedor AS VARCHAR), CAST(s.pais_proveedor AS VARCHAR) FROM s_producto s JOIN o_producto o ON o.k = s.k
WHERE CAST(s.pais_proveedor AS VARCHAR) IS NOT CAST(o.pais_proveedor AS VARCHAR)
UNION ALL SELECT s.k, 'cantidad_por_unidad', CAST(o.cantidad_por_unidad AS VARCHAR), CAST(s.cantidad_por_unidad AS VARCHAR) FROM s_producto s JOIN o_producto o ON o.k = s.k
WHERE CAST(s.cantidad_por_unidad AS VARCHAR) IS NOT CAST(o.cantidad_por_unidad AS VARCHAR)
UNION ALL SELECT s.k, 'precio_lista', CASE WHEN o.precio_lista IS NULL THEN NULL ELSE printf('%.2f', o.precio_lista) END, CASE WHEN s.precio_lista IS NULL THEN NULL ELSE printf('%.2f', s.precio_lista) END FROM s_producto s JOIN o_producto o ON o.k = s.k
WHERE CASE WHEN s.precio_lista IS NULL THEN NULL ELSE printf('%.2f', s.precio_lista) END IS NOT CASE WHEN o.precio_lista IS NULL THEN NULL ELSE printf('%.2f', o.precio_lista) END
UNION ALL SELECT s.k, 'discontinuado', CAST(o.discontinuado AS VARCHAR), CAST(s.discontinuado AS VARCHAR) FROM s_producto s JOIN o_producto o ON o.k = s.k
WHERE CAST(s.discontinuado AS VARCHAR) IS NOT CAST(o.discontinuado AS VARCHAR)
) AS cambios;
UPDATE DWA_DIM_PRODUCTO AS d
SET nombre = s.nombre, categoria_id = s.categoria_id, categoria = s.categoria, proveedor_id = s.proveedor_id,
    proveedor = s.proveedor, pais_proveedor = s.pais_proveedor, cantidad_por_unidad = s.cantidad_por_unidad,
    precio_lista = s.precio_lista, discontinuado = s.discontinuado, ingesta_modif = (SELECT ingesta FROM DQM_CONTEXTO)
FROM s_producto s
WHERE CAST(d.producto_id AS VARCHAR) = s.k AND s.k IN (SELECT clave FROM DWM_HISTORIA WHERE ingesta = (SELECT ingesta FROM DQM_CONTEXTO) AND entidad = 'DWA_DIM_PRODUCTO');
INSERT INTO DWA_DIM_PRODUCTO (producto_id, nombre, categoria_id, categoria, proveedor_id, proveedor, pais_proveedor,
                              cantidad_por_unidad, precio_lista, discontinuado, ingesta_alta, ingesta_modif)
SELECT CAST(k AS INTEGER), nombre, categoria_id, categoria, proveedor_id, proveedor, pais_proveedor,
       cantidad_por_unidad, precio_lista, discontinuado, (SELECT ingesta FROM DQM_CONTEXTO), (SELECT ingesta FROM DQM_CONTEXTO)
FROM s_producto WHERE k NOT IN (SELECT k FROM o_producto);

INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), '2_3_cargar_dwa.sql', 'TMP_PRODUCTS', 'DWA_DIM_PRODUCTO', accion, (SELECT count(*) FROM s_producto), n, 0
FROM (SELECT 'ALTA' AS accion, (SELECT count(*) FROM DWA_DIM_PRODUCTO WHERE ingesta_alta = (SELECT ingesta FROM DQM_CONTEXTO)) AS n
      UNION ALL
      SELECT 'MODIFICACION', (SELECT count(*) FROM DWA_DIM_PRODUCTO WHERE ingesta_modif = (SELECT ingesta FROM DQM_CONTEXTO) AND ingesta_alta <> (SELECT ingesta FROM DQM_CONTEXTO)))
WHERE (SELECT count(*) FROM s_producto) > 0 AND (accion = 'ALTA' OR n > 0);

-- ============================================================ 6. Cliente
DROP VIEW IF EXISTS s_cliente;
CREATE TEMP VIEW s_cliente AS
SELECT customerID AS k, companyName AS empresa, contactName AS contacto, contactTitle AS cargo_contacto,
       address AS direccion, city AS ciudad, region, postalCode AS codigo_postal, coalesce((SELECT m.pais_estandar FROM MET_PAISES m WHERE m.pais_origen = country), country) AS pais,
       phone AS telefono
FROM TMP_CUSTOMERS WHERE 'customers' IN (SELECT tabla FROM V_INTEGRA);
DROP VIEW IF EXISTS o_cliente;
CREATE TEMP VIEW o_cliente AS
SELECT cliente_id AS k, empresa, contacto, cargo_contacto, direccion, ciudad, region, codigo_postal, pais, telefono
FROM DWA_DIM_CLIENTE;

-- Aviso de coherencia: la novedad cambia la ciudad pero conserva el código postal (ALFKI y
-- ANATR en la Ingesta2). No hay otra fuente para decidir cuál es el dato correcto: la novedad
-- manda y la incoherencia queda informada. No bloquea.
INSERT INTO DQM_ERRORES (ingesta, proposito, tabla, fila, campo, valor, tipo_control, regla)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), 'informativo', 'customers', NULL, 'city', s.k, 'COHERENCIA',
       'cambia la ciudad (' || o.ciudad || ' → ' || s.ciudad || ') y conserva el código postal ' || s.codigo_postal
FROM s_cliente s JOIN o_cliente o ON o.k = s.k
WHERE s.ciudad IS NOT o.ciudad AND s.codigo_postal IS o.codigo_postal;
INSERT INTO DQM_ERRORES (ingesta, proposito, tabla, fila, campo, valor, tipo_control, regla)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), 'informativo', 'customers', NULL, 'companyName', s.k, 'COHERENCIA',
       'cambia la razón social (' || o.empresa || ' → ' || s.empresa || ') y conserva contacto, dirección y teléfono'
FROM s_cliente s JOIN o_cliente o ON o.k = s.k
WHERE s.empresa IS NOT o.empresa AND s.contacto IS o.contacto
  AND s.direccion IS o.direccion AND s.telefono IS o.telefono;
INSERT INTO DQM_CONTROLES (ingesta, proposito, tabla, campo, tipo_control, regla, evaluadas, errores, pct_error)
SELECT * FROM (
    SELECT (SELECT ingesta FROM DQM_CONTEXTO), 'informativo', 'customers', 'city', 'COHERENCIA', 'ciudad nueva con el mismo código postal',
           count(*) AS evaluadas, count(*) FILTER (WHERE s.ciudad IS NOT o.ciudad AND s.codigo_postal IS o.codigo_postal),
           round(100.0 * count(*) FILTER (WHERE s.ciudad IS NOT o.ciudad AND s.codigo_postal IS o.codigo_postal) / count(*), 2)
    FROM s_cliente s JOIN o_cliente o ON o.k = s.k
    UNION ALL
    SELECT (SELECT ingesta FROM DQM_CONTEXTO), 'informativo', 'customers', 'companyName', 'COHERENCIA', 'razón social nueva con mismo contacto, dirección y teléfono',
           count(*) AS evaluadas,
           count(*) FILTER (WHERE s.empresa IS NOT o.empresa AND s.contacto IS o.contacto AND s.direccion IS o.direccion AND s.telefono IS o.telefono),
           round(100.0 * count(*) FILTER (WHERE s.empresa IS NOT o.empresa AND s.contacto IS o.contacto AND s.direccion IS o.direccion AND s.telefono IS o.telefono) / count(*), 2)
    FROM s_cliente s JOIN o_cliente o ON o.k = s.k) AS r
WHERE r.evaluadas > 0;

INSERT INTO DWM_HISTORIA (entidad, clave, campo, valor_anterior, valor_nuevo, ingesta)
SELECT 'DWA_DIM_CLIENTE', k, campo, valor_anterior, valor_nuevo, (SELECT ingesta FROM DQM_CONTEXTO)
FROM (
SELECT s.k AS k, 'empresa' AS campo, CAST(o.empresa AS VARCHAR) AS valor_anterior, CAST(s.empresa AS VARCHAR) AS valor_nuevo FROM s_cliente s JOIN o_cliente o ON o.k = s.k
WHERE CAST(s.empresa AS VARCHAR) IS NOT CAST(o.empresa AS VARCHAR)
UNION ALL SELECT s.k, 'contacto', CAST(o.contacto AS VARCHAR), CAST(s.contacto AS VARCHAR) FROM s_cliente s JOIN o_cliente o ON o.k = s.k
WHERE CAST(s.contacto AS VARCHAR) IS NOT CAST(o.contacto AS VARCHAR)
UNION ALL SELECT s.k, 'cargo_contacto', CAST(o.cargo_contacto AS VARCHAR), CAST(s.cargo_contacto AS VARCHAR) FROM s_cliente s JOIN o_cliente o ON o.k = s.k
WHERE CAST(s.cargo_contacto AS VARCHAR) IS NOT CAST(o.cargo_contacto AS VARCHAR)
UNION ALL SELECT s.k, 'direccion', CAST(o.direccion AS VARCHAR), CAST(s.direccion AS VARCHAR) FROM s_cliente s JOIN o_cliente o ON o.k = s.k
WHERE CAST(s.direccion AS VARCHAR) IS NOT CAST(o.direccion AS VARCHAR)
UNION ALL SELECT s.k, 'ciudad', CAST(o.ciudad AS VARCHAR), CAST(s.ciudad AS VARCHAR) FROM s_cliente s JOIN o_cliente o ON o.k = s.k
WHERE CAST(s.ciudad AS VARCHAR) IS NOT CAST(o.ciudad AS VARCHAR)
UNION ALL SELECT s.k, 'region', CAST(o.region AS VARCHAR), CAST(s.region AS VARCHAR) FROM s_cliente s JOIN o_cliente o ON o.k = s.k
WHERE CAST(s.region AS VARCHAR) IS NOT CAST(o.region AS VARCHAR)
UNION ALL SELECT s.k, 'codigo_postal', CAST(o.codigo_postal AS VARCHAR), CAST(s.codigo_postal AS VARCHAR) FROM s_cliente s JOIN o_cliente o ON o.k = s.k
WHERE CAST(s.codigo_postal AS VARCHAR) IS NOT CAST(o.codigo_postal AS VARCHAR)
UNION ALL SELECT s.k, 'pais', CAST(o.pais AS VARCHAR), CAST(s.pais AS VARCHAR) FROM s_cliente s JOIN o_cliente o ON o.k = s.k
WHERE CAST(s.pais AS VARCHAR) IS NOT CAST(o.pais AS VARCHAR)
UNION ALL SELECT s.k, 'telefono', CAST(o.telefono AS VARCHAR), CAST(s.telefono AS VARCHAR) FROM s_cliente s JOIN o_cliente o ON o.k = s.k
WHERE CAST(s.telefono AS VARCHAR) IS NOT CAST(o.telefono AS VARCHAR)
) AS cambios;
UPDATE DWA_DIM_CLIENTE AS d
SET empresa = s.empresa, contacto = s.contacto, cargo_contacto = s.cargo_contacto, direccion = s.direccion,
    ciudad = s.ciudad, region = s.region, codigo_postal = s.codigo_postal, pais = s.pais, telefono = s.telefono,
    ingesta_modif = (SELECT ingesta FROM DQM_CONTEXTO)
FROM s_cliente s
WHERE d.cliente_id = s.k AND s.k IN (SELECT clave FROM DWM_HISTORIA WHERE ingesta = (SELECT ingesta FROM DQM_CONTEXTO) AND entidad = 'DWA_DIM_CLIENTE');
INSERT INTO DWA_DIM_CLIENTE (cliente_id, empresa, contacto, cargo_contacto, direccion, ciudad, region, codigo_postal,
                             pais, telefono, ingesta_alta, ingesta_modif)
SELECT k, empresa, contacto, cargo_contacto, direccion, ciudad, region, codigo_postal, pais, telefono, (SELECT ingesta FROM DQM_CONTEXTO), (SELECT ingesta FROM DQM_CONTEXTO)
FROM s_cliente WHERE k NOT IN (SELECT k FROM o_cliente);
INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), '2_3_cargar_dwa.sql', 'TMP_CUSTOMERS', 'DWA_DIM_CLIENTE', accion, (SELECT count(*) FROM s_cliente), n, 0
FROM (SELECT 'ALTA' AS accion, (SELECT count(*) FROM DWA_DIM_CLIENTE WHERE ingesta_alta = (SELECT ingesta FROM DQM_CONTEXTO)) AS n
      UNION ALL
      SELECT 'MODIFICACION', (SELECT count(*) FROM DWA_DIM_CLIENTE WHERE ingesta_modif = (SELECT ingesta FROM DQM_CONTEXTO) AND ingesta_alta <> (SELECT ingesta FROM DQM_CONTEXTO)))
WHERE (SELECT count(*) FROM s_cliente) > 0 AND (accion = 'ALTA' OR n > 0);
UPDATE DWA_DIM_CLIENTE AS d SET pais_sk = p.pais_sk FROM DWA_DIM_PAIS p
WHERE p.pais = d.pais AND d.pais_sk IS NOT p.pais_sk;

-- ============================================================ 7. Destino
-- Valores nuevos del pedido, con los datos de negocio tal como vienen (k = orderID).
DROP VIEW IF EXISTS s_pedido;
CREATE TEMP VIEW s_pedido AS
SELECT CAST(orderID AS VARCHAR) AS k, customerID AS cliente_id, employeeID AS empleado_id, shipVia AS transportista_id,
       date(orderDate) AS fecha_pedido, date(requiredDate) AS fecha_requerida,
       date(shippedDate) AS fecha_envio, shipName AS nombre_envio,
       shipAddress AS direccion_envio, shipCity AS ciudad_envio, shipRegion AS region_envio,
       shipPostalCode AS codigo_postal_envio, coalesce((SELECT m.pais_estandar FROM MET_PAISES m WHERE m.pais_origen = shipCountry), shipCountry) AS pais_envio, freight AS flete
FROM TMP_ORDERS WHERE 'orders' IN (SELECT tabla FROM V_INTEGRA);

-- Un destino por combinación distinta de los seis campos de envío (los nulos cuentan como iguales).
INSERT INTO DWA_DIM_DESTINO (nombre_envio, direccion_envio, ciudad_envio, region_envio, codigo_postal_envio,
                             pais_envio, ingesta_alta, ingesta_modif)
SELECT DISTINCT nombre_envio, direccion_envio, ciudad_envio, region_envio, codigo_postal_envio, pais_envio, (SELECT ingesta FROM DQM_CONTEXTO), (SELECT ingesta FROM DQM_CONTEXTO)
FROM s_pedido s
WHERE NOT EXISTS (SELECT 1 FROM DWA_DIM_DESTINO d
                  WHERE d.nombre_envio IS s.nombre_envio
                    AND d.direccion_envio IS s.direccion_envio
                    AND d.ciudad_envio IS s.ciudad_envio
                    AND d.region_envio IS s.region_envio
                    AND d.codigo_postal_envio IS s.codigo_postal_envio
                    AND d.pais_envio IS s.pais_envio);
UPDATE DWA_DIM_DESTINO AS d SET pais_sk = p.pais_sk FROM DWA_DIM_PAIS p
WHERE p.pais = d.pais_envio AND d.pais_sk IS NOT p.pais_sk;

INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), '2_3_cargar_dwa.sql', 'TMP_ORDERS', 'DWA_DIM_DESTINO', accion, (SELECT count(*) FROM s_pedido), n, 0
FROM (SELECT 'ALTA' AS accion, (SELECT count(*) FROM DWA_DIM_DESTINO WHERE ingesta_alta = (SELECT ingesta FROM DQM_CONTEXTO)) AS n
      UNION ALL
      SELECT 'MODIFICACION', (SELECT count(*) FROM DWA_DIM_DESTINO WHERE ingesta_modif = (SELECT ingesta FROM DQM_CONTEXTO) AND ingesta_alta <> (SELECT ingesta FROM DQM_CONTEXTO)))
WHERE (SELECT count(*) FROM s_pedido) > 0 AND (accion = 'ALTA' OR n > 0);

-- ============================================================ 8. Hecho de pedidos
-- El pedido no tiene dimensión propia: pedido_id es una dimensión degenerada del hecho.
-- Para comparar, el pedido cargado se reconstruye con valores de negocio desde las
-- dimensiones, así la Memoria guarda "OLDWO" o "1998-01-14" y no claves subrogadas.
DROP VIEW IF EXISTS o_pedido;
CREATE TEMP VIEW o_pedido AS
SELECT CAST(f.pedido_id AS VARCHAR) AS k, c.cliente_id, e.empleado_id, t.transportista_id,
       tp.fecha AS fecha_pedido, tr.fecha AS fecha_requerida, te.fecha AS fecha_envio,
       d.nombre_envio, d.direccion_envio, d.ciudad_envio, d.region_envio, d.codigo_postal_envio, d.pais_envio, f.flete
FROM DWA_FACT_PEDIDOS f
LEFT JOIN DWA_DIM_CLIENTE c ON c.cliente_sk = f.cliente_sk
LEFT JOIN DWA_DIM_EMPLEADO e ON e.empleado_sk = f.empleado_sk
LEFT JOIN DWA_DIM_TRANSPORTISTA t ON t.transportista_sk = f.transportista_sk
LEFT JOIN DWA_DIM_TIEMPO tp ON tp.fecha_sk = f.fecha_pedido_sk
LEFT JOIN DWA_DIM_TIEMPO tr ON tr.fecha_sk = f.fecha_requerida_sk
LEFT JOIN DWA_DIM_TIEMPO te ON te.fecha_sk = f.fecha_envio_sk
LEFT JOIN DWA_DIM_DESTINO d ON d.destino_sk = f.destino_sk;

-- Valores nuevos traducidos a claves del DWA.
DROP VIEW IF EXISTS s_pedido_sk;
CREATE TEMP VIEW s_pedido_sk AS
SELECT CAST(s.k AS INTEGER) AS pedido_id, c.cliente_sk, e.empleado_sk, t.transportista_sk, d.destino_sk,
       d.pais_sk AS pais_envio_sk, coalesce(CAST(strftime('%Y%m%d', s.fecha_pedido) AS INTEGER), 0) AS fecha_pedido_sk,
       coalesce(CAST(strftime('%Y%m%d', s.fecha_requerida) AS INTEGER), 0) AS fecha_requerida_sk, coalesce(CAST(strftime('%Y%m%d', s.fecha_envio) AS INTEGER), 0) AS fecha_envio_sk, s.flete, s.k
FROM s_pedido s
LEFT JOIN DWA_DIM_CLIENTE c ON c.cliente_id = s.cliente_id
LEFT JOIN DWA_DIM_EMPLEADO e ON e.empleado_id = s.empleado_id
LEFT JOIN DWA_DIM_TRANSPORTISTA t ON t.transportista_id = s.transportista_id
LEFT JOIN DWA_DIM_DESTINO d
       ON d.nombre_envio IS s.nombre_envio AND d.direccion_envio IS s.direccion_envio
      AND d.ciudad_envio IS s.ciudad_envio AND d.region_envio IS s.region_envio
      AND d.codigo_postal_envio IS s.codigo_postal_envio AND d.pais_envio IS s.pais_envio;

INSERT INTO DWM_HISTORIA (entidad, clave, campo, valor_anterior, valor_nuevo, ingesta)
SELECT 'DWA_FACT_PEDIDOS', k, campo, valor_anterior, valor_nuevo, (SELECT ingesta FROM DQM_CONTEXTO)
FROM (
SELECT s.k AS k, 'cliente_id' AS campo, CAST(o.cliente_id AS VARCHAR) AS valor_anterior, CAST(s.cliente_id AS VARCHAR) AS valor_nuevo FROM s_pedido s JOIN o_pedido o ON o.k = s.k
WHERE CAST(s.cliente_id AS VARCHAR) IS NOT CAST(o.cliente_id AS VARCHAR)
UNION ALL SELECT s.k, 'empleado_id', CAST(o.empleado_id AS VARCHAR), CAST(s.empleado_id AS VARCHAR) FROM s_pedido s JOIN o_pedido o ON o.k = s.k
WHERE CAST(s.empleado_id AS VARCHAR) IS NOT CAST(o.empleado_id AS VARCHAR)
UNION ALL SELECT s.k, 'transportista_id', CAST(o.transportista_id AS VARCHAR), CAST(s.transportista_id AS VARCHAR) FROM s_pedido s JOIN o_pedido o ON o.k = s.k
WHERE CAST(s.transportista_id AS VARCHAR) IS NOT CAST(o.transportista_id AS VARCHAR)
UNION ALL SELECT s.k, 'fecha_pedido', CAST(o.fecha_pedido AS VARCHAR), CAST(s.fecha_pedido AS VARCHAR) FROM s_pedido s JOIN o_pedido o ON o.k = s.k
WHERE CAST(s.fecha_pedido AS VARCHAR) IS NOT CAST(o.fecha_pedido AS VARCHAR)
UNION ALL SELECT s.k, 'fecha_requerida', CAST(o.fecha_requerida AS VARCHAR), CAST(s.fecha_requerida AS VARCHAR) FROM s_pedido s JOIN o_pedido o ON o.k = s.k
WHERE CAST(s.fecha_requerida AS VARCHAR) IS NOT CAST(o.fecha_requerida AS VARCHAR)
UNION ALL SELECT s.k, 'fecha_envio', CAST(o.fecha_envio AS VARCHAR), CAST(s.fecha_envio AS VARCHAR) FROM s_pedido s JOIN o_pedido o ON o.k = s.k
WHERE CAST(s.fecha_envio AS VARCHAR) IS NOT CAST(o.fecha_envio AS VARCHAR)
UNION ALL SELECT s.k, 'nombre_envio', CAST(o.nombre_envio AS VARCHAR), CAST(s.nombre_envio AS VARCHAR) FROM s_pedido s JOIN o_pedido o ON o.k = s.k
WHERE CAST(s.nombre_envio AS VARCHAR) IS NOT CAST(o.nombre_envio AS VARCHAR)
UNION ALL SELECT s.k, 'direccion_envio', CAST(o.direccion_envio AS VARCHAR), CAST(s.direccion_envio AS VARCHAR) FROM s_pedido s JOIN o_pedido o ON o.k = s.k
WHERE CAST(s.direccion_envio AS VARCHAR) IS NOT CAST(o.direccion_envio AS VARCHAR)
UNION ALL SELECT s.k, 'ciudad_envio', CAST(o.ciudad_envio AS VARCHAR), CAST(s.ciudad_envio AS VARCHAR) FROM s_pedido s JOIN o_pedido o ON o.k = s.k
WHERE CAST(s.ciudad_envio AS VARCHAR) IS NOT CAST(o.ciudad_envio AS VARCHAR)
UNION ALL SELECT s.k, 'region_envio', CAST(o.region_envio AS VARCHAR), CAST(s.region_envio AS VARCHAR) FROM s_pedido s JOIN o_pedido o ON o.k = s.k
WHERE CAST(s.region_envio AS VARCHAR) IS NOT CAST(o.region_envio AS VARCHAR)
UNION ALL SELECT s.k, 'codigo_postal_envio', CAST(o.codigo_postal_envio AS VARCHAR), CAST(s.codigo_postal_envio AS VARCHAR) FROM s_pedido s JOIN o_pedido o ON o.k = s.k
WHERE CAST(s.codigo_postal_envio AS VARCHAR) IS NOT CAST(o.codigo_postal_envio AS VARCHAR)
UNION ALL SELECT s.k, 'pais_envio', CAST(o.pais_envio AS VARCHAR), CAST(s.pais_envio AS VARCHAR) FROM s_pedido s JOIN o_pedido o ON o.k = s.k
WHERE CAST(s.pais_envio AS VARCHAR) IS NOT CAST(o.pais_envio AS VARCHAR)
UNION ALL SELECT s.k, 'flete', CASE WHEN o.flete IS NULL THEN NULL ELSE printf('%.2f', o.flete) END, CASE WHEN s.flete IS NULL THEN NULL ELSE printf('%.2f', s.flete) END FROM s_pedido s JOIN o_pedido o ON o.k = s.k
WHERE CASE WHEN s.flete IS NULL THEN NULL ELSE printf('%.2f', s.flete) END IS NOT CASE WHEN o.flete IS NULL THEN NULL ELSE printf('%.2f', o.flete) END
) AS cambios;
UPDATE DWA_FACT_PEDIDOS AS f
SET cliente_sk = s.cliente_sk, empleado_sk = s.empleado_sk, transportista_sk = s.transportista_sk,
    destino_sk = s.destino_sk, pais_envio_sk = s.pais_envio_sk, fecha_pedido_sk = s.fecha_pedido_sk,
    fecha_requerida_sk = s.fecha_requerida_sk, fecha_envio_sk = s.fecha_envio_sk, flete = s.flete, ingesta_modif = (SELECT ingesta FROM DQM_CONTEXTO)
FROM s_pedido_sk s
WHERE f.pedido_id = s.pedido_id AND s.k IN (SELECT clave FROM DWM_HISTORIA WHERE ingesta = (SELECT ingesta FROM DQM_CONTEXTO) AND entidad = 'DWA_FACT_PEDIDOS');
INSERT INTO DWA_FACT_PEDIDOS (pedido_id, cliente_sk, empleado_sk, transportista_sk, destino_sk, pais_envio_sk,
                              fecha_pedido_sk, fecha_requerida_sk, fecha_envio_sk, flete, ingesta_alta, ingesta_modif)
SELECT pedido_id, cliente_sk, empleado_sk, transportista_sk, destino_sk, pais_envio_sk,
       fecha_pedido_sk, fecha_requerida_sk, fecha_envio_sk, flete, (SELECT ingesta FROM DQM_CONTEXTO), (SELECT ingesta FROM DQM_CONTEXTO)
FROM s_pedido_sk WHERE k NOT IN (SELECT k FROM o_pedido);

INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), '2_3_cargar_dwa.sql', 'TMP_ORDERS', 'DWA_FACT_PEDIDOS', accion, (SELECT count(*) FROM s_pedido), n, 0
FROM (SELECT 'ALTA' AS accion, (SELECT count(*) FROM DWA_FACT_PEDIDOS WHERE ingesta_alta = (SELECT ingesta FROM DQM_CONTEXTO)) AS n
      UNION ALL
      SELECT 'MODIFICACION', (SELECT count(*) FROM DWA_FACT_PEDIDOS WHERE ingesta_modif = (SELECT ingesta FROM DQM_CONTEXTO) AND ingesta_alta <> (SELECT ingesta FROM DQM_CONTEXTO)))
WHERE (SELECT count(*) FROM s_pedido) > 0 AND (accion = 'ALTA' OR n > 0);

-- ============================================================ 9. Hecho de ventas
DROP VIEW IF EXISTS s_venta;
CREATE TEMP VIEW s_venta AS
SELECT CAST(orderID AS VARCHAR) || '|' || CAST(productID AS VARCHAR) AS k,
       unitPrice AS precio_unitario, quantity AS cantidad, discount AS descuento
FROM TMP_ORDER_DETAILS WHERE 'order_details' IN (SELECT tabla FROM V_INTEGRA);
DROP VIEW IF EXISTS o_venta;
CREATE TEMP VIEW o_venta AS
SELECT CAST(f.pedido_id AS VARCHAR) || '|' || CAST(pr.producto_id AS VARCHAR) AS k,
       f.precio_unitario, f.cantidad, f.descuento
FROM DWA_FACT_VENTAS f
JOIN DWA_DIM_PRODUCTO pr ON pr.producto_sk = f.producto_sk;

INSERT INTO DWM_HISTORIA (entidad, clave, campo, valor_anterior, valor_nuevo, ingesta)
SELECT 'DWA_FACT_VENTAS', k, campo, valor_anterior, valor_nuevo, (SELECT ingesta FROM DQM_CONTEXTO)
FROM (
SELECT s.k AS k, 'precio_unitario' AS campo, CASE WHEN o.precio_unitario IS NULL THEN NULL ELSE printf('%.2f', o.precio_unitario) END AS valor_anterior, CASE WHEN s.precio_unitario IS NULL THEN NULL ELSE printf('%.2f', s.precio_unitario) END AS valor_nuevo FROM s_venta s JOIN o_venta o ON o.k = s.k
WHERE CASE WHEN s.precio_unitario IS NULL THEN NULL ELSE printf('%.2f', s.precio_unitario) END IS NOT CASE WHEN o.precio_unitario IS NULL THEN NULL ELSE printf('%.2f', o.precio_unitario) END
UNION ALL SELECT s.k, 'cantidad', CAST(o.cantidad AS VARCHAR), CAST(s.cantidad AS VARCHAR) FROM s_venta s JOIN o_venta o ON o.k = s.k
WHERE CAST(s.cantidad AS VARCHAR) IS NOT CAST(o.cantidad AS VARCHAR)
UNION ALL SELECT s.k, 'descuento', CASE WHEN o.descuento IS NULL THEN NULL ELSE printf('%.2f', o.descuento) END, CASE WHEN s.descuento IS NULL THEN NULL ELSE printf('%.2f', s.descuento) END FROM s_venta s JOIN o_venta o ON o.k = s.k
WHERE CASE WHEN s.descuento IS NULL THEN NULL ELSE printf('%.2f', s.descuento) END IS NOT CASE WHEN o.descuento IS NULL THEN NULL ELSE printf('%.2f', o.descuento) END
) AS cambios;
UPDATE DWA_FACT_VENTAS AS f
SET precio_unitario = s.precio_unitario, cantidad = s.cantidad, descuento = s.descuento, ingesta_modif = (SELECT ingesta FROM DQM_CONTEXTO)
FROM s_venta s, DWA_DIM_PRODUCTO pr
WHERE pr.producto_sk = f.producto_sk
  AND CAST(f.pedido_id AS VARCHAR) || '|' || CAST(pr.producto_id AS VARCHAR) = s.k
  AND s.k IN (SELECT clave FROM DWM_HISTORIA WHERE ingesta = (SELECT ingesta FROM DQM_CONTEXTO) AND entidad = 'DWA_FACT_VENTAS');
-- La línea entra solo si su pedido ya está en el hecho de pedidos.
INSERT INTO DWA_FACT_VENTAS (pedido_id, producto_sk, precio_unitario, cantidad, descuento, ingesta_alta, ingesta_modif)
SELECT pe.pedido_id, pr.producto_sk, s.precio_unitario, s.cantidad, s.descuento, (SELECT ingesta FROM DQM_CONTEXTO), (SELECT ingesta FROM DQM_CONTEXTO)
FROM s_venta s
JOIN DWA_FACT_PEDIDOS pe ON CAST(pe.pedido_id AS VARCHAR) = substr(s.k, 1, instr(s.k, '|') - 1)
JOIN DWA_DIM_PRODUCTO pr ON CAST(pr.producto_id AS VARCHAR) = substr(s.k, instr(s.k, '|') + 1)
WHERE s.k NOT IN (SELECT k FROM o_venta);

INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), '2_3_cargar_dwa.sql', 'TMP_ORDER_DETAILS', 'DWA_FACT_VENTAS', accion, (SELECT count(*) FROM s_venta), n, 0
FROM (SELECT 'ALTA' AS accion, (SELECT count(*) FROM DWA_FACT_VENTAS WHERE ingesta_alta = (SELECT ingesta FROM DQM_CONTEXTO)) AS n
      UNION ALL
      SELECT 'MODIFICACION', (SELECT count(*) FROM DWA_FACT_VENTAS WHERE ingesta_modif = (SELECT ingesta FROM DQM_CONTEXTO) AND ingesta_alta <> (SELECT ingesta FROM DQM_CONTEXTO)))
WHERE (SELECT count(*) FROM s_venta) > 0 AND (accion = 'ALTA' OR n > 0);
-- Una línea cuyo pedido o producto no está en el DWA no entra al hecho: queda rechazada y
-- registrada, en lugar de perderse en el JOIN (con estos datos son 0).
INSERT INTO DQM_ERRORES (ingesta, proposito, tabla, fila, campo, valor, tipo_control, regla)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), 'filtro', 'order_details', NULL, 'orderID|productID', s.k, 'RI_INTEGRACION', 'pedido y producto en el DWA'
FROM s_venta s
WHERE s.k NOT IN (SELECT CAST(f.pedido_id AS VARCHAR) || '|' || CAST(p.producto_id AS VARCHAR)
                  FROM DWA_FACT_VENTAS f JOIN DWA_DIM_PRODUCTO p ON p.producto_sk = f.producto_sk);
UPDATE DQM_PROCESOS
SET filas_rechazadas = (SELECT count(*) FROM DQM_ERRORES WHERE ingesta = (SELECT ingesta FROM DQM_CONTEXTO) AND tabla = 'order_details'
                        AND tipo_control = 'RI_INTEGRACION' AND proposito = 'filtro')
WHERE ingesta = (SELECT ingesta FROM DQM_CONTEXTO) AND destino = 'DWA_FACT_VENTAS' AND accion = 'ALTA';
-- Las claves de la cabecera se copian del hecho de pedidos a todas sus líneas, así un
-- pedido modificado (otro cliente, otra fecha, otro destino) arrastra a sus líneas (paso 9g).
UPDATE DWA_FACT_VENTAS AS f
SET cliente_sk = pe.cliente_sk, empleado_sk = pe.empleado_sk, transportista_sk = pe.transportista_sk,
    destino_sk = pe.destino_sk, pais_envio_sk = pe.pais_envio_sk, fecha_pedido_sk = pe.fecha_pedido_sk,
    fecha_envio_sk = pe.fecha_envio_sk
FROM DWA_FACT_PEDIDOS pe
WHERE pe.pedido_id = f.pedido_id;

-- ============================================================ 10. Bajas
-- Baja lógica desde TXT_BAJAS (bajas.csv de la ingesta, opcional). La baja vale si la tabla
-- es una de las cinco con campo activo y la clave ya está en el DWA; si no, queda en
-- DQM_ERRORES y no se aplica. Un pedido dado de baja conserva sus líneas en el hecho
-- (la historia no se borra), pero sale del DP01 y de los totales del cliente.
DROP VIEW IF EXISTS s_baja;
CREATE TEMP VIEW s_baja AS
SELECT b.fila, lower(trim(b.tabla)) AS tabla, trim(b.clave) AS clave,
       CASE lower(trim(b.tabla)) WHEN 'shippers' THEN 'DWA_DIM_TRANSPORTISTA' WHEN 'employees' THEN 'DWA_DIM_EMPLEADO'
            WHEN 'products' THEN 'DWA_DIM_PRODUCTO' WHEN 'customers' THEN 'DWA_DIM_CLIENTE'
            WHEN 'orders' THEN 'DWA_FACT_PEDIDOS' END AS entidad,
       EXISTS (SELECT 1 FROM V_CLAVES_DWA k WHERE k.tabla = lower(trim(b.tabla)) AND k.valor = trim(b.clave)) AS existe
FROM TXT_BAJAS b;

INSERT INTO DQM_CONTROLES (ingesta, proposito, tabla, campo, tipo_control, regla, evaluadas, errores, pct_error)
SELECT * FROM (
    SELECT (SELECT ingesta FROM DQM_CONTEXTO), 'filtro', 'bajas', 'clave', 'BAJA', 'tabla con baja lógica y clave existente en el DWA', count(*) AS evaluadas,
           count(*) FILTER (WHERE entidad IS NULL OR NOT existe),
           round(100.0 * count(*) FILTER (WHERE entidad IS NULL OR NOT existe) / count(*), 2)
    FROM s_baja) AS r
WHERE r.evaluadas > 0;
INSERT INTO DQM_ERRORES (ingesta, proposito, tabla, fila, campo, valor, tipo_control, regla)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), 'filtro', tabla, fila, 'clave', clave, 'BAJA', 'tabla con baja lógica y clave existente en el DWA'
FROM s_baja WHERE entidad IS NULL OR NOT existe;

DROP VIEW IF EXISTS s_baja_ok;
CREATE TEMP VIEW s_baja_ok AS
SELECT entidad, clave FROM s_baja WHERE entidad IS NOT NULL AND existe;

INSERT INTO DWM_HISTORIA (entidad, clave, campo, valor_anterior, valor_nuevo, ingesta)
SELECT b.entidad, b.clave, 'activo', 'true', 'false', (SELECT ingesta FROM DQM_CONTEXTO)
FROM s_baja_ok b
WHERE (b.entidad = 'DWA_DIM_TRANSPORTISTA' AND b.clave IN (SELECT CAST(transportista_id AS VARCHAR) FROM DWA_DIM_TRANSPORTISTA WHERE activo))
   OR (b.entidad = 'DWA_DIM_EMPLEADO' AND b.clave IN (SELECT CAST(empleado_id AS VARCHAR) FROM DWA_DIM_EMPLEADO WHERE activo))
   OR (b.entidad = 'DWA_DIM_PRODUCTO' AND b.clave IN (SELECT CAST(producto_id AS VARCHAR) FROM DWA_DIM_PRODUCTO WHERE activo))
   OR (b.entidad = 'DWA_DIM_CLIENTE' AND b.clave IN (SELECT cliente_id FROM DWA_DIM_CLIENTE WHERE activo))
   OR (b.entidad = 'DWA_FACT_PEDIDOS' AND b.clave IN (SELECT CAST(pedido_id AS VARCHAR) FROM DWA_FACT_PEDIDOS WHERE activo));

UPDATE DWA_DIM_TRANSPORTISTA SET activo = 0, ingesta_modif = (SELECT ingesta FROM DQM_CONTEXTO) WHERE activo
  AND CAST(transportista_id AS VARCHAR) IN (SELECT clave FROM s_baja_ok WHERE entidad = 'DWA_DIM_TRANSPORTISTA');
UPDATE DWA_DIM_EMPLEADO SET activo = 0, ingesta_modif = (SELECT ingesta FROM DQM_CONTEXTO) WHERE activo
  AND CAST(empleado_id AS VARCHAR) IN (SELECT clave FROM s_baja_ok WHERE entidad = 'DWA_DIM_EMPLEADO');
UPDATE DWA_DIM_PRODUCTO SET activo = 0, ingesta_modif = (SELECT ingesta FROM DQM_CONTEXTO) WHERE activo
  AND CAST(producto_id AS VARCHAR) IN (SELECT clave FROM s_baja_ok WHERE entidad = 'DWA_DIM_PRODUCTO');
UPDATE DWA_DIM_CLIENTE SET activo = 0, ingesta_modif = (SELECT ingesta FROM DQM_CONTEXTO) WHERE activo
  AND cliente_id IN (SELECT clave FROM s_baja_ok WHERE entidad = 'DWA_DIM_CLIENTE');
UPDATE DWA_FACT_PEDIDOS SET activo = 0, ingesta_modif = (SELECT ingesta FROM DQM_CONTEXTO) WHERE activo
  AND CAST(pedido_id AS VARCHAR) IN (SELECT clave FROM s_baja_ok WHERE entidad = 'DWA_FACT_PEDIDOS');

INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), '2_3_cargar_dwa.sql', 'TXT_BAJAS', 'DWA_* (activo)', 'BAJA',
       (SELECT count(*) FROM s_baja), (SELECT count(*) FROM s_baja_ok), (SELECT count(*) FROM s_baja) - (SELECT count(*) FROM s_baja_ok);

-- ============================================================ Huella de la Memoria
INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), '2_3_cargar_dwa.sql', 'DWA_DIM_*, DWA_FACT_PEDIDOS, DWA_FACT_VENTAS', 'DWM_HISTORIA', 'ALTA', NULL, count(*), 0
FROM DWM_HISTORIA WHERE ingesta = (SELECT ingesta FROM DQM_CONTEXTO);

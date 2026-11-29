-- Etapa: 2 · Ingeniería (paso 8c) y 3 · Actualización (pasos 9c, 9f, 9h)
-- Descripción: Carga el DWA desde las TMP_ aceptadas en orden de prevalencia (tiempo, país, transportista, empleado, producto, cliente, destino, hecho de pedidos, hecho de ventas): altas, modificaciones y bajas con historia en DWM_HISTORIA y huella en DQM_PROCESOS.

-- Mismo script para la carga inicial y para la actualización: para cada entidad se
-- arma la vista s_<entidad> con los valores nuevos (k = clave de negocio), se
-- comparan campo por campo contra el DWA, los cambios van a la Memoria, se
-- actualizan las filas cambiadas y se dan de alta las claves nuevas.

-- dif(nueva, vieja): un registro por campo cuyo valor cambió entre dos vistas con columna k.
CREATE OR REPLACE MACRO dif(nueva, vieja) AS TABLE
SELECT n.k, n.campo, nullif(o.valor, '<NULL>') AS valor_anterior, nullif(n.valor, '<NULL>') AS valor_nuevo
FROM (UNPIVOT (SELECT k, coalesce(CAST(COLUMNS(* EXCLUDE (k)) AS VARCHAR), '<NULL>') FROM query_table(nueva))
      ON COLUMNS(* EXCLUDE (k)) INTO NAME campo VALUE valor) n
JOIN (UNPIVOT (SELECT k, coalesce(CAST(COLUMNS(* EXCLUDE (k)) AS VARCHAR), '<NULL>') FROM query_table(vieja))
      ON COLUMNS(* EXCLUDE (k)) INTO NAME campo VALUE valor) o
  USING (k, campo)
WHERE n.valor <> o.valor;

CREATE OR REPLACE MACRO ctx() AS (SELECT ingesta FROM DQM_CONTEXTO);
CREATE OR REPLACE MACRO pais_std(p) AS coalesce((SELECT pais_estandar FROM MET_PAISES WHERE pais_origen = p), p);
CREATE OR REPLACE MACRO fecha_sk(f) AS coalesce(CAST(strftime(f, '%Y%m%d') AS INTEGER), 0);

-- huella(origen, destino, vista): filas leídas de la vista s_, altas y modificaciones en el destino.
CREATE OR REPLACE MACRO huella(origen, destino, vista) AS TABLE
SELECT ctx() AS ingesta, '22_cargar_dwa.sql' AS script, origen, destino, accion,
       (SELECT count(*) FROM query_table(vista)) AS leidas, n AS escritas, 0 AS rechazadas
FROM (SELECT 'ALTA' AS accion, count(*) FILTER (WHERE ingesta_alta = ctx()) AS n FROM query_table(destino)
      UNION ALL
      SELECT 'MODIFICACION', count(*) FILTER (WHERE ingesta_modif = ctx() AND ingesta_alta <> ctx()) FROM query_table(destino))
WHERE (SELECT count(*) FROM query_table(vista)) > 0 AND (accion = 'ALTA' OR n > 0);

-- ============================================================ 1. Tiempo
INSERT INTO DWA_DIM_TIEMPO
SELECT CAST(strftime(d, '%Y%m%d') AS INTEGER), d, year(d), quarter(d), month(d),
       ['enero','febrero','marzo','abril','mayo','junio','julio','agosto','septiembre','octubre','noviembre','diciembre'][month(d)],
       day(d), isodow(d), ['lunes','martes','miércoles','jueves','viernes','sábado','domingo'][isodow(d)], isodow(d) >= 6
FROM (SELECT CAST(range AS DATE) AS d FROM range(DATE '1996-01-01', DATE '1999-01-01', INTERVAL 1 DAY))
WHERE NOT EXISTS (SELECT 1 FROM DWA_DIM_TIEMPO);
INSERT INTO DWA_DIM_TIEMPO (fecha_sk, nombre_mes, nombre_dia)
SELECT 0, 'desconocida', 'desconocida' WHERE NOT EXISTS (SELECT 1 FROM DWA_DIM_TIEMPO WHERE fecha_sk = 0);

INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
SELECT ctx(), '22_cargar_dwa.sql', 'calendario 1996-1998', 'DWA_DIM_TIEMPO', 'ALTA', count(*), count(*), 0
FROM DWA_DIM_TIEMPO WHERE ctx() = 1;

-- ============================================================ 2. País
-- Países estándar que aparecen en clientes, proveedores, empleados y envíos.
INSERT INTO DWA_DIM_PAIS (pais, ingesta_alta)
SELECT DISTINCT p, ctx() FROM (
              SELECT pais_std(country) p FROM TMP_CUSTOMERS WHERE integra('customers')
    UNION ALL SELECT pais_std(country) FROM TMP_SUPPLIERS WHERE integra('suppliers')
    UNION ALL SELECT pais_std(country) FROM TMP_EMPLOYEES WHERE integra('employees')
    UNION ALL SELECT pais_std(shipCountry) FROM TMP_ORDERS WHERE integra('orders'))
WHERE p IS NOT NULL AND p NOT IN (SELECT pais FROM DWA_DIM_PAIS);

INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
SELECT ctx(), '22_cargar_dwa.sql', 'TMP_CUSTOMERS, TMP_SUPPLIERS, TMP_EMPLOYEES, TMP_ORDERS', 'DWA_DIM_PAIS', 'ALTA',
       NULL, count(*), 0
FROM DWA_DIM_PAIS WHERE ingesta_alta = ctx();

-- ============================================================ 3. Transportista
CREATE OR REPLACE TEMP VIEW s_transportista AS
SELECT CAST(shipperid AS VARCHAR) AS k, companyname AS nombre, phone AS telefono
FROM TMP_SHIPPERS WHERE integra('shippers');
CREATE OR REPLACE TEMP VIEW o_transportista AS
SELECT CAST(transportista_id AS VARCHAR) AS k, nombre, telefono FROM DWA_DIM_TRANSPORTISTA;

INSERT INTO DWM_HISTORIA (entidad, clave, campo, valor_anterior, valor_nuevo, ingesta)
SELECT 'DWA_DIM_TRANSPORTISTA', k, campo, valor_anterior, valor_nuevo, ctx() FROM dif('s_transportista', 'o_transportista');
UPDATE DWA_DIM_TRANSPORTISTA d SET nombre = s.nombre, telefono = s.telefono, ingesta_modif = ctx()
FROM s_transportista s
WHERE CAST(d.transportista_id AS VARCHAR) = s.k
  AND s.k IN (SELECT clave FROM DWM_HISTORIA WHERE ingesta = ctx() AND entidad = 'DWA_DIM_TRANSPORTISTA');
INSERT INTO DWA_DIM_TRANSPORTISTA (transportista_id, nombre, telefono, ingesta_alta, ingesta_modif)
SELECT CAST(k AS INTEGER), nombre, telefono, ctx(), ctx() FROM s_transportista
WHERE k NOT IN (SELECT k FROM o_transportista);

INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
SELECT * FROM huella('TMP_SHIPPERS', 'DWA_DIM_TRANSPORTISTA', 's_transportista');
-- ============================================================ 4. Empleado
CREATE OR REPLACE TEMP VIEW s_empleado AS
SELECT CAST(employeeID AS VARCHAR) AS k, lastName AS apellido, firstName AS nombre, title AS cargo,
       CAST(birthDate AS DATE) AS fecha_nacimiento, CAST(hireDate AS DATE) AS fecha_ingreso, city AS ciudad,
       pais_std(country) AS pais, reportsTo AS jefe_id
FROM TMP_EMPLOYEES WHERE integra('employees');
CREATE OR REPLACE TEMP VIEW o_empleado AS
SELECT CAST(empleado_id AS VARCHAR) AS k, apellido, nombre, cargo, fecha_nacimiento, fecha_ingreso, ciudad, pais, jefe_id
FROM DWA_DIM_EMPLEADO;

INSERT INTO DWM_HISTORIA (entidad, clave, campo, valor_anterior, valor_nuevo, ingesta)
SELECT 'DWA_DIM_EMPLEADO', k, campo, valor_anterior, valor_nuevo, ctx() FROM dif('s_empleado', 'o_empleado');
UPDATE DWA_DIM_EMPLEADO d
SET apellido = s.apellido, nombre = s.nombre, cargo = s.cargo, fecha_nacimiento = s.fecha_nacimiento,
    fecha_ingreso = s.fecha_ingreso, ciudad = s.ciudad, pais = s.pais, jefe_id = s.jefe_id, ingesta_modif = ctx()
FROM s_empleado s
WHERE CAST(d.empleado_id AS VARCHAR) = s.k
  AND s.k IN (SELECT clave FROM DWM_HISTORIA WHERE ingesta = ctx() AND entidad = 'DWA_DIM_EMPLEADO');
INSERT INTO DWA_DIM_EMPLEADO (empleado_id, apellido, nombre, cargo, fecha_nacimiento, fecha_ingreso, ciudad, pais,
                              jefe_id, ingesta_alta, ingesta_modif)
SELECT CAST(k AS INTEGER), apellido, nombre, cargo, fecha_nacimiento, fecha_ingreso, ciudad, pais, jefe_id, ctx(), ctx()
FROM s_empleado WHERE k NOT IN (SELECT k FROM o_empleado);

INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
SELECT * FROM huella('TMP_EMPLOYEES', 'DWA_DIM_EMPLEADO', 's_empleado');
-- ============================================================ 5. Producto
-- Categoría y proveedor: los de esta ingesta o, si no vinieron, los ya cargados.
CREATE OR REPLACE TEMP VIEW s_producto AS
WITH cat AS (
    SELECT categoryID AS id, categoryName AS nombre FROM TMP_CATEGORIES WHERE integra('categories')
    UNION SELECT DISTINCT categoria_id, categoria FROM DWA_DIM_PRODUCTO
    WHERE categoria_id NOT IN (SELECT categoryID FROM TMP_CATEGORIES)
),
prov AS (
    SELECT supplierID AS id, companyName AS nombre, pais_std(country) AS pais FROM TMP_SUPPLIERS WHERE integra('suppliers')
    UNION SELECT DISTINCT proveedor_id, proveedor, pais_proveedor FROM DWA_DIM_PRODUCTO
    WHERE proveedor_id NOT IN (SELECT supplierID FROM TMP_SUPPLIERS)
)
SELECT CAST(p.productID AS VARCHAR) AS k, p.productName AS nombre, p.categoryID AS categoria_id, cat.nombre AS categoria,
       p.supplierID AS proveedor_id, prov.nombre AS proveedor, prov.pais AS pais_proveedor,
       p.quantityPerUnit AS cantidad_por_unidad, p.unitPrice AS precio_lista, p.discontinued AS discontinuado
FROM TMP_PRODUCTS p
LEFT JOIN cat ON cat.id = p.categoryID
LEFT JOIN prov ON prov.id = p.supplierID
WHERE integra('products');
CREATE OR REPLACE TEMP VIEW o_producto AS
SELECT CAST(producto_id AS VARCHAR) AS k, nombre, categoria_id, categoria, proveedor_id, proveedor, pais_proveedor,
       cantidad_por_unidad, precio_lista, discontinuado
FROM DWA_DIM_PRODUCTO;

INSERT INTO DWM_HISTORIA (entidad, clave, campo, valor_anterior, valor_nuevo, ingesta)
SELECT 'DWA_DIM_PRODUCTO', k, campo, valor_anterior, valor_nuevo, ctx() FROM dif('s_producto', 'o_producto');
UPDATE DWA_DIM_PRODUCTO d
SET nombre = s.nombre, categoria_id = s.categoria_id, categoria = s.categoria, proveedor_id = s.proveedor_id,
    proveedor = s.proveedor, pais_proveedor = s.pais_proveedor, cantidad_por_unidad = s.cantidad_por_unidad,
    precio_lista = s.precio_lista, discontinuado = s.discontinuado, ingesta_modif = ctx()
FROM s_producto s
WHERE CAST(d.producto_id AS VARCHAR) = s.k
  AND s.k IN (SELECT clave FROM DWM_HISTORIA WHERE ingesta = ctx() AND entidad = 'DWA_DIM_PRODUCTO');
INSERT INTO DWA_DIM_PRODUCTO (producto_id, nombre, categoria_id, categoria, proveedor_id, proveedor, pais_proveedor,
                              cantidad_por_unidad, precio_lista, discontinuado, ingesta_alta, ingesta_modif)
SELECT CAST(k AS INTEGER), nombre, categoria_id, categoria, proveedor_id, proveedor, pais_proveedor,
       cantidad_por_unidad, precio_lista, discontinuado, ctx(), ctx()
FROM s_producto WHERE k NOT IN (SELECT k FROM o_producto);

INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
SELECT * FROM huella('TMP_PRODUCTS', 'DWA_DIM_PRODUCTO', 's_producto');
-- ============================================================ 6. Cliente
CREATE OR REPLACE TEMP VIEW s_cliente AS
SELECT customerID AS k, companyName AS empresa, contactName AS contacto, contactTitle AS cargo_contacto,
       address AS direccion, city AS ciudad, region, postalCode AS codigo_postal, pais_std(country) AS pais,
       phone AS telefono
FROM TMP_CUSTOMERS WHERE integra('customers');
CREATE OR REPLACE TEMP VIEW o_cliente AS
SELECT cliente_id AS k, empresa, contacto, cargo_contacto, direccion, ciudad, region, codigo_postal, pais, telefono
FROM DWA_DIM_CLIENTE;

-- Aviso de coherencia: la novedad cambia la ciudad pero conserva el código postal (ALFKI y
-- ANATR en la Ingesta2). No hay otra fuente para decidir cuál es el dato correcto: la novedad
-- manda y la incoherencia queda informada. No bloquea.
INSERT INTO DQM_ERRORES (ingesta, momento, tabla, fila, campo, valor, tipo_control, regla)
SELECT ctx(), 'aviso', 'customers', NULL, 'city', s.k, 'COHERENCIA',
       'cambia la ciudad (' || o.ciudad || ' → ' || s.ciudad || ') y conserva el código postal ' || s.codigo_postal
FROM s_cliente s JOIN o_cliente o USING (k)
WHERE s.ciudad IS DISTINCT FROM o.ciudad AND s.codigo_postal IS NOT DISTINCT FROM o.codigo_postal;
INSERT INTO DQM_ERRORES (ingesta, momento, tabla, fila, campo, valor, tipo_control, regla)
SELECT ctx(), 'aviso', 'customers', NULL, 'companyName', s.k, 'COHERENCIA',
       'cambia la razón social (' || o.empresa || ' → ' || s.empresa || ') y conserva contacto, dirección y teléfono'
FROM s_cliente s JOIN o_cliente o USING (k)
WHERE s.empresa IS DISTINCT FROM o.empresa AND s.contacto IS NOT DISTINCT FROM o.contacto
  AND s.direccion IS NOT DISTINCT FROM o.direccion AND s.telefono IS NOT DISTINCT FROM o.telefono;
INSERT INTO DQM_CONTROLES (ingesta, momento, tabla, campo, tipo_control, regla, evaluadas, errores, pct_error)
SELECT ctx(), 'aviso', 'customers', 'city', 'COHERENCIA', 'ciudad nueva con el mismo código postal',
       count(*), count(*) FILTER (WHERE s.ciudad IS DISTINCT FROM o.ciudad AND s.codigo_postal IS NOT DISTINCT FROM o.codigo_postal),
       round(100.0 * count(*) FILTER (WHERE s.ciudad IS DISTINCT FROM o.ciudad AND s.codigo_postal IS NOT DISTINCT FROM o.codigo_postal) / count(*), 2)
FROM s_cliente s JOIN o_cliente o USING (k) HAVING count(*) > 0;

INSERT INTO DWM_HISTORIA (entidad, clave, campo, valor_anterior, valor_nuevo, ingesta)
SELECT 'DWA_DIM_CLIENTE', k, campo, valor_anterior, valor_nuevo, ctx() FROM dif('s_cliente', 'o_cliente');
UPDATE DWA_DIM_CLIENTE d
SET empresa = s.empresa, contacto = s.contacto, cargo_contacto = s.cargo_contacto, direccion = s.direccion,
    ciudad = s.ciudad, region = s.region, codigo_postal = s.codigo_postal, pais = s.pais, telefono = s.telefono,
    ingesta_modif = ctx()
FROM s_cliente s
WHERE d.cliente_id = s.k
  AND s.k IN (SELECT clave FROM DWM_HISTORIA WHERE ingesta = ctx() AND entidad = 'DWA_DIM_CLIENTE');
INSERT INTO DWA_DIM_CLIENTE (cliente_id, empresa, contacto, cargo_contacto, direccion, ciudad, region, codigo_postal,
                             pais, telefono, ingesta_alta, ingesta_modif)
SELECT k, empresa, contacto, cargo_contacto, direccion, ciudad, region, codigo_postal, pais, telefono, ctx(), ctx()
FROM s_cliente WHERE k NOT IN (SELECT k FROM o_cliente);
INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
SELECT * FROM huella('TMP_CUSTOMERS', 'DWA_DIM_CLIENTE', 's_cliente');
UPDATE DWA_DIM_CLIENTE d SET pais_sk = p.pais_sk FROM DWA_DIM_PAIS p
WHERE p.pais = d.pais AND d.pais_sk IS DISTINCT FROM p.pais_sk;

-- ============================================================ 7. Destino
-- Valores nuevos del pedido, con los datos de negocio tal como vienen (k = orderID).
CREATE OR REPLACE TEMP VIEW s_pedido AS
SELECT CAST(orderID AS VARCHAR) AS k, customerID AS cliente_id, employeeID AS empleado_id, shipVia AS transportista_id,
       CAST(orderDate AS DATE) AS fecha_pedido, CAST(requiredDate AS DATE) AS fecha_requerida,
       CAST(shippedDate AS DATE) AS fecha_envio, shipName AS nombre_envio,
       shipAddress AS direccion_envio, shipCity AS ciudad_envio, shipRegion AS region_envio,
       shipPostalCode AS codigo_postal_envio, pais_std(shipCountry) AS pais_envio, freight AS flete
FROM TMP_ORDERS WHERE integra('orders');

-- Un destino por combinación distinta de los seis campos de envío (los nulos cuentan como iguales).
INSERT INTO DWA_DIM_DESTINO (nombre_envio, direccion_envio, ciudad_envio, region_envio, codigo_postal_envio,
                             pais_envio, ingesta_alta, ingesta_modif)
SELECT DISTINCT nombre_envio, direccion_envio, ciudad_envio, region_envio, codigo_postal_envio, pais_envio, ctx(), ctx()
FROM s_pedido s
WHERE NOT EXISTS (SELECT 1 FROM DWA_DIM_DESTINO d
                  WHERE d.nombre_envio IS NOT DISTINCT FROM s.nombre_envio
                    AND d.direccion_envio IS NOT DISTINCT FROM s.direccion_envio
                    AND d.ciudad_envio IS NOT DISTINCT FROM s.ciudad_envio
                    AND d.region_envio IS NOT DISTINCT FROM s.region_envio
                    AND d.codigo_postal_envio IS NOT DISTINCT FROM s.codigo_postal_envio
                    AND d.pais_envio IS NOT DISTINCT FROM s.pais_envio);
UPDATE DWA_DIM_DESTINO d SET pais_sk = p.pais_sk FROM DWA_DIM_PAIS p
WHERE p.pais = d.pais_envio AND d.pais_sk IS DISTINCT FROM p.pais_sk;

INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
SELECT * FROM huella('TMP_ORDERS', 'DWA_DIM_DESTINO', 's_pedido');

-- ============================================================ 8. Hecho de pedidos
-- El pedido no tiene dimensión propia: pedido_id es una dimensión degenerada del hecho.
-- Para comparar, el pedido cargado se reconstruye con valores de negocio desde las
-- dimensiones, así la Memoria guarda "OLDWO" o "1998-01-14" y no claves subrogadas.
CREATE OR REPLACE TEMP VIEW o_pedido AS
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
CREATE OR REPLACE TEMP VIEW s_pedido_sk AS
SELECT CAST(s.k AS INTEGER) AS pedido_id, c.cliente_sk, e.empleado_sk, t.transportista_sk, d.destino_sk,
       d.pais_sk AS pais_envio_sk, fecha_sk(s.fecha_pedido) AS fecha_pedido_sk,
       fecha_sk(s.fecha_requerida) AS fecha_requerida_sk, fecha_sk(s.fecha_envio) AS fecha_envio_sk, s.flete, s.k
FROM s_pedido s
LEFT JOIN DWA_DIM_CLIENTE c ON c.cliente_id = s.cliente_id
LEFT JOIN DWA_DIM_EMPLEADO e ON e.empleado_id = s.empleado_id
LEFT JOIN DWA_DIM_TRANSPORTISTA t ON t.transportista_id = s.transportista_id
LEFT JOIN DWA_DIM_DESTINO d
       ON d.nombre_envio IS NOT DISTINCT FROM s.nombre_envio AND d.direccion_envio IS NOT DISTINCT FROM s.direccion_envio
      AND d.ciudad_envio IS NOT DISTINCT FROM s.ciudad_envio AND d.region_envio IS NOT DISTINCT FROM s.region_envio
      AND d.codigo_postal_envio IS NOT DISTINCT FROM s.codigo_postal_envio AND d.pais_envio IS NOT DISTINCT FROM s.pais_envio;

INSERT INTO DWM_HISTORIA (entidad, clave, campo, valor_anterior, valor_nuevo, ingesta)
SELECT 'DWA_FACT_PEDIDOS', k, campo, valor_anterior, valor_nuevo, ctx() FROM dif('s_pedido', 'o_pedido');
UPDATE DWA_FACT_PEDIDOS f
SET cliente_sk = s.cliente_sk, empleado_sk = s.empleado_sk, transportista_sk = s.transportista_sk,
    destino_sk = s.destino_sk, pais_envio_sk = s.pais_envio_sk, fecha_pedido_sk = s.fecha_pedido_sk,
    fecha_requerida_sk = s.fecha_requerida_sk, fecha_envio_sk = s.fecha_envio_sk, flete = s.flete, ingesta_modif = ctx()
FROM s_pedido_sk s
WHERE f.pedido_id = s.pedido_id
  AND s.k IN (SELECT clave FROM DWM_HISTORIA WHERE ingesta = ctx() AND entidad = 'DWA_FACT_PEDIDOS');
INSERT INTO DWA_FACT_PEDIDOS (pedido_id, cliente_sk, empleado_sk, transportista_sk, destino_sk, pais_envio_sk,
                              fecha_pedido_sk, fecha_requerida_sk, fecha_envio_sk, flete, ingesta_alta, ingesta_modif)
SELECT pedido_id, cliente_sk, empleado_sk, transportista_sk, destino_sk, pais_envio_sk,
       fecha_pedido_sk, fecha_requerida_sk, fecha_envio_sk, flete, ctx(), ctx()
FROM s_pedido_sk WHERE k NOT IN (SELECT k FROM o_pedido);

INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
SELECT * FROM huella('TMP_ORDERS', 'DWA_FACT_PEDIDOS', 's_pedido');

-- ============================================================ 9. Hecho de ventas
CREATE OR REPLACE TEMP VIEW s_venta AS
SELECT CAST(orderID AS VARCHAR) || '|' || CAST(productID AS VARCHAR) AS k,
       unitPrice AS precio_unitario, quantity AS cantidad, discount AS descuento
FROM TMP_ORDER_DETAILS WHERE integra('order_details');
CREATE OR REPLACE TEMP VIEW o_venta AS
SELECT CAST(f.pedido_id AS VARCHAR) || '|' || CAST(pr.producto_id AS VARCHAR) AS k,
       f.precio_unitario, f.cantidad, f.descuento
FROM DWA_FACT_VENTAS f
JOIN DWA_DIM_PRODUCTO pr ON pr.producto_sk = f.producto_sk;

INSERT INTO DWM_HISTORIA (entidad, clave, campo, valor_anterior, valor_nuevo, ingesta)
SELECT 'DWA_FACT_VENTAS', k, campo, valor_anterior, valor_nuevo, ctx() FROM dif('s_venta', 'o_venta');
UPDATE DWA_FACT_VENTAS f
SET precio_unitario = s.precio_unitario, cantidad = s.cantidad, descuento = s.descuento, ingesta_modif = ctx()
FROM s_venta s, DWA_DIM_PRODUCTO pr
WHERE pr.producto_sk = f.producto_sk
  AND CAST(f.pedido_id AS VARCHAR) || '|' || CAST(pr.producto_id AS VARCHAR) = s.k
  AND s.k IN (SELECT clave FROM DWM_HISTORIA WHERE ingesta = ctx() AND entidad = 'DWA_FACT_VENTAS');
-- La línea entra solo si su pedido ya está en el hecho de pedidos.
INSERT INTO DWA_FACT_VENTAS (pedido_id, producto_sk, precio_unitario, cantidad, descuento, ingesta_alta, ingesta_modif)
SELECT pe.pedido_id, pr.producto_sk, s.precio_unitario, s.cantidad, s.descuento, ctx(), ctx()
FROM s_venta s
JOIN DWA_FACT_PEDIDOS pe ON CAST(pe.pedido_id AS VARCHAR) = split_part(s.k, '|', 1)
JOIN DWA_DIM_PRODUCTO pr ON CAST(pr.producto_id AS VARCHAR) = split_part(s.k, '|', 2)
WHERE s.k NOT IN (SELECT k FROM o_venta);

INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
SELECT * FROM huella('TMP_ORDER_DETAILS', 'DWA_FACT_VENTAS', 's_venta');
-- Una línea cuyo pedido o producto no está en el DWA no entra al hecho: queda rechazada y
-- registrada, en lugar de perderse en el JOIN (con estos datos son 0).
INSERT INTO DQM_ERRORES (ingesta, momento, tabla, fila, campo, valor, tipo_control, regla)
SELECT ctx(), 'despues', 'order_details', NULL, 'orderID|productID', s.k, 'RI_INTEGRACION', 'pedido y producto en el DWA'
FROM s_venta s
WHERE s.k NOT IN (SELECT CAST(f.pedido_id AS VARCHAR) || '|' || CAST(p.producto_id AS VARCHAR)
                  FROM DWA_FACT_VENTAS f JOIN DWA_DIM_PRODUCTO p USING (producto_sk));
UPDATE DQM_PROCESOS
SET filas_rechazadas = (SELECT count(*) FROM DQM_ERRORES WHERE ingesta = ctx() AND tabla = 'order_details'
                        AND tipo_control = 'RI_INTEGRACION' AND momento = 'despues')
WHERE ingesta = ctx() AND destino = 'DWA_FACT_VENTAS' AND accion = 'ALTA';
-- Las claves de la cabecera se copian del hecho de pedidos a todas sus líneas, así un
-- pedido modificado (otro cliente, otra fecha, otro destino) arrastra a sus líneas (paso 9g).
UPDATE DWA_FACT_VENTAS f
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
CREATE OR REPLACE TEMP VIEW s_baja AS
SELECT b.fila, lower(trim(b.tabla)) AS tabla, trim(b.clave) AS clave,
       CASE lower(trim(b.tabla)) WHEN 'shippers' THEN 'DWA_DIM_TRANSPORTISTA' WHEN 'employees' THEN 'DWA_DIM_EMPLEADO'
            WHEN 'products' THEN 'DWA_DIM_PRODUCTO' WHEN 'customers' THEN 'DWA_DIM_CLIENTE'
            WHEN 'orders' THEN 'DWA_FACT_PEDIDOS' END AS entidad,
       EXISTS (SELECT 1 FROM V_CLAVES_DWA k WHERE k.tabla = lower(trim(b.tabla)) AND k.valor = trim(b.clave)) AS existe
FROM TXT_BAJAS b;

INSERT INTO DQM_CONTROLES (ingesta, momento, tabla, campo, tipo_control, regla, evaluadas, errores, pct_error)
SELECT ctx(), 'antes', 'bajas', 'clave', 'BAJA', 'tabla con baja lógica y clave existente en el DWA', count(*),
       count(*) FILTER (WHERE entidad IS NULL OR NOT existe),
       round(100.0 * count(*) FILTER (WHERE entidad IS NULL OR NOT existe) / count(*), 2)
FROM s_baja HAVING count(*) > 0;
INSERT INTO DQM_ERRORES (ingesta, momento, tabla, fila, campo, valor, tipo_control, regla)
SELECT ctx(), 'antes', tabla, fila, 'clave', clave, 'BAJA', 'tabla con baja lógica y clave existente en el DWA'
FROM s_baja WHERE entidad IS NULL OR NOT existe;

CREATE OR REPLACE TEMP VIEW s_baja_ok AS SELECT entidad, clave FROM s_baja WHERE entidad IS NOT NULL AND existe;

INSERT INTO DWM_HISTORIA (entidad, clave, campo, valor_anterior, valor_nuevo, ingesta)
SELECT b.entidad, b.clave, 'activo', 'true', 'false', ctx()
FROM s_baja_ok b
WHERE (b.entidad = 'DWA_DIM_TRANSPORTISTA' AND b.clave IN (SELECT CAST(transportista_id AS VARCHAR) FROM DWA_DIM_TRANSPORTISTA WHERE activo))
   OR (b.entidad = 'DWA_DIM_EMPLEADO' AND b.clave IN (SELECT CAST(empleado_id AS VARCHAR) FROM DWA_DIM_EMPLEADO WHERE activo))
   OR (b.entidad = 'DWA_DIM_PRODUCTO' AND b.clave IN (SELECT CAST(producto_id AS VARCHAR) FROM DWA_DIM_PRODUCTO WHERE activo))
   OR (b.entidad = 'DWA_DIM_CLIENTE' AND b.clave IN (SELECT cliente_id FROM DWA_DIM_CLIENTE WHERE activo))
   OR (b.entidad = 'DWA_FACT_PEDIDOS' AND b.clave IN (SELECT CAST(pedido_id AS VARCHAR) FROM DWA_FACT_PEDIDOS WHERE activo));

UPDATE DWA_DIM_TRANSPORTISTA SET activo = false, ingesta_modif = ctx() WHERE activo
  AND CAST(transportista_id AS VARCHAR) IN (SELECT clave FROM s_baja_ok WHERE entidad = 'DWA_DIM_TRANSPORTISTA');
UPDATE DWA_DIM_EMPLEADO SET activo = false, ingesta_modif = ctx() WHERE activo
  AND CAST(empleado_id AS VARCHAR) IN (SELECT clave FROM s_baja_ok WHERE entidad = 'DWA_DIM_EMPLEADO');
UPDATE DWA_DIM_PRODUCTO SET activo = false, ingesta_modif = ctx() WHERE activo
  AND CAST(producto_id AS VARCHAR) IN (SELECT clave FROM s_baja_ok WHERE entidad = 'DWA_DIM_PRODUCTO');
UPDATE DWA_DIM_CLIENTE SET activo = false, ingesta_modif = ctx() WHERE activo
  AND cliente_id IN (SELECT clave FROM s_baja_ok WHERE entidad = 'DWA_DIM_CLIENTE');
UPDATE DWA_FACT_PEDIDOS SET activo = false, ingesta_modif = ctx() WHERE activo
  AND CAST(pedido_id AS VARCHAR) IN (SELECT clave FROM s_baja_ok WHERE entidad = 'DWA_FACT_PEDIDOS');

INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
SELECT ctx(), '22_cargar_dwa.sql', 'TXT_BAJAS', 'DWA_* (activo)', 'BAJA',
       (SELECT count(*) FROM s_baja), (SELECT count(*) FROM s_baja_ok), (SELECT count(*) FROM s_baja) - (SELECT count(*) FROM s_baja_ok);

-- ============================================================ Huella de la Memoria
INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
SELECT ctx(), '22_cargar_dwa.sql', 'DWA_DIM_*, DWA_FACT_PEDIDOS, DWA_FACT_VENTAS', 'DWM_HISTORIA', 'ALTA', NULL, count(*), 0
FROM DWM_HISTORIA WHERE ingesta = ctx();

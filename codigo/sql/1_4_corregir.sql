-- Etapa: 1 · Adquisición (pasos 3d y 9e, recomendación 19)
-- Descripción: Corrige en las TXT_ los errores con regla documentada (fecha centinela, sinónimo de país, cero perdido del código postal, cliente identificable por los datos de envío, dirección corrida recuperable desde los pedidos, espacios dobles, región recuperable por ciudad, razón social y dirección que no coinciden con todos los pedidos del cliente) y registra cada corrección en DQM_CORRECCIONES.

-- Clave de negocio de cada fila, para que la corrección sea legible.
DROP VIEW IF EXISTS V_CLAVE_FILA;
CREATE VIEW V_CLAVE_FILA AS
SELECT tabla, fila, group_concat(valor_limpio, '|') AS clave
FROM (SELECT tabla, fila, campo, valor_limpio FROM TXT_VALORES WHERE es_pk ORDER BY tabla, fila, campo)
GROUP BY tabla, fila;

-- R1 · FECHA_CENTINELA. '1900-00-00' no es una fecha (no existe el día 0):
-- es la marca de "sin fecha" del sistema de origen. Se corrige a NULL (desconocida).
INSERT INTO DQM_CORRECCIONES (ingesta, tabla, fila, clave, campo, regla, valor_anterior, valor_nuevo, evidencia)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), e.tabla, e.fila, k.clave, e.campo, 'FECHA_CENTINELA', e.valor, NULL,
       'fecha 1900-00-00 inexistente: centinela de fecha desconocida'
FROM V_ERRORES e LEFT JOIN V_CLAVE_FILA k USING (tabla, fila)
WHERE e.tipo_control = 'FORMATO' AND e.valor LIKE '1900-00-00%';

-- R2 · PAIS_SINONIMO. El país viene con un nombre alternativo registrado en MET_PAISES (MX → Mexico).
INSERT INTO DQM_CORRECCIONES (ingesta, tabla, fila, clave, campo, regla, valor_anterior, valor_nuevo, evidencia)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), e.tabla, e.fila, k.clave, e.campo, 'PAIS_SINONIMO', e.valor, mp.pais_estandar,
       'sinónimo registrado en MET_PAISES'
FROM V_ERRORES e
JOIN MET_PAISES mp ON mp.pais_origen = trim(e.valor)
LEFT JOIN V_CLAVE_FILA k USING (tabla, fila)
WHERE e.tipo_control = 'DOMINIO' AND e.regla = 'PAIS';

-- R3 · CP_CERO. Código postal de 4 dígitos en un país de 5: el origen lo guardó como número
-- y perdió el cero inicial (confirmado por la Ingesta2 para ANATR: 5021 → 05021).
INSERT INTO DQM_CORRECCIONES (ingesta, tabla, fila, clave, campo, regla, valor_anterior, valor_nuevo, evidencia)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), e.tabla, e.fila, k.clave, e.campo, 'CP_CERO', e.valor, '0' || trim(e.valor),
       'código postal de 4 dígitos en país de 5 dígitos'
FROM V_ERRORES e LEFT JOIN V_CLAVE_FILA k USING (tabla, fila)
WHERE e.tipo_control = 'DOMINIO' AND e.regla = 'CP5' AND trim(e.valor) GLOB '[0-9][0-9][0-9][0-9]';

-- R4 · CLIENTE_POR_ENVIO. Pedido con un cliente inexistente cuyos datos de envío (nombre,
-- dirección y ciudad) coinciden con un único cliente conocido: se asigna ese cliente.
INSERT INTO DQM_CORRECCIONES (ingesta, tabla, fila, clave, campo, regla, valor_anterior, valor_nuevo, evidencia)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), e.tabla, e.fila, k.clave, e.campo, 'CLIENTE_POR_ENVIO', e.valor, min(c.cliente_id),
       'shipName, shipAddress y shipCity coinciden con el cliente ' || min(c.cliente_id)
FROM V_ERRORES e
JOIN TXT_ORDERS o ON o.fila = e.fila
JOIN V_CLIENTES_REF c ON c.empresa = o.shipName AND c.direccion = o.shipAddress AND c.ciudad = o.shipCity
LEFT JOIN V_CLAVE_FILA k ON k.tabla = e.tabla AND k.fila = e.fila
WHERE e.tipo_control = 'RI_TXT' AND e.tabla = 'orders' AND e.campo = 'customerID'
GROUP BY e.tabla, e.fila, k.clave, e.campo, e.valor
HAVING count(DISTINCT c.cliente_id) = 1;

-- R5 · DIRECCION_POR_ENVIO. Ciudad que empieza con dígitos: la exportación quitó una coma de
-- la dirección ("Rua da Panificadora, 12") y el número pasó a la ciudad. Si todos los pedidos
-- del cliente envían a una misma dirección y ciudad, se toman de ahí (dirección y ciudad).
INSERT INTO DQM_CORRECCIONES (ingesta, tabla, fila, clave, campo, regla, valor_anterior, valor_nuevo, evidencia)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), 'customers', x.fila, k.clave, v.campo, 'DIRECCION_POR_ENVIO',
       CASE v.campo WHEN 'city' THEN x.ciudad ELSE x.direccion END,
       CASE v.campo WHEN 'city' THEN x.ciudad_envio ELSE x.direccion_envio END,
       x.pedidos || ' pedidos del cliente envían a ' || x.direccion_envio || ', ' || x.ciudad_envio
FROM (SELECT e.fila, cu.address AS direccion, cu.city AS ciudad, min(trim(o.shipAddress)) AS direccion_envio,
             min(trim(o.shipCity)) AS ciudad_envio, count(*) AS pedidos
      FROM V_ERRORES e
      JOIN TXT_CUSTOMERS cu ON cu.fila = e.fila
      JOIN TXT_ORDERS o ON o.customerID = cu.customerID
      WHERE e.tabla = 'customers' AND e.campo = 'city' AND e.regla = 'CIUDAD'
      GROUP BY e.fila, cu.address, cu.city
      HAVING count(DISTINCT trim(o.shipAddress)) = 1 AND count(DISTINCT trim(o.shipCity)) = 1) x
CROSS JOIN (SELECT 'city' AS campo UNION ALL SELECT 'address') v
LEFT JOIN V_CLAVE_FILA k ON k.tabla = 'customers' AND k.fila = x.fila;

-- R6 · ESPACIOS_DOBLES. Espacios repetidos dentro de un texto: se dejan en uno.
INSERT INTO DQM_CORRECCIONES (ingesta, tabla, fila, clave, campo, regla, valor_anterior, valor_nuevo, evidencia)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), e.tabla, e.fila, k.clave, e.campo, 'ESPACIOS_DOBLES', e.valor,
       replace(replace(replace(trim(e.valor), '  ', ' '), '  ', ' '), '  ', ' '), 'espacios repetidos dentro del texto'
FROM V_ERRORES e LEFT JOIN V_CLAVE_FILA k USING (tabla, fila)
WHERE e.tipo_control = 'TEXTO' AND e.regla = 'sin espacios dobles';

-- R7 · REGION_POR_CIUDAD. Región faltante en una fila cuya ciudad y país tienen una única
-- región en las demás filas (clientes, proveedores, empleados, envíos).
INSERT INTO DQM_CORRECCIONES (ingesta, tabla, fila, clave, campo, regla, valor_anterior, valor_nuevo, evidencia)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), e.tabla, e.fila, k.clave, e.campo, 'REGION_POR_CIUDAD', e.valor, r.region,
       'las demás filas de ' || u.ciudad || ' (' || u.pais || ') tienen región ' || r.region
FROM V_ERRORES e
JOIN V_UBICACION u ON u.tabla = e.tabla AND u.fila = e.fila
JOIN V_REGION_CIUDAD r ON r.ciudad = u.ciudad AND r.pais = u.pais
LEFT JOIN V_CLAVE_FILA k ON k.tabla = e.tabla AND k.fila = e.fila
WHERE e.tipo_control = 'COMPLETITUD';

-- R8 · EMPRESA_POR_ENVIO y R9 · DIRECCION_PERMUTADA. La razón social o la dirección del
-- cliente no coincide con lo que dicen todos sus pedidos (V_COHERENCIA_CLIENTE): se toma el
-- valor de los pedidos ("Blondesddsl" → "Blondel"; "67C Araquil" → "C/ Araquil 67").
INSERT INTO DQM_CORRECCIONES (ingesta, tabla, fila, clave, campo, regla, valor_anterior, valor_nuevo, evidencia)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), 'customers', h.fila, k.clave, h.campo,
       CASE h.campo WHEN 'companyName' THEN 'EMPRESA_POR_ENVIO' ELSE 'DIRECCION_PERMUTADA' END,
       h.valor, h.referencia,
       'los ' || h.pedidos || ' pedidos del cliente dicen ' || h.referencia
FROM V_COHERENCIA_CLIENTE h
LEFT JOIN V_CLAVE_FILA k ON k.tabla = 'customers' AND k.fila = h.fila;

-- Aplicación: cada campo corregible toma el valor nuevo de su corrección de esta ingesta.
CREATE TEMP VIEW c AS
SELECT * FROM DQM_CORRECCIONES WHERE ingesta = (SELECT ingesta FROM DQM_CONTEXTO);

UPDATE TXT_ORDERS AS t SET orderDate = c.valor_nuevo FROM c WHERE c.tabla = 'orders' AND c.campo = 'orderDate' AND c.fila = t.fila;
UPDATE TXT_ORDERS AS t SET requiredDate = c.valor_nuevo FROM c WHERE c.tabla = 'orders' AND c.campo = 'requiredDate' AND c.fila = t.fila;
UPDATE TXT_ORDERS AS t SET shippedDate = c.valor_nuevo FROM c WHERE c.tabla = 'orders' AND c.campo = 'shippedDate' AND c.fila = t.fila;
UPDATE TXT_ORDERS AS t SET shipCountry = c.valor_nuevo FROM c WHERE c.tabla = 'orders' AND c.campo = 'shipCountry' AND c.fila = t.fila;
UPDATE TXT_ORDERS AS t SET shipPostalCode = c.valor_nuevo FROM c WHERE c.tabla = 'orders' AND c.campo = 'shipPostalCode' AND c.fila = t.fila;
UPDATE TXT_ORDERS AS t SET customerID = c.valor_nuevo FROM c WHERE c.tabla = 'orders' AND c.campo = 'customerID' AND c.fila = t.fila;
UPDATE TXT_CUSTOMERS AS t SET country = c.valor_nuevo FROM c WHERE c.tabla = 'customers' AND c.campo = 'country' AND c.fila = t.fila;
UPDATE TXT_CUSTOMERS AS t SET postalCode = c.valor_nuevo FROM c WHERE c.tabla = 'customers' AND c.campo = 'postalCode' AND c.fila = t.fila;
UPDATE TXT_CUSTOMERS AS t SET companyName = c.valor_nuevo FROM c WHERE c.tabla = 'customers' AND c.campo = 'companyName' AND c.fila = t.fila;
UPDATE TXT_CUSTOMERS AS t SET address = c.valor_nuevo FROM c WHERE c.tabla = 'customers' AND c.campo = 'address' AND c.fila = t.fila;
UPDATE TXT_CUSTOMERS AS t SET city = c.valor_nuevo FROM c WHERE c.tabla = 'customers' AND c.campo = 'city' AND c.fila = t.fila;
UPDATE TXT_CUSTOMERS AS t SET region = c.valor_nuevo FROM c WHERE c.tabla = 'customers' AND c.campo = 'region' AND c.fila = t.fila;
UPDATE TXT_ORDERS AS t SET shipName = c.valor_nuevo FROM c WHERE c.tabla = 'orders' AND c.campo = 'shipName' AND c.fila = t.fila;
UPDATE TXT_ORDERS AS t SET shipAddress = c.valor_nuevo FROM c WHERE c.tabla = 'orders' AND c.campo = 'shipAddress' AND c.fila = t.fila;
UPDATE TXT_ORDERS AS t SET shipRegion = c.valor_nuevo FROM c WHERE c.tabla = 'orders' AND c.campo = 'shipRegion' AND c.fila = t.fila;
UPDATE TXT_SUPPLIERS AS t SET companyName = c.valor_nuevo FROM c WHERE c.tabla = 'suppliers' AND c.campo = 'companyName' AND c.fila = t.fila;
UPDATE TXT_SUPPLIERS AS t SET address = c.valor_nuevo FROM c WHERE c.tabla = 'suppliers' AND c.campo = 'address' AND c.fila = t.fila;
UPDATE TXT_SUPPLIERS AS t SET region = c.valor_nuevo FROM c WHERE c.tabla = 'suppliers' AND c.campo = 'region' AND c.fila = t.fila;
UPDATE TXT_EMPLOYEES AS t SET region = c.valor_nuevo FROM c WHERE c.tabla = 'employees' AND c.campo = 'region' AND c.fila = t.fila;
UPDATE TXT_EMPLOYEES AS t SET notes = c.valor_nuevo FROM c WHERE c.tabla = 'employees' AND c.campo = 'notes' AND c.fila = t.fila;
UPDATE TXT_PRODUCTS AS t SET productName = c.valor_nuevo FROM c WHERE c.tabla = 'products' AND c.campo = 'productName' AND c.fila = t.fila;
UPDATE TXT_PRODUCTS AS t SET quantityPerUnit = c.valor_nuevo FROM c WHERE c.tabla = 'products' AND c.campo = 'quantityPerUnit' AND c.fila = t.fila;
UPDATE TXT_SUPPLIERS AS t SET country = c.valor_nuevo FROM c WHERE c.tabla = 'suppliers' AND c.campo = 'country' AND c.fila = t.fila;
UPDATE TXT_SUPPLIERS AS t SET postalCode = c.valor_nuevo FROM c WHERE c.tabla = 'suppliers' AND c.campo = 'postalCode' AND c.fila = t.fila;
UPDATE TXT_EMPLOYEES AS t SET country = c.valor_nuevo FROM c WHERE c.tabla = 'employees' AND c.campo = 'country' AND c.fila = t.fila;
UPDATE TXT_EMPLOYEES AS t SET postalCode = c.valor_nuevo FROM c WHERE c.tabla = 'employees' AND c.campo = 'postalCode' AND c.fila = t.fila;
UPDATE TXT_EMPLOYEES AS t SET birthDate = c.valor_nuevo FROM c WHERE c.tabla = 'employees' AND c.campo = 'birthDate' AND c.fila = t.fila;
UPDATE TXT_EMPLOYEES AS t SET hireDate = c.valor_nuevo FROM c WHERE c.tabla = 'employees' AND c.campo = 'hireDate' AND c.fila = t.fila;

DROP VIEW c;

INSERT INTO MET_DESCRIPCIONES (tabla, campo, capa, descripcion)
SELECT 'V_CLAVE_FILA', '*', 'DQM', 'Clave de negocio de cada fila de las TXT_'
WHERE NOT EXISTS (SELECT 1 FROM MET_DESCRIPCIONES m WHERE m.tabla = 'V_CLAVE_FILA' AND m.campo = '*');

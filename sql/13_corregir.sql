-- Etapa: 1 · Adquisición (pasos 3d y 9e, recomendación 19)
-- Descripción: Corrige en las TXT_ los errores con regla documentada (fecha centinela, sinónimo de país, cero perdido del código postal, cliente identificable por los datos de envío) y registra cada corrección en DQM_CORRECCIONES.

-- Clave de negocio de cada fila, para que la corrección sea legible.
CREATE OR REPLACE VIEW V_CLAVE_FILA AS
SELECT tabla, fila, string_agg(valor_limpio, '|' ORDER BY campo) AS clave
FROM V_TXT_TIPADO WHERE es_pk GROUP BY tabla, fila;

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
SELECT (SELECT ingesta FROM DQM_CONTEXTO), e.tabla, e.fila, k.clave, e.campo, 'CP_CERO', e.valor, lpad(trim(e.valor), 5, '0'),
       'código postal de 4 dígitos en país de 5 dígitos'
FROM V_ERRORES e LEFT JOIN V_CLAVE_FILA k USING (tabla, fila)
WHERE e.tipo_control = 'DOMINIO' AND e.regla = 'CP5' AND regexp_full_match(trim(e.valor), '[0-9]{4}');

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

-- Aplicación: cada campo corregible toma el valor nuevo de su corrección de esta ingesta.
CREATE OR REPLACE TEMP VIEW c AS
SELECT * FROM DQM_CORRECCIONES WHERE ingesta = (SELECT ingesta FROM DQM_CONTEXTO);

UPDATE TXT_ORDERS t SET orderDate = c.valor_nuevo FROM c WHERE c.tabla = 'orders' AND c.campo = 'orderDate' AND c.fila = t.fila;
UPDATE TXT_ORDERS t SET requiredDate = c.valor_nuevo FROM c WHERE c.tabla = 'orders' AND c.campo = 'requiredDate' AND c.fila = t.fila;
UPDATE TXT_ORDERS t SET shippedDate = c.valor_nuevo FROM c WHERE c.tabla = 'orders' AND c.campo = 'shippedDate' AND c.fila = t.fila;
UPDATE TXT_ORDERS t SET shipCountry = c.valor_nuevo FROM c WHERE c.tabla = 'orders' AND c.campo = 'shipCountry' AND c.fila = t.fila;
UPDATE TXT_ORDERS t SET shipPostalCode = c.valor_nuevo FROM c WHERE c.tabla = 'orders' AND c.campo = 'shipPostalCode' AND c.fila = t.fila;
UPDATE TXT_ORDERS t SET customerID = c.valor_nuevo FROM c WHERE c.tabla = 'orders' AND c.campo = 'customerID' AND c.fila = t.fila;
UPDATE TXT_CUSTOMERS t SET country = c.valor_nuevo FROM c WHERE c.tabla = 'customers' AND c.campo = 'country' AND c.fila = t.fila;
UPDATE TXT_CUSTOMERS t SET postalCode = c.valor_nuevo FROM c WHERE c.tabla = 'customers' AND c.campo = 'postalCode' AND c.fila = t.fila;
UPDATE TXT_SUPPLIERS t SET country = c.valor_nuevo FROM c WHERE c.tabla = 'suppliers' AND c.campo = 'country' AND c.fila = t.fila;
UPDATE TXT_SUPPLIERS t SET postalCode = c.valor_nuevo FROM c WHERE c.tabla = 'suppliers' AND c.campo = 'postalCode' AND c.fila = t.fila;
UPDATE TXT_EMPLOYEES t SET country = c.valor_nuevo FROM c WHERE c.tabla = 'employees' AND c.campo = 'country' AND c.fila = t.fila;
UPDATE TXT_EMPLOYEES t SET postalCode = c.valor_nuevo FROM c WHERE c.tabla = 'employees' AND c.campo = 'postalCode' AND c.fila = t.fila;
UPDATE TXT_EMPLOYEES t SET birthDate = c.valor_nuevo FROM c WHERE c.tabla = 'employees' AND c.campo = 'birthDate' AND c.fila = t.fila;
UPDATE TXT_EMPLOYEES t SET hireDate = c.valor_nuevo FROM c WHERE c.tabla = 'employees' AND c.campo = 'hireDate' AND c.fila = t.fila;

DROP VIEW c;

INSERT INTO MET_DESCRIPCIONES
SELECT * FROM (VALUES ('V_CLAVE_FILA','*','DQM','Clave de negocio de cada fila de las TXT_')) t(a, b, c, d)
WHERE NOT EXISTS (SELECT 1 FROM MET_DESCRIPCIONES m WHERE m.tabla = t.a AND m.campo = t.b);

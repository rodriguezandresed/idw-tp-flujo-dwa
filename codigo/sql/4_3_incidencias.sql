-- Etapa: 4 · Publicación (paso 13)
-- Descripción: Arma DQM_INCIDENCIAS para avisar a cada área dueña del dato qué corregir o revisar en su sistema: correcciones aplicadas en el DWA, avisos, filas rechazadas y datos que faltan en el DWA. El área sale de MET_RESPONSABLES.

DELETE FROM DQM_INCIDENCIAS WHERE ingesta = (SELECT ingesta FROM DQM_CONTEXTO);

-- Qué significa cada regla de corrección para el área: el problema y qué hacer si el DWA quedó sin dato.
DROP VIEW IF EXISTS i_regla;
CREATE TEMP VIEW i_regla (regla, problema, accion_sin_dato) AS VALUES
('FECHA_CENTINELA', 'Fecha 1900-00-00 inexistente', 'Cargar la fecha real del pedido'),
('PAIS_SINONIMO', 'País cargado como código en lugar del nombre', NULL),
('CP_CERO', 'Código postal sin el cero inicial', NULL),
('CLIENTE_POR_ENVIO', 'Pedido con un cliente que no existe', NULL),
('DIRECCION_POR_ENVIO', 'Dirección corrida a la ciudad', NULL),
('ESPACIOS_DOBLES', 'Espacios dobles en el texto', NULL),
('REGION_POR_CIUDAD', 'Región vacía', NULL),
('EMPRESA_POR_ENVIO', 'Razón social distinta a la de todos sus pedidos', NULL),
('DIRECCION_PERMUTADA', 'Dirección con las partes desordenadas', NULL),
('SCORE_FUERA_DOMINIO', 'Fila duplicada con score fuera de 1 a 5', NULL),
('CARACTER_CORRUPTO', 'Texto con caracteres ilegibles', 'Reenviar el valor con la codificación correcta');

-- 1) Cada corrección: el DWA ya tiene el valor bueno; el origen todavía no.
INSERT INTO DQM_INCIDENCIAS (ingesta, area, estado, origen, tabla_origen, clave, campo, valor_origen, valor_dwa, problema, accion, evidencia)
SELECT c.ingesta, r.area,
       CASE WHEN c.valor_nuevo IS NULL THEN 'Falta el dato' ELSE 'Corregido en el DWA' END,
       'correccion', c.tabla, c.clave, c.campo, c.valor_anterior, c.valor_nuevo,
       coalesce(g.problema, c.regla),
       CASE WHEN c.valor_nuevo IS NULL THEN coalesce(g.accion_sin_dato, 'Cargar el valor real')
            WHEN c.valor_nuevo = '(fila eliminada)' THEN 'Eliminar la fila en el origen'
            ELSE 'Reemplazar en el origen por el valor del DWA' END,
       c.evidencia
FROM DQM_CORRECCIONES c
JOIN MET_RESPONSABLES r ON r.tabla_origen = c.tabla
LEFT JOIN i_regla g ON g.regla = c.regla
WHERE c.ingesta = (SELECT ingesta FROM DQM_CONTEXTO);

-- 2) Avisos, filas que siguen con error después de corregir y bajas que no se aplicaron.
INSERT INTO DQM_INCIDENCIAS (ingesta, area, estado, origen, tabla_origen, clave, campo, valor_origen, valor_dwa, problema, accion, evidencia)
SELECT e.ingesta, r.area,
       CASE WHEN e.proposito = 'informativo' THEN 'A verificar' ELSE 'Rechazado' END,
       'error', e.tabla,
       CASE WHEN e.tipo_control = 'COMPARACION' THEN substr(e.valor, 1, instr(e.valor || ' ', ' ') - 1) ELSE e.valor END,
       e.campo, CASE WHEN e.proposito = 'informativo' THEN NULL ELSE e.valor END, NULL,
       e.tipo_control || ': ' || e.regla,
       CASE WHEN e.tipo_control = 'COMPARACION' THEN 'Confirmar si el pedido existe: reenviarlo con sus datos o darlo de baja'
            WHEN e.proposito = 'informativo' AND e.campo = 'city' THEN 'Confirmar el código postal de la dirección nueva'
            WHEN e.proposito = 'informativo' AND e.campo = 'companyName' THEN 'Confirmar si es un cambio de razón social o un error de carga'
            WHEN e.proposito = 'informativo' THEN 'Revisar el dato en el origen'
            WHEN e.tipo_control = 'BAJA' THEN 'Revisar la baja: la tabla no admite baja o la clave no existe'
            ELSE 'Corregir y reenviar la fila: no entró al DWA' END,
       CASE WHEN e.fila IS NULL THEN NULL ELSE 'fila ' || e.fila || ' del archivo' END
FROM DQM_ERRORES e
JOIN MET_RESPONSABLES r ON r.tabla_origen = e.tabla
WHERE e.ingesta = (SELECT ingesta FROM DQM_CONTEXTO) AND e.proposito <> 'diagnostico';

-- 3) Datos que faltan en el DWA y ninguna fuente trae: score de clientes y datos de world-data de los
-- países del DWA. Las vistas V_SCORE_FALTANTE y V_PAIS_FALTANTE están vacías hasta la Ingesta2 (3_4 y 3_5).
INSERT INTO DQM_INCIDENCIAS (ingesta, area, estado, origen, tabla_origen, clave, campo, valor_origen, valor_dwa, problema, accion, evidencia)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), r.area, 'Falta el dato', 'faltante', 'customers_score',
       f.cliente_id, 'score', NULL, NULL, 'Cliente sin fila en customers_score', 'Enviar el score del cliente',
       'ningún otro dato del DWA determina el score'
FROM V_SCORE_FALTANTE f JOIN MET_RESPONSABLES r ON r.tabla_origen = 'customers_score';

INSERT INTO DQM_INCIDENCIAS (ingesta, area, estado, origen, tabla_origen, clave, campo, valor_origen, valor_dwa, problema, accion, evidencia)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), r.area, 'Falta el dato', 'faltante', 'world_data',
       f.pais, f.campo, NULL, NULL, 'Dato vacío en world-data para un país del DWA', 'Completar el dato en el archivo',
       'la celda llega vacía en el origen'
FROM V_PAIS_FALTANTE f
JOIN MET_RESPONSABLES r ON r.tabla_origen = 'world_data'
  -- Un dato que ya anuló una corrección (carácter ilegible) no se repite (incluyendo países renombrados vía MET_PAISES).
WHERE NOT EXISTS (SELECT 1 FROM DQM_INCIDENCIAS i
                  WHERE i.ingesta = (SELECT ingesta FROM DQM_CONTEXTO)
                    AND i.tabla_origen = 'world_data'
                    AND i.campo = f.campo
                    AND (i.clave = f.pais
                         OR EXISTS (SELECT 1 FROM MET_PAISES m
                                    WHERE m.pais_estandar = f.pais AND m.pais_world = i.clave)));

DROP VIEW i_regla;

INSERT INTO DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas)
SELECT (SELECT ingesta FROM DQM_CONTEXTO), '4_3_incidencias.sql',
       'DQM_CORRECCIONES, DQM_ERRORES, DWA_DIM_CLIENTE, DWA_DIM_PAIS, MET_RESPONSABLES', 'DQM_INCIDENCIAS', 'PUBLICACION',
       NULL, (SELECT count(*) FROM DQM_INCIDENCIAS WHERE ingesta = (SELECT ingesta FROM DQM_CONTEXTO)), 0;

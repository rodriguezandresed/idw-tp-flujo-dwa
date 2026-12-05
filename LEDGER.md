# LEDGER · TP Flujo de datos en un DWA (IDW)

Registro del TP: hallazgos verificados, decisiones, tests de aceptación y pasos.
Se revisa con Andrés **antes de escribir código**. Las decisiones cerradas no se
vuelven a consultar; lo no verificado queda marcado como tal.

Leyenda: `[ ]` pendiente · `[x]` hecho · `[?]` decisión abierta (a revisar juntos).

---

## 1. Archivos

| Archivo | Qué es |
|---|---|
| `IDW 2026 - TP Flujo DWA-2d.pdf` | Consigna (no se modifica) |
| `tableros.bat` / `tableros.sh` | Lanzador: crea/reutiliza `.venv`, instala dependencias si faltan, crea la base si falta y abre los tableros (`rehacer` la vuelve a crear) |
| `empaquetar.py` | Arma `entrega-idw.zip` con la misma estructura de carpetas (acepta `--sin-chequeo-pdf` en máquinas sin R) |
| `Flujo de datos en un DWA.pdf` | Presentación de 10 minutos para la exposición en clase |
| `codigo/Datos-20261119/` | CSV de Ingesta1 e Ingesta2 y el DER de origen |
| `codigo/run.py` | Orquestador: corre `sql/` en orden sobre `dwa.sqlite` (desde cero), baja los CSV de `MET_ARCHIVOS` a `TXT_`, registra `DQM_LOG` y `MET_SCRIPTS` |
| `codigo/sql/*.sql` | Un script por tarea, nombrado etapa_paso (`1_4_corregir.sql`); cabecera `-- Etapa:` y `-- Descripción:` |
| `codigo/tests.py` | Tests de aceptación de §5 |
| `codigo/tablero/` | Tableros Streamlit: `app.py` (navegación), `estilo.py` (diseño común), `ventas.py` (DP01, paso 13a), `calidad.py` e `incidencias.py` (DQM, paso 13b); tema en `codigo/.streamlit/config.toml` |
| `codigo/requirements.txt` | Dependencias directas de los tableros (`streamlit==1.65.0`, `altair`, `pandas`, `pydeck`; SQLite viene con Python) |
| `codigo/dwa.sqlite` | Generada por `run.py` (no se versiona); se abre con SQLiteStudio |
| `codigo/verificacion.py` / `.sql` | Arman `verificacion.sqlite` (copia de `dwa.sqlite` con los CSV originales como `CSV_*`/`CSV2_*`) y las consultas que comprueban cada cláusula de la consigna en SQLiteStudio |
| `informe/` | `informe-idw.Rmd` / `.pdf`, `figuras.py` y las figuras, `revisar_entrega.py` |
| `LEDGER.md` | Este archivo |

Cómo correr: `tableros.bat` (o `./tableros.sh`) para los tableros. Paso a paso, desde `codigo/`:

```
pip install -r requirements.txt
python run.py
python tests.py
streamlit run tablero/app.py
```

Informe, desde `informe/`: `python figuras.py`, knitear `informe-idw.Rmd`, `python revisar_entrega.py`. Entrega: `python empaquetar.py` desde `tp/`.

---

## 2. Decisiones tomadas

| Decisión | Valor |
|---|---|
| Equipo | Catalano, Ulises · Maceo, Marcos · Rodríguez, Andrés (19/11/2026) |
| Cohorte | 2026 CABA |
| Motor | **DuckDB** (19/11/2026), en lugar del SQLite recomendado *(decisión histórica: reemplazada el 01/12/2026 por **SQLite** / `dwa.sqlite`, ver fila final de esta tabla)*. Python `duckdb` 1.5.6 instalado en esa etapa |
| Repo | `tp/` es un repo git propio; el repo de la materia lo ignora |
| Errores de datos | **Corregir, no rechazar** (19/11/2026): detectar, registrar en DQM y corregir en SQL sobre `TXT_` con regla documentada (§3b). Aplica D10, D11, D12 y D12b |
| Pedidos 11078 a 11080 (D9) | **Cargar con fecha NULL y que Ingesta2 los modifique** (19/11/2026), con la historia en Memoria |
| Resto de §4 | **Aprobadas** D1 a D8 y D13 a D16 tal como están en §4 (19/11/2026) |
| Claves subrogadas (D5, cambio) | **UUID v7** (`uuidv7()`) en dimensiones y `DWM_HISTORIA` (19/11/2026, pedido de Andrés). Excepciones: `DWA_DIM_TIEMPO` usa clave inteligente `AAAAMMDD` (0 = desconocida), y los ids de `DQM_LOG` y `DQM_PROCESOS` siguen siendo secuencias porque el orden de ejecución importa (T2.9). **02/12/2026, pedido de Andrés:** UUID v7 en todas las tablas que genera el flujo, para poder unir bases sin choques de claves: hechos (`pedido_sk`, `venta_sk`; `pedido_id` queda como dimensión degenerada única), todo el DQM y `MET_LINAJE`. `DQM_LOG` y `DQM_PROCESOS` también: un trigger pone un contador de la tabla después de la hora (RFC 9562, método 1), así el orden por id sigue siendo el de ejecución (T2.13). Siguen sin UUID: `DWA_DIM_TIEMPO` (AAAAMMDD, igual en cualquier base), `TXT_`/`TMP_` (claves del origen), `MET_` de catálogo (claves naturales) y `DQM_CONTEXTO` (una fila) |
| Propósito del control (02/12/2026, cambio) | Pedido de Andrés: `momento` (antes / despues / aviso) no se entendía y mezclaba cuándo corrió el control con si bloquea. Pasa a `proposito`: **diagnostico** (datos como llegan, no decide), **filtro** (después de corregir, decide qué fila o tabla pasa) e **informativo** (nunca bloquea). Reclasificados como informativos: pedidos sin líneas, clientes sin score, países sin world-data y la integridad referencial entre `TMP_` de 1_7 (la que decide es la de 2_2). Las bajas rechazadas pasan a filtro |
| Anexo de scripts (02/12/2026, cambio) | Pedido de Andrés: el informe lista los scripts, no los transcribe. El anexo Scripts trae dos tablas, los SQL en orden de ejecución con etapa y descripción (de `MET_SCRIPTS`) y los programas Python con la primera línea de su docstring; el código completo va en el ZIP de entrega. `revisar_entrega.py` ahora verifica que cada script esté en el ZIP e igual al del repo, en lugar de buscarlo en el PDF. |
| Cabecera del pedido | Se agregó `DWA_DIM_PEDIDO` (no estaba en D4): sin ella los pedidos sin líneas de la Ingesta1 no tenían dónde vivir y D9 no se podía cumplir. Guarda también el flete, que es por pedido |
| Área temporal | `TXT_` y `TMP_` guardan solo la ingesta en curso; se vacían al empezar la Ingesta2. Lo procesado queda en DWA y DQM |
| Scripts compartidos | Los de validación, corrección, TMP, integración, carga y enriquecimiento son los mismos para las dos ingestas (paso 9b); leen la ingesta en curso de `DQM_CONTEXTO`. `1_7_ri_tmp.sql` corre solo en la Ingesta1 (en una ingesta incremental las referencias apuntan al DWA: lo cubre `21`) |
| Tableros (D16, cambio) | **Streamlit** (19/11/2026), en lugar de Power BI con CSV. Lee la base directa en solo lectura (`dwa.sqlite` tras la migración a SQLite del 01/12/2026; originalmente `dwa.duckdb`); no hay export. Se descartó Evidence: su versión actual exige CLI propia, login y warehouse en la nube. `4_2_tableros.sql` registra los tableros en `MET_TABLEROS` y su publicación en `DQM_PROCESOS` |
| Procesamiento parcial (19/11/2026) | Una fila que conserva un error después de corregir no pasa a `TMP_` (`filas_rechazadas`); antes el paso a `TMP_` fallaba si quedaba alguna. Decisión por ingesta en `DQM_DECISIONES` (etapa `INGESTA_GLOBAL`): CANCELADA si se rechaza alguna tabla, PARCIAL si hay filas rechazadas, TOTAL si no. Ingesta1 TOTAL, Ingesta2 PARCIAL (1 fila de world-data). El porcentaje de filas con error antes de corregir queda como indicador informativo |
| Perfil del DWA (19/11/2026) | `2_6_perfilar_dwa.sql` perfila las tablas del DWA después de cada carga (paso 7, descriptivos de cada entidad procesada) |
| Metadata completa (19/11/2026) | Todos los campos tienen descripción, incluidos DQM y MET; los de vistas remiten a su vista. `MET_ENTIDADES.filas` pasó a `filas_estimadas` porque el catálogo de DuckDB cuenta filas borradas |
| Bajas (21/11/2026, cambio) | **Archivo `bajas.csv` opcional por ingesta** (`tabla,clave`). Ninguna ingesta lo trae, pero el camino existe y un test lo ejercita sobre una copia con bajas inyectadas. Baja lógica: `activo = false`, historia en `DWM_HISTORIA` (`activo` true → false), versión nueva en `DWM_VERSIONES` y huella `BAJA` en `DQM_PROCESOS`. Una baja de clave inexistente se registra en `DQM_ERRORES` y no se aplica. Un pedido dado de baja sale del DP01 y de los totales del cliente; sus líneas quedan en el hecho |
| Modelo (21/11/2026, cambio) | `DWA_DIM_PEDIDO` queda solo con atributos descriptivos (fechas, envío, claves de negocio). El flete y los totales del pedido pasan a **`DWA_FACT_PEDIDOS`** (grano pedido), segundo hecho con las mismas dimensiones. El modelo se nombra como es: **constelación de dos hechos**, con el país como copo de nieve (cliente → país) |
| Memoria con vigencia (21/11/2026, cambio) | Además de la historia por campo, **`DWM_VERSIONES`**: una fila por versión de cada fila de dimensión, con `ingesta_desde`, `ingesta_hasta`, `vigente_desde`, `vigente_hasta` y la fila completa en JSON (SCD tipo 2 en la Memoria; el DWA queda con el valor vigente). La macro `dwm_al(entidad, ingesta)` devuelve la dimensión como estaba al cierre de una ingesta |
| Linaje (21/11/2026) | **`MET_LINAJE`**: para cada campo de `TXT_`, `TMP_`, `DWA_` y `DP01_`, tabla y campo de origen, transformación y script. `TXT_` ← CSV y `TMP_` ← `TXT_` se generan del catálogo (mismos nombres); `DWA_` y `DP01_` se escriben a mano junto a la vista que los carga |
| Pedido como dimensión degenerada (22/11/2026, cambio) | La rúbrica marcó `DWA_DIM_PEDIDO` como redundante (mismo grano que `DWA_FACT_PEDIDOS`). Se elimina: `pedido_id` queda como **dimensión degenerada** en los dos hechos (PK de `DWA_FACT_PEDIDOS`; `(pedido_id, producto_sk)` en ventas), y la dirección de envío pasa a **`DWA_DIM_DESTINO`** (una fila por destino distinto, con `pais_sk`). Las fechas van como `fecha_*_sk`. La historia del pedido se compara con valores de negocio (cliente, fechas, destino, flete) reconstruidos desde las dimensiones, con entidad `DWA_FACT_PEDIDOS`; el pedido se versiona en `DWM_VERSIONES` |
| Enriquecimiento analítico (22/11/2026) | **RFM del cliente** (recencia, frecuencia y monto en quintiles 1 a 5 y segmento: Campeón, Leal, Nuevo, En riesgo, Perdido, Ocasional, Sin compras) y **clase ABC del producto** (A hasta el 80 % acumulado de ventas netas, B hasta el 95 %, C el resto) con su ranking. Solo pedidos activos. El segmento pasa al DP01 |
| Recuperación desde otros datos (29/11/2026) | Tres reglas nuevas, con detección en `1_3_validar.sql`, corrección en `1_4_corregir.sql` y huella en `DQM_CORRECCIONES`: **DIRECCION_POR_ENVIO** (H19; ciudad que empieza con dígitos, se toma la dirección y ciudad únicas de los pedidos del cliente), **ESPACIOS_DOBLES** (H20) y **REGION_POR_CIUDAD** (H21). Segunda pasada: **EMPRESA_POR_ENVIO** (H25) y **DIRECCION_PERMUTADA** (H26), con control `COHERENCIA` entre el cliente y sus pedidos. Dos avisos informativos en el DQM (propósito `informativo`, no bloquean): cabecera de pedido copiada sin líneas (H22) y novedad de cliente que cambia la ciudad y conserva el código postal (H23). Las líneas que no encuentran pedido o producto al cargar el hecho quedan como rechazadas en `DQM_PROCESOS` y `DQM_ERRORES` en lugar de perderse sin registro |
| Incidencias por área (30/11/2026) | Pedido de Andrés: un tablero para avisar a cada área dueña del dato qué revisar o corregir en su sistema. **`MET_RESPONSABLES`** asigna cada tabla de origen a un área (Comercial, Ventas, Compras, RRHH, Logística, proveedor del score, proveedor de world-data). **`DQM_INCIDENCIAS`** (`4_3_incidencias.sql`, en las dos ingestas) junta por ingesta cuatro estados: *Corregido en el DWA* (cada fila de `DQM_CORRECCIONES`: el DWA ya tiene el valor bueno, falta corregir el origen), *A verificar* (avisos), *Rechazado* (errores que siguen después de corregir) y *Falta el dato* (score ausente y datos de world-data vacíos en los países del DWA). Cada incidencia lleva área, clave, campo, valor en origen, valor en el DWA, qué hacer y evidencia. Tercera página del tablero: filtro por área y estado, y descarga en CSV para mandarle al área |
| DER de control (21/11/2026) | `figuras.py` dibuja el DER de DQM, MET y DWM leyendo las columnas de la base (`dwa.sqlite`; originalmente `dwa.duckdb`), así no se desactualiza |
| Entrega | `empaquetar.py` arma `entrega-idw.zip` (base, scripts, tableros, datos e informe); no se versiona |
| Motor (01/12/2026, cambio) | Pedido de Andrés: **SQLite**, el motor que recomienda la consigna, en lugar de DuckDB. La base pasa a `dwa.sqlite` y se abre con SQLiteStudio. Consecuencias: (a) SQLite no lee CSV desde SQL, así que `run.py` baja cada archivo listado en `MET_ARCHIVOS` a su `TXT_` (texto tal como viene) y guarda filas leídas y encabezado original; todo lo demás sigue en SQL. (b) Sin macros ni `UNPIVOT`: las vistas largas listan cada campo y las comparaciones de la carga van campo por campo. (c) Claves subrogadas UUID v7 generadas en SQL (`randomblob()` y la hora en milisegundos), como valor por defecto de cada clave. Scripts renombrados a etapa_paso (`1_4_corregir.sql`), en el orden en que corren dentro de cada etapa. (d) Cuartiles para outliers con funciones de ventana. La referencia para validar el cambio es la base DuckDB del commit `c32f985`: mismas filas y valores en cada tabla salvo claves subrogadas y fechas de ejecución |
| SQL no estándar usado (hasta c32f985, DuckDB) | `read_csv`, `UNPIVOT`, `COLUMNS(*)`, macros (`nn`, `acepta`, `integra`, `dif`, `huella`), `query_table`, `TRY_CAST`, `uuidv7()`. Todo lo demás es SQL estándar |

---

## 3. Hallazgos verificados en los datos (19/11/2026)

Verificados con consultas DuckDB sobre los CSV leídos todo como texto.

| # | Tabla | Hallazgo | Consecuencia |
|---|---|---|---|
| H1 | Separadores | `customers.csv`, `orders.csv` y `customers_score.csv` usan `;`; el resto `,`. Las novedades de customers y orders usan `,` | El script de carga fija el separador por archivo |
| H2 | Nulos | Los nulos vienen como el texto `NULL`, no vacíos | Convertir `'NULL'` a NULL al pasar TXT a TMP |
| H3 | `orders` | 833 filas. Los pedidos **11078, 11079, 11080** tienen `orderDate` y `requiredDate` = `1900-00-00` (fecha centinela, no existe el día 0), `shippedDate` NULL y **ningún detalle**. Son copia exacta de 11075, 11076 y 11077 (mismo cliente, empleado, transportista, flete y envío), que sí tienen fecha 1998-05-06 y detalle | Ver H16 |
| H4 | `orders - novedades` | Trae 11078 a 11083 con fechas válidas (1998-01). **11078 tiene `customerID = XXXXX`**. Sus datos de envío (Old World Delicatessen, 2743 Bering St., Anchorage, AK 99508, USA) coinciden campo por campo con el cliente **OLDWO**, que tiene otros 10 pedidos con ese `shipName` | Corregible: `XXXXX` → `OLDWO` |
| H5 | `order_details - novedades` | 14 filas, todas de los pedidos 11078 a 11083 | Altas de detalle; las 2 de 11078 dependen de H4 |
| H6 | `customers` | País `MX` en ANATR y ANTON; `Mexico` en CENTC, PERIC y TORTU. Los 5 son de México D.F. y sus pedidos dicen `shipCountry = Mexico` | Corregible: `MX` → `Mexico` |
| H7 | `customers - novedades` | ALFKI: cambia `companyName` (a "Alfredo Quiroga"), `contactTitle` y `city`. ANATR: cambia `address`, `city`, `postalCode` (`5021` → `05021`) y `country` (`MX` → `Mexico`) | Modificaciones: van a Memoria |
| H8 | `products - novedades` | Productos 6, 7 y 12 con nuevo `unitPrice` (25 → 27; 30 → 33,10; 38 → 41,20) | Modificaciones de precio: van a Memoria |
| H9 | `customers_score` | 84 filas, 83 clientes: **MEREP aparece dos veces** (filas 49 y 50: score 4 y 0). El 0 es el **único 0 del archivo**: los otros 82 scores van de 1 a 5. 8 clientes sin score (GOURL, ISLAT, NORTS, QUEEN, SEVES, SUPRD, VINET, WHITC) | Corregible: el 0 está fuera del dominio 1 a 5, vale el 4. Los 8 faltantes no se pueden inventar: quedan NULL |
| H10 | `world-data-2023` | 195 países, 35 columnas. El encabezado de `Density (P/Km2)` tiene un salto de línea embebido. Números como texto con formato (`$449,663,446,954 `, `9.79%`, `44,938,712`) | Limpiar `$`, `,`, `%` y espacios al tipar |
| H11 | País Northwind vs world-data | `UK`, `USA` e `Ireland` no coinciden; en world-data son `United Kingdom`, `United States`, `Republic of Ireland`. El resto coincide | Tabla de equivalencias de país |
| H12 | `shippers` | 6 transportistas (el Northwind clásico tiene 3) | Sin problema; se cargan los 6 |
| H13 | Sin problemas | PK sin duplicados en Ingesta1; `order_details` sin huérfanos; `employee_territories` sin huérfanos; ningún `shippedDate` anterior a `orderDate`; `quantity > 0` y `discount` entre 0 y 1 | Los controles deben dar OK en estos casos |
| H15 | Códigos postales | Perdieron el cero inicial (se guardaron como número en origen): 8 clientes (ANATR, ANTON, CENTC, PERIC, TORTU de México; GALED de España; MORGK y QUICK de Alemania) y sus **66 pedidos** (`shipPostalCode`: 28 México, 5 España, 33 Alemania). Los tres países usan 5 dígitos. Ingesta2 confirma el caso ANATR: `5021` → `05021` | Corregible: completar con ceros a 5 dígitos en esos tres países. Solo ANATR está confirmado por la fuente; el resto se infiere de la regla del país |
| H16 | Pedidos 11078 a 11080 | Ingesta1 los trae como duplicados sin fecha de 11075 a 11077 (H3); Ingesta2 trae **otros pedidos con los mismos números** (otros clientes: OLDWO, WELLI, LAUGB), con fecha y detalle | Choque de claves entre ingestas. Ver D9 |
| H17 | `orders - novedades` | 11080 (LAUGB) tiene una dirección de envío distinta de la del cliente | No es error: un pedido puede ir a otra dirección |
| H18 | `world-data-2023` | 82 caracteres de reemplazo U+FFFD (el original se perdió en el origen) en 24 celdas de 14 filas: 11 `capital`, 12 `ciudad_mayor` y el nombre de un país (São Tomé y Príncipe, ilegible entero). Encontrado por la auditoría del 19/11/2026, no por los controles originales | Control `TEXTO` nuevo; capital y ciudad pasan a NULL (regla `CARACTER_CORRUPTO`); la fila con el país ilegible no tiene corrección y se rechaza |
| H19 | `customers` | QUEDE: `address = 'Rua da Panificadora'`, `city = ' 12Rio de Janeiro'`. La exportación quitó la coma de "Rua da Panificadora, 12" y el número se corrió a la ciudad. Sus 9 pedidos envían todos a `Rua da Panificadora 12`, `Rio de Janeiro` (auditoría de datos, 29/11/2026) | Recuperable: dirección y ciudad desde los pedidos |
| H20 | Varias | 41 celdas con espacios dobles internos: 28 `shipAddress`, 3 `address` y 1 `companyName` de clientes ("Wolski  Zajazd"), 8 `notes` de empleados, 1 `quantityPerUnit` | Recuperable: colapsar a un espacio |
| H21 | `suppliers` | Proveedor 10 (Sao Paulo, Brazil) sin región; todas las demás filas de Sao Paulo dicen `SP`. Ninguna ciudad del origen tiene dos regiones distintas | Recuperable: región por (ciudad, país) cuando es única |
| H22 | `orders` | 11078 a 11080 (Ingesta1) copian la cabecera de 11075 a 11077 (cliente, vendedor, transportista, flete, envío) y no tienen líneas | No se corrige (D9: cargar y que la Ingesta2 los reemplace); se informa como aviso en el DQM |
| H23 | Novedades | ALFKI pasa a Frankfurt y ANATR a Monterrey, pero conservan el código postal (12209 de Berlín, 05021 de Ciudad de México) y el teléfono | No es recuperable (no hay otra fuente); la fuente manda y se informa como aviso de coherencia |
| H25 | `customers` | BLONP figura "Blondesddsl père et fils"; sus 11 pedidos dicen "Blondel père et fils" y envían a su misma dirección, ciudad y CP. La premisa anterior (H24) era falsa: los pedidos de ALFKI no son unánimes (1 "Alfreds", 5 "Alfred's"). Las otras diferencias (GALED, TRADH, WOLZA) son solo de tildes o espacios (segunda auditoría de datos, 29/11/2026) | Recuperable: empresa = destinatario unánime de sus pedidos cuando difiere en letras, no solo en tildes, mayúsculas o signos |
| H26 | `customers` | BOLID `67C Araquil` y COMMI `23 Av. dos Lusíadas`: los mismos caracteres que la dirección unánime de sus pedidos (`C/ Araquil 67`, `Av. dos Lusíadas 23`), en otro orden | Recuperable: dirección = dirección de envío unánime cuando es una permutación de sus caracteres y la ciudad coincide |
| H27 | Novedad | ALFKI cambia la razón social a "Alfredo Quiroga" (nombre de persona) y conserva contacto, dirección y teléfono | No recuperable; aviso de coherencia |
| H24 | No recuperables con los datos | world-data: capital de Brazil (corrupta) y de Singapore, moneda de Japan y Netherlands, abreviatura de Ireland vienen vacías; completarlas requiere conocimiento externo | Quedan como están y se documentan |
| H14 | Nulos estructurales | `region` (customers 60/91, suppliers 20/29), `fax`, `homePage`, `shipRegion` (509/833), `reportsTo` (1, el VP) | Faltantes esperables, no errores: se reportan en el perfilado pero no bloquean |

### 3b. Qué dice la consigna sobre errores

- **Paso 3d:** validar cada campo para que su contenido pueda convertirse **en su totalidad** al tipo de la `TMP_`.
- **Paso 8a:** definir controles de ingesta, indicadores y **límites para aceptar o rechazar** los datasets (outliers, faltantes, formatos).
- **Paso 9d:** si hay errores, decidir si se cancela toda la actualización, se procesa en parte o en su totalidad; lo que pase queda en el DQM.
- **Paso 9e:** es válido **corregir el CSV** si tiene un error y repetir la ingesta hasta que pase los controles.
- **Recomendación 19:** todo control debe detectar errores, faltantes o inconsistencias **y describir el proceso para corregirlos**; los indicadores deciden si la entidad se procesa completa, parcial o no.

Consecuencia: rechazar es la última opción. Primero se detecta, se registra en el DQM y se corrige con una regla documentada. Las correcciones se hacen **en SQL sobre `TXT_`** (no editando el CSV a mano), así quedan en un script y con huella.

| Hallazgo | ¿Error o formato? | Corrección |
|---|---|---|
| H2 `'NULL'` | Formato | `'NULL'` → NULL |
| H3 fecha `1900-00-00` | Centinela de "sin fecha" | → NULL (ver D9) |
| H4 `XXXXX` | Error de carga | → `OLDWO` por coincidencia total de los datos de envío |
| H6 `MX` | Inconsistencia de dominio | → `Mexico` |
| H9 MEREP 0 | Valor fuera de dominio | Se descarta la fila con 0; queda 4 |
| H10 números de world-data | Formato | Quitar `$`, `,`, `%`, espacios y castear |
| H11 nombres de país | Inconsistencia entre fuentes | Tabla de equivalencias |
| H15 códigos postales | Formato (cero perdido) | Completar a 5 dígitos en México, España, Alemania |
| H9 sin score | Faltante real | No se corrige: NULL |

---

## 4. Decisiones abiertas (revisar antes de codear)

| # | Tema | Propuesta | Alternativa |
|---|---|---|---|
| D1 | Orquestación | Scripts `.sql` numerados + un runner Python mínimo que solo registra inicio, fin y resultado en `DQM_LOG` y corta si un script falla. Toda transformación en SQL | Solo SQL con `INSERT` de log al inicio y fin de cada script (no captura el error si falla) |
| D2 | Lectura de CSV | `read_csv(..., all_varchar=true)` de DuckDB para poblar `TXT_` (es lo único no estándar) | Generar `INSERT` desde Python (más código, mismo resultado) |
| D3 | Grano del hecho | **Línea de pedido** (`order_details`): una fila por pedido × producto | Grano pedido (pierde producto) |
| D4 | Dimensiones | `DWA_DIM_CLIENTE`, `DWA_DIM_PRODUCTO` (desnormaliza categoría y proveedor), `DWA_DIM_EMPLEADO`, `DWA_DIM_TRANSPORTISTA`, `DWA_DIM_TIEMPO`, `DWA_DIM_PAIS` (de world-data, paso 10). Territorios y regiones quedan fuera del DWA | Copo de nieve con categoría y proveedor aparte |
| D5 | Claves | Claves subrogadas en dimensiones + clave de negocio | Usar solo la clave de negocio |
| D6 | Memoria (`DWM_`) | Historia por campo: entidad, clave, campo, valor anterior, valor nuevo, fecha y proceso. Cubre H7 y H8. **Ampliada (§2, 21/11/2026):** versiones con vigencia en `DWM_VERSIONES` | SCD tipo 2 en cada dimensión |
| D7 | Enriquecimiento | Importe de línea `unitPrice × quantity × (1 − discount)`, días de entrega y flag de entrega tardía en el hecho; PBI per cápita y otros del país; score del cliente | Menos campos |
| D8 | Orden de prevalencia | categories, suppliers, shippers, regions → territories → employees → employee_territories → products, customers → orders → order_details | |
| D9 | H3 y H16 (11078 a 11080) | **Cerrada (§2):** cargar con fecha NULL; Ingesta2 los modifica | |
| D10 | H4 (11078 con `XXXXX`) | **Cerrada (§2):** corregir a `OLDWO` en SQL, con la evidencia en el DQM | |
| D11 | H6 (`MX`) | **Cerrada (§2):** `MX` → `Mexico` al pasar TXT → TMP, con huella en DQM | |
| D12 | H9 (MEREP) | **Cerrada (§2):** descartar la fila con score 0; queda 4 | |
| D12b | H15 (códigos postales) | **Cerrada (§2):** completar con ceros a 5 dígitos en México, España y Alemania, en clientes y pedidos | |
| D13 | Umbrales de aceptación | Tabla aceptada si: 0 duplicados de PK, 0 errores de formato en campos clave, ≥ 95 % de filas válidas e integridad referencial ≥ 99 %. Debajo: se rechaza la tabla entera | Otros valores |
| D14 | Bajas | Ingesta2 no trae bajas explícitas. **Cambiada (§2, 21/11/2026):** archivo opcional `bajas.csv` con baja lógica | |
| D15 | Producto de datos | `DP01_VENTAS_CLIENTE_PAIS`: ventas por cliente, país y mes de 1998, con score del cliente y PBI per cápita del país (usa los campos de Ingesta2, paso 12d) | Otro caso de negocio |
| D16 | Tableros | **Cambiada (§2):** Streamlit sobre `dwa.sqlite` (originalmente `dwa.duckdb`) | |

---

## 5. Tests de aceptación (de la consigna)

Cada test es una consulta SQL que debe devolver el valor esperado. Se corren
con un script de tests sobre la base después de cada etapa. **El TP no se
commitea si algún test falla.** IDs con la etapa: T0 transversales, T1
adquisición, T2 ingeniería, T3 actualización, T4 publicación.

### T0 · Requisitos transversales (pág. 2 de la consigna)

| ID | Cláusula | Verifica |
|---|---|---|
| T0.1 | Scripts por tarea + inventario | `MET_SCRIPTS` tiene una fila por cada `.sql` del directorio `sql/`, y viceversa |
| T0.2 | LOG de ejecución | Cada script del inventario tiene al menos una fila en `DQM_LOG` con inicio, fin y resultado no nulos; fin ≥ inicio |
| T0.3 | Controles por campo persistidos | `DQM_CONTROLES` tiene filas para todos los campos de todas las tablas de Ingesta1 y de Ingesta2 |
| T0.4 | Perfilado por tabla | `DQM_PERFIL` tiene totales de control (filas, nulos, mín, máx, distintos) por cada tabla validada |
| T0.5 | Huella de transformaciones | Cada proceso que escribe en TMP, DWA, DWM o DP tiene una fila en `DQM_PROCESOS` con filas leídas, escritas y rechazadas |

### T1 · Adquisición (pasos 1 a 4)

| ID | Paso | Verifica |
|---|---|---|
| T1.1 | 3a | Existen 11 tablas `TXT_` con todas las columnas de tipo texto |
| T1.2 | 3b | Existen 11 tablas `TMP_` con los tipos del DER y PK declarada |
| T1.3 | 3c | Filas de cada `TXT_` = filas del CSV (H1, H3: `TXT_ORDERS` = 833) |
| T1.4 | 3d | La validación detecta exactamente: 6 fechas centinela (H3), 2 países `MX` (H6), 8 códigos postales de clientes y 66 de pedidos (H15), 1 ciudad corrida (H19), 41 espacios dobles (H20) y 1 región recuperable (H21). Nada más en Ingesta1 |
| T1.10 | 3d, rec. 19 | Recuperación: QUEDE queda con `Rua da Panificadora 12`, `Rio de Janeiro` en el DWA; ningún texto del DWA tiene espacios dobles; el proveedor 10 recibe la región SP; BLONP pasa a "Blondel père et fils", BOLID a `C/ Araquil 67`, COMMI a `Av. dos Lusíadas 23`, y ALFKI, GALED y TRADH no se tocan; cada recuperación tiene su fila en `DQM_CORRECCIONES` |
| T1.4b | 3d/rec. 19 | Cada error detectado tiene su corrección registrada en el DQM (regla, valor anterior, valor nuevo) y después de corregir la validación da 0 errores |
| T1.5 | 3e | La validación de PK da 0 duplicados en las 11 tablas (H13) |
| T1.6 | 3f | El perfilado registra los nulos estructurales de H14 y los países `MX` de H6 |
| T1.7 | 3g | Cada `TMP_` = filas de su `TXT_` (nada rechazado; `TMP_ORDERS` = 833, con 11078 a 11080 de fecha NULL) |
| T1.8 | 3h | La integridad referencial sobre `TMP_` da 0 huérfanos (H13) |
| T1.9 | 4 | Las tablas DQM existen y tienen filas de la Etapa 1 |

### T2 · Ingeniería e ingesta inicial (pasos 5 a 8)

| ID | Paso | Verifica |
|---|---|---|
| T2.1 | 5 | `MET_ENTIDADES` y `MET_ATRIBUTOS` describen todas las tablas de todas las capas (cada tabla de la base tiene su fila) |
| T2.2 | 6 | Existen las dimensiones y el hecho de D4, la capa `DWM_` y los campos enriquecidos de D7; documentados en Metadata |
| T2.3 | 7 | El diseño del DQM está documentado en Metadata (T2.1 lo incluye) |
| T2.4 | 8a | Hay controles de ingesta con indicador, umbral y decisión por tabla (D13) |
| T2.5 | 8b | Hay controles de integración con indicador, umbral y decisión |
| T2.6 | 8c | El hecho tiene 2155 líneas; la suma de importes del hecho = la suma calculada desde `TMP_ORDER_DETAILS` |
| T2.7 | 8c | Ninguna clave del hecho queda sin dimensión (0 huérfanos) |
| T2.8 | 8c | Los 5 clientes de México tienen país `Mexico` y todos los códigos postales de México, España y Alemania tienen 5 dígitos en el DWA (D11, D12b) |
| T2.9 | 8c | La carga respetó el orden de prevalencia (D8): el orden de `DQM_LOG` coincide |
| T2.10 | 7 | Hay perfil de las 9 tablas del DWA (7 dimensiones con destino, 2 hechos) en el DQM después de cada ingesta |
| T2.11 | 5 | Cada campo de `TXT_`, `TMP_`, `DWA_` y `DP01_` tiene linaje en `MET_LINAJE`, y cada origen nombrado existe en la base (o es un CSV de la ingesta) |
| T2.12 | 6 | No existe `DWA_DIM_PEDIDO` (pedido_id degenerado); `DWA_FACT_PEDIDOS` tiene un pedido por fila (836 al cierre), sin claves de negocio de otras entidades, el flete suma lo mismo que `TMP_ORDERS` y `importe_total` = suma de `importe_neto` del hecho de líneas |
| T2.13 | 6 | Cada tabla que genera el flujo (DWA, DWM, DQM salvo `DQM_CONTEXTO`, `MET_LINAJE`) tiene una clave primaria VARCHAR(36) con UUID v7 válido en todas sus filas, salvo `DWA_DIM_TIEMPO`; en `DQM_LOG` y `DQM_PROCESOS` el orden por id es el orden de inserción |

### T3 · Actualización (pasos 9 a 11)

| ID | Paso | Verifica |
|---|---|---|
| T3.1 | 9a | Existen las `TXT_`/`TMP_` de Ingesta2 (novedades, score, world-data) |
| T3.2 | 9b | Los controles de Ingesta1 se corrieron también sobre Ingesta2 (filas en `DQM_CONTROLES` con el id de la ingesta 2) |
| T3.3 | 9c/9d | 11078 queda con cliente OLDWO (D10); 11078 a 11080 registrados como modificaciones (D9) y 11081 a 11083 como altas; las 14 líneas nuevas están en el hecho |
| T3.4 | 9c | ALFKI y ANATR actualizados en la dimensión cliente con los valores de H7 |
| T3.5 | 9f | `DWM_` tiene una fila por cada campo modificado de H7 y H8, con valor anterior y nuevo |
| T3.6 | 9g | El enriquecimiento afectado se recalculó (las líneas nuevas tienen importe y días de entrega) |
| T3.7 | 9i/9j | DQM y Metadata tienen filas de la ingesta 2 |
| T3.8 | 10 | Cada país de clientes y proveedores se vincula con `DWA_DIM_PAIS` (H11 resuelto: 0 sin vincular) |
| T3.9 | 11 | 83 clientes con score (MEREP = 4), 8 con NULL (los de H9) |
| T3.10 | 9d | Decisión por ingesta: Ingesta1 TOTAL, Ingesta2 PARCIAL; world-data 195 leídas, 194 cargadas, 1 rechazada (el país ilegible) |
| T3.11 | 9e, rec. 19 | 24 errores `TEXTO` detectados, 23 corregidos a NULL, ningún U+FFFD en `DWA_DIM_PAIS` |
| T3.12 | 9f | `DWM_VERSIONES`: una versión vigente por fila de dimensión; ALFKI tiene 2 versiones (la 1 cerrada en la ingesta 2 con su ciudad vieja) y `dwm_al('DWA_DIM_PRODUCTO', 1)` devuelve los precios anteriores de los productos 6, 7 y 12 |
| T3.15 | 8b, 9d | Avisos: 3 cabeceras de pedido copiadas en la Ingesta1 (11078 a 11080 copian 11075 a 11077), 2 novedades incoherentes en la Ingesta2 (ALFKI, ANATR); 0 líneas rechazadas al cargar el hecho |
| T3.14 | 6 | RFM: todo cliente con compras tiene quintiles 1 a 5 y segmento; sin compras, 'Sin compras'. ABC: el ranking 1 es el producto de más ventas; la clase A acumula hasta el 80 % y cada producto cae en la clase de su participación acumulada. (Se descartó exigir menos productos A que C: en Northwind las ventas están repartidas y A tiene 35 productos contra 19 de C) |
| T3.13 | 9c | Bajas: con los datos reales, 0 bajas y su huella en `DQM_PROCESOS`. Sobre una copia con `bajas.csv` inyectado (WHITC, pedido 11077 y un producto inexistente): 2 bajas aplicadas con historia y versión nueva, 1 rechazada en `DQM_ERRORES`, y el DP01 sin las ventas de 11077 |

### T4 · Publicación (pasos 12 y 13)

| ID | Paso | Verifica |
|---|---|---|
| T4.1 | 12a | `DP01_` existe y no está vacío |
| T4.2 | 12b/12c | Huella del DP en `DQM_PROCESOS` y en Metadata |
| T4.3 | 12d | El DP tiene al menos un campo de Ingesta2 (score o dato de país) |
| T4.4 | 12 | La suma de ventas del DP = la suma del hecho para el mismo período |
| T4.5 | 13 | Los tableros están en `MET_TABLEROS` con huella en `DQM_PROCESOS` y corren sin excepción (Streamlit `AppTest`, las dos ingestas en el del DQM) |
| T4.6 | 13 | `DQM_INCIDENCIAS` tiene un área para cada incidencia; cada corrección y cada aviso de la ingesta tiene su incidencia; Ingesta2 trae 8 *Falta el dato* de score y 5 de world-data; el tablero de incidencias corre sin excepción |

---

## 6. Pasos

| # | Paso | Estado |
|---|---|---|
| 1 | Perfilar los CSV y registrar hallazgos (§3) | `[x]` |
| 2 | Revisar con Andrés §4 (decisiones) y §5 (tests) | `[x]` 19/11/2026 |
| 3 | Escribir los tests de §5 antes que los scripts (`tests.py`) | `[x]` |
| 4 | Etapa 1: TXT, perfil, validación, corrección, TMP, RI (`10` a `16`) | `[x]` |
| 5 | Etapa 2: Metadata, modelo dimensional, integración, carga, enriquecimiento (`01`, `20` a `23`, `90`) | `[x]` |
| 6 | Etapa 3: Ingesta2, Memoria, países, score (`30` a `34`) | `[x]` |
| 7 | Etapa 4: producto de datos y registro de tableros (`40`, `41`) | `[x]` |
| 8 | Tableros Streamlit (`tablero/`), revisados en el navegador | `[x]` |
| 9 | Informe (`informe-idw.pdf`), validado con `validar-tp` y con una auditoría independiente de la consigna | `[x]` |
| 10 | Rúbrica a 9: segundo hecho de pedidos, versiones con vigencia en la Memoria, bajas, linaje y DER de DQM/MET/DWM (21/11/2026) | `[x]` |
| 11 | Segunda vuelta de rúbrica: pedido degenerado y dimensión destino, RFM y ABC, DER completo del DWA (22/11/2026) | `[x]` |
| 12 | Tablero de incidencias por área (`4_3_incidencias.sql`, `tablero/incidencias.py`) | `[x]` 30/11/2026 |
| 13 | Presentación de 10 minutos (`Flujo de datos en un DWA.pdf`) | `[x]` 04/12/2026 |

Última corrida (02/12/2026): `run.py` sin errores, `tests.py` **50/50**, `revisar_entrega.py` 0 hallazgos, informe de 25 páginas (anexo Scripts como lista), ZIP de 70 archivos.

Auditoría integral final (04/12/2026, rama `fix/auditoria-integral-dwa`): corregidos hallazgos en SQL (sincronización de `DWM_VERSIONES`, `DQM_CONTROLES`, `MET_ENTIDADES.filas`, denominador `pct_filas_con_error_antes`), tableros (`DQM_CONTROLES` y `DQM_LOG` con setup en `calidad.py`, limpieza de `db.py`), lanzadores con `.venv` offline-safe (`tableros.sh`/`tableros.bat`), `empaquetar.py` (incluye `README.md` y opcionales, sin comparar `mtime` de `dwa.sqlite` contra el PDF) y figuras/informe. Pendiente en máquina con R/TinyTeX: re-knitear `informe/informe-idw.Rmd` (y opcionalmente `informe/anexo-scripts.Rmd`) y re-exportar `Flujo de datos en un DWA.pdf` antes de correr `python empaquetar.py` y `python informe/revisar_entrega.py`.

## 7. Pendiente de verificar

- La rama CANCELADA de la decisión por ingesta no se ejercita con estos datos (ninguna tabla se rechaza): no tiene test.
- Una baja no se revierte si la clave vuelve en una novedad posterior: queda inactiva hasta que se defina esa regla.

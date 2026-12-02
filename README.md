# TP Flujo de datos en un DWA · Introducción a Data Warehousing

Universidad Austral, Maestría en Ciencia de Datos, Cohorte 2026 CABA.
Catalano, Ulises · Maceo, Marcos · Rodríguez, Andrés.

## Ver los tableros

- Windows: doble clic en `tableros.bat`.
- macOS o Linux: `./tableros.sh`.

Instala las dependencias, crea la base `codigo/dwa.sqlite` desde los CSV si no existe y abre los tableros en
http://localhost:8501. Con el argumento `rehacer` vuelve a crear la base.

## Carpetas

| Carpeta | Qué tiene |
|---|---|
| `codigo/` | El DWA: scripts SQL (`sql/`, nombrados etapa_paso), orquestador `run.py`, tests, tableros (`tablero/`), datos de origen y la verificación para SQLiteStudio (`verificacion.py`, `verificacion.sql`) |
| `informe/` | El informe (`informe-idw.pdf` y su fuente), las figuras y los chequeos de la entrega |

## Paso a paso, desde `codigo/`

```
pip install -r requirements.txt
python run.py                    # crea dwa.sqlite desde cero
python tests.py                  # tests de aceptación
streamlit run tablero/app.py     # tableros
```

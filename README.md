# TP Flujo de datos en un DWA · Introducción a Data Warehousing

Universidad Austral, Maestría en Explotación de Datos y Gestión del Conocimiento, Cohorte 2026 CABA.
Catalano, Ulises · Maceo, Marcos · Rodríguez, Andrés.

## Ver los tableros

- Windows: doble clic en `tableros.bat`.
- macOS o Linux: `./tableros.sh`.

Crea o reutiliza un entorno virtual local (`.venv`), instala las dependencias solo si todavía no están instaladas (seguro para correr sin conexión una vez preparado), crea `codigo/dwa.sqlite` desde los CSV si no existe y abre los tableros en http://localhost:8501. Con el argumento `rehacer` vuelve a crear la base.

## Estructura del proyecto

| Ruta | Qué tiene |
|---|---|
| `codigo/` | El DWA: scripts SQL (`sql/`, nombrados `etapa_paso`), orquestador `run.py`, tests (`tests.py`), tableros Streamlit (`tablero/`), datos de origen y la verificación para SQLiteStudio (`verificacion.py`, `verificacion.sql`) |
| `informe/` | El informe (`informe-idw.pdf` y su fuente `informe-idw.Rmd`), las figuras (`figuras.py`, `fig_*`) y los chequeos mecánicos de la entrega (`revisar_entrega.py`) |
| `Flujo de datos en un DWA.pdf` | Presentación en diapositivas para la exposición en clase (10 minutos) |
| `empaquetar.py` | Arma `entrega-idw.zip` con la base, scripts, datos, tableros, informe y documentación |

## Paso a paso manual, desde la raíz del TP

```sh
python3 -m venv .venv
source .venv/bin/activate        # en Windows: .venv\Scripts\activate
pip install -r codigo/requirements.txt
python codigo/run.py             # crea codigo/dwa.sqlite desde cero
python codigo/tests.py           # tests de aceptación
streamlit run codigo/tablero/app.py
```

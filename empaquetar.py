"""Arma entrega-idw.zip con la base y todos los componentes (consigna, Resultado esperado 3 y 4).

    python codigo/run.py && python codigo/tests.py && python empaquetar.py

Incluye la base resultante, los scripts, el orquestador, los tests, los tableros con su lanzador,
los datos de origen (para poder reconstruir la base) y el informe, con la misma estructura de
carpetas que el TP. Corta si falta algo o si algo quedó desactualizado.
"""
import glob
import os
import sys
import zipfile

AQUI = os.path.dirname(os.path.abspath(__file__))
os.chdir(AQUI)
SALIDA = "entrega-idw.zip"
BASE = "codigo/dwa.sqlite"
PDF = "informe/informe-idw.pdf"

ARCHIVOS = ["tableros.bat", "tableros.sh", BASE, "codigo/run.py", "codigo/tests.py", "codigo/requirements.txt",
            "codigo/verificacion.py", "codigo/verificacion.sql", "codigo/.streamlit/config.toml",
            "codigo/Datos-20261119/northwind-er-diagram.png",
            PDF, "informe/informe-idw.Rmd", "informe/figuras.py", "informe/Austral logo.png"]
CARPETAS = ["codigo/sql", "codigo/tablero", "codigo/Datos-20261119/ingesta1/ingesta1",
            "codigo/Datos-20261119/ingesta2/ingesta2"]

faltan = [f for f in ARCHIVOS + CARPETAS if not os.path.exists(f)]
if faltan:
    sys.exit(f"Faltan: {faltan}. Correr primero python codigo/run.py y knitear el informe.")

# Orden obligatorio: fuentes → base → informe. Si algo es más nuevo que lo que depende de
# él, la entrega saldría desactualizada.
mtime = os.path.getmtime
fuentes = glob.glob("codigo/sql/*.sql") + ["codigo/run.py"]
informe = ["informe/informe-idw.Rmd", "codigo/tests.py"] + glob.glob("codigo/tablero/*.py") + glob.glob("informe/fig_*")
viejos = [f for f in fuentes if mtime(f) > mtime(BASE)]
if viejos:
    sys.exit(f"La base es anterior a {viejos}: correr python codigo/run.py.")
viejos = [f for f in fuentes + informe + [BASE] if mtime(f) > mtime(PDF)]
if viejos:
    sys.exit(f"El PDF es anterior a {viejos}: knitear informe/informe-idw.Rmd.")

with zipfile.ZipFile(SALIDA, "w", zipfile.ZIP_DEFLATED) as z:
    for f in ARCHIVOS + glob.glob("informe/fig_*"):
        z.write(f)
    for d in CARPETAS:
        for f in sorted(glob.glob(f"{d}/*")):
            if os.path.isfile(f) and "__pycache__" not in f:
                z.write(f)
    n = len(z.namelist())
print(f"{SALIDA}: {n} archivos, {os.path.getsize(SALIDA) / 1e6:.1f} MB")

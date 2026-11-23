"""Arma entrega-idw.zip con la base y todos los componentes (consigna, Resultado esperado 3 y 4).

    python run.py && python tests.py && python empaquetar.py

Incluye la base resultante, los scripts, el orquestador, los tests, los tableros, los datos de
origen (para poder reconstruir la base) y el informe. Corta si falta algo.
"""
import os
import sys
import zipfile

AQUI = os.path.dirname(os.path.abspath(__file__))
os.chdir(AQUI)
SALIDA = "entrega-idw.zip"

ARCHIVOS = ["dwa.duckdb", "run.py", "tests.py", "figuras.py", "requirements.txt", "informe-idw.pdf", "informe-idw.Rmd"]
CARPETAS = ["sql", "tablero", "Datos-20261119/ingesta1/ingesta1", "Datos-20261119/ingesta2/ingesta2"]
EXTRA = ["Datos-20261119/northwind-er-diagram.png"]

faltan = [f for f in ARCHIVOS + CARPETAS + EXTRA if not os.path.exists(f)]
if faltan:
    sys.exit(f"Faltan: {faltan}. Correr primero python run.py y knitear el informe.")

# Orden obligatorio: fuentes → base → informe. Si algo es más nuevo que lo que depende de
# él, la entrega saldría desactualizada (ya pasó: un ZIP con un PDF anterior al último knit).
import glob  # noqa: E402

mtime = os.path.getmtime
fuentes = glob.glob("sql/*.sql") + ["run.py"]
informe = ["informe-idw.Rmd", "tests.py"] + glob.glob("tablero/*.py") + glob.glob("fig_*")
viejos = [f for f in fuentes if mtime(f) > mtime("dwa.duckdb")]
if viejos:
    sys.exit(f"La base es anterior a {viejos}: correr python run.py.")
viejos = [f for f in fuentes + informe + ["dwa.duckdb"] if mtime(f) > mtime("informe-idw.pdf")]
if viejos:
    sys.exit(f"El PDF es anterior a {viejos}: knitear informe-idw.Rmd.")

with zipfile.ZipFile(SALIDA, "w", zipfile.ZIP_DEFLATED) as z:
    for f in ARCHIVOS + EXTRA:
        z.write(f)
    for carpeta in CARPETAS:
        for raiz, _, archivos in os.walk(carpeta):
            if "__pycache__" in raiz:
                continue
            for a in sorted(archivos):
                z.write(os.path.join(raiz, a))
    n = len(z.namelist())

print(f"{SALIDA}: {n} archivos, {os.path.getsize(SALIDA) / 1e6:.1f} MB")

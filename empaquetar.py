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

ARCHIVOS = ["dwa.duckdb", "run.py", "tests.py", "requirements.txt", "informe-idw.pdf"]
CARPETAS = ["sql", "tablero", "Datos-20261119/ingesta1/ingesta1", "Datos-20261119/ingesta2/ingesta2"]
EXTRA = ["Datos-20261119/northwind-er-diagram.png"]

faltan = [f for f in ARCHIVOS + CARPETAS + EXTRA if not os.path.exists(f)]
if faltan:
    sys.exit(f"Faltan: {faltan}. Correr primero python run.py y knitear el informe.")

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

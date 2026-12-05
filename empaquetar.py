"""Arma entrega-idw.zip con la base y todos los componentes (consigna, Resultado esperado 3 y 4).

    python codigo/run.py && python codigo/tests.py && python empaquetar.py
    python empaquetar.py --sin-chequeo-pdf   # si se empaqueta sin re-knitear el PDF (máquina sin R)

Incluye la base resultante, los scripts, el orquestador, los tests, los tableros con su lanzador,
los datos de origen (para poder reconstruir la base), el informe y la documentación, con la misma
estructura de carpetas que el TP. Corta si falta algo o si algo quedó desactualizado.
"""
import argparse
import glob
import os
import sys
import zipfile

AQUI = os.path.dirname(os.path.abspath(__file__))
os.chdir(AQUI)
SALIDA = "entrega-idw.zip"
BASE = "codigo/dwa.sqlite"
PDF = "informe/informe-idw.pdf"

ARCHIVOS = [
    "README.md",
    "tableros.bat",
    "tableros.sh",
    BASE,
    "codigo/run.py",
    "codigo/tests.py",
    "codigo/requirements.txt",
    "codigo/verificacion.py",
    "codigo/verificacion.sql",
    "codigo/.streamlit/config.toml",
    "codigo/Datos-20261119/northwind-er-diagram.png",
    PDF,
    "informe/informe-idw.Rmd",
    "informe/figuras.py",
    "informe/Austral logo.png",
]
OPCIONALES = [
    "Flujo de datos en un DWA.pdf",
    "informe/anexo-scripts.Rmd",
    "informe/anexo-scripts.pdf",
]
CARPETAS = [
    "codigo/sql",
    "codigo/tablero",
    "codigo/Datos-20261119/ingesta1/ingesta1",
    "codigo/Datos-20261119/ingesta2/ingesta2",
]


def agregar(z: zipfile.ZipFile, ruta: str) -> None:
    """Agrega un archivo al ZIP preservando permisos +x en tableros.sh incluso desde Windows."""
    if ruta == "tableros.sh":
        zi = zipfile.ZipInfo.from_file(ruta)
        zi.compress_type = zipfile.ZIP_DEFLATED
        zi.external_attr = (0o100755 & 0xFFFF) << 16
        with open(ruta, "rb") as fh:
            z.writestr(zi, fh.read())
    else:
        z.write(ruta)


def main() -> None:
    parser = argparse.ArgumentParser(description="Arma entrega-idw.zip con todos los entregables del TP.")
    parser.add_argument(
        "--sin-chequeo-pdf",
        action="store_true",
        help="Advierte en lugar de abortar si el PDF es anterior a los archivos fuente.",
    )
    args = parser.parse_args()

    faltan = [f for f in ARCHIVOS + CARPETAS if not os.path.exists(f)]
    if faltan:
        sys.exit(f"Faltan: {faltan}. Correr primero python codigo/run.py y knitear el informe.")

    # Orden de dependencia: fuentes SQL/run.py -> base; fuentes del informe/SQL/figuras -> PDF.
    # No se compara mtime(BASE) contra mtime(PDF) porque run.py siempre regenera dwa.sqlite.
    mtime = os.path.getmtime
    fuentes_base = glob.glob("codigo/sql/*.sql") + ["codigo/run.py"]
    viejos_base = sorted(f for f in fuentes_base if mtime(f) > mtime(BASE))
    if viejos_base:
        sys.exit(f"La base es anterior a {viejos_base}: correr python codigo/run.py.")

    fuentes_pdf = ["informe/informe-idw.Rmd"] + glob.glob("codigo/sql/*.sql") + glob.glob("informe/fig_*")
    viejos_pdf = sorted(f for f in fuentes_pdf if mtime(f) > mtime(PDF))
    if viejos_pdf:
        msg = f"El PDF es anterior a {viejos_pdf}: knitear informe/informe-idw.Rmd."
        if args.sin_chequeo_pdf:
            print(f"AVISO: {msg} Empaquetando igual por --sin-chequeo-pdf.", file=sys.stderr)
        else:
            sys.exit(f"{msg} (Usar --sin-chequeo-pdf si se empaqueta en una máquina sin R.)")

    incluidos = []
    vistos = set()
    for f in ARCHIVOS + [o for o in OPCIONALES if os.path.exists(o)] + sorted(glob.glob("informe/fig_*")):
        if f not in vistos:
            vistos.add(f)
            incluidos.append(f)
    for d in CARPETAS:
        for f in sorted(glob.glob(f"{d}/*")):
            if os.path.isfile(f) and "__pycache__" not in f and f not in vistos:
                vistos.add(f)
                incluidos.append(f)

    with zipfile.ZipFile(SALIDA, "w", zipfile.ZIP_DEFLATED) as z:
        for f in incluidos:
            agregar(z, f)
        n = len(z.namelist())
    print(f"{SALIDA}: {n} archivos, {os.path.getsize(SALIDA) / 1e6:.1f} MB")


if __name__ == "__main__":
    main()

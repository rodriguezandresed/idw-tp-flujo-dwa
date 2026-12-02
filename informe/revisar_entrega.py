"""Chequeos mecánicos de la entrega (validar-tp, pasadas 6, 7 y 8). Uso: python revisar_entrega.py

Umbrales de este TP:
  - La consigna no fija límite de hojas: no se mide.
  - No hay sección de referencias ni citas: la pasada 6 no aplica.
  - Código que debe estar en el PDF: ../codigo/sql/*.sql, run.py, tests.py, tablero/*.py y figuras.py (anexo Scripts).
Excepciones declaradas: ninguna.
"""
import glob
import os
import py_compile
import re
import sys

import fitz

AQUI = os.path.dirname(os.path.abspath(__file__))
os.chdir(AQUI)
PDF = "informe-idw.pdf"
COD = "../codigo/"
CM = 72 / 2.54
MIN_PIE_CM = 0.45
MIN_PT = 6.0

# Figuras: archivo, figsize ancho (pulgadas), dpi, ancho mostrado (cm), tamaños de letra usados (pt)
FIGURAS = {
    "fig_flujo.png": dict(dpi=200, mostrado_cm=16.0, pts={"cuerpo de caja": 10.5, "DQM": 11, "MET": 10.5}),
    "fig_estrella.png": dict(dpi=200, mostrado_cm=16.0 * 0.92, pts={"cuerpo dimensión": 11, "nota al pie": 11.5,
                                                                    "cuerpo hecho": 11}),
    "fig_der_dwa.png": dict(dpi=200, mostrado_cm=16.0 * 0.90, pts={"campos y rótulos": 10.5}),
    "fig_der_dqm.png": dict(dpi=200, mostrado_cm=16.0 * 0.90, pts={"campos y rótulos": 10.5}),
    "fig_der_met.png": dict(dpi=200, mostrado_cm=16.0 * 0.90, pts={"campos y rótulos": 10.5}),
    "fig_der_dwm.png": dict(dpi=200, mostrado_cm=16.0 * 0.90, pts={"campos y rótulos": 10.5}),
}

doc = fitz.open(PDF)
texto = "\n".join(p.get_text() for p in doc)
fallas = 0


def norm(s):
    # Quita espacios y las marcas de corte de línea que agrega fvextra en el anexo (⌋, ↪).
    return re.sub(r"[\s⌋↪]+", "", s)


print(f"Páginas: {len(doc)}")

# ---- Pasada 8: código dentro del PDF y que compile
pdf_norm = norm(texto)
CODIGO = (sorted(glob.glob(COD + "sql/*.sql")) + [COD + "run.py", COD + "tests.py", COD + "verificacion.py"]
          + sorted(glob.glob(COD + "tablero/*.py")) + ["figuras.py"])
for f in CODIGO:
    lineas = [l for l in open(f, encoding="utf-8").read().splitlines() if l.strip()]
    faltan = [l for l in lineas if norm(l) not in pdf_norm]
    pct = 100 * (len(lineas) - len(faltan)) / len(lineas)
    estado = "OK " if not faltan else "FALTA"
    if faltan:
        fallas += 1
    print(f"[{estado}] {f}: {pct:.1f} % de {len(lineas)} líneas en el PDF" + (f"  ej.: {faltan[0][:60]!r}" if faltan else ""))
for f in [x for x in CODIGO if x.endswith(".py")]:
    try:
        py_compile.compile(f, doraise=True)
    except py_compile.PyCompileError as e:
        fallas += 1
        print(f"[FALLA] no compila {f}: {e}")

# ---- Pasada 7: distancia del último renglón al número de página y títulos colgados
for i, p in enumerate(doc):
    bloques = [b for b in p.get_text("blocks") if b[4].strip()]
    num = [b for b in bloques if b[4].strip() == str(i + 1)]
    resto = [b for b in bloques if b not in num]
    if num and resto:
        dist = (num[0][1] - max(b[3] for b in resto)) / CM
        if dist < MIN_PIE_CM:
            fallas += 1
            print(f"[PIE ] pág. {i + 1}: último renglón a {dist:.2f} cm del número")
    spans = [s for b in p.get_text("dict")["blocks"] for l in b.get("lines", []) for s in l["spans"]]
    if spans:
        ultimo = max(spans, key=lambda s: s["bbox"][3])
        if ultimo["size"] > 13 and ultimo["text"].strip() and not ultimo["text"].strip().isdigit():
            fallas += 1
            print(f"[TÍTULO] pág. {i + 1}: título al pie: {ultimo['text'][:50]!r}")

# ---- Pasada 7: tamaño impreso de los rótulos de figuras
for f, cfg in FIGURAS.items():
    import PIL.Image
    ancho_px = PIL.Image.open(f).size[0]
    natural_cm = ancho_px / cfg["dpi"] * 2.54
    escala = cfg["mostrado_cm"] / natural_cm
    for nombre, pt in cfg["pts"].items():
        impreso = pt * escala
        marca = "OK " if impreso >= MIN_PT else "CHICO"
        if impreso < MIN_PT:
            fallas += 1
        print(f"[{marca}] {f} {nombre}: {pt} pt → {impreso:.1f} pt impreso")

print(f"\n{fallas} hallazgo(s) mecánico(s)")
sys.exit(1 if fallas else 0)

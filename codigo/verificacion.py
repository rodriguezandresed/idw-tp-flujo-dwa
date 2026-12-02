"""Arma verificacion.sqlite para revisar el TP en SQLiteStudio.

    python run.py && python verificacion.py

Copia dwa.sqlite tal cual y le agrega los CSV originales, tal como vienen y todo en texto:
CSV_* los de Ingesta1 y CSV2_* los de Ingesta2. Así las consultas de verificacion.sql comparan
el resultado del flujo contra el origen sin pasar por el flujo. dwa.sqlite no se toca.
No forma parte del flujo ni de la entrega.
"""
import csv
import os
import sqlite3

AQUI = os.path.dirname(os.path.abspath(__file__))
os.chdir(AQUI)
SALIDA = "verificacion.sqlite"
I1 = "Datos-20261119/ingesta1/ingesta1/"
I2 = "Datos-20261119/ingesta2/ingesta2/"
CSVS = {  # tabla: (archivo, separador)
    "CSV_CATEGORIES": (I1 + "categories.csv", ","),
    "CSV_CUSTOMERS": (I1 + "customers.csv", ";"),
    "CSV_EMPLOYEES": (I1 + "employees.csv", ","),
    "CSV_EMPLOYEE_TERRITORIES": (I1 + "employee_territories.csv", ","),
    "CSV_ORDER_DETAILS": (I1 + "order_details.csv", ","),
    "CSV_ORDERS": (I1 + "orders.csv", ";"),
    "CSV_PRODUCTS": (I1 + "products.csv", ","),
    "CSV_REGIONS": (I1 + "regions.csv", ","),
    "CSV_SHIPPERS": (I1 + "shippers.csv", ","),
    "CSV_SUPPLIERS": (I1 + "suppliers.csv", ","),
    "CSV_TERRITORIES": (I1 + "territories.csv", ","),
    "CSV2_CUSTOMERS": (I2 + "customers - novedades.csv", ","),
    "CSV2_ORDERS": (I2 + "orders - novedades.csv", ","),
    "CSV2_ORDER_DETAILS": (I2 + "order_details - novedades.csv", ","),
    "CSV2_PRODUCTS": (I2 + "products - novedades.csv", ","),
    "CSV2_CUSTOMERS_SCORE": (I2 + "customers_score.csv", ";"),
    "CSV2_WORLD_DATA": (I2 + "world-data-2023.csv", ","),
}

if not os.path.exists("dwa.sqlite"):
    raise SystemExit("No existe dwa.sqlite: correr primero python run.py.")
if os.path.exists(SALIDA):
    os.remove(SALIDA)
con = sqlite3.connect(SALIDA)
with sqlite3.connect("file:dwa.sqlite?mode=ro", uri=True) as base:
    base.backup(con)
for tabla, (archivo, sep) in CSVS.items():
    with open(archivo, encoding="utf-8-sig", newline="") as f:
        lector = csv.reader(f, delimiter=sep)
        encabezado = next(lector)
        filas = [r for r in lector if r]
    cols = ", ".join(f'"{c.strip()}" TEXT' for c in encabezado)
    con.execute(f'CREATE TABLE "{tabla}" (fila INTEGER, {cols})')
    marcas = ", ".join("?" * (len(encabezado) + 1))
    con.executemany(f'INSERT INTO "{tabla}" VALUES ({marcas})', [[i + 1, *r] for i, r in enumerate(filas)])
    print(f"{tabla:24} {len(filas):6} filas  <- {archivo}")
con.commit()
con.close()
print(f"Listo: {SALIDA}. Abrirla en SQLiteStudio y correr las consultas de verificacion.sql.")

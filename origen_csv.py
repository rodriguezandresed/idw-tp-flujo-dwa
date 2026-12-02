"""Baja los CSV originales, tal como vienen y todo en texto, a origen.sqlite.

    python origen_csv.py

Sirve para comparar en SQLiteStudio el resultado del flujo contra el origen sin pasar por el
flujo: con dwa.sqlite abierta se ejecuta una vez ATTACH DATABASE '<ruta>/origen.sqlite' AS origen;
y las tablas CSV_* (Ingesta1) y CSV2_* (Ingesta2) quedan disponibles en las consultas.
No forma parte del flujo ni de la entrega.
"""
import csv
import os
import sqlite3

AQUI = os.path.dirname(os.path.abspath(__file__))
os.chdir(AQUI)
SALIDA = "origen.sqlite"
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

if os.path.exists(SALIDA):
    os.remove(SALIDA)
con = sqlite3.connect(SALIDA)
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

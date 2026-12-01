"""Copia dwa.duckdb a dwa.sqlite para revisarla con SQLiteStudio.

    python run.py && python exportar_sqlite.py

Copia todas las tablas de la base (no las vistas ni las macros, que son de DuckDB).
Además baja los CSV originales, tal como vienen y todo en texto, a tablas CSV_*: así los
resultados del flujo se pueden comparar contra el origen con SQL sin pasar por el flujo.
Solo usa el módulo sqlite3 de Python, sin extensiones.
"""
import csv
import datetime as dt
import decimal
import os
import sqlite3
import uuid

import duckdb

AQUI = os.path.dirname(os.path.abspath(__file__))
os.chdir(AQUI)
SALIDA = "dwa.sqlite"

I1 = "Datos-20261119/ingesta1/ingesta1/"
I2 = "Datos-20261119/ingesta2/ingesta2/"
CSVS = {  # tabla en SQLite: (archivo, separador)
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


def valor(x):
    """Tipos de DuckDB que sqlite3 no acepta, a texto o número."""
    if isinstance(x, (uuid.UUID, dt.date, dt.datetime, dt.time)):
        return str(x)
    if isinstance(x, decimal.Decimal):
        return float(x)
    if isinstance(x, (dict, list)):
        return str(x)
    if isinstance(x, bytes):
        return x
    return x


def tipo_sqlite(t):
    t = t.upper()
    if any(k in t for k in ("INT", "BOOL")):
        return "INTEGER"
    if any(k in t for k in ("DECIMAL", "DOUBLE", "FLOAT", "REAL")):
        return "REAL"
    if "BLOB" in t:
        return "BLOB"
    return "TEXT"


def main():
    if os.path.exists(SALIDA):
        os.remove(SALIDA)
    src = duckdb.connect("dwa.duckdb", read_only=True)
    dst = sqlite3.connect(SALIDA)

    tablas = [r[0] for r in src.execute(
        "SELECT table_name FROM duckdb_tables() WHERE NOT temporary ORDER BY table_name").fetchall()]
    for t in tablas:
        cols = src.execute("SELECT column_name, data_type FROM duckdb_columns() WHERE table_name = ? "
                           "ORDER BY column_index", [t]).fetchall()
        pk = src.execute("SELECT constraint_column_names FROM duckdb_constraints() "
                         "WHERE table_name = ? AND constraint_type = 'PRIMARY KEY'", [t]).fetchall()
        clave = (", PRIMARY KEY (" + ", ".join(f'"{c}"' for c in pk[0][0]) + ")") if pk else ""
        dst.execute(f'CREATE TABLE "{t}" (' + ", ".join(f'"{c}" {tipo_sqlite(d)}' for c, d in cols) + clave + ")")
        filas = src.execute(f'SELECT * FROM "{t}"').fetchall()
        marcas = ", ".join("?" * len(cols))
        dst.executemany(f'INSERT INTO "{t}" VALUES ({marcas})', [[valor(x) for x in f] for f in filas])
        print(f"{t:32} {len(filas):6} filas")

    for t, (archivo, sep) in CSVS.items():
        with open(archivo, encoding="utf-8-sig", errors="replace", newline="") as f:
            lector = csv.reader(f, delimiter=sep)
            encabezado = next(lector)
            filas = [r for r in lector if r]
        cols = ", ".join(f'"{c.strip()}" TEXT' for c in encabezado)
        dst.execute(f'CREATE TABLE "{t}" (fila INTEGER, {cols})')
        marcas = ", ".join("?" * (len(encabezado) + 1))
        dst.executemany(f'INSERT INTO "{t}" VALUES ({marcas})', [[i + 1, *r] for i, r in enumerate(filas)])
        print(f"{t:32} {len(filas):6} filas  <- {archivo}")

    dst.commit()
    dst.close()
    print(f"Listo: {SALIDA}")


if __name__ == "__main__":
    main()

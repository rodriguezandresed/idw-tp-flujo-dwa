"""Orquestador del flujo del DWA.

Ejecuta los scripts SQL de sql/ en el orden de PLAN sobre dwa.duckdb, creada
desde cero. Su única lógica es de control: registra cada ejecución en DQM_LOG
(inicio, fin, resultado), mantiene el inventario MET_SCRIPTS y corta ante el
primer error. Toda transformación de datos vive en los .sql.

    python run.py
"""
import datetime as dt
import os
import sys

import duckdb

AQUI = os.path.dirname(os.path.abspath(__file__))
os.chdir(AQUI)
DB = "dwa.duckdb"

# Orden de ejecución. Los scripts 1x/2x se repiten en la Ingesta2 (paso 9b).
PLAN = [
    # Estructuras de control y Metadata
    "00_crear_dqm.sql",
    "01_crear_met.sql",
    # Etapa 1 · Adquisición (Ingesta1)
    "10_txt_ingesta1.sql",
    "11_perfilar.sql",
    "12_validar.sql",
    "13_corregir.sql",
    "14_revalidar_decidir.sql",
    "15_tmp.sql",
    "16_ri_tmp.sql",
    # Etapa 2 · Ingeniería y carga inicial
    "20_crear_dwa.sql",
    "21_controles_integracion.sql",
    "22_cargar_dwa.sql",
    "23_enriquecer.sql",
    "25_memoria.sql",
    "24_perfilar_dwa.sql",
    "42_incidencias.sql",
    "90_metadata.sql",
    # Etapa 3 · Actualización (Ingesta2)
    "30_txt_ingesta2.sql",
    "11_perfilar.sql",
    "12_validar.sql",
    "13_corregir.sql",
    "31_corregir_externas.sql",
    "14_revalidar_decidir.sql",
    "15_tmp.sql",
    "32_tmp_externas.sql",
    "21_controles_integracion.sql",
    "22_cargar_dwa.sql",
    "33_vincular_paises.sql",
    "34_vincular_score.sql",
    "23_enriquecer.sql",
    "25_memoria.sql",
    "24_perfilar_dwa.sql",
    # Etapa 4 · Publicación
    "40_dp01_ventas_cliente_pais.sql",
    "41_tableros.sql",
    "42_incidencias.sql",
    "90_metadata.sql",
]


def cabecera(path):
    """Lee las líneas '-- Etapa:' y '-- Descripción:' del script."""
    etapa, desc = None, None
    with open(path, encoding="utf-8") as f:
        for linea in f:
            if not linea.startswith("--"):
                break
            if linea.startswith("-- Etapa:"):
                etapa = linea.split(":", 1)[1].strip()
            elif linea.startswith("-- Descripción:"):
                desc = linea.split(":", 1)[1].strip()
    return etapa, desc


def existe(con, tabla):
    return con.execute("select count(*) from duckdb_tables() where table_name = ?",
                       [tabla]).fetchone()[0] > 0


def main():
    if os.path.exists(DB):
        os.remove(DB)
    con = duckdb.connect(DB)
    ejecutados = []
    for script in PLAN:
        path = os.path.join("sql", script)
        etapa, desc = cabecera(path)
        sql = open(path, encoding="utf-8").read()
        inicio = dt.datetime.now()
        try:
            con.execute(sql)
            resultado, mensaje = "OK", None
        except Exception as e:  # noqa: BLE001
            resultado, mensaje = "ERROR", str(e)
        fin = dt.datetime.now()
        ejecutados.append((script, etapa, desc))
        if existe(con, "MET_SCRIPTS"):
            # Incluye los scripts que corrieron antes de que existiera el inventario.
            for s, e, d in ejecutados:
                con.execute("""insert into MET_SCRIPTS (script, etapa, descripcion)
                               select ?, ?, ? where not exists
                               (select 1 from MET_SCRIPTS where script = ?)""",
                            [s, e, d, s])
        if existe(con, "DQM_LOG"):
            con.execute("""insert into DQM_LOG (script, ingesta, inicio, fin, resultado, mensaje)
                           values (?, (select ingesta from DQM_CONTEXTO), ?, ?, ?, ?)""",
                        [script, inicio, fin, resultado, mensaje])
        print(f"{resultado:5} {script}  ({(fin - inicio).total_seconds():.2f} s)")
        if resultado != "OK":
            print(mensaje)
            con.close()
            sys.exit(1)
    con.close()


if __name__ == "__main__":
    main()

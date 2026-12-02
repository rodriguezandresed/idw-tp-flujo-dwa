"""Orquestador del flujo del DWA.

Ejecuta los scripts SQL de sql/ en el orden de PLAN sobre dwa.sqlite, creada
desde cero. Su lógica es de control: registra cada ejecución en DQM_LOG
(inicio, fin, resultado), mantiene el inventario MET_SCRIPTS y corta ante el
primer error. Toda transformación de datos vive en los .sql.

Hace una sola tarea de datos, porque SQLite no puede leer un CSV desde SQL: después
de cada script, baja a su tabla TXT_ los archivos de MET_ARCHIVOS de la ingesta en
curso que todavía no se bajaron. Copia el texto tal como viene, por posición de
columna, con el número de línea en 'fila' y NULL para la celda vacía; guarda el
encabezado original en MET_ENCABEZADOS y la huella en DQM_PROCESOS.

    python run.py
"""
import csv
import datetime as dt
import os
import sqlite3
import sys

AQUI = os.path.dirname(os.path.abspath(__file__))
os.chdir(AQUI)
DB = "dwa.sqlite"
CARGA = "run.py (carga de CSV)"

# Orden de ejecución. Los scripts 1_x y 2_x se repiten en la Ingesta2 (paso 9b).
PLAN = [
    # Estructuras de control y Metadata
    "0_1_crear_dqm.sql",
    "0_2_crear_met.sql",
    # Etapa 1 · Adquisición (Ingesta1)
    "1_1_txt_ingesta1.sql",
    "1_2_perfilar.sql",
    "1_3_validar.sql",
    "1_4_corregir.sql",
    "1_5_revalidar_decidir.sql",
    "1_6_tmp.sql",
    "1_7_ri_tmp.sql",
    # Etapa 2 · Ingeniería y carga inicial
    "2_1_crear_dwa.sql",
    "2_2_controles_integracion.sql",
    "2_3_cargar_dwa.sql",
    "2_4_enriquecer.sql",
    "2_5_memoria.sql",
    "2_6_perfilar_dwa.sql",
    "4_3_incidencias.sql",
    "9_1_metadata.sql",
    # Etapa 3 · Actualización (Ingesta2)
    "3_1_txt_ingesta2.sql",
    "1_2_perfilar.sql",
    "1_3_validar.sql",
    "1_4_corregir.sql",
    "3_2_corregir_externas.sql",
    "1_5_revalidar_decidir.sql",
    "1_6_tmp.sql",
    "3_3_tmp_externas.sql",
    "2_2_controles_integracion.sql",
    "2_3_cargar_dwa.sql",
    "3_4_vincular_paises.sql",
    "3_5_vincular_score.sql",
    "2_4_enriquecer.sql",
    "2_5_memoria.sql",
    "2_6_perfilar_dwa.sql",
    # Etapa 4 · Publicación
    "4_1_dp01_ventas_cliente_pais.sql",
    "4_2_tableros.sql",
    "4_3_incidencias.sql",
    "9_1_metadata.sql",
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
    return con.execute("select count(*) from sqlite_master where type = 'table' and name = ?",
                       [tabla]).fetchone()[0] > 0


def bajar_csv(con):
    """Baja a TXT_ los archivos de la ingesta en curso que todavía no tienen huella de carga."""
    pendientes = con.execute("""
        select a.archivo, a.separador, a.tabla_txt, a.opcional, c.ingesta
        from MET_ARCHIVOS a join DQM_CONTEXTO c on c.ingesta = a.ingesta
        where not exists (select 1 from DQM_PROCESOS p
                          where p.ingesta = a.ingesta and p.destino = a.tabla_txt and p.accion = 'CARGA'
                            and p.script = ?)""", [CARGA]).fetchall()
    for archivo, sep, tabla, opcional, ingesta in pendientes:
        columnas = [r[1] for r in con.execute(f'pragma table_info("{tabla}")') if r[1] != "fila"]
        filas = []
        if os.path.exists(archivo):
            with open(archivo, encoding="utf-8-sig", newline="") as f:
                lector = csv.reader(f, delimiter=sep, quotechar='"')
                encabezado = next(lector)
                if len(encabezado) != len(columnas):
                    raise ValueError(f"{archivo}: {len(encabezado)} columnas y {tabla} tiene {len(columnas)}")
                con.executemany("insert or replace into MET_ENCABEZADOS values (?, ?, ?)",
                                [(archivo, i + 1, h) for i, h in enumerate(encabezado)])
                filas = [r for r in lector if r]
        elif not opcional:
            raise FileNotFoundError(archivo)
        marcas = ", ".join("?" * (len(columnas) + 1))
        con.executemany(f'insert into "{tabla}" (fila, {", ".join(columnas)}) values ({marcas})',
                        [[i + 1] + [v if v != "" else None for v in r] for i, r in enumerate(filas)])
        escritas = con.execute(f'select count(*) from "{tabla}"').fetchone()[0]
        con.execute("""insert into DQM_PROCESOS (ingesta, script, origen, destino, accion, filas_leidas,
                       filas_escritas, filas_rechazadas) values (?, ?, ?, ?, 'CARGA', ?, ?, ?)""",
                    [ingesta, CARGA, os.path.basename(archivo), tabla, len(filas), escritas, len(filas) - escritas])
    con.commit()
    return len(pendientes)


def main():
    if os.path.exists(DB):
        os.remove(DB)
    con = sqlite3.connect(DB)
    ejecutados = []
    for script in PLAN:
        path = os.path.join("sql", script)
        etapa, desc = cabecera(path)
        sql = open(path, encoding="utf-8").read()
        inicio = dt.datetime.now()
        try:
            con.executescript(sql)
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
                        [script, str(inicio), str(fin), resultado, mensaje])
        con.commit()
        print(f"{resultado:5} {script}  ({(fin - inicio).total_seconds():.2f} s)")
        if resultado != "OK":
            print(mensaje)
            con.close()
            sys.exit(1)
        if existe(con, "MET_ARCHIVOS"):
            inicio = dt.datetime.now()
            try:
                n = bajar_csv(con)
                resultado, mensaje = "OK", None
            except Exception as e:  # noqa: BLE001
                n, resultado, mensaje = 1, "ERROR", str(e)
            fin = dt.datetime.now()
            if n:
                con.execute("""insert into MET_SCRIPTS (script, etapa, descripcion)
                               select ?, ?, ? where not exists (select 1 from MET_SCRIPTS where script = ?)""",
                            [CARGA, "1 · Adquisición (paso 3c) y 3 · Actualización (paso 9a)",
                             "Baja a TXT_ los archivos de MET_ARCHIVOS de la ingesta en curso (SQLite no lee CSV desde SQL)",
                             CARGA])
                con.execute("""insert into DQM_LOG (script, ingesta, inicio, fin, resultado, mensaje)
                               values (?, (select ingesta from DQM_CONTEXTO), ?, ?, ?, ?)""",
                            [CARGA, str(inicio), str(fin), resultado, mensaje])
                con.commit()
                print(f"{resultado:5} {CARGA}  ({(fin - inicio).total_seconds():.2f} s)")
                if resultado != "OK":
                    print(mensaje)
                    con.close()
                    sys.exit(1)
    con.close()


if __name__ == "__main__":
    main()

"""Tests de aceptación del TP, uno por cláusula de la consigna.

Se corren sobre dwa.duckdb después de `python run.py`:
    python tests.py
Cada test sale de una cláusula de la consigna. Los valores esperados son los
hallazgos verificados en los CSV. Sale con código 1 si alguno falla.
"""
import os
import sys

import duckdb

AQUI = os.path.dirname(os.path.abspath(__file__))
os.chdir(AQUI)
con = duckdb.connect("dwa.duckdb", read_only=True)


def q(sql, *params):
    return con.execute(sql, list(params)).fetchall()


def v(sql, *params):
    return q(sql, *params)[0][0]


TABLAS_I1 = ["categories", "customers", "employee_territories", "employees",
             "order_details", "orders", "products", "regions", "shippers",
             "suppliers", "territories"]
TABLAS_I2 = ["customers", "orders", "order_details", "products",
             "customers_score", "world_data"]
FILAS_CSV_I1 = {"categories": 8, "customers": 91, "employee_territories": 49,
                "employees": 9, "order_details": 2155, "orders": 833,
                "products": 77, "regions": 4, "shippers": 6, "suppliers": 29,
                "territories": 53}
FILAS_CSV_I2 = {"customers": 2, "orders": 6, "order_details": 14,
                "products": 3, "customers_score": 84, "world_data": 195}
DWA_ORDEN = ["DWA_DIM_TIEMPO", "DWA_DIM_PAIS", "DWA_DIM_TRANSPORTISTA",
             "DWA_DIM_EMPLEADO", "DWA_DIM_PRODUCTO", "DWA_DIM_CLIENTE",
             "DWA_DIM_PEDIDO", "DWA_FACT_VENTAS"]

TESTS = []


def test(tid, desc):
    def deco(f):
        TESTS.append((tid, desc, f))
        return f
    return deco


def tablas_db():
    return {r[0].upper() for r in q("select table_name from duckdb_tables()")}


# ---------------------------------------------------------------- T0
@test("T0.1", "Inventario de scripts = archivos de sql/")
def _():
    archivos = {f for f in os.listdir("sql") if f.endswith(".sql")}
    inventario = {r[0] for r in q("select script from MET_SCRIPTS")}
    assert archivos == inventario, (archivos ^ inventario)


@test("T0.2", "Cada script tiene LOG con inicio, fin y resultado OK")
def _():
    assert v("""select count(*) from MET_SCRIPTS s where not exists (
                select 1 from DQM_LOG l where l.script = s.script
                and l.inicio is not null and l.fin >= l.inicio
                and l.resultado = 'OK')""") == 0
    assert v("select count(*) from DQM_LOG where resultado <> 'OK'") == 0


@test("T0.3", "Controles persistidos para todos los campos de cada ingesta")
def _():
    for ing, tablas in ((1, TABLAS_I1), (2, TABLAS_I2)):
        faltan = q("""select f.tabla, f.campo from MET_FORMATO f
                      where f.tabla in (select unnest(?::varchar[]))
                      and not exists (select 1 from DQM_CONTROLES c
                        where c.ingesta = ? and c.tabla = f.tabla
                        and c.campo = f.campo and c.tipo_control = 'FORMATO')""",
                   tablas, ing)
        assert not faltan, (ing, faltan[:5])


@test("T0.4", "Perfilado con totales de control por tabla y campo")
def _():
    for ing, tablas in ((1, TABLAS_I1), (2, TABLAS_I2)):
        got = {r[0] for r in q("""select distinct tabla from DQM_PERFIL
                                  where ingesta = ? and tabla not like 'DWA%'""", ing)}
        assert got == set(tablas), (ing, got ^ set(tablas))
    assert v("""select count(*) from DQM_PERFIL
                where filas is null or nulos is null or distintos is null""") == 0


@test("T0.5", "Toda tabla TMP/DWA/DWM/DP con filas tiene huella en DQM_PROCESOS")
def _():
    destinos = {r[0].upper() for r in q("select distinct destino from DQM_PROCESOS")}
    sin_huella = []
    for t in tablas_db():
        if t.startswith(("TMP_", "DWA_", "DWM_", "DP")) and v(f'select count(*) from "{t}"') > 0:
            if t not in destinos:
                sin_huella.append(t)
    assert not sin_huella, sin_huella


# ---------------------------------------------------------------- T1
@test("T1.1", "11 tablas TXT de Ingesta1 con todos los campos en texto")
def _():
    for t in TABLAS_I1:
        tipos = q("""select column_name, data_type from duckdb_columns()
                     where table_name = ? and column_name <> 'fila'""", f"TXT_{t.upper()}")
        assert tipos, t
        assert all(d == "VARCHAR" for _, d in tipos), (t, tipos)


@test("T1.2", "11 tablas TMP con tipos del DER y clave primaria")
def _():
    for t in TABLAS_I1:
        n = v("""select count(*) from duckdb_constraints()
                 where table_name = ? and constraint_type = 'PRIMARY KEY'""", f"TMP_{t.upper()}")
        assert n == 1, t
    assert v("""select data_type from duckdb_columns()
                where table_name = 'TMP_ORDERS' and column_name = 'orderDate'""") == "TIMESTAMP"


@test("T1.3", "Filas de cada TXT = filas del CSV (Ingesta1)")
def _():
    for t, n in FILAS_CSV_I1.items():
        got = v("""select filas_escritas from DQM_PROCESOS
                   where ingesta = 1 and destino = ?""", f"TXT_{t.upper()}")
        assert got == n, (t, got, n)


@test("T1.4", "La validación detecta exactamente las fechas centinela, los MX y los códigos postales")
def _():
    got = set(q("""select tabla, campo, tipo_control, count(*) from DQM_ERRORES
                   where ingesta = 1 and momento = 'antes' group by all"""))
    esperado = {("orders", "orderDate", "FORMATO", 3),
                ("orders", "requiredDate", "FORMATO", 3),
                ("customers", "country", "DOMINIO", 2),
                ("customers", "postalCode", "DOMINIO", 8),
                ("orders", "shipPostalCode", "DOMINIO", 66)}
    assert got == esperado, got ^ esperado


@test("T1.4b", "Cada error tiene su corrección registrada y la revalidación da 0")
def _():
    assert v("select count(*) from DQM_CORRECCIONES where ingesta = 1") == 82
    assert v("""select count(*) from DQM_CORRECCIONES
                where regla is null or valor_anterior is null""") == 0
    assert v("select count(*) from DQM_ERRORES where ingesta = 1 and momento = 'despues'") == 0


@test("T1.5", "Validación de PK: 0 duplicados en las 11 tablas")
def _():
    r = q("""select tabla, errores from DQM_CONTROLES
             where ingesta = 1 and tipo_control = 'PK' and momento = 'antes'""")
    assert len(r) == 11 and all(e == 0 for _, e in r), r


@test("T1.6", "Perfilado registra los nulos estructurales y outliers")
def _():
    esperado = {("customers", "region"): 60, ("suppliers", "region"): 20,
                ("orders", "shipRegion"): 509, ("employees", "reportsTo"): 1}
    for (t, c), n in esperado.items():
        got = v("select nulos from DQM_PERFIL where ingesta = 1 and tabla = ? and campo = ?", t, c)
        assert got == n, (t, c, got)
    assert v("""select count(*) from DQM_PERFIL where ingesta = 1
                and tabla = 'order_details' and campo = 'quantity'
                and outliers is not null""") == 1


@test("T1.7", "TXT → TMP sin rechazos (TMP_ORDERS = 833)")
def _():
    for t, n in FILAS_CSV_I1.items():
        got = q("""select filas_escritas, filas_rechazadas from DQM_PROCESOS
                   where ingesta = 1 and destino = ?""", f"TMP_{t.upper()}")
        assert got == [(n, 0)], (t, got)


@test("T1.8", "Integridad referencial sobre TMP: 11 FK, 0 huérfanos")
def _():
    r = q("""select tabla, campo, errores from DQM_CONTROLES
             where ingesta = 1 and tipo_control = 'RI_TMP'""")
    assert len(r) == 11 and all(e == 0 for *_, e in r), r


@test("T1.9", "Las tablas DQM existen y tienen filas de la Ingesta1")
def _():
    for t in ["DQM_LOG", "DQM_PROCESOS", "DQM_CONTROLES", "DQM_ERRORES",
              "DQM_CORRECCIONES", "DQM_PERFIL", "DQM_DECISIONES"]:
        assert v(f"select count(*) from {t} where ingesta = 1") > 0, t


# ---------------------------------------------------------------- T2
@test("T2.1", "Metadata describe todas las tablas y todos sus campos")
def _():
    # Objetos del usuario en el esquema main (sin las vistas de sistema de DuckDB).
    sin_ent = q("""select table_name from duckdb_tables() t where schema_name = 'main'
                   and not exists (select 1 from MET_ENTIDADES e where upper(e.tabla) = upper(t.table_name))
                   union all
                   select view_name from duckdb_views() v where not internal and schema_name = 'main'
                   and not exists (select 1 from MET_ENTIDADES e where upper(e.tabla) = upper(v.view_name))""")
    assert not sin_ent, sin_ent
    sin_att = q("""select table_name, column_name from duckdb_columns() c
                   where not internal and schema_name = 'main'
                   and not exists (select 1 from MET_ATRIBUTOS a
                     where upper(a.tabla) = upper(c.table_name) and lower(a.campo) = lower(c.column_name))""")
    assert not sin_att, sin_att[:5]
    sin_desc = q("select tabla, campo from MET_ATRIBUTOS where descripcion is null")
    assert not sin_desc, (len(sin_desc), sin_desc[:5])


@test("T2.2", "Modelo dimensional, Memoria y Enriquecimiento documentados")
def _():
    t = tablas_db()
    for x in DWA_ORDEN + ["DWM_HISTORIA"]:
        assert x in t, x
    cols = {r[0] for r in q("select column_name from duckdb_columns() where table_name = 'DWA_FACT_VENTAS'")}
    assert {"importe_neto", "dias_entrega", "entrega_tardia"} <= cols, cols
    assert v("""select count(*) from MET_ATRIBUTOS
                where (tabla like 'DWA_%' or tabla like 'DWM_%') and descripcion is null""") == 0
    assert v("""select count(*) from MET_ATRIBUTOS where tabla = 'DWA_FACT_VENTAS'
                and campo = 'importe_neto' and capa = 'Enriquecimiento'""") == 1


@test("T2.3", "Diseño del DQM documentado en Metadata")
def _():
    assert v("""select count(*) from MET_ENTIDADES
                where tabla like 'DQM_%' and descripcion is null""") == 0
    assert v("select count(*) from MET_ENTIDADES where tabla like 'DQM_%'") >= 7


@test("T2.4", "Controles de ingesta con indicador, umbral y decisión por tabla")
def _():
    r = q("""select tabla, decision from DQM_DECISIONES
             where ingesta = 1 and etapa = 'INGESTA'
             and indicador is not null and umbral is not null""")
    assert {t for t, _ in r} == set(TABLAS_I1), r
    assert all(d == "ACEPTADA" for _, d in r), r


@test("T2.5", "Controles de integración con indicador, umbral y decisión")
def _():
    r = q("""select tabla, decision from DQM_DECISIONES
             where ingesta = 1 and etapa = 'INTEGRACION' and umbral is not null""")
    assert r and all(d == "ACEPTADA" for _, d in r), r


@test("T2.6", "Hecho: 2155 líneas de Ingesta1 y misma suma que el CSV")
def _():
    assert v("select count(*) from DWA_FACT_VENTAS where ingesta_alta = 1") == 2155
    esperado = v("""select sum(unitPrice * quantity * (1 - discount))
                    from read_csv('Datos-20261119/ingesta1/ingesta1/order_details.csv')""")
    got = v("select sum(importe_neto) from DWA_FACT_VENTAS where ingesta_alta = 1")
    assert abs(got - esperado) < 0.01, (got, esperado)


@test("T2.7", "Ninguna clave del hecho queda sin dimensión")
def _():
    for fk, dim, pk in [("cliente_sk", "DWA_DIM_CLIENTE", "cliente_sk"),
                        ("producto_sk", "DWA_DIM_PRODUCTO", "producto_sk"),
                        ("empleado_sk", "DWA_DIM_EMPLEADO", "empleado_sk"),
                        ("transportista_sk", "DWA_DIM_TRANSPORTISTA", "transportista_sk"),
                        ("pedido_sk", "DWA_DIM_PEDIDO", "pedido_sk"),
                        ("fecha_pedido_sk", "DWA_DIM_TIEMPO", "fecha_sk"),
                        ("fecha_envio_sk", "DWA_DIM_TIEMPO", "fecha_sk")]:
        n = v(f"""select count(*) from DWA_FACT_VENTAS f
                  where not exists (select 1 from {dim} d where d.{pk} = f.{fk})""")
        assert n == 0, (fk, n)


@test("T2.8", "México estandarizado y códigos postales a 5 dígitos")
def _():
    assert v("select count(*) from DWA_DIM_CLIENTE where pais = 'Mexico'") == 5
    assert v("select count(*) from DWA_DIM_CLIENTE where pais = 'MX'") == 0
    assert v("""select count(*) from DWA_DIM_CLIENTE
                where pais in ('Mexico','Spain','Germany') and length(codigo_postal) <> 5""") == 0
    assert v("""select count(*) from DWA_DIM_PEDIDO
                where pais_envio in ('Mexico','Spain','Germany') and length(codigo_postal_envio) <> 5""") == 0


@test("T2.9", "La carga del DWA respeta el orden de prevalencia")
def _():
    orden = [r[0] for r in q("""select destino from DQM_PROCESOS
                               where ingesta = 1 and destino like 'DWA_%'
                               group by destino order by min(proceso_id)""")]
    assert orden == DWA_ORDEN, orden


@test("T2.10", "Descriptivos de cada entidad del DWA en el DQM después de cada carga")
def _():
    dwa = {t for t in DWA_ORDEN}
    for ing in (1, 2):
        got = {r[0] for r in q("select distinct tabla from DQM_PERFIL where ingesta = ? and tabla like 'DWA%'", ing)}
        assert got == dwa, (ing, got ^ dwa)


# ---------------------------------------------------------------- T3
@test("T3.1", "Ingesta2 persistida en área temporal")
def _():
    t = tablas_db()
    for x in ["TXT_CUSTOMERS_SCORE", "TXT_WORLD_DATA", "TMP_CUSTOMERS_SCORE", "TMP_WORLD_DATA"]:
        assert x in t, x
    for tb, n in FILAS_CSV_I2.items():
        got = v("select filas_escritas from DQM_PROCESOS where ingesta = 2 and destino = ?",
                f"TXT_{tb.upper()}")
        assert got == n, (tb, got, n)


@test("T3.2", "Los controles de Ingesta1 se repiten sobre Ingesta2")
def _():
    got = {r[0] for r in q("""select distinct tabla from DQM_CONTROLES
                             where ingesta = 2 and tipo_control = 'FORMATO'""")}
    assert got == set(TABLAS_I2), got ^ set(TABLAS_I2)


@test("T3.3", "Pedidos: 11078 corregido a OLDWO, 3 modificaciones, 3 altas, 14 líneas")
def _():
    assert v("select cliente_id from DWA_DIM_PEDIDO where pedido_id = 11078") == "OLDWO"
    assert q("""select valor_anterior, valor_nuevo, regla from DQM_CORRECCIONES
                where ingesta = 2 and tabla = 'orders' and campo = 'customerID'""") == \
        [("XXXXX", "OLDWO", "CLIENTE_POR_ENVIO")]
    mod = {r[0] for r in q("""select distinct clave from DWM_HISTORIA
                             where ingesta = 2 and entidad = 'DWA_DIM_PEDIDO'""")}
    assert mod == {"11078", "11079", "11080"}, mod
    altas = {r[0] for r in q("select pedido_id from DWA_DIM_PEDIDO where ingesta_alta = 2")}
    assert altas == {11081, 11082, 11083}, altas
    assert v("select count(*) from DWA_FACT_VENTAS where ingesta_alta = 2") == 14


@test("T3.4", "ALFKI y ANATR actualizados con las novedades")
def _():
    assert q("""select empresa, cargo_contacto, ciudad from DWA_DIM_CLIENTE
                where cliente_id = 'ALFKI'""") == [("Alfredo Quiroga", "Sales Associate", "Frankfurt")]
    assert q("""select direccion, ciudad, codigo_postal, pais from DWA_DIM_CLIENTE
                where cliente_id = 'ANATR'""") == [("Amenabar 3877", "Monterrey", "05021", "Mexico")]


@test("T3.5", "Memoria: una fila por campo modificado (clientes, precios, pedidos)")
def _():
    cli = set(q("""select clave, campo from DWM_HISTORIA
                   where ingesta = 2 and entidad = 'DWA_DIM_CLIENTE'"""))
    assert cli == {("ALFKI", "empresa"), ("ALFKI", "cargo_contacto"), ("ALFKI", "ciudad"),
                   ("ANATR", "direccion"), ("ANATR", "ciudad")}, cli
    prod = set(q("""select clave, campo, valor_anterior::decimal(10,2), valor_nuevo::decimal(10,2)
                    from DWM_HISTORIA where ingesta = 2 and entidad = 'DWA_DIM_PRODUCTO'"""))
    from decimal import Decimal as D
    assert prod == {("6", "precio_lista", D("25.00"), D("27.00")),
                    ("7", "precio_lista", D("30.00"), D("33.10")),
                    ("12", "precio_lista", D("38.00"), D("41.20"))}, prod
    assert v("""select count(*) from DWM_HISTORIA where entidad = 'DWA_DIM_PEDIDO'
                and clave = '11078' and campo = 'fecha_pedido' and valor_anterior is null""") == 1


@test("T3.6", "Enriquecimiento recalculado para las líneas nuevas")
def _():
    assert v("""select count(*) from DWA_FACT_VENTAS where ingesta_alta = 2
                and (importe_neto is null or dias_entrega is null or entrega_tardia is null)""") == 0


@test("T3.7", "DQM y Metadata actualizados en la Ingesta2")
def _():
    assert v("select count(*) from DQM_PROCESOS where ingesta = 2") > 0
    assert v("select count(*) from DQM_DECISIONES where ingesta = 2") > 0
    assert v("select count(*) from MET_ENTIDADES where ingesta_actualizacion = 2") > 0


@test("T3.8", "Países de clientes, proveedores y envíos vinculados con world-data")
def _():
    assert v("""select count(*) from DWA_DIM_PAIS p
                where p.nombre_world is null and (
                  p.pais in (select pais from DWA_DIM_CLIENTE)
                  or p.pais in (select pais_proveedor from DWA_DIM_PRODUCTO)
                  or p.pais in (select pais_envio from DWA_DIM_PEDIDO))""") == 0
    assert v("select count(*) from DWA_DIM_CLIENTE where pais_sk is null") == 0
    assert v("select count(*) from DWA_DIM_PAIS where poblacion is not null") > 0


@test("T3.9", "Score: 83 clientes con score (MEREP = 4), 8 sin score")
def _():
    assert v("select count(*) from DWA_DIM_CLIENTE where score is not null") == 83
    assert v("select count(*) from DWA_DIM_CLIENTE where score is null") == 8
    assert v("select score from DWA_DIM_CLIENTE where cliente_id = 'MEREP'") == 4


@test("T3.10", "Decisión por ingesta: Ingesta1 total, Ingesta2 parcial (1 fila de world-data rechazada)")
def _():
    dec = dict(q("""select ingesta, any_value(decision) from DQM_DECISIONES
                    where etapa = 'INGESTA_GLOBAL' group by ingesta"""))
    assert dec == {1: "TOTAL", 2: "PARCIAL"}, dec
    assert q("""select filas_leidas, filas_escritas, filas_rechazadas from DQM_PROCESOS
                where ingesta = 2 and destino = 'TMP_WORLD_DATA'""") == [(195, 194, 1)]
    assert v("""select count(*) from DQM_ERRORES where ingesta = 2 and momento = 'despues'
                and tabla = 'world_data' and campo = 'pais' and tipo_control = 'TEXTO'""") == 1


@test("T3.11", "Caracteres corruptos de world-data detectados y anulados")
def _():
    assert v("""select count(*) from DQM_ERRORES where ingesta = 2 and momento = 'antes'
                and tipo_control = 'TEXTO'""") == 24
    assert v("select count(*) from DQM_CORRECCIONES where regla = 'CARACTER_CORRUPTO'") == 23
    assert v("select capital from DWA_DIM_PAIS where pais = 'Brazil'") is None
    assert v("""select count(*) from DWA_DIM_PAIS
                where capital like '%' || chr(65533) || '%' or pais like '%' || chr(65533) || '%'""") == 0


# ---------------------------------------------------------------- T4
@test("T4.1", "DP01 existe y no está vacío")
def _():
    assert v("select count(*) from DP01_VENTAS_CLIENTE_PAIS") > 0


@test("T4.2", "Huella del DP en DQM y Metadata")
def _():
    assert v("select count(*) from DQM_PROCESOS where destino = 'DP01_VENTAS_CLIENTE_PAIS'") >= 1
    assert v("""select count(*) from MET_ENTIDADES
                where tabla = 'DP01_VENTAS_CLIENTE_PAIS' and descripcion is not null""") == 1


@test("T4.3", "El DP usa campos de Ingesta2 (score y país)")
def _():
    assert v("select count(*) from DP01_VENTAS_CLIENTE_PAIS where score is not null") > 0
    assert v("select count(*) from DP01_VENTAS_CLIENTE_PAIS where pbi_per_capita is not null") > 0


@test("T4.4", "Ventas del DP = ventas del hecho en 1998")
def _():
    dp = v("select sum(importe_neto) from DP01_VENTAS_CLIENTE_PAIS")
    fact = v("""select sum(f.importe_neto) from DWA_FACT_VENTAS f
                join DWA_DIM_TIEMPO t on t.fecha_sk = f.fecha_pedido_sk where t.anio = 1998""")
    assert abs(dp - fact) < 0.01, (dp, fact)


@test("T4.5", "Tableros registrados y ejecutables (DP01 y DQM)")
def _():
    assert v("select count(*) from MET_TABLEROS") == 2
    assert v("""select count(*) from DQM_PROCESOS
                where accion = 'PUBLICACION' and destino like 'tablero/%'""") == 2
    from streamlit.testing.v1 import AppTest
    sys.path.insert(0, os.path.join(AQUI, "tablero"))
    for archivo in ["tablero/ventas.py", "tablero/calidad.py"]:
        for ingesta in (1, 2):
            at = AppTest.from_file(archivo, default_timeout=60)
            at.run()
            if archivo.endswith("calidad.py"):
                at.sidebar.radio[0].set_value(ingesta).run()
            assert not at.exception, (archivo, ingesta, [e.value for e in at.exception])


if __name__ == "__main__":
    fallas = 0
    for tid, desc, f in TESTS:
        try:
            f()
            print(f"PASS {tid:6} {desc}")
        except Exception as e:  # noqa: BLE001
            fallas += 1
            print(f"FAIL {tid:6} {desc}\n       {type(e).__name__}: {str(e)[:400]}")
    print(f"\n{len(TESTS) - fallas}/{len(TESTS)} tests OK")
    sys.exit(1 if fallas else 0)

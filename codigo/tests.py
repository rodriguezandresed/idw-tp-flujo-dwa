"""Tests de aceptación del TP, uno por cláusula de la consigna.

Se corren sobre dwa.sqlite después de `python run.py`:
    python tests.py
Cada test sale de una cláusula de la consigna. Los valores esperados son los
hallazgos verificados en los CSV. Sale con código 1 si alguno falla.
"""
import csv
import os
import sqlite3
import sys

AQUI = os.path.dirname(os.path.abspath(__file__))
os.chdir(AQUI)
con = sqlite3.connect("file:dwa.sqlite?mode=ro", uri=True)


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
             "DWA_DIM_DESTINO", "DWA_FACT_PEDIDOS", "DWA_FACT_VENTAS"]

TESTS = []


def test(tid, desc):
    def deco(f):
        TESTS.append((tid, desc, f))
        return f
    return deco


def tablas_db():
    return {r[0].upper() for r in q("select name from sqlite_master where type = 'table' and name not like 'sqlite%'")}


def columnas(tabla):
    """Nombre, tipo declarado y posición en la clave primaria de cada columna."""
    return q("select name, type, pk from pragma_table_info(?)", tabla)


def csv_filas(ruta, sep=","):
    with open(ruta, encoding="utf-8-sig", newline="") as f:
        return list(csv.DictReader(f, delimiter=sep))


# Columnas de todas las tablas y vistas de la base.
COLUMNAS_SQL = """select m.name as tabla, c.name as campo from sqlite_master m, pragma_table_info(m.name) c
                  where m.type in ('table', 'view') and m.name not like 'sqlite%'"""


# ---------------------------------------------------------------- T0
@test("T0.1", "Inventario de scripts = archivos de sql/")
def _():
    archivos = {f for f in os.listdir("sql") if f.endswith(".sql")}
    inventario = {r[0] for r in q("select script from MET_SCRIPTS")}
    # Además de los .sql, el inventario lista la carga de CSV de run.py.
    assert "run.py (carga de CSV)" in inventario
    assert archivos == inventario - {"run.py (carga de CSV)"}, (archivos ^ inventario)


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
        marcas = ", ".join("?" * len(tablas))
        faltan = q(f"""select f.tabla, f.campo from MET_FORMATO f
                      where f.tabla in ({marcas})
                      and not exists (select 1 from DQM_CONTROLES c
                        where c.ingesta = ? and c.tabla = f.tabla
                        and c.campo = f.campo and c.tipo_control = 'FORMATO')""",
                   *tablas, ing)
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
        tipos = [(c, d) for c, d, _ in columnas(f"TXT_{t.upper()}") if c != "fila"]
        assert tipos, t
        assert all(d == "VARCHAR" for _, d in tipos), (t, tipos)


@test("T1.2", "11 tablas TMP con tipos del DER y clave primaria")
def _():
    for t in TABLAS_I1:
        assert any(pk for *_, pk in columnas(f"TMP_{t.upper()}")), t
    assert dict((c, d) for c, d, _ in columnas("TMP_ORDERS"))["orderDate"] == "TIMESTAMP"


@test("T1.3", "Filas de cada TXT = filas del CSV (Ingesta1)")
def _():
    for t, n in FILAS_CSV_I1.items():
        got = v("""select filas_escritas from DQM_PROCESOS
                   where ingesta = 1 and destino = ?""", f"TXT_{t.upper()}")
        assert got == n, (t, got, n)


@test("T1.4", "La validación detecta exactamente las fechas centinela, los MX y los códigos postales")
def _():
    got = set(q("""select tabla, campo, tipo_control, count(*) from DQM_ERRORES
                   where ingesta = 1 and proposito = 'diagnostico' group by tabla, campo, tipo_control"""))
    esperado = {("orders", "orderDate", "FORMATO", 3),
                ("orders", "requiredDate", "FORMATO", 3),
                ("customers", "country", "DOMINIO", 2),
                ("customers", "postalCode", "DOMINIO", 8),
                ("orders", "shipPostalCode", "DOMINIO", 66),
                ("customers", "city", "DOMINIO", 1),
                ("customers", "companyName", "TEXTO", 1),
                ("customers", "address", "TEXTO", 3),
                ("employees", "notes", "TEXTO", 8),
                ("orders", "shipAddress", "TEXTO", 28),
                ("products", "quantityPerUnit", "TEXTO", 1),
                ("suppliers", "region", "COMPLETITUD", 1),
                ("customers", "companyName", "COHERENCIA", 1),
                ("customers", "address", "COHERENCIA", 2)}
    assert got == esperado, got ^ esperado


@test("T1.4b", "Cada error tiene su corrección registrada y la revalidación da 0")
def _():
    assert v("select count(*) from DQM_CORRECCIONES where ingesta = 1") == 82 + 2 + 41 + 1 + 3
    assert v("""select count(*) from DQM_CORRECCIONES
                where regla is null or valor_anterior is null""") == 0
    assert v("select count(*) from DQM_ERRORES where ingesta = 1 and proposito = 'filtro'") == 0


@test("T1.10", "Recuperación desde otros datos: dirección de QUEDE, espacios dobles y región por ciudad")
def _():
    assert q("select direccion, ciudad from DWA_DIM_CLIENTE where cliente_id = 'QUEDE'") == \
        [("Rua da Panificadora 12", "Rio de Janeiro")]
    assert set(q("""select campo, regla from DQM_CORRECCIONES
                    where tabla = 'customers' and clave = 'QUEDE'""")) == \
        {("city", "DIRECCION_POR_ENVIO"), ("address", "DIRECCION_POR_ENVIO")}
    for t, cols in [("DWA_DIM_CLIENTE", ["empresa", "direccion"]), ("DWA_DIM_DESTINO", ["nombre_envio", "direccion_envio"]),
                    ("DWA_DIM_PRODUCTO", ["cantidad_por_unidad", "nombre"])]:
        for c in cols:
            assert v(f"select count(*) from {t} where {c} like '%  %'") == 0, (t, c)
    assert v("select empresa from DWA_DIM_CLIENTE where cliente_id = 'WOLZA'") == "Wolski Zajazd"
    assert v("select count(*) from DQM_CORRECCIONES where regla = 'ESPACIOS_DOBLES'") == 41
    assert q("""select clave, valor_nuevo from DQM_CORRECCIONES
                where regla = 'REGION_POR_CIUDAD'""") == [("10", "SP")]
    assert v("select empresa from DWA_DIM_CLIENTE where cliente_id = 'BLONP'") == "Blondel père et fils"
    assert dict(q("""select cliente_id, direccion from DWA_DIM_CLIENTE
                     where cliente_id in ('BOLID', 'COMMI')""")) == \
        {"BOLID": "C/ Araquil 67", "COMMI": "Av. dos Lusíadas 23"}
    # Diferencias legítimas que ninguna regla toca: solo tildes o un apóstrofo.
    assert dict(q("""select cliente_id, empresa from DWA_DIM_CLIENTE
                     where cliente_id in ('GALED', 'TRADH')""")) == \
        {"GALED": "Galería del gastrónomo", "TRADH": "Tradição Hipermercados"}
    assert v("""select valor_anterior from DWM_HISTORIA where entidad = 'DWA_DIM_CLIENTE'
                and clave = 'ALFKI' and campo = 'empresa'""") == "Alfreds Futterkiste"


@test("T1.5", "Validación de PK: 0 duplicados en las 11 tablas")
def _():
    r = q("""select tabla, errores from DQM_CONTROLES
             where ingesta = 1 and tipo_control = 'PK' and proposito = 'diagnostico'""")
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
    # Tablas y vistas de la base (sin las internas de SQLite).
    sin_ent = q("""select name from sqlite_master m where type in ('table', 'view') and name not like 'sqlite%'
                   and not exists (select 1 from MET_ENTIDADES e where upper(e.tabla) = upper(m.name))""")
    assert not sin_ent, sin_ent
    sin_att = q(f"""select * from ({COLUMNAS_SQL}) c
                   where not exists (select 1 from MET_ATRIBUTOS a
                     where upper(a.tabla) = upper(c.tabla) and lower(a.campo) = lower(c.campo))""")
    assert not sin_att, sin_att[:5]
    sin_desc = q("select tabla, campo from MET_ATRIBUTOS where descripcion is null")
    assert not sin_desc, (len(sin_desc), sin_desc[:5])


@test("T2.2", "Modelo dimensional, Memoria y Enriquecimiento documentados")
def _():
    t = tablas_db()
    for x in DWA_ORDEN + ["DWM_HISTORIA"]:
        assert x in t, x
    cols = {c for c, *_ in columnas("DWA_FACT_VENTAS")}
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
    esperado = sum(float(r["unitPrice"]) * int(r["quantity"]) * (1 - float(r["discount"]))
                   for r in csv_filas("Datos-20261119/ingesta1/ingesta1/order_details.csv"))
    got = v("select sum(importe_neto) from DWA_FACT_VENTAS where ingesta_alta = 1")
    assert abs(got - esperado) < 0.01, (got, esperado)


@test("T2.7", "Ninguna clave del hecho queda sin dimensión")
def _():
    for fk, dim, pk in [("cliente_sk", "DWA_DIM_CLIENTE", "cliente_sk"),
                        ("producto_sk", "DWA_DIM_PRODUCTO", "producto_sk"),
                        ("empleado_sk", "DWA_DIM_EMPLEADO", "empleado_sk"),
                        ("transportista_sk", "DWA_DIM_TRANSPORTISTA", "transportista_sk"),
                        ("pedido_id", "DWA_FACT_PEDIDOS", "pedido_id"),
                        ("destino_sk", "DWA_DIM_DESTINO", "destino_sk"),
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
    assert v("""select count(*) from DWA_DIM_DESTINO
                where pais_envio in ('Mexico','Spain','Germany') and length(codigo_postal_envio) <> 5""") == 0


@test("T2.9", "La carga del DWA respeta el orden de prevalencia")
def _():
    orden = [r[0] for r in q("""select destino from DQM_PROCESOS
                               where ingesta = 1 and destino like 'DWA_%' and accion <> 'BAJA'
                               group by destino order by min(proceso_id)""")]
    assert orden == DWA_ORDEN, orden


@test("T2.10", "Descriptivos de cada entidad del DWA en el DQM después de cada carga")
def _():
    dwa = {t for t in DWA_ORDEN}
    for ing in (1, 2):
        got = {r[0] for r in q("select distinct tabla from DQM_PERFIL where ingesta = ? and tabla like 'DWA%'", ing)}
        assert got == dwa, (ing, got ^ dwa)


@test("T2.11", "Linaje: cada campo de TXT, TMP, DWA y DP01 tiene origen, y el origen existe")
def _():
    sin = q(f"""select * from ({COLUMNAS_SQL}) c
               where (tabla like 'TXT\\_%' escape '\\' or tabla like 'TMP\\_%' escape '\\'
                      or tabla like 'DWA\\_%' escape '\\' or tabla like 'DP01\\_%' escape '\\')
               and not exists (select 1 from MET_LINAJE l
                 where l.tabla = c.tabla and lower(l.campo) = lower(c.campo))""")
    assert not sin, (len(sin), sin[:8])
    # Origen que nombra una tabla o vista de la base: existe y tiene el campo.
    roto = q(f"""select l.tabla, l.campo, l.origen_tabla, l.origen_campo from MET_LINAJE l
                where l.origen_tabla in (select name from sqlite_master)
                and l.origen_campo is not null
                and not exists (select 1 from ({COLUMNAS_SQL}) c
                  where c.tabla = l.origen_tabla and lower(c.campo) = lower(l.origen_campo))""")
    assert not roto, roto[:8]
    # Origen que no está en la base: es un archivo de la ingesta.
    otros = q("""select distinct origen_tabla from MET_LINAJE
                 where origen_tabla is not null and origen_tabla not in (select name from sqlite_master)
                 and origen_tabla not like '%.csv'""")
    assert not otros, otros


@test("T2.12", "Pedido degenerado en los hechos; flete y totales en DWA_FACT_PEDIDOS; destino como dimensión")
def _():
    assert "DWA_DIM_PEDIDO" not in tablas_db()
    cols = {c for c, *_ in columnas("DWA_FACT_PEDIDOS")}
    assert not cols & {"cliente_id", "empleado_id", "transportista_id", "nombre_envio", "pais_envio"}, cols
    assert [c for c, _, pk in columnas("DWA_FACT_PEDIDOS") if pk] == ["pedido_sk"]
    assert v("select count(*) from DWA_FACT_PEDIDOS") == 836
    assert v("select count(*) from DWA_FACT_PEDIDOS where cantidad_lineas = 0") == 0
    flete_csv = sum(float(r["freight"]) for r in csv_filas("Datos-20261119/ingesta1/ingesta1/orders.csv", ";")
                    if r["orderID"] not in ("11078", "11079", "11080")) + \
        sum(float(r["freight"]) for r in csv_filas("Datos-20261119/ingesta2/ingesta2/orders - novedades.csv"))
    assert abs(float(v("select sum(flete) from DWA_FACT_PEDIDOS")) - flete_csv) < 0.01
    assert v("""select count(*) from DWA_FACT_PEDIDOS p
                join (select pedido_id, sum(importe_neto) s from DWA_FACT_VENTAS group by pedido_id) f using (pedido_id)
                where abs(p.importe_total - f.s) > 0.001""") == 0
    for fk in ["cliente_sk", "empleado_sk", "transportista_sk", "destino_sk", "pais_envio_sk", "fecha_pedido_sk"]:
        assert v(f"select count(*) from DWA_FACT_PEDIDOS where {fk} is null") == 0, fk
    # Un destino por combinación distinta de datos de envío.
    assert v("""select count(*) from (select nombre_envio, direccion_envio, ciudad_envio, region_envio,
                codigo_postal_envio, pais_envio from DWA_DIM_DESTINO
                group by nombre_envio, direccion_envio, ciudad_envio, region_envio, codigo_postal_envio, pais_envio
                having count(*) > 1)""") == 0


@test("T2.13", "Claves UUID v7 en todas las tablas que genera el flujo")
def _():
    # Las TXT_ y TMP_ conservan las claves del origen; DQM_CONTEXTO es una sola fila de
    # configuración y la dimensión tiempo usa la clave AAAAMMDD, igual en cualquier base.
    propias = [t for t in tablas_db()
               if t.startswith(("DQM_", "DWA_", "DWM_")) or t == "MET_LINAJE"]
    propias = [t for t in propias if t not in ("DQM_CONTEXTO", "DWA_DIM_TIEMPO")]
    uuid7 = "'________-____-7___-____-____________'"
    for t in propias:
        pk = [(c, tipo) for c, tipo, k in columnas(t) if k]
        assert len(pk) == 1 and pk[0][1] == "VARCHAR(36)", (t, pk)
        c = pk[0][0]
        malos = v(f"""select count(*) from {t} where {c} is null or {c} not like {uuid7}
                      or substr({c}, 20, 1) not in ('8', '9', 'a', 'b')
                      or {c} glob '*[^0-9a-f-]*'""")
        assert malos == 0, (t, c, malos)
    # En DQM_LOG y DQM_PROCESOS el orden por identificador es el orden de ejecución.
    for t, c in (("DQM_LOG", "log_id"), ("DQM_PROCESOS", "proceso_id")):
        por_id = [r[0] for r in q(f"select rowid from {t} order by {c}")]
        assert por_id == sorted(por_id), t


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
    assert v("""select c.cliente_id from DWA_FACT_PEDIDOS p join DWA_DIM_CLIENTE c using (cliente_sk)
                where p.pedido_id = 11078""") == "OLDWO"
    assert q("""select valor_anterior, valor_nuevo, regla from DQM_CORRECCIONES
                where ingesta = 2 and tabla = 'orders' and campo = 'customerID'""") == \
        [("XXXXX", "OLDWO", "CLIENTE_POR_ENVIO")]
    mod = {r[0] for r in q("""select distinct clave from DWM_HISTORIA
                             where ingesta = 2 and entidad = 'DWA_FACT_PEDIDOS'""")}
    assert mod == {"11078", "11079", "11080"}, mod
    altas = {r[0] for r in q("select pedido_id from DWA_FACT_PEDIDOS where ingesta_alta = 2")}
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
    prod = set(q("""select clave, campo, valor_anterior, valor_nuevo
                    from DWM_HISTORIA where ingesta = 2 and entidad = 'DWA_DIM_PRODUCTO'"""))
    assert prod == {("6", "precio_lista", "25.00", "27.00"),
                    ("7", "precio_lista", "30.00", "33.10"),
                    ("12", "precio_lista", "38.00", "41.20")}, prod
    assert v("""select count(*) from DWM_HISTORIA where entidad = 'DWA_FACT_PEDIDOS'
                and clave = '11078' and campo = 'fecha_pedido' and valor_anterior is null""") == 1


@test("T3.6", "Enriquecimiento recalculado para las líneas nuevas")
def _():
    assert v("""select count(*) from DWA_FACT_VENTAS where ingesta_alta = 2
                and (importe_neto is null or dias_entrega is null or entrega_tardia is null)""") == 0


@test("T3.7", "DQM y Metadata actualizados en la Ingesta2")
def _():
    assert v("select count(*) from DQM_PROCESOS where ingesta = 2") > 0
    assert v("select count(*) from DQM_PROCESOS where ingesta = 2 and destino = 'DWA_DIM_TIEMPO'") == 0
    assert v("select count(*) from DQM_DECISIONES where ingesta = 2") > 0
    assert v("select count(*) from MET_ENTIDADES where ingesta_actualizacion = 2") > 0
    # MET_ENTIDADES.filas coincide con el conteo real al cierre (salvo DQM_LOG, que suma su propia fila al cerrar run.py).
    for tabla, filas_met in q("select tabla, filas from MET_ENTIDADES where tipo = 'TABLA' and tabla <> 'DQM_LOG'"):
        real = v(f'select count(*) from "{tabla}"')
        assert filas_met == real, (tabla, filas_met, real)


@test("T3.8", "Países de clientes, proveedores y envíos vinculados con world-data")
def _():
    assert v("""select count(*) from DWA_DIM_PAIS p
                where p.nombre_world is null and (
                  p.pais in (select pais from DWA_DIM_CLIENTE)
                  or p.pais in (select pais_proveedor from DWA_DIM_PRODUCTO)
                  or p.pais in (select pais_envio from DWA_DIM_DESTINO))""") == 0
    assert v("select count(*) from DWA_DIM_CLIENTE where pais_sk is null") == 0
    assert v("select count(*) from DWA_DIM_PAIS where poblacion is not null") > 0


@test("T3.9", "Score: 83 clientes con score (MEREP = 4), 8 sin score")
def _():
    assert v("select count(*) from DWA_DIM_CLIENTE where score is not null") == 83
    assert v("select count(*) from DWA_DIM_CLIENTE where score is null") == 8
    assert v("select score from DWA_DIM_CLIENTE where cliente_id = 'MEREP'") == 4
    # Denominador de pct_filas_con_error_antes = 84 filas ingresadas (2 / 84 = 2.38 %).
    assert v("""select valor from DQM_DECISIONES where ingesta = 2 and etapa = 'INGESTA'
                and tabla = 'customers_score' and indicador = 'pct_filas_con_error_antes'""") == 2.38


@test("T3.10", "Decisión por ingesta: Ingesta1 total, Ingesta2 parcial (1 fila de world-data rechazada)")
def _():
    dec = dict(q("""select ingesta, max(decision) from DQM_DECISIONES
                    where etapa = 'INGESTA_GLOBAL' group by ingesta"""))
    assert dec == {1: "TOTAL", 2: "PARCIAL"}, dec
    assert q("""select filas_leidas, filas_escritas, filas_rechazadas from DQM_PROCESOS
                where ingesta = 2 and destino = 'TMP_WORLD_DATA'""") == [(195, 194, 1)]
    assert v("""select count(*) from DQM_ERRORES where ingesta = 2 and proposito = 'filtro'
                and tabla = 'world_data' and campo = 'pais' and tipo_control = 'TEXTO'""") == 1


@test("T3.11", "Caracteres corruptos de world-data detectados y anulados")
def _():
    assert v("""select count(*) from DQM_ERRORES where ingesta = 2 and proposito = 'diagnostico'
                and tipo_control = 'TEXTO'""") == 24
    assert v("select count(*) from DQM_CORRECCIONES where regla = 'CARACTER_CORRUPTO'") == 23
    assert v("select capital from DWA_DIM_PAIS where pais = 'Brazil'") is None
    assert v("""select count(*) from DWA_DIM_PAIS
                where capital like '%' || char(65533) || '%' or pais like '%' || char(65533) || '%'""") == 0


@test("T3.12", "Memoria con vigencia: versiones por ingesta y foto al cierre de cada una")
def _():
    dims = ["DWA_DIM_PAIS", "DWA_DIM_TRANSPORTISTA", "DWA_DIM_EMPLEADO", "DWA_DIM_PRODUCTO",
            "DWA_DIM_CLIENTE", "DWA_DIM_DESTINO", "DWA_FACT_PEDIDOS"]
    for d in dims:
        filas = v(f"select count(*) from {d}")
        vig = v("select count(*) from DWM_VERSIONES where entidad = ? and vigente", d)
        assert filas == vig, (d, filas, vig)
    assert v("""select count(*) from (select entidad, clave from DWM_VERSIONES where vigente
                group by entidad, clave having count(*) > 1)""") == 0
    assert v("select count(*) from DWM_VERSIONES where vigente <> (ingesta_hasta is null)") == 0
    assert v("select count(*) from DWM_VERSIONES where vigente_hasta < vigente_desde") == 0
    alfki = q("""select version, ingesta_desde, ingesta_hasta, json_extract(fila, '$.ciudad') from DWM_VERSIONES
                 where entidad = 'DWA_DIM_CLIENTE' and clave = 'ALFKI' order by version""")
    assert alfki == [(1, 1, 2, "Berlin"), (2, 2, None, "Frankfurt")], alfki
    # La dimensión como estaba al cierre de una ingesta.
    al = """from DWM_VERSIONES where entidad = ? and ingesta_desde <= ?
            and (ingesta_hasta is null or ingesta_hasta > ?)"""
    precios = dict(q(f"select clave, json_extract(fila, '$.precio_lista') {al} and clave in ('6', '7', '12')",
                     "DWA_DIM_PRODUCTO", 1, 1))
    assert precios == {"6": 25.0, "7": 30.0, "12": 38.0}, precios
    assert v(f"select count(*) {al}", "DWA_FACT_PEDIDOS", 1, 1) == 833
    assert v(f"select count(*) {al}", "DWA_FACT_PEDIDOS", 2, 2) == 836
    assert v("""select json_extract(fila, '$.flete') from DWM_VERSIONES where entidad = 'DWA_FACT_PEDIDOS'
                and clave = '11078' and version = 1""") == 6.19
    # Cero divergencias entre el estado vigente en DWM_VERSIONES y V_FILAS_DIM.
    assert v("""select count(*) from V_FILAS_DIM f
                left join DWM_VERSIONES v on v.entidad = f.entidad and v.clave = f.clave and v.vigente
                where v.fila is not f.fila""") == 0


@test("T3.13", "Bajas: sin bajas en los datos; con bajas inyectadas, baja lógica con historia y DQM")
def _():
    assert q("""select filas_leidas, filas_escritas, filas_rechazadas from DQM_PROCESOS
                where accion = 'BAJA' order by ingesta""") == [(0, 0, 0), (0, 0, 0)]
    assert v("select count(*) from DWA_DIM_CLIENTE where not activo") == 0
    # Copia del flujo con un bajas.csv en la Ingesta2: dos claves válidas y una inexistente.
    import shutil
    import subprocess
    import tempfile
    tmp = tempfile.mkdtemp(prefix="idw_bajas_")
    try:
        for x in ["sql", "Datos-20261119"]:
            shutil.copytree(x, os.path.join(tmp, x))
        shutil.copy("run.py", tmp)
        with open(os.path.join(tmp, "Datos-20261119/ingesta2/ingesta2/bajas.csv"), "w", encoding="utf-8") as f:
            f.write("tabla,clave\ncustomers,WHITC\norders,11077\nproducts,999\n")
        r = subprocess.run([sys.executable, "run.py"], cwd=tmp, capture_output=True, text=True)
        assert r.returncode == 0, r.stdout[-800:]
        c = sqlite3.connect(os.path.join(tmp, "dwa.sqlite"))
        w = lambda s: c.execute(s).fetchall()  # noqa: E731
        assert w("""select filas_leidas, filas_escritas, filas_rechazadas from DQM_PROCESOS
                    where ingesta = 2 and accion = 'BAJA'""") == [(3, 2, 1)]
        assert w("select activo, ingesta_modif from DWA_DIM_CLIENTE where cliente_id = 'WHITC'") == [(0, 2)]
        assert w("select activo from DWA_FACT_PEDIDOS where pedido_id = 11077") == [(0,)]
        assert set(w("""select entidad, clave, valor_anterior, valor_nuevo from DWM_HISTORIA
                        where ingesta = 2 and campo = 'activo'""")) == {
            ("DWA_DIM_CLIENTE", "WHITC", "true", "false"), ("DWA_FACT_PEDIDOS", "11077", "true", "false")}
        assert w("""select motivo from DWM_VERSIONES where entidad = 'DWA_DIM_CLIENTE'
                    and clave = 'WHITC' and vigente""") == [("BAJA",)]
        assert w("select tabla, valor from DQM_ERRORES where ingesta = 2 and tipo_control = 'BAJA'") == \
            [("products", "999")]
        # El pedido dado de baja sale del DP01; sus líneas siguen en el hecho.
        assert w("select count(*) from DWA_FACT_VENTAS where pedido_id = 11077")[0][0] > 0
        dp = w("select sum(importe_neto) from DP01_VENTAS_CLIENTE_PAIS")[0][0]
        activo = w("""select sum(f.importe_neto) from DWA_FACT_VENTAS f
                      join DWA_FACT_PEDIDOS p using (pedido_id)
                      join DWA_DIM_TIEMPO t on t.fecha_sk = f.fecha_pedido_sk
                      where t.anio = 1998 and p.activo""")[0][0]
        assert abs(dp - activo) < 0.01, (dp, activo)
        c.close()
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


@test("T3.14", "Enriquecimiento analítico: segmento RFM del cliente y clase ABC del producto")
def _():
    assert v("""select count(*) from DWA_DIM_CLIENTE where cantidad_pedidos > 0 and (segmento_rfm is null
                or segmento_rfm = 'Sin compras' or not (rfm_r between 1 and 5 and rfm_f between 1 and 5
                and rfm_m between 1 and 5))""") == 0
    assert v("""select count(*) from DWA_DIM_CLIENTE where cantidad_pedidos = 0
                and segmento_rfm is not 'Sin compras'""") == 0
    assert v("select count(distinct segmento_rfm) from DWA_DIM_CLIENTE") >= 4
    assert v("select producto_id from DWA_DIM_PRODUCTO where ranking_ventas = 1") == \
        v("""select p.producto_id from DWA_FACT_VENTAS f join DWA_DIM_PRODUCTO p using (producto_sk)
             group by p.producto_id order by sum(f.importe_neto) desc limit 1""")
    clases = dict(q("""select clase_abc, sum(ventas_netas) / (select sum(ventas_netas) from DWA_DIM_PRODUCTO)
                       from DWA_DIM_PRODUCTO group by clase_abc"""))
    assert set(clases) <= {"A", "B", "C"} and clases["A"] <= 0.80 + 1e-9 and clases["A"] + clases["B"] <= 0.95 + 1e-9, clases
    # Cada producto está en la clase que le toca por su participación acumulada.
    assert v("""select count(*) from DWA_DIM_PRODUCTO where clase_abc <> case
                when participacion_acum <= 0.80 then 'A' when participacion_acum <= 0.95 then 'B' else 'C' end""") == 0
    assert v("select count(*) from DP01_VENTAS_CLIENTE_PAIS where segmento_rfm is null") == 0


@test("T3.15", "Avisos del DQM: cabeceras copiadas, novedades incoherentes y líneas sin pedido")
def _():
    assert set(q("""select ingesta, valor from DQM_ERRORES where proposito = 'informativo'
                    and regla = 'cabecera copiada de otro pedido, sin líneas'""")) == \
        {(1, "11078 = 11075"), (1, "11079 = 11076"), (1, "11080 = 11077")}
    assert set(q("""select valor, campo from DQM_ERRORES where ingesta = 2 and proposito = 'informativo'
                    and tipo_control = 'COHERENCIA'""")) == {("ALFKI", "city"), ("ANATR", "city"), ("ALFKI", "companyName")}
    assert set(q("""select campo, evaluadas, errores from DQM_CONTROLES where ingesta = 2 and proposito = 'informativo'
                    and tabla = 'customers' and tipo_control = 'COHERENCIA'""")) == {("city", 2, 2), ("companyName", 2, 1)}
    assert v("""select sum(filas_rechazadas) from DQM_PROCESOS
                where destino = 'DWA_FACT_VENTAS' and accion = 'ALTA'""") == 0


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
    assert v("select count(*) from MET_TABLEROS") == 3
    assert v("""select count(*) from DQM_PROCESOS
                where accion = 'PUBLICACION' and destino like 'tablero/%'""") == 3
    from streamlit.testing.v1 import AppTest
    sys.path.insert(0, os.path.join(AQUI, "tablero"))
    for archivo in ["tablero/ventas.py", "tablero/calidad.py"]:
        for ingesta in (1, 2):
            at = AppTest.from_file(archivo, default_timeout=60)
            at.run()
            if archivo.endswith("calidad.py"):
                at.sidebar.radio[0].set_value(ingesta).run()
            assert not at.exception, (archivo, ingesta, [e.value for e in at.exception])



@test("T4.6", "Incidencias por área: cada corrección, aviso y dato faltante con su área responsable")
def _():
    assert v("select count(*) from DQM_INCIDENCIAS where area is null") == 0
    # Cada corrección y cada aviso o rechazo de cada ingesta tiene su incidencia.
    for ing in (1, 2):
        inc = "select count(*) from DQM_INCIDENCIAS where ingesta = ? and origen = ?"
        assert v(inc, ing, "correccion") == v("select count(*) from DQM_CORRECCIONES where ingesta = ?", ing), ing
        assert v(inc, ing, "error") == v("""select count(*) from DQM_ERRORES where ingesta = ?
                                            and proposito <> 'diagnostico'""", ing), ing
    assert v("""select count(*) from DQM_INCIDENCIAS where ingesta = 2 and estado = 'Falta el dato'
                and tabla_origen = 'customers_score'""") == 8
    # Los 5 datos vacíos de world-data en países del DWA tienen incidencia (Brasil por el carácter anulado).
    vacios = q("""select p.pais, c.campo from DWA_DIM_PAIS p,
                  (select 'capital' as campo union all select 'moneda' union all select 'abreviatura') c
                  where (c.campo = 'capital' and p.capital is null) or (c.campo = 'moneda' and p.moneda is null)
                     or (c.campo = 'abreviatura' and p.abreviatura is null)""")
    assert len(vacios) == 5, vacios
    for pais, campo in vacios:
        assert v("""select count(*) from DQM_INCIDENCIAS where ingesta = 2 and tabla_origen = 'world_data'
                    and estado = 'Falta el dato' and clave = ? and campo = ?""", pais, campo) == 1, (pais, campo)
    from streamlit.testing.v1 import AppTest
    sys.path.insert(0, os.path.join(AQUI, "tablero"))
    for ingesta in (1, 2):
        at = AppTest.from_file("tablero/incidencias.py", default_timeout=60)
        at.run()
        at.sidebar.radio[0].set_value(ingesta).run()
        assert not at.exception, (ingesta, [e.value for e in at.exception])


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

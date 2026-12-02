"""Tablero del producto de datos DP01_VENTAS_CLIENTE_PAIS (paso 13a)."""
import altair as alt
import pandas as pd
import pydeck as pdk
import streamlit as st

import estilo as e
from db import q

e.aplicar()
dp = q("SELECT * FROM DP01_VENTAS_CLIENTE_PAIS")
ultimo = q("""SELECT max(t.fecha) AS f FROM DWA_FACT_PEDIDOS p
              JOIN DWA_DIM_TIEMPO t ON t.fecha_sk = p.fecha_pedido_sk""")["f"][0]
nombres = dict(zip(dp["mes"], dp["nombre_mes"]))

# ---------------------------------------------------------------- filtros
with st.sidebar:
    st.markdown("### Filtros")
    meses = sorted(nombres)
    desde, hasta = st.select_slider("Meses de 1998", options=meses, value=(meses[0], meses[-1]),
                                    format_func=lambda m: nombres[m].capitalize())
    paises = st.multiselect("País", sorted(dp["pais"].unique()), placeholder="Todos")
    segmentos = st.multiselect("Segmento RFM", sorted(dp["segmento_rfm"].dropna().unique()), placeholder="Todos")
    scores = st.multiselect("Score del cliente", ["sin score", 1, 2, 3, 4, 5], placeholder="Todos")
    st.caption(f"Último pedido del DWA: {ultimo}. El mes de mayo está incompleto.")

f = dp[(dp["mes"] >= desde) & (dp["mes"] <= hasta)]
if paises:
    f = f[f["pais"].isin(paises)]
if segmentos:
    f = f[f["segmento_rfm"].isin(segmentos)]
if scores:
    f = f[f["score"].isin([s for s in scores if s != "sin score"]) | (("sin score" in scores) & f["score"].isna())]

e.encabezado("Producto de datos DP01 · Northwind 1998",
             "Ventas por cliente y país",
             "Qué clientes y mercados sostienen las ventas del último año, y si el score del cliente y la riqueza "
             "del país acompañan lo que se vende. Fuente: <code>DP01_VENTAS_CLIENTE_PAIS</code>.")
if f.empty:
    st.warning("No hay ventas para los filtros elegidos.")
    st.stop()

# ---------------------------------------------------------------- indicadores
ventas = f["importe_neto"].sum()
pedidos = f["pedidos"].sum()
clientes = f["cliente_id"].nunique()
desc = f["descuento_otorgado"].sum() / f["importe_bruto"].sum()
tarde = f["pedidos_tardios"].sum() / pedidos
e.kpis([
    (e.plata(ventas), "Ventas netas", f"{e.num(len(f['mes'].unique()))} meses", e.ACENTO),
    (e.num(pedidos), "Pedidos", f"{e.num(pedidos / clientes, 1)} por cliente", e.TINTA),
    (e.plata(ventas / pedidos), "Ticket promedio", "ventas netas por pedido", e.TINTA),
    (e.num(clientes), "Clientes que compraron", f"en {e.num(f['pais'].nunique())} países", e.TINTA),
    (e.pct(desc), "Descuento otorgado", f"{e.plata(f['descuento_otorgado'].sum())} sobre el bruto", e.AMBAR),
    (e.pct(tarde), "Pedidos tardíos", "enviados después de la fecha requerida", e.ROJO if tarde > .1 else e.VERDE),
])

# ---------------------------------------------------------------- hallazgos
por_cliente = (f.groupby(["cliente_id", "empresa", "pais", "segmento_rfm"], dropna=False)
                .agg(ventas=("importe_neto", "sum"), pedidos=("pedidos", "sum"), score=("score", "first"))
                .reset_index().sort_values("ventas", ascending=False))
por_cliente["acum"] = por_cliente["ventas"].cumsum() / por_cliente["ventas"].sum()
por_cliente["puesto"] = range(1, len(por_cliente) + 1)
n80 = int((por_cliente["acum"] < 0.8).sum()) + 1
por_pais = f.groupby("pais", as_index=False)["importe_neto"].sum().sort_values("importe_neto", ascending=False)
por_pais["part"] = por_pais["importe_neto"] / ventas
top3 = por_pais.head(3)
seg = (por_cliente.groupby("segmento_rfm", dropna=False)
       .agg(clientes=("cliente_id", "count"), ventas=("ventas", "sum")).reset_index())
seg["part_v"] = seg["ventas"] / seg["ventas"].sum()
seg["part_c"] = seg["clientes"] / seg["clientes"].sum()
camp = seg[seg["segmento_rfm"] == "Campeón"]
con_score = por_cliente.dropna(subset=["score"])
r = con_score["ventas"].corr(con_score["score"]) if len(con_score) > 2 else float("nan")

h = [("Concentración",
      f"<strong>{e.num(n80)} de {e.num(len(por_cliente))} clientes</strong> "
      f"({e.pct(n80 / len(por_cliente), 0)}) hacen el 80 % de las ventas.", e.ACENTO),
     ("Mercados",
      f"{', '.join(top3['pais'])} concentran el {e.pct(top3['part'].sum(), 0)} de las ventas; "
      f"{top3['pais'].iloc[0]} solo, el {e.pct(top3['part'].iloc[0], 0)}.", e.TINTA)]
if not camp.empty:
    h.append(("Segmentos",
              f"Los clientes Campeón son el {e.pct(camp['part_c'].iloc[0], 0)} de los clientes y generan el "
              f"{e.pct(camp['part_v'].iloc[0], 0)} de las ventas.", e.AMBAR))
if r == r:
    h.append(("Score",
              f"El score del cliente casi no se relaciona con lo que compra (correlación {e.num(r, 2)}): "
              f"no sirve para anticipar el volumen.", e.GRIS))
e.hallazgos(h)

# ---------------------------------------------------------------- evolución y países
izq, der = st.columns([1.1, 1])
with izq:
    e.seccion("Evolución mensual", f"Ventas netas por mes; la línea marca el promedio de los meses completos. El último pedido es del {ultimo}.")
    mes = (f.groupby(["mes", "nombre_mes"], as_index=False)
           .agg(ventas=("importe_neto", "sum"), pedidos=("pedidos", "sum")))
    mes["Mes"] = mes["nombre_mes"].str.capitalize()
    mes["parcial"] = mes["mes"] == int(str(ultimo)[5:7])        # el último mes con datos no está completo
    mes.loc[mes["parcial"], "Mes"] = mes["Mes"] + " (parcial)"
    base = alt.Chart(mes).encode(x=alt.X("Mes:N", sort=alt.SortField("mes"), title=None, axis=alt.Axis(labelAngle=0)))
    barras = base.mark_bar(cornerRadiusTopLeft=4, cornerRadiusTopRight=4).encode(
        y=alt.Y("ventas:Q", title="Ventas netas (US$)", axis=alt.Axis(format="~s")),
        color=alt.condition(alt.datum.parcial, alt.value(e.ACENTO_SUAVE), alt.value(e.ACENTO)),
        tooltip=["Mes", alt.Tooltip("ventas:Q", format=",.0f", title="Ventas"), alt.Tooltip("pedidos:Q", title="Pedidos")])
    etiq = base.mark_text(dy=-8, color=e.TINTA, fontSize=12, fontWeight=600).encode(
        y="ventas:Q", text=alt.Text("ventas:Q", format=".3~s"))
    completos = mes[~mes["parcial"]]
    capas = barras + etiq
    if len(completos):
        capas += alt.Chart(completos).mark_rule(color=e.AMBAR, strokeDash=[5, 4], size=2).encode(y="mean(ventas):Q")
    e.mostrar(capas, 300)
with der:
    e.seccion("Ventas por país", "Participación en las ventas netas del período.")
    pp = por_pais.head(12)
    b = alt.Chart(pp).encode(y=alt.Y("pais:N", sort="-x", title=None))
    e.mostrar(b.mark_bar(cornerRadiusEnd=4).encode(
        x=alt.X("importe_neto:Q", title="Ventas netas (US$)", axis=alt.Axis(format="~s")),
        color=alt.condition(alt.datum.part >= top3["part"].min(), alt.value(e.TINTA), alt.value(e.ACENTO_SUAVE)),
        tooltip=["pais", alt.Tooltip("importe_neto:Q", format=",.0f", title="Ventas"),
                 alt.Tooltip("part:Q", format=".1%", title="Participación")])
        + b.mark_text(align="left", dx=4, color=e.GRIS, fontSize=11).encode(
            x="importe_neto:Q", text=alt.Text("part:Q", format=".0%")), 300)

# ---------------------------------------------------------------- clientes
izq, der = st.columns(2)
with izq:
    e.seccion("Curva de Pareto de clientes", "Ventas acumuladas, de mayor a menor cliente.")
    linea = alt.Chart(por_cliente).mark_area(color=e.ACENTO, opacity=.18, line={"color": e.ACENTO, "strokeWidth": 2.5}).encode(
        x=alt.X("puesto:Q", title="Clientes ordenados por ventas"),
        y=alt.Y("acum:Q", title="Ventas acumuladas", axis=alt.Axis(format="%")),
        tooltip=[alt.Tooltip("puesto:Q", title="Puesto"), "empresa", alt.Tooltip("acum:Q", format=".1%", title="Acumulado")])
    regla = alt.Chart(pd.DataFrame({"y": [0.8]})).mark_rule(color=e.AMBAR, strokeDash=[5, 4]).encode(y="y:Q")
    corte = alt.Chart(pd.DataFrame({"x": [n80]})).mark_rule(color=e.AMBAR, strokeDash=[5, 4]).encode(x="x:Q")
    e.mostrar(linea + regla + corte, 300)
with der:
    e.seccion("Segmentos RFM", "Qué parte de los clientes y de las ventas aporta cada segmento.")
    largo = seg.melt(id_vars="segmento_rfm", value_vars=["part_c", "part_v"], var_name="medida", value_name="valor")
    largo["medida"] = largo["medida"].map({"part_c": "Clientes", "part_v": "Ventas"})
    e.mostrar(alt.Chart(largo).mark_bar(cornerRadiusEnd=3).encode(
        y=alt.Y("segmento_rfm:N", title=None, sort=["Campeón", "Leal", "Ocasional", "Nuevo", "En riesgo", "Perdido"]),
        yOffset="medida:N",
        x=alt.X("valor:Q", title=None, axis=alt.Axis(format="%")),
        color=alt.Color("medida:N", title=None, scale=alt.Scale(range=[e.ACENTO_SUAVE, e.TINTA])),
        tooltip=["segmento_rfm", "medida", alt.Tooltip("valor:Q", format=".1%")]), 300)

# ---------------------------------------------------------------- contexto de país y score (Ingesta2)
izq, der = st.columns(2)
with izq:
    e.seccion("Ventas per cápita por país", "Cada punto es un país: ventas por millón de habitantes según su PBI per cápita (world-data, Ingesta2).")
    ctx = (f.groupby(["pais", "pbi_per_capita", "poblacion"], as_index=False)["importe_neto"].sum()
           .assign(por_millon=lambda d: d["importe_neto"] / d["poblacion"] * 1e6))
    pts = alt.Chart(ctx).encode(
        x=alt.X("pbi_per_capita:Q", title="PBI per cápita (US$)", axis=alt.Axis(format="~s")),
        y=alt.Y("por_millon:Q", title="Ventas por millón de habitantes (US$)", scale=alt.Scale(type="log"),
                axis=alt.Axis(format="~s")))
    e.mostrar(pts.mark_circle(color=e.ACENTO, opacity=.75, stroke="white", strokeWidth=1).encode(
        size=alt.Size("importe_neto:Q", legend=None, scale=alt.Scale(range=[60, 1400])),
        tooltip=["pais", alt.Tooltip("pbi_per_capita:Q", format=",.0f"), alt.Tooltip("por_millon:Q", format=",.0f"),
                 alt.Tooltip("importe_neto:Q", format=",.0f", title="Ventas")])
        + alt.Chart(ctx.nlargest(8, "importe_neto")).mark_text(dy=-14, fontSize=11, color=e.TINTA, fontWeight=500).encode(
            x="pbi_per_capita:Q", y="por_millon:Q", text="pais:N"), 330)
    st.caption("Con nombre, los 8 países que más compran.")
with der:
    e.seccion("Compra promedio por score", "Ventas por cliente según su score (customers_score, Ingesta2).")
    sc = por_cliente.assign(Score=por_cliente["score"].astype("Int64").astype(str).replace("<NA>", "sin score"))
    sc = sc.groupby("Score", as_index=False).agg(promedio=("ventas", "mean"), clientes=("cliente_id", "count"))
    b = alt.Chart(sc).encode(x=alt.X("Score:N", title="Score", sort=["1", "2", "3", "4", "5", "sin score"],
                                     axis=alt.Axis(labelAngle=0)))
    e.mostrar(b.mark_bar(color=e.TINTA, cornerRadiusTopLeft=4, cornerRadiusTopRight=4).encode(
        y=alt.Y("promedio:Q", title="Ventas por cliente (US$)", axis=alt.Axis(format="~s"),
                scale=alt.Scale(domainMax=float(sc["promedio"].max()) * 1.15)),
        tooltip=["Score", "clientes", alt.Tooltip("promedio:Q", format=",.0f")])
        + b.mark_text(dy=-8, fontSize=11, color=e.GRIS).encode(
            y="promedio:Q", text=alt.Text("clientes:Q", format="d")), 330)
    st.caption("El número sobre cada barra es la cantidad de clientes.")

# ---------------------------------------------------------------- mapa
e.seccion("Mapa de ventas", "Cada círculo es un país; el tamaño es proporcional a sus ventas netas.")
mapa = f.groupby(["pais", "latitud", "longitud"], as_index=False)["importe_neto"].sum().dropna()
mapa["radio"] = (mapa["importe_neto"] / mapa["importe_neto"].max()) ** 0.5 * 700_000
mapa["texto"] = mapa["importe_neto"].map(e.plata)
st.pydeck_chart(pdk.Deck(
    layers=[pdk.Layer("ScatterplotLayer", data=mapa, get_position="[longitud, latitud]", get_radius="radio",
                      get_fill_color=[15, 118, 110, 150], get_line_color=[22, 50, 79, 220], line_width_min_pixels=1,
                      stroked=True, pickable=True)],
    initial_view_state=pdk.ViewState(latitude=30, longitude=-20, zoom=1.1),
    map_style="light", tooltip={"text": "{pais}\n{texto}"}), height=430)

# ---------------------------------------------------------------- tabla
e.seccion("Clientes", "Ordenados por ventas netas del período.")
tabla = por_cliente[["empresa", "pais", "segmento_rfm", "score", "pedidos", "ventas", "acum"]].rename(columns={
    "empresa": "Cliente", "pais": "País", "segmento_rfm": "Segmento", "score": "Score", "pedidos": "Pedidos",
    "ventas": "Ventas netas", "acum": "Acumulado"})
st.dataframe(tabla, hide_index=True, width="stretch", height=380, column_config={
    "Ventas netas": st.column_config.ProgressColumn("Ventas netas", format="dollar", min_value=0,
                                                   max_value=float(tabla["Ventas netas"].max())),
    "Acumulado": st.column_config.NumberColumn("Acumulado", format="percent"),
    "Score": st.column_config.NumberColumn("Score", format="%d")})

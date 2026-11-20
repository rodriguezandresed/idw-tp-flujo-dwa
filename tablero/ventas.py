"""Tablero del producto de datos DP01_VENTAS_CLIENTE_PAIS (paso 13a)."""
import altair as alt
import streamlit as st

from db import moneda, q

st.title("Ventas 1998 por cliente y país")
st.caption("Fuente: DP01_VENTAS_CLIENTE_PAIS. Score del cliente y datos de país provienen de la Ingesta2.")

dp = q("SELECT * FROM DP01_VENTAS_CLIENTE_PAIS")

# ---------------------------------------------------------------- filtros
with st.sidebar:
    st.header("Filtros")
    nombres = dict(zip(dp["mes"], dp["nombre_mes"]))
    meses = sorted(nombres)
    desde, hasta = st.select_slider("Meses", options=meses, value=(meses[0], meses[-1]),
                                    format_func=lambda m: nombres[m])
    paises = st.multiselect("País", sorted(dp["pais"].unique()), placeholder="Todos")
    scores = st.multiselect("Score del cliente", ["sin score", 1, 2, 3, 4, 5], placeholder="Todos")

f = dp[(dp["mes"] >= desde) & (dp["mes"] <= hasta)]
if paises:
    f = f[f["pais"].isin(paises)]
if scores:
    con_score = [s for s in scores if s != "sin score"]
    f = f[f["score"].isin(con_score) | (("sin score" in scores) & f["score"].isna())]

if f.empty:
    st.warning("No hay ventas para los filtros elegidos.")
    st.stop()

# ---------------------------------------------------------------- indicadores
c1, c2, c3, c4 = st.columns(4)
c1.metric("Ventas (USD)", moneda(f["importe_neto"].sum()), help="Ventas netas de descuento, en miles")
c2.metric("Pedidos", f"{int(f['pedidos'].sum())}")
c3.metric("Clientes", f"{f['cliente_id'].nunique()}")
c4.metric("Pedidos tardíos", f"{100 * f['pedidos_tardios'].sum() / f['pedidos'].sum():.1f} %".replace(".", ","))

# ---------------------------------------------------------------- evolución y países
izq, der = st.columns(2)
with izq:
    st.subheader("Ventas por mes")
    por_mes = f.groupby(["mes", "nombre_mes"], as_index=False)["importe_neto"].sum()
    st.altair_chart(
        alt.Chart(por_mes).mark_bar().encode(
            x=alt.X("nombre_mes:N", sort=alt.SortField("mes"), title=None),
            y=alt.Y("importe_neto:Q", title="Ventas netas"),
            tooltip=["nombre_mes", alt.Tooltip("importe_neto:Q", format=",.0f")]),
        width="stretch")
with der:
    st.subheader("Ventas por país")
    por_pais = f.groupby("pais", as_index=False)["importe_neto"].sum()
    st.altair_chart(
        alt.Chart(por_pais).mark_bar().encode(
            y=alt.Y("pais:N", sort="-x", title=None),
            x=alt.X("importe_neto:Q", title="Ventas netas"),
            tooltip=["pais", alt.Tooltip("importe_neto:Q", format=",.0f")]),
        width="stretch")

# ---------------------------------------------------------------- contexto de país (Ingesta2)
izq, der = st.columns(2)
with izq:
    st.subheader("Ventas por habitante vs PBI per cápita")
    ctx = (f.groupby(["pais", "pbi_per_capita", "poblacion"], as_index=False)["importe_neto"].sum()
             .assign(ventas_por_millon_hab=lambda d: d["importe_neto"] / d["poblacion"] * 1e6))
    st.altair_chart(
        alt.Chart(ctx).mark_circle(size=120).encode(
            x=alt.X("pbi_per_capita:Q", title="PBI per cápita (USD)"),
            y=alt.Y("ventas_por_millon_hab:Q", title="Ventas por millón de habitantes"),
            tooltip=["pais", alt.Tooltip("pbi_per_capita:Q", format=",.0f"),
                     alt.Tooltip("ventas_por_millon_hab:Q", format=",.0f")]),
        width="stretch")
with der:
    st.subheader("Ventas por score del cliente")
    por_score = (f.assign(score=f["score"].astype("Int64").astype(str).replace("<NA>", "sin score"))
                   .groupby("score", as_index=False)
                   .agg(importe_neto=("importe_neto", "sum"), clientes=("cliente_id", "nunique")))
    st.altair_chart(
        alt.Chart(por_score).mark_bar().encode(
            x=alt.X("score:N", title="Score"),
            y=alt.Y("importe_neto:Q", title="Ventas netas"),
            tooltip=["score", "clientes", alt.Tooltip("importe_neto:Q", format=",.0f")]),
        width="stretch")

st.subheader("Mapa de ventas")
mapa = f.groupby(["pais", "latitud", "longitud"], as_index=False)["importe_neto"].sum()
st.map(mapa.assign(tam=mapa["importe_neto"] / mapa["importe_neto"].max() * 600_000),
       latitude="latitud", longitude="longitud", size="tam")

st.subheader("Clientes")
top = (f.groupby(["cliente_id", "empresa", "pais", "score"], dropna=False, as_index=False)
         .agg(pedidos=("pedidos", "sum"), unidades=("unidades", "sum"), importe_neto=("importe_neto", "sum"),
              descuento=("descuento_otorgado", "sum"), pedidos_tardios=("pedidos_tardios", "sum"))
         .sort_values("importe_neto", ascending=False))
st.dataframe(top, hide_index=True, width="stretch",
             column_config={"importe_neto": st.column_config.NumberColumn("Ventas netas", format="%.0f"),
                            "descuento": st.column_config.NumberColumn("Descuento", format="%.0f")})

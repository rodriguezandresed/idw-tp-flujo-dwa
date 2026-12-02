"""Tablero de incidencias por área dueña del dato (paso 13b)."""
import altair as alt
import streamlit as st

import estilo as e
from db import q

e.aplicar()
with st.sidebar:
    st.markdown("### Ingesta")
    ingesta = st.radio("Ingesta", [1, 2], index=1, format_func=lambda i: f"Ingesta{i}", label_visibility="collapsed")

inc = q("""SELECT area, estado, tabla_origen, clave, campo, valor_origen, valor_dwa, problema, accion, evidencia
           FROM DQM_INCIDENCIAS WHERE ingesta = ? ORDER BY area, estado, tabla_origen, clave, campo""", (ingesta,))

e.encabezado(f"Gobierno del dato · Ingesta{ingesta}", "Incidencias por área",
             "Qué tiene que corregir o revisar cada área en su sistema de origen para que el problema no vuelva en "
             "la próxima carga. Fuente: <code>DQM_INCIDENCIAS</code>; el área sale de <code>MET_RESPONSABLES</code>.")
if inc.empty:
    st.success("Sin incidencias en esta ingesta.")
    st.stop()

ESTADOS = {
    "Rechazado": (e.ROJO, "no entró al DWA: corregir y reenviar"),
    "A verificar": (e.AMBAR, "se cargó pero parece incoherente: confirmar en el origen"),
    "Falta el dato": ("#0284c7", "ninguna fuente lo trae: completar en el origen"),
    "Corregido en el DWA": (e.ACENTO, "el DWA ya tiene el valor bueno: falta corregir el origen"),
}
cuenta = inc.groupby("estado").size()
e.kpis([(e.num(cuenta.get(s, 0)), s, d, c) for s, (c, d) in ESTADOS.items()])

por_area = inc.groupby("area").size().sort_values(ascending=False)
h = [("Área con más trabajo", f"<strong>{por_area.index[0]}</strong>: {e.num(por_area.iloc[0])} incidencias "
                              f"({e.pct(por_area.iloc[0] / len(inc), 0)} del total).", e.TINTA)]
if cuenta.get("Rechazado", 0):
    areas = ", ".join(sorted(inc.loc[inc["estado"] == "Rechazado", "area"].unique()))
    n = int(cuenta["Rechazado"])
    h.append(("Urgente", f"{e.num(n)} {'filas no entraron' if n > 1 else 'fila no entró'} al DWA. Área: {areas}.", e.ROJO))
if cuenta.get("Corregido en el DWA", 0):
    h.append(("Deuda en el origen", f"{e.num(cuenta['Corregido en el DWA'])} valores ya están bien en el DWA, pero "
                                    "vuelven con error en cada carga hasta que el área los corrija.", e.ACENTO))
e.hallazgos(h)

# ---------------------------------------------------------------- por área
e.seccion("Incidencias por área y estado")
pa = inc.groupby(["area", "estado"], as_index=False).size()
e.mostrar(alt.Chart(pa).mark_bar(cornerRadiusEnd=3).encode(
    y=alt.Y("area:N", title=None, sort="-x", axis=alt.Axis(labelLimit=320)),
    x=alt.X("size:Q", title="Incidencias"),
    color=alt.Color("estado:N", title=None, sort=list(ESTADOS),
                    scale=alt.Scale(domain=list(ESTADOS), range=[c for c, _ in ESTADOS.values()])),
    tooltip=["area", "estado", alt.Tooltip("size:Q", title="incidencias")]), max(180, 46 * pa["area"].nunique()))

# ---------------------------------------------------------------- filtro y detalle
e.seccion("Lista para cada área", "Elegí el área y bajá el CSV para mandárselo.")
c1, c2 = st.columns(2)
area = c1.selectbox("Área", ["Todas"] + list(por_area.index))
estados = c2.multiselect("Estado", [s for s in ESTADOS if s in cuenta], placeholder="Todos")
f = inc if area == "Todas" else inc[inc["area"] == area]
if estados:
    f = f[f["estado"].isin(estados)]

resumen = (f.groupby(["area", "estado", "tabla_origen", "problema", "accion"], as_index=False).size()
           .rename(columns={"size": "incidencias"}).sort_values("incidencias", ascending=False))
NOMBRES = {"area": "Área", "estado": "Estado", "tabla_origen": "Tabla de origen", "clave": "Clave", "campo": "Campo",
           "valor_origen": "Valor en el origen", "valor_dwa": "Valor en el DWA", "problema": "Problema",
           "accion": "Qué hacer", "evidencia": "Evidencia", "incidencias": "Incidencias"}
st.dataframe(resumen.rename(columns=NOMBRES), hide_index=True, width="stretch", column_config={
    "Incidencias": st.column_config.ProgressColumn("Incidencias", format="%d", min_value=0,
                                                   max_value=int(resumen["incidencias"].max()) if len(resumen) else 1)})
st.markdown("**Detalle, una fila por valor**")
st.dataframe(f.rename(columns=NOMBRES), hide_index=True, width="stretch", height=380)
nombre = "todas" if area == "Todas" else area.split(" (")[0].lower().replace(" ", "_")
st.download_button("Descargar CSV para el área", f.to_csv(index=False).encode("utf-8-sig"),
                   file_name=f"incidencias_{nombre}_ingesta{ingesta}.csv", mime="text/csv", type="primary")

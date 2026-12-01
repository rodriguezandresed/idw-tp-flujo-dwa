"""Tablero de incidencias por área dueña del dato (paso 13b)."""
import altair as alt
import streamlit as st

from db import q

st.title("Incidencias por área")
st.caption("Qué tiene que corregir o revisar cada área en su sistema de origen. "
           "Fuente: DQM_INCIDENCIAS; el área sale de MET_RESPONSABLES.")

ingesta = st.sidebar.radio("Ingesta", [1, 2], index=1, format_func=lambda i: f"Ingesta{i}")
inc = q("""SELECT area, estado, tabla_origen, clave, campo, valor_origen, valor_dwa, problema, accion, evidencia
           FROM DQM_INCIDENCIAS WHERE ingesta = ? ORDER BY area, estado, tabla_origen, clave, campo""", (ingesta,))

if inc.empty:
    st.success("Sin incidencias en esta ingesta.")
    st.stop()

# ---------------------------------------------------------------- alertas
ESTADOS = {
    "Rechazado": ("error", "no entró al DWA; corregir y reenviar"),
    "A verificar": ("warning", "aceptado pero parece incoherente; confirmar en el origen"),
    "Falta el dato": ("info", "ninguna fuente lo trae; completar en el origen"),
    "Corregido en el DWA": ("success", "el DWA ya tiene el valor bueno; falta corregirlo en el origen"),
}
cuenta = inc.groupby("estado").size()
for estado, (tipo, texto) in ESTADOS.items():
    if estado in cuenta:
        areas = ", ".join(sorted(inc.loc[inc["estado"] == estado, "area"].unique()))
        getattr(st, tipo)(f"**{estado} ({cuenta[estado]})**: {texto}. Áreas: {areas}.")

# ---------------------------------------------------------------- por área
por_area = inc.groupby(["area", "estado"], as_index=False).size()
st.altair_chart(
    alt.Chart(por_area).mark_bar().encode(
        y=alt.Y("area:N", title=None, sort="-x", axis=alt.Axis(labelLimit=320)),
        x=alt.X("size:Q", title="Incidencias"),
        color=alt.Color("estado:N", title="Estado", sort=list(ESTADOS),
                        scale=alt.Scale(domain=list(ESTADOS), range=["#c0392b", "#e67e22", "#2e86c1", "#7f8c8d"])),
        tooltip=["area", "estado", alt.Tooltip("size:Q", title="incidencias")]),
    width="stretch")

c1, c2 = st.columns(2)
area = c1.selectbox("Área", ["Todas"] + sorted(inc["area"].unique()))
estados = c2.multiselect("Estado", [e for e in ESTADOS if e in cuenta], placeholder="Todos")
f = inc if area == "Todas" else inc[inc["area"] == area]
if estados:
    f = f[f["estado"].isin(estados)]

st.subheader("Resumen por problema")
st.dataframe(f.groupby(["area", "estado", "tabla_origen", "problema", "accion"], as_index=False)
              .size().rename(columns={"size": "incidencias"}).sort_values("incidencias", ascending=False),
             hide_index=True, width="stretch")

st.subheader("Detalle para el área")
st.dataframe(f, hide_index=True, width="stretch")
nombre = "todas" if area == "Todas" else area.split(" (")[0].lower().replace(" ", "_")
st.download_button("Descargar CSV para el área", f.to_csv(index=False).encode("utf-8-sig"),
                   file_name=f"incidencias_{nombre}_ingesta{ingesta}.csv", mime="text/csv")

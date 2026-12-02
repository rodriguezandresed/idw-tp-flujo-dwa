"""Tablero para navegar el Data Quality Mart (paso 13b)."""
import altair as alt
import streamlit as st

from db import q

st.title("Calidad de datos (DQM)")
st.caption("Controles, errores, correcciones, decisiones, perfilado, ejecuciones y Memoria de cada ingesta.")

ingesta = st.sidebar.radio("Ingesta", [1, 2], format_func=lambda i: f"Ingesta{i}")

# ---------------------------------------------------------------- resumen
antes = q("SELECT count(*) n FROM DQM_ERRORES WHERE ingesta = ? AND momento = 'antes'", (ingesta,))["n"][0]
corr = q("SELECT count(*) n FROM DQM_CORRECCIONES WHERE ingesta = ?", (ingesta,))["n"][0]
# Una tabla queda aceptada si pasó los controles de ingesta y los de integración.
dec = q("""SELECT tabla, min(decision = 'ACEPTADA') aceptada FROM DQM_DECISIONES
           WHERE ingesta = ? AND etapa IN ('INGESTA', 'INTEGRACION') GROUP BY tabla""", (ingesta,))
global_ = q("""SELECT max(decision) d FROM DQM_DECISIONES
               WHERE ingesta = ? AND etapa = 'INGESTA_GLOBAL'""", (ingesta,))["d"][0]
rech = q("""SELECT coalesce(sum(filas_rechazadas), 0) n FROM DQM_PROCESOS
            WHERE ingesta = ? AND script IN ('15_tmp.sql', '32_tmp_externas.sql')""", (ingesta,))["n"][0]
logs = q("SELECT count(*) n, count(*) FILTER (WHERE resultado <> 'OK') e FROM DQM_LOG WHERE ingesta = ?", (ingesta,))

c1, c2, c3, c4, c5, c6 = st.columns(6)
c1.metric("Ingesta", global_, help="TOTAL, PARCIAL (con filas rechazadas) o CANCELADA")
c2.metric("Errores", int(antes), help="Errores detectados antes de corregir")
c3.metric("Correcciones", int(corr))
c4.metric("Rechazadas", int(rech), help="Filas que conservan un error y no pasaron a TMP_")
c5.metric("Aceptadas", f"{int(dec['aceptada'].sum())}/{len(dec)}", help="Tablas que pasaron ingesta e integración")
c6.metric("Fallas", f"{int(logs['e'][0])}/{int(logs['n'][0])}", help="Scripts con error sobre scripts ejecutados")

tabs = st.tabs(["Decisiones", "Errores", "Correcciones", "Controles", "Perfilado", "Procesos", "Memoria"])

with tabs[0]:
    st.dataframe(q("""SELECT etapa, tabla, indicador, valor, umbral, cumple, decision FROM DQM_DECISIONES
                      WHERE ingesta = ? ORDER BY etapa, tabla, indicador""", (ingesta,)),
                 hide_index=True, width="stretch")

with tabs[1]:
    err = q("""SELECT momento, tabla, campo, tipo_control, regla, count(*) errores FROM DQM_ERRORES
               WHERE ingesta = ? GROUP BY momento, tabla, campo, tipo_control, regla ORDER BY errores DESC""", (ingesta,))
    if err.empty:
        st.info("Sin errores en esta ingesta.")
    else:
        st.altair_chart(
            alt.Chart(err[err["momento"] == "antes"]).mark_bar().encode(
                y=alt.Y("tabla:N", title=None), x=alt.X("errores:Q", title="Errores detectados"),
                color=alt.Color("tipo_control:N", title="Control"),
                tooltip=["tabla", "campo", "tipo_control", "regla", "errores"]),
            width="stretch")
        st.dataframe(err, hide_index=True, width="stretch")
        tabla = st.selectbox("Detalle de la tabla", sorted(err["tabla"].unique()))
        st.dataframe(q("""SELECT momento, fila, campo, valor, tipo_control, regla FROM DQM_ERRORES
                          WHERE ingesta = ? AND tabla = ? ORDER BY momento, fila""", (ingesta, tabla)),
                     hide_index=True, width="stretch")

with tabs[2]:
    corr_df = q("""SELECT regla, tabla, clave, campo, valor_anterior, valor_nuevo, evidencia FROM DQM_CORRECCIONES
                   WHERE ingesta = ? ORDER BY regla, tabla, clave""", (ingesta,))
    reglas = st.multiselect("Regla", sorted(corr_df["regla"].unique()))
    st.dataframe(corr_df[corr_df["regla"].isin(reglas)] if reglas else corr_df,
                 hide_index=True, width="stretch")

with tabs[3]:
    tipos = q("SELECT DISTINCT tipo_control FROM DQM_CONTROLES WHERE ingesta = ? ORDER BY 1", (ingesta,))["tipo_control"]
    tipo = st.selectbox("Tipo de control", tipos)
    st.dataframe(q("""SELECT momento, tabla, campo, regla, evaluadas, errores, pct_error FROM DQM_CONTROLES
                      WHERE ingesta = ? AND tipo_control = ? ORDER BY errores DESC, tabla, campo""",
                   (ingesta, tipo)), hide_index=True, width="stretch")

with tabs[4]:
    tablas = q("SELECT DISTINCT tabla FROM DQM_PERFIL WHERE ingesta = ? ORDER BY 1", (ingesta,))["tabla"]
    t = st.selectbox("Tabla", tablas)
    st.dataframe(q("""SELECT campo, filas, nulos, distintos, minimo, maximo, round(promedio, 2) promedio,
                             round(desvio, 2) desvio, outliers FROM DQM_PERFIL
                      WHERE ingesta = ? AND tabla = ?""", (ingesta, t)),
                 hide_index=True, width="stretch")

with tabs[5]:
    st.subheader("Ejecuciones")
    st.dataframe(q("""SELECT log_id, script, inicio, fin, CAST(round((julianday(fin) - julianday(inicio)) * 86400000) AS INTEGER) ms, resultado, mensaje
                      FROM DQM_LOG WHERE ingesta = ? ORDER BY log_id""", (ingesta,)),
                 hide_index=True, width="stretch")
    st.subheader("Huella de procesos")
    st.dataframe(q("""SELECT proceso_id, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas
                      FROM DQM_PROCESOS WHERE ingesta = ? ORDER BY proceso_id""", (ingesta,)),
                 hide_index=True, width="stretch")

with tabs[6]:
    st.dataframe(q("""SELECT entidad, clave, campo, valor_anterior, valor_nuevo, fecha_cambio FROM DWM_HISTORIA
                      WHERE ingesta = ? ORDER BY entidad, clave, campo""", (ingesta,)),
                 hide_index=True, width="stretch")

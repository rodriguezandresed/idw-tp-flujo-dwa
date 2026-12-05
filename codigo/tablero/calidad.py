"""Tablero para navegar el Data Quality Mart (paso 13b)."""
import altair as alt
import streamlit as st

import estilo as e
from db import q

e.aplicar()
with st.sidebar:
    st.markdown("### Ingesta")
    ingesta = st.radio("Ingesta", [1, 2], format_func=lambda i: f"Ingesta{i}", label_visibility="collapsed")
    st.caption("Ingesta1: carga inicial de 11 tablas. Ingesta2: novedades, customers_score y world-data.")

# ---------------------------------------------------------------- datos
# Propósito de cada control (DQM_ERRORES.proposito), con el nombre que muestra el tablero.
ETIQUETAS = {"diagnostico": "Diagnóstico", "filtro": "Filtro", "informativo": "Informativo"}
antes = int(q("SELECT count(*) n FROM DQM_ERRORES WHERE ingesta = ? AND proposito = 'diagnostico'", (ingesta,))["n"][0])
quedan = int(q("""SELECT count(*) n FROM DQM_ERRORES WHERE ingesta = ? AND proposito = 'filtro'""", (ingesta,))["n"][0])
avisos = int(q("SELECT count(*) n FROM DQM_ERRORES WHERE ingesta = ? AND proposito = 'informativo'", (ingesta,))["n"][0])
corr = q("SELECT regla, tabla, clave, campo, valor_anterior, valor_nuevo, evidencia FROM DQM_CORRECCIONES WHERE ingesta = ?",
         (ingesta,))
dec = q("""SELECT tabla, min(decision = 'ACEPTADA') aceptada FROM DQM_DECISIONES
           WHERE ingesta = ? AND etapa IN ('INGESTA', 'INTEGRACION') GROUP BY tabla""", (ingesta,))
global_ = q("SELECT max(decision) d FROM DQM_DECISIONES WHERE ingesta = ? AND etapa = 'INGESTA_GLOBAL'", (ingesta,))["d"][0]
rech = int(q("""SELECT coalesce(sum(filas_rechazadas), 0) n FROM DQM_PROCESOS
                WHERE ingesta = ? AND destino LIKE 'TMP\\_%' ESCAPE '\\'""", (ingesta,))["n"][0])
logs = q("""SELECT count(*) n, sum(resultado <> 'OK') e FROM DQM_LOG
            WHERE ingesta = ? OR (? = 1 AND ingesta IS NULL)""", (ingesta, ingesta))

colores = {"TOTAL": (e.VERDE, "#dcfce7", "todas las tablas y todas las filas pasaron"),
           "PARCIAL": (e.AMBAR, "#fef3c7", "todas las tablas pasaron, pero hubo filas rechazadas"),
           "CANCELADA": (e.ROJO, "#fee2e2", "se rechazó una tabla y no se cargó nada")}
c, f_, txt = colores.get(global_, (e.GRIS, "#f1f5f9", ""))
e.encabezado(f"Data Quality Mart · Ingesta{ingesta}", "Calidad de datos",
             f"Decisión de la ingesta: {e.pill(global_, c, f_)} &nbsp;{txt}. Cada número sale de las tablas "
             "<code>DQM_</code> que escriben los scripts de validación, corrección y carga.")

e.kpis([
    (e.num(antes), "Errores detectados", "sobre los datos como llegan", e.AMBAR),
    (e.num(len(corr)), "Correcciones", "con regla y evidencia", e.ACENTO),
    (e.num(quedan), "Quedan después", "después de corregir", e.ROJO if quedan else e.VERDE),
    (e.num(rech), "Filas rechazadas", "no pasaron a TMP_", e.ROJO if rech else e.VERDE),
    (f"{int(dec['aceptada'].sum())}/{len(dec)}", "Tablas aceptadas", "ingesta e integración", e.TINTA),
    (f"{int(logs['n'][0] - (logs['e'][0] or 0))}/{int(logs['n'][0])}", "Ejecuciones OK",
     "en DQM_LOG (incl. setup)" if ingesta == 1 else "en DQM_LOG", e.TINTA),
])

# ---------------------------------------------------------------- hallazgos
ind = q("""SELECT tabla, indicador, valor FROM DQM_DECISIONES WHERE ingesta = ? AND etapa = 'INGESTA'""", (ingesta,))
peor = ind[ind["indicador"] == "pct_filas_con_error_antes"].sort_values("valor", ascending=False).head(1)
reglas = corr.groupby("regla").size().sort_values(ascending=False)
h = []
if not peor.empty and peor["valor"].iloc[0] > 0:
    tabla_peor = peor["tabla"].iloc[0]
    desp = ind[(ind["tabla"] == tabla_peor) & (ind["indicador"] == "pct_filas_con_error")]["valor"]
    pct_desp = float(desp.iloc[0]) if not desp.empty else 0.0
    fmt_desp = "0 %" if pct_desp == 0 else f"{e.num(pct_desp, 2)} %"
    h.append(("Tabla más sucia", f"<strong>{tabla_peor}</strong> llegó con el {e.num(peor['valor'].iloc[0], 1)} % "
                                 f"de sus filas con algún error; después de corregir, {fmt_desp}.", e.AMBAR))
if len(reglas):
    h.append(("Regla más usada", f"<strong>{reglas.index[0]}</strong> corrigió {e.num(reglas.iloc[0])} valores; "
                                 f"en total hubo {e.num(len(reglas))} reglas distintas.", e.ACENTO))
if not quedan:
    txt_quedan = "Nada: cada error bloqueante tuvo su corrección."
elif quedan == 1:
    txt_quedan = ("1 valor sigue con error en un control de filtro después de corregir: "
                  "la fila se rechaza y no pasa a <code>TMP_</code>.")
else:
    txt_quedan = (f"{e.num(quedan)} valores siguen con error en controles de filtro después de corregir: "
                  "esas filas se rechazan y no pasan a <code>TMP_</code>.")
h.append(("Lo que queda", txt_quedan, e.VERDE if not quedan else e.ROJO))
if avisos:
    h.append(("Avisos", f"{e.num(avisos)} {'datos se cargaron' if avisos > 1 else 'dato se cargó'} pero "
                        "parecen incoherentes; quedan para que el área "
                        "dueña los confirme (ver Incidencias por área).", e.GRIS))
e.hallazgos(h)

# ---------------------------------------------------------------- del archivo al DWA
izq, der = st.columns([1.15, 1])
with izq:
    e.seccion("Del archivo a TMP_", "Filas leídas de cada archivo: cuántas pasaron a TMP_ y cuántas se rechazaron.")
    flujo = q("""SELECT lower(substr(destino, 5)) AS tabla,
                        max(CASE WHEN destino LIKE 'TXT\\_%' ESCAPE '\\' THEN filas_leidas END) AS leidas,
                        max(CASE WHEN destino LIKE 'TMP\\_%' ESCAPE '\\' THEN filas_escritas END) AS tmp,
                        max(CASE WHEN destino LIKE 'TMP\\_%' ESCAPE '\\' THEN filas_rechazadas END) AS rechazadas
                 FROM DQM_PROCESOS WHERE ingesta = ? AND accion = 'CARGA'
                   AND (destino LIKE 'TXT\\_%' ESCAPE '\\' OR destino LIKE 'TMP\\_%' ESCAPE '\\')
                 GROUP BY lower(substr(destino, 5)) HAVING max(filas_leidas) > 0""", (ingesta,))
    largo = flujo.melt(id_vars="tabla", value_vars=["tmp", "rechazadas"], var_name="etapa", value_name="filas")
    largo["etapa"] = largo["etapa"].map({"tmp": "Pasaron a TMP_", "rechazadas": "Rechazadas"})
    orden = flujo.sort_values("leidas", ascending=False)["tabla"].tolist()
    barras = alt.Chart(largo).mark_bar(cornerRadiusEnd=3).encode(
        y=alt.Y("tabla:N", title=None, sort=orden),
        x=alt.X("sum(filas):Q", title="Filas leídas del archivo"),
        color=alt.Color("etapa:N", title=None, sort=["Pasaron a TMP_", "Rechazadas"],
                        scale=alt.Scale(domain=["Pasaron a TMP_", "Rechazadas"], range=[e.ACENTO, e.ROJO])),
        order=alt.Order("etapa:N"), tooltip=["tabla", "etapa", "filas"])
    texto = alt.Chart(flujo).mark_text(align="left", dx=4, color=e.GRIS, fontSize=11).encode(
        y=alt.Y("tabla:N", sort=orden), x="leidas:Q", text=alt.Text("leidas:Q", format=",d"))
    e.mostrar(barras + texto, 360)
with der:
    e.seccion("Errores antes y después de corregir", "Valores que fallaron cada tipo de control. Diagnóstico: los datos como llegan. Filtro: después de corregir; la fila no pasa. Informativo: no bloquea.")
    err = q("""SELECT tipo_control AS control, proposito, count(*) AS errores FROM DQM_ERRORES
               WHERE ingesta = ? GROUP BY tipo_control, proposito""", (ingesta,))
    err["proposito"] = err["proposito"].map(ETIQUETAS)
    e.mostrar(alt.Chart(err).mark_bar(cornerRadiusEnd=3).encode(
        y=alt.Y("control:N", title=None, sort="-x"),
        yOffset=alt.YOffset("proposito:N", sort=list(ETIQUETAS.values())),
        x=alt.X("errores:Q", title="Valores con error"),
        color=alt.Color("proposito:N", title=None, sort=list(ETIQUETAS.values()),
                        scale=alt.Scale(domain=list(ETIQUETAS.values()), range=[e.AMBAR, e.ROJO, e.GRIS])),
        tooltip=["control", alt.Tooltip("proposito:N", title="propósito"), "errores"]), 360)

# ---------------------------------------------------------------- correcciones
if not corr.empty:
    e.seccion("Correcciones por regla", "Cuántos valores corrigió cada regla y en qué tablas.")
    pr = corr.groupby(["regla", "tabla"], as_index=False).size()
    e.mostrar(alt.Chart(pr).mark_bar(cornerRadiusEnd=3).encode(
        y=alt.Y("regla:N", title=None, sort="-x"), x=alt.X("sum(size):Q", title="Valores corregidos"),
        color=alt.Color("tabla:N", title="Tabla", scale=alt.Scale(range=e.SERIE)),
        tooltip=["regla", "tabla", alt.Tooltip("size:Q", title="valores")]), max(180, 34 * pr["regla"].nunique()))

# ---------------------------------------------------------------- indicadores
e.seccion("Indicadores de calidad por tabla",
          "Umbrales: hasta 5 % de filas con error, 0 claves duplicadas, 0 errores en la clave y 99 % o más de referencias válidas.")
piv = q("""SELECT tabla,
                  max(CASE WHEN indicador = 'pct_filas_con_error_antes' THEN valor END) AS antes,
                  max(CASE WHEN indicador = 'pct_filas_con_error' THEN valor END) AS despues,
                  max(CASE WHEN indicador = 'pk_duplicadas' THEN valor END) AS pk,
                  max(CASE WHEN indicador = 'errores_en_clave' THEN valor END) AS clave,
                  max(CASE WHEN indicador = 'pct_ri_ok' THEN valor END) AS ri,
                  max(CASE WHEN indicador = 'pct_filas_rechazadas' THEN valor END) AS rechazadas,
                  min(decision = 'ACEPTADA') AS aceptada
           FROM DQM_DECISIONES WHERE ingesta = ? AND etapa IN ('INGESTA', 'INTEGRACION')
           GROUP BY tabla ORDER BY antes DESC""", (ingesta,))
piv["Decisión"] = piv["aceptada"].map({1: "Aceptada", 0: "Rechazada"})
st.dataframe(piv.drop(columns="aceptada").rename(columns={"tabla": "Tabla"}), hide_index=True, width="stretch",
             column_config={
                 "antes": st.column_config.ProgressColumn("Filas con error antes", format="%.1f %%", min_value=0, max_value=100),
                 "despues": st.column_config.NumberColumn("Después", format="%.1f %%"),
                 "pk": st.column_config.NumberColumn("PK duplicadas", format="%d"),
                 "clave": st.column_config.NumberColumn("Errores en clave", format="%d"),
                 "ri": st.column_config.NumberColumn("Referencias válidas", format="%.1f %%"),
                 "rechazadas": st.column_config.NumberColumn("Filas rechazadas", format="%.2f %%")})

# ---------------------------------------------------------------- detalle
e.seccion("Detalle", "Todo lo que guarda el DQM de esta ingesta.")
tabs = st.tabs(["Errores", "Correcciones", "Controles", "Perfilado", "Ejecuciones y huellas", "Memoria"])
with tabs[0]:
    det = q("""SELECT proposito, tabla, fila, campo, valor, tipo_control, regla FROM DQM_ERRORES
               WHERE ingesta = ? ORDER BY proposito, tabla, fila""", (ingesta,))
    if det.empty:
        st.info("Sin errores en esta ingesta.")
    else:
        t = st.selectbox("Tabla", ["Todas"] + sorted(det["tabla"].unique()), key="errores_tabla")
        st.dataframe(det if t == "Todas" else det[det["tabla"] == t], hide_index=True, width="stretch", height=360)
with tabs[1]:
    reglas_sel = st.multiselect("Regla", sorted(corr["regla"].unique()), placeholder="Todas", key="corr_regla")
    st.dataframe(corr[corr["regla"].isin(reglas_sel)] if reglas_sel else corr, hide_index=True, width="stretch", height=360)
with tabs[2]:
    ctrl = q("""SELECT proposito, tabla, campo, tipo_control, regla, evaluadas, errores, pct_error
                FROM DQM_CONTROLES WHERE ingesta = ?
                ORDER BY errores DESC, proposito, tabla, campo, tipo_control""", (ingesta,))
    if ctrl.empty:
        st.info("Sin controles registrados en esta ingesta.")
    else:
        ctrl["proposito"] = ctrl["proposito"].map(ETIQUETAS).fillna(ctrl["proposito"])
        con_err = int((ctrl["errores"] > 0).sum())
        st.caption(f"{e.num(len(ctrl))} controles ejecutados en Ingesta{ingesta} ({e.num(con_err)} con errores).")
        c1, c2, c3 = st.columns([1.2, 1, 1])
        t_ctrl = c1.selectbox("Tabla", ["Todas"] + sorted(ctrl["tabla"].unique()), key="ctrl_tabla")
        p_ctrl = c2.selectbox("Propósito", ["Todos"] + [v for v in ETIQUETAS.values() if v in set(ctrl["proposito"])],
                              key="ctrl_proposito")
        solo_err = c3.checkbox("Solo con errores", value=False, key="ctrl_solo_err")
        fc = ctrl
        if t_ctrl != "Todas":
            fc = fc[fc["tabla"] == t_ctrl]
        if p_ctrl != "Todos":
            fc = fc[fc["proposito"] == p_ctrl]
        if solo_err:
            fc = fc[fc["errores"] > 0]
        st.dataframe(fc, hide_index=True, width="stretch", height=360, column_config={
            "proposito": "Propósito",
            "tabla": "Tabla",
            "campo": "Campo",
            "tipo_control": "Tipo de control",
            "regla": "Regla",
            "evaluadas": st.column_config.NumberColumn("Evaluadas", format="%d"),
            "errores": st.column_config.NumberColumn("Errores", format="%d"),
            "pct_error": st.column_config.NumberColumn("% error", format="%.2f %%"),
        })
with tabs[3]:
    tablas = q("SELECT DISTINCT tabla FROM DQM_PERFIL WHERE ingesta = ? ORDER BY 1", (ingesta,))["tabla"]
    tp = st.selectbox("Tabla perfilada", tablas, key="perfil_tabla")
    pf = q("""SELECT campo, filas, nulos, distintos, minimo, maximo, round(promedio, 2) promedio,
                     round(desvio, 2) desvio, outliers FROM DQM_PERFIL WHERE ingesta = ? AND tabla = ?""", (ingesta, tp))
    pf["pct_nulos"] = pf["nulos"] / pf["filas"]
    izq, der = st.columns([1, 1.4])
    with izq:
        e.mostrar(alt.Chart(pf).mark_bar(color=e.ACENTO, cornerRadiusEnd=3).encode(
            y=alt.Y("campo:N", sort="-x", title=None), x=alt.X("pct_nulos:Q", title="Nulos", axis=alt.Axis(format="%"),
                                                              scale=alt.Scale(domain=[0, 1])),
            tooltip=["campo", "nulos", alt.Tooltip("pct_nulos:Q", format=".1%")]), max(200, 22 * len(pf)))
    with der:
        st.dataframe(pf.drop(columns="pct_nulos"), hide_index=True, width="stretch", height=max(200, 35 * len(pf) + 40))
with tabs[4]:
    st.dataframe(q("""SELECT log_id,
                             CASE WHEN ingesta IS NULL THEN 'Setup' ELSE 'Ingesta' || ingesta END AS alcance,
                             script, inicio, fin,
                             CAST(round((julianday(fin) - julianday(inicio)) * 86400000) AS INTEGER) ms, resultado, mensaje
                      FROM DQM_LOG WHERE ingesta = ? OR (? = 1 AND ingesta IS NULL)
                      ORDER BY log_id""", (ingesta, ingesta)), hide_index=True, width="stretch")
    st.dataframe(q("""SELECT proceso_id, script, origen, destino, accion, filas_leidas, filas_escritas, filas_rechazadas
                      FROM DQM_PROCESOS WHERE ingesta = ? ORDER BY proceso_id""", (ingesta,)), hide_index=True, width="stretch")
with tabs[5]:
    mem = q("""SELECT entidad, clave, campo, valor_anterior, valor_nuevo, fecha_cambio FROM DWM_HISTORIA
               WHERE ingesta = ? ORDER BY entidad, clave, campo""", (ingesta,))
    if mem.empty:
        st.info("En la carga inicial no hay cambios: todo es alta. La Memoria empieza a registrar en la Ingesta2.")
    else:
        st.dataframe(mem, hide_index=True, width="stretch")

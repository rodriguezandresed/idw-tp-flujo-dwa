"""Tableros del TP (paso 13). Desde la carpeta del TP: tableros.bat (Windows) o ./tableros.sh,
o desde codigo/:

    streamlit run tablero/app.py
"""
import streamlit as st

st.set_page_config(page_title="IDW · Tableros del DWA", page_icon=":material/database:", layout="wide")

pg = st.navigation({
    "Explotación": [st.Page("ventas.py", title="Ventas 1998 (DP01)", icon=":material/insights:", default=True)],
    "Calidad": [st.Page("calidad.py", title="Calidad de datos (DQM)", icon=":material/fact_check:"),
                st.Page("incidencias.py", title="Incidencias por área", icon=":material/assignment_late:")],
})
pg.run()

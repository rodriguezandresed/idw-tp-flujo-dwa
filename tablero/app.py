"""Tableros del TP (paso 13). Uso, desde tp/:

    streamlit run tablero/app.py
"""
import streamlit as st

st.set_page_config(page_title="IDW · Tableros del DWA", layout="wide")

pg = st.navigation([
    st.Page("ventas.py", title="Ventas por cliente y país (DP01)", default=True),
    st.Page("calidad.py", title="Calidad de datos (DQM)"),
    st.Page("incidencias.py", title="Incidencias por área"),
])
pg.run()

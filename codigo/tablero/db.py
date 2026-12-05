"""Acceso de solo lectura a dwa.sqlite para los tableros."""
from pathlib import Path

import sqlite3

import pandas as pd
import streamlit as st

DB = Path(__file__).resolve().parent.parent / "dwa.sqlite"


@st.cache_resource
def conexion():
    if not DB.exists():
        st.error(f"No existe {DB.name}: correr `python codigo/run.py` desde la raíz del TP.")
        st.stop()
    return sqlite3.connect(f"{DB.as_uri()}?mode=ro", uri=True, check_same_thread=False)


@st.cache_data
def q(sql: str, params: tuple = ()) -> pd.DataFrame:
    return pd.read_sql_query(sql, conexion(), params=list(params))

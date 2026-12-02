"""Acceso de solo lectura a dwa.sqlite para los tableros."""
from pathlib import Path

import sqlite3

import pandas as pd
import streamlit as st

DB = Path(__file__).resolve().parent.parent / "dwa.sqlite"


@st.cache_resource
def conexion():
    if not DB.exists():
        st.error(f"No existe {DB.name}: correr `python run.py` en la carpeta del TP.")
        st.stop()
    return sqlite3.connect(f"file:{DB.as_posix()}?mode=ro", uri=True, check_same_thread=False)


@st.cache_data
def q(sql: str, params: tuple = ()) -> pd.DataFrame:
    return pd.read_sql_query(sql, conexion(), params=list(params))


def moneda(x: float) -> str:
    """Formato corto en miles con coma decimal: 445,5 k."""
    return f"{x / 1000:,.1f} k".replace(",", "X").replace(".", ",").replace("X", ".")

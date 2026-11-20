"""Acceso de solo lectura a dwa.duckdb para los tableros."""
from pathlib import Path

import duckdb
import pandas as pd
import streamlit as st

DB = Path(__file__).resolve().parent.parent / "dwa.duckdb"


@st.cache_resource
def conexion():
    if not DB.exists():
        st.error(f"No existe {DB.name}: correr `python run.py` en la carpeta del TP.")
        st.stop()
    return duckdb.connect(str(DB), read_only=True)


@st.cache_data
def q(sql: str, params: tuple = ()) -> pd.DataFrame:
    return conexion().execute(sql, list(params)).df()


def moneda(x: float) -> str:
    """Formato corto en miles con coma decimal: 445,5 k."""
    return f"{x / 1000:,.1f} k".replace(",", "X").replace(".", ",").replace("X", ".")

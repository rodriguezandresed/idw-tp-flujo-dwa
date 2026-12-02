"""Estilo común de los tableros: tipografía, paleta, tarjetas de indicadores, hallazgos y gráficos."""
import html

import altair as alt
import streamlit as st

# Paleta: tinta azul petróleo para lo principal, ámbar para lo que pide atención.
TINTA = "#16324f"
ACENTO = "#0f766e"
ACENTO_SUAVE = "#99d5cf"
AMBAR = "#d97706"
ROJO = "#b42318"
VERDE = "#15803d"
GRIS = "#64748b"
GRIS_CLARO = "#e2e8f0"
FONDO = "#f6f8fb"
SERIE = ["#0f766e", "#16324f", "#d97706", "#7c3aed", "#0284c7", "#be185d", "#65a30d", "#64748b"]

FUENTES = ("https://fonts.googleapis.com/css2?family=IBM+Plex+Sans:wght@400;500;600"
           "&family=IBM+Plex+Sans+Condensed:wght@600;700&display=swap")

CSS = f"""
<style>
@import url('{FUENTES}');
html, body, [class*="css"], .stMarkdown, .stDataFrame, button, input {{ font-family: 'IBM Plex Sans', sans-serif; }}
.block-container {{ padding-top: 3.4rem; padding-bottom: 3rem; max-width: 1400px; }}
h1, h2, h3 {{ font-family: 'IBM Plex Sans Condensed', 'IBM Plex Sans', sans-serif; letter-spacing: -0.01em; color: {TINTA}; }}
.tp-cab {{ display: flex; flex-direction: column; gap: .35rem; margin-bottom: 1.2rem; }}
.tp-eti {{ font-size: .74rem; letter-spacing: .12em; text-transform: uppercase; color: {ACENTO}; font-weight: 600; }}
.tp-tit {{ font-family: 'IBM Plex Sans Condensed', sans-serif; font-size: 2.3rem; font-weight: 700; color: {TINTA}; line-height: 1.05; }}
.tp-sub {{ color: {GRIS}; font-size: 1rem; max-width: 70ch; }}
.tp-kpis {{ display: grid; grid-template-columns: repeat(var(--n, 4), minmax(0, 1fr)); gap: .8rem; margin: .4rem 0 1.4rem; }}
@media (max-width: 1100px) {{ .tp-kpis {{ grid-template-columns: repeat(3, minmax(0, 1fr)); }} .tp-hall {{ grid-template-columns: repeat(2, minmax(0, 1fr)) !important; }} }}
@media (max-width: 640px) {{ .tp-kpis, .tp-hall {{ grid-template-columns: 1fr !important; }} }}
.tp-kpi {{ background: white; border: 1px solid {GRIS_CLARO}; border-radius: 10px; padding: .9rem 1rem .8rem;
          box-shadow: 0 1px 2px rgba(15, 23, 42, .04); border-top: 3px solid var(--c, {ACENTO}); }}
.tp-kpi .v {{ white-space: nowrap; font-family: 'IBM Plex Sans Condensed', sans-serif; font-size: 1.55rem; font-weight: 700; color: {TINTA};
             font-variant-numeric: tabular-nums; line-height: 1.1; }}
.tp-kpi .l {{ font-size: .8rem; color: {GRIS}; text-transform: uppercase; letter-spacing: .06em; margin-top: .15rem; }}
.tp-kpi .n {{ font-size: .82rem; color: {TINTA}; margin-top: .35rem; }}
.tp-sec {{ margin: 1.6rem 0 .5rem; padding-bottom: .35rem; border-bottom: 1px solid {GRIS_CLARO}; }}
.tp-sec .t {{ font-family: 'IBM Plex Sans Condensed', sans-serif; font-size: 1.35rem; font-weight: 700; color: {TINTA}; }}
.tp-sec .b {{ color: {GRIS}; font-size: .92rem; }}
.tp-hall {{ display: grid; grid-template-columns: repeat(var(--n, 3), minmax(0, 1fr)); gap: .8rem; margin: .4rem 0 1rem; }}
.tp-h {{ background: white; border: 1px solid {GRIS_CLARO}; border-left: 4px solid var(--c, {ACENTO}); border-radius: 8px;
        padding: .75rem .9rem; font-size: .92rem; color: {TINTA}; }}
.tp-h b {{ display: block; font-size: .72rem; letter-spacing: .1em; text-transform: uppercase; color: var(--c, {ACENTO});
          margin-bottom: .25rem; }}
.tp-pill {{ display: inline-block; padding: .15rem .6rem; border-radius: 999px; font-size: .78rem; font-weight: 600;
           background: var(--f, #ccfbf1); color: var(--c, {ACENTO}); }}
section[data-testid="stSidebar"] {{ background: {TINTA}; }}
section[data-testid="stSidebar"] * {{ color: #e8eef5 !important; }}
section[data-testid="stSidebar"] [data-baseweb="select"] * , section[data-testid="stSidebar"] input {{ color: {TINTA} !important; }}
div[data-testid="stTabs"] button p {{ font-weight: 600; }}
</style>
"""


def aplicar():
    st.markdown(CSS, unsafe_allow_html=True)


def _e(x):
    return html.escape(str(x))


def encabezado(etiqueta, titulo, subtitulo):
    st.markdown(f'<div class="tp-cab"><div class="tp-eti">{_e(etiqueta)}</div><div class="tp-tit">{_e(titulo)}</div>'
                f'<div class="tp-sub">{subtitulo}</div></div>', unsafe_allow_html=True)


def kpis(items):
    """items: (valor, etiqueta, nota, color o None)."""
    tarjetas = "".join(
        f'<div class="tp-kpi" style="--c:{c or ACENTO}"><div class="v">{_e(v)}</div><div class="l">{_e(l)}</div>'
        + (f'<div class="n">{n}</div>' if n else "") + "</div>"
        for v, l, n, c in items)
    st.markdown(f'<div class="tp-kpis" style="--n:{len(items)}">{tarjetas}</div>', unsafe_allow_html=True)


def seccion(titulo, bajada=""):
    st.markdown(f'<div class="tp-sec"><div class="t">{_e(titulo)}</div>'
                + (f'<div class="b">{bajada}</div>' if bajada else "") + "</div>", unsafe_allow_html=True)


def hallazgos(items):
    """items: (rótulo, texto con HTML simple, color o None)."""
    st.markdown(f'<div class="tp-hall" style="--n:{len(items)}">' + "".join(
        f'<div class="tp-h" style="--c:{c or ACENTO}"><b>{_e(r)}</b>{t}</div>' for r, t, c in items) + "</div>",
        unsafe_allow_html=True)


def pill(texto, color=ACENTO, fondo="#ccfbf1"):
    return f'<span class="tp-pill" style="--c:{color};--f:{fondo}">{_e(texto)}</span>'


def num(x, d=0):
    """Número con punto de miles y coma decimal."""
    s = f"{x:,.{d}f}"
    return s.replace(",", "X").replace(".", ",").replace("X", ".")


def plata(x):
    if abs(x) >= 1_000_000:
        return f"US$ {num(x / 1_000_000, 2)} M"
    if abs(x) >= 1_000:
        return f"US$ {num(x / 1_000, 1)} k"
    return f"US$ {num(x, 0)}"


def pct(x, d=1):
    return f"{num(100 * x, d)} %"


def grafico(c, alto=320):
    """Configuración común de los gráficos Altair."""
    return (c.properties(height=alto)
            .configure(font="IBM Plex Sans", background="white")
            .configure_view(strokeWidth=0)
            .configure_axis(labelColor=GRIS, titleColor=GRIS, gridColor="#eef2f6", domainColor=GRIS_CLARO,
                            tickColor=GRIS_CLARO, labelFontSize=12, titleFontSize=12, titleFontWeight=500)
            .configure_legend(labelColor=TINTA, titleColor=GRIS, labelFontSize=12, titleFontSize=12, orient="top")
            .configure_title(color=TINTA, fontSize=14, anchor="start"))


def mostrar(c, alto=320):
    st.altair_chart(grafico(c, alto), width="stretch", theme=None)

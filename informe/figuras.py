"""Figuras del informe: flujo de capas, modelo dimensional y DER de DWA, DQM, MET y DWM.

    python ../codigo/run.py && python figuras.py

Los DER de las capas de control se dibujan leyendo las columnas y claves de dwa.sqlite,
así siguen a la base si cambia un script.
"""
import os

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import FancyBboxPatch

os.chdir(os.path.dirname(os.path.abspath(__file__)))
DB = "../codigo/dwa.sqlite"

AZUL, GRIS, VERDE, NARANJA = "#1f4e79", "#595959", "#2e7d32", "#b45309"


def caja(ax, x, y, w, h, titulo, cuerpo="", color=AZUL, fs=12, fs_titulo=None):
    ax.add_patch(FancyBboxPatch((x, y), w, h, boxstyle="round,pad=0.02,rounding_size=0.08",
                                fc="white", ec=color, lw=1.6))
    ax.text(x + w / 2, y + h - 0.18, titulo, ha="center", va="top",
            fontsize=fs_titulo or fs, weight="bold", color=color)
    if cuerpo:
        ax.text(x + w / 2, y + h - 0.48, cuerpo, ha="center", va="top", fontsize=fs - 1.5, color="#222222",
                linespacing=1.25)


def linea(ax, x1, y1, x2, y2):
    ax.plot([x1, x2], [y1, y2], color=GRIS, lw=1.3)


def flecha(ax, x1, y1, x2, y2, texto="", color=GRIS):
    ax.annotate("", xy=(x2, y2), xytext=(x1, y1),
                arrowprops=dict(arrowstyle="-|>", color=color, lw=1.3))
    if texto:
        ax.text((x1 + x2) / 2, (y1 + y2) / 2 + 0.12, texto, ha="center", va="bottom", fontsize=7, color=color)


def flujo():
    fig, ax = plt.subplots(figsize=(11, 3.6))
    ax.set_xlim(0, 15.8)
    ax.set_ylim(0, 4.6)
    ax.axis("off")
    caja(ax, 0.1, 2.2, 2.2, 2.2, "CSV", "Ingesta1\n(11 tablas)\n\nIngesta2\n(novedades,\nscore, países)", GRIS)
    caja(ax, 2.9, 2.2, 2.2, 2.2, "TXT_", "todo texto\n\nperfilado\nvalidación\ncorrección")
    caja(ax, 5.7, 2.2, 2.2, 2.2, "TMP_", "tipos del DER\nclave primaria\n\nintegridad\nreferencial")
    caja(ax, 8.5, 2.2, 2.6, 2.2, "DWA_", "7 dimensiones\n2 hechos (línea\ny pedido)\n\nenriquecimiento")
    caja(ax, 8.5, 0.2, 2.6, 1.15, "DWM_", "historia por campo\nversiones con vigencia", NARANJA)
    caja(ax, 11.7, 2.2, 1.7, 2.2, "DP01_", "ventas 1998\ncliente × país\n× mes", VERDE)
    caja(ax, 13.8, 2.2, 1.9, 2.2, "Tableros", "Streamlit\n\nventas\ncalidad\nincidencias", VERDE)
    flecha(ax, 2.3, 3.3, 2.9, 3.3)
    flecha(ax, 5.1, 3.3, 5.7, 3.3)
    flecha(ax, 7.9, 3.3, 8.5, 3.3)
    flecha(ax, 9.8, 2.2, 9.8, 1.40)
    flecha(ax, 11.1, 3.3, 11.7, 3.3)
    flecha(ax, 13.4, 3.3, 13.8, 3.3)
    ax.add_patch(FancyBboxPatch((0.1, 0.2), 7.8, 1.15, boxstyle="round,pad=0.02", fc="#eef3f8", ec=AZUL, lw=1.2))
    ax.text(4.0, 0.775, "DQM_  log · procesos · controles · errores\ncorrecciones · perfil · decisiones · incidencias",
            ha="center", va="center", fontsize=11, color=AZUL)
    ax.add_patch(FancyBboxPatch((11.5, 0.2), 4.2, 1.15, boxstyle="round,pad=0.02", fc="#f3f3f3", ec=GRIS, lw=1.2))
    ax.text(13.6, 0.775, "MET_  scripts · entidades · linaje\natributos · formato · países\narchivos · responsables · tableros",
            ha="center", va="center", fontsize=10.5, color=GRIS)
    fig.tight_layout()
    fig.savefig("fig_flujo.png", dpi=200)


def estrella():
    fig, ax = plt.subplots(figsize=(10.5, 8.6))
    ax.set_xlim(0, 14.4)
    ax.set_ylim(0, 11.4)
    ax.axis("off")
    hechos = {
        "V": (0.2, 3.3, 6.7, 4.7, "DWA_FACT_VENTAS",
              "grano: línea de pedido\n\nventa_sk · pedido_id (degenerada) · producto_sk\ncliente_sk · empleado_sk\n"
              "transportista_sk · destino_sk · pais_envio_sk\nfecha_pedido_sk · fecha_envio_sk\n\n"
              "precio_unitario · cantidad · descuento\n"
              "importe_bruto* · importe_neto* · flete_asignado*\ndias_entrega* · entrega_tardia*"),
        "P": (7.5, 3.3, 6.7, 4.7, "DWA_FACT_PEDIDOS",
              "grano: pedido\n\npedido_sk · pedido_id (degenerada) · cliente_sk\nempleado_sk · transportista_sk · destino_sk\n"
              "pais_envio_sk · fecha_pedido_sk\nfecha_requerida_sk · fecha_envio_sk\n\nflete · activo\n"
              "cantidad_lineas* · unidades* · importe_bruto*\nimporte_total* · dias_entrega* · entrega_tardia*"),
    }
    for x, y, w, h, t, c in hechos.values():
        caja(ax, x, y, w, h, t, c, AZUL, 12.5)
    dims = {
        "tiempo": (0.15, 9.4, "DWA_DIM_TIEMPO", "fecha_sk (AAAAMMDD)\naño · trimestre · mes · día"),
        "destino": (4.95, 9.4, "DWA_DIM_DESTINO", "destino_sk · destinatario\ndirección · ciudad · país"),
        "producto": (9.75, 9.4, "DWA_DIM_PRODUCTO", "producto_sk · categoría\nclase_abc* · ranking*"),
        "cliente": (0.15, 1.1, "DWA_DIM_CLIENTE", "cliente_sk · cliente_id · ciudad\nscore · segmento_rfm* (RFM)"),
        "empleado": (4.95, 1.1, "DWA_DIM_EMPLEADO", "empleado_sk · empleado_id\ncargo · jefe* · antigüedad*"),
        "transportista": (9.75, 1.1, "DWA_DIM_TRANSPORTISTA", "transportista_sk\ntransportista_id · nombre"),
    }
    for x, y, t, c in dims.values():
        caja(ax, x, y, 4.5, 1.5, t, c, GRIS, 12.5, fs_titulo=11.5)
    # País: copo de nieve, colgado del cliente y del envío; sale a la izquierda del hecho de ventas.
    caja(ax, 0.15, -0.9, 4.5, 1.5, "DWA_DIM_PAIS", "pais_sk · país · población\nPBI · pbi_per_capita*", GRIS, 12.5,
         fs_titulo=11.5)
    usa = {"tiempo": "VP", "destino": "VP", "producto": "V", "cliente": "VP", "empleado": "VP", "transportista": "VP"}
    for d, hs in usa.items():
        x, y, _, _ = dims[d]
        arriba = y > 5
        for h in hs:
            hx, hy, hw, hh, _, _ = hechos[h]
            px = min(max(x + 2.25, hx + 0.4), hx + hw - 0.4)
            linea(ax, x + 2.25, y if arriba else y + 1.5, px, hy + hh if arriba else hy)
    linea(ax, 2.4, 1.1, 2.4, 0.6)        # cliente -> país
    ax.text(4.95, -0.15, "cliente → país y destino → país: copo de nieve · pais_envio_sk en ambos hechos\n"
            "* capa de Enriquecimiento · claves _sk: UUID v7 (salvo fecha_sk AAAAMMDD)",
            ha="left", va="center", fontsize=11.0, color=GRIS, linespacing=1.5)
    ax.set_ylim(-1.0, 11.0)
    fig.tight_layout()
    fig.savefig("fig_estrella.png", dpi=200)


# ---------------------------------------------------------------- DER de las capas de control
def columnas(con, tabla):
    info = con.execute("select name, type, pk from pragma_table_info(?) order by cid", [tabla]).fetchall()
    pk = {c for c, _, k in info if k}
    filas = [(c, t.split("(")[0].upper()) for c, t, _ in info]
    corto = {"VARCHAR": "texto", "INTEGER": "entero", "BIGINT": "entero", "DOUBLE": "real", "BOOLEAN": "lógico",
             "TIMESTAMP": "momento", "DATE": "fecha", "TEXT": "texto",
             "REAL": "real", "DECIMAL": "decimal"}
    def marca(c):
        if c in pk:
            return "PK "
        if (c.endswith("_sk") and tabla.startswith("DWA_")) or (c == "pedido_id" and tabla == "DWA_FACT_VENTAS"):
            return "\u200b"
        return ""
    return [(marca(c) + c, corto.get(t, "decimal" if t.startswith("DECIMAL") else t.lower())) for c, t in filas]


ANCHO, FILA, CAB, GAP_X, GAP_Y = 4.6, 0.36, 0.62, 2.8, 1.6


def tabla_der(ax, cols, tabla, x, y_top, color):
    h = CAB + FILA * len(cols) + 0.15
    ax.add_patch(FancyBboxPatch((x, y_top - h), ANCHO, h, boxstyle="square,pad=0", fc="white", ec=color, lw=1.4))
    ax.add_patch(FancyBboxPatch((x, y_top - CAB), ANCHO, CAB, boxstyle="square,pad=0", fc=color, ec=color, lw=1.4))
    ax.text(x + ANCHO / 2, y_top - CAB / 2, tabla, ha="center", va="center",
            fontsize=9.8 if len(tabla) >= 20 else 10.5, weight="bold", color="white")
    for i, (c, t) in enumerate(cols):
        yy = y_top - CAB - FILA * (i + 0.5) - 0.05
        ax.text(x + 0.12, yy, c, ha="left", va="center", fontsize=10.5,
                weight="bold" if c.startswith("PK ") else "normal",
                color=NARANJA if c.startswith("\u200b") else "#222222")
        ax.text(x + ANCHO - 0.12, yy, t, ha="right", va="center", fontsize=10.5, color=GRIS)
    return (x, y_top - h, ANCHO, h)


def borde(r, px, py):
    """Punto del borde del rectángulo r en la dirección de (px, py) desde su centro."""
    x, y, w, h = r
    cx, cy = x + w / 2, y + h / 2
    dx, dy = px - cx, py - cy
    t = min(w / 2 / abs(dx) if dx else 1e9, h / 2 / abs(dy) if dy else 1e9)
    return cx + dx * t, cy + dy * t


def relacion(ax, ra, rb, texto):
    # Entre cajas de la misma fila la flecha va a la altura del encabezado; si no, centro a centro.
    if abs(ra[1] + ra[3] - rb[1] - rb[3]) < 1e-6:
        y = ra[1] + ra[3] - CAB - 0.9
        a = (ra[0] if ra[0] > rb[0] else ra[0] + ra[2], y)
        b = (rb[0] + rb[2] if ra[0] > rb[0] else rb[0], y)
    else:
        ca = (ra[0] + ra[2] / 2, ra[1] + ra[3] / 2)
        cb = (rb[0] + rb[2] / 2, rb[1] + rb[3] / 2)
        a, b = borde(ra, *cb), borde(rb, *ca)
    ax.annotate("", xy=b, xytext=a, arrowprops=dict(arrowstyle="-|>", color=GRIS, lw=1.2))
    vertical = abs(a[0] - b[0]) < 0.5
    ax.text((a[0] + b[0]) / 2 + (0.15 if vertical else 0), (a[1] + b[1]) / 2 + (0 if vertical else 0.12), texto,
            ha="left" if vertical else "center", va="center" if vertical else "bottom", fontsize=10.5,
            color=NARANJA, linespacing=1.1)


def der(archivo, grilla, relaciones, nota, color):
    """grilla: filas de tablas (None = hueco), de arriba abajo, en tres columnas."""
    import sqlite3
    con = sqlite3.connect(f"file:{DB}?mode=ro", uri=True)
    cols = {t: columnas(con, t) for fila in grilla for t in fila if t}
    con.close()
    altos = [max(CAB + FILA * len(cols[t]) + 0.15 for t in fila if t) for fila in grilla]
    ancho = 3 * ANCHO + 2 * GAP_X + 0.4
    alto_nota = 0.45 * (nota.count("\n") + 1) + 0.4
    alto = sum(altos) + GAP_Y * (len(grilla) - 1) + 0.4 + alto_nota
    fig, ax = plt.subplots(figsize=(ancho / 2, alto / 2))
    ax.set_xlim(0, ancho)
    ax.set_ylim(0, alto)
    ax.axis("off")
    r, y = {}, alto - 0.2
    for fila, h in zip(grilla, altos):
        for j, t in enumerate(fila):
            if t:
                c = color if t.split("_")[0] in ("DQM", "MET", "DWM") or t.startswith("DWA_FACT") else GRIS
                r[t] = tabla_der(ax, cols[t], t, 0.2 + j * (ANCHO + GAP_X), y, c)
        y -= h + GAP_Y
    for a, b, texto in relaciones:
        relacion(ax, r[a], r[b], texto)
    ax.text(0.2, 0.2, nota, ha="left", va="bottom", fontsize=10.5, color=GRIS, linespacing=1.3)
    fig.tight_layout(pad=0.2)
    fig.savefig(archivo, dpi=200)


def der_dwa():
    der("fig_der_dwa.png", [
        ["DWA_FACT_VENTAS", "DWA_FACT_PEDIDOS", "DWA_DIM_TIEMPO"],
        ["DWA_DIM_CLIENTE", "DWA_DIM_PAIS", "DWA_DIM_PRODUCTO"],
        ["DWA_DIM_EMPLEADO", "DWA_DIM_DESTINO", "DWA_DIM_TRANSPORTISTA"],
    ], [
        ("DWA_FACT_VENTAS", "DWA_FACT_PEDIDOS", "pedido_id"),
        ("DWA_FACT_PEDIDOS", "DWA_DIM_TIEMPO", "fecha_*_sk"),
        ("DWA_DIM_CLIENTE", "DWA_DIM_PAIS", "pais_sk"),
        ("DWA_DIM_DESTINO", "DWA_DIM_PAIS", "pais_sk"),
    ], "En naranja, las claves foráneas: cada *_sk apunta a la dimensión de su nombre (pais_envio_sk y\n"
       "pais_sk a DWA_DIM_PAIS, fecha_*_sk a DWA_DIM_TIEMPO). De los hechos a cliente, producto, empleado,\n"
       "destino y transportista no se dibujan flechas para no cruzarlas. pedido_id es dimensión degenerada.", AZUL)


def der_dqm():
    der("fig_der_dqm.png", [
        ["DQM_DECISIONES", "DQM_PROCESOS", "DQM_LOG"],
        ["DQM_CONTROLES", "DQM_ERRORES", "DQM_CORRECCIONES"],
        ["DQM_PERFIL", "DQM_CONTEXTO", "DQM_INCIDENCIAS"],
    ], [
        ("DQM_DECISIONES", "DQM_PROCESOS", "ingesta, tabla\n(rechazadas)"),
        ("DQM_DECISIONES", "DQM_CONTROLES", "ingesta, tabla"),
        ("DQM_ERRORES", "DQM_CONTROLES", "ingesta,\nproposito,\ntabla, campo,\ntipo_control"),
        ("DQM_CORRECCIONES", "DQM_ERRORES", "ingesta, tabla,\nfila, campo"),
        ("DQM_INCIDENCIAS", "DQM_CORRECCIONES", "ingesta, tabla,\nclave, campo"),
    ], "Todas las tablas llevan la ingesta de DQM_CONTEXTO. DQM_LOG y DQM_PROCESOS se relacionan\n"
       "con MET_SCRIPTS por script. DQM_INCIDENCIAS consolida DQM_CORRECCIONES, DQM_ERRORES y\n"
       "faltantes del DWA con el área de MET_RESPONSABLES. Sin claves foráneas declaradas (relaciones lógicas).", AZUL)


def der_met():
    der("fig_der_met.png", [
        ["MET_ENTIDADES", "MET_ATRIBUTOS", "MET_DESCRIPCIONES"],
        ["MET_FORMATO", "MET_LINAJE", "MET_SCRIPTS"],
        ["MET_PAISES", "MET_PAISES_CP5", "MET_TABLEROS"],
        ["MET_ARCHIVOS", "MET_ENCABEZADOS", "MET_RESPONSABLES"],
    ], [
        ("MET_ATRIBUTOS", "MET_ENTIDADES", "tabla"),
        ("MET_DESCRIPCIONES", "MET_ATRIBUTOS", "tabla, campo"),
        ("MET_LINAJE", "MET_ATRIBUTOS", ""),
        ("MET_LINAJE", "MET_SCRIPTS", "script"),
        ("MET_FORMATO", "MET_ATRIBUTOS", ""),
        ("MET_PAISES_CP5", "MET_PAISES", "pais =\npais_estandar"),
        ("MET_ENCABEZADOS", "MET_ARCHIVOS", "archivo"),
    ], "MET_LINAJE → MET_ATRIBUTOS por (tabla, campo) y por (origen_tabla, origen_campo).\n"
       "MET_FORMATO → MET_ATRIBUTOS por (TXT_ o TMP_ + tabla, campo). MET_ARCHIVOS → MET_ENTIDADES\n"
       "por tabla_txt; MET_RESPONSABLES asigna área a cada tabla de origen (usado por DQM_INCIDENCIAS).\n"
       "MET_ENTIDADES y MET_ATRIBUTOS los completa 9_1_metadata.sql desde el catálogo de SQLite.", GRIS)


def der_dwm():
    der("fig_der_dwm.png", [
        ["DWM_HISTORIA", "DWA_DIM_CLIENTE", "DWM_VERSIONES"],
    ], [
        ("DWM_HISTORIA", "DWA_DIM_CLIENTE", "entidad,\nclave"),
        ("DWM_VERSIONES", "DWA_DIM_CLIENTE", "entidad,\nclave"),
    ], "DWA_DIM_CLIENTE como ejemplo: entidad es el nombre de la tabla del DWA y clave, su\n"
       "clave de negocio. DWM_VERSIONES versiona las seis dimensiones con clave de negocio\n"
       "y DWA_FACT_PEDIDOS; DWM_HISTORIA registra los cambios campo a campo (incluidos ambos hechos).", NARANJA)


if __name__ == "__main__":
    flujo()
    estrella()
    der_dwa()
    der_dqm()
    der_met()
    der_dwm()

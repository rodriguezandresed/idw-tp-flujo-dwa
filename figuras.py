"""Figuras del informe: flujo de capas y modelo estrella. Uso: python figuras.py"""
import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import FancyBboxPatch

AZUL, GRIS, VERDE, NARANJA = "#1f4e79", "#595959", "#2e7d32", "#b45309"


def caja(ax, x, y, w, h, titulo, cuerpo="", color=AZUL, fs=12):
    ax.add_patch(FancyBboxPatch((x, y), w, h, boxstyle="round,pad=0.02,rounding_size=0.08",
                                fc="white", ec=color, lw=1.6))
    ax.text(x + w / 2, y + h - 0.18, titulo, ha="center", va="top", fontsize=fs, weight="bold", color=color)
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
    ax.set_xlim(0, 15.4)
    ax.set_ylim(0, 4.6)
    ax.axis("off")
    caja(ax, 0.1, 2.2, 2.2, 2.2, "CSV", "Ingesta1\n(11 tablas)\n\nIngesta2\n(novedades,\nscore, países)", GRIS)
    caja(ax, 2.9, 2.2, 2.2, 2.2, "TXT_", "todo texto\n\nperfilado\nvalidación\ncorrección")
    caja(ax, 5.7, 2.2, 2.2, 2.2, "TMP_", "tipos del DER\nclave primaria\n\nintegridad\nreferencial")
    caja(ax, 8.5, 2.2, 2.6, 2.2, "DWA_", "estrella de ventas\n7 dimensiones\n+ hecho\n\nenriquecimiento")
    caja(ax, 8.5, 0.2, 2.6, 1.1, "DWM_", "historia por campo", NARANJA)
    caja(ax, 11.7, 2.2, 1.7, 2.2, "DP01_", "ventas 1998\ncliente × país\n× mes", VERDE)
    caja(ax, 13.8, 2.2, 1.5, 2.2, "Tableros", "Streamlit\n\nventas\ncalidad", VERDE)
    flecha(ax, 2.3, 3.3, 2.9, 3.3)
    flecha(ax, 5.1, 3.3, 5.7, 3.3)
    flecha(ax, 7.9, 3.3, 8.5, 3.3)
    flecha(ax, 9.8, 2.2, 9.8, 1.35)
    flecha(ax, 11.1, 3.3, 11.7, 3.3)
    flecha(ax, 13.4, 3.3, 13.8, 3.3)
    ax.add_patch(FancyBboxPatch((0.1, 0.2), 7.8, 1.1, boxstyle="round,pad=0.02", fc="#eef3f8", ec=AZUL, lw=1.2))
    ax.text(4.0, 0.75, "DQM_  log · procesos · controles · errores\ncorrecciones · perfil · decisiones",
            ha="center", va="center", fontsize=11, color=AZUL)
    ax.add_patch(FancyBboxPatch((11.7, 0.2), 3.6, 1.1, boxstyle="round,pad=0.02", fc="#f3f3f3", ec=GRIS, lw=1.2))
    ax.text(13.5, 0.75, "MET_  scripts · entidades\natributos · reglas de formato\npaíses · tableros",
            ha="center", va="center", fontsize=10.5, color=GRIS)
    fig.tight_layout()
    fig.savefig("fig_flujo.png", dpi=200)


def estrella():
    fig, ax = plt.subplots(figsize=(10.5, 7.2))
    ax.set_xlim(0, 14)
    ax.set_ylim(0, 10)
    ax.axis("off")
    caja(ax, 4.8, 2.9, 4.4, 4.3, "DWA_FACT_VENTAS",
         "grano: línea de pedido\n\npedido_sk · producto_sk\ncliente_sk · empleado_sk\ntransportista_sk · pais_envio_sk\n"
         "fecha_pedido_sk · fecha_envio_sk\n\nprecio_unitario · cantidad · descuento\n"
         "importe_bruto · importe_neto*\nflete_asignado* · dias_entrega*\nentrega_tardia*", AZUL, 12.5)
    dims = [
        (0.2, 7.9, "DWA_DIM_TIEMPO", "fecha_sk (AAAAMMDD)\nanio · trimestre · mes\ndía · fin_de_semana"),
        (5.0, 7.9, "DWA_DIM_PEDIDO", "pedido_sk · pedido_id\nfechas · flete · envío\nimporte_total* · dias_entrega*"),
        (9.8, 7.9, "DWA_DIM_PRODUCTO", "producto_sk · producto_id\ncategoría · proveedor\nprecio_lista · discontinuado"),
        (0.2, 4.2, "DWA_DIM_CLIENTE", "cliente_sk · cliente_id\nempresa · ciudad · país\nscore (Ingesta2)\nventas_totales*"),
        (9.8, 4.2, "DWA_DIM_EMPLEADO", "empleado_sk · empleado_id\napellido · cargo · jefe*\nantigüedad*"),
        (0.2, 0.8, "DWA_DIM_PAIS", "pais_sk · pais\npoblación · PBI · lat/long\npbi_per_capita* (Ingesta2)"),
        (9.8, 0.8, "DWA_DIM_TRANSPORTISTA", "transportista_sk\ntransportista_id · nombre"),
    ]
    for x, y, t, c in dims:
        caja(ax, x, y, 4.0, 1.8, t, c, GRIS, 12.5)
    linea(ax, 4.2, 8.8, 4.8, 7.2)    # tiempo
    linea(ax, 7.0, 7.9, 7.0, 7.2)    # pedido
    linea(ax, 9.8, 8.8, 9.2, 7.2)    # producto
    linea(ax, 4.2, 5.1, 4.8, 5.1)    # cliente
    linea(ax, 9.8, 5.1, 9.2, 5.1)    # empleado
    linea(ax, 9.8, 1.7, 8.4, 2.9)    # transportista
    linea(ax, 2.2, 4.2, 2.2, 2.6)    # cliente → país
    linea(ax, 5.6, 2.9, 4.2, 1.7)    # país de envío
    ax.text(7.0, 0.25, "* campo de la capa de Enriquecimiento · claves _sk: UUID v7",
            ha="center", fontsize=11.5, color=GRIS)
    fig.tight_layout()
    fig.savefig("fig_estrella.png", dpi=200)


if __name__ == "__main__":
    flujo()
    estrella()

#!/usr/bin/env sh
# Levanta los tableros del TP en macOS o Linux: ./tableros.sh
#   ./tableros.sh rehacer   vuelve a crear la base desde los CSV antes de abrir los tableros
set -e
cd "$(dirname "$0")/codigo"
PY=$(command -v python3 || command -v python) || { echo "No se encontró Python 3."; exit 1; }

echo "Instalando dependencias..."
"$PY" -m pip install --quiet -r requirements.txt

[ "$1" = "rehacer" ] && rm -f dwa.sqlite
if [ ! -f dwa.sqlite ]; then
    echo "Creando la base dwa.sqlite desde los CSV..."
    "$PY" run.py
fi

echo "Abriendo los tableros en http://localhost:8501 (Ctrl+C para detenerlos)"
( sleep 4; (command -v open >/dev/null && open http://localhost:8501) || xdg-open http://localhost:8501 ) >/dev/null 2>&1 &
"$PY" -m streamlit run tablero/app.py --server.port 8501

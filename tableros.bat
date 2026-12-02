@echo off
rem Levanta los tableros del TP. Doble clic, o desde una terminal: tableros.bat
rem   tableros.bat rehacer   vuelve a crear la base desde los CSV antes de abrir los tableros
setlocal
cd /d "%~dp0codigo"

where python >nul 2>nul
if errorlevel 1 (
    echo No se encontro Python 3. Instalarlo desde https://www.python.org y volver a ejecutar.
    pause
    exit /b 1
)

echo Instalando dependencias...
python -m pip install --quiet -r requirements.txt
if errorlevel 1 (
    echo No se pudieron instalar las dependencias.
    pause
    exit /b 1
)

if /i "%~1"=="rehacer" if exist dwa.sqlite del dwa.sqlite
if not exist dwa.sqlite (
    echo Creando la base dwa.sqlite desde los CSV...
    python run.py
    if errorlevel 1 (
        echo Fallo la creacion de la base.
        pause
        exit /b 1
    )
)

echo Abriendo los tableros en http://localhost:8501 (cerrar esta ventana para detenerlos)
start "" cmd /c "timeout /t 4 >nul & start http://localhost:8501"
python -m streamlit run tablero/app.py --server.port 8501

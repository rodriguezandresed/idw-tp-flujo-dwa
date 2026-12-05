@echo off
rem Levanta los tableros del TP. Doble clic, o desde una terminal: tableros.bat
rem   tableros.bat rehacer   vuelve a crear la base desde los CSV antes de abrir los tableros
setlocal
set "ROOT=%~dp0"
set "VENV=%ROOT%.venv"
set "VPY=%VENV%\Scripts\python.exe"

set "PY_CMD="
python -c "import sys; sys.exit(0 if sys.version_info >= (3, 9) else 1)" >nul 2>nul
if not errorlevel 1 (
    set "PY_CMD=python"
) else (
    py -3 -c "import sys; sys.exit(0 if sys.version_info >= (3, 9) else 1)" >nul 2>nul
    if not errorlevel 1 (
        set "PY_CMD=py -3"
    )
)

if "%PY_CMD%"=="" (
    echo No se encontro Python 3. Instalarlo desde https://www.python.org y volver a ejecutar.
    pause
    exit /b 1
)

if not exist "%VPY%" (
    echo Creando entorno virtual en .venv...
    %PY_CMD% -m venv "%VENV%"
    if errorlevel 1 (
        echo No se pudo crear el entorno virtual.
        pause
        exit /b 1
    )
)

"%VPY%" -c "import streamlit, altair, pandas, pydeck" >nul 2>nul
if errorlevel 1 (
    echo Instalando dependencias en .venv...
    "%VPY%" -m pip install --quiet -r "%ROOT%codigo\requirements.txt"
    if errorlevel 1 (
        echo No se pudieron instalar las dependencias.
        pause
        exit /b 1
    )
)

cd /d "%ROOT%codigo"
if /i "%~1"=="rehacer" if exist dwa.sqlite del dwa.sqlite
if not exist dwa.sqlite (
    echo Creando la base dwa.sqlite desde los CSV...
    "%VPY%" run.py
    if errorlevel 1 (
        echo Fallo la creacion de la base.
        pause
        exit /b 1
    )
)

echo Abriendo los tableros en http://localhost:8501 (cerrar esta ventana para detenerlos)
start "" cmd /c "timeout /t 4 >nul & start http://localhost:8501"
"%VPY%" -m streamlit run tablero/app.py --server.port 8501
if errorlevel 1 (
    echo Error al iniciar los tableros.
    pause
    exit /b 1
)

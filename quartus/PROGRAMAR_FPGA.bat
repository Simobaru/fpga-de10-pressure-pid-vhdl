@echo off
setlocal EnableDelayedExpansion
cd /d "%~dp0"

set "QPGM="
for /f "delims=" %%I in ('where quartus_pgm.exe 2^>nul') do if not defined QPGM set "QPGM=%%I"
if not defined QPGM for /d %%D in ("C:\altera_lite\*" "C:\intelFPGA_lite\*" "C:\intelFPGA\*" "C:\altera\*") do (
    if exist "%%~D\quartus\bin64\quartus_pgm.exe" set "QPGM=%%~D\quartus\bin64\quartus_pgm.exe"
)

echo ========================================================
echo   PROGRAMAR DE10-LITE - PLANTA DE PRESION UAO (.sof)
echo ========================================================

if not defined QPGM (
    echo [ERROR] No se encontro quartus_pgm.exe.
    pause
    exit /b 1
)

set "SOF_PATH=%~dp0output_files\DE10_Control_Presion.sof"
if not exist "%SOF_PATH%" (
    echo [ERROR] No se encontro el archivo %SOF_PATH%
    pause
    exit /b 1
)

echo Cargando SOF en la DE10-Lite...
"%QPGM%" -c "USB-Blaster [USB-0]" -m jtag -o "p;%SOF_PATH%@1"
if %errorlevel% equ 0 (
    echo.
    echo [OK] FPGA Programada exitosamente.
) else (
    echo.
    echo [ERROR] Fallo la programacion. Revisa la conexion USB.
)
pause

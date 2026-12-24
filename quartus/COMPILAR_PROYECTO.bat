@echo off
setlocal EnableDelayedExpansion
cd /d "%~dp0"

set "QSH="
for /f "delims=" %%I in ('where quartus_sh.exe 2^>nul') do if not defined QSH set "QSH=%%I"
if not defined QSH for /d %%D in ("C:\altera_lite\*" "C:\intelFPGA_lite\*" "C:\intelFPGA\*" "C:\altera\*") do (
    if exist "%%~D\quartus\bin64\quartus_sh.exe" set "QSH=%%~D\quartus\bin64\quartus_sh.exe"
)

echo ========================================================
echo   COMPILACION QUARTUS - PROYECTO DEFINITIVO
echo ========================================================

if not defined QSH (
    echo [ERROR] No se encontro quartus_sh.exe.
    pause
    exit /b 1
)

"%QSH%" --flow compile DE10_Control_Presion
if %errorlevel% equ 0 (
    echo.
    echo [OK] Compilacion completada con exito.
) else (
    echo.
    echo [ERROR] Ocurrio un error durante la compilacion.
)
pause

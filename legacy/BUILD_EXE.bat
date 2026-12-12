@echo off
setlocal
title Build Storage Analyzer PRO
echo ===============================================
echo   COMPILANDO STORAGE ANALYZER PRO PARA WINDOWS
echo ===============================================
where py >nul 2>nul
if errorlevel 1 (
  echo Python nao encontrado. Instale Python 3.10+ e marque Add Python to PATH.
  pause
  exit /b 1
)
py -m pip install --upgrade pip
py -m pip install pyinstaller
py -m PyInstaller --noconfirm --clean --onefile --windowed --name StorageAnalyzerPRO storage_analyzer_pro.py
if errorlevel 1 (
  echo Falha na compilacao. Confira as mensagens acima.
  pause
  exit /b 1
)
echo.
echo SUCESSO! Executavel: dist\StorageAnalyzerPRO.exe
pause

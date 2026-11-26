@echo off
chcp 65001 >nul
setlocal EnableDelayedExpansion

set "SRC_PY=%~dp0runtime\python"
set "DST_PY=%~1"
if "%DST_PY%"=="" set "DST_PY=C:\JINX_Python_Mini"

echo ========================================================================
echo   JINX MuScriptor Studio - Сборка минимального портативного Python + pip
echo ========================================================================
echo   Источник   : "%SRC_PY%"
echo   Назначение : "%DST_PY%"
echo ------------------------------------------------------------------------

if not exist "%SRC_PY%\python.exe" (
    echo [ОШИБКА] Не найден исходный Python: "%SRC_PY%\python.exe"
    pause
    exit /b 1
)

if exist "%DST_PY%" (
    echo [1/4] Очистка старой папки назначения...
    rmdir /s /q "%DST_PY%"
)

echo [2/4] Копирование файлов Python...
robocopy "%SRC_PY%" "%DST_PY%" /E /NFL /NDL /NJH /NJS /NC /NS /NP >nul

echo [3/4] Удаление лишних модулей, тестов, C++ заголовков и __pycache__ (pip сохраняется)...
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
  "$root = '%DST_PY%';" ^
  "$before = [Math]::Round(((Get-ChildItem $root -Recurse -File | Measure-Object Length -Sum).Sum / 1MB), 1);" ^
  "$dropStd = @('tcl','Lib\test','Lib\tkinter','Lib\idlelib','Lib\pydoc_data','Lib\ensurepip','Lib\lib2to3','Lib\turtledemo');" ^
  "foreach ($r in $dropStd) { $p = Join-Path $root $r; if (Test-Path $p) { Remove-Item $p -Recurse -Force -ErrorAction SilentlyContinue } };" ^
  "$sp = Join-Path $root 'Lib\site-packages';" ^
  "$dropSp = @('torch\include','torch\share','torch\test');" ^
  "foreach ($r in $dropSp) { $p = Join-Path $sp $r; if (Test-Path $p) { Remove-Item $p -Recurse -Force -ErrorAction SilentlyContinue } };" ^
  "Get-ChildItem $sp -Recurse -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -in @('test','tests','testing','__pycache__') -and $_.FullName -notlike '*\torch\testing*' } | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue;" ^
  "Get-ChildItem (Join-Path $root 'Lib') -Recurse -Directory -Filter '__pycache__' -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue;" ^
  "$after = [Math]::Round(((Get-ChildItem $root -Recurse -File | Measure-Object Length -Sum).Sum / 1MB), 1);" ^
  "Write-Host ('   Размер ДО   : ' + $before + ' МБ') -ForegroundColor Yellow;" ^
  "Write-Host ('   Размер ПОСЛЕ: ' + $after + ' МБ (сэкономлено ' + [Math]::Round($before - $after, 1) + ' МБ)') -ForegroundColor Green;"

echo [4/4] Проверка импорта muscriptor, torch, soundfile, mido и pip...
"%DST_PY%\python.exe" -c "import muscriptor.main, huggingface_hub, soundfile, mido, pip; print('[OK] Все модули и pip работают исправно!')"
if errorlevel 1 (
    echo [ОШИБКА] Проверка импорта завершилась с ошибкой!
    pause
    exit /b 1
)

echo ========================================================================
echo   Готово! Минимальный дистрибутив сохранён в: "%DST_PY%"
echo ========================================================================
pause
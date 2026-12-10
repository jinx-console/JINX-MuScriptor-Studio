@echo off
chcp 65001 >nul
cd /d "%~dp0"
powershell -ExecutionPolicy Bypass -File "C:\MuScriptor_Console\tools\Hardware_Lookup_Tool.ps1"





exit 1



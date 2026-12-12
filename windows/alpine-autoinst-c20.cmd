@echo off
rem Lanzador Windows para 1 Solo análisis no instala nada se puede ejecutar incluso fuera de Alpine (delega en el .ps1 de esta carpeta)
setlocal
powershell -ExecutionPolicy Bypass -File "%~dp0alpine-autoinst-c20.ps1" %*
exit /b %ERRORLEVEL%

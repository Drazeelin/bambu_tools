@echo off
cd /d "%~dp0"
py "%~dp0<PROJECT_NAME>.py" %*
echo.
REM ERRORLEVEL 仅手动双击调试时可见；BambuStudio 后台同步执行时无控制台，详见 .log 文件
echo ERRORLEVEL=%ERRORLEVEL%

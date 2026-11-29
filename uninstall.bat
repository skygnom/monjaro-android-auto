@echo off
chcp 65001 >nul
setlocal EnableExtensions
cd /d "%~dp0"
set PKG=com.andrerinas.headunitrevived
set ADB=platform-tools\adb.exe
if not exist "%ADB%" ( echo Нет ADB - сначала запустите prepare.bat & pause & exit /b 1 )
echo Откат: удаление Open Headunit и возврат Wi-Fi ГУ к прежнему состоянию.
echo ГУ: #*32279 - 安装鉴权设置 - 2-й ползунок 设置USB为ADB - ВКЛ. Кабель - в правый порт.
%ADB% start-server >nul 2>&1
echo Жду подключения ГУ...
%ADB% wait-for-device
%ADB% uninstall %PKG%
set ORIG=true
if exist wifi_ipcp_original.txt set /p ORIG=<wifi_ipcp_original.txt
if "%ORIG%"=="" set ORIG=true
if /i "%ORIG%"=="false" goto finish
%ADB% root >nul 2>&1
%ADB% wait-for-device
%ADB% shell setprop persist.service.wifi.ipcp %ORIG%
%ADB% unroot >nul 2>&1
:finish
%ADB% kill-server >nul 2>&1
echo.
echo Готово. Инженерное меню: 2-й ползунок - ВЫКЛ, 1-й - ВКЛ ^(как с завода^), CarPlay не трогать.
echo Перезагрузите ГУ. Перед визитом к дилеру дополнительно: сброс ГУ до заводских настроек.
pause

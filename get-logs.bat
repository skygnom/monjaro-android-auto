@echo off
chcp 65001 >nul
setlocal EnableExtensions
cd /d "%~dp0"
set ADB=platform-tools\adb.exe
if not exist "%ADB%" ( echo Нет ADB - сначала запустите prepare.bat & pause & exit /b 1 )
if not exist logs mkdir logs
echo Сбор логов для разбора проблем с подключением.
echo ГУ: 2-й ползунок 设置USB为ADB - ВКЛ. Кабель - в правый порт.
%ADB% start-server >nul 2>&1
echo Жду подключения ГУ...
%ADB% wait-for-device
%ADB% pull /sdcard/Android/data/com.andrerinas.headunitrevived/files/Download logs\app_download >nul 2>&1
echo.
echo Сейчас на ГУ откройте Open Headunit, а на телефоне выключите и включите Bluetooth.
echo Запись идёт 90 секунд - просто подождите.
%ADB% logcat -c
%ADB% shell "timeout 90 logcat -v time" > logs\logcat.txt 2>&1
%ADB% shell dumpsys wifip2p > logs\wifip2p.txt 2>&1
%ADB% kill-server >nul 2>&1
echo.
echo Готово: папка logs. Перед тем как выкладывать логи в чат, учтите:
echo в них есть имена ваших Bluetooth-устройств и сетей.
echo Не забудьте выключить 2-й ползунок.
pause

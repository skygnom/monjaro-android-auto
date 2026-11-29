@echo off
chcp 65001 >nul
setlocal EnableExtensions
cd /d "%~dp0"

rem ==== Настройки пакета ====
set APK=open-headunit-4.0.0.apk
set APK_URL=https://github.com/andreknieriem/open-headunit/releases/download/v.4.0.0/com.andrerinas.headunitrevived_4.0.0.apk
set APK_SHA256=5E6AC16C528D06A26B6CE764CF56A6E26DC72B70D45A4DF1E64239C74E0DB908
set PT_URL=https://dl.google.com/android/repository/platform-tools-latest-windows.zip
set PKG=com.andrerinas.headunitrevived
set ADB=platform-tools\adb.exe

echo ============================================================
echo  Беспроводной Android Auto для Geely Monjaro (Open Headunit)
echo ============================================================
echo.

rem ---- 1. Подготовка: ADB и APK (нужен интернет, лучше сделать дома) ----
if not exist "%ADB%" (
  echo [подготовка] Скачиваю ADB ^(platform-tools^) с сайта Google...
  powershell -NoProfile -ExecutionPolicy Bypass -Command "[Net.ServicePointManager]::SecurityProtocol='Tls12'; $ProgressPreference='SilentlyContinue'; Invoke-WebRequest -Uri '%PT_URL%' -OutFile 'platform-tools.zip'; Expand-Archive -Force 'platform-tools.zip' '.'; Remove-Item 'platform-tools.zip'"
)
if not exist "%ADB%" (
  echo ОШИБКА: не удалось скачать ADB. Проверьте интернет и запустите ещё раз.
  pause & exit /b 1
)
if not exist "%APK%" (
  echo [подготовка] Скачиваю Open Headunit 4.0.0 с GitHub автора...
  powershell -NoProfile -ExecutionPolicy Bypass -Command "[Net.ServicePointManager]::SecurityProtocol='Tls12'; $ProgressPreference='SilentlyContinue'; Invoke-WebRequest -Uri '%APK_URL%' -OutFile '%APK%'"
)
powershell -NoProfile -ExecutionPolicy Bypass -Command "if ((Get-FileHash '%APK%' -Algorithm SHA256).Hash -ne '%APK_SHA256%') { Remove-Item '%APK%'; exit 1 }"
if errorlevel 1 (
  echo ОШИБКА: файл приложения не совпал с официальным ^(контрольная сумма^). Файл удалён.
  echo Проверьте интернет и запустите ещё раз.
  pause & exit /b 1
)
echo [подготовка] ADB и приложение на месте, контрольная сумма совпала.
echo.
if /i "%~1"=="prepare" (
  echo Подготовка закончена. В машине запустите install.bat ещё раз.
  pause & exit /b 0
)

rem ---- 2. Подключение к ГУ ----
echo ПЕРЕД ПОДКЛЮЧЕНИЕМ, на ГУ: номеронабиратель - #*32279 - пункт 安装鉴权设置:
echo    1-й ползунок 开启或关闭安装鉴权功能  - ВЫКЛ
echo    2-й ползунок 设置USB为ADB            - ВКЛ
echo    3-й ползунок CarPlay                 - НЕ ТРОГАТЬ
echo Кабель USB-A ^(ноутбук^) -^> USB-C ^(ГУ^), ПРАВЫЙ порт под консолью.
echo Если ГУ спросит «Разрешить отладку по USB?» - разрешите.
echo.
%ADB% start-server >nul 2>&1
echo Жду подключения ГУ... ^(если дольше минуты - проверьте 2-й ползунок и кабель^)
%ADB% wait-for-device
for /f "delims=" %%v in ('%ADB% shell getprop ro.product.model') do set MODEL=%%v
for /f "delims=" %%v in ('%ADB% shell getprop ro.build.display.id') do set FW=%%v
echo Найдено: модель ГУ [%MODEL%], прошивка [%FW%]
if /i not "%MODEL%"=="KX11" (
  echo ВНИМАНИЕ: это не ГУ Monjaro KX11. Пакет проверен только на KX11.
  set /p GO=Продолжить на свой риск? [y/N]: 
)
if /i not "%MODEL%"=="KX11" if /i not "%GO%"=="y" ( %ADB% kill-server >nul 2>&1 & exit /b 1 )

if not exist logs mkdir logs
set LOG=logs\install-log.txt
echo ===== %date% %time% ===== >> %LOG%
echo model=%MODEL% fw=%FW% >> %LOG%
%ADB% shell getprop ro.build.type >> %LOG% 2>&1
%ADB% shell getprop ro.build.version.release >> %LOG% 2>&1
%ADB% shell wm size >> %LOG% 2>&1
%ADB% shell wm density >> %LOG% 2>&1
%ADB% shell "ls /system/framework | grep -i ecarx" >> %LOG% 2>&1
%ADB% shell pm list libraries >> %LOG% 2>&1

rem ---- 3. Установка приложения ----
echo.
echo [1/3] Устанавливаю Open Headunit...
%ADB% install -r -g %APK% >> %LOG% 2>&1
if errorlevel 1 (
  echo ОШИБКА установки. Проверьте, что 1-й ползунок ВЫКЛЮЧЕН, и запустите install.bat ещё раз.
  echo --- install FAILED >> %LOG%
  %ADB% kill-server >nul 2>&1
  pause & exit /b 1
)
echo       готово.

echo [2/3] Разрешаю работу в фоне и поверх окон...
%ADB% shell dumpsys deviceidle whitelist +%PKG% >> %LOG% 2>&1
%ADB% shell appops set %PKG% SYSTEM_ALERT_WINDOW allow >> %LOG% 2>&1
echo       готово.

rem ---- 4. Wi-Fi модуль ГУ (на машинах ОД выключен с завода) ----
echo [3/3] Включаю Wi-Fi модуль ГУ...
set IPCP=
for /f "delims=" %%v in ('%ADB% shell getprop persist.service.wifi.ipcp') do set IPCP=%%v
if not exist wifi_ipcp_original.txt >wifi_ipcp_original.txt echo(%IPCP%
echo ipcp before=[%IPCP%] >> %LOG%
if /i "%IPCP%"=="false" (
  echo       Wi-Fi уже включён.
  goto done
)
%ADB% root >> %LOG% 2>&1
%ADB% wait-for-device
%ADB% shell setprop persist.service.wifi.ipcp false >> %LOG% 2>&1
set IPCP2=
for /f "delims=" %%v in ('%ADB% shell getprop persist.service.wifi.ipcp') do set IPCP2=%%v
echo ipcp after=[%IPCP2%] >> %LOG%
%ADB% unroot >nul 2>&1
if /i "%IPCP2%"=="false" (
  echo       готово.
) else (
  echo       НЕ удалось включить Wi-Fi. Без него будет работать только провод. Лог: %LOG%
)

:done
%ADB% kill-server >nul 2>&1
echo.
echo ============================================================
echo  УСТАНОВКА ЗАКОНЧЕНА. Теперь:
echo   1. Отсоедините кабель.
echo   2. Инженерное меню: 2-й ползунок ^(设置USB为ADB^) - ВЫКЛ.
echo      Пока он включён, CarPlay и флешки по USB не работают.
echo   3. Перезагрузите ГУ долгим нажатием кнопки питания у экрана.
echo   4. Дальше - раздел «Телефон» в инструкции.
echo ============================================================
pause

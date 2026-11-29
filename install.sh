#!/usr/bin/env bash
# Беспроводной Android Auto для Geely Monjaro (Open Headunit) — macOS / Linux.
# Запуск:  bash install.sh            (подготовка + установка)
#          bash install.sh prepare    (только скачать ADB и APK, дома)
#          bash install.sh uninstall  (откат)
set -u
cd "$(dirname "$0")"

APK=open-headunit-4.0.0.apk
APK_URL=https://github.com/andreknieriem/open-headunit/releases/download/v.4.0.0/com.andrerinas.headunitrevived_4.0.0.apk
APK_SHA256=5e6ac16c528d06a26b6ce764cf56a6e26dc72b70d45a4df1e64239c74e0db908
PKG=com.andrerinas.headunitrevived
case "$(uname -s)" in
  Darwin) PT_URL=https://dl.google.com/android/repository/platform-tools-latest-darwin.zip ;;
  *)      PT_URL=https://dl.google.com/android/repository/platform-tools-latest-linux.zip ;;
esac
ADB=./platform-tools/adb

sha256() { if command -v sha256sum >/dev/null; then sha256sum "$1" | cut -d' ' -f1; else shasum -a 256 "$1" | cut -d' ' -f1; fi; }
die() { echo "ОШИБКА: $*"; exit 1; }
sh_adb() { "$ADB" shell "$@" | tr -d '\r'; }

prepare() {
  if [ ! -x "$ADB" ]; then
    echo "[подготовка] Скачиваю ADB (platform-tools) с сайта Google..."
    curl -fsSL -o platform-tools.zip "$PT_URL" || die "не удалось скачать ADB"
    unzip -q -o platform-tools.zip && rm -f platform-tools.zip
  fi
  [ -x "$ADB" ] || die "ADB не найден после распаковки"
  if [ ! -f "$APK" ]; then
    echo "[подготовка] Скачиваю Open Headunit 4.0.0 с GitHub автора..."
    curl -fsSL -o "$APK" "$APK_URL" || die "не удалось скачать приложение"
  fi
  if [ "$(sha256 "$APK")" != "$APK_SHA256" ]; then
    rm -f "$APK"; die "файл приложения не совпал с официальным (контрольная сумма). Файл удалён, запустите ещё раз."
  fi
  echo "[подготовка] ADB и приложение на месте, контрольная сумма совпала."
}

wait_hu() {
  "$ADB" start-server >/dev/null 2>&1
  echo "Жду подключения ГУ... (если дольше минуты — проверьте 2-й ползунок и кабель)"
  "$ADB" wait-for-device
}

install() {
  cat <<'TXT'

ПЕРЕД ПОДКЛЮЧЕНИЕМ, на ГУ: номеронабиратель — #*32279 — пункт 安装鉴权设置:
   1-й ползунок 开启或关闭安装鉴权功能  — ВЫКЛ
   2-й ползунок 设置USB为ADB            — ВКЛ
   3-й ползунок CarPlay                 — НЕ ТРОГАТЬ
Кабель от компьютера — в ПРАВЫЙ порт USB-C под консолью.
Если ГУ спросит «Разрешить отладку по USB?» — разрешите.

TXT
  wait_hu
  MODEL=$(sh_adb getprop ro.product.model); FW=$(sh_adb getprop ro.build.display.id)
  echo "Найдено: модель ГУ [$MODEL], прошивка [$FW]"
  if [ "$MODEL" != "KX11" ]; then
    echo "ВНИМАНИЕ: это не ГУ Monjaro KX11. Пакет проверен только на KX11."
    read -r -p "Продолжить на свой риск? [y/N]: " GO; [ "$GO" = "y" ] || exit 1
  fi
  mkdir -p logs; LOG=logs/install-log.txt
  { echo "===== $(date) ====="; echo "model=$MODEL fw=$FW"
    sh_adb getprop ro.build.type; sh_adb getprop ro.build.version.release
    sh_adb wm size; sh_adb wm density
    sh_adb "ls /system/framework | grep -i ecarx"; sh_adb pm list libraries; } >> "$LOG" 2>&1

  echo "[1/3] Устанавливаю Open Headunit..."
  "$ADB" install -r -g "$APK" >> "$LOG" 2>&1 || die "установка не прошла. Проверьте, что 1-й ползунок ВЫКЛЮЧЕН, и запустите ещё раз."
  echo "[2/3] Разрешаю работу в фоне и поверх окон..."
  sh_adb dumpsys deviceidle whitelist +$PKG >> "$LOG" 2>&1
  sh_adb appops set $PKG SYSTEM_ALERT_WINDOW allow >> "$LOG" 2>&1

  echo "[3/3] Включаю Wi-Fi модуль ГУ..."
  IPCP=$(sh_adb getprop persist.service.wifi.ipcp)
  [ -f wifi_ipcp_original.txt ] || echo "$IPCP" > wifi_ipcp_original.txt
  echo "ipcp before=[$IPCP]" >> "$LOG"
  if [ "$IPCP" = "false" ]; then
    echo "      Wi-Fi уже включён."
  else
    "$ADB" root >> "$LOG" 2>&1; sleep 2; "$ADB" wait-for-device
    sh_adb setprop persist.service.wifi.ipcp false >> "$LOG" 2>&1
    IPCP2=$(sh_adb getprop persist.service.wifi.ipcp); echo "ipcp after=[$IPCP2]" >> "$LOG"
    "$ADB" unroot >/dev/null 2>&1
    if [ "$IPCP2" = "false" ]; then echo "      готово."; else echo "      НЕ удалось включить Wi-Fi. Лог: $LOG"; fi
  fi
  "$ADB" kill-server >/dev/null 2>&1
  cat <<'TXT'

============================================================
 УСТАНОВКА ЗАКОНЧЕНА. Теперь:
  1. Отсоедините кабель.
  2. Инженерное меню: 2-й ползунок (设置USB为ADB) — ВЫКЛ.
     Пока он включён, CarPlay и флешки по USB не работают.
  3. Перезагрузите ГУ долгим нажатием кнопки питания у экрана.
  4. Дальше — раздел «Телефон» в инструкции.
============================================================
TXT
}

uninstall() {
  [ -x "$ADB" ] || die "нет ADB — сначала: bash install.sh prepare"
  echo "Откат. ГУ: 2-й ползунок 设置USB为ADB — ВКЛ, кабель — в правый порт."
  wait_hu
  "$ADB" uninstall $PKG
  ORIG=true; [ -s wifi_ipcp_original.txt ] && ORIG=$(cat wifi_ipcp_original.txt)
  if [ "$ORIG" != "false" ]; then
    "$ADB" root >/dev/null 2>&1; sleep 2; "$ADB" wait-for-device
    sh_adb setprop persist.service.wifi.ipcp "$ORIG"; "$ADB" unroot >/dev/null 2>&1
  fi
  "$ADB" kill-server >/dev/null 2>&1
  echo "Готово. 2-й ползунок — ВЫКЛ, 1-й — ВКЛ (как с завода). Перезагрузите ГУ."
}

case "${1:-install}" in
  prepare)   prepare ;;
  uninstall) uninstall ;;
  *)         prepare; install ;;
esac

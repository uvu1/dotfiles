# Electron under Wine fails with EBADF on the systemd journal's socket.
# Never log the URI supplied by the browser.
exec </dev/null >/dev/null 2>&1
umask 077
export WINEPREFIX="$HOME/.local/share/spark-mail-wine"
export WINEDLLOVERRIDES='winemenubuilder.exe,mscoree,mshtml='
export WINEDEBUG=-all
mkdir -p "$WINEPREFIX"

# Do not wait for the running client when a second invocation returns from OAuth.
(
  flock 9
  if [[ ! -f "$WINEPREFIX/.spark-settings-v1" ]]; then
    if [[ ! -f "$WINEPREFIX/system.reg" ]]; then
      wineboot -i
      wineserver -w
    fi
    cp -L "$SPARK_JP_FONTS"/*.otf "$WINEPREFIX/drive_c/windows/Fonts/"
    wine reg add 'HKCU\Control Panel\Desktop' /v LogPixels /t REG_DWORD /d 144 /f
    wine reg add 'HKCU\Software\Wine\X11 Driver' /v Decorated /t REG_SZ /d N /f
    touch "$WINEPREFIX/.spark-settings-v1"
  fi
) 9>"$WINEPREFIX/.spark-setup.lock"

cd "$SPARK_APP"
exec wine "$SPARK_APP/Spark Desktop.exe" --disable-gpu --force-device-scale-factor=1.5 "$@"

#!/bin/sh
# Installs the open-source Epson ESC/P-R driver for the EPSON ET-2860 on macOS
# (native Apple Silicon, no Rosetta). Optionally creates a print queue.
#
#   ./install.sh                 # install the driver only
#   ./install.sh 192.168.1.50    # ...and add a queue "ET2860_OSS" for the printer at that IP
#   ./install.sh --ci            # non-interactive: fail instead of asking (used by CI)
#
# From a git checkout it builds from source (needs Xcode Command Line Tools).
# From a release archive it uses the prebuilt binaries in bin/.
set -eu

HERE="$(cd "$(dirname "$0")" && pwd)"
FILTER_DIR="/Library/Printers/escpr-oss/filter"
PPD_PATH="/Library/Printers/PPDs/Contents/Resources/EPSON-ET-2860-escpr-oss.ppd.gz"
QUEUE="ET2860_OSS"
CI_MODE=0
IP=""
for arg in "$@"; do
  case "$arg" in
    --ci) CI_MODE=1 ;;
    -h|--help) sed -n '2,10p' "$0"; exit 0 ;;
    *) IP="$arg" ;;
  esac
done

[ "$(uname -s)" = "Darwin" ] || { echo "This script is for macOS."; exit 1; }

if [ -x "$HERE/bin/epson-escpr" ] && [ -x "$HERE/bin/epson-escpr-wrapper" ]; then
  echo "==> Using prebuilt binaries"
  BIN="$HERE/bin"
  # Files downloaded with a browser are quarantined; cupsd must be able to run them.
  xattr -d com.apple.quarantine "$BIN/epson-escpr" "$BIN/epson-escpr-wrapper" 2>/dev/null || true
else
  if ! xcode-select -p >/dev/null 2>&1; then
    echo "Xcode Command Line Tools not found. Run:  xcode-select --install   and try again."
    exit 1
  fi
  echo "==> Building from source (arm64)"
  FILTER_DIR="$FILTER_DIR" sh "$HERE/build.sh"
  BIN="$HERE/build"
fi

echo "==> Installing (requires administrator password)"
TMP="$(mktemp -d /tmp/escpr-oss.XXXXXX)"
trap 'rm -rf "$TMP"' EXIT
sh "$HERE/make-ppd.sh" "$FILTER_DIR" "$TMP/driver.ppd.gz"
sudo mkdir -p "$FILTER_DIR" "$(dirname "$PPD_PATH")"
sudo install -o root -g wheel -m 755 "$BIN/epson-escpr" "$FILTER_DIR/epson-escpr"
sudo install -o root -g wheel -m 755 "$BIN/epson-escpr-wrapper" "$FILTER_DIR/epson-escpr-wrapper"
sudo install -o root -g wheel -m 644 "$TMP/driver.ppd.gz" "$PPD_PATH"
sudo xattr -d com.apple.quarantine "$FILTER_DIR/epson-escpr" "$FILTER_DIR/epson-escpr-wrapper" 2>/dev/null || true

echo "==> Smoke test: text -> PDF -> raster -> ESC/P-R (no printer needed)"
printf 'Test page from escpr (open source, arm64)\n' > "$TMP/test.txt"
if /usr/sbin/cupsfilter -p "$PPD_PATH" -m printer/foo "$TMP/test.txt" > "$TMP/out.prn" 2>"$TMP/log.txt" \
   && LC_ALL=C grep -a -q "@EJL" "$TMP/out.prn"; then
  echo "    OK: filter chain produces ESC/P-R data ($(wc -c < "$TMP/out.prn" | tr -d ' ') bytes)"
else
  echo "    WARNING: smoke test did not produce the expected output. Last lines of the log:"
  tail -20 "$TMP/log.txt" || true
  if [ "$CI_MODE" = 1 ] || [ ! -t 0 ]; then exit 1; fi
  printf "    Keep the driver installed anyway? [y/N] "; read -r ans
  case "$ans" in
    y|Y|j|J) ;;
    *) sh "$HERE/uninstall.sh"; exit 1 ;;
  esac
fi

if [ -n "$IP" ]; then
  echo "==> Adding print queue $QUEUE for $IP"
  sudo lpadmin -p "$QUEUE" -E -v "socket://$IP:9100" -P "$PPD_PATH" \
       -D "EPSON ET-2860 (open source)" -o printer-is-shared=false
  echo "    Test print:  lp -d $QUEUE /path/to/file.pdf   (or print from any app)"
else
  echo "==> Driver installed. Add the printer in System Settings > Printers & Scanners:"
  echo "    IP tab > Address = printer IP, Protocol = HP Jetdirect - Socket,"
  echo "    Use = Select Software > \"EPSON ET-2860 Series, ESC/P-R open source (Apple Silicon)\""
fi
echo "Done."

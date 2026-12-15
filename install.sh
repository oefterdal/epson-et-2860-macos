#!/bin/sh
# Builds and installs the open-source Epson ESC/P-R driver for EPSON ET-2860 on macOS
# (native Apple Silicon, no Rosetta). Optionally creates a print queue.
#
#   ./install.sh                 # build + install driver only
#   ./install.sh 192.168.1.50    # ...and add a queue "ET2860_OSS" for the printer at that IP
#
set -eu

HERE="$(cd "$(dirname "$0")" && pwd)"
PREFIX="/Library/Printers/escpr-oss"
FILTER_DIR="$PREFIX/filter"
PPD_DIR="/Library/Printers/PPDs/Contents/Resources"
PPD_NAME="EPSON-ET-2860-escpr-oss.ppd"
QUEUE="ET2860_OSS"
IP="${1:-}"

[ "$(uname -s)" = "Darwin" ] || { echo "This script is for macOS."; exit 1; }

if ! xcode-select -p >/dev/null 2>&1; then
  echo "Xcode Command Line Tools not found. Run:  xcode-select --install   and try again."
  exit 1
fi

echo "==> Building (arm64)"
FILTER_DIR="$FILTER_DIR" sh "$HERE/build.sh"

echo "==> Smoke-testing the filter chain (no printer needed)"
TMP="$(mktemp -d /tmp/escpr-oss.XXXXXX)"
# The wrapper calls the filter by a path baked in at build time, so build a throwaway copy for /tmp.
FILTER_DIR="$TMP/filt" sh "$HERE/build.sh" >/dev/null
mkdir -p "$TMP/filt" && cp "$HERE/build/epson-escpr" "$HERE/build/epson-escpr-wrapper" "$TMP/filt/"
sed -e "s#^\*cupsFilter: .*#*cupsFilter: \"application/vnd.cups-raster 0 $TMP/filt/epson-escpr-wrapper\"#" \
    "$HERE/source/Epson-ET-2860_Series-epson-escpr-en.ppd" > "$TMP/test.ppd"
printf 'Test page from escpr (open source, arm64)\n' > "$TMP/test.txt"
if /usr/sbin/cupsfilter -p "$TMP/test.ppd" -m printer/foo "$TMP/test.txt" > "$TMP/out.prn" 2>"$TMP/log.txt" \
   && LC_ALL=C grep -a -q "@EJL" "$TMP/out.prn"; then
  echo "    OK: filter chain produces ESC/P-R data ($(wc -c < "$TMP/out.prn" | tr -d ' ') bytes)"
else
  echo "    WARNING: smoke test did not produce the expected output. Last lines of the log:"; tail -20 "$TMP/log.txt" || true
  printf "    Continue installing anyway? [y/N] "; read -r ans
  case "$ans" in j|J|y|Y) ;; *) rm -rf "$TMP"; exit 1;; esac
fi
# Rebuild with the real install path baked in.
FILTER_DIR="$FILTER_DIR" sh "$HERE/build.sh" >/dev/null

echo "==> Installing (requires administrator password)"
sudo mkdir -p "$FILTER_DIR"
sudo install -o root -g wheel -m 755 "$HERE/build/epson-escpr" "$FILTER_DIR/epson-escpr"
sudo install -o root -g wheel -m 755 "$HERE/build/epson-escpr-wrapper" "$FILTER_DIR/epson-escpr-wrapper"

sed -e "s#^\*cupsFilter: .*#*cupsFilter: \"application/vnd.cups-raster 0 $FILTER_DIR/epson-escpr-wrapper\"#" \
    -e 's#^\*NickName: .*#*NickName: "EPSON ET-2860 Series, ESC/P-R open source (Apple Silicon)"#' \
    "$HERE/source/Epson-ET-2860_Series-epson-escpr-en.ppd" > "$TMP/$PPD_NAME"
gzip -9 -f "$TMP/$PPD_NAME"
sudo install -o root -g wheel -m 644 "$TMP/$PPD_NAME.gz" "$PPD_DIR/$PPD_NAME.gz"
rm -rf "$TMP"

if [ -n "$IP" ]; then
  echo "==> Adding print queue $QUEUE for $IP"
  sudo lpadmin -p "$QUEUE" -E -v "socket://$IP:9100" -P "$PPD_DIR/$PPD_NAME.gz" \
       -D "EPSON ET-2860 (open source)" -o printer-is-shared=false
  echo "    Test print:  lp -d $QUEUE /path/to/file.pdf   (or print from any app)"
else
  echo "==> Driver installed. Add the printer in System Settings > Printers & Scanners:"
  echo "    IP tab > Address = printer IP, Protocol = HP Jetdirect - Socket,"
  echo "    Use = Select Software > \"EPSON ET-2860 Series, ESC/P-R open source (Apple Silicon)\""
fi
echo "Done."

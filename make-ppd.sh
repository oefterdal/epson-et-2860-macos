#!/bin/sh
# Writes the macOS PPD for the ET-2860: points cupsFilter at the installed wrapper
# (absolute path) and gives the driver its own name so it is easy to find in System Settings.
#   make-ppd.sh <filter-dir> <output.ppd.gz>
set -eu
HERE="$(cd "$(dirname "$0")" && pwd)"
FILTER_DIR="$1"
OUT="$2"
SRC_PPD="$HERE/source/Epson-ET-2860_Series-epson-escpr-en.ppd"
[ -f "$SRC_PPD" ] || SRC_PPD="$HERE/Epson-ET-2860_Series-epson-escpr-en.ppd"   # release layout

sed -e "s#^\*cupsFilter: .*#*cupsFilter: \"application/vnd.cups-raster 0 $FILTER_DIR/epson-escpr-wrapper\"#" \
    -e 's#^\*NickName: .*#*NickName: "EPSON ET-2860 Series, ESC/P-R open source (Apple Silicon)"#' \
    "$SRC_PPD" | gzip -9 > "$OUT"

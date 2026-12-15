#!/bin/sh
# Builds Epson's open-source ESC/P-R CUPS filter (escpr 1.8.10) natively.
# macOS: needs only Xcode Command Line Tools (xcode-select --install).
# Output: build/epson-escpr and build/epson-escpr-wrapper
set -eu

HERE="$(cd "$(dirname "$0")" && pwd)"
cd "$HERE"            # relative paths below: safe even if the folder name has spaces
SRC="source"
OUT="build"
FILTER_DIR="${FILTER_DIR:-/Library/Printers/escpr-oss/filter}"

CC="${CC:-cc}"
case "$(uname -s)" in
  Darwin)
    ARCHFLAGS="${ARCHFLAGS:--arch arm64}"
    # macOS ships libcups/libcupsimage; the PPD/raster APIs are deprecated but still present.
    # Epson's code selects its POSIX paths with "#if defined(unix) || defined(__unix)",
    # which Apple clang does not define (it defines __APPLE__/__MACH__ instead).
    EXTRA="-D__unix=1 -Wno-deprecated-declarations -mmacosx-version-min=12.0"
    ;;
  *)
    ARCHFLAGS=""
    EXTRA=""
    ;;
esac

rm -rf "$OUT"; mkdir -p "$OUT/obj"

cat > "$OUT/config.h" <<'EOF'
#define HAVE_CTYPE_H 1
#define HAVE_SIGACTION 1
#define PACKAGE_STRING "Epson Inkjet Printer Driver (ESC/P-R) 1.8.10 (open source, macOS build)"
EOF

# -fcommon: lib and filter both define 'jobFnc' (old GCC default behaviour).
BASE="-O2 -fcommon -DHAVE_CONFIG_H -I$OUT $ARCHFLAGS $EXTRA -w"
LIBDEFS="-DGCOMSW_PRT_USE_USB -DGCOMSW_PRT_USE_LPR -DGCOMSW_PRT_USE_RAW -DGCOMSW_EL_CDLABEL -DGCOMSW_EF_MAINTE -DEPS_FILTER -DGCOMSW_ASYNCJOB_SUPPORT -DGCOMSW_RAWFILE_SUPPORT"

echo "==> libescpr"
for f in epson-cbt epson-escpr-api epson-escpr-dbg epson-escpr-mem epson-escpr-pm \
         epson-escpr-services epson-layout epson-net-lpr epson-net-raw epson-net-snmp \
         epson-protocol epson-usb; do
  $CC $BASE $LIBDEFS -c "$SRC/lib/$f.c" -o "$OUT/obj/lib-$f.o"
done

echo "==> epson-escpr"
FOBJ=""
for f in filter debug str err mem custompage linux_cmn xfifo; do
  $CC $BASE -I"$SRC/lib" -c "$SRC/src/$f.c" -o "$OUT/obj/f-$f.o"
  FOBJ="$FOBJ $OUT/obj/f-$f.o"
done
$CC $ARCHFLAGS -o "$OUT/epson-escpr" $FOBJ "$OUT"/obj/lib-*.o -lcups -lcupsimage -lpthread -lm

echo "==> epson-escpr-wrapper"
$CC $BASE -DCUPS_FILTER_NAME='"epson-escpr"' -DCUPS_FILTER_PATH="\"$FILTER_DIR\"" \
    -c "$SRC/src/wrapper.c" -o "$OUT/obj/w-wrapper.o"
$CC $BASE -c "$SRC/src/custompage.c" -o "$OUT/obj/w-custompage.o"
$CC $ARCHFLAGS -o "$OUT/epson-escpr-wrapper" "$OUT/obj/w-wrapper.o" "$OUT/obj/w-custompage.o" -lcups -lcupsimage -lm

file "$OUT/epson-escpr" "$OUT/epson-escpr-wrapper" 2>/dev/null || true
echo "Build OK -> $OUT"

#!/bin/sh
# End-to-end self-test of the installed driver through the real CUPS scheduler (cupsd),
# without a printer: prints a small text file to a temporary queue whose device is a
# local TCP listener, then checks that what arrives is an ESC/P-R job.
#
# (Apple's `cupsfilter` tool ignores the PPD's *cupsFilter line and takes the PostScript
#  route, so it cannot be used to test this driver.)
#
#   selftest.sh [ppd-path]       exits 0 on success
set -u

PPD_PATH="${1:-/Library/Printers/PPDs/Contents/Resources/EPSON-ET-2860-escpr-oss.ppd.gz}"
Q="escpr_oss_selftest"
PORT=$(( 20000 + $$ % 20000 ))
TMP="$(mktemp -d /tmp/escpr-selftest.XXXXXX)"
NCPID=""

# shellcheck disable=SC2329  # invoked via trap
cleanup() {
  sudo lpadmin -x "$Q" 2>/dev/null
  [ -n "$NCPID" ] && kill "$NCPID" 2>/dev/null
  rm -rf "$TMP"
}
trap cleanup EXIT

printf 'Self-test page from escpr (open source, arm64)\n' > "$TMP/test.txt"
nc -l 127.0.0.1 "$PORT" > "$TMP/out.prn" &
NCPID=$!
sleep 1

sudo lpadmin -p "$Q" -E -v "socket://127.0.0.1:$PORT" -P "$PPD_PATH" -o printer-is-shared=false 2>/dev/null \
  || { echo "    could not create the test queue"; exit 1; }
lp -d "$Q" -t selftest "$TMP/test.txt" >/dev/null || { echo "    could not submit the test job"; exit 1; }

i=0
while [ "$i" -lt 60 ]; do
  if [ -z "$(lpstat -o "$Q" 2>/dev/null)" ] && [ -s "$TMP/out.prn" ]; then break; fi
  sleep 1; i=$((i + 1))
done
sleep 1

if LC_ALL=C grep -a -q "@EJL" "$TMP/out.prn" && LC_ALL=C grep -a -q "REMOTE1" "$TMP/out.prn"; then
  echo "    OK: cupsd -> epson-escpr-wrapper -> ESC/P-R job ($(wc -c < "$TMP/out.prn" | tr -d ' ') bytes)"
  exit 0
fi

echo "    FAILED: no ESC/P-R data received ($(wc -c < "$TMP/out.prn" | tr -d ' ') bytes). Recent CUPS log:"
sudo tail -30 /private/var/log/cups/error_log 2>/dev/null | grep -i "job\|filter\|escpr\|error" || true
exit 1

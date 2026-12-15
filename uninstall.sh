#!/bin/sh
# Removes the open-source ESC/P-R driver and the ET2860_OSS queue installed by install.sh.
set -u
if lpstat -p ET2860_OSS >/dev/null 2>&1; then sudo lpadmin -x ET2860_OSS; fi
sudo rm -f /Library/Printers/PPDs/Contents/Resources/EPSON-ET-2860-escpr-oss.ppd.gz
sudo rm -rf /Library/Printers/escpr-oss
echo "Removed."

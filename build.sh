#!/bin/sh
set -e
cd "$(dirname "$0")"
v=$(sed -n 's/^version=//p' module.prop)
o=dist/Force_MTP_$v.zip
chmod 755 forcemtp.sh service.sh customize.sh uninstall.sh action.sh report.sh META-INF/com/google/android/update-binary
mkdir -p dist;rm -f "$o"
zip -r -X "$o" META-INF module.prop customize.sh service.sh forcemtp.sh uninstall.sh action.sh report.sh standalone >/dev/null
echo "$o"

#!/bin/bash
# Work-around until the installer expands %ACAD_INSTALL_PATH%: the "ACAD
# Private" MSI (acadprivate.msi) puts its PF/Root files into
# C:\Program Files\ instead of the AutoCAD folder; without AcJab.dll there
# AutoCAD reports "The License manager is not functioning". Copies them
# (never overwrites, never deletes the originals).
set -euo pipefail
source "$(dirname "$(readlink -f "$0")")/common-env.sh"
PF="$INV_PREFIX/drive_c/Program Files"
AC="$PF/Autodesk/AutoCAD 2027"
[ -d "$AC" ] || { echo "no AutoCAD 2027 in $INV_PREFIX" >&2; exit 1; }
[ -f "$PF/AcJab.dll" ] || [ -f "$AC/AcJab.dll" ] || { echo "AcJab.dll not found - ACAD Private not installed?" >&2; exit 1; }
[ -f "$PF/AcJab.dll" ] && cp -n "$PF/AcJab.dll" "$AC/"
[ -f "$PF/AdMigrator.xml" ] && cp -n "$PF/AdMigrator.xml" "$AC/"
[ -f "$PF/Support/AcCommandWeight.xml" ] && mkdir -p "$AC/Support" && cp -n "$PF/Support/AcCommandWeight.xml" "$AC/Support/"
[ -d "$PF/MsiKeyFile" ] && mkdir -p "$AC/MsiKeyFile" && cp -rn "$PF/MsiKeyFile/." "$AC/MsiKeyFile/"
ls "$AC" | grep -iE '^(AcJab.dll|AdMigrator.xml)$'
echo "done"

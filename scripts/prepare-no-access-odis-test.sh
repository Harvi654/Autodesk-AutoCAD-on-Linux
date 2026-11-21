#!/usr/bin/env bash
# Stage an AutoCAD licensing comparison on a copy of a stopped test prefix.
set -euo pipefail
umask 077

if [[ $# != 1 ]]; then
    echo 'Usage: prepare-no-access-odis-test.sh SCM_TEST_DIRECTORY' >&2
    exit 2
fi

source_work=$(realpath -e -- "$1")
prefix="$source_work/candidate-prefix"
runtime=$(realpath -e -- "$source_work/wine")
odis='drive_c/Program Files/Autodesk/AdODIS'
grep -Fxq 'wineserver_variant=services_session_report' "$source_work/COMBINED-BUILDINFO"
test -f "$prefix/drive_c/Program Files/Autodesk/AutoCAD 2027/acad.exe"
test "$(realpath -e -- "$prefix")" = "$prefix"
test "$(realpath -e -- "$prefix/$odis")" = "$prefix/$odis"
test -d "$prefix/$odis/V1/Setup"
test -x "$runtime/bin/wineserver"

if ! WINEPREFIX="$prefix" timeout 10s "$runtime/bin/wineserver" -w; then
    echo 'Close AutoCAD and let its test launcher finish before copying the prefix.' >&2
    exit 1
fi

work=$(mktemp -d "$(dirname -- "$source_work")/.acad-no-access-odis.XXXXXXXX")
cp -aT --reflink=auto -- "$prefix" "$work/candidate-prefix"
test "$(realpath -e -- "$work/candidate-prefix/dosdevices/c:")" = "$work/candidate-prefix/drive_c"
mv -T -- "$work/candidate-prefix/$odis" "$work/AdODIS.held"
ln -s -- "$runtime" "$work/wine"
{
    cat "$source_work/COMBINED-BUILDINFO"
    printf 'odis_program_directory=held\n'
} > "$work/COMBINED-BUILDINFO"
printf '%s\n' "$work"

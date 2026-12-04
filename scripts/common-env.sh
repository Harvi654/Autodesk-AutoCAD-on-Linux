# Shared settings for the AutoCAD scripts (sourced, not run).
# Override any of these with an `export` before running a script.
#   ACAD_PREFIX    Wine prefix (default ~/.wine-autocad2027)
#   INVENTOR_DIR   checkout of Autodesk-Inventor-for-Linux (installer, common.sh)
#   ACAD_WINE_BIN  folder with the `wine` to use (default: a winum test build
#                  under ~/winum-ldap if present, else the project's winum)
#   ACAD_LOGDIR    where the launcher writes its logs
export INV_PREFIX="${ACAD_PREFIX:-$HOME/.wine-autocad2027}"
export INV_YEAR=2027
# The Inventor project's product profile (scripts/profiles/autocad.json): which
# Direct3D, d3dcompiler_47 and other shared setup steps this product gets.
export INV_PRODUCT=autocad
INVENTOR_DIR="${INVENTOR_DIR:-$HOME/inventor-on-linux}"
if [ -z "${ACAD_WINE_BIN:-}" ]; then
    w=$(find "$HOME/winum-ldap" -path '*/bin/wine' -type f 2>/dev/null | head -1)
    if [ -n "$w" ]; then
        ACAD_WINE_BIN=$(dirname "$w")
    else
        ACAD_WINE_BIN=$(dirname "$(find "$HOME/.local/share/inventor-on-linux" -path '*/bin/wine' -type f 2>/dev/null | head -1)")
    fi
fi
export PATH="$ACAD_WINE_BIN:$PATH"
export INV_WINE=system
ACAD_LOGDIR="${ACAD_LOGDIR:-$HOME/.cache/autocad-for-linux/logs}"
mkdir -p "$ACAD_LOGDIR"
[ -f "$INVENTOR_DIR/scripts/lib/common.sh" ] || { echo "Autodesk-Inventor-for-Linux not found in $INVENTOR_DIR (set INVENTOR_DIR)" >&2; exit 1; }

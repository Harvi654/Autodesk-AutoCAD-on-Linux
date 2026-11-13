#!/bin/bash
# Start AutoCAD 2027 like the Inventor project's launch-inventor.sh starts
# Inventor: Identity Manager (wait until its SSO server is ready), the
# licensing service as a process, then acad.exe from its folder.
# Arguments are passed to acad.exe. Logs: $ACAD_LOGDIR (see common-env.sh).
source "$(dirname "$(readlink -f "$0")")/common-env.sh"
cd "$INVENTOR_DIR"
source scripts/lib/common.sh
detect_prefix_versions
export WINEDLLOVERRIDES="${WINEDLLOVERRIDES:+$WINEDLLOVERRIDES;}msquic="
TS=$(date +%Y%m%d-%H%M%S)
IDLOG="$P_USER/AppData/Local/Autodesk/Identity Services/Log/IdServices.log"
wine_stop
rm -rf -- "$IDSDK_IPC_ROOT"; mkdir -p "$IDSDK_IPC_ROOT/01000000"
sandbox_fs; fix_font_registry
echo "$WINEPREFIX" > "${XDG_RUNTIME_DIR:-/tmp}/inventor-on-linux.prefix"
trap 'wineserver -k 2>/dev/null; rm -f "${XDG_RUNTIME_DIR:-/tmp}/inventor-on-linux.prefix"' EXIT
OFF=$(stat -c %s "$IDLOG" 2>/dev/null || echo 0)
wine 'C:\Program Files\Autodesk\AdskIdentityManager\Current\AdskIdentityManager.exe' > "$ACAD_LOGDIR/idmgr-$TS.log" 2>&1 &
for i in $(seq 1 45); do
    sleep 1
    tail -c +$((OFF+1)) "$IDLOG" 2>/dev/null | grep -q "SSO Server is ready" && { ok "Identity Manager ready after ${i}s"; break; }
done
wine "C:\\Program Files (x86)\\Common Files\\Autodesk Shared\\AdskLicensing\\$LIC_VER\\AdskLicensingService\\AdskLicensingService.exe" > "$ACAD_LOGDIR/licensing-$TS.log" 2>&1 &
sleep 5; pgrep -ail adsk
cd "$P_C/Program Files/Autodesk/AutoCAD 2027"
echo "AutoCAD log: $ACAD_LOGDIR/acad-$TS.log"
wine acad.exe "$@" > "$ACAD_LOGDIR/acad-$TS.log" 2>&1

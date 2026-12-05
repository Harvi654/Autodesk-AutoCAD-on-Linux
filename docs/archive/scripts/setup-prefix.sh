#!/bin/bash
# Prefix setup after install-from-image.py: the parts of the Inventor
# project's finish-install.sh that are not Inventor-specific.
set -uo pipefail
source "$(dirname "$(readlink -f "$0")")/common-env.sh"
cd "$INVENTOR_DIR"
source scripts/lib/common.sh
source scripts/lib/configure.sh
: > "$LOGDIR/setup-wine.log"
wine_stop
wine_q reg delete 'HKLM\System\CurrentControlSet\Control' /v ServicesPipeTimeout /f || true
step "Current links"; cfg_current_link "$P_LIC_BASE" Current; cfg_current_link "$P_IDMGR_BASE" Current
detect_prefix_versions; info "Licensing $LIC_VER"
step "Windows 10, X11"; cfg_wine_mode
# Direct3D as the product profile says (Wine's own, d3dcompiler_47
# native,builtin); needs an Inventor checkout with the profiles (PR #79).
declare -F cfg_graphics >/dev/null || die "the Inventor checkout in $INVENTOR_DIR is too old (no cfg_graphics) - git -C $INVENTOR_DIR pull"
step "Direct3D ($INV_PRODUCT profile)"; cfg_graphics
step "Licensing service: manual start"
wine_reg_add 'HKLM\SYSTEM\CurrentControlSet\Services\AdskLicensingService' /v Start /t REG_DWORD /d 3
step "adskidmgr:// handler in the registry"
IDMGR_EXE='C:\Program Files\Autodesk\AdskIdentityManager\Current\AdskIdentityManager.exe'
wine_reg_add 'HKCR\adskidmgr' /ve /t REG_SZ /d "URL:Autodesk Identity Manager Protocol"
wine_reg_add 'HKCR\adskidmgr' /v "URL Protocol" /t REG_SZ /d ""
wine_reg_add 'HKCR\adskidmgr\shell\open\command' /ve /t REG_SZ /d "\"$IDMGR_EXE\" \"%1\""
step "SSO plugin for the Licensing Agent"; cfg_sso_plugin
step "WebView2 for Wine"; webview2_reg
step "Fonts"; bash scripts/linux-fonts.sh || warn "fonts not set up"
step "Isolation"; wine_stop; rm -f "$WINEPREFIX/dosdevices/m:"; cfg_isolation; wine_stop
ok "done"

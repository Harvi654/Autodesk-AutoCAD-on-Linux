#!/usr/bin/env bash
# Update the licensing package in a copy of the matched Identity Manager trial.
set -euo pipefail
umask 077

die() {
    printf '%s\n' "$*" >&2
    exit 1
}

resume=0
retry_installer=0
select_for_test=0
if [[ ${1:-} == --resume || ${1:-} == --retry-installer || ${1:-} == --select-for-test ]]; then
    [[ $1 != --retry-installer ]] || retry_installer=1
    [[ $1 != --select-for-test ]] || select_for_test=1
    resume=1
    shift
fi
(( $# == 1 + resume )) ||
    die 'Usage: prepare-licensing-version-test.sh SOURCE_TEST_DIRECTORY, or [--resume|--retry-installer|--select-for-test] SOURCE_TEST_DIRECTORY LICENSING_TEST_COPY'
source_work=$(realpath -e -- "$1")
source_prefix="$source_work/candidate-prefix"
runtime=$(realpath -e -- "$source_work/wine")
test "$(realpath -e -- "$source_prefix")" = "$source_prefix"
test -f "$source_prefix/drive_c/Program Files/Autodesk/AutoCAD 2027/acad.exe"
for flag in dialog_origin_trace=1 odis_program_directory=held identity_version=1.19.2.0; do
    grep -Fxq "$flag" "$source_work/COMBINED-BUILDINFO"
done
[[ -x "$runtime/bin/wine" && -x "$runtime/bin/wineserver" ]]

version=17.0.0.16519
archive_name="AdskLicensingInstaller-win-$version.zip"
archive_sha=d36f69e99cd3dee32ce9dccff07e46721998cf227332526433811e8b09ba3cb4
vm_service_sha=b33c58713d48897abdc9ad4957576131294ffffc0466d5d071c035aaa779c720
vm_identity_sha=6b84da687ae553c6180e3912aab82aa2b1685579e402f2308a96ee1b0ef877ad
identity='drive_c/Program Files/Autodesk/AdskIdentityManager/Current/AdskIdentityManager.exe'
licensing='drive_c/Program Files (x86)/Common Files/Autodesk Shared/AdskLicensing'
odis='drive_c/Program Files/Autodesk/AdODIS'
test "$(realpath -e -- "$source_prefix/$licensing/Current")" = "$source_prefix/$licensing/16.0.3.14414" ||
    die 'The source copy does not select the expected licensing package 16.0.3.14414.'
printf '%s  %s\n' "$vm_identity_sha" "$source_prefix/$identity" | sha256sum -c --status - ||
    die 'The source copy does not contain the matched Identity Manager executable.'
test ! -e "$source_prefix/$odis"
if (( resume )); then
    work=$(realpath -e -- "$2") || die 'The licensing test copy could not be found.'
    [[ ${work%/*} == "${source_work%/*}" && ${work##*/} == .acad-licensing-17.0.0.* ]] ||
        die 'Resume requires a licensing test copy beside the source.'
    test -f "$work/install-licensing.log" || die 'The installer launch log is missing from the copy.'
    test "$(realpath -e -- "$work/wine")" = "$runtime" || die 'The test copy uses a different Wine runtime.'
else
    if ! WINEPREFIX="$source_prefix" timeout 10s "$runtime/bin/wineserver" -w; then
        die 'Close the source AutoCAD run before copying the prefix.'
    fi
    work=$(mktemp -d "$(dirname -- "$source_work")/.acad-licensing-17.0.0.XXXXXXXX")
fi

printf 'Test directory: %s\n' "$work"
archive="$work/$archive_name"
if (( ! resume )); then
    curl -fLsS --retry 2 --max-time 180 \
        "https://damassets.autodesk.net/content/dam/autodesk/www/files/$archive_name" -o "$archive"
fi
printf '%s  %s\n' "$archive_sha" "$archive" | sha256sum -c -

export WINEPREFIX="$work/candidate-prefix" WINELOADER="$runtime/bin/wine" WINESERVER="$runtime/bin/wineserver"
export WINEDEBUG=-all,err+all
if (( ! resume )); then
    cp -aT --reflink=auto -- "$source_prefix" "$WINEPREFIX"
    ln -s -- "$runtime" "$work/wine"
fi
test "$(realpath -e -- "$WINEPREFIX")" = "$WINEPREFIX" || die 'The candidate prefix resolves outside the test copy.'
test "$(realpath -e -- "$WINEPREFIX/dosdevices/c:")" = "$WINEPREFIX/drive_c" ||
    die 'The test C: drive does not resolve inside the candidate prefix.'
if (( ! resume || retry_installer )); then
    if (( ! resume )); then
        test "$(realpath -e -- "$WINEPREFIX/$licensing/Current")" = "$WINEPREFIX/$licensing/16.0.3.14414"
    else
        timeout 10s "$WINESERVER" -k || true
        timeout 10s "$WINESERVER" -w || die 'Wine did not stop in the licensing test copy.'
    fi
    test "$(realpath -e -- "$WINEPREFIX/$licensing")" = "$WINEPREFIX/$licensing"
    [[ $(realpath -e -- "$WINEPREFIX/$identity") == "$WINEPREFIX/"* ]]
    stage=$(mktemp -d "$WINEPREFIX/drive_c/winum-licensing.XXXXXXXX")
    unzip -p "$archive" AdskLicensing-installer.exe > "$stage/AdskLicensing-installer.exe"
    test -s "$stage/AdskLicensing-installer.exe"
    installer_log="$work/install-licensing.log"
    launch=("$WINELOADER" "C:\\${stage##*/}\\AdskLicensing-installer.exe")
    if (( retry_installer )); then
        installer_log=$(mktemp "$work/install-licensing-retry.XXXXXXXX.log")
        launch=(timeout -k 10s 240s "${launch[@]}" --mode unattended --unattendedmodeui none)
        printf 'Retrying the verified installer in unattended mode. This can take up to four minutes.\n'
    else
        printf 'Complete the Autodesk Licensing Service installation in its window.\n'
    fi
    install_rc=0
    (
        cd "$stage" &&
        "${launch[@]}"
    ) > "$installer_log" 2>&1 || install_rc=$?
    printf 'licensing_installer_exit=%s\n' "$install_rc"
    if (( install_rc != 0 )); then
        shopt -s nullglob
        logs=("$installer_log" "$WINEPREFIX"/drive_c/users/*/AppData/Local/Temp/AdskLicensing-install.log)
        { grep -ahoE 'LIC-INST-ERROR-[0-9]+|error code 1053' "${logs[@]}" || true; } | sort -u
        die "The Autodesk installer did not complete. Installer output: $installer_log"
    fi
fi

base="$WINEPREFIX/$licensing"
service="$base/$version/AdskLicensingService/AdskLicensingService.exe"
test "$(realpath -e -- "$service")" = "$service" || die "Licensing service $version is missing from the copy."
printf '%s  %s\n' "$vm_service_sha" "$service" | sha256sum -c - || die 'The installed service does not match the VM.'
[[ $(realpath -e -- "$WINEPREFIX/$identity") == "$WINEPREFIX/"* ]] || die 'The Identity Manager path changed.'
printf '%s  %s\n' "$vm_identity_sha" "$WINEPREFIX/$identity" | sha256sum -c - || die 'Identity Manager changed during installation.'
test ! -e "$WINEPREFIX/$odis" || die 'AdODIS appeared during installation.'

timeout 30s "$WINELOADER" reg query 'HKLM\SYSTEM\CurrentControlSet\Services\AdskLicensingService' /v ImagePath \
    > "$work/scm-image-path.txt" 2>&1 || die 'Could not read the SCM-registered service path.'
selection=$(python3 - "$work/scm-image-path.txt" "$version" <<'PY'
from pathlib import Path
import re
import sys

text = Path(sys.argv[1]).read_text(errors="replace")
match = re.search(r"^\s*ImagePath[ \t]+REG_(?:EXPAND_)?SZ[ \t]+(.*)$", text, re.I | re.M)
if not match:
    sys.exit("ImagePath is missing from the SCM entry.")
image = re.match(r'^"?(.+?\.exe)"?(?:\s|$)', match[1], re.I)
base = r"C:\Program Files (x86)\Common Files\Autodesk Shared\AdskLicensing"
suffix = r"\AdskLicensingService\AdskLicensingService.exe"
expected = {f"{base}\\{version}{suffix}".casefold(): version for version in ("Current", sys.argv[2])}
if not image:
    sys.exit("The SCM service executable path could not be parsed.")
path = image[1].casefold().removeprefix("\\??\\")
path = path.replace("%programfiles(x86)%", r"c:\program files (x86)").replace("%systemdrive%", "c:")
if path not in expected:
    sys.exit("SCM still selects a different executable. See scm-image-path.txt locally.")
print(expected[path])
PY
)

selection_mode=installer
selection_backup="$work/licensing-selection.previous"
if (( select_for_test )) && [[ ! -d "$selection_backup" ]]; then
    timeout 10s "$WINESERVER" -k || true
    timeout 10s "$WINESERVER" -w || die 'Wine did not stop in the licensing test copy.'
    mkdir -- "$selection_backup"
    for name in Current 'Current?' CurrentSDK 'CurrentSDK?' version.ini; do
        if [[ -e "$base/$name" || -L "$base/$name" ]]; then
            mv -T -- "$base/$name" "$selection_backup/$name"
        fi
    done
    printf '[General]\r\nversion=%s\r\n' "$version" > "$base/version.ini"
    ln -s -- "$version" "$base/Current"
    if [[ -d "$base/$version/AdskLicensingSDK" ]]; then
        ln -s -- "$version/AdskLicensingSDK" "$base/CurrentSDK"
    fi
fi
if [[ -d "$selection_backup" ]]; then
    selection_mode=manual_test
    test "$(realpath -e -- "$base/Current")" = "$base/$version" || die 'The test selection is incomplete.'
    tr -d '\r' < "$base/version.ini" | grep -Fx "version=$version" >/dev/null || die 'The test version metadata is incomplete.'
fi

if [[ $(realpath -e -- "$base/Current" 2>/dev/null) != "$base/$version" ]]; then
    if (( resume )) && [[ $selection == Current ]]; then
        if [[ ! -r "$base/version.ini" ]] ||
            ! tr -d '\r' < "$base/version.ini" | grep -Fx "version=$version" >/dev/null; then
            die 'The installer has not selected the new package in Current or version.ini yet.'
        fi
    fi
    if [[ -e "$base/Current" || -L "$base/Current" ]]; then
        [[ ! -e "$work/licensing-current.previous" && ! -L "$work/licensing-current.previous" ]] ||
            die 'The previous licensing Current path already has a backup.'
        mv -T -- "$base/Current" "$work/licensing-current.previous"
    fi
    ln -s -- "$version" "$base/Current"
fi
test "$(realpath -e -- "$base/Current/AdskLicensingService/AdskLicensingService.exe")" = "$service"

{
    cat "$source_work/COMBINED-BUILDINFO"
    printf 'licensing_package_version=%s\nlicensing_exe_sha256=%s\n' "$version" "$vm_service_sha"
    printf 'licensing_package_selection=%s\n' "$selection_mode"
} > "$work/COMBINED-BUILDINFO"
printf 'licensing_package_selection=%s\n' "$selection_mode"
printf 'licensing_matches_windows=1 identity_matches_windows=1 scm_selects_matched_licensing=1\n'

#!/usr/bin/env bash
# Prepare an Identity Manager version comparison on an existing test prefix.
set -euo pipefail
umask 077

die() {
    printf '%s\n' "$*" >&2
    exit 1
}

resume=0
if [[ ${1:-} == --resume ]]; then
    resume=1
    shift
fi
if (( $# < 1 || $# > 2 || (resume && $# != 2) )); then
    die 'Usage: prepare-identity-version-test.sh DIALOG_TEST_DIRECTORY [INSTALLER_EXE], or --resume DIALOG_TEST_DIRECTORY TEST_COPY'
fi
source_work=$(realpath -e -- "$1")
source_prefix="$source_work/candidate-prefix"
runtime=$(realpath -e -- "$source_work/wine")
test "$(realpath -e -- "$source_prefix")" = "$source_prefix"
test -f "$source_prefix/drive_c/Program Files/Autodesk/AutoCAD 2027/acad.exe"
grep -Fxq 'dialog_origin_trace=1' "$source_work/COMBINED-BUILDINFO"
grep -Fxq 'odis_program_directory=held' "$source_work/COMBINED-BUILDINFO"
[[ -x "$runtime/bin/wine" && -x "$runtime/bin/wineserver" ]]

version=1.19.2.0
identity='drive_c/Program Files/Autodesk/AdskIdentityManager'
licensing='drive_c/Program Files (x86)/Common Files/Autodesk Shared/AdskLicensing/Current'
odis='drive_c/Program Files/Autodesk/AdODIS'
installer_sha=1c5f354b8f96042da0cac94f5a68b89fa1e94b82311ba86540447eb60486fcea
vm_identity_sha=6b84da687ae553c6180e3912aab82aa2b1685579e402f2308a96ee1b0ef877ad
test -f "$source_prefix/$licensing/AdskLicensingService/AdskLicensingService.exe"
test "$(realpath -e -- "$source_prefix/$identity/Current")" = "$source_prefix/$identity/1.16.5.1" ||
    die 'The source prefix does not select Identity Manager 1.16.5.1.'
test ! -e "$source_prefix/$odis"
if (( resume )); then
    work=$(realpath -e -- "$2")
    [[ ${work%/*} == "${source_work%/*}" && ${work##*/} == .acad-identity-1.19.2.* ]] ||
        die 'Resume requires an Identity Manager test copy beside the source.'
    test -f "$work/install-identity.log"
    test "$(realpath -e -- "$work/wine")" = "$runtime"
else
    if ! WINEPREFIX="$source_prefix" timeout 10s "$runtime/bin/wineserver" -w; then
        die 'Close the source AutoCAD run before copying the prefix.'
    fi
    work=$(mktemp -d "$(dirname -- "$source_work")/.acad-identity-1.19.2.XXXXXXXX")
fi

printf 'Test directory: %s\n' "$work"
export WINEPREFIX="$work/candidate-prefix"
staged="$WINEPREFIX/drive_c/AdskIdentityManager-Installer.exe"
if (( resume )); then
    test "$(realpath -e -- "$WINEPREFIX")" = "$WINEPREFIX"
    printf '%s  %s\n' "$installer_sha" "$staged" | sha256sum -c -
else
    installer="$work/AdskIdentityManager-Installer.exe"
    if [[ $# == 2 ]]; then
        installer=$(realpath -e -- "$2")
    else
        curl -fLsS --retry 2 --max-time 180 \
            "https://up1.autodesk.com/Windows/$version/AdskIdentityManager-Installer.exe" -o "$installer"
    fi
    printf '%s  %s\n' "$installer_sha" "$installer" | sha256sum -c -
    cp -aT --reflink=auto -- "$source_prefix" "$WINEPREFIX"
    ln -s -- "$runtime" "$work/wine"
fi
test "$(realpath -e -- "$WINEPREFIX/dosdevices/c:")" = "$WINEPREFIX/drive_c"
[[ $(realpath -e -- "$WINEPREFIX/$licensing") == "$WINEPREFIX/"* ]]
if (( ! resume )); then
    [[ $(realpath -e -- "$WINEPREFIX/$identity/Current") == "$WINEPREFIX/"* ]]
    export WINELOADER="$runtime/bin/wine" WINESERVER="$runtime/bin/wineserver"
    export WINEDEBUG=-all,err+all
    [[ ! -e "$staged" && ! -L "$staged" ]] || die 'The installer filename is already in use on the test C: drive.'
    cp -- "$installer" "$staged"
    cmp -- "$installer" "$staged"
    printf 'Starting the verified installer from the test C: drive. Complete the installation in its window.\n'
    (
        cd "$WINEPREFIX/drive_c" &&
        "$WINELOADER" 'C:\AdskIdentityManager-Installer.exe'
    ) > "$work/install-identity.log" 2>&1 ||
        die "Identity Manager installer failed. See $work/install-identity.log"
fi

base="$WINEPREFIX/$identity"
test "$(realpath -e -- "$base")" = "$base"
updated="$base/$version/AdskIdentityManager.exe"
test -f "$updated" || die "Identity Manager $version did not appear in the test prefix."
test "$(realpath -e -- "$updated")" = "$updated" || die 'The installed executable resolves outside its expected path.'
actual_sha=$(sha256sum < "$updated")
actual_sha=${actual_sha%% *}
printf 'identity_version_folder=%s\nidentity_sha256=%s\n' "$version" "$actual_sha"
test "$actual_sha" = "$vm_identity_sha" || die 'Identity Manager does not match the Windows reference hash.'

test ! -e "$WINEPREFIX/$odis" || die 'AdODIS appeared during installation.'
[[ $(realpath -e -- "$WINEPREFIX/$licensing") == "$WINEPREFIX/"* ]]
if ! diff -qr -- "$source_prefix/$licensing/" "$WINEPREFIX/$licensing/" > "$work/licensing-files.diff"; then
    die 'Licensing package files differ after installation. Inspect licensing-files.diff locally.'
fi
if [[ $(realpath -e -- "$base/Current/AdskIdentityManager.exe" 2>/dev/null) != "$updated" ]]; then
    if [[ -e "$base/Current" || -L "$base/Current" ]]; then
        [[ ! -e "$work/identity-current.previous" && ! -L "$work/identity-current.previous" ]] ||
            die 'The previous Current path already has a backup.'
        mv -T -- "$base/Current" "$work/identity-current.previous"
    fi
    ln -s -- "$version" "$base/Current"
fi
cmp -- "$updated" "$base/Current/AdskIdentityManager.exe"
{
    cat "$source_work/COMBINED-BUILDINFO"
    printf 'identity_version=%s\nidentity_sha256=%s\n' "$version" "$actual_sha"
} > "$work/COMBINED-BUILDINFO"
printf 'identity_matches_windows=1 licensing_files_match_source=1\n'

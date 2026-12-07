# AutoCAD 2027 - status (experimental)

**2026-11-25 — Fresh install from the Create Installer image; Wine's
own Direct3D stays the default.** AutoCAD 2027.1.1 was downloaded with
`Create_Installer_ACD_2027_1_1_English_WIN64.exe` under winum (no sign-in,
360 files, 5.1 GB) and installed into a new prefix with the Inventor
project's `install-from-image.py --app acad.en-US`: 33 steps, exit 0, no
retry of the licensing step (service updated to 17.1.0.16893). Then
`setup-prefix.sh`, `fix-acadprivate.sh`, `d3dcompiler_47=native,builtin`.
Runtime: winum `test-run/next-release-1` (Build Wine run 45485575952, the
winum-11.22-3 candidates). Sign-in, open, `SAVE`, `SAVEAS` work. The old
`~/.wine-autocad2027` (2026-11-17) showed "Unable to load profile file" on
both this runtime and clean winum 11.22-2, so that was the prefix, not Wine.
The sign-in callback needed a temporary `.desktop` handler pointing at the
test runtime (wire protocol 980 vs 979): the known "callback picks the
wrong Wine" item.

Graphics, on an AMD RX 9060 XT (DXVK 2.7.1 and vkd3d-proton
3.0.1-winum-1 added with the Inventor project's `install_dxvk` /
`install_vkd3d`, pinned and SHA-256 checked, to compare):

| Setup | 3D orbit (Shift + middle button) | ViewCube, dynamic input dimensions |
|---|---|---|
| Wine's own Direct3D (no DXVK, no vkd3d-proton) | works | shown |
| vkd3d-proton, GRAPHICSCONFIG "Virtual Device: DirectX 12" | AutoCAD freezes, then `FATAL ERROR: Unhandled 80000100h Exception` (offers `Drawing1_recover.dwg`) | - |
| the same on clean winum 11.22-2 | the same crash, so not caused by the 11.22-3 candidates | - |
| DXVK, `d3d12` disabled (DirectX 11) | no crash, but nothing to orbit with | not drawn |

The AutoCAD log shows no vkd3d-proton or Wine error around the crash. The
`cer_dialog.exe` message after it is expected: CER is skipped by the
installer. **AutoCAD keeps Wine's own Direct3D** (no DXVK, no
vkd3d-proton in its prefix); Inventor keeps both. The installer plan's
"DXVK and vkd3d-proton as a common step" becomes a per-product setting.
Open: why AutoCAD's overlays are missing with DXVK and why orbit crashes
with vkd3d-proton - compare with Windows on DirectX 11 and 12 first.
Investigation: [graphics-dxvk-vkd3d.md](graphics-dxvk-vkd3d.md) (from 2026-12-07).
2026-12-07: the DirectX 12 orbit crash is two Wine gaps (`concrt140`
stub, `D3DGetBlobPart` without `D3D_BLOB_ROOT_SIGNATURE`); with both
DLLs native, orbit works with vkd3d-proton. The DirectX 11 result above
came from disabling `d3d12`. Details and next steps in that page.

**2026-11-22 — The windowless-timer candidate passes the AutoCAD restart
test.** The maintainer remained signed in after restarting AutoCAD and
reported no Connection Lost dialog over the two test intervals. The
combined runtime also passed `OPEN`, `SAVE`, `SAVEAS` and opening an
existing DWG. The Wine candidate remains on its test branch.
[Timer finding and validation](autocad-experiment-2026-11.md#2026-11-22-cross-thread-timer-cancellation)

**2026-11-21 — The licensing connection alert persists.** AutoCAD
reported Connection Lost about two minutes and twenty seconds into the
test with Access and ODIS held aside. In a later run the registered
service stayed running, and AutoCAD successfully read from and wrote to
the tracked local service socket after the alert appeared.
[Client relay results](autocad-experiment-2026-11.md#2026-11-21-client-winsock-relay)

**2026-11-21: desktop `SAVEAS` passes on the x64 UCRT candidate.** On
the full winum 11.22-1 test series with the MSXML3 profile fix and .NET
10.0.15, the paired baseline returned 16 from `__CxxQueryExceptionSize`
and failed fast. The candidate returned 32, completed the save, and
exited normally. Shell32 autocomplete v2 separately passed typing and
cancellation in the file dialog. The combined desktop Open, Save As,
Save, and reopen test is ready. See the
[current experiment record](autocad-experiment-2026-11.md#2026-11-21-save-as-and-the-file-dialog).

**2026-11-17: installs and starts with the Inventor project's installer
v0.4.0 and winum-11.22-1 on the desktop PC** - ACAD Private lands in the
right folder now, so `fix-acadprivate.sh` is not needed for a new install.
Open: `SAVEAS` crashes (fail fast in .NET's `D3DCompiler_47_cor3.dll`, also
without the file dialog), the Save As dialog freezes while typing, ODIS and
Access get installed, the sign-in callback picks the wrong Wine. Details:
[autocad-experiment-2026-11.md](autocad-experiment-2026-11.md), section
"2026-11-17".

**2026-11-13: licensed and running under Wine.** The licensing error below
was caused by the "ACAD Private" package (`acadprivate.msi`) landing in
`C:\Program Files\` instead of the AutoCAD folder (the installer does not
expand `%ACAD_INSTALL_PATH%`); with `AcJab.dll`, `AdMigrator.xml`,
`Support\AcCommandWeight.xml` and `MsiKeyFile\` copied into
`C:\Program Files\Autodesk\AutoCAD 2027\`, AutoCAD starts, signs in and
draws. Open then: saving / opening a DWG crashed (R6025); on 2026-11-14 that
turned out to be the file dialog freezing (see the experiment notes).
How to reproduce and everything found:
[autocad-experiment-2026-11.md](autocad-experiment-2026-11.md) (sections
from "2026-11-13 evening" on). The older notes below are kept as written.


**2026-11-12/13:** a new round with winum-11.20-2 on a second machine (MacBook
2012, Intel HD 4000), AutoCAD 2027 and 2026: the same licensing error. Found
and fixed on the way: Wine's wldap32 releasing WinSock references
(winum candidate `wldap32-winsock-cleanup`); ruled out: the service
manager, registry, files, network, FlexNet, `upi2.dll`, the licence type.
Full notes: [autocad-experiment-2026-11.md](autocad-experiment-2026-11.md).

Tested 2026-10-21 on Arch / KDE Wayland, RX 580, Wine 11.20 (this project's build).

## Works
- Install from the downloaded image: `INV_PRODUCT=autocad bash scripts/install.sh`
  into its own prefix (`~/.wine-autocad2027`), 31 steps.
- Start: window, ribbon, Drawing1.dwg, DirectX 12 through vkd3d-proton.

## Fixed along the way
- **Status bar / ".NET Assertion Failed: AcSbGridDisplay"** – Wine's urlmon
  returned an invalid zone for `res:///…` icon URLs, WPF refused the images.
  Fixed in Wine (`patches/urlmon-res-zone-local-machine.patch`,
  `patches/urlmon-maptozone-null-terminate.patch`, wine-11.20-5).
- **`D3DCOMPILER_47.dll` not found** – override `d3dcompiler_47=native,builtin`;
  since 2026-12-04 `setup-prefix.sh` sets it (with Wine's own Direct3D) from
  the Inventor project's AutoCAD profile (`scripts/profiles/autocad.json`).
- **ADP Desktop SDK empty** – the installer ran the package's preInstall
  action after unpacking it, which deleted the files. Actions now run in order.
- ODIS installer, Autodesk Access and CER are skipped like for Inventor.

## Open: "License Error – The License manager is not functioning"
AutoCAD shows its UI, then exits with this error. What is known:
- The licensing service runs and AutoCAD 2027 (`001S1`) is registered in it.
- AutoCAD's licensing SDK (`AdskLicensingSDK_10.dll`) never connects to the
  service – the service log has no `SDK(...)` / `Features in service` lines.
  Inventor 2027 uses the same SDK and service version and does connect.
- Not the cause: Identity Manager version (1.16.5.1 vs 1.17.0.4), ADP SDK,
  missing COM classes from AdWindows.dll, Wine stubs (no fixme in that window).

Next ideas: compare the environment AutoCAD's SDK sees with Inventor 2027's
(registry under `HKLM\SOFTWARE\Autodesk\…`, process command line, the
order the launcher starts Identity Manager / licensing).

# AutoCAD 2027 - status (experimental)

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
- **`D3DCOMPILER_47.dll` not found** – override `d3dcompiler_47=native,builtin`.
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

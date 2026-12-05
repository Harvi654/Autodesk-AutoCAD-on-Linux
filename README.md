<div align="center">

# Autodesk AutoCAD on Linux

<img src="docs/brand/logo.png" width="200" alt="AutoCAD on Linux logo: a red letter A - Autodesk AutoCAD on Linux with Wine, unofficial community project">

<br>




![Status](https://img.shields.io/badge/status-experimental-E6A23C)
![AutoCAD](https://img.shields.io/badge/AutoCAD-2027-8B0000)
![Platform](https://img.shields.io/badge/platform-Linux-informational)
[![Built on winum](https://img.shields.io/badge/built_on-winum_(Wine)-8A2BE2)](https://github.com/Harvi654/winum)
![Graphics](https://img.shields.io/badge/3D-Wine_Direct3D-76B900)
[![Installer](https://img.shields.io/badge/installer-shared_with_Inventor_on_Linux-2BB673)](https://github.com/Harvi654/Autodesk-Inventor-for-Linux)

</div>

<div align="justify">

Experimental: **Autodesk AutoCAD 2027** under Wine
([winum](https://github.com/Harvi654/winum)), installed from your own
Autodesk download into its own Wine prefix. Not affiliated with or endorsed
by Autodesk. No Autodesk files are part of this repository.

</div>

## Status (2026-12-05)

**Beta, installed by the shared core:** since
[Autodesk-Inventor-for-Linux](https://github.com/Harvi654/Autodesk-Inventor-for-Linux)
v0.5.0 its installer installs AutoCAD 2027 from Autodesk's Create
Installer into its own prefix (`~/.wine-autocad2027`), sets the prefix up
and adds **Autodesk AutoCAD 2027** to the app menu. The installer,
launcher and prefix setup live there; this repository holds AutoCAD's
status, findings and research tools.

| | |
|---|---|
| Install from the Create Installer (`Create_Installer_ACD_2027_1_1_English_WIN64.exe`, 2027.1.1 update included) | works (core v0.5.0) |
| Prefix setup (migration `0015-base-setup-common`, Wine's own Direct3D) | works |
| Sign-in and licensing | works |
| Start page (WebView2), drawing, orbit | works |
| Save, open, the sample drawings | works |
| Comparison with Autodesk's installer on Windows | not done yet |
| AutoCAD's own file types (`.dwg` default), Setup window, uninstall | not yet (`.dwg` is offered under "Open with") |
| Exit code at close | 96, not yet compared with Windows |

Tested by the maintainer (AMD RX 9060 XT, KDE Plasma 6 on Wayland,
winum-11.23-1). Reports are welcome - installation and launcher problems in
the core's issues, how AutoCAD behaves under Wine here.

## Install

As the core's README says in
[AutoCAD 2027 (beta)](https://github.com/Harvi654/Autodesk-Inventor-for-Linux#autocad-2027-beta):
download AutoCAD's Create Installer from Products and Services (arrow next
to Install, Download), then

```bash
cd ~/inventor-on-linux
```
```bash
bash scripts/install.sh ~/Downloads/Create_Installer_ACD_2027_1_1_English_WIN64.exe
```

and start **Autodesk AutoCAD 2027** from the app menu (or
`bash scripts/launch.sh --product autocad --year 2027`).

The older way - `install-from-image.py --app acad.en-US`, then this
repository's `setup-prefix.sh` and `fix-acadprivate.sh` - is in
`docs/archive/`: the core does both now (`fix-acadprivate.sh` is not
needed since the installer expands `%ACAD_INSTALL_PATH%`).

Details of the work so far:
[docs/autocad-2027-status.md](docs/autocad-2027-status.md) and
[docs/autocad-experiment-2026-11.md](docs/autocad-experiment-2026-11.md).

## Revit

Revit 2027 continues in its own repository,
[Autodesk-Revit-for-Linux](https://github.com/Harvi654/Autodesk-Revit-for-Linux);
the first notes are kept in `docs/archive/`.

## Where things are

- `scripts/` - a launcher for experiments with a winum test build
  (`launch-autocad.sh`, `common-env.sh`) and preparations for version
  tests; installing and the everyday launcher are the core's. The former
  prefix setup and the `acadprivate` work-around are in
  `docs/archive/scripts/`.

- `docs/` - findings, in the order they were made.
- [`tools/`](tools/README.md) - diagnostic scripts migrated from Winum and
  the source commits for the manual Actions builds.
- `docs/autocad-tools/` - scripts that compare a Process Monitor capture of
  a Windows start (`.PML`) and Windows registry exports with a Wine prefix
  (they print names and masked paths, never registry data that may hold
  serial numbers). Need `pip install procmon-parser` in a venv.
- The installer, launcher and prefix setup are the core's,
  [Autodesk-Inventor-for-Linux](https://github.com/Harvi654/Autodesk-Inventor-for-Linux)
  (AutoCAD's profile `scripts/profiles/autocad.json`); its `autocad`
  branch holds the history of this work up to commit `778bdce`
  (2026-11-13).

## Installer fixes

- `%ACAD_INSTALL_PATH%` is expanded from the image's `setup.xml` and passed
  as `INSTALLDIR` (done in the core; `AcJab.dll` lands in `AutoCAD 2027\`,
  checked 2026-12-05).
- `AcNGEN.exe`'s `%ACAD_INSTALL_PATH%` argument (.NET native images, speed
  only): to check whether the same expansion reaches it.

Autodesk Access offers product updates and ODIS runs Autodesk's installer.
See the [install planner candidate and comparison for older test prefixes](docs/autocad-experiment-2026-11.md#2026-11-21-access-and-odis-in-the-test-prefix).

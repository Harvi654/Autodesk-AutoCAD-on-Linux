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

## Status (2026-11-22)

| | |
|---|---|
| Install from the downloaded image | works (Inventor project's installer, `--app acad.en-US`) |
| Licensing, sign-in | restored sign-in passed an AutoCAD restart with the windowless-timer candidate |
| Start, new drawing, drawing | works (tested on Intel HD 4000 with wined3d - slow) |
| Desktop `SAVEAS` with `FILEDIA=0` | passes on the x64 UCRT candidate in a controlled comparison |
| Filename editing with `FILEDIA=1` | passes with Shell32 autocomplete v2 in the typing and Cancel test |
| Combined `OPEN` / `SAVEAS` / `SAVE` | passed, including opening an existing DWG |

Details and the steps to reproduce:
[docs/autocad-2027-status.md](docs/autocad-2027-status.md) and
[docs/autocad-experiment-2026-11.md](docs/autocad-experiment-2026-11.md).

## Quick start (state 2026-11-13)

Needs a checkout of
[Autodesk-Inventor-for-Linux](https://github.com/Harvi654/Autodesk-Inventor-for-Linux)
(default `~/inventor-on-linux`, or `export INVENTOR_DIR=...`) and winum.

```bash
cd ~/inventor-on-linux
python3 scripts/install-from-image.py ~/Downloads/AutoCAD/image --prefix ~/.wine-autocad2027 --app acad.en-US
cd ~/Autodesk-AutoCAD-for-Linux
scripts/setup-prefix.sh
scripts/fix-acadprivate.sh
scripts/launch-autocad.sh
```

Step 11 of the install (licensing service) ends with exit 84 after about
400 s; run the same install command again and it continues. Other prefix,
Wine or log folder: see the variables at the top of
`scripts/common-env.sh`.

## Revit

Revit 2027 continues in its own repository,
[Autodesk-Revit-for-Linux](https://github.com/Harvi654/Autodesk-Revit-for-Linux);
the first notes are kept in `docs/archive/`.

## Where things are

- `scripts/` - prefix setup, the `acadprivate` work-around and the
  launcher (they use the Inventor project's `scripts/lib/common.sh`).

- `docs/` - findings, in the order they were made.
- [`tools/`](tools/README.md) - diagnostic scripts migrated from Winum and
  the source commits for the manual Actions builds.
- `docs/autocad-tools/` - scripts that compare a Process Monitor capture of
  a Windows start (`.PML`) and Windows registry exports with a Wine prefix
  (they print names and masked paths, never registry data that may hold
  serial numbers). Need `pip install procmon-parser` in a venv.
- The installer (`scripts/install-from-image.py`) and launcher are, for now,
  those of [Autodesk-Inventor-for-Linux](https://github.com/Harvi654/Autodesk-Inventor-for-Linux);
  its `autocad` branch holds the history of this work up to commit
  `778bdce` (2026-11-13).

## Known installer fixes still to do

- Expand `%ACAD_INSTALL_PATH%` and pass it as `INSTALLDIR` for the "ACAD
  Private" package (the actual licensing fix).
- `AcNGEN.exe`'s `%ACAD_INSTALL_PATH%` argument is not expanded either.

Autodesk Access offers product updates and ODIS runs Autodesk's installer.
See the [install planner candidate and comparison for older test prefixes](docs/autocad-experiment-2026-11.md#2026-11-21-access-and-odis-in-the-test-prefix).

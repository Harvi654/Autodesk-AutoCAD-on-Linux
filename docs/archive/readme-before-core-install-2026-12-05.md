# README sections retired on 2026-12-05

Status and quick start from before AutoCAD was installed through the core (Autodesk-Inventor-for-Linux v0.5.0, AutoCAD beta). The scripts they used are in `docs/archive/scripts/`.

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


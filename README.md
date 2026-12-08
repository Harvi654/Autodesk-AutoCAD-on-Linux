<div align="center">

# Autodesk AutoCAD on Linux

<img src="docs/brand/logo.png" width="200" alt="AutoCAD on Linux logo: a red letter A - Autodesk AutoCAD on Linux with Wine, unofficial community project">

<br>




![Status](https://img.shields.io/badge/status-beta-E6A23C)
![AutoCAD](https://img.shields.io/badge/AutoCAD-2027-8B0000)
![Platform](https://img.shields.io/badge/platform-Linux-informational)
[![Built on winum](https://img.shields.io/badge/built_on-winum_(Wine)-8A2BE2)](https://github.com/Harvi654/winum)
![Graphics](https://img.shields.io/badge/3D-Wine_Direct3D-76B900)
[![Installer](https://img.shields.io/badge/installer-shared_with_Inventor_on_Linux-2BB673)](https://github.com/Harvi654/Autodesk-Inventor-for-Linux)
[![License](https://img.shields.io/badge/license-MIT-blue)](#license)

</div>

<div align="justify">

**Autodesk AutoCAD 2027 on Linux**, under Wine
([winum](https://github.com/Harvi654/winum)), installed from your own
Autodesk download into a Wine prefix of its own. Not affiliated with or
endorsed by Autodesk. No Autodesk files are part of this repository.

</div>

> **Beta - a first version to try.** AutoCAD installs, signs in, draws,
> orbits, saves and opens drawings on the maintainer's machine, but it has
> been tested by one person on one machine so far, and the work goes on.
> Please try it and **tell us how it went** - what works for you, what does
> not, and whether you like it: [open an issue](../../issues) (one
> sentence is enough). Keep your important drawings backed up.

<p align="center">
  <img src="docs/images/autocad-start.png" width="49%" alt="AutoCAD 2027 under Wine on KDE Plasma: the Start tab with three recent sample drawings">
  <img src="docs/images/autocad-assembly-sample.png" width="49%" alt="AutoCAD 2027 under Wine on KDE Plasma: Autodesk's Assembly Sample drawing open in 2D wireframe, with the ViewCube">
</p>
<p align="center"><sub>AutoCAD 2027.1.1 on Linux (KDE Plasma): the Start tab, and the Assembly Sample drawing.</sub></p>

## How it works, in short

1. You download AutoCAD from your Autodesk account the way Autodesk offers
   it for installing on another computer: one small file, Autodesk's own
   **Create Installer**.
2. The installer of the
   [Autodesk-Inventor-for-Linux](https://github.com/Harvi654/Autodesk-Inventor-for-Linux)
   project - one installer for Inventor, AutoCAD and later other Autodesk
   programs - runs that file under Wine: it downloads AutoCAD and builds
   the same install image Autodesk's tool builds on Windows (with the
   newest update in it). Then it runs Autodesk's own installers from that
   image into a Wine prefix only for AutoCAD (`~/.wine-autocad2027`), sets
   the prefix up for Wine and adds **Autodesk AutoCAD 2027** to your app
   menu.
3. You sign in with your Autodesk account in your web browser, as on
   Windows - AutoCAD's licensing is Autodesk's own, nothing is changed in
   it.

Wine is [winum](https://github.com/Harvi654/winum): Wine with fixes for
engineering software, downloaded by the installer into
`~/.local/share/inventor-on-linux`, so your system's Wine is not touched.

## Installation

**You need:** Arch Linux, Ubuntu 26.04 / Debian 13 or Fedora 44 (glibc
2.38 or newer - Debian 12, MX Linux 23 and Ubuntu 22.04 are too old), a GPU
with Vulkan drivers, an Autodesk account with an AutoCAD 2027 license,
internet while installing and signing in, and room on the disk: the
download tool needs about twice the image's size while it runs (use
`--media-dir` for another disk, below).

### 1. Download AutoCAD from Autodesk

Signed in at [manage.autodesk.com](https://manage.autodesk.com):

1. **Products and Services** → the **AutoCAD** tile.
2. Choose the version **2027**, **Win 64** and your **language**.
3. Click the **arrow** next to **Install** and pick **Download** (not
   "Install", not "Custom Install").
4. Your browser saves **one small file** into your Downloads folder. Leave
   it there and keep its name:

```
~/Downloads/
└── Create_Installer_ACD_2027_1_1_English_WIN64.exe    AutoCAD 2027 (_1_1 = with the 2027.1.1 update)
```

### 2. Get the installer

```bash
git clone https://github.com/Harvi654/Autodesk-Inventor-for-Linux.git ~/inventor-on-linux
```
```bash
cd ~/inventor-on-linux
```
```bash
git checkout v0.5.0
```

(If you have it already, for Inventor: `bash ~/inventor-on-linux/scripts/update-project.sh`
brings it to the newest release.)

### 3. Install

```bash
bash scripts/install.sh ~/Downloads/Create_Installer_ACD_2027_1_1_English_WIN64.exe
```

With little room in your home folder, put the download on another disk:

```bash
bash scripts/install.sh --media-dir /path/with/room ~/Downloads/Create_Installer_ACD_2027_1_1_English_WIN64.exe
```

The installer sees from the file that it is AutoCAD and says that AutoCAD
is in beta. Before anything is installed it asks you to agree to
Autodesk's terms (type `yes` and press Enter), as Autodesk's own installer
does. Then it goes through eight phases - your system, system packages
(it asks for your password once), Wine, the download (Autodesk's download
tool, 10-30 minutes), Autodesk's installers (15-40 minutes), the update,
the prefix setup, the app menu entry. Run it as your normal user.

**If it stops:** fix what it reports and run the **same command again** -
finished steps are skipped and a stopped download goes on. The log is in
`~/inventor-on-linux/logs/install-*.log`.

### 4. Start

Start **Autodesk AutoCAD 2027** from your app menu, or:

```bash
bash ~/inventor-on-linux/scripts/launch.sh --product autocad --year 2027
```

The first start opens your browser for the Autodesk sign-in. Your drawings
are best kept in `~/Inventor` (drive `D:` in AutoCAD): the prefix sees only
that folder of your home, by design.

### Updating and removing

- **This project:** `bash ~/inventor-on-linux/scripts/update-project.sh`.
- **A newer AutoCAD update** (e.g. 2027.2): download AutoCAD again the same
  way - the new file carries the update - and run step 3 with it.
- **Remove AutoCAD** (the graphical Setup and `uninstall.sh` know only
  Inventor so far):

  ```bash
  export INV_PRODUCT=autocad
  ```
  ```bash
  export INV_YEAR=2027
  ```
  ```bash
  bash ~/inventor-on-linux/scripts/install-desktop-integration.sh --uninstall
  ```

  then delete (or move away) `~/.wine-autocad2027`.

## Feedback

This is a beta and it is meant to get better with your reports. Please
[open an issue](../../issues) and say:

- your distribution, desktop and graphics card;
- what you did and what happened (a screenshot helps);
- for an installation problem, the last lines of the log:
  `tail -40 ~/inventor-on-linux/logs/install-*.log`.

And if it simply works for you - say that too, it helps just as much.

Want to do more - test on your hardware, compare with Windows, improve
the documentation or work on fixes? See [CONTRIBUTING.md](CONTRIBUTING.md):
help is very welcome, and it describes how the project works and how AI
is used in it.

## Status (2026-12-06)

| | |
|---|---|
| Install from the Create Installer (2027.1.1 update included) | works |
| Prefix setup (Wine's own Direct3D, WebView2, fonts, isolation) | works |
| Sign-in and licensing | works |
| Start page, drawing, orbit | works |
| Save, open, the sample drawings | works |
| Comparison with Autodesk's installer on Windows | not done yet |
| AutoCAD's own file types (`.dwg` as default), Setup window, uninstall | not yet (`.dwg` is offered under "Open with") |
| Exit code when AutoCAD is closed | 96, not yet compared with Windows |

Tested by the maintainer, with winum-11.23-1 and installer v0.5.0:

- AMD RX 9060 XT, Arch Linux, KDE Plasma 6 on Wayland, English AutoCAD
  (2026-12-05): everything above.
- Ubuntu 26.04 (GNOME) in a virtual machine without 3D acceleration
  (llvmpipe, 7 GB memory), **Czech** AutoCAD (2026-12-06): the whole
  installation including the 2027.1.1 update and the Czech language
  packs, sign-in, start, save and open. Drawing is slow there (software
  rendering, AutoCAD's own setting switched to software), as expected.

AutoCAD draws with Wine's own Direct3D (DXVK hides some of its overlays).
The banner "Configure your computer's graphics settings" can be closed.

Open:

- Ubuntu 26.04 / GNOME (VM): at the very first start the ribbon was cut
  off at the bottom (no labels under the large buttons, no panel titles).
  Minimizing and maximizing the window fixed it; later starts were fine.
  Not seen on KDE Plasma.
- The installer's messages still said "Inventor" in a few places while
  installing AutoCAD (fixed in the installer after v0.5.0,
  Autodesk-Inventor-for-Linux#107).

Planned: AutoCAD's own data folder (e.g. `~/AutoCAD` as drive `D:`), so
its drawings are not mixed with Inventor's in `~/Inventor`.

How it got here:
[docs/autocad-2027-status.md](docs/autocad-2027-status.md) and
[docs/autocad-experiment-2026-11.md](docs/autocad-experiment-2026-11.md).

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
  serial numbers), for the comparison with Windows still to do. Need
  `pip install procmon-parser` in a venv. The tools of the licensing
  investigation (solved) are in `docs/archive/autocad-tools/`.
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

## Disclaimer

Autodesk and AutoCAD are registered trademarks of Autodesk, Inc. This
project is not affiliated with or endorsed by Autodesk. It contains no
Autodesk software and does not change or bypass licensing: you install
Autodesk's own download and sign in with your own Autodesk account and
license. Running AutoCAD on Linux is not supported by Autodesk; use it at
your own risk, keep backups of your drawings, and check that your license
terms allow it.

The scripts are provided as they are, without warranty of any kind.

## About this project

The goal is a dependable way to run Autodesk AutoCAD on a Linux
workstation, installed from Autodesk's own download and licensed exactly
as on Windows, without a virtual machine. The project is independent and
community-maintained; it is not connected to Autodesk or to any other
company.

It is run as an engineering project, not as a collection of tweaks:
- problems are fixed where they are caused - in Wine, through
  [winum](https://github.com/Harvi654/winum) - rather than worked around
  in the installer;
- every Wine fix comes with a test whose expected values were measured on
  real Windows 10 (where Windows has a counterpart), passes a cross review
  by a second reviewer, and is checked against Wine's existing tests and
  in the program that needed it before it goes into a release;
- every finding is written down with the commands that reproduce it, so
  that others - and Wine's developers - can follow and check it
  ([docs/](docs/)).

## Credits

This project stands on the work of the people who build, in the open,
what AutoCAD runs on here:

- **[Wine](https://www.winehq.org/)** - the Wine project and its many
  contributors since 1993, led by Alexandre Julliard. **CodeWeavers** is
  Wine's principal corporate sponsor: it employs Wine's maintainer and
  many of its developers, contributes about two thirds of Wine's commits
  (by its own count), and hosts WineHQ.
- **[DXVK](https://github.com/doitsujin/dxvk)** (Direct3D 8-11 on Vulkan)
  - created by Philip Rebohle and developed with its contributors;
  sponsored by **Valve** for Proton since 2018.
- **[vkd3d](https://gitlab.winehq.org/wine/vkd3d)** (Direct3D 12 on
  Vulkan, part of the Wine project) - started by the late Józef Kucia and
  maintained by Henri Verbeet, both of CodeWeavers, with the Wine
  community.
- **[vkd3d-proton](https://github.com/HansKristian-Work/vkd3d-proton)** -
  a fork of vkd3d by Hans-Kristian Arntzen, Philip Rebohle and its
  contributors, developed as the Direct3D 12 implementation of **Valve**'s
  Proton.
- **[Mesa](https://mesa3d.org/)** and its Vulkan drivers, and the Linux
  desktops it was tested on (KDE Plasma, Hyprland).

The installer and launcher are those of
[Autodesk Inventor on Linux](https://github.com/Harvi654/Autodesk-Inventor-for-Linux),
which began as a fork of
[cakelesscoder/inventor-on-linux](https://github.com/cakelesscoder/inventor-on-linux).

Most of the code, the Wine patches and the documentation were written
with the help of AI assistants (Claude by Anthropic, Codex by OpenAI) and
tested by people on real machines.

## License

[MIT](LICENSE), except (also in [NOTICE](NOTICE)):

- `tools/` - LGPL-2.1-or-later, see [tools/LICENSE](tools/LICENSE);
- the screenshots in `docs/images/` show Autodesk AutoCAD and Autodesk's
  sample drawings, which remain Autodesk's and are not licensed here.

Autodesk and AutoCAD are registered trademarks of Autodesk, Inc. This project
is not affiliated with or endorsed by Autodesk.

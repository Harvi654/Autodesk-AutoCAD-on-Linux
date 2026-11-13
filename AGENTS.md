# Notes for AI assistants (Claude, Codex, ...) working on this repository

Autodesk AutoCAD on Linux with Wine, installed from the user's own Autodesk
download. Maintainer: @Harvi654. Private for now. Read `README.md` and
`docs/autocad-2027-status.md` first, then `git log`.

Wine itself is built in [winum](https://github.com/Harvi654/winum), shared
with the Inventor and SOLIDWORKS projects. The rules for Wine patches (test
first, validation levels L0-L5, clean room, cross review, bug reports to
Wine in words only) are in winum's `AGENTS.md` and apply here too. The
installer and launcher are, for now, those of
`Harvi654/Autodesk-Inventor-for-Linux`; changes to them follow that
repository's `AGENTS.md` (migrations, pinned downloads, ...).

## Rules
- **Language: everything in this repository is English** - documents,
  comments, commit messages, file names. Conversation with the maintainer
  may be in Slovak; what gets committed is not.
- **Nothing is deleted.** What is no longer current moves to
  `docs/archive/`.
- **Commits:** plain English subject, the body says why. Author is
  `Harvi654 <202698022+Harvi654@users.noreply.github.com>`, never a real
  name. AI-assisted commits end with one line:
  `Co-Authored-By: <assistant> <address>` - no session links or other
  trailers.
- Push only to `github.com/Harvi654/Autodesk-AutoCAD-for-Linux`, branch
  `main`. Tags and releases are made by the maintainer only.
- **One Autodesk release per Wine prefix**; AutoCAD is never installed into
  an Inventor or SOLIDWORKS prefix. Experiments run on a copy of a prefix.
- Clean room: no disassembly, nothing from inside Autodesk or Microsoft
  binaries beyond crash addresses and module names, nothing copied out of
  Windows. Process Monitor captures and registry exports of the
  maintainer's own Windows install are read locally; only filtered,
  masked results are used.
- Don't reverse engineer or work around Autodesk licensing or copy
  protection: the goal is that Autodesk's own licensing works as on Windows.
- **Never commit or publish:** Autodesk binaries or media, serial numbers,
  licence data, `.PML` captures, registry exports, logs, tokens or session
  URLs (`adskidmgr://` callbacks), screenshots with account names, personal
  data (names, e-mails, home paths, SIDs, the hex-encoded user name under
  `ProgramData\Autodesk\IDSDK`).
- Commands for the maintainer: variables on their own `export` lines, not
  `VAR=1 command`. Ask for filtered output (`grep`, `tail`, summaries),
  never whole logs; never repeat a serial number.
- Three rounds: if three attempts do not bring a result closer, stop,
  write down the state and the best hypothesis.

## Testing
- `python3 -m py_compile docs/autocad-tools/*.py`, `bash -n` on scripts.
- AutoCAD and Wine run on the maintainer's machines.

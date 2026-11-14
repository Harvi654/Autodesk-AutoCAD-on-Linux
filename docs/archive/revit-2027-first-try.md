# Revit 2027 - first try (2026-11-13/14, experimental)

> **Moved (2026-11-14):** Revit continues in
> [Harvi654/Autodesk-Revit-for-Linux](https://github.com/Harvi654/Autodesk-Revit-for-Linux).
> This copy is kept as it was.

Same machine, Wine and method as AutoCAD 2027
([autocad-experiment-2026-11.md](autocad-experiment-2026-11.md)): MacBook
2012, Arch, Intel HD 4000 (wined3d), winum 11.20 test build with the
`wldap32-winsock-cleanup` candidate. Own prefix `~/.wine-revit2027`. Kept
in this repository for now because it reuses its scripts; it moves if
Revit gets its own.

## Install

- Image: `RVT_2027_NA_win_db_001_002.exe` (a 7-Zip bootstrapper,
  `db-bootstrap.exe`) and `RVT_2027_NA_win_db_002_002.7z` (the image) -
  both unpacked with `7z x ... -oimage`; manifest `manifest/app.RVT.xml`.
- Plan (`scripts/lib/odis.py IMAGE --app RVT`): 79 steps; skipped CER,
  PACR, AGS, OPENSTUDIO, ODIS, Access. 13 packages install to
  `%INSTALL_DEST%\Revit 2027\`, a variable the installer knows - the
  AutoCAD `acadprivate` problem (`%ACAD_INSTALL_PATH%` not expanded) does
  not occur; afterwards nothing was misplaced in `C:\Program Files\`.
- **Step 25 (`RVT.msi`) failed with exit 103** (= msiexec 1639, invalid
  command line), two causes:
  1. A property value with a space: the installer passes
     `INSTALLDIR=C:\Program Files\Autodesk` as one argument; Wine puts the
     whole argument in quotes (`"INSTALLDIR=C:\...\Autodesk"`), and Wine's
     `msiexec` (`programs/msiexec/msiexec.c`: `chomp()` keeps quote
     characters inside a token, `build_properties()` then adds its own
     around the value) produces `"INSTALLDIR="C:\...\Autodesk""`. The same
     103 hit the manual `acadprivate.msi` attempts with `INSTALLDIR`.
     Whether Windows' msiexec accepts `"PROP=value with spaces"` as one
     token is not measured yet - if it does, this is also a Wine bug for
     winum (test first, L1).
  2. `TRANSFORMS=:%LANGUAGE_CODE%.mst;:all.mst`: `%LANGUAGE_CODE%` is set
     by ODIS (the locale, e.g. `en-US`; `RVT.msi` holds `cs-CZ.mst` ...
     `zh-TW.mst` and `all.mst`) and unknown to the installer.
  Done by hand: a `.bat` in the prefix with
  `msiexec /i "...\RVT.msi" /qn ... TRANSFORMS=":en-US.mst;:all.mst"
  ADSK_ODIS_SETUP=1 ODIS=1 INSTALLDIR="C:\Program Files\Autodesk"`, run
  with `wine cmd /c` (cmd passes the line to msiexec unchanged) while the
  licensing service ran as a process - exit 0; then the installer with
  `--from 26`: all remaining steps passed, including SQL Server 2019
  LocalDB (installed; whether it starts is not tested), and .NET 4.0/4.8
  at the end (about 30 min).
- Installer fixes to make (Autodesk-Inventor-for-Linux): `LANGUAGE_CODE`
  = `--lang`; MSI properties whose value has a space must reach msiexec
  as `PROP="value"` (e.g. the command written to a `.bat` and run with
  `cmd /c`).

## Start

`scripts/setup-prefix.sh` with `ACAD_PREFIX=~/.wine-revit2027`, then
`scripts/launch-revit.sh`.

- **Licensing works:** the AdlSdk log goes `AdlSdkLogger.cpp:147` ->
  `AdlSdkSession.cpp:57` (the Windows path), and Revit's journal
  (`AppData\Local\Autodesk\Revit\Autodesk Revit 2027\Journals\`) says
  "License initialization complete", licence version 10.0.1.66.
  `loadAllDB` completes.
- **Then Revit stops:** journal "Assertion failed: line 47 of
  ...\PersistenceDB\Pipeline\DataIntegrity.cpp", a C++ exception
  (`e06d7363`) 8 s later, and "An unrecoverable error has occurred"; CER
  then cannot start (`cer_dialog.exe` missing - CER is skipped on
  purpose). Just before it, the journal lists system settings
  (`isDotNetInstalled`, `dotNetInstalledVersionString` 10.0.0).
- Candidates from the Wine log of that start (not yet tied to the
  assertion): `ncrypt:NCryptImportKey Unhandled key magic 0x32534345`
  (an ECDSA P-256 private key blob Wine cannot import),
  `NCryptOpenStorageProvider` stub, `cryptasn:CryptDecodeObjectEx
  Unsupported decoder for 1.3.6.1.4.1.311.2.1.4` (Authenticode indirect
  data) with `wintrust:WTHelperCertCheckValidSignature Stub`, and
  `bcrypt:BCryptGenerateSymmetricKey ignoring object buffer`.

Next: a start with `WINEDEBUG=+pid,+ncrypt,+bcrypt,+wintrust` (and
`+timestamp`) to see which of these happens in Revit's process right
before 00:40:45 (the assertion), then a Process Monitor capture of the
same start on Windows for comparison if needed.

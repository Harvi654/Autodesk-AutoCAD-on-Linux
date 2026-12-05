# AutoCAD 2027 / 2026 experiment, 2026-11-12/13

Moved here from `docs/arch-hyprland.md` on `main` (2026-11-13), so the
AutoCAD work stays on this branch. Commits on `main` that wrote it:
a1df42f .. 1fb74f3, the last part 54d3fca (not on main). Installer and
Wine changes it led to are on `main` / in winum: 2695dd9 (`quirk_key`),
winum candidate `wldap32-winsock-cleanup`.

## Result log entry

**2026-11-12 - AutoCAD 2027 experiment:** on a 2012 MacBook (Arch, Intel
HD 4000) with winum-11.20-2, `install-from-image.py --app acad.en-US`
installs AutoCAD 2027 completely, including .NET Framework 4.8, after the
licensing quirk was matched by installer file (2695dd9). AutoCAD opens its
main window and a drawing, then stops with "License manager is not
functioning" before sign-in. Best hypothesis: it checks the service through
the service manager, where Wine shows it stopped; started as a real service
under Wine it times out (no `StartServiceCtrlDispatcher` call seen; not
fixed by a longer `ServicesPipeTimeout` or by starting RpcSs and SamSs
first). Stopped there as planned.
Continued 2026-11-13: the real first blocker was a Wine defect - wldap32
releases WinSock references it never took (winum candidate
`wldap32-winsock-cleanup`; with it AutoCAD's sign-in reaches Identity
Manager). AutoCAD still stops at licensing for a reason not yet found.
Section "AutoCAD 2027 experiment".

## AutoCAD 2027 experiment (2026-11-12, stops at licensing)

A quick test of how far the installer and winum get with another Autodesk
program, on a 2012 MacBook running Arch Linux (x86_64, Intel HD 4000, 7.7 GB
RAM), winum-11.20-2, a separate prefix `~/.wine-autocad2027`. Not supported;
recorded so the next attempt starts here.

**Installation works.** The downloaded `ACD_2027_..._001_002.exe` holds only
the bootstrapper; the install image is in `..._002_002.7z` (extract it with
7z, `manifest/app.acad.en-US.xml`). Then:

```bash
python3 scripts/install-from-image.py "$IMG" --prefix ~/.wine-autocad2027 --app acad.en-US
```

All 30 package steps finish, and so does the .NET Framework 4.8 step
(about 30 minutes on this machine, most of it native image generation).
AutoCAD's manifest names the licensing package differently from Inventor's
(`x86/Licensing/pkg.licensing.xml`), so the known exit-84 quirk of
`AdskLicensing-installer.exe` is now matched by the installer file
(`quirk_key()`, commit 2695dd9). The MSI log shows the product registered
with the licensing service (`licIsSvcUpgraded`, `licRegister` return 1; the
service log: `Feature Register done for 001S1 2027.0.0.F`).

**Start: main window, then "License Error".** `finish-install.sh` was not
run (it is Inventor-specific), so the prefix has no DXVK and Wine draws with
OpenGL (wined3d). Started by hand like `launch-inventor.sh` does: Identity
Manager, `AdskLicensingService.exe` as a process, then `acad.exe`. AutoCAD
opens its main window with `Drawing1.dwg` (ribbon, grid, status bar), then
shows "The License manager is not functioning or is improperly installed.
AutoCAD will shut down now." - before any sign-in prompt.

What was seen:
- the service log shows a licensing agent (`AdskLicensingAgent.exe -i
  securesite-...`) launched, registered and shut down normally within
  about 0.1 s, no error lines;
- `sc query AdskLicensingService`: `STOPPED`, exit code 1077 - the service
  manager does not know about the service running as a plain process;
- `CurrentSDK` is missing: expected, licensing 16.x has no
  `AdskLicensingSDK` folder;
- adding the licensing agent's SSO plugin and
  `IDSDKVersionCompatibility.config` (what `cfg_sso_plugin` does for
  Inventor) did not change the error.

**Best hypothesis (unconfirmed):** unlike Inventor, AutoCAD checks the
licensing service through the Windows service manager, where the service
shows as stopped. Started as a real service it does not get there under
Wine - measured the same night:

- `wine net start AdskLicensingService` ends with "Service request
  timeout"; `sc query`: `STOPPED`, 1077, no process left. The service is
  auto-start, so the same failure also shows at every prefix start
  (`scmdatabase_autostart_services ... failed to start: 1053`) - the same
  cause as the installer's exit 84.
- `WINEDEBUG=+service`: no `StartServiceCtrlDispatcher` call from
  `AdskLicensingService.exe` (the 32-bit process that reports RUNNING in the
  trace is `clr_optimization_v4.0.30319_32`, the .NET ngen service).
  `services.exe` gives up in `process_send_start_message` ("failed to
  start", 1053) when the control pipe is not connected within
  `service_pipe_timeout` (10 s by default in Wine; read from
  `HKLM\System\CurrentControlSet\Control\ServicesPipeTimeout`, as REG_SZ).
  The service's own log meanwhile shows it running ("HTTP server running",
  agent launched).
- `ServicesPipeTimeout` = 60000: still the timeout.
- While the service starts, `RpcSs` and `SamSs` fail to start
  (`err:ole:start_rpcss`, `err:secur32:start_samss`): Wine starts services
  one at a time (`scmdatabase_lock_startup`), and a start request waits
  only 3 s for that lock. The service uses COM/WMI at start-up. But with
  `wineserver -p`, `RpcSs` and `SamSs` started first (both `RUNNING`), the
  licensing service still timed out - so this is not the whole cause.

Next step for whoever continues: a `+service,+timestamp` trace of only
`net start AdskLicensingService` with RpcSs and SamSs already running,
looking for when (or whether) the service calls
`StartServiceCtrlDispatcher`, and a MEASURE program on Windows 10 for the
service-start timing Wine should match. The fix, if any, belongs in winum.

**2026-11-13, continued: the service-manager hypothesis was wrong.** With
the prefix prepared by the non-Inventor parts of `finish-install.sh`
(`cfg_wine_mode`, licensing service on manual start, the `adskidmgr://`
handler, `cfg_sso_plugin`, `webview2_reg`, `linux-fonts.sh`,
`cfg_isolation`) and started like `launch-inventor.sh`, AutoCAD shows its
full ribbon but the same error. A `+service` trace of `acad.exe` shows no
service-manager calls at all. The licensing agent seen in the service log is
started by the service itself at its own start-up ("silent mode"), not by
AutoCAD; AutoCAD never contacts the service.

What was found instead: AutoCAD's sign-in component (`IdSDKPlugin`) could not
create a socket to Identity Manager (`IdServices.log`: `Failed to connect
to server at port 45321 ... system_error:10093`, WSANOTINITIALISED). A
`+pid,+winsock` trace and a `+relay` trace limited to
`ws2_32.WSAStartup;ws2_32.WSACleanup` showed AutoCAD loading and unloading
`wldap32.dll` eight times, and Wine's wldap32 (the bundled OpenLDAP) calling
`WSACleanup()` at every unload without ever calling `WSAStartup()`, so the
process's WinSock count reached 0. Fix: winum candidate
`wldap32-winsock-cleanup` (branch `topic/wldap32-winsock-cleanup`, page
`docs/patches/wldap32-winsock-cleanup.md` there). With its test build the
10093 errors are gone and AutoCAD completes `Handshake` and `IsLoggedIn`
(false) with Identity Manager - but it still stops with "License manager
is not functioning", and its licensing SDK (`AdskLicensingSDK_10.dll` in the
AutoCAD folder) still never contacts the licensing service. A `+relay`
trace from that DLL was far too large (12 GB before reaching the error);
next time try the lighter `+reg` and `+file` channels to see what it looks
for and does not find.

**2026-11-13, the second blocker (with the wldap32 fix), not solved.**
Ruled out with Wine's own channels, each filtered while running:
- registry and files (`+reg`, `+file`, all threads of `acad.exe`): nothing
  missing; AutoCAD reads its `*LICENSETYPE`, `*LICENSEUSAGE`,
  `*LICENSEUSAGESUBMODEL`, `*LICENSEMODEL` variables (all `UNKNOWN`, written
  by the installer), then the licensing SDK writes its own log
  (`AppData\Local\Autodesk\Logs\AdlSdk-<pid>.log`, two lines, encoded -
  not decoded, an `[E]` line one millisecond after the first) and the error
  box follows. AutoCAD never opens anything of the licensing service
  (`...\Autodesk Shared\AdskLicensing\...`,
  `ProgramData\Autodesk\AdskLicensingService`) and makes no connection to
  its port 44447 (`+winsock`, `+winhttp`, `+wininet`); it only talks to
  Identity Manager, which now works;
- network adapters: Wine reports the wired adapter with its MAC address
  (Wi-Fi as "Unknown adapter"); with Wi-Fi off and `virbr0` down, the same
  error;
- modules (`+module`, `+loaddll`, `warn+seh`): `AdskLicensingSDK_10.dll`
  (AutoCAD's folder) is loaded on the line right before the error box, with
  no failed load, missing export, stub or exception in between.
So the decision is made inside the licensing SDK without any call that Wine
logs as failing. What is left needs a comparison with a working system, all
from outside: Process Monitor on the Windows VM with AutoCAD 2027 installed
(what the SDK opens and connects to right after it is loaded), and Inventor
on the main PC with the same `+winsock` filter (whether Inventor's licensing
SDK connects to 127.0.0.1:44447 when it works).

**2026-11-13, AutoCAD 2026 for comparison:** same machine, own prefix
`~/.wine-autocad2026`, the wldap32 test build. Installs the same way (steps
1-30; licensing service 15.1.0.12339 finished by the exit-84 quirk). New in
2026: the `Autodesk CER Service` MSI fails because Wine cannot start the
service (`ITERATE_StartService ... (1053)`, MSI returns 1627, rolled back);
skipped, it is only crash reporting. Result: the same "License manager is
not functioning" error after the main window. A second Autodesk service
(after the licensing service) that times out with 1053 when started as a
real Windows service under Wine - worth one look in winum some day.

**2026-11-13, afternoon - more ruled out (AutoCAD 2027, wldap32 build):**
- the licensing service itself works under Wine: Autodesk's admin tool
  `AdskLicensingInstHelper.exe list` (in the licensing `helper` folder)
  connects to 127.0.0.1:44447 and lists AutoCAD (`ACD`, `001S1`,
  `2027.0.0.F`); `change -pk 001S1 -pv 2027.0.0.F -lm USER` sets the
  licence type (`lic_method` 4) - AutoCAD still shows the same error;
- early in start-up AutoCAD tries `upi2.dll` by name, fails (c0000135,
  delay-load exception c06d007e); the DLL is in
  `Common Files\Autodesk\AdpDesktopSDK\bin`. With that folder in
  `WINEPATH` it loads (and unloads) - same error, so not the cause. No
  `App Paths\acad.exe` key exists in the prefix;
- the rest of the start-up `fixme`/`warn` lines are the usual ones (.NET
  probing the program folder, ETW, themes, `WNetGetUniversalNameW`).
How the sign-in window comes about (as seen with Inventor): the program's
licensing SDK asks the licensing service; the service starts the Licensing
Agent (licence-type choice, WebView2) and asks Identity Manager, which opens
the Autodesk sign-in in the browser; `adskidmgr://` returns to Identity
Manager. With AutoCAD the first step never happens, so nothing asks for a
sign-in. Left: compare with a working system (Inventor's licensing SDK on
the main PC under `+winsock`; AutoCAD on Windows under Process Monitor).

Also checked the same afternoon, no change: the Shared Components registry
of migration 0001 (`HKLM\SOFTWARE\Autodesk\SharedComponents\2027` and
`Components\2027\2.0.2` in the system `Path`), and FlexNet: the prefix
starts `FNPLicensingService64.exe` by itself (a FlexNet service AutoCAD's
licensing installs; its service name is not `FNPLicensingService64`, `sc`
answers 1060) - running, same error. All package actions of the AutoCAD
manifests ran; one ran with an unexpanded variable: `AcNGEN.exe install ...
%ACAD_INSTALL_PATH%` (.NET native images for AutoCAD; speed only).

Last trace of the day: `+relay` limited (`RelayInclude`) to the calls a
licensing SDK would need to find a service running as a plain process or to
check it - process lists (`CreateToolhelp32Snapshot`, `Process32*`,
`EnumProcesses`), `OpenProcess`, `QueryFullProcessImageNameW`,
`ProcessIdToSessionId`, tokens, the service manager, sockets, named
objects and pipes, files, registry - over the whole start of AutoCAD 2027.
Between the load of `AdskLicensingSDK_10.dll` and the error box the SDK only
resolves `Local AppData` and the profile folder, opens its log file and
writes it; no process, token, service, network or licensing-registry call
at all. The failing calls just before the load are AutoCAD's usual lookups
(`*LICENSE...` variables found on the third try, `SHOWNEWSTATE`, `res`
resource values, `DisableAdConnect`). So "the service runs as a process,
not as a Windows service" is not what AutoCAD trips over, and the decision
is made before or at the SDK's first call without anything Wine reports.
The experiment stops here; the comparison with Inventor's licensing SDK on
the main PC is the next step.

**Why Autodesk's services time out (1053) under Wine - hypothesis, from
code, not yet measured in the service.** A `+relay` of
`AdskLicensingService.exe` started with `net start` shows a Go program
(`GODEBUG`, `GOPROTODEBUG`, `DEBUG_HTTP2_GOROUTINES`, `BBOLT_VERIFY`, Go heap
addresses). Go's `golang.org/x/sys/windows/svc.IsWindowsService()` decides
"I am a Windows service" only if the parent process is `services.exe` **and
has session ID 0** (it reads both with `NtQuerySystemInformation
(SystemProcessInformation)`; .NET's `WindowsServiceHelpers.IsWindowsService`
does the same). In Wine every process, `services.exe` included, is in
session 1 (`server/process.h`: `default_session_id = 1`; the session comes
from the token). So the service concludes it is not a service, runs as a
console program, never calls `StartServiceCtrlDispatcher`, and Wine's
`services.exe` gives up after the pipe timeout with 1053 - the licensing
installer's exit 84. That matches all measurements (longer
`ServicesPipeTimeout`, RpcSs/SamSs started first: no change).
Confirm next time with `RelayInclude=ntdll.NtQuerySystemInformation;
ntdll.NtQueryInformationProcess` on the service under `net start`. A fix
would be in winum: services started by `services.exe` (and `services.exe`
itself) in session 0, as on Windows - medium size (wineserver or
services.exe), needs a Windows measurement (L1) and care for services with
windows. Not needed for Inventor (the service runs as a process); for
AutoCAD probably not the cause either (AutoCAD never looks for the service);
it would remove the exit-84 quirk and let CER and similar services install.

Also to fix in the installer before AutoCAD is attempted again: a dry run
creates an empty prefix that blocks the real run, and the skip list does not
know AutoCAD's names for the ODIS installer and Autodesk Access packages. `%ACAD_INSTALL_PATH%` in AutoCAD's `AcNGEN.exe` action is not expanded, and
2026's `Autodesk CER Service` is not on the skip list.

## 2026-11-13 evening: Inventor 2027 on the same MacBook, side by side

Inventor 2027 installed with `install.sh --no-content` (INV_VKD3D=off) on the
same machine and Wine as AutoCAD. Sign-in works; Inventor's window needs
wined3d there (DXVK: "Device does not support Vulkan 1.3", HD 4000), i.e.
the DXVK overrides removed. Comparison (all from outside):

- **Same licensing SDK**: `AdskLicensingSDK_10.dll`, 2409304 bytes, in both.
- Identity Manager log: with Inventor, `AdskLicensingAgent` sends `GetServer`,
  `IsLoginValid` and `Login`; with AutoCAD the agent never appears.
- Licensing service log: about 120 ms after Inventor's SDK opens its log,
  the service shows `SDK monitor starting`, `Launching Agent via SDK`,
  `Features in service`, `LicenseWorkflowData`, workflow nodes. Nothing
  from AutoCAD.
- The SDK log's `[O]` + `[E]` pair at `AdlSdkLogger.cpp:147/155` is written by
  Inventor too: it is the log header, **not** an error (the notes above
  that read it as AutoCAD's error were wrong).
- `ADLSDK_LOG_LEVEL=T` (documented in Autodesk's Nastran Linux manual) makes
  the SDK log more lines; only level, source file and line are readable.
  Inventor: 57 lines - `AdlSdkSession.cpp:52`, `AdlSdkAdlsAdapter`,
  `AdlSdkSocket`, `easywsclient` (a WebSocket to the service), ...
  AutoCAD: 3 lines - `AdlSdkLogger.cpp:147`, `AdlSdkWinUI.cpp:158`,
  `AdlSdkWinUI.cpp:168`, then AutoCAD's own message box. AutoCAD never
  reaches a session.
- A `+relay` of window, DPI, language, resource and module functions: between
  the SDK load and the message box no call comes from the SDK's address
  range at all.
- Inventor's SDK first checks `<exe folder>\upi\upiconfig.xml`
  (`GetFileAttributesW`); AutoCAD's SDK never gets that far.
- Not the difference: the `.pit` path in the registration (`M:\...` for both;
  M: is gone after the install), the ASR files
  (`ProgramData\Autodesk\Adlm\ASR`, both). Small difference: the
  registration's serial field (`000-00000000;0;0` for Inventor, `-` for
  AutoCAD). AutoCAD's registry has
  `ADLMInfoPath = C:\ProgramData\Autodesk\AutoCAD 2027\R26.0\enu\Adlm\`, a
  folder that does not exist in the prefix (Inventor has no such value).

Reading: AutoCAD loads the SDK late (after its main window) and its first use
is the SDK's UI part, then its own "License manager is not functioning" box -
as if AutoCAD had decided earlier that licensing failed and uses the SDK only
to report it. Where to look next: what AutoCAD does before it loads the SDK
(the early failed `upi2.dll` delay-load, the missing `ADLMInfoPath` folder),
and the same `ADLSDK_LOG_LEVEL=T` log of AutoCAD on Windows for comparison.

Tried the same evening, no change (SDK log still 3 lines, same error): the
`ADLMInfoPath` folder created empty, then with `AutoCADConfig.pit` from the
image (`x64/acadprivate/`) in it, both with `upi2.dll` reachable through
`WINEPATH` (`Common Files\Autodesk\AdpDesktopSDK\bin`). Stopped here.

## 2026-11-13: Autodesk's own web installer (ODIS) under winum

`Autodesk_AutoCAD_2027_1_English_en-US_setup_webinstall.exe`, fresh prefix
`~/.wine-acadweb`, the wldap32 test build, `wineboot -i` with
`mscoree,mshtml=` (no Mono/Gecko), Windows 10.

- The 7-Zip self-extractor starts `Setup.exe`, which fails to load
  `wxbase332u_vc_x64_custom.dll`, `wxmsw332u_core_vc_x64_custom.dll` and
  `AdHttpLib.dll` (c0000135). They are in `ODIS\odis.bs.wx\` and
  `ODIS\odis.bs.win\`, each with its own `<name>.manifest` - private
  side-by-side assemblies that Wine does not resolve for `Setup.exe` (to be
  looked at in winum). Work-around for the test: unpack with 7z and add both
  folders to `WINEPATH`.
- Then the ODIS window works, downloads, installs some packages (Autodesk
  Access Connector), and stops with "Install error: AutoCAD 2027 - Error
  4005" on "AutoCAD Shared 2027" (an ADIX package), rolling back.
  `Install.log`: `MsixCoreLib::PopulatePackageInfo::GetPackageInfoFromPackage
  ... appxFactory->CreatePackageReader(...) error code: -1951596478`
  = 0x8BAD0042, MSIX Core's `CertNotTrusted`: the package signature does not
  chain to a trusted root in Wine's certificate store. Hypothesis: a
  code-signing root that the Linux (TLS-oriented) CA bundle Wine imports
  does not contain. Not pursued; this project's own installer unpacks ADIX
  packages itself.

## 2026-11-13 evening: native Windows 10 first run compared with Wine

AutoCAD 2027 installed on the MacBook's own Windows 10 (dual boot) from the
same image, first start recorded with Process Monitor; the capture, registry
exports (`HKLM\SOFTWARE\Autodesk`, its WOW6432Node, `HKCU\Software\Autodesk`),
file lists and logs were copied to Linux and stay local (never committed:
they hold user names, the machine's SID and a sign-in callback). Read with
the open `procmon-parser` library and the three scripts in
[autocad-tools/](autocad-tools/) (output masks user names and SIDs):

```
python -m venv venv; venv/bin/pip install procmon-parser
venv/bin/python -I pml-summary.py first-run.PML out     # process tree, acad.exe around the SDK load, licensing paths
venv/bin/python -I pml-sdk-window.py first-run.PML <index of the SDK Load_Image> > sdk.txt
python3 -I regdiff.py hklm-autodesk.reg PREFIX/system.reg   # key/value NAMES Windows has and the prefix lacks
```

What Windows does (the AdlSdk log with `ADLSDK_LOG_LEVEL=T`: 157 lines,
`AdlSdkSession.cpp` right after the logger, where Wine goes to
`AdlSdkWinUI.cpp:158/168`):

- **In the same thread, right after its own log, the SDK opens a second
  log, `C:\ProgramData\Autodesk\Adlm\AdlSdk-ACD2027EN-<pid>.log`** - it
  already knows the product (`ACD2027EN`) before any other I/O. Then it
  finds `Common Files (x86)`, opens
  `ProgramData\Autodesk\AdskLicensingService\AdskLicensingService.data`,
  reads `MachineGuid`, runs a signature check (WinTrust policy keys, maps
  its own DLL several times), connects to a local port, and AutoCAD later
  starts `AdskLicensingAgent.exe -i <guid> -c 2` (the licence window) and
  several `--no-gui` analytics agents. Under Wine `AdlSdk-ACD2027EN-*.log`
  is never created: the product is not known at the SDK's first call, so
  the decision is in what AutoCAD passes, not in anything the SDK reads.
- Long before the SDK, `acad.exe` uses Autodesk Access / ODIS: reads
  `HKLM\SOFTWARE\Autodesk\ODIS\ODISSDKLocation`, loads
  `AdODIS\V1\Setup\ODISSDK.dll`, talks over `\\.\pipe\adsk_odis_sdk`
  (served by `AdskAccessServiceHost.exe`, a session-0 service) and writes
  `AppData\Local\Autodesk\ODIS\ODIS_APIWrapper.log`. Just before the SDK
  it opens two ADP (analytics) pipes, `adsk_adp_ipm_ipc_channel_<SID>` and
  `adsk_adp_sdk_ipc_channel_<SID>`, and runs `CER\upi.exe
  --cmd=get-device-id`.
- Genuine Autodesk Service runs on its own (not a child of `acad.exe`) and
  only calls `AdskLicensingInstHelper list` - not involved.

Tried on a copy of the prefix (`~/.wine-autocad2027-odis`), each with the
same result (SDK log 3 lines, "License manager is not functioning"):

1. **ODIS and Access installed.** The AutoCAD prefix had neither: the plan
   lists them (steps 31/32, `ODIS/AdODIS-installer.exe`,
   `x64/Access/AdAccess-installer.exe`, `--mode unattended`), but the run
   on 2026-11-12 never executed them (the log goes from step 30 to .NET 4.8;
   cause not found yet). Both are VMware InstallBuilder installers; started
   from the image drive they fail with "Installer payload initialization
   failed" (InstallBuilder's Tcl VFS gets confused by the path - known from
   Wine bug 38803's discussion); copied to `C:\` they install (exit 0,
   `--useService` left out, it is not in `--help`). `ODISSDK.dll` and the
   `ODIS` registry key then match Windows, and `ODIS_APIWrapper.log` under
   Wine shows the same sessions as on Windows (ASC 2027, DVPTS 2.0 twice,
   each with a session id). ODIS works and is not the cause.
2. **UPI2 registrations added.** `regdiff.py` found, besides
   `HKLM\SOFTWARE\Autodesk\AdskLicensing` (only `Version`; Inventor's
   working prefix has no such key either) and three extra
   `HKLM\SOFTWARE\Autodesk\UPI` upiconfig entries (`acaoe`,
   `en-US\acadlp`, `globupi`), 13 keys under `HKLM\SOFTWARE\Autodesk\UPI2`
   that the prefix lacks - the ADIX packages ("AutoCAD 2027", "Autodesk
   AutoCAD 2027 - English", "AutoCAD Shared 2027", ...: on Windows ODIS
   writes them, this project's installer unpacks ADIX itself and does not;
   MSI packages write their own). Values: build, category, GUID, INSTALLDIR,
   versions, product code/line, release, unit type, upgrade code - no serial
   or personal data. The 11 that are not CER or Genuine Service imported
   with `regedit` (verified in `system.reg` before the start). No change.

Same for both: the files in `ProgramData\Autodesk\Adlm\ASR` (six `.asr`)
and the rest of the `HKLM\SOFTWARE\Autodesk` values match Windows.

**State (three-rounds rule reached, stopped):** AutoCAD under Wine reaches
the SDK without a product, Windows with `ACD2027EN`. Not the cause: the
service-vs-process question, `upiconfig.xml`, `ADLMInfoPath`, `upi2.dll`,
`/product` arguments, ODIS/Access, UPI2 registry, ASR files. Best
hypothesis: something `acad.exe` reads or calls earlier fails silently
under Wine (or returns a different value), and AutoCAD then calls only the
SDK's UI part to report the failure. Next step if resumed: a list of
`acad.exe`'s registry and file operations before the SDK load on Windows
(unique path + result from the PML, about 217,000 events) against a
`+reg,+file` trace of the same window under Wine, looking for what Windows
finds and Wine does not.

For the installer (when AutoCAD is picked up again): steps 31/32 not run;
InstallBuilder installers must run from `C:\`, not from the image drive;
UPI2 keys of ADIX packages are not written (the `upi2` GUID is in each
package's manifest line).

## 2026-11-13 late evening: AutoCAD 2027 licensed and running under Wine

Resumed after the stop above at the maintainer's request, with the next step
written there: [autocad-tools/pml-vs-prefix.py](autocad-tools/pml-vs-prefix.py)
compares every registry key, value and file `acad.exe` opened on Windows
before the SDK load (event 857729) with the prefix's `system.reg`,
`user.reg` and `drive_c` - no Wine trace needed:

```
venv/bin/python -I pml-vs-prefix.py first-run.PML ~/.wine-autocad2027-odis --until 857729 > report.txt
```

Result: 1129 found on Windows and missing in the prefix (39 Autodesk-related),
160 the other way round (almost all HKCU profile values from earlier Wine
runs), 7 differing values (time zone names, Geo nation, host name, UBR,
BootId - not related). Of the Autodesk-related ones: CER (skipped on
purpose), Identity SDK interprocess files (same mechanism, the folder is the
boot id: `0E000000` = BootId 14 on Windows, `01000000` under Wine), ADP
config, temp files, and **`C:\Program Files\Autodesk\AutoCAD 2027\AcJab.dll`**.

`AcJab.dll` is in the image's `x64/acadprivate/PF/Root/`: the "ACAD Private"
package (`acadprivate.msi`, `contents="Folder"`), step 17 of this project's
plan. Its `INSTALLDIR` (`Autodesk\AutoCAD 2027` under `ProgramFiles64Folder`
in the MSI) comes from the package's `installLocation="%ACAD_INSTALL_PATH%"`,
which this project's installer does not expand - the MSI was installed, but
its `PF/Root` files landed in **`C:\Program Files\`** (`AcJab.dll`,
`AdMigrator.xml`, `Support\AcCommandWeight.xml`, `MsiKeyFile\`). The same
MSI also runs the licensing custom actions (`AdskLicensingInstCA.dll`
`licMarkInstall`/`licRegister` with `ADLM_DEF_PRODKEY` 001S1,
`ADLM_VERSION` 2027.0.0.F, `ADLM_CONFIG_FILE` AutoCADConfig.pit); on Windows
ODIS also leaves `ADLM_PRODKEY`, `ACADSERIALPREFIX/NUMBER`, `NIWSELECTION`,
... empty ("Missing Property ... Ignoring" in its `Install.log`), so the
MSI defaults are what Windows uses too.

**Fix tried (on the copy that also has ODIS/Access and the UPI2 keys):**
copy those four items from `C:\Program Files\` into
`C:\Program Files\Autodesk\AutoCAD 2027\`. AutoCAD 2027 then starts, shows
the start page, sign-in works (user shown in the title bar), a drawing can
be created and drawn in. On the MacBook's HD 4000 the drawing area is slow
and some lines draw badly (expected on that GPU, not a licensing matter).

Open:
- Which of the changes is required: very likely only the `acadprivate`
  files (AutoCAD reads `AcJab.dll` before the SDK), but ODIS/Access and
  UPI2 were present too. To confirm: a fresh copy of the original prefix
  with only the four items copied.
- Installer fixes (main): expand `%ACAD_INSTALL_PATH%` (the AutoCAD
  package's install folder) and pass it as `INSTALLDIR` for packages whose
  `installLocation` uses it; steps 31/32 (ODIS, Access) not executed;
  InstallBuilder installers must run from `C:\`; UPI2 keys of ADIX
  packages (only if the confirmation shows they matter).
- The SDK log and the `AdlSdk-ACD2027EN-*.log` of a working start, to
  record the difference.

Validation: L4-like smoke test only (start, sign-in, new drawing, drawing),
not yet save/reopen/restart.

### Confirmed the same night, and the first open problem

- **Only the `acadprivate` files matter.** A new copy of the original prefix
  (no ODIS/Access, no UPI2 keys) with just `AcJab.dll`, `AdMigrator.xml`,
  `Support\AcCommandWeight.xml` and `MsiKeyFile\` copied from
  `C:\Program Files\` into the AutoCAD folder starts licensed (a new sign-in
  is needed, the copy keeps no session).
- **Saving a DWG crashes, opening the saved DWG too.** First save:
  `err:seh:NtRaiseException Unhandled exception code c0000409 flags 1`
  (fail-fast, raised from a Wine builtin DLL's address range); with
  `WINEDEBUG=fixme-all,+loaddll,+seh` Wine's C++ runtime shows
  "Runtime error! ... acad.exe Error: R6025" (pure virtual function call);
  a second save attempt hung. Before it the log has `err:ole` "class not
  registered" for `{cee92f99-d9c7-4e46-9ab7-e3f705b9a543}`,
  `{9e928a7c-095e-4f44-81c5-d4f14f4f0265}` and the WinRT class
  `{daa52b27-8897-50af-ada5-c6c71bb64e17}`, and `RoGetActivationFactory`
  failures for `Windows.System.Profile.PlatformDiagnosticsAndUsageDataSettings`
  and `Windows.Devices.Input.PenDevice` (whether any of them is on the save
  path is not known yet). Exceptions in that run (`+seh`, code: count):
  e06d7363 (C++) 993, 80000029 602, 40010006 85, 4001000a 83, 406d1388
  (thread names) 52, c0000005 10, c06d007e (delay-load module not found) 3,
  40010005 3. Next: the `+seh` lines just before R6025 (module of the
  caller via the `+loaddll` map), the names behind the three c06d007e, and
  the same save on Windows in Process Monitor if needed.

## How to reproduce (state 2026-11-13)

Machine: MacBook 2012, Arch, Intel HD 4000 (wined3d, the DXVK overrides
removed - the GPU has no Vulkan 1.3). Wine: winum 11.20 test build with the
`wldap32-winsock-cleanup` candidate (winum `topic/wldap32-winsock-cleanup`,
build run 43390923029), used through `PATH`.

1. Image: `ACD_2027_english_us_win_db_001_002.exe` + `..._002.7z` unpacked
   with 7z (the image folder has `Setup.exe`, `manifest/app.acad.en-US.xml`).
2. Install into its own prefix with this project's installer:
   `scripts/install-from-image.py IMAGE --prefix ~/.wine-autocad2027
   --app acad.en-US`. Step 11 (licensing service) ends with exit 84 after
   ~400 s but the service's own log says success; rerun the same command
   and it continues. .NET Framework 4.8 is installed at the end.
3. Prefix setup: the non-Inventor parts of `finish-install.sh` (fonts,
   WebView2, isolation, `adskidmgr://` handler registered by hand) - kept so
   far in the maintainer's local `acad-setup.sh`, to be moved into the
   AutoCAD repository.
4. **The fix:** copy from `drive_c/Program Files/` into
   `drive_c/Program Files/Autodesk/AutoCAD 2027/` the files the "ACAD
   Private" MSI put in the wrong place: `AcJab.dll`, `AdMigrator.xml`,
   `Support/AcCommandWeight.xml`, `MsiKeyFile/` (installer bug:
   `%ACAD_INSTALL_PATH%` not expanded for that package's `INSTALLDIR`).
5. Start like `launch-inventor.sh` does (local `acad-launch-ldap.sh`):
   Identity Manager (wait for "SSO Server is ready" in `IdServices.log`),
   licensing service, then `acad.exe` from the AutoCAD folder. Sign in in
   the browser; AutoCAD opens, a new drawing can be drawn in. Saving a DWG
   crashes (above).

Not needed (tried, no effect on licensing): ODIS/Access, the UPI2 keys of
the ADIX packages, `ADLMInfoPath` folder, `/product` arguments.

## 2026-11-14: the save/open "crash" is a freeze in the file dialog

Machine and prefix as above (`~/.wine-autocad2027-fix`, winum 11.20-2 test
build with the wldap32 candidate). Symptom as the maintainer saw it: in
Save As, typing in the file-name field does nothing and the dialog stops
responding; Open freezes as soon as a file is selected; closing the frozen
dialog with X ends AutoCAD ("R6025 pure virtual function call", or
`EXCEPTION_WINE_ASSERTION`).

**What happens (found 2026-11-14):**

1. The dialog's file-name field has autocomplete. Wine's implementation
   (`dlls/shell32/autocomplete.c`, `autocomplete_text()` ->
   `enumerate_strings()`) fetches *all* suggestions from the
   application's `IEnumString` in one loop, on the UI thread, before the
   edit control processes the next message.
2. AutoCAD's enumerator (`anav`, via `acpal`) calls `shell32!IsNetDrive(2)`
   ("is C: a network drive?") for every item. Under Wine that is
   `GetDriveTypeA("C:\")` -> `GetDriveTypeW` -> `get_mountmgr_drive_type()`
   -> `CreateFileW("\\.\MountPointManager")` + `DeviceIoControl` +
   `CloseHandle`, a round trip to `mountmgr.sys` in `winedevice.exe`
   (about 0.5 ms). Relay of one typed character: **44,179 calls of
   `IsNetDrive(2)` in about 20 s**, all returning 0, still going. The UI
   thread never gets back to the message loop -> the dialog is frozen.
   Whether the enumeration would ever finish is not known.
3. Closing the frozen window: `abort()` in Unix code of the main thread
   (Wine's `abrt_handler` turns SIGABRT into `EXCEPTION_WINE_ASSERTION`,
   no message printed by the library), then "Exception frame is not in
   stack limits => unable to dispatch exception" and the process ends. The
   pure-virtual-call R6025 seen once is the same collapse.

Not the cause: the number of files in the folder (the launcher's working
directory was the AutoCAD folder, so the dialog opened there; started from
Documents the dialog opens on D: with two items and freezes the same way),
mountmgr (idle in both `winedevice.exe`; Wine's own Notepad Open dialog in
the same prefix works and accepts typing), input methods (none set).
Saving a DWG itself is not tested yet (see next steps).

**How it was found** (repeatable):
- While frozen: `winedbg --command "bt all"` (prints every process; the
  `acad.exe` main thread selected with awk), twice 15 s apart - different
  innermost frames (`NtCreateFile`, `NtDeviceIoControlFile`, `NtClose`) and
  two alternating `acpal` call sites, i.e. a loop, not a wait.
- Frame offsets mapped with the published `winum-11.20-2-x86_64` (SHA-256
  checked; the DLLs involved are not touched by the wldap32 candidate):
  nearest export (`objdump -p`) and the call before the return address
  (`objdump -d`): `shell32 +0x40bbe` = `IsNetDrive+0x1e` calling
  `GetDriveTypeA`; `kernelbase +0x27555` = `GetDriveTypeW+0xc5`; `ntdll
  +0xf694` = `NtCreateFile` syscall stub; `shell32 +0x7336d` is a call
  through vtable slot `0x18` (`IEnumString::Next`) from the edit subclass
  procedure (`shell32 +0x8001`). Only Wine's own DLLs were disassembled.
- `RelayInclude` = `shell32.IsNetDrive;shell32.RealDriveType;shell32.DriveType;kernelbase.GetDriveTypeA;kernelbase.GetDriveTypeW`
  with `WINEDEBUG=+relay` for counts and arguments.

**Second finding: `Profile.aws` grew to 91 MB.** After several of these
forced ends, AutoCAD hung at "Initializing..." (first "Unable to load
profile file"): the main thread was in `msxml3` parsing
`AppData\Roaming\Autodesk\AutoCAD 2027\R26.0\enu\Support\Profiles\Unnamed
Profile\Profile.aws` (via `urlmon`), 91,223,355 bytes; Python's parser
stops with "unclosed token: line 548, column 91202675" - one line of about
91 MB that never closes. Normal size is a few dozen KB. Moved aside as
`Profile.aws.91MB-2026-11-14` (kept for analysis). Why line 548 grew is
not known (written while the process was killed? a value that grows on
every save?).

**Next (on the desktop PC; the MacBook is too slow for this):**
1. Save and open a DWG with the dialogs off: `FILEDIA` `0`, `SAVEAS` to
   `D:\test1.dwg`, `CLOSE`, `OPEN`, then `FILEDIA` `1`.
2. `Profile.aws`: the element on line 548 (`head -c 300` of that line) and
   its size after each normal start/exit.
3. Windows behaviour of autocomplete with a slow, long `IEnumString`
   (MEASURE program in the offline VM: does the UI thread block, is
   enumeration done on another thread, is it limited?) - the basis for a
   winum patch in `shell32` (test first, L1), if Windows indeed does not
   block. Also worth measuring: the cost of `GetDriveTypeW` for a fixed
   drive (Wine asks mountmgr on every call).

## 2026-11-17: quick try on the desktop PC (installer v0.4.0, winum-11.22-1)

Scope: only whether AutoCAD 2027 installs with the current installer and
starts - no Windows VM, no comparison with Windows, no code changes. The
full review as for Inventor (Autodesk-Inventor-for-Linux,
`docs/installer-completeness-review.md`) is still to be done for AutoCAD.

Machine: desktop PC, Arch, KDE Plasma, AMD Radeon RX 9060 XT. Wine:
**winum-11.22-1** (release, SHA-256 checked), unpacked to
`~/.local/share/winum/` and put first in `PATH` (`WINE`, `WINESERVER`,
`WINELOADER`, `ACAD_WINE_BIN` exported) - newer than the 11.20-2 the
Inventor project uses. Installer: Autodesk-Inventor-for-Linux at
`46c41e9` (v0.4.0 + README). Image: `ACD_2027_english_us_win_db_002_002.7z`
unpacked with 7z (the `_001_002.exe` is only the download stub; the data is
in the `.7z`), 3.2 GB, AutoCAD 26.0.60.0.

### What worked

- `install-from-image.py IMAGE --prefix ~/.wine-autocad2027 --app acad.en-US`
  (Python unbuffered, output to a file): all 31 steps and .NET Framework
  4.0 + 4.8 (1301 s), "All steps finished". The licensing service step no
  longer needs a second run (the installer handles its exit 84).
- **ACAD Private now lands in the AutoCAD folder.** The image's `setup.xml`
  defines `ACAD_INSTALL_PATH` = `%INSTALL_DEST%\AutoCAD 2027\`; the
  installer reads `setup.xml` properties and passes
  `INSTALLDIR="C:\Program Files\Autodesk\AutoCAD 2027\"` to
  `acadprivate.msi`. `AcJab.dll`, `AdMigrator.xml`, `MsiKeyFile\` are in
  `C:\Program Files\Autodesk\AutoCAD 2027\` and nothing stray is left in
  `C:\Program Files\`. **`scripts/fix-acadprivate.sh` is no longer needed**
  with this installer (kept for prefixes made before it).
- The AutoCAD folder holds 1.7 GB (packages 17 and 18 are ADIX: 300 and 41
  files placed).
- `scripts/setup-prefix.sh`, then `scripts/launch-autocad.sh`: sign-in in
  the browser (after the callback fix below), licence, start page, a new
  drawing, drawing lines.

### Found

1. **ODIS and Autodesk Access are installed.** Steps [30/31] "Autodesk
   Installer" (`AdODIS`, 2.21.0.623) and [31/31] "Autodesk Access"
   (2.21.0.546) ran; `AdskAccessService.exe` starts with the prefix. For
   Inventor both are skipped on purpose: `scripts/lib/odis.py` skips by the
   dependency's name (`SKIP`: `access`, `odis`, ...), and AutoCAD's
   manifest names them differently. To check:
   `grep -o -i -E 'name="[^"]*(access|odis|installer)[^"]*"' manifest/app.acad.en-US.xml`.
   Proposal for the Inventor project (not changed from here): add those
   names to `SKIP`, with a test, Inventor's plan unchanged.
2. **Sign-in callback used the wrong Wine.** The browser starts the
   project's `adskidmgr-callback.sh` without our environment;
   `select_wine` in `common.sh` picks the installed winum-11.20-2, the
   running wineserver is 11.22-1: `wine client error:0: version mismatch
   979/964` in `logs/adskidmgr-callback.log`, the code never reaches
   Identity Manager and AutoCAD waits (start page inactive). Worked around
   for the test with a temporary handler
   (`~/.local/share/applications/adskidmgr-acad-test.desktop`,
   `Exec=env INV_WINE=system PATH=<winum-11.22-1>/bin:/usr/bin:/bin .../adskidmgr-callback.sh %u`,
   `xdg-mime default`, then `kbuildsycoca6` for KDE). Restore afterwards:
   `xdg-mime default adskidmgr-handler.desktop x-scheme-handler/adskidmgr`.
   Proposal: the launcher records the Wine of the session next to the
   prefix (as it records the prefix in `inventor-on-linux.prefix`) and the
   callback uses it.
3. **`setup-prefix.sh` installs no DXVK / vkd3d-proton** (only the Inventor
   project's `finish-install.sh` does). AutoCAD started in "Software Mode"
   (`gdi18.hdi`, Hardware Acceleration off, the blue "Configure your
   computer's graphics settings" bar). Added by hand to the prefix with
   the Inventor project's `install_dxvk` and `install_vkd3d` (DXVK 2.7.1,
   vkd3d-proton 3.0.1-winum-1, overrides native). AutoCAD brings its own
   shader compilers (`AutoCAD 2027\d3dcompiler_v1\`, `d3dcompiler_v2\`,
   Microsoft's); in software mode they were never loaded.
4. **`SAVEAS` crashes AutoCAD, also without the file dialog**
   (`FILEDIA 0`, twice, new file name; with an existing name AutoCAD asks
   to overwrite and Enter declines - no crash). The first attempt created
   the file before the crash. `+seh,+loaddll`: a C++ exception in the
   thread (`__CxxExceptionFilter` ... `_FindAndUnlinkFrame`), then
   `Unhandled exception code c0000409 flags 1` (fail fast) at
   **`D3DCompiler_47_cor3.dll` +0x11922d** - the shader compiler of the
   .NET Desktop Runtime (`Microsoft.WindowsDesktop.App\10.0.0`, used by
   WPF), not AutoCAD's own. Same address in every run, also with
   `RASTERPREVIEW 0`, in software mode. So the crash is probably in a WPF
   part of the UI shown while saving, not in writing the DWG. Not yet
   tried with hardware acceleration on.
5. **Save As dialog freezes while typing** the file name, as on the
   MacBook (section of 2026-11-14). A new lead from Wine 11.22's
   `dlls/shell32/autocomplete.c`: `enumerate_strings()` calls
   `IEnumString::Next(1)` until it returns `S_FALSE` or a failure and
   deliberately ignores the returned count (a comment names a game whose
   `Next` never sets it). If AutoCAD's enumerator ends with `S_OK` and 0
   items, Wine loops for ever - which would explain 44,179 `IsNetDrive`
   calls in a folder with two files. Hypothesis, to be measured on
   Windows 10 (offline VM) with a MEASURE program: an `IEnumString` that
   returns `S_OK` with 0 items after N, counting the calls Windows'
   autocomplete makes. The resident memory of `acad.exe` stayed flat
   during a freeze (about 1.11 GB), but that check is too coarse to rule
   the loop out (pointers only, about 80 kB per 5 s).
6. **AutoCAD did not exit** after Hardware Acceleration was switched on
   and AutoCAD closed: `acad.exe` stayed with 5.6 GB resident, state `S`,
   waiting in `ntsync_schedule`; `wineserver -k` (probably run without the
   prefix's environment) and `winedbg --command "bt all"` hung too; ended
   with `kill -9`. Not analysed.
7. **`Profile.aws` grew again** - 11 MB after this session (normal: a few
   dozen kB); AutoCAD reported "Unable to load profile file" at one start.
   As on the MacBook, after forced ends.
8. Small: `setup-prefix.sh` maps `D:` to `~/Inventor` (the Inventor
   project's isolation default); AutoCAD should have its own folder.

### Next (when AutoCAD is picked up again)

- The installer review for AutoCAD, as for Inventor: odis-audit, Windows
  reference install in the offline VM, `compare-reference.py`; then the
  proposals above (SKIP names, callback Wine, DXVK/vkd3d in the AutoCAD
  setup) as pull requests in the Inventor project.
- `SAVEAS` with hardware acceleration on; a backtrace at the fail fast
  (Wine's crash dialog, "Show Details").
- The autocomplete MEASURE program (winum, offline VM).
- `Profile.aws`: the long line (`awk 'length($0)>10000'`) of the 11 MB file
  kept aside.

## 2026-11-21: Save As and the file dialog

The AutoCAD 2027 x64 desktop Save As failure was reproduced on a local
one-line drawing with `FILEDIA=0`. While typing a filename with
`FILEDIA=1`, the dialog could also stop processing input. The tests
below cover each symptom and preserve the earlier findings in this log.
[Detailed winum investigation](https://github.com/Harvi654/winum/blob/54011be/docs/wine-repro/shell32-autocomplete-timing/README.md)

### Desktop Save As

- The later load-address comparison placed the fail-fast in
  `coreclr.dll+0x14922d` on .NET 10.0.0 and `coreclr.dll+0x1855fd` on
  .NET 10.0.15. A comparison against the Windows installation found
  identical hashes for all 1,216 inventoried files in the AutoCAD
  program folder. Matching the Windows .NET runtime version still
  reproduced the failure. Disabling WPF hardware acceleration and
  starting in safe mode also reproduced desktop Open on the tested DWGs.
- The baseline wrote a file before the fail-fast. Core Console reopened
  staged DWGs and completed its own Save As after adding a line.
  ObjectDBX opened and saved the test drawing from inside desktop AutoCAD.
  Core Console reopened the ObjectDBX output and found both lines. The
  ObjectDBX trial also reported `0xc0000005` and AutoCAD could be closed
  normally. A normal desktop document went through another save path.
- Native Windows and Wine both reported `System.NotImplementedException`
  (`0x80004001`) in the `Acmgd` code during `SAVEAS` on .NET 10.0.15.
  Windows completed the command. Wine reported `0xc0000409` on the
  exception thread. The Windows capture also saw `saved.cloudinfo`
  absent and proceeded to finish the save.
- Wine's relay showed `ucrtbase.__CxxQueryExceptionSize` returning 16
  during saving on the failing thread. The C++ exception registration
  helpers ran on that thread. The Windows 10 x64 size probe returned 32
  from both `ucrtbase.dll` and `vcruntime140.dll`. Wine uses a frame
  record of four pointers for registration, occupying 32 bytes on x64.
  The x64 candidate returns the size of that record.

| AutoCAD 2027 x64, local DWG and `FILEDIA=0` | Size during save | Command outcome |
| --- | --- | --- |
| Baseline, full 11.22 series plus the MSXML3 profile patch | 16 bytes | Wrote an `AC1032` DWG, then `0xc0000409` before command completion |
| Same reference with the x64 UCRT candidate | 32 bytes | `save_target_complete` and `:vlr-commandEnded`, launcher exit 0 |

The matched UCRT DLLs were built from `aeb7a59` with the same toolchain.
Both runs loaded .NET 10.0.15. This confirms the original desktop Save As
failure and its correction in the tested configuration.
[DLL build](https://github.com/Harvi654/winum/actions/runs/44835953469) · [A/B result](https://github.com/Harvi654/winum/commit/d108da9)

### Earlier comparisons and what they established

| Comparison | Result |
| --- | --- |
| Desktop Open with DWG 2004 and 2018 controls | Both reproduced the fail-fast. ActiveX `Documents.Open` reproduced it without the file dialog. |
| ObjectDBX, Core Console, and Inventor 2027 | ObjectDBX and Core Console could read the test DWG and write a file with an added line. Inventor exported an `AC1032` DWG and closed normally. The desktop AutoCAD document workflow remained the failing case. |
| Existing registry data | The Windows trace and Wine prefix comparison had one Autodesk-specific difference, Drawing Recovery `LoggedFileCount`. Wine read this value before `SAVEAS` and did not read it during the failing save window. |
| File rename and shell history | The filtered relay showed three successful `FileRenameInformation` returns. The failure persisted with recent-file handling disabled, which also removed the observed ShellLink `IPersistFile::SaveCompleted` call from the trial. |
| Wine COM DLL comparisons | Changing the built-in `combase` or `oleaut32` variant separately did not change the failure. The limited COM relay found no matching COM events between the rename request and fail-fast. The Windows DLL substitution trials stopped during startup and gave no Open or Save As result. |
| .NET exception capture | EventPipe summaries were partial. The AutoCAD observer, with its self-test passing, captured `System.NotImplementedException` in `AcShareFileData` on the fault thread. The Windows run demonstrated that this exception could occur during a successful save. |

### Why Wine returned 16

Wine added the x64 query in 2012 with `sizeof(cxx_exception_type)`.
On x64 that is the size of the descriptor containing four 32-bit
fields. In 2016 the registration helper gained its separate frame
record. A 2024 refactor moved the existing size expression into shared
code. The public history gives no compatibility reason for keeping 16
for the x64 UCRT contract. The measured Windows result and the paired
AutoCAD test support treating it as an inherited mismatch.
[2012 x64 implementation](https://github.com/wine-mirror/wine/commit/881374ee962bd73ba2df71b678983baa0a88610d) · [2016 registration](https://github.com/wine-mirror/wine/commit/11ccffea08f993aaf94aa1b2a36dd3594e5a9d43) · [2024 refactor](https://github.com/wine-mirror/wine/commit/e5e52a9a9fbc1c552613a8144a608d83489b67bf)

Independent review confirmed the x86-64 UCRT scope. Candidate v2
explicitly excludes ARM64EC and retains the tested x64 behavior. The
new UCRT test asserts the native Windows x64 result of 32. CI built the
two variants of UCRT from Wine 11.22 for x86-64 and i386 and ran all eight
UCRT test units per architecture on each variant. The size assertion
failed on the baseline and passed on the candidate, with zero new
failures. The Windows MEASURE bundle runs in both architectures so the
i686 contract can be recorded before promotion.
[Winum candidate and test instructions](https://github.com/Harvi654/winum/tree/ca81d7d/patches/candidates/ucrtbase-cxx-exception-size) · [Build and tests](https://github.com/Harvi654/winum/actions/runs/44905557665)

### Filename editing and profile

- Shell32 autocomplete v2 moves enumeration into small timer batches.
  In the paired AutoCAD typing test the baseline froze, while v2 let
  the maintainer type, cancel, and keep drawing. Windows measured the
  provider on another STA. V2 keeps it on the edit STA to preserve COM
  ownership. That deviation is recorded in winum.
  [Autocomplete evidence and known deviation](https://github.com/Harvi654/winum/blob/54011be/docs/patches/shell32-autocomplete-responsive.md)
- The MSXML3 same-node fix from winum PR #4 was tested on a copy of the
  freshly installed AutoCAD prefix. `Profile.aws` grew from 25,501 to
  49,311 bytes on the first start, then stayed at 49,311 bytes across
  the next two starts. The resulting XML was valid and contained one
  `acapdata` element. The already affected prefix remained a separate
  case. The later AutoCAD test runtime retained this profile fix.
  [MSXML3 PR #4](https://github.com/Harvi654/winum/pull/4)

### Resume the combined test

The latest winum 11.22-1 series has 66 patches. The test copy adds the
MSXML3 profile fix, the measured UCRT change and the tested Shell32 v2
DLLs. Use `prepare-autocad-combined-dialog.sh` from winum on the
successful CRT work directory and the Shell32 v2 artifact. The script
stages a copy on NVMe and records the components in `COMBINED-BUILDINFO`.
Launch `candidate open-1` with the prepared prefix. With `FILEDIA=1`,
open a copy of the earlier one-line drawing, type a fresh name in the
Save As dialog, add a second line and use `QSAVE`. Close and reopen the
DWG in the desktop dialog and verify both lines are present.
[Combined setup](https://github.com/Harvi654/winum/commit/54011be) · [Shell32 v2 artifact](https://github.com/Harvi654/winum/actions/runs/44562084665)

## 2026-11-21: Desktop Licensing Service connection lost after startup

The desktop alert was reproduced during idle use on the combined test
runtime and after 2 minutes and 21 seconds on its aeb7a59 reference
with the original UCRT and Shell32 DLLs. AutoCAD 2027 remained open
for five minutes on Windows 10, where the Service Control Manager
reported AdskLicensingService running as WIN32_OWN_PROCESS.

- On Wine, the licensing process remained present around the alert and
  the AutoCAD TCP connection stayed established. The loopback trace
  showed a 42-byte server segment and a 46-byte client segment about
  every 45 seconds. Two such exchanges occurred after the alert.
  Transport metadata establishes the exchange and leaves the licensing
  result unknown.
- Identity Manager stayed up. The AutoCAD IsLoggedIn and IsLoginValid
  requests both succeeded about 11 seconds before the marker. The
  validity request returned true in about 84 ms. The 3-second and
  15-second values in its log were configured wait limits.
- The alert was created in acad.exe through TaskDialogIndirect.
  A snapshot of the dialog stack ended in the Common Controls modal loop.
  The return address from the entry trace had no module match in the
  captured process map.
- The normal launcher starts AdskLicensingService.exe directly.
  A paired launch through the installed Service Control Manager entry
  returned error 1053 after ten seconds in process_send_start_message.
  The service stayed STOPPED and that trial stopped before AutoCAD
  launched. Wine reported services.exe in console session 1.

The next comparison isolates reporting of the manager's session in
process enumeration, the field Go can use for service-mode detection.
First require the registered service to reach RUNNING. Then repeat the
five-minute AutoCAD control. The effects on service startup and the
desktop alert are separate results.
[Winum service-manager candidate](https://github.com/Harvi654/winum/tree/d3a6c2e/patches/candidates/server-services-session-report)

The session-reporting candidate allowed the registered service to reach
RUNNING. The dispatcher call followed the SCM start message by about
47 ms. Connection Lost still appeared around 2 minutes and 20 seconds.
A Windows VM AutoCAD session was also open in that run. The follow-up
starts the same candidate with the VM session closed and captures only
the licensing service's Wine signals around the alert. The report
includes the SCM state, method names and numeric status codes.
[Service diagnostic script](https://github.com/Harvi654/winum/blob/ec0bc6e/scripts/trace-autocad-licensing-service.sh)

The service trace found RUNNING both at the dialog and after the capture.
The selected WinSock status 0xc0000120 is STATUS_CANCELLED. No selected
error after the marker or service log entry around it identified the
cause. The next diagnostic captures the actual caller at the entry to
the task dialog, before it enters the modal loop. The diagnostic passed
a simulated dialog test in Actions. [Build](https://github.com/Harvi654/winum/actions/runs/44919240519)

The launcher explicitly starts Identity Manager, the licensing server,
and acad.exe. In the SCM experiment, sc start replaces the direct
licensing-server launch. The separate Access process was installed by
the AutoCAD plan and was observed starting with the prefix. The older
Windows startup capture saw Genuine Service invoke the licensing
helper's list command. That startup evidence leaves its role at the
delayed dialog open. The component observer records configured service
startup and observed process changes in the same run as the dialog
entry trace. [Observer](https://github.com/Harvi654/winum/blob/d1ffac6/scripts/observe-autocad-components.py)

## 2026-11-21: Access and ODIS in the test prefix

Access offers product updates. ODIS is Autodesk's installation engine.
The shared installer reads ODIS image manifests and can apply downloaded
Autodesk packages directly. AutoCAD 2027 used different dependency
names for the two packages. The installer candidate matches the exact
`AdAccess-installer.exe` and `AdODIS-installer.exe` filenames so the
default plan skips both. Existing prefixes retain installed packages.
The original 2026-11-13 InstallBuilder result is recorded above.
[Installer candidate](https://github.com/Harvi654/Autodesk-Inventor-for-Linux/tree/autocad-no-access-odis)

For a comparison, close AutoCAD and let the SCM trace launcher finish.
Run `scripts/prepare-no-access-odis-test.sh SCM_TEST_DIRECTORY` to copy
the prefix beside the original and hold its `AdODIS` program directory
outside the copy's `drive_c`. Run the same service trace and component
observer with the printed path. Use the same wine build and confirm
`AdskLicensingService` reaches `RUNNING`. Record whether the dialog
appears within five minutes and whether the observer still sees an Access
or ODIS process. An observed updater process means the comparison needs
another look at its registered path. The script was checked with a
synthetic prefix before the AutoCAD run.

In the AutoCAD run with `AdODIS` held aside, the marker came about 143
seconds after the launcher announced the AutoCAD log. The earlier run
with Access showed the alert after about 140 seconds. None of the known
Access, ODIS or Genuine Service executables appeared in 195 process
samples taken at one-second intervals. The licensing process and
Identity Manager remained present through the marker. The SCM reported
AdskLicensingService `RUNNING` at the marker and at the capture cutoff.

The timeout and disconnection entries selected from the service log
occurred about 44 seconds after the marker. The selected WinSock
cancellations occurred earlier in startup. The available records leave
the trigger of the alert unknown. The alert can occur with the updater
process absent and the registered licensing service running. Next,
capture the caller at entry to the dialog in a clone of this test prefix.
[Diagnostic build](https://github.com/Harvi654/winum/actions/runs/44919240519)

Genuine Service is Autodesk's authenticity check. Inventor's separate
Genuine Service installation test stopped at the `killBeacon` action,
which loads Windows PowerShell on Windows. Its role in AutoCAD's alert
remains open. The component observer can show whether it is configured
and running on the test prefix. [Inventor installation measurements](https://github.com/Harvi654/Autodesk-Inventor-for-Linux/blob/18a9981/docs/installer-completeness-review.md#on-purpose-decide-or-document)

### Dialog entry in the prefix without Access and ODIS

The mark came about 144 seconds after the launcher announced the AutoCAD
log. The entry trace captured the precise Connection Lost dialog inside
AutoCAD. Frames 4 through 8 belong to `acad.exe`, and frames 9 through 15
belong to `accore.dll`. The direct caller and the first four captured
frames are executable mapped memory (`MEM_MAPPED`, `PAGE_EXECUTE_READ`)
with no name from the module lookup. The stack identifies the display
path. The event that triggered it remains unknown.

AdskLicensingService remained `RUNNING` through the capture. This run
yielded zero parsed service log entries near the marker. The earlier
post-marker timeout is still uncorrelated with the dialog. Before taking
another trace, inspect the existing client-side Identity Manager and
licensing SDK logs alongside the service log. Run
`python3 docs/archive/autocad-tools/licensing-client-window.py TRACE_DIRECTORY`
with the existing trace directory beside `candidate-prefix`. The summary
reports allowlisted event names, relative times and counts near the
terminal marker. For timestamps without a time zone it uses the closer
of the marker's local offset and UTC. Empty output counts can reflect
missing files, sparse logging or unrecognized timestamps.

The client summary recorded an AutoCAD `IsLoginValid` response of true
10.79 seconds before Enter. Identity Manager handled a licensing agent
`HeartBeat` around 9.95 seconds before Enter. The log records request
completion for that heartbeat. Disconnect messages for AutoCAD and the
licensing agent followed 5.79 and 4.95 seconds before Enter, respectively.
The original report measures these intervals against the user's marker.

The extended summary estimates the dialog's entry time from the Wine
debug tick and the Linux boot clock. It reports each event's relative
time to that entry when the recording is from the current boot and the
timestamp fits the run. The estimate assumes a stable realtime clock.
This comparison can establish ordering and can be performed against the
existing trace. Events close to the estimated entry may be ambiguous.

The dialog entry was estimated at 3.28 seconds before Enter. Relative to
that estimate, the successful `IsLoginValid` response preceded the dialog
by 7.52 seconds. Identity Manager finished handling the licensing agent's
heartbeat 6.67 seconds before the dialog. The two disconnects preceded
it by 2.51 and 1.67 seconds. For each, Identity Manager recorded
`end of file` at disconnection. Both disconnects came about five seconds
after the preceding completed request by the corresponding client. An
idle close is plausible. The reported lines leave the reason open and
do not identify each connection. The local `--identity-history`
option checks for earlier instances of the same events in this run. It
counts distinct timestamps for the selected log messages from the AutoCAD
launch and displays the final ten seconds relative to the estimated
dialog entry. If that estimate is unavailable, the reference is Enter.

The history found 14 earlier `end of file` timestamps. Four consecutive
licensing agent heartbeats completed about 30 seconds apart. A disconnect
was logged five seconds after each, including the last heartbeat. AutoCAD
also completed subsequent sign-in checks after the earlier disconnects.
This makes the observed Identity Manager disconnects a weak explanation
for the dialog. The licensing SDK's own result around the alert remains
unknown.

Repeat one run with `ADLSDK_LOG_LEVEL=T` on the existing diagnostic copy.
Use `licensing-client-window.py TRACE_DIRECTORY --sdk-trace` to summarize
SDK log files updated since launch. The report counts parsed timestamps
and includes allowlisted events up to the dialog estimate. If the estimate
is unavailable, it ends at the terminal marker. The SDK setting was used
in the earlier startup measurements in this record.

The SDK trace run reproduced the same dialog stack. The service stayed
`RUNNING`. The SDK summary found two updated files and 200 timestamped
entries from launch to the estimated dialog entry, 184 of which matched
the filter. The last selected SDK entry was about 112 seconds before
the dialog. It reported a source location with no selected failure.
The aggregate counts include entries the event filter skipped, so the
last selected record cannot establish when SDK logging stopped.

The per-file `sdk_activity` lines count every parseable timestamp in the
last 30 seconds before the dialog and the first 15 seconds after it. They
also show the last timestamp before the dialog. This checks the saved
logs without repeating the run. If the files have no timestamps around
the alert, compare the logging cadence with a healthy Windows session
using the same SDK log level before treating a quiet log as a symptom.

Both Wine SDK files had zero recognized timestamps in those windows.
Their last timestamps preceded the dialog by 118.96 and 111.68 seconds.
The dialog occurred about 139 seconds after the launch log timestamp, so
the SDK entries stopped about 20 and 27 seconds into the run.

The native Windows control uses the same product release and a healthy
signed-in session. Close the Wine session and any existing AutoCAD process
in the Windows VM. Copy `docs/archive/autocad-tools/licensing-sdk-windows.ps1` to
the VM and run it in Windows PowerShell. It launches AutoCAD with
`ADLSDK_LOG_LEVEL=T`. Open a blank drawing and wait for the five-minute
prompt. Record whether the dialog appeared, close AutoCAD, then let the
script read the logs. Pass `-Acad` with the executable's path for an
installation outside the standard directory.

The report gives the last recognized timestamp for each recently updated
SDK file and the count between 109 and 154 seconds after launch. That
interval corresponds to the window used on Wine. The control reports
counts and relative times. The original logs stay in the VM.

The native Windows control ran for 300.04 seconds. AutoCAD was still open
at the cutoff, the licensing service was `Running`, and the user reported
no Connection Lost dialog. The two SDK logs recorded their last in-run
timestamps at 13.62 and 22.29 seconds. Both had zero entries between 109
and 154 seconds. An early quiet period in the SDK logs therefore occurs
in a healthy run as well as in the Wine reproduction. No recorded SDK
error explains the dialog.

The earlier Save As file comparison covered the AutoCAD program folder.
The active licensing service and Identity Manager live in separate
directories. Their file versions and hashes have yet to be matched for
this Windows control and the latest Wine reproduction. Comparing the
installed executables can be done offline with AutoCAD closed. Use the
service executable path from the native SCM registration and the
`Current` paths reported by the Wine reproduction.

The SHA-256 checks differed for both `AdskLicensingService.exe` and
`AdskIdentityManager.exe`. That establishes a binary difference. The file
versions and the cause of the dialog remain unknown. The Windows control
VM also has Inventor. On Windows, AutoCAD and Inventor use the shared
Desktop Licensing Service and Identity Manager, both of which Autodesk
updates separately. Autodesk documents that an Inventor update within the
same release year leaves shared components unchanged. The VM's install
history does not establish which operation put those binaries in place.
[Autodesk licensing components](https://www.autodesk.com/support/technical/article/caas/sfdcarticles/sfdcarticles/Is-there-a-way-reinstalling-Autodesk-Licensing-Programs-only.html)
[Autodesk shared component updates](https://www.autodesk.com/support/technical/article/caas/sfdcarticles/sfdcarticles/Question-on-Consequences-of-Updating-Common-Components-for-Autodesk-products.html)

Record the file version metadata for the Windows executables and the
version folders selected by `Current` in the Wine trace prefix. Compare
the results before choosing a version for a controlled trial. Use a copy
of the prefix and an official Autodesk installer for a component trial.

The Windows Identity Manager executable reports `1.19.2.0` and Wine's
`Current` points to `1.16.5.1`. Windows reports `12.13.1.1537` as the
licensing service executable's file version. The Wine directory
`16.0.3.14414` is an Autodesk licensing installer release number.
Ranking those two licensing numbers would mix different fields.
[Autodesk licensing release notes](https://www.autodesk.com/support/technical/article/caas/tsarticles/ts/6jWlafu6rb46GKeh4N2ssk.html)

Test the Identity Manager difference first. Autodesk provides the UCT
update for desktop products and a separate standalone installer in its
Fusion instructions. The staged Wine experiment uses the standalone
package so the candidate can be tested with AdODIS held aside. The script
pins the official package, copies the existing dialog trace prefix, and
checks that the resulting `AdskIdentityManager.exe` has the reference VM
hash. It checks the active licensing package's files against the source
copy, including the agent and its on-disk SSO plug-in. It also checks for
the AdODIS program directory before handing the candidate to the original
SCM trace. The staging checks passed with a synthetic prefix and a mock
installer. The vendor installation under Wine is pending.
[Autodesk Identity Manager update](https://www.autodesk.com/support/technical/article/caas/tsarticles/ts/7zbgTemIhA3ltRs4eACL0g.html)

The first attempt verified the package checksum and then displayed
"Installer payload initialization failed" when launched from outside the
prefix. AutoCAD did not start. Earlier Autodesk InstallBuilder tests in
this record showed the same message from the image drive and succeeded
from `C:\\`. The retry stages the same verified EXE at the root of a
fresh test `C:\\` and launches it by its Windows path. Pass the previously
downloaded installer as the optional second argument to reuse it. The
copy, Windows path, and verification checks passed with the simulated
installer. The result with the real installer remains pending.

The real installer progressed through payload extraction from `C:\\`
and displayed its completion page, but reported a failed post-install
`mklink /J` for Identity Manager's `Current` directory and returned
failure. The `--resume SOURCE_TEST_DIRECTORY IDENTITY_TEST_COPY` mode
checks the staged package and the installed `1.19.2.0` executable in the
existing copy. If the executable matches the VM and the licensing files
match the source, it saves the unusable or stale `Current` path and links
`Current` to the verified version folder. The relative symlink follows
the approach used by the prefix setup for Autodesk junctions. The resume
path was checked with a simulated post-install failure and a hash
mismatch.

The real resume verified Identity Manager `1.19.2.0` against the Windows
executable and confirmed that the active licensing package files matched
the source prefix. Identity Manager reported ready after two seconds.
AutoCAD reproduced Connection Lost with the same named stack frames.
The service remained `RUNNING` at the dialog marker and at the end of
the capture. The dialog entry followed the first service startup trace
entry by about 139 seconds. Matching the Identity Manager executable
alone did not fix the alert. The existing agent and its on-disk plug-in
were retained for this comparison.

Next, identify the Windows licensing package by resolving the version
directory for the SCM-registered executable. Use the installer registry
entry as supporting evidence if the executable path uses an unresolved
`Current` junction. Record the executable file version separately from
the package version before selecting a matching Autodesk installer.

The Windows SCM path resolves to licensing package `17.0.0.16519`. Its
service executable reports file version `12.13.1.1537`. The Wine control
uses licensing package `16.0.3.14414`. Autodesk's September 2026 notes for
`17.0.0.16519` report fixing intermittent repeated connection errors at
product launch. The alert here occurs about two minutes into the run, so
the release note alone does not establish a fix for this case.
[Autodesk licensing release notes](https://www.autodesk.com/support/technical/article/caas/tsarticles/ts/6jWlafu6rb46GKeh4N2ssk.html)

Run `scripts/prepare-licensing-version-test.sh MATCHED_IDENTITY_TEST_DIRECTORY`
against the completed Identity Manager trial. The script creates a copy,
verifies the official Windows ZIP for `17.0.0.16519` and runs the Autodesk
installer from the test `C:` drive. It checks the service executable hash
against the VM, verifies the Identity Manager executable again, and checks
the SCM-registered path. The normal SCM/dialog trace then measures the
result. The preparation checks were exercised on a synthetic prefix,
including an installer error and a stale SCM path. The real upgrade and
AutoCAD run are pending.

The installer displayed "Installation completed" and remained open. The
user stopped Wine for that copy. The original preparation waits for the
installer's exit, so this attempt produced no AutoCAD result. Use
`--resume SOURCE_TEST_DIRECTORY LICENSING_TEST_COPY` to verify the saved
archive and reuse the copy. Resume checks the executable hashes and the
SCM path. If SCM uses the `Current` alias and the link is stale, resume
requires the installer to have recorded the new package in `version.ini`
before repairing the link. The simulated tests covered an interrupted
install, an incomplete version selection and a stale SCM registration.

The resumed check verified the downloaded archive and matched the two
installed executables against the VM. The SCM uses the `Current` alias,
but neither that alias nor `version.ini` selected the new package. The
trial stopped before launching AutoCAD. This proves the files were
unpacked and leaves the update's final registration steps unresolved.

Use `--retry-installer SOURCE_TEST_DIRECTORY LICENSING_TEST_COPY` to run
the verified installer once in the existing copy with its unattended
options. The retry saves separate output and has a four-minute timeout.
The normal verification gates apply before the SCM trial starts.
[Autodesk unattended installation](https://www.autodesk.com/support/technical/article/caas/sfdcarticles/sfdcarticles/How-install-the-AdskLicensing-component-silently.html)

The unattended retry hit the four-minute timeout and returned `124` from
the shell timeout wrapper. This round ends without a matched AutoCAD run.
The prior check confirmed the deployed executables. The last confirmed
blocker is selection of the active licensing package. The exact installer
phase at the timeout is unknown. Check the saved retry log and
`AdskLicensing-install.log` under the test prefix's user Temp directory
for a junction step, service startup, dependency setup or an installer
error code. Share only those markers and counts. A readback with
`--resume` can reuse the same test copy if the existing package selection
and SCM checks pass after the timeout. The readback runs no installer.

The post-timeout readback again matched the two executables. The package
selection was still stale. The filtered retry log contained 75 bytes and
showed none of the selected phase markers. Further installer retries
were stopped at this point. The `--select-for-test` option runs a separate
comparison with the matching, already deployed service. It backs up the
version-selection files in the disposable copy and selects `17.0.0.16519`
using the same `version.ini` and relative links as the Inventor installer
uses for junction recovery. It requires an existing SCM entry that points
to `Current` or the verified version path. It records `manual_test` in the
manifest. The resulting run measures the manually selected service in
Wine. Completion of the original vendor update remains unverified.

The manual `17.0.0.16519` selection matched both Windows executable
hashes. SCM started the selected service and it remained `RUNNING` when
the dialog appeared and at the end of capture. The same AutoCAD dialog
stack appeared about 137 seconds after the first service startup trace.
The selected service log timeouts, disconnection and error markers came
after the terminal marker. This run used the manually selected package
and leaves the trigger of the alert unresolved.

The next trace moves to the AutoCAD client's side of the local socket.
Use the same test copy and enable the optional Winsock relay in winum's
SCM trace. Compare connect, reads, writes and close results on sockets
associated with the service listener. The dialog entry supplies the
reference time. This can distinguish a client-visible transport event
from a run where the tracked socket continued to carry data. The result
does not identify the meaning of the licensing messages on that socket.

## 2026-11-21 client Winsock relay

The run used the disposable prefix with the manually selected licensing
package and the matching Identity Manager executable. The service was
`RUNNING` when the dialog appeared and at the end of capture. The
relay matched five client sockets to the service listener. Four closed
112 to 120 seconds before the dialog.

The remaining tracked socket completed a read 30.635 seconds before
the dialog and a write 30.615 seconds before it. In the final 15
seconds, 743 reads returned `STATUS_DEVICE_NOT_READY`, which Wine's
Winsock exposes as `WSAEWOULDBLOCK`. The same socket completed a read
14.367 seconds after the dialog and a write 14.388 seconds after it. The
last reads on either side of the dialog were 45.002 seconds apart. The
corresponding writes were 45.003 seconds apart. There was no observed
close or end-of-stream on this socket around the dialog.

The alert occurred while this transport was still usable. The relay
measures successful byte transfers and socket status. The meaning of the
data and the condition that led AutoCAD to open the dialog remain
unknown. Read back the spacing between successful transfers from the
saved relay before taking another capture. Earlier gaps on the same
socket show whether the interval that straddled the alert was unusual.

## 2026-11-22 cross-thread timer cancellation

With a restored sign-in, AutoCAD called `KillTimer(NULL, id)` from a
different thread 1.055 seconds after creating a 120-second timer. The
Wine call returned false. The timer was delivered after 120.000 seconds,
and Connection Lost appeared 459 ms later. The Windows API capture
showed the corresponding cancellation succeed across threads after
507 ms. An earlier trace filter required both calls to come from the
same thread and missed the cancellation attempt.

A standalone Win32 probe confirmed the difference. Windows 10 x64
assigned distinct IDs to two live windowless timers and preserved the
caller's own timer when the target was cancelled. Wine assigned the same
ID to both and cancelled the caller's timer. When the caller had no
timer of its own, Wine returned `ERROR_INVALID_PARAMETER`. The candidate
makes these identifiers and cancellation process-wide and keeps timer
delivery on the creating thread. The paired CI probe reproduced the
baseline failures and passed on the candidate for x64 and i686.
[Winum candidate](https://github.com/Harvi654/winum/commit/25898c2) · [CI comparison](https://github.com/Harvi654/winum/actions/runs/45042604192)

The maintainer tested the candidate wineserver in a separate copy of the
combined runtime with the same AutoCAD prefix and the Shell32 and UCRT
fixes. AutoCAD ran without Connection Lost during the reported initial
16-minute interval and the following 10-minute interval. The maintainer
confirmed that the account remained signed in after restarting AutoCAD.
The same trial passed `OPEN`, `SAVE`, `SAVEAS` and opening an existing
DWG. This validates the reported AutoCAD restart and drawing workflows
on the candidate. The full Wine test suites and the shared-runtime
Inventor smoke test are still pending.

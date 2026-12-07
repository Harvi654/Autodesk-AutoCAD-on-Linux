# DXVK and vkd3d-proton in AutoCAD: investigation

Started 2026-12-07. AutoCAD keeps Wine's own Direct3D (no DXVK, no
vkd3d-proton) until this is understood; see
[autocad-2027-status.md](autocad-2027-status.md), 2026-11-25. This page
holds the hypotheses, the runs and their results, one round at a time.

> [!IMPORTANT]
> **Found 2026-12-07 (rounds 1-2h below).** With DirectX 12 and
> vkd3d-proton, AutoCAD's orbit, ViewCube, dynamic input and save work
> once two Wine DLLs are not Wine's own: `concrt140` (Wine's builtin
> has `Concurrency::details::_TaskCollection` only as a stub) and the
> `D3DCOMPILER_47.dll` that `acad.exe` loads from `system32` (Wine's
> `D3DGetBlobPart` does not return `D3D_BLOB_ROOT_SIGNATURE`). vkd3d-proton
> 3.0.1-winum-1 itself needs no change. The DirectX 11 "missing overlays"
> of 2026-11-25 were caused by disabling `d3d12`, not by DXVK. See
> [Cause](#cause) and [What follows](#what-follows).

## The two symptoms (2026-11-25, AMD RX 9060 XT)

| Setup | 3D orbit (Shift + middle button) | ViewCube, dynamic input dimensions |
|---|---|---|
| Wine's own Direct3D | works | shown |
| DXVK 2.7.1, `d3d12` disabled (DirectX 11) | no crash, but no orbit cursor or gizmo | not drawn |
| vkd3d-proton 3.0.1-winum-1, GRAPHICSCONFIG "Virtual Device: DirectX 12" | freezes, then `FATAL ERROR: Unhandled 80000100h Exception` | - |

The AutoCAD log showed no vkd3d-proton or Wine error around the crash.
Both are probably one question seen twice: what AutoCAD draws **on top
of** the 3D view (ViewCube, dynamic input, the orbit cursor and gizmo),
and how.

## Hypotheses

**H1 - the overlays are drawn by another API on the same surfaces.**
Overlays and text in Windows programs are often drawn with Direct2D or
DirectComposition onto the Direct3D swapchain or a DXGI surface
(`CreateDxgiSurfaceRenderTarget`), or with Direct3D 11 on top of 12
(D3D11On12). Wine's `d2d1` and `dcomp` work with Wine's own Direct3D;
with DXVK's `d3d11`/`dxgi` they get surfaces they do not know. A report
on wine-devel describes exactly this: a program combining GDI with a
swapchain through DirectComposition draws with Wine's DLLs and stops
drawing once DXVK's `dxgi`/`d3d11` replace them
(["DXVK + DComp causes graphics rendering to fail"](https://list.winehq.org/archives/list/wine-devel@list.winehq.org/thread/QVJ5EIE2GJCGVD5RHO5T7MNMTSIBVZAV)).
Fits the DirectX 11 symptom (nothing on top is drawn).

**H2 - with DirectX 12, orbit starts a path that hangs.** Either the GPU
(device lost: a command that never finishes) or the CPU (a deadlock or a
wait that never returns, e.g. D3D11On12 or a fence). `80000100h` is not a
standard Windows status code; it may be AutoCAD's own code for a
graphics failure. Which of the two is cheap to tell apart (round 2).

## How the runs are set up

- AutoCAD is installed and started by the core in the Inventor
  repository (`~/inventor-on-linux`, v0.5.0):
  `scripts/launch.sh --product autocad`. Wine is winum-11.23-1
  (`~/.local/share/inventor-on-linux/winum-11.23-1-x86_64`). The
  maintainer's AutoCAD prefix is `/mnt/nvme/acad-release-fresh` (a second
  disk, Btrfs); the runs used one copy of it, `/mnt/nvme/acad-gfx`. Its
  profile (`scripts/profiles/autocad.json`) has `dxvk` and `vkd3d_proton`
  false and `d3dcompiler_47` `native,builtin`.
- The launcher takes `INV_PREFIX` and `INV_LOGDIR` from the environment,
  keeps `WINEDLLOVERRIDES` from it (it only adds `msquic=`), and runs the
  migrations at start - in a copy they are already done, so they change
  no overrides.
- **Where the copy goes:** on the same file system as the prefix it is
  made from, so that `cp -a --reflink=always` is instant on Btrfs (a full
  copy is about 8 GB). On 2026-12-07:
  `cp -a --reflink=always /mnt/nvme/acad-release-fresh /mnt/nvme/acad-gfx`.
  (The first version of this page named `~/.wine-autocad2027` and advised
  against `acad-release-fresh`; both were wrong for this machine.)
- **Sign-in:** Autodesk's sign-in renews its token while AutoCAD runs, so
  an older copy loses it (on 2026-12-06 a new copy of an older Inventor
  prefix ended with "Licensing Error"). Copy from the prefix that signed
  in last, and use **one copy for both rounds**. On "Licensing Error":
  nothing is worked around - Quit, and make a new copy of the current
  prefix.
- Send filtered output only. Paths under `C:\users\<name>` are masked
  before sending (the `sed` at the end of each filter).

## Round 1 - DirectX 11 with DXVK: which DLLs draw the overlays

The commands in rounds 1 and 2 are the plan as written before the runs;
the runs themselves used `INV_PREFIX=/mnt/nvme/acad-gfx` and one log
folder per round (`~/acad-gfx/round1`, `round1b`, ...). What was run and
seen is under [Results](#results).

This reproduces 2026-11-25's "DXVK, `d3d12` disabled": without the
`WINEDLLOVERRIDES` line Wine's own `d3d12` stays, and AutoCAD could choose
DirectX 12 through it with DXVK's DXGI - a different combination.

```bash
export INV_PRODUCT=autocad
export INV_PREFIX=/mnt/nvme/acad-gfx
export INV_LOGDIR="$HOME/acad-gfx/round1"
test ! -e "$INV_PREFIX" && cp -a --reflink=always -- /mnt/nvme/acad-release-fresh "$INV_PREFIX"
mkdir -p "$INV_LOGDIR"
cd "$HOME/inventor-on-linux"
bash -c 'source scripts/lib/common.sh && profile_load && install_dxvk'
export WINEDLLOVERRIDES='d3d12,d3d12core='
export DXVK_LOG_LEVEL=info
export WINEDEBUG='+loaddll,err+d2d,fixme+d2d,err+dcomp,fixme+dcomp,err+dxgi,fixme+dxgi'
bash scripts/launch.sh --product autocad
```

In AutoCAD: check `GRAPHICSCONFIG` (it must say DirectX 11), open a
drawing, move the mouse over the ViewCube, draw a line with dynamic input
on, try Shift + middle button. Close AutoCAD. Then send only this:

```bash
grep -h -o -E 'Loaded L"[^"]*(d2d1|dcomp|d3d11on12|d3d10|d3d11|dxgi|d3d12|dwrite)[^"]*"( at [0-9A-F]+)?: (native|builtin)' "$INV_LOGDIR"/*.log | sed -E 's/ at [0-9A-F]+//; s/users\\\\[^\\\\]+/users\\\\USER/g' | sort | uniq -c
grep -h -E '(err|fixme):(d2d|dcomp|dxgi)' "$INV_LOGDIR"/*.log | sed -E 's/^[0-9a-f:.]*//; s/users\\\\[^\\\\]+/users\\\\USER/g' | sort | uniq -c | sort -rn | head -20
```

Reading: `d2d1`/`dcomp`/`d3d11on12` loaded and errors or fixmes from
them → H1, and the next step is a synthetic reproducer (a D3D11
swapchain with a Direct2D render target on its back buffer) under Wine's
DLLs and under DXVK. Nothing of the kind loaded → H1 is wrong; look at
layered windows and GDI instead (`+win`).

## Round 2 - DirectX 12 with vkd3d-proton: GPU or CPU

The same copy. No `WINEDLLOVERRIDES` line here: `install_vkd3d` sets
`d3d12` native in the registry. In AutoCAD switch `GRAPHICSCONFIG` to
DirectX 12 and restart AutoCAD before the test. `+seh` writes many lines
for AutoCAD: the log can reach hundreds of MB.

```bash
export INV_PRODUCT=autocad
export INV_PREFIX=/mnt/nvme/acad-gfx
export INV_LOGDIR="$HOME/acad-gfx/round2"
mkdir -p "$INV_LOGDIR"
cd "$HOME/inventor-on-linux"
bash -c 'source scripts/lib/common.sh && profile_load && install_vkd3d'
unset WINEDLLOVERRIDES
export VKD3D_DEBUG=warn
export DXVK_LOG_LEVEL=info
export WINEDEBUG='+loaddll,+seh,err+d3d12'
bash scripts/launch.sh --product autocad
```

Start orbit. **While AutoCAD is frozen**, in a second terminal:

```bash
top -b -n 1 -H | grep -i -E 'acad|wine' | head -8
sudo dmesg | tail -20 | grep -i -E 'amdgpu|gpu|ring|timeout|reset'
```

Then, after the crash:

```bash
grep -h -i -E 'device_lost|is lost|0x887a0005|0x887a0006|err:vkd3d|err:d3d12' "$INV_LOGDIR"/*.log | sort | uniq -c | head
grep -h -o -E 'Loaded L"[^"]*(d3d11on12|d3d11|d2d1|dcomp)[^"]*"' "$INV_LOGDIR"/*.log | sed -E 's/users\\\\[^\\\\]+/users\\\\USER/g' | sort -u
grep -h -E 'seh:.*(80000100|code=)' "$INV_LOGDIR"/*.log | tail -5
```

Reading:
- `amdgpu` ring timeout / reset in `dmesg`, or "device lost" in the log
  → **GPU hang**. Next: a vkd3d-proton build with breadcrumbs
  (`VKD3D_CONFIG=breadcrumbs`, only in debug builds; it names the last
  command the GPU finished) and `VKD3D_CONFIG=single_queue`, built in
  winum CI like the other vkd3d-proton test runs.
- A thread at 100 % CPU → a loop; all threads near 0 % with no GPU
  error → a **deadlock or endless wait**. Next: a backtrace of all
  threads while frozen (`winedbg`), looking for D3D11On12, fences or
  `WaitForSingleObject` in `d3d12`/`dxgi`.
- `d3d11on12` loaded → H1 and H2 meet: AutoCAD draws its overlays with
  Direct3D 11 on 12 (DXVK's implementation on vkd3d-proton).

## Windows comparison (when needed)

Not in the offline VM: it has no GPU (AutoCAD would run on WARP / the
basic adapter), and AutoCAD needs a sign-in, which does not belong in an
offline snapshot. Use the maintainer's dual-boot Windows 10 on the same
machine (RX 9060 XT, AMD driver 32.0.32029.2010, RenderDoc 1.47):
AutoCAD with `GRAPHICSCONFIG` on DirectX 11 and on DirectX 12, whether
orbit works, and which of `d2d1.dll`, `dcomp.dll`, `d3d11on12.dll` the
process loads - Process Monitor filtered to Load Image; only the list of
DLL names comes back. Captures (`.PML`, `.rdc`) stay on Windows.

If the adapter has to be compared, winum's Inventor #59 work already has
a DXGI / D3D12 MEASURE program (`dxgi-d3d12-measure.c`, branch
`test-run/vkd3d-proton-301-vs-signatures`) and Windows / Wine results for
this card (`test-run/vkd3d-proton-301-d3d12-replies`).

## Results

Each entry records: date, Wine build, DXVK 2.7.1 / vkd3d-proton
3.0.1-winum-1, `GRAPHICSCONFIG` (DirectX 11 / 12), GPU and driver (RADV /
Mesa version), what was seen, and the filtered output.

All runs on 2026-12-07: winum-11.23-1, DXVK 2.7.1, vkd3d-proton
3.0.1-winum-1 (pinned `d3d12.dll` `ca19255e...`, `d3d12core.dll`
`abd0ab2a...`), AMD Radeon RX 9060 XT (GFX1200), RADV / Mesa 26.3.1, KDE
Plasma. AutoCAD reports Driver Version 35.0.21025.1024 (DXVK's DXGI; on
Windows the AMD driver is 32.0.32029.2010). Prefix: the copy
`/mnt/nvme/acad-gfx`, signed in, no Licensing Error in any round.

| Round | Setup | GRAPHICSCONFIG | Seen | Key output |
|---|---|---|---|---|
| 1 | DXVK, `WINEDLLOVERRIDES='d3d12,d3d12core='` | DirectX 11 | ViewCube not drawn (only with wined3d), orbit does not start | - |
| 1b | as 1 | DirectX 11 | Shift + middle button shows an AutoCAD error: `acvmtools.crx` could not be loaded | - |
| 1c | as 1, `+loaddll` | DirectX 11 | as 1b | `d3d12.dll` not found: `acvmtools.crx` (ViewCube, NavBar, orbit) imports `d3d12.dll` statically |
| 2a | vkd3d-proton (`d3d12`, `d3d12core` native) | DirectX 12 | ViewCube shown; orbit freezes AutoCAD, then `FATAL ERROR: Unhandled 80000100h Exception` | - |
| 2b | as 2a, `+seh`, `top` while frozen | DirectX 12 | as 2a; CPU idle, no device lost | `80000100` = `EXCEPTION_WINE_STUB`: `concrt140.dll.??0_TaskCollection@details@Concurrency@@QEAA@XZ` |
| 2c | as 2a + `WINEDLLOVERRIDES='concrt140=native,builtin'` | DirectX 12 | orbit goes further, then `Assertion failed! ... vkd3d/command.c line 1006 "index < root_signature->parameter_count"` | `concrt140.dll: native` (system32 and the licensing agent's copy); no stub |
| 2d | as 2c, vkd3d-proton 3.0.1 built locally `debugoptimized`, `enable_trace=true`, `VKD3D_DEBUG=trace` | DirectX 12 | as 2c | last call `SetGraphicsRootConstantBufferView(root_parameter_index 12)` on a root signature serialized with `D3D12SerializeRootSignature` version 1.0, 252 bytes (room for at most 9 parameters) |
| 2e | as 2d, plus a local guard that skips out-of-range root parameters with a warning | DirectX 12 | viewport turns black, AutoCAD freezes, KDE: "Graphics card ... was reset" | guard: index 12 and 10 on 7-parameter root signatures, index 10 / 3 where the parameter is a descriptor table; then `GPUVM fault detected at address 0x00000000` (SQC data), `VK_ERROR_DEVICE_LOST`; 3474 x `fixme:d3dcompiler:check_blob_part Unhandled D3D_BLOB_PART D3D_BLOB_ROOT_SIGNATURE` |
| 2f | as 2e + AutoCAD's own `d3dcompiler_v2\d3dcompiler_47.dll` copied into the copy's `system32`, `d3dcompiler_47=native` | DirectX 12 | **orbit works**, nothing crashes | 0 x `D3D_BLOB_ROOT_SIGNATURE`, guard never triggered |
| 2g | pinned vkd3d-proton again, `concrt140=native,builtin;d3dcompiler_47=native` | DirectX 12 | **orbit, ViewCube, F12, LINE, save and reopen work** | `concrt140`, `D3DCOMPILER_47`, `d3d12core` all native; 0 x assert / device lost / stub |
| 2h | as 2f (local build with the guard) | DirectX 12 | same as 2g, no smoother or slower | guard never triggered |

Notes on the rounds:
- `+loaddll` in 2c showed `C:\windows\system32\D3DCOMPILER_47.dll:
  builtin` loaded **next to** AutoCAD's own
  `AutoCAD 2027\d3dcompiler_v2\d3dcompiler_47.dll: native` (both in the
  `acad.exe` process; the fixme lines come from its main thread). The
  profile's note "AutoCAD brings no d3dcompiler_47.dll in a searched
  folder" is therefore incomplete: AutoCAD loads its own copy by path,
  and something in `acad.exe` also loads one by name.
- The guard (2e, 2h) and the locally built vkd3d-proton were diagnostic
  only and are not used anywhere; the copy has the pinned vkd3d-proton
  back.
- The official vkd3d-proton release builds keep `assert()` (their
  `package-release.sh` runs `meson --buildtype release` without
  `b_ndebug`), so the assert of 2c is the same with upstream's DLLs, and
  `VKD3D_DEBUG=trace` prints nothing with them (`enable_trace` is on only
  in debug builds).

### Windows root signature measurement (2026-12-07)

On offline Windows 10 build 19045.6466, the synthetic shader with an
embedded 48-byte RTS0 section returned `S_OK` and a 92-byte DXBC
containing that section alone. The standalone root signature returned
the original 88-byte DXBC, and a shader without RTS0 returned `E_FAIL`
with a null blob. Flags 1 returned `0x8876086c` with a null blob on all
three inputs. The x86-64 and i686 runs matched. Both could load the
system d3dcompiler_47, while d3dcompiler_43 was unavailable.

The probe used original HLSL in the offline VM. It ran independently
of AutoCAD and the graphics driver. The measured bytes and HRESULTs
are the inputs and expected results of the
[winum candidate test][winum-blob-test]. The strict test passed L1 in
the same offline VM on 2026-12-07. Each architecture ran 24 checks with
zero failures, todos or skips. The candidate selects RTS0 and serializes
it as a standalone DXBC. The [paired winum run][winum-blob-pair] will
check the full build and both d3dcompiler DLL suites before the AutoCAD
smoke test. The targeted x86-64 Wine smoke test already passed all 24
checks with the candidate DLL loaded as builtin.

The paired run finished green on 2026-12-07 (L0 and L2): the full
winum series plus the candidate applied without fuzz and built for both
architectures; of the 20 d3dcompiler_43 / d3dcompiler_47 test units on
x86-64 and i386, only `d3dcompiler_47` `blob` changed, from 4 failures to
0 on each architecture, with no new failure and no new skip.

The maintainer reported on 2026-12-07 that the AutoCAD smoke test (L4)
with the patched builtin `d3dcompiler_47` passed: the patched builtin
DLL works correctly in AutoCAD.

**v2 L4, 2026-12-07** (winum Build Wine run 47797126467,
`winum-11.23-2-x86_64.tar.xz` SHA-256 `067d2317...`: the winum-11.23-1
series plus patch v2, a trial build, not a release; started with
`INV_WINE=system` and its `bin` first in `PATH`):
- AutoCAD 2027.1.1 on the copy `/mnt/nvme/acad-gfx` (Wine's
  `d3dcompiler_47` stub back in `system32`): GRAPHICSCONFIG DirectX 12,
  vkd3d-proton 3.0.1-winum-1 with DXVK 2.7.1's `dxgi` and `d3d11`,
  `WINEDLLOVERRIDES='concrt140=native,builtin'`, RX 9060 XT, RADV / Mesa
  26.3.1. `+loaddll`: `system32\D3DCOMPILER_47.dll: builtin`,
  `concrt140` native; 0 root-signature FIXMEs, asserts, device lost or
  stub exceptions. Orbit, ViewCube, dynamic input (LINE, CIRCLE),
  save/reopen and restart work.
- Inventor 2027 on a copy of its prefix: Graphics Driver DirectX 12. It
  loads its own `Bin\D3DCOMPILER_47.dll` (native), so this shows only
  that v2 changes nothing there; part, assembly, save/reopen and restart
  work.
- Not a graphics problem: during the run the dimension fields of dynamic
  input were missing because `F12` had switched dynamic input off
  (`DYNMODE` -3); with it on again (3) they appear.

The candidate is still outside winum's `patches/series`. winum is using
it as the pilot of a deeper conformance round (more Windows
measurements of the edges: two RTS0 sections, DXIL containers, zero
checksums, `D3DStripShader`), recorded in its
[DBCT notes][winum-blob-dbct]. AutoCAD does not need a new smoke test
for that round unless the implementation changes.

[winum-blob-test]: https://github.com/Harvi654/winum/tree/topic/d3dcompiler-blob-part-root-signature/patches/candidates/d3dcompiler-blob-part-root-signature
[winum-blob-pair]: https://github.com/Harvi654/winum/actions/runs/47739276007
[winum-blob-dbct]: https://github.com/Harvi654/winum/blob/topic/d3dcompiler-blob-part-root-signature/docs/wine-repro/d3dcompiler-blob-part-root-signature/dbct.md

## Cause

**DirectX 12 orbit crash: two missing pieces in Wine, one after the
other.**

1. `concrt140.dll`: Wine's builtin implements the Concurrency Runtime
   only in part; `Concurrency::details::_TaskCollection`'s constructor is
   a stub, and calling it raises `EXCEPTION_WINE_STUB` (`80000100`),
   which AutoCAD reports as a fatal error. The real DLL from the VC++
   redistributable is already in the prefix (system32 and the Autodesk
   licensing agent's folder), but Wine prefers its builtin for DLLs it
   knows.
2. `D3DCOMPILER_47.dll` from `system32` (Wine's builtin): AutoCAD asks it
   for the root signature embedded in its compiled shaders
   (`D3DGetBlobPart(..., D3D_BLOB_ROOT_SIGNATURE, ...)`, the `RTS0`
   part). Wine's `check_blob_part` does not handle that part and the call
   fails; AutoCAD then builds smaller root signatures of its own, which
   do not match its shaders. Binding the shaders' constant buffers to
   parameters those root signatures lack trips vkd3d-proton's assert; when
   the binding is skipped, the shader reads address 0 and the GPU resets.
   With a Microsoft `d3dcompiler_47` the embedded root signatures are
   used and everything matches.

**DirectX 11 "missing overlays" (2026-11-25):** not DXVK. That test
disabled `d3d12`, and `acvmtools.crx` (ViewCube, navigation bar, orbit)
imports `d3d12.dll` statically, so it did not load. H1 (Direct2D /
DirectComposition) was not needed to explain it. DirectX 11 with DXVK
and `d3d12` present has not been tested yet.

Side finding, not part of the crash: AutoCAD calls `CheckFeatureSupport`
with `D3D12_FEATURE_FORMAT_SUPPORT` and a size of 8 (the structure is
12 bytes); vkd3d-proton answers "Invalid size 8". What Windows answers is
not measured.

## What follows

- **winum:** a candidate `d3dcompiler-blob-part-root-signature` - make
  `D3DGetBlobPart` return `D3D_BLOB_ROOT_SIGNATURE`. Status 2026-12-07:
  L0, L1, L2 and L4 passed for v1 and v2 (see the measurement section
  above); not yet in `patches/series`. Original plan - test first: a
  MEASURE program and a Wine test for the maintainer's offline Windows 10
  VM (what Windows returns: the bare `RTS0` data or a DXBC container,
  a shader without a root signature, flags, `d3dcompiler_43` vs `_47`),
  then the fix, cross review and L0-L2; L4 is this orbit test. No
  workaround in the installer for this one: the copied DLL of round 2f
  was a diagnosis only.
- **Core (Inventor repository):** an AutoCAD migration that sets
  `concrt140=native,builtin` (precedent: SOLIDWORKS uses the
  redistributable's `concrt140` as a black box). Implementing the
  Concurrency Runtime in Wine is far larger than the problem. Correct
  the `graphics` note in `scripts/profiles/autocad.json`.
- **Then** decide whether AutoCAD's profile switches to vkd3d-proton
  (and DXVK) by default: after the winum release with the d3dcompiler
  fix, a run like 2g without the copied DLL, and one with DirectX 11 and
  `d3d12` present.
- Optionally a WineHQ bug report in words for each of the two (what the
  application calls, what Wine returns, a public synthetic test).

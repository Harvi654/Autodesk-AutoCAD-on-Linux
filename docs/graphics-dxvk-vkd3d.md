# DXVK and vkd3d-proton in AutoCAD: investigation

Started 2026-12-07. AutoCAD keeps Wine's own Direct3D (no DXVK, no
vkd3d-proton) until this is understood; see
[autocad-2027-status.md](autocad-2027-status.md), 2026-11-25. This page
holds the hypotheses, the runs and their results, one round at a time.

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
  (`~/.local/share/inventor-on-linux/winum-11.23-1-x86_64`). The prefix
  is `~/.wine-autocad2027`; its profile (`scripts/profiles/autocad.json`)
  has `dxvk` and `vkd3d_proton` false and `d3dcompiler_47`
  `native,builtin`.
- The launcher takes `INV_PREFIX` and `INV_LOGDIR` from the environment,
  keeps `WINEDLLOVERRIDES` from it (it only adds `msquic=`), and runs the
  migrations at start - in a copy they are already done, so they change
  no overrides.
- **Where the copy goes:** check `realpath ~/.wine-autocad2027` and put the
  copy on the same file system (the maintainer's `~/nvme` is Btrfs, where
  `--reflink=auto` is instant); on another file system it is a full copy
  of about 8 GB. Copy only the current `~/.wine-autocad2027`, not the
  older AutoCAD prefixes on `~/nvme` (`acad2027`, `acad-release-fresh`,
  `l4-1123-acad.*`).
- **Sign-in:** Autodesk's sign-in renews its token while AutoCAD runs, so
  an older copy loses it (on 2026-12-06 a new copy of an older Inventor
  prefix ended with "Licensing Error"). Copy from the prefix that signed
  in last, and use **one copy for both rounds**. On "Licensing Error":
  nothing is worked around - Quit, and make a new copy of the current
  prefix.
- Send filtered output only. Paths under `C:\users\<name>` are masked
  before sending (the `sed` at the end of each filter).

## Round 1 - DirectX 11 with DXVK: which DLLs draw the overlays

This reproduces 2026-11-25's "DXVK, `d3d12` disabled": without the
`WINEDLLOVERRIDES` line Wine's own `d3d12` stays, and AutoCAD could choose
DirectX 12 through it with DXVK's DXGI - a different combination.

```bash
export INV_PRODUCT=autocad
export ACAD_BASE="$(realpath "$HOME/.wine-autocad2027")"
export INV_PREFIX="$(dirname "$ACAD_BASE")/wine-autocad2027-gfx"
export INV_LOGDIR="$HOME/acad-gfx/round1"
test ! -e "$INV_PREFIX" && cp -a --reflink=auto -- "$ACAD_BASE" "$INV_PREFIX"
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
export INV_PREFIX="$(dirname "$(realpath "$HOME/.wine-autocad2027")")/wine-autocad2027-gfx"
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

(none yet)

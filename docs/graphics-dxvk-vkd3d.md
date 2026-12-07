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

## Round 1 - DirectX 11 with DXVK: which DLLs draw the overlays

Run on a **copy** of the AutoCAD prefix. From a terminal:

```bash
export INV_PRODUCT=autocad
export ACAD_BASE="$HOME/.wine-autocad2027"
export INV_PREFIX="$HOME/.wine-autocad2027-gfx-dxvk"
export INV_LOGDIR="$HOME/acad-gfx/round1"
cp -a --reflink=auto -- "$ACAD_BASE" "$INV_PREFIX"
mkdir -p "$INV_LOGDIR"
cd "$HOME/inventor-on-linux"
bash -c 'source scripts/lib/common.sh && install_dxvk'
export DXVK_LOG_LEVEL=info
export WINEDEBUG='+loaddll,err+d2d,fixme+d2d,err+dcomp,fixme+dcomp,err+dxgi,fixme+dxgi'
bash scripts/launch.sh --product autocad
```

In AutoCAD: open a drawing, move the mouse over the ViewCube, type a
line with dynamic input on, try Shift + middle button. Close AutoCAD.
Then send only this:

```bash
grep -h -o -E 'Loaded L"[^"]*(d2d1|dcomp|d3d11on12|d3d10|d3d11|dxgi|d3d12|dwrite)[^"]*" : (native|builtin)' "$INV_LOGDIR"/*.log | sort | uniq -c
grep -h -E '(err|fixme):(d2d|dcomp|dxgi)' "$INV_LOGDIR"/*.log | sed 's/^[0-9a-f:.]*//' | sort | uniq -c | sort -rn | head -20
```

Reading: `d2d1`/`dcomp`/`d3d11on12` loaded and errors or fixmes from
them → H1, and the next step is a synthetic reproducer (a D3D11
swapchain with a Direct2D render target on its back buffer) under Wine's
DLLs and under DXVK. Nothing of the kind loaded → H1 is wrong; look at
layered windows and GDI instead (`+win`).

## Round 2 - DirectX 12 with vkd3d-proton: GPU or CPU

Same copy, plus vkd3d-proton, GRAPHICSCONFIG set to DirectX 12:

```bash
export INV_PRODUCT=autocad
export INV_PREFIX="$HOME/.wine-autocad2027-gfx-dxvk"
export INV_LOGDIR="$HOME/acad-gfx/round2"
mkdir -p "$INV_LOGDIR"
cd "$HOME/inventor-on-linux"
bash -c 'source scripts/lib/common.sh && install_vkd3d'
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
grep -h -E 'Loaded L"[^"]*(d3d11on12|d3d11|d2d1|dcomp)[^"]*"' "$INV_LOGDIR"/*.log | sort -u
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

In the offline VM, AutoCAD with GRAPHICSCONFIG on DirectX 11 and on
DirectX 12: whether orbit works there, and which of `d2d1.dll`,
`dcomp.dll`, `d3d11on12.dll` the process loads (Process Monitor, filtered
to image loads; only the list of names comes back).

## Results

(none yet)

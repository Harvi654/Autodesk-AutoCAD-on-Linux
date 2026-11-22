# AutoCAD diagnostics

These scripts are for disposable copies of the AutoCAD prefix. The source
line in each file names its original Winum commit. The diagnostics use
Winum and the Inventor launcher where indicated in each script.

The AutoCAD build workflows are manual-only because this repository is
private. Download build products from the Actions run artifacts and
verify the supplied SHA-256 sums. Earlier binaries and ZIP files remain
in the original Winum branch history.


- [build-autocad-crt-size.yml](../.github/workflows/build-autocad-crt-size.yml) ([Winum ca81d7d](https://github.com/Harvi654/winum/commit/ca81d7d4ad8b7d554ad5b3de6ee40a9b33977ddd)).
- [build-autocad-eventpipe-summary.yml](../.github/workflows/build-autocad-eventpipe-summary.yml) ([Winum 0084eb6](https://github.com/Harvi654/winum/commit/0084eb69ae69b965d058db263660e18e1eb491ba)).
- [build-autocad-licensing-dialog.yml](../.github/workflows/build-autocad-licensing-dialog.yml) ([Winum 95dc7a7](https://github.com/Harvi654/winum/commit/95dc7a7cfc25b635cecd3b4cf267e1c4ab7dd118)).
- [build-autocad-managed-probes.yml](../.github/workflows/build-autocad-managed-probes.yml) ([Winum 87696d8](https://github.com/Harvi654/winum/commit/87696d8196a510094c756a4fb09d1ae203fc0574)).
- [build-autocad-scm-session.yml](../.github/workflows/build-autocad-scm-session.yml) ([Winum 8ee0a37](https://github.com/Harvi654/winum/commit/8ee0a37a7d3b7a4916e9bb5e32d5796779890b6e)).
- [autocad-file-inventory.cpp](../tools/autocad-file-inventory.cpp) ([Winum 3a768bd](https://github.com/Harvi654/winum/commit/3a768bd9893e1dcb7e39dd33312503b71f971a24)).
- [compare-autocad-files.py](../tools/compare-autocad-files.py) ([Winum 3a768bd](https://github.com/Harvi654/winum/commit/3a768bd9893e1dcb7e39dd33312503b71f971a24)).
- [crt-exception-size.cs](../tools/crt-exception-size.cs) ([Winum 3a3dda4](https://github.com/Harvi654/winum/commit/3a3dda4c2c8b583c30090d3533eaa2e3c0278665)).
- [dwg-open-events.lsp](../tools/dwg-open-events.lsp) ([Winum 5dbe052](https://github.com/Harvi654/winum/commit/5dbe0524e3d7f007b01d4b49d4d7dbd57a87773f)).
- [eventpipe-summary.cs](../tools/eventpipe-summary.cs) ([Winum a1e3197](https://github.com/Harvi654/winum/commit/a1e3197496c1f4890e1eddecb4ed4da232221ef3)).
- [failfast-observer.c](../tools/failfast-observer.c) ([Winum a1e3197](https://github.com/Harvi654/winum/commit/a1e3197496c1f4890e1eddecb4ed4da232221ef3)).
- [failfast.list](../tools/failfast.list) ([Winum ee1d622](https://github.com/Harvi654/winum/commit/ee1d6222ae68f2edefe549d32b81904d762f12d7)).
- [managed-open-probe.cs](../tools/managed-open-probe.cs) ([Winum d655f3d](https://github.com/Harvi654/winum/commit/d655f3d4cb057c077a47eb99c17db7e3c872d526)).
- [managed-save-observer.cs](../tools/managed-save-observer.cs) ([Winum 87696d8](https://github.com/Harvi654/winum/commit/87696d8196a510094c756a4fb09d1ae203fc0574)).
- [run-autocad-file-inventory.bat](../tools/run-autocad-file-inventory.bat) ([Winum 3a768bd](https://github.com/Harvi654/winum/commit/3a768bd9893e1dcb7e39dd33312503b71f971a24)).
- [run-crt-exception-size.bat](../tools/run-crt-exception-size.bat) ([Winum 3a3dda4](https://github.com/Harvi654/winum/commit/3a3dda4c2c8b583c30090d3533eaa2e3c0278665)).
- [run-dwg-desktop-check.bat](../tools/run-dwg-desktop-check.bat) ([Winum 43e9408](https://github.com/Harvi654/winum/commit/43e940813434b99a0356a94f3287eb57c306360a)).
- [run-dwg-save-window.bat](../tools/run-dwg-save-window.bat) ([Winum b9d109b](https://github.com/Harvi654/winum/commit/b9d109b93a293775a7e4d98cebc4b5d1d2e1a48e)).
- [run-managed-save-windows.bat](../tools/run-managed-save-windows.bat) ([Winum 87696d8](https://github.com/Harvi654/winum/commit/87696d8196a510094c756a4fb09d1ae203fc0574)).
- [observe-autocad-components.py](../tools/observe-autocad-components.py) ([Winum d1ffac6](https://github.com/Harvi654/winum/commit/d1ffac61c75a3315f032ab1ca1768234ffe4f4a6)).
- [prepare-autocad-combined-dialog.sh](../tools/prepare-autocad-combined-dialog.sh) ([Winum 54011be](https://github.com/Harvi654/winum/commit/54011becbb0cce3ca4a55e683b104f30d65ca3a0)).
- [prepare-autocad-crt-size-ab.sh](../tools/prepare-autocad-crt-size-ab.sh) ([Winum bf5fa11](https://github.com/Harvi654/winum/commit/bf5fa118d349499fceda1ea37c5e7855f69c574d)).
- [prepare-autocad-dotnet-10.0.15.sh](../tools/prepare-autocad-dotnet-10.0.15.sh) ([Winum f067409](https://github.com/Harvi654/winum/commit/f0674095f7e18d29e1b744145b19f981157efad0)).
- [prepare-autocad-dwg-ab.sh](../tools/prepare-autocad-dwg-ab.sh) ([Winum 9a16907](https://github.com/Harvi654/winum/commit/9a1690742f9f99fb5a54e9f55c24c06cedb7ea72)).
- [prepare-autocad-licensing-dialog-trace.sh](../tools/prepare-autocad-licensing-dialog-trace.sh) ([Winum 421e2d1](https://github.com/Harvi654/winum/commit/421e2d1223c7c25ce693fe363884e14f66770e85)).
- [prepare-autocad-scm-session.sh](../tools/prepare-autocad-scm-session.sh) ([Winum d3a6c2e](https://github.com/Harvi654/winum/commit/d3a6c2ee3cd2e4e305aaec035a875c96adc96b05)).
- [prepare-autocad-system-wine-ab.sh](../tools/prepare-autocad-system-wine-ab.sh) ([Winum 39a4729](https://github.com/Harvi654/winum/commit/39a47292a1188c9bd76f0cfcd769c7c416ef9384)).
- [run-autocad-managed-probes.sh](../tools/run-autocad-managed-probes.sh) ([Winum d655f3d](https://github.com/Harvi654/winum/commit/d655f3d4cb057c077a47eb99c17db7e3c872d526)).
- [summarize-autocad-client-relay.py](../tools/summarize-autocad-client-relay.py) ([Winum 768e7cb](https://github.com/Harvi654/winum/commit/768e7cb334ff4a3fb20b6461433aa5c6c241ea46)).
- [summarize-autocad-eventpipe.sh](../tools/summarize-autocad-eventpipe.sh) ([Winum a1e3197](https://github.com/Harvi654/winum/commit/a1e3197496c1f4890e1eddecb4ed4da232221ef3)).
- [summarize-autocad-file-window.py](../tools/summarize-autocad-file-window.py) ([Winum 0768272](https://github.com/Harvi654/winum/commit/0768272ae305a7c7bf10e2cf6b3d1d8faca7909c)).
- [summarize-autocad-license-timer.py](../tools/summarize-autocad-license-timer.py) ([Winum 31f83a9](https://github.com/Harvi654/winum/commit/31f83a9564c858a16f98555878492545c3120be9)).
- [summarize-autocad-loader.py](../tools/summarize-autocad-loader.py) ([Winum 8c8e337](https://github.com/Harvi654/winum/commit/8c8e337c9d7d57dd884e7b863d786eb7fe259bd3)).
- [summarize-autocad-rpc-waits.py](../tools/summarize-autocad-rpc-waits.py) ([Winum 80ee098](https://github.com/Harvi654/winum/commit/80ee0984abf055584a6db1873221b304e14ede39)).
- [trace-autocad-dwg.sh](../tools/trace-autocad-dwg.sh) ([Winum 0768272](https://github.com/Harvi654/winum/commit/0768272ae305a7c7bf10e2cf6b3d1d8faca7909c)).
- [trace-autocad-license-timer.sh](../tools/trace-autocad-license-timer.sh) ([Winum 31f83a9](https://github.com/Harvi654/winum/commit/31f83a9564c858a16f98555878492545c3120be9)).
- [trace-autocad-licensing-service.sh](../tools/trace-autocad-licensing-service.sh) ([Winum 80ee098](https://github.com/Harvi654/winum/commit/80ee0984abf055584a6db1873221b304e14ede39)).

[License source](https://github.com/Harvi654/winum/blob/2ae948fd9672d6b3a9579c31a615d8d5e1967c2e/LICENSE).

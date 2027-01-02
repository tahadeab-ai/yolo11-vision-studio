# YOLO11 Vision Studio cockpit widget evidence

The nine original, unmodified screenshots were rendered during [qualification run 53116844362](https://github.com/tahadeab-ai/yolo11-vision-studio/actions/runs/53116844362), exact source revision `089dfd9b43d4a31a00e94abbb1a026ab2695f237`. The formatter verified three reviewed Dart sources, the analyzer reported no issues, all three targeted widget tests passed, and the nine widget-rendered capture receipt passed. The original combined qualification archive was 271117 bytes, SHA-256 `bdc00edcc56e791aeebc0967fd6bb6b55868df7b0ebf7264c6249482985da6a8`. All three formatted source blobs matched the reviewed PR26 head `8cb3d8fd60273889bb47b3714b2cfe63db68dfc6` when checked.

The tests use an empty temporary model cache and mocked directory channel, without loading camera hardware, downloading weights or invoking native inference. The normal captures are 800 × 600. The compact captures are 320 × 568 at device pixel ratio 1 and 200% text scale; the compact matrix covers English LTR/Arabic RTL and light/dark themes. The Arabic dark action capture was reached after scrolling, not claimed to fit above the fold. The task modal and Settings are synthetic accessibility/layout evidence, not device acceptance.

| Original fixture | Dimensions | Bytes | SHA-256 |
| --- | --- | ---: | --- |
| [en-normal-model.png](images/widget-fixture/089dfd9b/en-normal-model.png) | 800 × 600 | 33344 | `4d81ee2607998d38f12bfa99119d329fdd6ed5abf323db228616601dfde0a884` |
| [en-normal-sheet.png](images/widget-fixture/089dfd9b/en-normal-sheet.png) | 800 × 600 | 29031 | `babd4dba9c813e82d136db49837cfa9e2ba7854e156f3bcfa0ce3b7ae8bccdc4` |
| [en-compact-dark-model.png](images/widget-fixture/089dfd9b/en-compact-dark-model.png) | 320 × 568 | 31850 | `db24917a66cce709517d480ef8b5eacc5c657279d03040fa6ae42185051afcf0` |
| [en-compact-light-model.png](images/widget-fixture/089dfd9b/en-compact-light-model.png) | 320 × 568 | 32621 | `4442b9b98bd1b0bea258f8be0ddf5fc727422c95b9e64760646b9d45393ce9d1` |
| [ar-compact-light-model.png](images/widget-fixture/089dfd9b/ar-compact-light-model.png) | 320 × 568 | 24958 | `915a0bf8d967491443862e0a989ce702261e124a02381df633df07ecfa7fca0a` |
| [ar-compact-dark-model.png](images/widget-fixture/089dfd9b/ar-compact-dark-model.png) | 320 × 568 | 24458 | `47990b6d2698107646a322c9b67e11bb9e2bf53c8b269ec193d55bbbdfb507c3` |
| [ar-compact-dark-action.png](images/widget-fixture/089dfd9b/ar-compact-dark-action.png) | 320 × 568 | 32416 | `7a51eaacbeb5bdf3c376d9b331ddfc98fb73ebe2484352ee872d8a75a1925bfe` |
| [ar-compact-dark-sheet.png](images/widget-fixture/089dfd9b/ar-compact-dark-sheet.png) | 320 × 568 | 24874 | `ee8f4f479a9ec26a7c0db29fb2733ec65f804a855c0c3549e8a409e38cc422c6` |
| [ar-compact-dark-settings.png](images/widget-fixture/089dfd9b/ar-compact-dark-settings.png) | 320 × 568 | 37951 | `b64b53bf0be074a14ab9392a3b4ab4950e4c60122b996e9ece60c64edf845bb5` |

## Relation to later source

As of merged development commit `bf8595bbe06b6460fdaaa532e4c089061d557c1f`, the Settings and widget test source blobs still exactly match the earlier qualified artifact. The cockpit source now differs by a conditional error branch for retained interrupted-download storage (`ModelScratchAdmissionException`); the model store also changed. The earlier images show empty-cache, configuration, accessibility and Settings states, not this new failure. The [later qualification](https://github.com/tahadeab-ai/yolo11-vision-studio/actions/runs/53259782464) independently passed 28 named and five hidden runner cases for each updater flavor, including the prior three cockpit widget cases, but retained only formatted Dart source and receipts. No new visual capture was taken in that run. These images are deliberately identified as earlier development evidence, not current rendered screenshots.

The widget fixture loads the application's existing Cairo and Material Icons fonts to render text and controls. The gallery contains only original rendered PNGs, not font files, sample photographs, model binaries or user content. Existing component credits and unresolved bundled asset/source provenance remain separate; inclusion of the gallery is not license clearance for the packaged app.

No released APK verification, real camera/image/video feed, native model execution, actual model installation, CPU/Vulkan measurement, hardware performance, or model accuracy is established by these screenshots. Existing archived screenshots and third-party attribution are unchanged. The evidence remains scoped to the exact qualification revision, even if later source or models change.

## Retained-download refusal regression (ce70f069)

The later [enabled-updater widget qualification 53269675676](https://github.com/tahadeab-ai/yolo11-vision-studio/actions/runs/53269675676), job `164967102189`, rendered four original 320 × 568 PNGs at source revision `ce70f069a06531e14685190d9329006ec55a88b0` using Flutter 3.38.3. The private report recorded four named and three hidden runner cases, formatter and analyzer success, an offline namespace, exact final source reproof, and four rendered capture receipts. The retained six-file qualification archive was 141123 bytes, SHA-256 `a3d62ff2d3012222aed233b498f5e6e54df0807ccab2f7a69dab39da02e756fc`. Its original PNG dimensions and SHA-256 hashes were verified against the archive manifest; ZIP and PNG chunk CRCs and image decoding also passed.

The regression creates an empty temporary assets directory and four synthetic interrupted staging entries with sentinel files, then taps the explicit download action through the real cockpit and ModelStore. It asserts no retained entry removal or replacement, no model creation, no native, permission or HTTP dispatch, and a scrollable bilingual recovery warning with a reachable Retry control. The fixtures use the application's existing Cairo and Material Icons fonts. No model bytes, user content, native camera feed or real network download is included. Retry is visible and hit-testable, not claimed to complete recovery.

Only two representative original PNGs from the four-capture matrix are included below. Both intentionally show the **scrolled recovery end** at device pixel ratio 1 and 200% text scale; the beginning of the long warning is above the viewport. The test separately proves both ends of that warning can be reached by scrolling.

| Representative original fixture | Dimensions | Bytes | SHA-256 |
| --- | --- | ---: | --- |
| [en-compact-light-retained-refusal.png](images/widget-fixture/ce70f069/en-compact-light-retained-refusal.png) | 320 × 568 | 37016 | `ac5fecd24eceab390c60d10cec41b3cc547e23a35146df555d70c366e030a091` |
| [ar-compact-dark-retained-refusal.png](images/widget-fixture/ce70f069/ar-compact-dark-retained-refusal.png) | 320 × 568 | 33359 | `0fa60b9702e8f2611c11768ac09c81c3300ba471bed0ddc8cb5b9f5acbe459b7` |

The exact formatted regression test was retained in [PR 32](https://github.com/tahadeab-ai/yolo11-vision-studio/pull/32) and merged at development commit `029713a41aea3d3e9d2aacc0fe0b5251f44d029b`. Its Git blob `99f2792502716a074afff0b0945b4d8bc00069b0` and the 28 unchanged source/dependency/workflow pins from the capture qualification matched that merged commit when checked. The independent [disabled-updater qualification 53272533774](https://github.com/tahadeab-ai/yolo11-vision-studio/actions/runs/53272533774), revision `1b95edd56c77b0f10498772670631311a7e3f297`, passed the same four named and three hidden runner cases and exact source reproof without capture. This does not imply that these screenshots were newly rendered at the merged commit.

The earlier nine screenshots and their original provenance remain unchanged. The additional captures do not establish a newly released APK, physical-device behavior, camera operation, native inference, installed model quality, download recovery completion or CPU/Vulkan performance.

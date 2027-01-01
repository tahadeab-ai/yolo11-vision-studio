# Native and bundled asset provenance status

This is a source-history inventory at [commit 1b60aa04](https://github.com/tahadeab-ai/yolo11-vision-studio/tree/1b60aa0464c4a628411ecbf5eae1dc8c51f16188), not a declaration of complete corresponding source, verified redistribution rights, reproducibility, or runtime safety. Git object IDs and sizes below identify entries in that tree; no SHA-256 was independently recomputed from binary contents for this inventory.

## ARM64 native libraries

| Tracked file (under `mobile_app/android/app/src/main/jniLibs/arm64-v8a/`) | Git blob | Bytes | Source-to-binary status |
| --- | --- | ---: | --- |
| `libyolo11ncnn.so` | `f2e84e7b085941da81413d075df7dcbc39a3fdda` | 12,910,160 | Unverified prebuilt |
| `libyolo11ncnn_feed.so` | `70e52cd71eb5b61b2ea6b062abb8cac574405b33` | 1,748,432 | Bridge source present, build association unverified |

Repository history:
- [75b85fec](https://github.com/tahadeab-ai/yolo11-vision-studio/commit/75b85fec80622433ac9b2faf948cb8450182b00a) describes migration to a nihui-style prebuilt JNI/SurfaceView integration and removes the former native runner/CMake source. This is not a source revision for the retained engine.
- [6c3e488](https://github.com/tahadeab-ai/yolo11-vision-studio/commit/6c3e488e822dd025c8a8f65952c138c4e9107991) adds only the prebuilt engine library.
- [2a8ecef](https://github.com/tahadeab-ai/yolo11-vision-studio/commit/2a8ecef5ca691fa2075fae3c65c3a74389ceeec9) adds the bridge C++/CMake and prebuilt feed library. [dc36b73](https://github.com/tahadeab-ai/yolo11-vision-studio/commit/dc36b73b8b85e6627f81bcfc765975a5452d7261) modifies both bridge source and its binary; this co-change does not demonstrate that the compiled bytes correspond to that source.
- The [current Gradle configuration](https://github.com/tahadeab-ai/yolo11-vision-studio/blob/1b60aa0464c4a628411ecbf5eae1dc8c51f16188/mobile_app/android/app/build.gradle.kts) specifies ARM64 and NDK 28.2.13676358, but does not wire externalNativeBuild. The bridge CMakeLists defines a feed target only. An APK build can therefore package existing native files without rebuilding them.
- The bridge source uses dynamic symbol lookup and private object layout offsets. Its behavior is tied to a specific engine layout; neither the package's source nor a passing Android build establishes binary compatibility with a replacement engine.

The [nihui upstream Android YOLO11 example](https://github.com/nihui/ncnn-android-yolo11/tree/8199a1118e6f6197594c316ee20795a5696e3e41) is a relevant reference. Its documented dependencies include ncnn and opencv-mobile. No exact source revision, selected patches, dependency closure, build transcript, or binary match for the retained engine has been recovered. Do not infer the shipped library's upstream version or licenses from that example.

Before the next public binary release, recover or replace the native engine with explicitly authorized corresponding source and a complete component/license inventory. Pin upstream source, patches, compiler/NDK/CMake/dependencies and inputs; record build commands and output hashes, verify ELF ABI and exported JNI contracts, and replace private offsets with a supported frame boundary. Test real ARM64 CPU/Vulkan and camera/photo/video lifecycle separately. A source build is not evidence of inference accuracy or device acceptance.

## Sample photographs

The [original sample inventory at b5c92b43](https://github.com/tahadeab-ai/yolo11-vision-studio/blob/b5c92b43d5cf6692e8ea883c9a94fa4f51a58599/docs/assets_sources.md) was later removed in [f1564a19](https://github.com/tahadeab-ai/yolo11-vision-studio/commit/f1564a19ea2dcb2168e3afbf302098ef2525f503); the three image paths have no later modification in the inspected history. Restore the traceable historical evidence here without endorsing its blanket license statement or detection metrics.

| File (under `mobile_app/assets/samples/`) | Git blob | Bytes | Historical COCO 2017 val ID | Historical SHA-256 claim (not rehashed) |
| --- | --- | ---: | --- | --- |
| `sample_street.jpg` | `61483b5dee581f84ca6759f3deb5bab22d69ec24` | 146,661 | 169996 | `611bac47a27ce814dffb589dd2ed663f447b22aed5365b95fce142dbc6ddcc08` |
| `sample_workspace.jpg` | `8d372fda03c44c5e5f3cfb6af7f23f038a5bf38e` | 124,663 | 172595 | `faa06206531e26d29bed2d1ecca535d5496a017e1e88a7329f19bf4a5574a83b` |
| `sample_retail.jpg` | `26257be25aef6b147175c39bc5a7f5b650073e22` | 165,630 | 312192 | `1e698a3dcde04f64793eacefeb9802710182f0ae918db480983049e8235d2cf9` |

The historical inventory names the COCO CDN and Flickr, with CC BY 2.0 asserted per image; Unsplash was listed only as an alternative. [COCO terms](https://cocodataset.org/dataset/termsofuse.htm) distinguish the consortium's annotation license from the rights in individual photographs. Per-image author, canonical source, applicable license and original-byte match remain unconfirmed. Do not treat these photos as CC0, Unsplash, or cleared merely because the earlier document asserted a license. Verify each image's original attribution and terms, or replace it with a separately rights-cleared sample before a new public binary distribution.

## Cairo typefaces

The three bundled assets were added by [7ce00ba0](https://github.com/tahadeab-ai/yolo11-vision-studio/commit/7ce00ba07c956b3540a819898c17da52665ff00d), and are declared in the current Flutter pubspec. No exact upstream revision or license file for these specific bytes was recorded there.

| File (under `mobile_app/assets/fonts/`) | Git blob | Bytes | Declared weight |
| --- | --- | ---: | ---: |
| `Cairo-Regular.ttf` | `b19f14e493d8d12aa62e754f3dc8c8a31ba06ab2` | 73,440 | 400 |
| `Cairo-SemiBold.ttf` | `12acdc8480545d858b79aa19ec5d8607c14ba36b` | 73,640 | 600 |
| `Cairo-Bold.ttf` | `e9fef3c66514a3b12ee0742ee8ce607b8f2dff90` | 73,568 | 700 |

The [Cairo project](https://github.com/Gue3bara/Cairo/tree/73d16933c6a0f341c27a69e401da83dcb0d53114) provides an [OFL license](https://github.com/Gue3bara/Cairo/blob/73d16933c6a0f341c27a69e401da83dcb0d53114/OFL.txt). These are relevant family-level references, not a match to the bundled static fonts. For example, the [older Google Fonts static distribution](https://github.com/google/fonts/tree/e86936fd5b72936fe1eed526b69d49343a7d353b/ofl/cairo) has different Git blobs and file sizes. Recover the actual origin and required copyright/license text (including any modification conditions), or replace the files with a pinned, independently licensed set and test bilingual typography. Do not assume system fonts account for these bundled assets.

This inventory does not change project licensing, remove files, activate models, or clear any outstanding source/asset rights requirement. Existing notices remain in [THIRD_PARTY_LICENSES.md](../THIRD_PARTY_LICENSES.md) and [NOTICE](../NOTICE).

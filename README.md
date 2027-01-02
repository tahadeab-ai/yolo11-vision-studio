# YOLO11 Vision Studio — On-Device Android Computer Vision

[![License: AGPL-3.0](https://img.shields.io/badge/License-AGPL%203.0-blue.svg)](LICENSE)
[![Platform: Android](https://img.shields.io/badge/Platform-Android%20arm64--v8a-brightgreen.svg)](https://developer.android.com)
[![Engine: Tencent NCNN](https://img.shields.io/badge/Engine-Tencent%20NCNN%20Vulkan-orange.svg)](https://github.com/Tencent/ncnn)
[![Reference: nihui/ncnn-android-yolo11](https://img.shields.io/badge/Reference-nihui%2Fncnn--android--yolo11-blueviolet.svg)](https://github.com/nihui/ncnn-android-yolo11)
[![UI: Flutter](https://img.shields.io/badge/UI-Flutter-02569B.svg)](mobile_app/)
[![GitHub Release](https://img.shields.io/github/v/release/tahadeab-ai/yolo11-vision-studio?logo=github)](https://github.com/tahadeab-ai/yolo11-vision-studio/releases/latest)

**YOLO11 NCNN Edge AI Studio** is an Android computer vision app with a Flutter interface and a packaged native camera and inference pipeline. [nihui/ncnn-android-yolo11](https://github.com/nihui/ncnn-android-yolo11) and [NCNN](https://github.com/Tencent/ncnn) are project references; the exact source-to-binary association of the bundled native engine is unresolved. See the [native and asset provenance inventory](docs/native_asset_provenance.md).

**Latest published release: v2.1.0** — [Download ARM64 APK](https://github.com/tahadeab-ai/yolo11-vision-studio/releases/download/v2.1.0/YOLO-NCNN-Detector-arm64-v8a.apk) · [SHA-256 checksum](https://github.com/tahadeab-ai/yolo11-vision-studio/releases/download/v2.1.0/YOLO-NCNN-Detector-arm64-v8a.apk.sha256) · [Release notes](https://github.com/tahadeab-ai/yolo11-vision-studio/releases/tag/v2.1.0)

Published asset: `YOLO-NCNN-Detector-arm64-v8a.apk`, 13,980,265 bytes (13.33 MiB). GitHub release asset SHA-256: `a9102c007354ccdbd18070a2724b36216e4e57a18c1319c9c911e0ca4f23462d`.

The release notes describe on-demand model downloads, updated UI and Settings, and update alerts. The published asset metadata is not a new independent APK inspection, native camera/model test, or confirmation of unreleased development work.

---

## Development cockpit — earlier verified widget captures

The [actual Flutter widget qualification](https://github.com/tahadeab-ai/yolo11-vision-studio/actions/runs/53116844362) at revision `089dfd9b` rendered these screenshots with an empty model cache and synthetic platform-channel fixtures. It verified that the initial interface offers an explicit model download before opening the camera, task selection changes only the requested task without downloading, and the compact Arabic layout keeps the model action and Settings accessible.

These are **earlier development widget captures**, not screenshots of the published v2.1.0 APK or a physical Android device. The normal viewport is 800 × 600; the compact viewport is 320 × 568 at **200% text scale**, with English LTR and Arabic RTL plus light and dark themes. No camera feed, native inference, model accuracy, GPU/CPU performance, actual download or device acceptance is demonstrated. Later source changes added a conditional retained-download storage refusal, which these images do not show. The [later synthetic qualification](https://github.com/tahadeab-ai/yolo11-vision-studio/actions/runs/53259782464) passed 28 named tests plus five hidden test-runner cases in each updater flavor; it did not capture new screenshots.

The current development source adds bounded admission for missing-model downloads when interrupted staging entries accumulate. It refuses additional attempts rather than automatically deleting retained entries; verified cached pairs remain usable. This is not an atomic quota across processes or a disk-reclamation feature. The [merged-source Android build](https://github.com/tahadeab-ai/yolo11-vision-studio/actions/runs/53261199308) passed static analysis and an ARM64 APK build at `bf8595bb`; the signing-verification, artifact-upload and release-publication steps were skipped. The separate [Security check](https://github.com/tahadeab-ai/yolo11-vision-studio/actions/runs/53261199258) passed Gitleaks. Neither run establishes newly released APK, real native camera/inference, performance, or physical-device acceptance.

At development revision [`dd804233`](https://github.com/tahadeab-ai/yolo11-vision-studio/tree/dd804233e52ae1fc9aace66e9fe79ed2e9c51480), the [ordinary Android CI](https://github.com/tahadeab-ai/yolo11-vision-studio/actions/runs/53302103890) passed analysis, 49 Flutter tests with the GitHub updater enabled and 49 with it disabled, and an internal ARM64 APK build. Signature verification, APK artifact upload and release publication were skipped; the [Security check](https://github.com/tahadeab-ai/yolo11-vision-studio/actions/runs/53302103867) passed. The [bounded catalog qualification](https://github.com/tahadeab-ai/yolo11-vision-studio/actions/runs/53300342200) independently passed 17 named synthetic updater tests and one hidden loading case in each flavor, without live HTTP. These checks do not change the published APK or establish physical-device, native inference or model accuracy acceptance.

| Model-required cockpit | Task configuration |
| :---: | :---: |
| <img src="docs/images/widget-fixture/089dfd9b/en-normal-model.png" alt="English normal-layout model-required cockpit, no model or camera" width="360"> | <img src="docs/images/widget-fixture/089dfd9b/en-normal-sheet.png" alt="English normal-layout task configuration sheet" width="360"> |
| English · normal viewport | English · normal viewport |

| English (LTR) | العربية (RTL) |
| :---: | :---: |
| Light · compact | فاتح · شاشة مدمجة |
| <img src="docs/images/widget-fixture/089dfd9b/en-compact-light-model.png" alt="English compact light model-required cockpit at 200% text scale" width="180"> | <img src="docs/images/widget-fixture/089dfd9b/ar-compact-light-model.png" alt="Arabic RTL compact light model-required cockpit at 200% text scale" width="180"> |
| Dark · compact | داكن · شاشة مدمجة |
| <img src="docs/images/widget-fixture/089dfd9b/en-compact-dark-model.png" alt="English compact dark model-required cockpit at 200% text scale" width="180"> | <img src="docs/images/widget-fixture/089dfd9b/ar-compact-dark-model.png" alt="Arabic RTL compact dark model-required cockpit at 200% text scale" width="180"> |

<details>
<summary>Arabic 200% detail: model action, configuration, and Settings</summary>

| Model action (after scroll) | Task configuration | Settings |
| :---: | :---: | :---: |
| <img src="docs/images/widget-fixture/089dfd9b/ar-compact-dark-action.png" alt="Arabic RTL compact dark model download action reached by scrolling" width="160"> | <img src="docs/images/widget-fixture/089dfd9b/ar-compact-dark-sheet.png" alt="Arabic RTL compact dark task configuration sheet" width="160"> | <img src="docs/images/widget-fixture/089dfd9b/ar-compact-dark-settings.png" alt="Arabic RTL compact dark Settings and About screen" width="160"> |

</details>

[Capture provenance and SHA-256 inventory](docs/COCKPIT_WIDGET_EVIDENCE.md).

### Retained-download recovery — verified widget regression

The [retained-scratch regression](https://github.com/tahadeab-ai/yolo11-vision-studio/actions/runs/53269675676) at `ce70f069` renders the actual cockpit after an explicit download request is refused because four synthetic interrupted staging entries are retained. In all four compact language/theme combinations, the warning remains scrollable, the model status stays **Not loaded**, and the Retry control is reachable. The test verifies that no retained entry is deleted, no model is created, and no native, permission or HTTP dispatch occurs.

| English · light (LTR) | العربية · dark (RTL) |
| :---: | :---: |
| <img src="docs/images/widget-fixture/ce70f069/en-compact-light-retained-refusal.png" alt="English light synthetic retained-download refusal, scrolled to the end of the warning and Retry" width="180"> | <img src="docs/images/widget-fixture/ce70f069/ar-compact-dark-retained-refusal.png" alt="Arabic RTL dark synthetic retained-download refusal, scrolled to the end of the warning and Retry" width="180"> |

These representative 320 × 568 captures at **200% text scale** intentionally show the **scrolled recovery end**: the beginning of the warning is above the viewport. They do not establish that Retry succeeds, an actual download was attempted over the network, or a physical Android device was tested. The separate [disabled-updater qualification](https://github.com/tahadeab-ai/yolo11-vision-studio/actions/runs/53272533774) passed the same four named widget cases and three hidden runner cases without capturing images. [Exact capture and source provenance](docs/COCKPIT_WIDGET_EVIDENCE.md#retained-download-refusal-regression-ce70f069).

---

## 1. Archived App Screenshots

These historical captures illustrate the older Live Camera and Media Studio Lab layouts. Overlay readings are single observations, not a reproducible benchmark or verification of v2.1.0, unreleased layouts, or real-device performance.

| 1. Live Camera (3:4 viewport) | 2. Media Studio Detection |
| :---: | :---: |
| ![Live Camera Viewport](docs/images/proof_live_v2_cockpit.png) | ![Media Studio Detection](docs/images/proof_media_studio_v2.png) |
| *Archived live-camera detection example in a 3:4 viewport.* | *Archived street-photo overlay with boxes and reported class confidence.* |

| 3. Instance Segmentation | 4. 17-Keypoint Pose Estimation |
| :---: | :---: |
| ![Instance Segmentation](docs/images/proof_media_studio_seg.png) | ![Pose Estimation](docs/images/proof_media_studio_pose.png) |
| *Archived instance-segmentation overlay example.* | *Archived pose-estimation overlay with color-coded keypoints.* |

---

## 2. Historical V2 Studio Layout

In V1, stretching the 3:4 camera texture across a 19:9 display caused telemetry to collide with the Android status bar and hid bottom detections behind the navigation dock.

The historical V2 design uses three zones inside `SafeArea`. The diagram describes that layout, not an acceptance test or a guarantee of no clipping on current devices:

```text
┌────────────────────────────────────────────────────────────────────────┐
│ ZONE 1: TOP CONTROL HEADER (Fixed Height, No Overlap)                  │
│  [Row 1] Model Selector (n-320, n-480, n-640) + Backend (CPU/GPU) │
│  [Row 2] 5 Vision Task Chips (0:Det, 1:Seg, 2:Pose, 3:Cls, 4:OBB)      │
├────────────────────────────────────────────────────────────────────────┤
│ ZONE 2: CENTER 3:4 VIEWPORT CARD (Letterboxed, Native Aspect Ratio)    │
│                                                                        │
│  ┌──────────────────────────────────────────────────────────────────┐  │
│  │ [Sample Tag]                                         [FPS]       │  │
│  │                                                                  │  │
│  │             Native AndroidView ('nihui_camera_surface')          │  │
│  │             - Native ANativeWindow rendering                     │  │
│  │             - Hardware camera OR Media Studio native feed        │  │
│  │             - 1:1 crisp geometric proportions                    │  │
│  │             - Rounded container border (Radius: 18px)            │  │
│  │                                                                  │  │
│  └──────────────────────────────────────────────────────────────────┘  │
│                                                                        │
├────────────────────────────────────────────────────────────────────────┤
│ ZONE 3: BOTTOM STUDIO DOCK (Fixed Height, Zero Viewport Collision)     │
│  [Row 1] Mode Switcher Tabs: [ Live Camera ] vs [ Media Studio Lab ]   │
│  [Row 2] Media Source Strip: [Street] [Workspace] [Retail] [Gallery]   │
│  [Row 3] Action Bar: [ عربي/EN ] [ Pick Media ] [ Pause/Play ] [ ⓘ ]   │
└────────────────────────────────────────────────────────────────────────┘
```

---

## 3. Media Studio Lab & Native C++ Feed Bridge

The **Media Studio Lab** enables offline testing of still photographs (camera snapshots, built-in benchmarks, gallery images) and recorded videos against all 5 vision tasks and 3 resolutions without relying on custom decoders.

### Native Feed Bridge (`yolo11ncnn_feed.cpp`)
- Rather than duplicating neural inference in Dart or Java, Media Studio leverages `libyolo11ncnn.so` directly.
- When Media Studio is activated, the hardware camera sensor is paused (`yolo11ncnn.closeCamera()`).
- High-resolution gallery images and video frames are decoded with 2-pass memory-safe downsampling and `ExifInterface` auto-rotation.
- Frames are converted to orientation-matched `NV21` buffers and dispatched directly to `NdkCameraWindow::on_image` in C++ via JNI:

```cpp
// Native window pointer validation at offset 0x78 (win != nullptr)
// tests an expected native window field; not a crash-safety guarantee
if (!is_surface_window_ready(g_camera_ptr)) {
    return JNI_FALSE;
}

// Invoke nihui's on_image directly for unified preprocessing, inference & rendering
s_on_image(g_camera_ptr, nv21_bytes, width, height);
```

### Source-level lifecycle guards
- **JNI window lifecycle guard**: Checks for a null output window during surface teardown. The bridge uses a private native layout offset; runtime compatibility and crash safety are not established.
- **Mutex Synchronization**: All native JNI invocations (`loadModel`, `openCamera`, `closeCamera`, `setOutputWindow`, `feedBitmap`) are guarded by `nativeLock`.
- **Surface Readiness Guard**: Operations verify `@Volatile isSurfaceReady` and `surface.isValid` before frame dispatch.

---

## On-Device Inference Flow

```mermaid
flowchart LR
    Cam["Camera / Media Studio (NV21)"] --> JNI["Kotlin / JNI Bridge (nativeLock)"]
    JNI --> NCNN["Tencent NCNN (Vulkan / CPU)"]
    NCNN --> Out["Native ANativeWindow Overlay (5 Tasks)"]
```

---

## 4. Five Vision Tasks

The v2.1.0 source registry identifies five YOLO11n NCNN model pairs. The table describes the task outputs; it is not validation of model accuracy or support for bundled larger variants:

| Vision Task | Model Family | Classes / Keypoints | Native Rendering Output |
| :--- | :--- | :---: | :--- |
| **0. Object Detection** | YOLO11n (`coco`) | 80 Classes | Clean bounding boxes, class labels, and confidence tags. |
| **1. Instance Segmentation** | YOLO11n (`seg`) | 80 Classes | Bounding boxes + dense real-time semi-transparent polygonal mask overlays. |
| **2. Pose Estimation** | YOLO11n (`pose`) | 17 Keypoints | Anatomical keypoints with color-coded skeletal bone linkages. |
| **3. Image Classification** | YOLO11n (`cls`) | 1000 ImageNet Classes | Top-1 & Top-5 predictions with human-readable class names and probabilities. |
| **4. Oriented Bounding Box** | YOLO11n (`obb`) | 15 DOTA Classes | Rotated 4-corner bounding quadrangles and directional heading vectors. |

---

## 5. Performance Notes

The FPS overlay in the archived captures reflects those sessions only. This repository does not document enough build, input, backend, timing-window, or repeat-run information to compare CPU and Vulkan or claim sustained frame rates. For a comparison, record those settings and measure camera input, inference, and display rates separately on the same device.

---

## 6. Repository Structure

```text
yolo11-vision-studio/
├── .github/workflows/
│   └── android_release.yml                    # Automated cloud CI/CD APK release workflow
├── README.md                                  # Project documentation & architecture
├── LICENSE                                    # GNU Affero General Public License v3.0 (AGPL-3.0)
├── NOTICE                                     # Copyright and attribution notice
├── THIRD_PARTY_LICENSES.md                    # Ultralytics, NCNN, and asset licenses
├── docs/
│   └── images/                                # Archived app screenshots
│       ├── proof_live_v2_cockpit.png          # Archived Live Camera 3:4 capture
│       ├── proof_media_studio_v2.png          # Archived Media Studio Detection capture
│       ├── proof_media_studio_seg.png         # Archived Media Studio Segmentation capture
│       ├── proof_media_studio_pose.png        # Archived Media Studio Pose capture
│       └── proof_live_camera_resumed.png      # Archived Live Camera resumed capture
└── mobile_app/
    ├── pubspec.yaml                           # Flutter app configuration
    ├── android/
    │   ├── app/
    │   │   ├── build.gradle.kts               # Android build config & NDK build rules
    │   │   └── src/main/
    │   │       ├── AndroidManifest.xml        # Permissions, camera features & FileProvider
    │   │       ├── cpp/
    │   │       │   └── yolo11ncnn_feed.cpp    # Native C++ Media Studio frame bridge
    │   │       ├── java/com/tencent/yolo11ncnn/
    │   │       │   └── YOLO11Ncnn.java        # JNI Bridge to libyolo11ncnn.so
    │   │       ├── jniLibs/arm64-v8a/
    │   │       │   ├── libyolo11ncnn.so       # Prebuilt nihui multi-task NCNN engine
    │   │       │   └── libyolo11ncnn_feed.so  # Native Media Studio frame feed library
    │   │       └── kotlin/com/taha/yoloncnn/
    │   │           └── MainActivity.kt        # SurfaceView platform view, lifecycle & MethodChannel
    │   └── build.gradle.kts
    └── lib/
        ├── main.dart                          # Application entry point
        ├── core/
        │   ├── services/
        │   │   ├── camera_permission_service.dart # Runtime Android Camera permissions
        │   │   └── nihui_native_controller.dart   # MethodChannel bridge to Kotlin/JNI
        │   └── theme/
        │       └── design_tokens.dart         # Mission-control dark & cyan design system
        └── features/
            └── cockpit/
                └── cockpit_screen.dart        # V2 3-Zone Studio layout & Media Studio UI
```

---

## 7. Building & Installing

### Released APK

Download [v2.1.0 arm64-v8a APK](https://github.com/tahadeab-ai/yolo11-vision-studio/releases/download/v2.1.0/YOLO-NCNN-Detector-arm64-v8a.apk) and [SHA-256 checksum](https://github.com/tahadeab-ai/yolo11-vision-studio/releases/download/v2.1.0/YOLO-NCNN-Detector-arm64-v8a.apk.sha256). Compare the file's SHA-256 with the published digest above before installing. The tagged source declares Android 7.0 (API 24) or newer; this is a build requirement, not device acceptance. The APK does not include all model weights; first use requires their download. If Android rejects an upgrade due to a different signing identity, preserve the existing installation and records.

### Local Build from Source

The Android release workflow uses Java 17 and Flutter 3.38.3. Install Android SDK Platform 36 and NDK 28.2.13676358, as specified by the [app's Gradle configuration](mobile_app/android/app/build.gradle.kts). The current APK build packages existing ARM64 native libraries; it does not rebuild or prove corresponding source for both libraries. Before another public binary release, see the [native and asset provenance inventory](https://github.com/tahadeab-ai/yolo11-vision-studio/blob/dd804233e52ae1fc9aace66e9fe79ed2e9c51480/docs/native_asset_provenance.md) for unresolved binary, sample and font evidence. An APK build alone does not clear these requirements.

Select Download on first use. Each task downloads a YOLO11n parameter and weight pair (about 5–6 MB) from Hugging Face using the pinned [registry entry](mobile_app/assets/registry.json). The app verifies size and SHA-256 before loading and rechecks private cached files offline. CPU and system Vulkan are supported. For F-Droid builds append `--dart-define=ENABLE_GITHUB_UPDATER=false` to the build command.

Build the APK from the repository root. Local tests use debug signing unless you provide signing environment variables or `mobile_app/android/key.properties`. Tagged releases and manual publication from main require all four [release signing secrets](docs/fdroid/SUBMISSION_CHECKLIST.md#release-signing).

```bash
cd mobile_app
flutter pub get
flutter build apk --release --target-platform android-arm64
```

To install the resulting APK, run the following from `mobile_app` with an arm64-v8a Android device connected. Replace `<device_serial>` with the serial reported by `adb devices`.

```bash
adb -s "<device_serial>" install -r build/app/outputs/flutter-apk/app-release.apk
```

---

## 8. Credits & Acknowledgments

- **[nihui](https://github.com/nihui)** for **[ncnn-android-yolo11](https://github.com/nihui/ncnn-android-yolo11)**, providing the state-of-the-art C++ NCNN inference engine, native NdkCamera integration, and real-time multi-task YOLO11 decoders.
- **[Tencent NCNN](https://github.com/Tencent/ncnn)** for the high-performance neural network inference framework optimized for mobile platforms.
- **[nihui/opencv-mobile](https://github.com/nihui/opencv-mobile)** for the lightweight, optimized mobile computer vision library.
- **[Ultralytics](https://github.com/ultralytics/ultralytics)** for the YOLO11 model architecture.
- **[Taha Deab](https://github.com/tahadeab-ai)** for the V2 Studio architecture, Flutter HUD cockpit, bilingual Cairo UI, Media Studio native feed bridge, and automated CI/CD pipeline.

---

## 9. License

This project is licensed under the **GNU Affero General Public License v3.0 (AGPL-3.0)**. See [LICENSE](LICENSE) for details.

> **Commercial Use & Copyleft Notice:** Under AGPL-3.0, any modified version or derivative work—including commercial or network-hosted deployments—must be distributed under the same AGPL-3.0 license with full corresponding source code made available. For third-party model and library licenses, see [THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md).


## Pretrained NCNN Weights (OTA & Mirror)

- **Hugging Face Model Suite:** [tahadhiab/yolo11-ncnn-mobile-suite](https://huggingface.co/tahadhiab/yolo11-ncnn-mobile-suite)
- **GitHub Release Bundle:** [weights-v1.0.0 (yolo11n-ncnn-mobile-suite.zip)](https://github.com/tahadeab-ai/yolo11-vision-studio/releases/tag/weights-v1.0.0)
- **OTA ModelOps Registry:** [tahadeab-ai/edge-modelops-registry](https://github.com/tahadeab-ai/edge-modelops-registry)

---

**Author:** Taha Dhiab (`tahadeab60@gmail.com`) · [GitHub](https://github.com/tahadeab-ai) · [Hugging Face](https://huggingface.co/tahadhiab) · [LinkedIn](https://www.linkedin.com/in/taha-dhiab)

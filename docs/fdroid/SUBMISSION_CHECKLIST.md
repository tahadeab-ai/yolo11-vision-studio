# Android distribution checklist

IzzyOnDroid is the immediate target for the developer-signed arm64 APK. Eligibility is unresolved. Do not submit until the checks below are complete.

## Native code and eligibility

- [ ] Resolve the [IzzyOnDroid AI policy](https://izzyondroid.org/docs/general/AppInclusionPolicy/#ai-policy) before requesting inclusion. PR #21 includes LLM-generated app code. The policy says app code should be free of that output. Disclose the provenance and confirm eligibility with maintainers.
- [ ] Document upstream revisions, source availability, licenses and reproduction steps for the two arm64 libraries in `mobile_app/android/app/src/main/jniLibs/arm64-v8a/`. Check the AGPL corresponding-source obligations before distributing.
- [ ] For official F-Droid, build both libraries from source. The [CMake project](../../mobile_app/android/app/src/main/cpp/CMakeLists.txt) builds only [the feed bridge](../../mobile_app/android/app/src/main/cpp/yolo11ncnn_feed.cpp). The main engine sources and build target for `libyolo11ncnn.so` are missing. Both binaries remain prebuilt until the complete build is available. Replace them with source builds, verify on arm64 and run the F-Droid scanner and build against the [draft recipe](com.taha.yoloncnn.yml).

## Release signing

- [ ] Back up the persistent release keystore securely. Compare its certificate SHA-256 with the last published APK. A different certificate can prevent in-place upgrades.
- [ ] Configure the following four GitHub Actions secrets. Use the same names as environment variables for a local signed build. Keep the keystore and values out of Git and logs.

| Secret | Value |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | Base64 of the complete JKS or PKCS12 file |
| `ANDROID_KEYSTORE_PASSWORD` | Keystore password |
| `ANDROID_KEY_ALIAS` | Persistent signing key alias |
| `ANDROID_KEY_PASSWORD` | Private key password |

- [ ] Verify the version and tag before publishing. Both `v*` tags and manual dispatch on main publish and require all four secrets. Ordinary main pushes build unsigned APKs. Only local and PR tests may fall back to debug signing. Gradle writes a private temporary keystore and deletes it on JVM exit. Use a single-use daemon for local signing as in CI.
- [ ] Run `apksigner verify --print-certs` on the published APK, compare the fingerprint to the trusted release key and verify the published SHA-256 checksum. Test installation, upgrade, camera denial, model downloads and offline reuse. Check the English and Arabic Fastlane listings.

## IzzyOnDroid issue draft

After resolving eligibility, check for duplicates and copy the following into the [new app request form](https://codeberg.org/IzzyOnDroid/repodata/issues/new). Verify all release links first.

**Title** — Add YOLO NCNN Detector (com.taha.yoloncnn)

- App name — YOLO NCNN Detector
- Application ID — `com.taha.yoloncnn`
- Category — Multimedia
- License — [AGPL-3.0](https://github.com/tahadeab-ai/yolo11-vision-studio/blob/main/LICENSE)
- Source — https://github.com/tahadeab-ai/yolo11-vision-studio
- Issues — https://github.com/tahadeab-ai/yolo11-vision-studio/issues
- Proposed release — [v2.1.0](https://github.com/tahadeab-ai/yolo11-vision-studio/releases/tag/v2.1.0), version code 2
- APK — https://github.com/tahadeab-ai/yolo11-vision-studio/releases/download/v2.1.0/YOLO-NCNN-Detector-arm64-v8a.apk
- Metadata — https://github.com/tahadeab-ai/yolo11-vision-studio/tree/main/fastlane/metadata/android
- Requirements — Android 7.0 or newer, arm64-v8a
- Description — On-device YOLO11n detection, segmentation, pose estimation, classification and oriented bounding boxes for camera and local media.
- Network and permissions — Camera for live capture. Internet for SHA-256-verified model downloads from Hugging Face and GitHub release checks. APK downloads require user confirmation. Media processing stays on device.
- Review notes — Two prebuilt JNI libraries, `libyolo11ncnn.so` and `libyolo11ncnn_feed.so`. PR #21 included LLM-generated code. Attach the eligibility resolution, library provenance and verified production certificate fingerprint before submission.

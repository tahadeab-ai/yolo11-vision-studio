# Third-Party Licenses

This project incorporates, links against, or utilizes several open-source libraries, models, and assets. The existing component notices are reproduced below. The [native and asset inventory](docs/native_asset_provenance.md) records unresolved source-to-binary and redistribution evidence; this list is not a complete license clearance.

---

## 1. Ultralytics YOLO11

- **Component**: YOLO11 Neural Network Architecture & Model Weights (`yolo11n.pt`)
- **Copyright**: Copyright (c) 2023-2026 Ultralytics Inc.
- **License**: GNU Affero General Public License v3.0 (AGPL-3.0)
- **Source**: https://github.com/ultralytics/ultralytics

This software and its exported neural network weights are governed by the GNU Affero General Public License v3.0. A copy of the AGPL-3.0 license is included in the project root `LICENSE` file.

---

## 2. Tencent NCNN

- **Component**: Tencent NCNN Inference Engine & Vulkan Acceleration (`libncnn.a`, headers)
- **Copyright**: Copyright (c) 2017-2026 Tencent Inc. All rights reserved.
- **License**: BSD 3-Clause "New" or "Revised" License
- **Source**: https://github.com/Tencent/ncnn

Redistribution and use in source and binary forms, with or without modification, are permitted provided that the following conditions are met:

1. Redistributions of source code must retain the above copyright notice, this list of conditions and the following disclaimer.
2. Redistributions in binary form must reproduce the above copyright notice, this list of conditions and the following disclaimer in the documentation and/or other materials provided with the distribution.
3. Neither the name of the copyright holder nor the names of its contributors may be used to endorse or promote products derived from this software without specific prior written permission.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

---

## 3. Tencent PNNX (PyTorch Neural Network Exchange)

- **Component**: PNNX Model Optimizer & Graph Generator
- **Copyright**: Copyright (c) 2021-2026 Tencent Inc. All rights reserved.
- **License**: BSD 3-Clause "New" or "Revised" License
- **Source**: https://github.com/pnnx/pnnx

(Licensed under the BSD 3-Clause License as detailed in Section 2 above).

---

## 4. COCO Dataset Class Hierarchy & Evaluation Annotations

- **Component**: 80 COCO Object Class Labels (English & Arabic translation mapping)
- **Copyright**: Copyright (c) 2014-2026 COCO Consortium
- **License**: Creative Commons Attribution 4.0 International (CC BY 4.0)
- **Source**: https://cocodataset.org

You are free to share and adapt the material for any purpose, provided appropriate credit is given.

---

## 5. Sample Test Photographs (`mobile_app/assets/samples/`)

The historical sample inventory names COCO 2017 validation photographs, not the alternative Unsplash photos. Per-image attribution, license and original-byte match remain unverified. See [native and asset provenance](docs/native_asset_provenance.md) for exact Git identities and historical source declarations. Do not infer CC0 or permissive redistribution rights from the filenames or historical declarations.

---

## 6. Historical Rust Crates & Runtime Dependencies

The former Rust runner is not part of the inspected current source tree; the historical notices below do not establish the current prebuilt engine's dependency or license closure.

- **`yolo_core` & `yolo_ffi` dependencies**:
  - Licensed under MIT or Apache-2.0.
  - The earlier inventory claimed no proprietary or non-distributable binary dependencies; this has not been verified for the currently packaged native libraries.

---

## 7. Flutter & Dart Packages

- Flutter SDK: BSD 3-Clause License (Copyright (c) 2014 The Flutter Authors).
- Selected pub dependencies: MIT or BSD-3-Clause licenses.

---

## 8. Historical Go Fiber & Redis Dependencies

The former Go/Redis backend is not present in the inspected current source tree. Its historical notices are retained below.

- **Go Standard Library**: BSD 3-Clause License (The Go Authors).
- **Fiber Web Framework**: MIT License (Copyright (c) 2019-2026 Fiber Authors).
- **go-redis**: BSD 2-Clause License (Copyright (c) 2013 The go-redis Authors).

---

## 9. Branding, Icons & Typography Assets

- **App Launcher & Adaptive Icons (`branding/`)**:
  - `icon.svg`, `icon.png`, `icon_foreground.png`, `icon_background.png`, `icon_monochrome.png`.
  - Design & Artwork: Custom vector artwork created specifically for this project (detection corner brackets enclosing a camera lens aperture with target reticle).
  - License: Dedicated to the public domain under Creative Commons Zero v1.0 Universal (CC0 1.0) / MIT License.
  - Copyright: (c) 2026 Taha Deab.

- **Bundled Cairo Fonts**:
  - Three static Cairo font files are declared in the Flutter asset configuration. The upstream family has an OFL license, but the exact bundled bytes and applicable notice have not been matched. See [native and asset provenance](docs/native_asset_provenance.md).

- **System Fonts**:
  - Uses default Android system sans-serif font stack (Roboto, Noto Sans Arabic) provided natively by Android OS.


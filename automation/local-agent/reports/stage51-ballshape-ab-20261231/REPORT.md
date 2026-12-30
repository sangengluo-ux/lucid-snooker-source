# Lucid Snooker — Local Evidence Inventory

- Status: **READY_FOR_VISUAL_REVIEW**
- Task: stage51-ballshape-ab-20261231
- Stage: 51
- A commit: 6826c850d8924f73e005f478be3775bafbd4f3fa
- B commit: b67a05bff4b159a9ec552ca27e79e58cc561bb5e
- Created UTC: 2026-12-30T23:25:12.8837087Z

## Screenshot pairing

- A screenshots: 7
- B screenshots: 7
- Matched names: 7

| File | A dimensions | B dimensions | Dimensions match | SHA-256 identical |
|---|---:|---:|---|---|
| lucid_visual_capture.png | 1920x1080 | 1920x1080 | True | False |
| views/colors.png | 1920x1080 | 1920x1080 | True | False |
| views/cw.png | 1920x1080 | 1920x1080 | True | False |
| views/panorama.png | 1920x1080 | 1920x1080 | True | False |
| views/r1.png | 1920x1080 | 1920x1080 | True | False |
| views/sr.png | 1920x1080 | 1920x1080 | True | False |
| views/w1.png | 1920x1080 | 1920x1080 | True | False |

## Pixel and performance metrics

- Mean absolute channel difference: 0.0120
- Changed pixel fraction (>8): 0.063%
- White-ball clipped fraction A/B: 25.373% / 23.881%
- Red-ball mean clipped fraction A/B: 15.287% / 0.000%
- Mean FPS A/B: 182.8 / 183.1
- P05 FPS estimate A/B: 177.6 / 178.1
- P95 frame time A/B: 5.63 ms / 5.61 ms
- P99 frame time A/B: 5.77 ms / 5.70 ms
- Max frame time A/B: 5.78 ms / 5.74 ms
- Frames over 10 ms A/B: 0 / 0 of 120 / 120
- Frames over 16.67 ms A/B: 0 / 0

## Issues

No inventory or pairing issues were detected.

## Evidence hashes

### A

- A/captures/views/colors.png — 2422114 bytes — SHA-256 bace628a6d0fd5874346a29f338c872a3b01ed915b23134d8b1a35eec921f36d
- A/captures/views/cw.png — 2393989 bytes — SHA-256 d3a960d0fec5a9860151c27dfad5364c3b01f100f96af53b8f20b6aa3242ec7e
- A/captures/views/panorama.png — 1922170 bytes — SHA-256 b7534a234a495020a67caf618e6aedf2b5c85cfdd3f42c423e7ccb0cd1d4ffa5
- A/captures/views/r1.png — 2158581 bytes — SHA-256 d4d2c56c05cbcd05b695d545870d0a75bb26001eaf8c72d4874eeb89b1a72cec
- A/captures/views/sr.png — 2732994 bytes — SHA-256 cc64635d533ce87a7146b72ada9a1b5c385232056ea8cd18f4afacd1a37976bd
- A/captures/views/w1.png — 2779665 bytes — SHA-256 dcdbc499956db556052e1d6667a7ce62debd474b66b479b7d587b746b188dae5
- A/captures/lucid_visual_capture.png — 1814268 bytes — SHA-256 e3588850d606e4a678c8bd48adab9f28159bea1a8772f094c84ab01651c3eba8

### B

- B/captures/views/colors.png — 2421679 bytes — SHA-256 b75621d9525060278d4c8f34d5d79f0bf0016e20365fe8f962226632569d63a0
- B/captures/views/cw.png — 2394371 bytes — SHA-256 db22e4ceafd6c5cace86530a7eaf51645064f5638c51f68c4a931636dbde206e
- B/captures/views/panorama.png — 1922046 bytes — SHA-256 ec3cc486ab844831ab15e995298f78ec838d20c7b8ed792351b59436fbf4ad7f
- B/captures/views/r1.png — 2157248 bytes — SHA-256 9c0c34f55030106de6383b27996aed926b517aa2c456df518b6361389c7271bd
- B/captures/views/sr.png — 2727635 bytes — SHA-256 6523f33161271066a32eeb6f8d758c309a42b9d73ea884be886793c4cabbb014
- B/captures/views/w1.png — 2779496 bytes — SHA-256 6655e7b3eac6b63e9dcd930d6a5e36ffe34cf95a6f6cb2a12706d81d181aba36
- B/captures/lucid_visual_capture.png — 1813955 bytes — SHA-256 bdf22c80d901b7874096ea9e72b159f96c7ff66c12fb9a2b42d80f8c06168f36

## Scope and limitations

This report includes quantitative pixel and frame-time metrics when paired capture metadata is present. These metrics are diagnostic evidence, not an automatic quality pass or A/B winner. Matching image dimensions alone do not prove identical camera state or comparable rendering conditions. Log contents are not copied into this report; only file names, sizes, and hashes are recorded.

This report-builder step itself did not launch Godot, modify game source, access a network or credential store, upload a report, or delete files. The capture process and its runtime logs are recorded separately in this run.

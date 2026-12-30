# Lucid Snooker — Local Evidence Inventory

- Status: **READY_FOR_VISUAL_REVIEW**
- Task: stage52-contract-ab-20261231
- Stage: 52
- A commit: b67a05bff4b159a9ec552ca27e79e58cc561bb5e
- B commit: d558417eb23960b65b2000aaebff63e9db5a668a
- Created UTC: 2026-12-30T23:28:17.6788221Z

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

- Mean absolute channel difference: 0.0401
- Changed pixel fraction (>8): 0.315%
- White-ball clipped fraction A/B: 23.881% / 23.881%
- Red-ball mean clipped fraction A/B: 0.000% / 0.000%
- Mean FPS A/B: 182.8 / 182.6
- P05 FPS estimate A/B: 177.7 / 176.0
- P95 frame time A/B: 5.63 ms / 5.68 ms
- P99 frame time A/B: 5.71 ms / 5.76 ms
- Max frame time A/B: 5.74 ms / 5.77 ms
- Frames over 10 ms A/B: 0 / 0 of 120 / 120
- Frames over 16.67 ms A/B: 0 / 0

## Issues

No inventory or pairing issues were detected.

## Evidence hashes

### A

- A/captures/views/colors.png — 2421679 bytes — SHA-256 b75621d9525060278d4c8f34d5d79f0bf0016e20365fe8f962226632569d63a0
- A/captures/views/cw.png — 2394371 bytes — SHA-256 db22e4ceafd6c5cace86530a7eaf51645064f5638c51f68c4a931636dbde206e
- A/captures/views/panorama.png — 1922046 bytes — SHA-256 ec3cc486ab844831ab15e995298f78ec838d20c7b8ed792351b59436fbf4ad7f
- A/captures/views/r1.png — 2157248 bytes — SHA-256 9c0c34f55030106de6383b27996aed926b517aa2c456df518b6361389c7271bd
- A/captures/views/sr.png — 2727635 bytes — SHA-256 6523f33161271066a32eeb6f8d758c309a42b9d73ea884be886793c4cabbb014
- A/captures/views/w1.png — 2779496 bytes — SHA-256 6655e7b3eac6b63e9dcd930d6a5e36ffe34cf95a6f6cb2a12706d81d181aba36
- A/captures/lucid_visual_capture.png — 1813955 bytes — SHA-256 bdf22c80d901b7874096ea9e72b159f96c7ff66c12fb9a2b42d80f8c06168f36

### B

- B/captures/views/colors.png — 2421761 bytes — SHA-256 c0994611cc6f145268adf35193506fff8f713b2ad20a8ebb08036a0e6c3eb98d
- B/captures/views/cw.png — 2395072 bytes — SHA-256 070d650ddff29f528b8d2bfa605d508680313beef5e317da6b6116f90f3177a4
- B/captures/views/panorama.png — 1923232 bytes — SHA-256 72dbeaead4e0eed1f34c76e87ec743b387a4e67fb68bd96885d15f2361ab2d19
- B/captures/views/r1.png — 2157682 bytes — SHA-256 f212407cff2a7a7f70a200921f2a816f4d5e33e0b8afb2a7a751ba869aea8d12
- B/captures/views/sr.png — 2721711 bytes — SHA-256 be29257c5f32ce07cd3735734f08d2bd5b14f983ef392e44667125fb00001722
- B/captures/views/w1.png — 2779034 bytes — SHA-256 379c7f4f421efadf05ccff2745b8f0202bb1c628a3b4752fe21e5a9c7c3cf231
- B/captures/lucid_visual_capture.png — 1816476 bytes — SHA-256 17f88edf0d081fe81859088900c672b0cba806bb61bae92020b5b312bbd5d2b7

## Scope and limitations

This report includes quantitative pixel and frame-time metrics when paired capture metadata is present. These metrics are diagnostic evidence, not an automatic quality pass or A/B winner. Matching image dimensions alone do not prove identical camera state or comparable rendering conditions. Log contents are not copied into this report; only file names, sizes, and hashes are recorded.

This report-builder step itself did not launch Godot, modify game source, access a network or credential store, upload a report, or delete files. The capture process and its runtime logs are recorded separately in this run.

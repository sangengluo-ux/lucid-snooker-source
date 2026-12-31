# Lucid Snooker — Local Evidence Inventory

- Status: **READY_FOR_VISUAL_REVIEW**
- Task: stage53-pocket-ab-20261231
- Stage: 53
- A commit: 0c51d12421a006ae11bb102b01f184080ce7f848
- B commit: 95aa440f5e98019234ee08eca8aaa73b558cdb0f
- Created UTC: 2026-12-31T00:05:22.8042783Z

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
| views/sr.png | 1920x1080 | 1920x1080 | True | True |
| views/w1.png | 1920x1080 | 1920x1080 | True | False |

## Pixel and performance metrics

- Mean absolute channel difference: 0.3665
- Changed pixel fraction (>8): 1.463%
- White-ball clipped fraction A/B: 23.881% / 23.881%
- Red-ball mean clipped fraction A/B: 0.000% / 0.000%
- Mean FPS A/B: 182.9 / 183.0
- P05 FPS estimate A/B: 177.8 / 177.8
- P95 frame time A/B: 5.62 ms / 5.62 ms
- P99 frame time A/B: 5.73 ms / 5.71 ms
- Max frame time A/B: 5.79 ms / 5.74 ms
- Frames over 10 ms A/B: 0 / 0 of 120 / 120
- Frames over 16.67 ms A/B: 0 / 0

## Issues

No inventory or pairing issues were detected.

## Evidence hashes

### A

- A/captures/views/colors.png — 2421761 bytes — SHA-256 c0994611cc6f145268adf35193506fff8f713b2ad20a8ebb08036a0e6c3eb98d
- A/captures/views/cw.png — 2395072 bytes — SHA-256 070d650ddff29f528b8d2bfa605d508680313beef5e317da6b6116f90f3177a4
- A/captures/views/panorama.png — 1923232 bytes — SHA-256 72dbeaead4e0eed1f34c76e87ec743b387a4e67fb68bd96885d15f2361ab2d19
- A/captures/views/r1.png — 2157682 bytes — SHA-256 f212407cff2a7a7f70a200921f2a816f4d5e33e0b8afb2a7a751ba869aea8d12
- A/captures/views/sr.png — 2721711 bytes — SHA-256 be29257c5f32ce07cd3735734f08d2bd5b14f983ef392e44667125fb00001722
- A/captures/views/w1.png — 2779034 bytes — SHA-256 379c7f4f421efadf05ccff2745b8f0202bb1c628a3b4752fe21e5a9c7c3cf231
- A/captures/lucid_visual_capture.png — 1816476 bytes — SHA-256 17f88edf0d081fe81859088900c672b0cba806bb61bae92020b5b312bbd5d2b7

### B

- B/captures/views/colors.png — 2419844 bytes — SHA-256 ee2ff82e67868308302e9889e4769f5cc62918bb5e4a0521a9fafaf7156750b2
- B/captures/views/cw.png — 2390710 bytes — SHA-256 0fd4f974a45f5b193eb85641ef6469c998e824e4beb00000f25a1f737f1d6cc2
- B/captures/views/panorama.png — 1922689 bytes — SHA-256 8a4904dfb179f849c2751c57a0e99301876446b6c279615bf88300d396b529fa
- B/captures/views/r1.png — 2157375 bytes — SHA-256 d266b410c407eea9cdce753799bf8bc02cfe87338d17ed36d619a912329f7d9a
- B/captures/views/sr.png — 2721711 bytes — SHA-256 be29257c5f32ce07cd3735734f08d2bd5b14f983ef392e44667125fb00001722
- B/captures/views/w1.png — 2779038 bytes — SHA-256 9771ef33d2dfca8472918ee4dacea16267701793f0f3c0ffaa0217dd78778742
- B/captures/lucid_visual_capture.png — 1813678 bytes — SHA-256 444117ff5b7a7d2c0ef9300702156c9a856e2d6f50b7db88211e6bdeb23c3590

## Scope and limitations

This report includes quantitative pixel and frame-time metrics when paired capture metadata is present. These metrics are diagnostic evidence, not an automatic quality pass or A/B winner. Matching image dimensions alone do not prove identical camera state or comparable rendering conditions. Log contents are not copied into this report; only file names, sizes, and hashes are recorded.

This report-builder step itself did not launch Godot, modify game source, access a network or credential store, upload a report, or delete files. The capture process and its runtime logs are recorded separately in this run.

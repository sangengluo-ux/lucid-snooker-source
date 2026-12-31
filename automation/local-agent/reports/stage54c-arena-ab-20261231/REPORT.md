# Lucid Snooker — Local Evidence Inventory

- Status: **READY_FOR_VISUAL_REVIEW**
- Task: stage54c-arena-ab-20261231
- Stage: 54
- A commit: 55e8f66a231ba40c1cc97d8bd7f31421df27e520
- B commit: 11516f11138778569d7ec57ba4987b327e9ab527
- Created UTC: 2026-12-31T00:44:08.1585529Z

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

- Mean absolute channel difference: 0.0811
- Changed pixel fraction (>8): 0.116%
- White-ball clipped fraction A/B: 23.881% / 23.881%
- Red-ball mean clipped fraction A/B: 0.000% / 0.000%
- Mean FPS A/B: 183.0 / 183.6
- P05 FPS estimate A/B: 178.4 / 177.6
- P95 frame time A/B: 5.61 ms / 5.63 ms
- P99 frame time A/B: 5.75 ms / 5.71 ms
- Max frame time A/B: 5.76 ms / 5.71 ms
- Frames over 10 ms A/B: 0 / 0 of 120 / 120
- Frames over 16.67 ms A/B: 0 / 0

## Issues

No inventory or pairing issues were detected.

## Evidence hashes

### A

- A/captures/views/colors.png — 2419844 bytes — SHA-256 ee2ff82e67868308302e9889e4769f5cc62918bb5e4a0521a9fafaf7156750b2
- A/captures/views/cw.png — 2390710 bytes — SHA-256 0fd4f974a45f5b193eb85641ef6469c998e824e4beb00000f25a1f737f1d6cc2
- A/captures/views/panorama.png — 1922689 bytes — SHA-256 8a4904dfb179f849c2751c57a0e99301876446b6c279615bf88300d396b529fa
- A/captures/views/r1.png — 2157375 bytes — SHA-256 d266b410c407eea9cdce753799bf8bc02cfe87338d17ed36d619a912329f7d9a
- A/captures/views/sr.png — 2721711 bytes — SHA-256 be29257c5f32ce07cd3735734f08d2bd5b14f983ef392e44667125fb00001722
- A/captures/views/w1.png — 2779038 bytes — SHA-256 9771ef33d2dfca8472918ee4dacea16267701793f0f3c0ffaa0217dd78778742
- A/captures/lucid_visual_capture.png — 1813678 bytes — SHA-256 444117ff5b7a7d2c0ef9300702156c9a856e2d6f50b7db88211e6bdeb23c3590

### B

- B/captures/views/colors.png — 2419788 bytes — SHA-256 2f0897eb24315a9849142c1493bf7cf6e57169f4a1a19b4d09892a5a37cb4ec4
- B/captures/views/cw.png — 2357076 bytes — SHA-256 2a5fb9ba4789697bb9d534e414073e0ed4b0afd2f7872e3cd4d85fd888bc4409
- B/captures/views/panorama.png — 1762643 bytes — SHA-256 eadeaff238ed13d3fc798655ac54b3521a54dfbcffdc07c55d0550a9703254ed
- B/captures/views/r1.png — 2157031 bytes — SHA-256 40138b63902db3d2471e61788d2e87a3b72627d38b46919940a36f5c18595b62
- B/captures/views/sr.png — 2722164 bytes — SHA-256 0043db14517080b461310b49c8ea75b1df909627bbb0ffc16312fe5d01c9ac7e
- B/captures/views/w1.png — 2779426 bytes — SHA-256 a80429250aaf6d9cc60896d596427012ffd2ee27a49992c02db4b253e9a46e57
- B/captures/lucid_visual_capture.png — 1807715 bytes — SHA-256 754ff9760b048a2cd6d09b9d5be8624a088d0153214ba048aa51a589b3c78957

## Scope and limitations

This report includes quantitative pixel and frame-time metrics when paired capture metadata is present. These metrics are diagnostic evidence, not an automatic quality pass or A/B winner. Matching image dimensions alone do not prove identical camera state or comparable rendering conditions. Log contents are not copied into this report; only file names, sizes, and hashes are recorded.

This report-builder step itself did not launch Godot, modify game source, access a network or credential store, upload a report, or delete files. The capture process and its runtime logs are recorded separately in this run.

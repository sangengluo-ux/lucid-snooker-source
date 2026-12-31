# Lucid Snooker — Local Evidence Inventory

- Status: **READY_FOR_VISUAL_REVIEW**
- Task: stage55-chair-ab-20261231
- Stage: 55
- A commit: 32d882057bf5691d06db21728b49d2a59eae407c
- B commit: f082e313a19719095b46442c6597e725a87d8457
- Created UTC: 2026-12-31T00:57:09.1595972Z

## Screenshot pairing

- A screenshots: 7
- B screenshots: 7
- Matched names: 7

| File | A dimensions | B dimensions | Dimensions match | SHA-256 identical |
|---|---:|---:|---|---|
| lucid_visual_capture.png | 1920x1080 | 1920x1080 | True | False |
| views/colors.png | 1920x1080 | 1920x1080 | True | True |
| views/cw.png | 1920x1080 | 1920x1080 | True | False |
| views/panorama.png | 1920x1080 | 1920x1080 | True | False |
| views/r1.png | 1920x1080 | 1920x1080 | True | False |
| views/sr.png | 1920x1080 | 1920x1080 | True | True |
| views/w1.png | 1920x1080 | 1920x1080 | True | True |

## Pixel and performance metrics

- Mean absolute channel difference: 0.1875
- Changed pixel fraction (>8): 0.811%
- White-ball clipped fraction A/B: 23.881% / 23.881%
- Red-ball mean clipped fraction A/B: 0.000% / 0.000%
- Mean FPS A/B: 183.4 / 184.1
- P05 FPS estimate A/B: 177.1 / 177.9
- P95 frame time A/B: 5.65 ms / 5.62 ms
- P99 frame time A/B: 5.69 ms / 5.66 ms
- Max frame time A/B: 5.72 ms / 5.67 ms
- Frames over 10 ms A/B: 0 / 0 of 120 / 120
- Frames over 16.67 ms A/B: 0 / 0

## Issues

No inventory or pairing issues were detected.

## Evidence hashes

### A

- A/captures/views/colors.png — 2419788 bytes — SHA-256 2f0897eb24315a9849142c1493bf7cf6e57169f4a1a19b4d09892a5a37cb4ec4
- A/captures/views/cw.png — 2357076 bytes — SHA-256 2a5fb9ba4789697bb9d534e414073e0ed4b0afd2f7872e3cd4d85fd888bc4409
- A/captures/views/panorama.png — 1762643 bytes — SHA-256 eadeaff238ed13d3fc798655ac54b3521a54dfbcffdc07c55d0550a9703254ed
- A/captures/views/r1.png — 2157031 bytes — SHA-256 40138b63902db3d2471e61788d2e87a3b72627d38b46919940a36f5c18595b62
- A/captures/views/sr.png — 2722164 bytes — SHA-256 0043db14517080b461310b49c8ea75b1df909627bbb0ffc16312fe5d01c9ac7e
- A/captures/views/w1.png — 2779426 bytes — SHA-256 a80429250aaf6d9cc60896d596427012ffd2ee27a49992c02db4b253e9a46e57
- A/captures/lucid_visual_capture.png — 1807715 bytes — SHA-256 754ff9760b048a2cd6d09b9d5be8624a088d0153214ba048aa51a589b3c78957

### B

- B/captures/views/colors.png — 2419788 bytes — SHA-256 2f0897eb24315a9849142c1493bf7cf6e57169f4a1a19b4d09892a5a37cb4ec4
- B/captures/views/cw.png — 2357079 bytes — SHA-256 d7e7653d0cafd2a5263087b57d152cab3f24d320a21e3cd891878a16e0f01a2c
- B/captures/views/panorama.png — 1745208 bytes — SHA-256 dd6c5c2ef9171c1d92355e4c85ccc8fd5dc05effb54071e57ebe8fbf76171d18
- B/captures/views/r1.png — 2157033 bytes — SHA-256 8261c64a406762b8aa6fcabdb71ce7742622fde8d654f089620a439a57af4ee8
- B/captures/views/sr.png — 2722164 bytes — SHA-256 0043db14517080b461310b49c8ea75b1df909627bbb0ffc16312fe5d01c9ac7e
- B/captures/views/w1.png — 2779426 bytes — SHA-256 a80429250aaf6d9cc60896d596427012ffd2ee27a49992c02db4b253e9a46e57
- B/captures/lucid_visual_capture.png — 1798496 bytes — SHA-256 527b06d2e7faf955584874a0c0dcbd9f2e74836bce54c1b1118b1414c2ee51a5

## Scope and limitations

This report includes quantitative pixel and frame-time metrics when paired capture metadata is present. These metrics are diagnostic evidence, not an automatic quality pass or A/B winner. Matching image dimensions alone do not prove identical camera state or comparable rendering conditions. Log contents are not copied into this report; only file names, sizes, and hashes are recorded.

This report-builder step itself did not launch Godot, modify game source, access a network or credential store, upload a report, or delete files. The capture process and its runtime logs are recorded separately in this run.

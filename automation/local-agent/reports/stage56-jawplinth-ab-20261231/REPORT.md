# Lucid Snooker — Local Evidence Inventory

- Status: **READY_FOR_VISUAL_REVIEW**
- Task: stage56-jawplinth-ab-20261231
- Stage: 56
- A commit: 12489b134379c4c971ee2b1539caee8537ccacdd
- B commit: 69348e3766924738264b3f07fea37e4bd53b87d0
- Created UTC: 2026-12-31T01:06:24.0226614Z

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

- Mean absolute channel difference: 0.1674
- Changed pixel fraction (>8): 0.820%
- White-ball clipped fraction A/B: 23.881% / 23.881%
- Red-ball mean clipped fraction A/B: 0.000% / 0.000%
- Mean FPS A/B: 184.4 / 184.1
- P05 FPS estimate A/B: 180.2 / 178.4
- P95 frame time A/B: 5.55 ms / 5.60 ms
- P99 frame time A/B: 5.70 ms / 5.70 ms
- Max frame time A/B: 5.70 ms / 5.71 ms
- Frames over 10 ms A/B: 0 / 0 of 120 / 120
- Frames over 16.67 ms A/B: 0 / 0

## Issues

No inventory or pairing issues were detected.

## Evidence hashes

### A

- A/captures/views/colors.png — 2419788 bytes — SHA-256 2f0897eb24315a9849142c1493bf7cf6e57169f4a1a19b4d09892a5a37cb4ec4
- A/captures/views/cw.png — 2357079 bytes — SHA-256 d7e7653d0cafd2a5263087b57d152cab3f24d320a21e3cd891878a16e0f01a2c
- A/captures/views/panorama.png — 1745208 bytes — SHA-256 dd6c5c2ef9171c1d92355e4c85ccc8fd5dc05effb54071e57ebe8fbf76171d18
- A/captures/views/r1.png — 2157033 bytes — SHA-256 8261c64a406762b8aa6fcabdb71ce7742622fde8d654f089620a439a57af4ee8
- A/captures/views/sr.png — 2722164 bytes — SHA-256 0043db14517080b461310b49c8ea75b1df909627bbb0ffc16312fe5d01c9ac7e
- A/captures/views/w1.png — 2779426 bytes — SHA-256 a80429250aaf6d9cc60896d596427012ffd2ee27a49992c02db4b253e9a46e57
- A/captures/lucid_visual_capture.png — 1798496 bytes — SHA-256 527b06d2e7faf955584874a0c0dcbd9f2e74836bce54c1b1118b1414c2ee51a5

### B

- B/captures/views/colors.png — 2414186 bytes — SHA-256 ad5b9686131a2de2f601f678cec25c2fdd92bf15f3ce9814c1b6149c8f2c8771
- B/captures/views/cw.png — 2350910 bytes — SHA-256 3639f10f333cf12598f6c5dc71737ce2c59bd614cb2b484f52b66e914a3391ef
- B/captures/views/panorama.png — 1768163 bytes — SHA-256 bd5706a06c2f9c8292c6636385afda49c8827b4dc2b5125231357dc62078cabe
- B/captures/views/r1.png — 2154124 bytes — SHA-256 8e05156252f4756a5c733a7f001244709b0bc076aa002a6b7d8c9f5aa189de65
- B/captures/views/sr.png — 2722164 bytes — SHA-256 0043db14517080b461310b49c8ea75b1df909627bbb0ffc16312fe5d01c9ac7e
- B/captures/views/w1.png — 2779426 bytes — SHA-256 1be169263b384cd131228372736e403c3ff3f67b32cecf7726ff9042901b0b4e
- B/captures/lucid_visual_capture.png — 1813681 bytes — SHA-256 f486ced6f45efe2039e789bf817d515907f9b58cc5d6f46a867fbf272cc8cd22

## Scope and limitations

This report includes quantitative pixel and frame-time metrics when paired capture metadata is present. These metrics are diagnostic evidence, not an automatic quality pass or A/B winner. Matching image dimensions alone do not prove identical camera state or comparable rendering conditions. Log contents are not copied into this report; only file names, sizes, and hashes are recorded.

This report-builder step itself did not launch Godot, modify game source, access a network or credential store, upload a report, or delete files. The capture process and its runtime logs are recorded separately in this run.

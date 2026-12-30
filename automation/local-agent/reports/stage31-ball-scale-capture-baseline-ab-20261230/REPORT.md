# Lucid Snooker — Local Evidence Inventory

- Status: **READY_FOR_VISUAL_REVIEW**
- Task: stage31-ball-scale-capture-baseline-ab-20261230
- Stage: 31
- A commit: a97503602ce48181ee59a5d6e34089ca1d24ac8f
- B commit: ea5d8e5ecd787df9430905f558fd7454649b6a8b
- Created UTC: 2026-12-30T13:08:33.1906238Z

## Screenshot pairing

- A screenshots: 7
- B screenshots: 7
- Matched names: 7

| File | A dimensions | B dimensions | Dimensions match | SHA-256 identical |
|---|---:|---:|---|---|
| lucid_visual_capture.png | 1920x1080 | 1920x1080 | True | True |
| views/colors.png | 1920x1080 | 1920x1080 | True | True |
| views/cw.png | 1920x1080 | 1920x1080 | True | True |
| views/panorama.png | 1920x1080 | 1920x1080 | True | True |
| views/r1.png | 1920x1080 | 1920x1080 | True | True |
| views/sr.png | 1920x1080 | 1920x1080 | True | True |
| views/w1.png | 1920x1080 | 1920x1080 | True | True |

## Pixel and performance metrics

- Mean absolute channel difference: 0.0000
- Changed pixel fraction (>8): 0.000%
- White-ball clipped fraction A/B: 35.821% / 35.821%
- Red-ball mean clipped fraction A/B: 35.413% / 35.413%
- Mean FPS A/B: 283.6 / 284.9
- P05 FPS estimate A/B: 266.0 / 267.7
- P95 frame time A/B: 3.76 ms / 3.74 ms
- P99 frame time A/B: 3.90 ms / 3.83 ms
- Max frame time A/B: 3.93 ms / 3.86 ms
- Frames over 10 ms A/B: 0 / 0 of 120 / 120
- Frames over 16.67 ms A/B: 0 / 0

## Issues

No inventory or pairing issues were detected.

## Evidence hashes

### A

- A/captures/views/colors.png — 2015713 bytes — SHA-256 b5dcfe9ad7e5b84ecfbd54527a65b9ccab6ea674adc059d658988f7ce41b46aa
- A/captures/views/cw.png — 1724302 bytes — SHA-256 816296d9549f351d54d63f03a2e8c6f9117232a973ca88226d83010163e60033
- A/captures/views/panorama.png — 1922452 bytes — SHA-256 b47cdbb6611186b6cd51501a0a6f58f4b9f58ccdfca879cc297da67214b6efc8
- A/captures/views/r1.png — 2098332 bytes — SHA-256 c8f591dcb8a96dbfff00c8bc422e8ec8c4f53a49fc840308cbdb28a73e30ff71
- A/captures/views/sr.png — 1814990 bytes — SHA-256 aa553dd33f4dc06a1109b463b3d513bf637967aa976d93b8e516e00503550998
- A/captures/views/w1.png — 1853565 bytes — SHA-256 ca99607251d3fc107887e69974bf41fa3853ace5cdf94754a48d9f10a3e3a988
- A/captures/lucid_visual_capture.png — 1782242 bytes — SHA-256 0a7b114450d6c8f0daf70f2ede6695663e339e64ef2f99e8b34fe5ea145a9071

### B

- B/captures/views/colors.png — 2015713 bytes — SHA-256 b5dcfe9ad7e5b84ecfbd54527a65b9ccab6ea674adc059d658988f7ce41b46aa
- B/captures/views/cw.png — 1724302 bytes — SHA-256 816296d9549f351d54d63f03a2e8c6f9117232a973ca88226d83010163e60033
- B/captures/views/panorama.png — 1922452 bytes — SHA-256 b47cdbb6611186b6cd51501a0a6f58f4b9f58ccdfca879cc297da67214b6efc8
- B/captures/views/r1.png — 2098332 bytes — SHA-256 c8f591dcb8a96dbfff00c8bc422e8ec8c4f53a49fc840308cbdb28a73e30ff71
- B/captures/views/sr.png — 1814990 bytes — SHA-256 aa553dd33f4dc06a1109b463b3d513bf637967aa976d93b8e516e00503550998
- B/captures/views/w1.png — 1853565 bytes — SHA-256 ca99607251d3fc107887e69974bf41fa3853ace5cdf94754a48d9f10a3e3a988
- B/captures/lucid_visual_capture.png — 1782242 bytes — SHA-256 0a7b114450d6c8f0daf70f2ede6695663e339e64ef2f99e8b34fe5ea145a9071

## Scope and limitations

This report includes quantitative pixel and frame-time metrics when paired capture metadata is present. These metrics are diagnostic evidence, not an automatic quality pass or A/B winner. Matching image dimensions alone do not prove identical camera state or comparable rendering conditions. Log contents are not copied into this report; only file names, sizes, and hashes are recorded.

This report-builder step itself did not launch Godot, modify game source, access a network or credential store, upload a report, or delete files. The capture process and its runtime logs are recorded separately in this run.

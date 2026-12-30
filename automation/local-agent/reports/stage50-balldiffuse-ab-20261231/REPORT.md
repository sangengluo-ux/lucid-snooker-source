# Lucid Snooker — Local Evidence Inventory

- Status: **READY_FOR_VISUAL_REVIEW**
- Task: stage50-balldiffuse-ab-20261231
- Stage: 50
- A commit: 4e0c21c3d8669e4eec6e1312b7e0c1c27d77746b
- B commit: 236bec3564a99242fbcfccde5efddb668cf943ba
- Created UTC: 2026-12-30T23:18:44.3787949Z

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

- Mean absolute channel difference: 0.0062
- Changed pixel fraction (>8): 0.073%
- White-ball clipped fraction A/B: 20.896% / 25.373%
- Red-ball mean clipped fraction A/B: 0.000% / 15.287%
- Mean FPS A/B: 183.0 / 183.2
- P05 FPS estimate A/B: 178.2 / 178.3
- P95 frame time A/B: 5.61 ms / 5.61 ms
- P99 frame time A/B: 5.69 ms / 5.70 ms
- Max frame time A/B: 5.76 ms / 5.74 ms
- Frames over 10 ms A/B: 0 / 0 of 120 / 120
- Frames over 16.67 ms A/B: 0 / 0

## Issues

No inventory or pairing issues were detected.

## Evidence hashes

### A

- A/captures/views/colors.png — 2421849 bytes — SHA-256 5f176f2b2f5a590d4f99776a58396941caceacd7b3b95759c0deb253f7bfe7e5
- A/captures/views/cw.png — 2393457 bytes — SHA-256 1a026595f0d0619c90545c85acd6d7364e8bdb80c4ef1127f4087ce910543eb0
- A/captures/views/panorama.png — 1922092 bytes — SHA-256 edcd39139bb915f5439370880e85ef6417e59a4dcd92b3128c3db9c57cb8c6c8
- A/captures/views/r1.png — 2158529 bytes — SHA-256 23067b6a708ee49095d8a0273ff0161275d28bdcbd60d230ecec42c8aaaed97b
- A/captures/views/sr.png — 2731512 bytes — SHA-256 1cb4c7b93411826d4e016eb71e94e7249017697c5bd8a9ff3bfcffcc8f7f6f07
- A/captures/views/w1.png — 2779830 bytes — SHA-256 17f02ea8ceef984046ac59171508df3a2cd9e02793a74e451b97a8eeb4f78f46
- A/captures/lucid_visual_capture.png — 1814232 bytes — SHA-256 0484236e53e33081c7cbe98d534e69aebc6963fd71236344217f426a167acda8

### B

- B/captures/views/colors.png — 2422114 bytes — SHA-256 bace628a6d0fd5874346a29f338c872a3b01ed915b23134d8b1a35eec921f36d
- B/captures/views/cw.png — 2393989 bytes — SHA-256 d3a960d0fec5a9860151c27dfad5364c3b01f100f96af53b8f20b6aa3242ec7e
- B/captures/views/panorama.png — 1922170 bytes — SHA-256 b7534a234a495020a67caf618e6aedf2b5c85cfdd3f42c423e7ccb0cd1d4ffa5
- B/captures/views/r1.png — 2158581 bytes — SHA-256 d4d2c56c05cbcd05b695d545870d0a75bb26001eaf8c72d4874eeb89b1a72cec
- B/captures/views/sr.png — 2732994 bytes — SHA-256 cc64635d533ce87a7146b72ada9a1b5c385232056ea8cd18f4afacd1a37976bd
- B/captures/views/w1.png — 2779665 bytes — SHA-256 dcdbc499956db556052e1d6667a7ce62debd474b66b479b7d587b746b188dae5
- B/captures/lucid_visual_capture.png — 1814268 bytes — SHA-256 e3588850d606e4a678c8bd48adab9f28159bea1a8772f094c84ab01651c3eba8

## Scope and limitations

This report includes quantitative pixel and frame-time metrics when paired capture metadata is present. These metrics are diagnostic evidence, not an automatic quality pass or A/B winner. Matching image dimensions alone do not prove identical camera state or comparable rendering conditions. Log contents are not copied into this report; only file names, sizes, and hashes are recorded.

This report-builder step itself did not launch Godot, modify game source, access a network or credential store, upload a report, or delete files. The capture process and its runtime logs are recorded separately in this run.

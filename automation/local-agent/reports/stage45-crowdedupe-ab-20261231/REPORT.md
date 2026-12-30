# Lucid Snooker — Local Evidence Inventory

- Status: **READY_FOR_VISUAL_REVIEW**
- Task: stage45-crowdedupe-ab-20261231
- Stage: 45
- A commit: 2f9f3078d5df0c35fb1afa98aa84e7f30e7b0ad1
- B commit: bcf0425467fd74fe814a688e85fa23d2977d8a7a
- Created UTC: 2026-12-30T22:14:18.0116974Z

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

- Mean absolute channel difference: 2.5098
- Changed pixel fraction (>8): 9.057%
- White-ball clipped fraction A/B: 11.940% / 11.940%
- Red-ball mean clipped fraction A/B: 1.659% / 1.659%
- Mean FPS A/B: 182.7 / 183.1
- P05 FPS estimate A/B: 177.5 / 178.1
- P95 frame time A/B: 5.63 ms / 5.61 ms
- P99 frame time A/B: 5.73 ms / 5.72 ms
- Max frame time A/B: 5.76 ms / 5.74 ms
- Frames over 10 ms A/B: 0 / 0 of 120 / 120
- Frames over 16.67 ms A/B: 0 / 0

## Issues

No inventory or pairing issues were detected.

## Evidence hashes

### A

- A/captures/views/colors.png — 2414502 bytes — SHA-256 b368ae27c71ebc5c05244c3ac2e9291fdde6cdb5f1fff97cb4a17dc36fc7ccc8
- A/captures/views/cw.png — 2400977 bytes — SHA-256 fcfbf799cb65af78a9ebad7e46c64cb31a7276a49eb1472886558bd012d88bf5
- A/captures/views/panorama.png — 1901812 bytes — SHA-256 788ccaedc13bcb784682f1c52b7b8596cf4464a7db7edd2785d1be6eabd0b121
- A/captures/views/r1.png — 2145982 bytes — SHA-256 17289fd1a971509379df1aeb89d78d96cb23c4d81f75332529536c8db7c0e7df
- A/captures/views/sr.png — 2701149 bytes — SHA-256 8f787fb62281b02cd0ce3c56caea5a138259a85e6ddc82c0d6c11d404522536a
- A/captures/views/w1.png — 2757625 bytes — SHA-256 63fc73451e293f1c9eac3ac4eecd82691da2a1b17be5a95f207e1de0352bda4e
- A/captures/lucid_visual_capture.png — 1807246 bytes — SHA-256 5757f8ec3031e8f9c7da69390a3fe45f0dbf933abbe4c1399290e74e839d9b39

### B

- B/captures/views/colors.png — 2413363 bytes — SHA-256 3f5036210189794a3fb15c068b9d6d5a3ba43ceb41d8a697ce77ec4510a8fa47
- B/captures/views/cw.png — 2381521 bytes — SHA-256 4ea1a73304c70d52e23617713f0996b56072e06be774b3e63b817705a270dc61
- B/captures/views/panorama.png — 1921973 bytes — SHA-256 6b00b6368f9ced8b1e7d523653349d5c27e682b0bdd56a75b42754f52fbab614
- B/captures/views/r1.png — 2140893 bytes — SHA-256 2882377f9d410f4cdf50c4a74fb6b663e48b987e7aac206654a0825340db6905
- B/captures/views/sr.png — 2701159 bytes — SHA-256 02ca63cb7e6531af17df9a6ebe59396e2ef3254ef20447560028e12180bdc1b1
- B/captures/views/w1.png — 2757612 bytes — SHA-256 c7c313f3c65d875059d35a77288b801829e389850287e9d37220417220c8ff69
- B/captures/lucid_visual_capture.png — 1813732 bytes — SHA-256 0c6d4583255bee78e2ef1416c60fb2aac50f8a85264ae1afdff2a8c8f102312f

## Scope and limitations

This report includes quantitative pixel and frame-time metrics when paired capture metadata is present. These metrics are diagnostic evidence, not an automatic quality pass or A/B winner. Matching image dimensions alone do not prove identical camera state or comparable rendering conditions. Log contents are not copied into this report; only file names, sizes, and hashes are recorded.

This report-builder step itself did not launch Godot, modify game source, access a network or credential store, upload a report, or delete files. The capture process and its runtime logs are recorded separately in this run.

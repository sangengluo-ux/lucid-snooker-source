# Lucid Snooker — Local Evidence Inventory

- Status: **READY_FOR_VISUAL_REVIEW**
- Task: stage34-blacklift-ab-20261231
- Stage: 34
- A commit: a5ecf7237a444e9ab94ce99dad7f249cdb869515
- B commit: d5658e2f3e660d7fda8412cd4dfd52b44fada5ee
- Created UTC: 2026-12-30T16:07:41.4836656Z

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

- Mean absolute channel difference: 8.0613
- Changed pixel fraction (>8): 45.822%
- White-ball clipped fraction A/B: 17.910% / 17.910%
- Red-ball mean clipped fraction A/B: 25.054% / 24.870%
- Mean FPS A/B: 274.9 / 262.7
- P05 FPS estimate A/B: 262.3 / 252.5
- P95 frame time A/B: 3.81 ms / 3.96 ms
- P99 frame time A/B: 3.84 ms / 3.98 ms
- Max frame time A/B: 3.84 ms / 3.98 ms
- Frames over 10 ms A/B: 0 / 0 of 120 / 120
- Frames over 16.67 ms A/B: 0 / 0

## Issues

No inventory or pairing issues were detected.

## Evidence hashes

### A

- A/captures/views/colors.png — 2447042 bytes — SHA-256 8561549b0cd8ee674753819f520b4935077c7bc3cb93f25ffe35b8ad6d3c61db
- A/captures/views/cw.png — 2145809 bytes — SHA-256 aa282d35b436e797b450b3baaa25c917e2799bf0ef23e7c2a501af5d50d2c977
- A/captures/views/panorama.png — 2131943 bytes — SHA-256 196a9f9e56204b05c10dc720544f895bbb474ef77bd9f9c3823379b90577174e
- A/captures/views/r1.png — 2540376 bytes — SHA-256 3f168c0ab12f9bf13bffee6b1277b87705ed5164d750655e3b191161d1974c96
- A/captures/views/sr.png — 2424999 bytes — SHA-256 9ebbb1606da839fb634f3b85a74f4c7940a0762328c8e6732a73d1c9936b1c01
- A/captures/views/w1.png — 2399917 bytes — SHA-256 acf534fa0ade51573030484192d68e6b0db9c3d8307301315c6e5b4e8e7c64c9
- A/captures/lucid_visual_capture.png — 1996262 bytes — SHA-256 df1acda33a3a01c8a9c2754f9085f06cf9fd270375bc13fc74acc3769194869c

### B

- B/captures/views/colors.png — 2444922 bytes — SHA-256 50d7d547ad373e0f50730690e031e030df678f8b75f778bc1b3d4b5e9306df62
- B/captures/views/cw.png — 2143247 bytes — SHA-256 83ba0845cd6d0aa2013ca4c3079f42925f7b6cffa2c87492af7c38829f0a10a5
- B/captures/views/panorama.png — 2090884 bytes — SHA-256 a8fd33b6551dfaf6a9de17fb07fac9db21fe08a13970e5f068c74c8516480619
- B/captures/views/r1.png — 2537659 bytes — SHA-256 c4b03c1bf70d921cb9d0551c66697c929df90fffab73c7666e3e2adc9a90fd25
- B/captures/views/sr.png — 2424525 bytes — SHA-256 55c4b9b15b42cc10a37b8c9f57ab3fe1c2766d2427c59eaf45b1ed7ba82a40d6
- B/captures/views/w1.png — 2400169 bytes — SHA-256 cc77ae20eb19be20cc12e6833a3d9dfe7f3efb70b7182dd59658cf2d438cda67
- B/captures/lucid_visual_capture.png — 1967784 bytes — SHA-256 8eeae6ebc205294791c9eca14a64393c38aa335119f02cd431f497855a15a7aa

## Scope and limitations

This report includes quantitative pixel and frame-time metrics when paired capture metadata is present. These metrics are diagnostic evidence, not an automatic quality pass or A/B winner. Matching image dimensions alone do not prove identical camera state or comparable rendering conditions. Log contents are not copied into this report; only file names, sizes, and hashes are recorded.

This report-builder step itself did not launch Godot, modify game source, access a network or credential store, upload a report, or delete files. The capture process and its runtime logs are recorded separately in this run.

# Lucid Snooker — Local Evidence Inventory

- Status: **READY_FOR_VISUAL_REVIEW**
- Task: stage33c-venue-ab-20261230
- Stage: 33
- A commit: 7d1d7fbe5f0672f2f31cb79d0c01ba1a4aa5a350
- B commit: 17419dea0b9dfe4a53c41614edeac74b86d165c8
- Created UTC: 2026-12-30T15:16:25.9736303Z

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

- Mean absolute channel difference: 7.8670
- Changed pixel fraction (>8): 50.310%
- White-ball clipped fraction A/B: 17.910% / 17.910%
- Red-ball mean clipped fraction A/B: 25.054% / 25.054%
- Mean FPS A/B: 274.8 / 274.9
- P05 FPS estimate A/B: 260.3 / 262.3
- P95 frame time A/B: 3.84 ms / 3.81 ms
- P99 frame time A/B: 3.88 ms / 3.97 ms
- Max frame time A/B: 3.91 ms / 4.00 ms
- Frames over 10 ms A/B: 0 / 0 of 120 / 120
- Frames over 16.67 ms A/B: 0 / 0

## Issues

No inventory or pairing issues were detected.

## Evidence hashes

### A

- A/captures/views/colors.png — 2447198 bytes — SHA-256 f336e3458cd218fbeafb9bd3518751447fe47be349a49258f944185cd941ad62
- A/captures/views/cw.png — 2137672 bytes — SHA-256 03df68f9fcd24acfef1c1b7b582a7820221a6eb1126cd8935f8d54ad345812fb
- A/captures/views/panorama.png — 2077239 bytes — SHA-256 33e31fe3bdeebb94279470a17f548c103e121ddf46c1262c22896dd0d43193e6
- A/captures/views/r1.png — 2538491 bytes — SHA-256 3be55dae8f7e5e5dc110fc6554af4a08000a32460cae616e42e3a03ed8dfe647
- A/captures/views/sr.png — 2424908 bytes — SHA-256 2a6ae3c0f804a7e56ffc1e600035f308e9c0a03133c44d4e48c6b166c90567e8
- A/captures/views/w1.png — 2399867 bytes — SHA-256 e0adc5100d51128d6c3301065882553d1a528ae520764fb1d57b5c9dcee37238
- A/captures/lucid_visual_capture.png — 1949967 bytes — SHA-256 e76b627fb3c45c54ae49c9f2884f6e6fd44adc3ab96aadd39991f022d6a96c17

### B

- B/captures/views/colors.png — 2447042 bytes — SHA-256 8561549b0cd8ee674753819f520b4935077c7bc3cb93f25ffe35b8ad6d3c61db
- B/captures/views/cw.png — 2145809 bytes — SHA-256 aa282d35b436e797b450b3baaa25c917e2799bf0ef23e7c2a501af5d50d2c977
- B/captures/views/panorama.png — 2131943 bytes — SHA-256 196a9f9e56204b05c10dc720544f895bbb474ef77bd9f9c3823379b90577174e
- B/captures/views/r1.png — 2540376 bytes — SHA-256 3f168c0ab12f9bf13bffee6b1277b87705ed5164d750655e3b191161d1974c96
- B/captures/views/sr.png — 2424999 bytes — SHA-256 9ebbb1606da839fb634f3b85a74f4c7940a0762328c8e6732a73d1c9936b1c01
- B/captures/views/w1.png — 2399917 bytes — SHA-256 acf534fa0ade51573030484192d68e6b0db9c3d8307301315c6e5b4e8e7c64c9
- B/captures/lucid_visual_capture.png — 1996262 bytes — SHA-256 df1acda33a3a01c8a9c2754f9085f06cf9fd270375bc13fc74acc3769194869c

## Scope and limitations

This report includes quantitative pixel and frame-time metrics when paired capture metadata is present. These metrics are diagnostic evidence, not an automatic quality pass or A/B winner. Matching image dimensions alone do not prove identical camera state or comparable rendering conditions. Log contents are not copied into this report; only file names, sizes, and hashes are recorded.

This report-builder step itself did not launch Godot, modify game source, access a network or credential store, upload a report, or delete files. The capture process and its runtime logs are recorded separately in this run.

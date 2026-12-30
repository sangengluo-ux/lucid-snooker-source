# Lucid Snooker — Local Evidence Inventory

- Status: **READY_FOR_VISUAL_REVIEW**
- Task: stage44-ledheight-ab-20261231
- Stage: 44
- A commit: 0007155fda71731bef17840e6b197d7be059b342
- B commit: 291703737aa47217aa8e1e02f43a77ccabe95daa
- Created UTC: 2026-12-30T22:11:06.5799719Z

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

- Mean absolute channel difference: 4.4666
- Changed pixel fraction (>8): 5.293%
- White-ball clipped fraction A/B: 11.940% / 11.940%
- Red-ball mean clipped fraction A/B: 1.659% / 1.659%
- Mean FPS A/B: 184.7 / 182.7
- P05 FPS estimate A/B: 179.2 / 178.4
- P95 frame time A/B: 5.58 ms / 5.61 ms
- P99 frame time A/B: 5.67 ms / 5.73 ms
- Max frame time A/B: 5.68 ms / 5.73 ms
- Frames over 10 ms A/B: 0 / 0 of 120 / 120
- Frames over 16.67 ms A/B: 0 / 0

## Issues

No inventory or pairing issues were detected.

## Evidence hashes

### A

- A/captures/views/colors.png — 2446509 bytes — SHA-256 842e7aa8edd37fe1bfe6c5d148cd796ca70ac6a165a62688696e8833ac6226c1
- A/captures/views/cw.png — 2289202 bytes — SHA-256 02b60b8f4522a983b13ddc8bf8bbea8dea23673e14acd393085cfc971aca6de2
- A/captures/views/panorama.png — 1905052 bytes — SHA-256 aeb8e06b0fbe69746e1a3473753af694e21d0b083d593e1fc1af8e171f28f67a
- A/captures/views/r1.png — 2103808 bytes — SHA-256 0a212a6a39c60cc70fe21d6e17b842dd1b47894293696561908292b692029728
- A/captures/views/sr.png — 2701147 bytes — SHA-256 f571dbe5888b0d1ddc44799989ac7c9567b366b01b5b5403eabec01780e46885
- A/captures/views/w1.png — 2757622 bytes — SHA-256 fe0af14c0a0a957b500d19ce129239d51274cd721b0cd12f7181a1214ee0a847
- A/captures/lucid_visual_capture.png — 1779661 bytes — SHA-256 8862156693bf9d665485df8f552e19e288e01fab2d6bf67824d8a767bbca68f4

### B

- B/captures/views/colors.png — 2414502 bytes — SHA-256 b368ae27c71ebc5c05244c3ac2e9291fdde6cdb5f1fff97cb4a17dc36fc7ccc8
- B/captures/views/cw.png — 2400977 bytes — SHA-256 fcfbf799cb65af78a9ebad7e46c64cb31a7276a49eb1472886558bd012d88bf5
- B/captures/views/panorama.png — 1901812 bytes — SHA-256 788ccaedc13bcb784682f1c52b7b8596cf4464a7db7edd2785d1be6eabd0b121
- B/captures/views/r1.png — 2145982 bytes — SHA-256 17289fd1a971509379df1aeb89d78d96cb23c4d81f75332529536c8db7c0e7df
- B/captures/views/sr.png — 2701149 bytes — SHA-256 8f787fb62281b02cd0ce3c56caea5a138259a85e6ddc82c0d6c11d404522536a
- B/captures/views/w1.png — 2757625 bytes — SHA-256 63fc73451e293f1c9eac3ac4eecd82691da2a1b17be5a95f207e1de0352bda4e
- B/captures/lucid_visual_capture.png — 1807246 bytes — SHA-256 5757f8ec3031e8f9c7da69390a3fe45f0dbf933abbe4c1399290e74e839d9b39

## Scope and limitations

This report includes quantitative pixel and frame-time metrics when paired capture metadata is present. These metrics are diagnostic evidence, not an automatic quality pass or A/B winner. Matching image dimensions alone do not prove identical camera state or comparable rendering conditions. Log contents are not copied into this report; only file names, sizes, and hashes are recorded.

This report-builder step itself did not launch Godot, modify game source, access a network or credential store, upload a report, or delete files. The capture process and its runtime logs are recorded separately in this run.

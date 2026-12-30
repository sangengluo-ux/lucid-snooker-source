# Lucid Snooker — Local Evidence Inventory

- Status: **READY_FOR_VISUAL_REVIEW**
- Task: stage43-ledcrowd-ab-20261231
- Stage: 43
- A commit: 3253db4fc02e743e399727931ad7bceb14b90055
- B commit: 30c30dacefd175e1fbebc4ab32ec7bb21c842ae3
- Created UTC: 2026-12-30T21:57:22.9956855Z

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

- Mean absolute channel difference: 3.0910
- Changed pixel fraction (>8): 9.579%
- White-ball clipped fraction A/B: 11.940% / 11.940%
- Red-ball mean clipped fraction A/B: 1.659% / 1.659%
- Mean FPS A/B: 184.2 / 184.6
- P05 FPS estimate A/B: 178.7 / 178.9
- P95 frame time A/B: 5.60 ms / 5.59 ms
- P99 frame time A/B: 5.69 ms / 5.66 ms
- Max frame time A/B: 5.72 ms / 5.67 ms
- Frames over 10 ms A/B: 0 / 0 of 120 / 120
- Frames over 16.67 ms A/B: 0 / 0

## Issues

No inventory or pairing issues were detected.

## Evidence hashes

### A

- A/captures/views/colors.png — 2452241 bytes — SHA-256 dd1e7e90c54d6979df7f6393990fbaba306458b0b39b10c7e65f279bfc342157
- A/captures/views/cw.png — 2391857 bytes — SHA-256 1d8bfe1f945c97a0c49c8e33082563d6ba33809e3192071fb54af4239468d30b
- A/captures/views/panorama.png — 2029495 bytes — SHA-256 ccc2421ebe80e13db2718686dcf7560796ee3f579b47035926b40300ae7a5b44
- A/captures/views/r1.png — 2109586 bytes — SHA-256 ab3c63bcf12fe3359e7c3feb45a735c065b7c859b67cab307b363ccea16f2cb0
- A/captures/views/sr.png — 2701143 bytes — SHA-256 764f8ae39d0d2f3fff5125e79866b0d4ea9988b06a0cbe80f84eb6a05d5ebfbd
- A/captures/views/w1.png — 2757598 bytes — SHA-256 fbbe91f0ae87e29b96f21b240f444c06ada1739fa96a69615c69e7a06c2a9373
- A/captures/lucid_visual_capture.png — 1924342 bytes — SHA-256 b364bed1ae2b899b963e57070be9e760583f99e1e4342369351f4d7f877e34ee

### B

- B/captures/views/colors.png — 2446509 bytes — SHA-256 842e7aa8edd37fe1bfe6c5d148cd796ca70ac6a165a62688696e8833ac6226c1
- B/captures/views/cw.png — 2289202 bytes — SHA-256 02b60b8f4522a983b13ddc8bf8bbea8dea23673e14acd393085cfc971aca6de2
- B/captures/views/panorama.png — 1905052 bytes — SHA-256 aeb8e06b0fbe69746e1a3473753af694e21d0b083d593e1fc1af8e171f28f67a
- B/captures/views/r1.png — 2103808 bytes — SHA-256 0a212a6a39c60cc70fe21d6e17b842dd1b47894293696561908292b692029728
- B/captures/views/sr.png — 2701147 bytes — SHA-256 f571dbe5888b0d1ddc44799989ac7c9567b366b01b5b5403eabec01780e46885
- B/captures/views/w1.png — 2757622 bytes — SHA-256 fe0af14c0a0a957b500d19ce129239d51274cd721b0cd12f7181a1214ee0a847
- B/captures/lucid_visual_capture.png — 1779661 bytes — SHA-256 8862156693bf9d665485df8f552e19e288e01fab2d6bf67824d8a767bbca68f4

## Scope and limitations

This report includes quantitative pixel and frame-time metrics when paired capture metadata is present. These metrics are diagnostic evidence, not an automatic quality pass or A/B winner. Matching image dimensions alone do not prove identical camera state or comparable rendering conditions. Log contents are not copied into this report; only file names, sizes, and hashes are recorded.

This report-builder step itself did not launch Godot, modify game source, access a network or credential store, upload a report, or delete files. The capture process and its runtime logs are recorded separately in this run.

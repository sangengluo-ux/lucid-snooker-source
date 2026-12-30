# Lucid Snooker — Local Evidence Inventory

- Status: **READY_FOR_VISUAL_REVIEW**
- Task: stage42b-floor-ab-20261231
- Stage: 42
- A commit: b0911db174e4f327d50ea6864be81cd863a81a25
- B commit: 0d3698677ec83b7a1d41a93a2a37112ea23c67f8
- Created UTC: 2026-12-30T21:22:58.7121832Z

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

- Mean absolute channel difference: 0.7162
- Changed pixel fraction (>8): 0.002%
- White-ball clipped fraction A/B: 11.940% / 11.940%
- Red-ball mean clipped fraction A/B: 1.659% / 1.659%
- Mean FPS A/B: 184.3 / 184.2
- P05 FPS estimate A/B: 179.9 / 177.8
- P95 frame time A/B: 5.56 ms / 5.63 ms
- P99 frame time A/B: 5.61 ms / 5.69 ms
- Max frame time A/B: 5.69 ms / 5.72 ms
- Frames over 10 ms A/B: 0 / 0 of 120 / 120
- Frames over 16.67 ms A/B: 0 / 0

## Issues

No inventory or pairing issues were detected.

## Evidence hashes

### A

- A/captures/views/colors.png — 2452241 bytes — SHA-256 dd1e7e90c54d6979df7f6393990fbaba306458b0b39b10c7e65f279bfc342157
- A/captures/views/cw.png — 2391849 bytes — SHA-256 d9641a0dbe011712ce2d4aac7f136781fc38ffd0e81dfce01f560288059dc653
- A/captures/views/panorama.png — 2048630 bytes — SHA-256 9cf4525348800af7ecc62afb0f97b5353db87f0af1ac4f20c81fca062a9f53c4
- A/captures/views/r1.png — 2109633 bytes — SHA-256 cef3fcf6a7e6cad80d0838a27df434a9df99657e7af1ce35ab008a79016bd145
- A/captures/views/sr.png — 2701143 bytes — SHA-256 764f8ae39d0d2f3fff5125e79866b0d4ea9988b06a0cbe80f84eb6a05d5ebfbd
- A/captures/views/w1.png — 2757598 bytes — SHA-256 fbbe91f0ae87e29b96f21b240f444c06ada1739fa96a69615c69e7a06c2a9373
- A/captures/lucid_visual_capture.png — 1942366 bytes — SHA-256 c8549e862e33de94a763a0cf9192baf2742d92f148e9bc74faa61f19f1c5c4c1

### B

- B/captures/views/colors.png — 2452241 bytes — SHA-256 dd1e7e90c54d6979df7f6393990fbaba306458b0b39b10c7e65f279bfc342157
- B/captures/views/cw.png — 2391857 bytes — SHA-256 1d8bfe1f945c97a0c49c8e33082563d6ba33809e3192071fb54af4239468d30b
- B/captures/views/panorama.png — 2029495 bytes — SHA-256 ccc2421ebe80e13db2718686dcf7560796ee3f579b47035926b40300ae7a5b44
- B/captures/views/r1.png — 2109586 bytes — SHA-256 ab3c63bcf12fe3359e7c3feb45a735c065b7c859b67cab307b363ccea16f2cb0
- B/captures/views/sr.png — 2701143 bytes — SHA-256 764f8ae39d0d2f3fff5125e79866b0d4ea9988b06a0cbe80f84eb6a05d5ebfbd
- B/captures/views/w1.png — 2757598 bytes — SHA-256 fbbe91f0ae87e29b96f21b240f444c06ada1739fa96a69615c69e7a06c2a9373
- B/captures/lucid_visual_capture.png — 1924342 bytes — SHA-256 b364bed1ae2b899b963e57070be9e760583f99e1e4342369351f4d7f877e34ee

## Scope and limitations

This report includes quantitative pixel and frame-time metrics when paired capture metadata is present. These metrics are diagnostic evidence, not an automatic quality pass or A/B winner. Matching image dimensions alone do not prove identical camera state or comparable rendering conditions. Log contents are not copied into this report; only file names, sizes, and hashes are recorded.

This report-builder step itself did not launch Godot, modify game source, access a network or credential store, upload a report, or delete files. The capture process and its runtime logs are recorded separately in this run.

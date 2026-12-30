# Lucid Snooker — Local Evidence Inventory

- Status: **READY_FOR_VISUAL_REVIEW**
- Task: stage42-venue-ab-20261231
- Stage: 42
- A commit: 9f68f08d391ff0ab0773edf576716f5dc0b762bd
- B commit: b0911db174e4f327d50ea6864be81cd863a81a25
- Created UTC: 2026-12-30T21:18:24.1991241Z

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

- Mean absolute channel difference: 17.0162
- Changed pixel fraction (>8): 40.613%
- White-ball clipped fraction A/B: 11.940% / 11.940%
- Red-ball mean clipped fraction A/B: 1.659% / 1.659%
- Mean FPS A/B: 184.2 / 184.4
- P05 FPS estimate A/B: 179.2 / 178.3
- P95 frame time A/B: 5.58 ms / 5.61 ms
- P99 frame time A/B: 5.75 ms / 5.68 ms
- Max frame time A/B: 5.76 ms / 5.69 ms
- Frames over 10 ms A/B: 0 / 0 of 120 / 120
- Frames over 16.67 ms A/B: 0 / 0

## Issues

No inventory or pairing issues were detected.

## Evidence hashes

### A

- A/captures/views/colors.png — 2452309 bytes — SHA-256 a4430d5e7f08c80f1ffb2691ec2ffe5344ba503112f7f104a4d6a69864914c4d
- A/captures/views/cw.png — 2391857 bytes — SHA-256 1ed0f0a614c06c2e167a3cc72fa22832c8f810ad9bb68dcfab5929848a8e31c9
- A/captures/views/panorama.png — 2129575 bytes — SHA-256 089890c1a5acd5e36fad28a162be420feb96385912ab5fb9e0132eab790fdfcd
- A/captures/views/r1.png — 2115260 bytes — SHA-256 84368bcc7349d76182b2b5c2856bd4c7e975acb5787e5618abbfbf2e70b5bb29
- A/captures/views/sr.png — 2701143 bytes — SHA-256 764f8ae39d0d2f3fff5125e79866b0d4ea9988b06a0cbe80f84eb6a05d5ebfbd
- A/captures/views/w1.png — 2757597 bytes — SHA-256 fe64f409c903ee7a2c2c329bf2d918597628bba0f22d1f7b8b634d7de3c4c963
- A/captures/lucid_visual_capture.png — 2017514 bytes — SHA-256 ad4327888204a75d4bb58defe97420fa9ea77ba02bfec71f7bcdff0353be3dd4

### B

- B/captures/views/colors.png — 2452241 bytes — SHA-256 dd1e7e90c54d6979df7f6393990fbaba306458b0b39b10c7e65f279bfc342157
- B/captures/views/cw.png — 2391849 bytes — SHA-256 d9641a0dbe011712ce2d4aac7f136781fc38ffd0e81dfce01f560288059dc653
- B/captures/views/panorama.png — 2048630 bytes — SHA-256 9cf4525348800af7ecc62afb0f97b5353db87f0af1ac4f20c81fca062a9f53c4
- B/captures/views/r1.png — 2109633 bytes — SHA-256 cef3fcf6a7e6cad80d0838a27df434a9df99657e7af1ce35ab008a79016bd145
- B/captures/views/sr.png — 2701143 bytes — SHA-256 764f8ae39d0d2f3fff5125e79866b0d4ea9988b06a0cbe80f84eb6a05d5ebfbd
- B/captures/views/w1.png — 2757598 bytes — SHA-256 fbbe91f0ae87e29b96f21b240f444c06ada1739fa96a69615c69e7a06c2a9373
- B/captures/lucid_visual_capture.png — 1942366 bytes — SHA-256 c8549e862e33de94a763a0cf9192baf2742d92f148e9bc74faa61f19f1c5c4c1

## Scope and limitations

This report includes quantitative pixel and frame-time metrics when paired capture metadata is present. These metrics are diagnostic evidence, not an automatic quality pass or A/B winner. Matching image dimensions alone do not prove identical camera state or comparable rendering conditions. Log contents are not copied into this report; only file names, sizes, and hashes are recorded.

This report-builder step itself did not launch Godot, modify game source, access a network or credential store, upload a report, or delete files. The capture process and its runtime logs are recorded separately in this run.

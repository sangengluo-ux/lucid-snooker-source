# Lucid Snooker — Local Evidence Inventory

- Status: **READY_FOR_VISUAL_REVIEW**
- Task: stage40c-nearfelt-ab-20261231
- Stage: 40
- A commit: 86784f21eb48e4cbb80edb778099427f1dc5e7ea
- B commit: 52c148bb8590fe137720bd2e9c560b901e9fec30
- Created UTC: 2026-12-30T20:53:22.0452035Z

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

- Mean absolute channel difference: 1.1649
- Changed pixel fraction (>8): 9.147%
- White-ball clipped fraction A/B: 11.940% / 11.940%
- Red-ball mean clipped fraction A/B: 1.659% / 1.659%
- Mean FPS A/B: 183.6 / 184.0
- P05 FPS estimate A/B: 177.5 / 178.5
- P95 frame time A/B: 5.64 ms / 5.60 ms
- P99 frame time A/B: 5.73 ms / 5.66 ms
- Max frame time A/B: 5.74 ms / 5.68 ms
- Frames over 10 ms A/B: 0 / 0 of 120 / 120
- Frames over 16.67 ms A/B: 0 / 0

## Issues

No inventory or pairing issues were detected.

## Evidence hashes

### A

- A/captures/views/colors.png — 2454759 bytes — SHA-256 4e16b8208ee2203106c2751554bd588140299cb1aa6cb3d23ada425342ec187f
- A/captures/views/cw.png — 2393879 bytes — SHA-256 cc67c047bac6d94a44721e3568186caedb77eb84698dcaa135ab823c9e09b5fd
- A/captures/views/panorama.png — 2128428 bytes — SHA-256 29ab26dc0ec7aa0fcbf78aa77f4b863cb98db3223e2bed4c39152662640a21ca
- A/captures/views/r1.png — 2108129 bytes — SHA-256 8c105a93fa7bbf793a747d2ca4054656a26100b34ef4a57ec3ca497e2a30beb9
- A/captures/views/sr.png — 2714043 bytes — SHA-256 73314c82e314997b50c1d23697a580366addb42a9ea75af0a6a26ca468d7f95b
- A/captures/views/w1.png — 2778584 bytes — SHA-256 95f9a9436901fe746b6d80bbc0cacc6d3d1765b017cbae64bac0aa444bdaa8d5
- A/captures/lucid_visual_capture.png — 2015209 bytes — SHA-256 40bf2acda45ffd5579e8b214ad48e9982277a403693f331616dd8c5caad98719

### B

- B/captures/views/colors.png — 2452309 bytes — SHA-256 a4430d5e7f08c80f1ffb2691ec2ffe5344ba503112f7f104a4d6a69864914c4d
- B/captures/views/cw.png — 2391857 bytes — SHA-256 1ed0f0a614c06c2e167a3cc72fa22832c8f810ad9bb68dcfab5929848a8e31c9
- B/captures/views/panorama.png — 2129575 bytes — SHA-256 089890c1a5acd5e36fad28a162be420feb96385912ab5fb9e0132eab790fdfcd
- B/captures/views/r1.png — 2115260 bytes — SHA-256 84368bcc7349d76182b2b5c2856bd4c7e975acb5787e5618abbfbf2e70b5bb29
- B/captures/views/sr.png — 2701143 bytes — SHA-256 764f8ae39d0d2f3fff5125e79866b0d4ea9988b06a0cbe80f84eb6a05d5ebfbd
- B/captures/views/w1.png — 2757597 bytes — SHA-256 fe64f409c903ee7a2c2c329bf2d918597628bba0f22d1f7b8b634d7de3c4c963
- B/captures/lucid_visual_capture.png — 2017514 bytes — SHA-256 ad4327888204a75d4bb58defe97420fa9ea77ba02bfec71f7bcdff0353be3dd4

## Scope and limitations

This report includes quantitative pixel and frame-time metrics when paired capture metadata is present. These metrics are diagnostic evidence, not an automatic quality pass or A/B winner. Matching image dimensions alone do not prove identical camera state or comparable rendering conditions. Log contents are not copied into this report; only file names, sizes, and hashes are recorded.

This report-builder step itself did not launch Godot, modify game source, access a network or credential store, upload a report, or delete files. The capture process and its runtime logs are recorded separately in this run.

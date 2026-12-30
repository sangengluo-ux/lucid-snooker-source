# Lucid Snooker — Local Evidence Inventory

- Status: **READY_FOR_VISUAL_REVIEW**
- Task: stage41a-white-ab-20261231
- Stage: 41
- A commit: a9bfba9deedd829bf31dca07e46ad44ffa4ce489
- B commit: d1a055372b5ab51a87fb45d5a019679c284b5a7d
- Created UTC: 2026-12-30T21:00:35.7112905Z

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

- Mean absolute channel difference: 0.0037
- Changed pixel fraction (>8): 0.022%
- White-ball clipped fraction A/B: 11.940% / 14.925%
- Red-ball mean clipped fraction A/B: 1.659% / 2.050%
- Mean FPS A/B: 184.2 / 184.2
- P05 FPS estimate A/B: 178.2 / 179.2
- P95 frame time A/B: 5.61 ms / 5.58 ms
- P99 frame time A/B: 5.70 ms / 5.66 ms
- Max frame time A/B: 5.74 ms / 5.66 ms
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

- B/captures/views/colors.png — 2452267 bytes — SHA-256 b931c90f1df399b6453778759f0d752a86de82954d3eaf1945f42e1ef3d3f3dd
- B/captures/views/cw.png — 2391748 bytes — SHA-256 6d267cc6a50c8f37dedd061d51dde54debcecab75e87d442f086a8ec945a700f
- B/captures/views/panorama.png — 2129535 bytes — SHA-256 29b661fb8ee21c87644535335f9603b4946ab80f0bce91e5bb7c6396328f4b34
- B/captures/views/r1.png — 2115234 bytes — SHA-256 31d3586852b4aae386c2e3fe142f6944b7c255d58c1f81cd0e6506172d328d11
- B/captures/views/sr.png — 2701891 bytes — SHA-256 076d004c4dcbadb52f3c3bba5c990655fa3bdde2cfd15bbf6379ea7a1b9960a5
- B/captures/views/w1.png — 2757507 bytes — SHA-256 b1a43998f40ac642f0773979e3df9a881fbc7510128609946c83cef146c528ac
- B/captures/lucid_visual_capture.png — 2017526 bytes — SHA-256 62178ab72b2f2f25c6ca8155d1d141ca7a102d37a80608f48ffecd46617e474d

## Scope and limitations

This report includes quantitative pixel and frame-time metrics when paired capture metadata is present. These metrics are diagnostic evidence, not an automatic quality pass or A/B winner. Matching image dimensions alone do not prove identical camera state or comparable rendering conditions. Log contents are not copied into this report; only file names, sizes, and hashes are recorded.

This report-builder step itself did not launch Godot, modify game source, access a network or credential store, upload a report, or delete files. The capture process and its runtime logs are recorded separately in this run.

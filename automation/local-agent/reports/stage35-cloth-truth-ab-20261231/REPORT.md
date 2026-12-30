# Lucid Snooker — Local Evidence Inventory

- Status: **READY_FOR_VISUAL_REVIEW**
- Task: stage35-cloth-truth-ab-20261231
- Stage: 35
- A commit: 80b931cc1a47839811ba7235be1306004fb58083
- B commit: 245d8b24b38d412e9234b236dcffaad2c6dc3028
- Created UTC: 2026-12-30T16:16:02.6774726Z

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

- Mean absolute channel difference: 7.9365
- Changed pixel fraction (>8): 22.993%
- White-ball clipped fraction A/B: 17.910% / 17.910%
- Red-ball mean clipped fraction A/B: 24.870% / 24.870%
- Mean FPS A/B: 262.9 / 262.8
- P05 FPS estimate A/B: 251.1 / 250.3
- P95 frame time A/B: 3.98 ms / 4.00 ms
- P99 frame time A/B: 4.02 ms / 4.02 ms
- Max frame time A/B: 4.05 ms / 4.02 ms
- Frames over 10 ms A/B: 0 / 0 of 120 / 120
- Frames over 16.67 ms A/B: 0 / 0

## Issues

No inventory or pairing issues were detected.

## Evidence hashes

### A

- A/captures/views/colors.png — 2444922 bytes — SHA-256 50d7d547ad373e0f50730690e031e030df678f8b75f778bc1b3d4b5e9306df62
- A/captures/views/cw.png — 2143247 bytes — SHA-256 83ba0845cd6d0aa2013ca4c3079f42925f7b6cffa2c87492af7c38829f0a10a5
- A/captures/views/panorama.png — 2090884 bytes — SHA-256 a8fd33b6551dfaf6a9de17fb07fac9db21fe08a13970e5f068c74c8516480619
- A/captures/views/r1.png — 2537659 bytes — SHA-256 c4b03c1bf70d921cb9d0551c66697c929df90fffab73c7666e3e2adc9a90fd25
- A/captures/views/sr.png — 2424525 bytes — SHA-256 55c4b9b15b42cc10a37b8c9f57ab3fe1c2766d2427c59eaf45b1ed7ba82a40d6
- A/captures/views/w1.png — 2400169 bytes — SHA-256 cc77ae20eb19be20cc12e6833a3d9dfe7f3efb70b7182dd59658cf2d438cda67
- A/captures/lucid_visual_capture.png — 1967784 bytes — SHA-256 8eeae6ebc205294791c9eca14a64393c38aa335119f02cd431f497855a15a7aa

### B

- B/captures/views/colors.png — 2406011 bytes — SHA-256 57615ecf5cf316379927e8cd81a8567fb77fbbde49c8c87f91f54f0f2b2dd6c7
- B/captures/views/cw.png — 2073830 bytes — SHA-256 798cdcc02b2a2e08e5f07ff7e3b4228a3c6051686a31d2aa5b50899f98a34aee
- B/captures/views/panorama.png — 2015632 bytes — SHA-256 8492b6a68affc36726c808cdbd618aaebfc149854f0a77baea7f4088baaf6182
- B/captures/views/r1.png — 2509691 bytes — SHA-256 1982b8bf3d52909b87bfdda97f75527ba3f1f3be3bd9370fc2bbf6164f037546
- B/captures/views/sr.png — 2383895 bytes — SHA-256 556ccdcf2b134273bc094eea71d217de1bcf4a8c8e75bf0140a9ac5dc44372a3
- B/captures/views/w1.png — 2372756 bytes — SHA-256 dbeb57edb582dd9a00b3d381a86229c96da11d84d814f2406bd1c02d9edd23d4
- B/captures/lucid_visual_capture.png — 1898540 bytes — SHA-256 3fcc872ad699822ae6b4ad2298d1c088fb802ead03ad2f3a96f4966eb633dc33

## Scope and limitations

This report includes quantitative pixel and frame-time metrics when paired capture metadata is present. These metrics are diagnostic evidence, not an automatic quality pass or A/B winner. Matching image dimensions alone do not prove identical camera state or comparable rendering conditions. Log contents are not copied into this report; only file names, sizes, and hashes are recorded.

This report-builder step itself did not launch Godot, modify game source, access a network or credential store, upload a report, or delete files. The capture process and its runtime logs are recorded separately in this run.

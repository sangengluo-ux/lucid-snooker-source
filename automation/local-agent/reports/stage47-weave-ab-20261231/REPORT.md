# Lucid Snooker — Local Evidence Inventory

- Status: **READY_FOR_VISUAL_REVIEW**
- Task: stage47-weave-ab-20261231
- Stage: 47
- A commit: ece3ce368e2ea1c474902847454e59447e9b2204
- B commit: 563e1da5fbe7d7c7b89f40289e5c2b8361042ebf
- Created UTC: 2026-12-30T22:31:57.8802383Z

## Screenshot pairing

- A screenshots: 7
- B screenshots: 7
- Matched names: 7

| File | A dimensions | B dimensions | Dimensions match | SHA-256 identical |
|---|---:|---:|---|---|
| lucid_visual_capture.png | 1920x1080 | 1920x1080 | True | True |
| views/colors.png | 1920x1080 | 1920x1080 | True | False |
| views/cw.png | 1920x1080 | 1920x1080 | True | False |
| views/panorama.png | 1920x1080 | 1920x1080 | True | True |
| views/r1.png | 1920x1080 | 1920x1080 | True | False |
| views/sr.png | 1920x1080 | 1920x1080 | True | False |
| views/w1.png | 1920x1080 | 1920x1080 | True | False |

## Pixel and performance metrics

- Mean absolute channel difference: 0.0000
- Changed pixel fraction (>8): 0.000%
- White-ball clipped fraction A/B: 11.940% / 11.940%
- Red-ball mean clipped fraction A/B: 1.659% / 1.659%
- Mean FPS A/B: 182.7 / 182.9
- P05 FPS estimate A/B: 177.0 / 176.4
- P95 frame time A/B: 5.65 ms / 5.67 ms
- P99 frame time A/B: 5.74 ms / 5.75 ms
- Max frame time A/B: 5.79 ms / 5.76 ms
- Frames over 10 ms A/B: 0 / 0 of 120 / 120
- Frames over 16.67 ms A/B: 0 / 0

## Issues

No inventory or pairing issues were detected.

## Evidence hashes

### A

- A/captures/views/colors.png — 2413363 bytes — SHA-256 3f5036210189794a3fb15c068b9d6d5a3ba43ceb41d8a697ce77ec4510a8fa47
- A/captures/views/cw.png — 2381521 bytes — SHA-256 4ea1a73304c70d52e23617713f0996b56072e06be774b3e63b817705a270dc61
- A/captures/views/panorama.png — 1921973 bytes — SHA-256 6b00b6368f9ced8b1e7d523653349d5c27e682b0bdd56a75b42754f52fbab614
- A/captures/views/r1.png — 2140893 bytes — SHA-256 2882377f9d410f4cdf50c4a74fb6b663e48b987e7aac206654a0825340db6905
- A/captures/views/sr.png — 2701159 bytes — SHA-256 02ca63cb7e6531af17df9a6ebe59396e2ef3254ef20447560028e12180bdc1b1
- A/captures/views/w1.png — 2757612 bytes — SHA-256 c7c313f3c65d875059d35a77288b801829e389850287e9d37220417220c8ff69
- A/captures/lucid_visual_capture.png — 1813732 bytes — SHA-256 0c6d4583255bee78e2ef1416c60fb2aac50f8a85264ae1afdff2a8c8f102312f

### B

- B/captures/views/colors.png — 2421034 bytes — SHA-256 4ddf63e10702640f4d7ebe7acdf15505a2238c8250d405d78c0a04b88ab66ccc
- B/captures/views/cw.png — 2391890 bytes — SHA-256 728ee0b7d913d306a8009d290a49cc0c4b122874ddf448df9639ff45cfa06187
- B/captures/views/panorama.png — 1921973 bytes — SHA-256 6b00b6368f9ced8b1e7d523653349d5c27e682b0bdd56a75b42754f52fbab614
- B/captures/views/r1.png — 2154813 bytes — SHA-256 5e41382f963383f5d1f4265e626bf44e9b350de667f7f9a67962eb99569d446b
- B/captures/views/sr.png — 2707848 bytes — SHA-256 1a7be29e192bd8a124a2a09f5cb304d789886986a64ab9d49f658ff7b0aea1c3
- B/captures/views/w1.png — 2779372 bytes — SHA-256 5934af23dd36cd0bf38f7e38aa32b92edecd1fdfb340945c434333dff207821e
- B/captures/lucid_visual_capture.png — 1813732 bytes — SHA-256 0c6d4583255bee78e2ef1416c60fb2aac50f8a85264ae1afdff2a8c8f102312f

## Scope and limitations

This report includes quantitative pixel and frame-time metrics when paired capture metadata is present. These metrics are diagnostic evidence, not an automatic quality pass or A/B winner. Matching image dimensions alone do not prove identical camera state or comparable rendering conditions. Log contents are not copied into this report; only file names, sizes, and hashes are recorded.

This report-builder step itself did not launch Godot, modify game source, access a network or credential store, upload a report, or delete files. The capture process and its runtime logs are recorded separately in this run.

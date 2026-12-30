# Lucid Snooker — Local Evidence Inventory

- Status: **READY_FOR_VISUAL_REVIEW**
- Task: stage48-ballspec-ab-20261231
- Stage: 48
- A commit: 5a576b3faf1157b4259b36f36cbfdedbe7d7d237
- B commit: 8c4a37572cde761d551c9273cf4c1a731c62c672
- Created UTC: 2026-12-30T22:44:00.6520256Z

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

- Mean absolute channel difference: 0.0141
- Changed pixel fraction (>8): 0.022%
- White-ball clipped fraction A/B: 11.940% / 4.478%
- Red-ball mean clipped fraction A/B: 1.659% / 0.482%
- Mean FPS A/B: 182.5 / 181.5
- P05 FPS estimate A/B: 176.6 / 168.3
- P95 frame time A/B: 5.66 ms / 5.94 ms
- P99 frame time A/B: 5.76 ms / 6.11 ms
- Max frame time A/B: 5.77 ms / 6.13 ms
- Frames over 10 ms A/B: 0 / 0 of 120 / 120
- Frames over 16.67 ms A/B: 0 / 0

## Issues

No inventory or pairing issues were detected.

## Evidence hashes

### A

- A/captures/views/colors.png — 2421034 bytes — SHA-256 4ddf63e10702640f4d7ebe7acdf15505a2238c8250d405d78c0a04b88ab66ccc
- A/captures/views/cw.png — 2391890 bytes — SHA-256 728ee0b7d913d306a8009d290a49cc0c4b122874ddf448df9639ff45cfa06187
- A/captures/views/panorama.png — 1921973 bytes — SHA-256 6b00b6368f9ced8b1e7d523653349d5c27e682b0bdd56a75b42754f52fbab614
- A/captures/views/r1.png — 2154813 bytes — SHA-256 5e41382f963383f5d1f4265e626bf44e9b350de667f7f9a67962eb99569d446b
- A/captures/views/sr.png — 2707848 bytes — SHA-256 1a7be29e192bd8a124a2a09f5cb304d789886986a64ab9d49f658ff7b0aea1c3
- A/captures/views/w1.png — 2779372 bytes — SHA-256 5934af23dd36cd0bf38f7e38aa32b92edecd1fdfb340945c434333dff207821e
- A/captures/lucid_visual_capture.png — 1813732 bytes — SHA-256 0c6d4583255bee78e2ef1416c60fb2aac50f8a85264ae1afdff2a8c8f102312f

### B

- B/captures/views/colors.png — 2418888 bytes — SHA-256 5c86be00c00bea93d0ccb7f3ef73edc6fdbfe27dc385c1ef9c71875e05f9bae4
- B/captures/views/cw.png — 2389454 bytes — SHA-256 8648b11edd21616bcb602aef3911417be8d4e6c7781ed315fb846fb263bc64d6
- B/captures/views/panorama.png — 1921598 bytes — SHA-256 cd52c8707f39226db7fd1096b26820f606c3ea7faa3bfcd0f7dd7af86aee0fcf
- B/captures/views/r1.png — 2152040 bytes — SHA-256 257791b7ed889952f8840615633560c916eab876eb90b2960dbae9705d10895c
- B/captures/views/sr.png — 2687626 bytes — SHA-256 80cacf7e0a86b8420d6a0e7420cb569024435db6dc4877aecb834ce43f3d4857
- B/captures/views/w1.png — 2777857 bytes — SHA-256 4281abdd72234e9c9c4e0fdc569d951872eb45049f33192f31fccbca3c870734
- B/captures/lucid_visual_capture.png — 1813279 bytes — SHA-256 b7b6f18b2b86b70aeefca47c8cef48ddee5ca353d746d5099dbb16437276e01a

## Scope and limitations

This report includes quantitative pixel and frame-time metrics when paired capture metadata is present. These metrics are diagnostic evidence, not an automatic quality pass or A/B winner. Matching image dimensions alone do not prove identical camera state or comparable rendering conditions. Log contents are not copied into this report; only file names, sizes, and hashes are recorded.

This report-builder step itself did not launch Godot, modify game source, access a network or credential store, upload a report, or delete files. The capture process and its runtime logs are recorded separately in this run.

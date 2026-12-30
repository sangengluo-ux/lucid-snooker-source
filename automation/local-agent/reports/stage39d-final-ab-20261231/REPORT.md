# Lucid Snooker — Local Evidence Inventory

- Status: **READY_FOR_VISUAL_REVIEW**
- Task: stage39d-final-ab-20261231
- Stage: 39
- A commit: 2d6278dc77aabb4874c07835583a91b0ad092d80
- B commit: aff630746aaf232851a48c412d4e55a7f48359b0
- Created UTC: 2026-12-30T20:37:51.3782522Z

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

- Mean absolute channel difference: 2.8231
- Changed pixel fraction (>8): 7.178%
- White-ball clipped fraction A/B: 17.910% / 11.940%
- Red-ball mean clipped fraction A/B: 24.278% / 1.659%
- Mean FPS A/B: 257.4 / 184.1
- P05 FPS estimate A/B: 246.2 / 178.0
- P95 frame time A/B: 4.06 ms / 5.62 ms
- P99 frame time A/B: 4.12 ms / 5.70 ms
- Max frame time A/B: 4.18 ms / 5.74 ms
- Frames over 10 ms A/B: 0 / 0 of 120 / 120
- Frames over 16.67 ms A/B: 0 / 0

## Issues

No inventory or pairing issues were detected.

## Evidence hashes

### A

- A/captures/views/colors.png — 2050224 bytes — SHA-256 3237612462c315dee421280e0cf05b34a382b170be75932ce603eb0a95693821
- A/captures/views/cw.png — 1961204 bytes — SHA-256 bd438fc115583c91e2d18231cb56958bdfff912b32fb2bd07e4fbc53b474d904
- A/captures/views/panorama.png — 1864720 bytes — SHA-256 c730d8a986a300c9301e0d438c7bc30eab60dc2ee934140c03adad1de2f27cbe
- A/captures/views/r1.png — 1792150 bytes — SHA-256 857fdfc96f56c0bf21648fe19f934129fe9d7f24731cd3fa176f4c4c02f7e28b
- A/captures/views/sr.png — 2382083 bytes — SHA-256 bc6613df0d782e3903133209b8f9787667ddf60f02fa3250922ab42c67968b15
- A/captures/views/w1.png — 2370418 bytes — SHA-256 0caf35343427835b56dac8835e77f8e9fa75d714a2610f74276c7aab1596be7a
- A/captures/lucid_visual_capture.png — 1695821 bytes — SHA-256 ec3bed2819c65d92f5bb839c57ea8a7b09010bd0626c959827fde4f9305ecb2f

### B

- B/captures/views/colors.png — 2069869 bytes — SHA-256 b17e2adba6b5c14ef79690743be9b65a06139d11f4a6576cd3ee4e32d103b765
- B/captures/views/cw.png — 1950139 bytes — SHA-256 ada6956f330740f90fa8b51eb1308dfbbecc1cee3fa002c7126c68844bb58d72
- B/captures/views/panorama.png — 1967586 bytes — SHA-256 7f96aade3a36f86e27e4e4942e5d71019e3bd944a2fdac5f7d5753b4296fbfe6
- B/captures/views/r1.png — 1802977 bytes — SHA-256 d596604cf2f683f038f3a0380c1b691bf0b12fc324b8ae47e8cbde443801c908
- B/captures/views/sr.png — 2380012 bytes — SHA-256 70f68cdfba409fd0018d85910c1f39aa074633654b1f59ae0605f12a04104317
- B/captures/views/w1.png — 2353152 bytes — SHA-256 c6d2ab064e79d8c4b80fe6500fe2ad03cbbc8e4b169bde4c0e9a323dc9ddc45b
- B/captures/lucid_visual_capture.png — 1849730 bytes — SHA-256 66a4c6f6d75abdcc41dee88009ffc3b22036644b2ba1070da0c555bbc5619d6c

## Scope and limitations

This report includes quantitative pixel and frame-time metrics when paired capture metadata is present. These metrics are diagnostic evidence, not an automatic quality pass or A/B winner. Matching image dimensions alone do not prove identical camera state or comparable rendering conditions. Log contents are not copied into this report; only file names, sizes, and hashes are recorded.

This report-builder step itself did not launch Godot, modify game source, access a network or credential store, upload a report, or delete files. The capture process and its runtime logs are recorded separately in this run.

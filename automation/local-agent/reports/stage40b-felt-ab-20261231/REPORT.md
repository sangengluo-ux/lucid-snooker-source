# Lucid Snooker — Local Evidence Inventory

- Status: **READY_FOR_VISUAL_REVIEW**
- Task: stage40b-felt-ab-20261231
- Stage: 40
- A commit: 09a0f71946cdcb76139a93d2ed05e10e39c825ab
- B commit: 18448d17ac6652c77fde0648d2d6bc2fea87df6d
- Created UTC: 2026-12-30T20:47:40.6828559Z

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

- Mean absolute channel difference: 14.0541
- Changed pixel fraction (>8): 79.338%
- White-ball clipped fraction A/B: 11.940% / 11.940%
- Red-ball mean clipped fraction A/B: 1.659% / 1.659%
- Mean FPS A/B: 183.8 / 183.8
- P05 FPS estimate A/B: 178.2 / 178.9
- P95 frame time A/B: 5.61 ms / 5.59 ms
- P99 frame time A/B: 5.81 ms / 5.71 ms
- Max frame time A/B: 5.92 ms / 5.72 ms
- Frames over 10 ms A/B: 0 / 0 of 120 / 120
- Frames over 16.67 ms A/B: 0 / 0

## Issues

No inventory or pairing issues were detected.

## Evidence hashes

### A

- A/captures/views/colors.png — 2069869 bytes — SHA-256 b17e2adba6b5c14ef79690743be9b65a06139d11f4a6576cd3ee4e32d103b765
- A/captures/views/cw.png — 1950139 bytes — SHA-256 ada6956f330740f90fa8b51eb1308dfbbecc1cee3fa002c7126c68844bb58d72
- A/captures/views/panorama.png — 1967586 bytes — SHA-256 7f96aade3a36f86e27e4e4942e5d71019e3bd944a2fdac5f7d5753b4296fbfe6
- A/captures/views/r1.png — 1802977 bytes — SHA-256 d596604cf2f683f038f3a0380c1b691bf0b12fc324b8ae47e8cbde443801c908
- A/captures/views/sr.png — 2380012 bytes — SHA-256 70f68cdfba409fd0018d85910c1f39aa074633654b1f59ae0605f12a04104317
- A/captures/views/w1.png — 2353152 bytes — SHA-256 c6d2ab064e79d8c4b80fe6500fe2ad03cbbc8e4b169bde4c0e9a323dc9ddc45b
- A/captures/lucid_visual_capture.png — 1849730 bytes — SHA-256 66a4c6f6d75abdcc41dee88009ffc3b22036644b2ba1070da0c555bbc5619d6c

### B

- B/captures/views/colors.png — 2454759 bytes — SHA-256 4e16b8208ee2203106c2751554bd588140299cb1aa6cb3d23ada425342ec187f
- B/captures/views/cw.png — 2393879 bytes — SHA-256 cc67c047bac6d94a44721e3568186caedb77eb84698dcaa135ab823c9e09b5fd
- B/captures/views/panorama.png — 2128428 bytes — SHA-256 29ab26dc0ec7aa0fcbf78aa77f4b863cb98db3223e2bed4c39152662640a21ca
- B/captures/views/r1.png — 2108129 bytes — SHA-256 8c105a93fa7bbf793a747d2ca4054656a26100b34ef4a57ec3ca497e2a30beb9
- B/captures/views/sr.png — 2714043 bytes — SHA-256 73314c82e314997b50c1d23697a580366addb42a9ea75af0a6a26ca468d7f95b
- B/captures/views/w1.png — 2778584 bytes — SHA-256 95f9a9436901fe746b6d80bbc0cacc6d3d1765b017cbae64bac0aa444bdaa8d5
- B/captures/lucid_visual_capture.png — 2015209 bytes — SHA-256 40bf2acda45ffd5579e8b214ad48e9982277a403693f331616dd8c5caad98719

## Scope and limitations

This report includes quantitative pixel and frame-time metrics when paired capture metadata is present. These metrics are diagnostic evidence, not an automatic quality pass or A/B winner. Matching image dimensions alone do not prove identical camera state or comparable rendering conditions. Log contents are not copied into this report; only file names, sizes, and hashes are recorded.

This report-builder step itself did not launch Godot, modify game source, access a network or credential store, upload a report, or delete files. The capture process and its runtime logs are recorded separately in this run.

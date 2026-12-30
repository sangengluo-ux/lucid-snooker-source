# Lucid Snooker — Local Evidence Inventory

- Status: **READY_FOR_VISUAL_REVIEW**
- Task: stage38c-crowd-ab-20261231
- Stage: 38
- A commit: ba618f30f0e2be90ca9a1e691a6bc8cc17e9381d
- B commit: d4c98df5fa39f1cfd4ac250471f3b22ae95b9a99
- Created UTC: 2026-12-30T19:31:17.8255882Z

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

- Mean absolute channel difference: 3.6618
- Changed pixel fraction (>8): 10.418%
- White-ball clipped fraction A/B: 17.910% / 17.910%
- Red-ball mean clipped fraction A/B: 24.278% / 24.278%
- Mean FPS A/B: 261.5 / 257.7
- P05 FPS estimate A/B: 249.9 / 246.2
- P95 frame time A/B: 4.00 ms / 4.06 ms
- P99 frame time A/B: 4.06 ms / 4.09 ms
- Max frame time A/B: 4.07 ms / 4.16 ms
- Frames over 10 ms A/B: 0 / 0 of 120 / 120
- Frames over 16.67 ms A/B: 0 / 0

## Issues

No inventory or pairing issues were detected.

## Evidence hashes

### A

- A/captures/views/colors.png — 2050244 bytes — SHA-256 3673663eabeed4654bb3ea2528fc9655d6fd1a45c8ec6509a71d24ac4e72119b
- A/captures/views/cw.png — 1953991 bytes — SHA-256 e4a744539365e7affc006617e56bb8f0bcedd104af0f6dd5315d1d8e347dae76
- A/captures/views/panorama.png — 1879659 bytes — SHA-256 b47c047820aa927601e39fcc7d814330c6f736f13d77ac68b99fc9271280cd73
- A/captures/views/r1.png — 1792154 bytes — SHA-256 633b509e390c9bcc8ce818a164a312d616a7d0c3e4bd8b484af21904ac6ffa76
- A/captures/views/sr.png — 2382156 bytes — SHA-256 56f6ec75331051fe2c4e408195d4fbe3e554c8c113b9049225e48adbe757bec6
- A/captures/views/w1.png — 2370431 bytes — SHA-256 0d3e9d0bf6e4aed9c26d19fd3f2f7284a5b4838c4951b327a9b5a7d31828ab1c
- A/captures/lucid_visual_capture.png — 1699030 bytes — SHA-256 188ad9d8c8d8ea4972335db71f7ef2555710d437267b632a335c66495922659f

### B

- B/captures/views/colors.png — 2050224 bytes — SHA-256 3237612462c315dee421280e0cf05b34a382b170be75932ce603eb0a95693821
- B/captures/views/cw.png — 1961204 bytes — SHA-256 bd438fc115583c91e2d18231cb56958bdfff912b32fb2bd07e4fbc53b474d904
- B/captures/views/panorama.png — 1864720 bytes — SHA-256 c730d8a986a300c9301e0d438c7bc30eab60dc2ee934140c03adad1de2f27cbe
- B/captures/views/r1.png — 1792150 bytes — SHA-256 857fdfc96f56c0bf21648fe19f934129fe9d7f24731cd3fa176f4c4c02f7e28b
- B/captures/views/sr.png — 2382083 bytes — SHA-256 bc6613df0d782e3903133209b8f9787667ddf60f02fa3250922ab42c67968b15
- B/captures/views/w1.png — 2370418 bytes — SHA-256 0caf35343427835b56dac8835e77f8e9fa75d714a2610f74276c7aab1596be7a
- B/captures/lucid_visual_capture.png — 1695821 bytes — SHA-256 ec3bed2819c65d92f5bb839c57ea8a7b09010bd0626c959827fde4f9305ecb2f

## Scope and limitations

This report includes quantitative pixel and frame-time metrics when paired capture metadata is present. These metrics are diagnostic evidence, not an automatic quality pass or A/B winner. Matching image dimensions alone do not prove identical camera state or comparable rendering conditions. Log contents are not copied into this report; only file names, sizes, and hashes are recorded.

This report-builder step itself did not launch Godot, modify game source, access a network or credential store, upload a report, or delete files. The capture process and its runtime logs are recorded separately in this run.

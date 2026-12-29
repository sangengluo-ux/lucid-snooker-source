# Lucid Snooker 鈥?Local Evidence Inventory

- Status: **READY_FOR_VISUAL_REVIEW**
- Task: stage28-clearcoat-roughness-ab-20261229-attempt-02
- Stage: 28
- A commit: 8b0666291d563073992bad4fa454220266b0c8af
- B commit: d4c9cd7e14c3c4fc786738fb5774dedbf080968a
- Created UTC: 2026-12-29T17:01:41.1078139Z

## Screenshot pairing

- A screenshots: 1
- B screenshots: 1
- Matched names: 1

| File | A dimensions | B dimensions | Dimensions match | SHA-256 identical |
|---|---:|---:|---|---|
| lucid_visual_capture.png | 1920x1080 | 1920x1080 | True | False |

## Pixel and performance metrics

- Mean absolute channel difference: 0.0006
- Changed pixel fraction (>8): 0.002%
- White-ball clipped fraction A/B: 35.821% / 35.821%
- Red-ball mean clipped fraction A/B: 35.413% / 35.308%
- Mean FPS A/B: 273.4 / 274.6
- P05 FPS estimate A/B: 251.9 / 252.7
- P95 frame time A/B: 3.97 ms / 3.96 ms

## Issues

No inventory or pairing issues were detected.

## Evidence hashes

### A

- A/captures/lucid_visual_capture.png 鈥?1782242 bytes 鈥?SHA-256 0a7b114450d6c8f0daf70f2ede6695663e339e64ef2f99e8b34fe5ea145a9071

### B

- B/captures/lucid_visual_capture.png 鈥?1782150 bytes 鈥?SHA-256 dacd0f73e4860ea8e9f7b9f7b3894ff09c17c5335b63fc1defe67f2173de9fa9

## Scope and limitations

This report includes quantitative pixel and frame-time metrics when paired capture metadata is present. These metrics are diagnostic evidence, not an automatic quality pass or A/B winner. Matching image dimensions alone do not prove identical camera state or comparable rendering conditions. Log contents are not copied into this report; only file names, sizes, and hashes are recorded.

This report-builder step itself did not launch Godot, modify game source, access a network or credential store, upload a report, or delete files. The capture process and its runtime logs are recorded separately in this run.

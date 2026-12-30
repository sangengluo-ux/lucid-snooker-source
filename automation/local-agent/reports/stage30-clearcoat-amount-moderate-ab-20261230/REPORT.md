# Lucid Snooker — Local Evidence Inventory

- Status: **READY_FOR_VISUAL_REVIEW**
- Task: stage30-clearcoat-amount-moderate-ab-20261230
- Stage: 30
- A commit: a5f132027dfffe78900ed75c5a65d18dbf533e85
- B commit: 3812b3d01d6fbd2a2006b28ba07e12faae08ff2a
- Created UTC: 2026-12-30T12:34:18.3979349Z

## Screenshot pairing

- A screenshots: 1
- B screenshots: 1
- Matched names: 1

| File | A dimensions | B dimensions | Dimensions match | SHA-256 identical |
|---|---:|---:|---|---|
| lucid_visual_capture.png | 1920x1080 | 1920x1080 | True | False |

## Pixel and performance metrics

- Mean absolute channel difference: 0.0005
- Changed pixel fraction (>8): 0.002%
- White-ball clipped fraction A/B: 35.821% / 35.821%
- Red-ball mean clipped fraction A/B: 35.413% / 35.409%
- Mean FPS A/B: 279.8 / 280.3
- P05 FPS estimate A/B: 266.6 / 266.9
- P95 frame time A/B: 3.75 ms / 3.75 ms
- P99 frame time A/B: 3.80 ms / 3.77 ms
- Max frame time A/B: 3.80 ms / 3.77 ms
- Frames over 10 ms A/B: 0 / 0 of 120 / 120
- Frames over 16.67 ms A/B: 0 / 0

## Issues

No inventory or pairing issues were detected.

## Evidence hashes

### A

- A/captures/lucid_visual_capture.png — 1782242 bytes — SHA-256 0a7b114450d6c8f0daf70f2ede6695663e339e64ef2f99e8b34fe5ea145a9071

### B

- B/captures/lucid_visual_capture.png — 1782068 bytes — SHA-256 c4344ba85656a8cc5ca931a7c221e28c669b41a6d7e3c32b538d12e045e21f77

## Scope and limitations

This report includes quantitative pixel and frame-time metrics when paired capture metadata is present. These metrics are diagnostic evidence, not an automatic quality pass or A/B winner. Matching image dimensions alone do not prove identical camera state or comparable rendering conditions. Log contents are not copied into this report; only file names, sizes, and hashes are recorded.

This report-builder step itself did not launch Godot, modify game source, access a network or credential store, upload a report, or delete files. The capture process and its runtime logs are recorded separately in this run.

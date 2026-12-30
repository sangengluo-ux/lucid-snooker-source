# Lucid Snooker — Local Evidence Inventory

- Status: **READY_FOR_VISUAL_REVIEW**
- Task: stage49b-rig-ab-20261231
- Stage: 49
- A commit: 5412139041d267e33c0c2576802c5664e740063f
- B commit: 16077ea0325529fee6faa3f0a5d52faddda4fa9b
- Created UTC: 2026-12-30T22:57:43.2406485Z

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

- Mean absolute channel difference: 0.0317
- Changed pixel fraction (>8): 0.046%
- White-ball clipped fraction A/B: 4.478% / 20.896%
- Red-ball mean clipped fraction A/B: 0.482% / 0.000%
- Mean FPS A/B: 183.1 / 182.8
- P05 FPS estimate A/B: 177.2 / 177.2
- P95 frame time A/B: 5.64 ms / 5.64 ms
- P99 frame time A/B: 5.72 ms / 5.76 ms
- Max frame time A/B: 5.73 ms / 5.76 ms
- Frames over 10 ms A/B: 0 / 0 of 120 / 120
- Frames over 16.67 ms A/B: 0 / 0

## Issues

No inventory or pairing issues were detected.

## Evidence hashes

### A

- A/captures/views/colors.png — 2418888 bytes — SHA-256 5c86be00c00bea93d0ccb7f3ef73edc6fdbfe27dc385c1ef9c71875e05f9bae4
- A/captures/views/cw.png — 2389454 bytes — SHA-256 8648b11edd21616bcb602aef3911417be8d4e6c7781ed315fb846fb263bc64d6
- A/captures/views/panorama.png — 1921598 bytes — SHA-256 cd52c8707f39226db7fd1096b26820f606c3ea7faa3bfcd0f7dd7af86aee0fcf
- A/captures/views/r1.png — 2152040 bytes — SHA-256 257791b7ed889952f8840615633560c916eab876eb90b2960dbae9705d10895c
- A/captures/views/sr.png — 2687626 bytes — SHA-256 80cacf7e0a86b8420d6a0e7420cb569024435db6dc4877aecb834ce43f3d4857
- A/captures/views/w1.png — 2777857 bytes — SHA-256 4281abdd72234e9c9c4e0fdc569d951872eb45049f33192f31fccbca3c870734
- A/captures/lucid_visual_capture.png — 1813279 bytes — SHA-256 b7b6f18b2b86b70aeefca47c8cef48ddee5ca353d746d5099dbb16437276e01a

### B

- B/captures/views/colors.png — 2421849 bytes — SHA-256 5f176f2b2f5a590d4f99776a58396941caceacd7b3b95759c0deb253f7bfe7e5
- B/captures/views/cw.png — 2393457 bytes — SHA-256 1a026595f0d0619c90545c85acd6d7364e8bdb80c4ef1127f4087ce910543eb0
- B/captures/views/panorama.png — 1922092 bytes — SHA-256 edcd39139bb915f5439370880e85ef6417e59a4dcd92b3128c3db9c57cb8c6c8
- B/captures/views/r1.png — 2158529 bytes — SHA-256 23067b6a708ee49095d8a0273ff0161275d28bdcbd60d230ecec42c8aaaed97b
- B/captures/views/sr.png — 2731512 bytes — SHA-256 1cb4c7b93411826d4e016eb71e94e7249017697c5bd8a9ff3bfcffcc8f7f6f07
- B/captures/views/w1.png — 2779830 bytes — SHA-256 17f02ea8ceef984046ac59171508df3a2cd9e02793a74e451b97a8eeb4f78f46
- B/captures/lucid_visual_capture.png — 1814232 bytes — SHA-256 0484236e53e33081c7cbe98d534e69aebc6963fd71236344217f426a167acda8

## Scope and limitations

This report includes quantitative pixel and frame-time metrics when paired capture metadata is present. These metrics are diagnostic evidence, not an automatic quality pass or A/B winner. Matching image dimensions alone do not prove identical camera state or comparable rendering conditions. Log contents are not copied into this report; only file names, sizes, and hashes are recorded.

This report-builder step itself did not launch Godot, modify game source, access a network or credential store, upload a report, or delete files. The capture process and its runtime logs are recorded separately in this run.

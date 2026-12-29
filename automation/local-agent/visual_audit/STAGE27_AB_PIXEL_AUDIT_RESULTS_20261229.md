# Stage 27 A/B Runtime Capture and Pixel Audit — 2026-12-29

## Local execution result

The user's Windows PC completed both isolated Forward+ graphical captures with Godot 4.7.2 using an NVIDIA GeForce RTX 5060 Ti.

- A commit: `8b0666291d563073992bad4fa454220266b0c8af`
- B commit: `40875e084f3d07d4ed460244544e011514aafb62`
- Tested variable: ball resin shader roughness, A = `0.20`, B = `0.24`.
- Both captures were written to the task-owned run directory:
  - `A/captures/lucid_visual_capture.png`
  - `B/captures/lucid_visual_capture.png`
- The user's console confirmed `GODOT_CAPTURE_COMPLETE` for both A and B.
- Pixel audit completed at 1920×1080.
- Evidence inventory builder returned `READY_FOR_VISUAL_REVIEW`, one paired PNG, no A-only or B-only PNGs, and `STAGE27_REPORT_COMPLETE`.

## Pixel audit measurements reported by the local run

| Metric | A | B |
|---|---:|---:|
| Mean absolute channel difference (A/B whole-image comparison) | `0.0006` | — |
| Changed pixel fraction, channel threshold > 8 | `0.001%` | — |
| White-ball ROI clipped fraction | `35.821%` | `35.821%` |
| Red-balls mean ROI clipped fraction | `35.413%` | `35.700%` |

The red-ball clipped fraction increased by `0.287` percentage points in B. The white-ball clipped fraction did not change.

The C# pixel audit defines an ROI pixel as clipped when any one RGB channel is at least 250. The white-ball metric averages this clipped fraction over valid white-ball ROIs; the red-ball metric averages it over valid red-ball ROIs. These are localized diagnostic measurements, not a claim that the entire ball or image is uniformly overexposed.

## Interpretation

1. The global A/B image difference is extremely small: mean absolute channel difference `0.0006` on an 8-bit channel scale and only `0.001%` changed pixels above the audit threshold.
2. The tested roughness increase from `0.20` to `0.24` did not reduce the white-ball clipped fraction.
3. The red-ball clipped fraction was slightly higher in B, not lower.
4. These metrics do not establish a visual winner. The local inventory status `READY_FOR_VISUAL_REVIEW` means the report found the expected paired evidence and metadata; it is not a quality acceptance status.

## Runtime notices

Both Godot capture processes printed a shutdown warning reporting 7 leaked Texture RIDs. The captures nevertheless completed and the expected PNG/metadata files were created. Record this as a non-fatal shutdown/resource-cleanup notice for follow-up; do not treat it as a visual pass or ignore it in future engine-log review.

## Decision and next investigation

- Do not promote B based on this test.
- Keep A as the approved baseline.
- Do not change production/main or gameplay behavior.
- Before selecting another visual adjustment, visually inspect the original A/B PNGs at native resolution and inspect the capture metadata/performance fields. The next controlled test should target a parameter with a measurable relationship to ball highlight clipping and preserve all other variables.
- Repeat-capture stability, full Windows game/fullscreen detection acceptance, pause/stop acceptance, queue integration, and report publishing remain separate gates. Unattended capture and upload remain disabled.

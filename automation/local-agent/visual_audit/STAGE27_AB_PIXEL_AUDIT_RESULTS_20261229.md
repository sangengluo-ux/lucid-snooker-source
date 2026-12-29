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

The printed red ROI average was 35.413% for A and 35.700% for B. **This must not be interpreted as a measured increase in white specular-highlight clipping.**

The C# pixel audit's `clipped_any_fraction` counts a pixel when any one RGB channel is at least 250. In saturated red balls, the red albedo channel can naturally approach 255 even away from a neutral/white specular highlight. The printed red ROI average therefore conflates red-channel saturation with highlight clipping. The same any-channel metric is a broad threshold statistic for the ivory white ball, not a precise measurement of the white highlight core. Each `BallRoiMetrics` record also contains `near_white_fraction`, which requires all three RGB channels to be at least 250; that field is more useful for neutral/white highlight analysis, but the current console summary does not aggregate it.

## Interpretation

1. The global A/B image difference is extremely small: mean absolute channel difference `0.0006` on an 8-bit channel scale and only `0.001%` changed pixels above the audit threshold.
2. The broad any-channel white-ball summary is unchanged; it does not by itself establish whether the neutral highlight core changed.
3. The red-ball any-channel summary is not a valid standalone specular-clipping comparison because it includes saturated red albedo pixels.
4. The two overview screenshots supplied by the user are visually almost indistinguishable. At this wide camera angle the ball highlight detail is too small for a confident material-quality comparison.
5. Stage 26 close-up measurements are more diagnostic: roughness 0.20→0.24 left the main white-ball highlight clipped; the RGB≥245 white-ball area increased 3.52%, while pure-white count fell only 1.76%. Red-ball pure-white counts fell modestly (about 2.6%), but the main fixed center sample remained clipped. This indicates marginal highlight redistribution, not a resolved highlight problem.
6. These metrics do not establish a visual winner. The local inventory status `READY_FOR_VISUAL_REVIEW` means the report found the expected paired evidence and metadata; it is not a quality acceptance status.

## Runtime notices

Both Godot capture processes printed a shutdown warning reporting 7 leaked Texture RIDs. The captures nevertheless completed and the expected PNG/metadata files were created. Record this as a non-fatal shutdown/resource-cleanup notice for follow-up; do not treat it as a visual pass or ignore it in future engine-log review.

## Decision and next investigation

- Do not promote B based on this test.
- Keep A as the approved baseline.
- Do not change production/main or gameplay behavior.
- Before selecting another visual adjustment, visually inspect the original A/B PNGs at native resolution and inspect the capture metadata/performance fields. The next controlled test should target a parameter with a measurable relationship to ball highlight clipping and preserve all other variables.
- Repeat-capture stability, full Windows game/fullscreen detection acceptance, pause/stop acceptance, queue integration, and report publishing remain separate gates. Unattended capture and upload remain disabled.

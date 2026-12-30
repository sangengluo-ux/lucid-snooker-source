# Stage 28 — Clearcoat Roughness A/B Review

## Decision

**Retain A (`coat_roughness=0.17`). Do not adopt B (`coat_roughness=0.22`).**

The evidence package is valid and the local task state was successfully recovered from the verified upload receipt. This is not a visual-quality approval of B.

## Immutable source pair

- Repository: `sangengluo-ux/lucid-snooker-source`
- Visual branch: `visual/broadcast-ultra`
- A baseline: `8b0666291d563073992bad4fa454220266b0c8af`
- B diagnostic: `d4c9cd7e14c3c4fc786738fb5774dedbf080968a`
- Pair diff: exactly one file and one line in `base_view.gd`
  - A: `coat_roughness=0.17`
  - B: `coat_roughness=0.22`
- B is a child of A. No other game source file changed in the pair.
- A remains the approved baseline; B is diagnostic only.

## Uploaded evidence

Verified evidence upload commit:

`cf3c5bbea9b59a97f5d83da1dadd6d87d8508190`

Package:
`automation/local-agent/reports/stage28-clearcoat-roughness-ab-20261229-attempt-02/`

Included artifacts:
- `REPORT.md`, `report.json`, and `pixel-audit.json`
- `evidence-bundle.zip` containing both original A/B capture files, metadata and available logs
- A/B ball contact sheets
- upload manifest and content hashes

The local agent subsequently logged:
- `BACKFILL_EXISTING_UPLOAD_RECEIPT_VERIFIED`
- `CURRENT_TASK_COMPLETED_FROM_VERIFIED_BACKFILL`
- `TASK_ALREADY_COMPLETED`

This confirms the previously uploaded evidence was verified and the local Stage 28 task was marked completed without rerunning the capture.

## Runtime and image evidence

- One paired overview capture per group, 1920×1080.
- Camera position: (0.0, 2.60, -4.60); FOV 45°.
- 22 ball regions; 120 performance samples per group.
- Mean FPS: A 273.39; B 274.56.
- P95 frame time: A 3.970 ms; B 3.957 ms.
- Mean absolute channel difference: 0.0006274.
- Changed pixel fraction over threshold 8: 0.002315%.
- White-ball ROI near-white fraction (all RGB channels ≥250): A 1.4925%; B 1.4925% — unchanged.
- White-ball broad any-channel saturation fraction: A 35.8209%; B 35.8209% — unchanged.
- Mean of 15 red-ball ROIs, near-white fraction: A 1.8554%; B 1.1702%.
- Mean of 15 red-ball ROIs, broad any-channel saturation fraction: A 35.4132%; B 35.3081%.
- Mean luminance across red-ball ROIs: A 64.503; B 64.377.

Interpretation:
- B reduced the average near-white fraction in the red-ball ROIs, but the absolute ROI fraction is small and the effect is not accompanied by a measurable improvement on the white ball.
- The broad any-channel saturation metric changes very little and must not be treated as a white-highlight metric for red albedo.
- The contact sheets look virtually indistinguishable at preview scale.
- The overview-only harness and enlarged contact-sheet thumbnails are weaker visual evidence than the multi-angle native-resolution close-ups used in earlier audits. The uploaded evidence bundle is an inventory/diagnostic package, not a complete subjective acceptance report.

## Final assessment

The 0.17→0.22 clearcoat roughness change does not demonstrate a robust, visible improvement to the white-ball highlight core. The small red-ROI near-white reduction alone is insufficient to justify changing the accepted baseline. Retain A at 0.17.

`READY_FOR_VISUAL_REVIEW` means the evidence inventory is complete; it does not mean B passed visual acceptance. The pixel audit explicitly reports `PIXEL_AUDIT_COMPLETED_NOT_VISUALLY_ACCEPTED`.

## Safety and scope

- No changes to the formal `main` branch or formal project.
- No changes to physics, rules, shot parameters, EOS, online/P2P, room codes, or the updater.
- No PR merge, release build, or production installation.
- This review changes documentation only.

# Stage 27 — Native Screenshot Visual Review — 2026-12-29

## Files reviewed

The user supplied both 1920×1080 overview captures from the Stage 27 run in upload order (first treated as A, second as B). The original local PNGs and capture metadata remain in the user's task-owned run folder; the chat-supplied images are preview renditions and should not replace the lossless originals for pixel analysis.

## A/B observation

- The two overview images are visually almost indistinguishable at normal viewing size.
- The camera, table, audience, lighting, signage, and object placement appear paired.
- Ball spheres are relatively small in this overview. Native-resolution crops are required for a meaningful close inspection of their highlight cores.
- The red balls show small bright specular dots. The white cue ball reads as very bright but does not show enough detail in the wide shot to assess its highlight rolloff confidently.
- The baize reads as a fairly uniform saturated green; the wide image does not reveal fine cloth nap/texture.
- The venue LED boards are bright and highly saturated, competing with the table for attention. This may be a deliberate venue identity choice, but it weakens a restrained broadcast presentation.
- The right-side white character is intentional scene content, not a floating-rendering artifact. Source inspection found it is procedurally created by `arena.gd` in `_seating()` / `_build_chair_character()`, with the node theme name `WhiteYetiChair`. Whether this playful seating prop belongs in the professional broadcast look is an art-direction decision, not a technical defect.

## Corrections to metric interpretation

The Stage 27 C# ROI metric `clipped_any_fraction` uses the predicate `R >= 250 OR G >= 250 OR B >= 250`. It must not be used as a direct measure of neutral/white specular clipping on red balls because saturated red albedo can make the R channel high. The output already contains per-ball `near_white_fraction` (all RGB channels >=250); use that value or fixed RGB/pure-white crop counts for neutral white-highlight comparisons.

The Stage 27 aggregate red ROI change (35.413% to 35.700%) is therefore not evidence that B increased white highlight clipping. Stage 26 close-up measurements are more useful: base roughness 0.20→0.24 did not remove the fixed white/red highlight cores, while bright-region area changed slightly. Stage 27's overview pair is a consistency check, not a conclusive material-quality comparison.

## Source investigation and next controlled variable

The ball shader assigns:
- `ROUGHNESS = resin_roughness` for the base resin reflection;
- `CLEARCOAT = coat_amount`;
- `CLEARCOAT_ROUGHNESS = coat_roughness` for the clearcoat reflection lobe.

Stage 25 tested `coat_amount`; Stage 26 tested `resin_roughness`. The clearcoat roughness remains a separate, not-yet-isolated control. The next diagnostic therefore changes only `coat_roughness` from 0.17 to 0.22, leaving `resin_roughness=0.20` and `coat_amount=0.22` fixed.

The Stage 28 B commit is `d4c9cd7e14c3c4fc786738fb5774dedbf080968a`, a child of approved A `8b0666291d563073992bad4fa454220266b0c8af`. Verified diff: one changed file (`base_view.gd`) and one changed line (`coat_roughness 0.17 -> 0.22`). Stage 28 instructions are in `visual_audit/STAGE28_INSTRUCTIONS.md`.

## Decision

- Retain A as the approved baseline.
- Do not promote the Stage 27 B diagnostic.
- Do not remove the WhiteYetiChair automatically; record it as a venue art-direction item.
- Do not alter production/main, EOS, online services, updater, game rules, or physics.
- Stage 28 is prepared but must not be run until the local pinned-pair staging helper is updated and verified. Queue-driven unattended capture and report upload remain disabled.

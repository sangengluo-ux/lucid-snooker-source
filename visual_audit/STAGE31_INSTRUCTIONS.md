# Stage 31 — Ball-Scale Capture Capability Baseline (A/B must be pixel identical)

## Purpose

Stages 25–30 all measured ball material changes on a single 1920×1080 broadcast wide shot where a
ball is only ~13 px in diameter. Every result therefore collapsed into "1–2 pixel difference" and
could not answer the actual question: whether the white ball still has a blown-out white core, and
whether clearcoat gloss survives. This stage adds a fixed ball-scale close-up capture set and proves
its determinism. **No material parameter is tested here.**

## Commit pair

- A commit: `a97503602ce48181ee59a5d6e34089ca1d24ac8f`
- B commit: `ea5d8e5ecd787df9430905f558fd7454649b6a8b`
- Branch: `visual/broadcast-ultra`

- A: this commit restores the approved `coat_amount = 0.22` baseline (Stage 30 kept A and rejected
  `0.16`; the branch tip still carried the rejected value, so A cleans that up).
- B: A plus one comment line inside the ball material block. **Zero render change by design.**
- A and B must produce identical frames on every view. Any visible or numeric difference between A
  and B is a determinism/agent defect, not a material finding.

## Unique variable

None. All rendering parameters must be verified equal between A and B:

| parameter | required value |
|---|---|
| coat_amount | 0.22 |
| coat_roughness | 0.17 |
| resin_roughness | 0.20 |
| albedo_gain | 0.98 |
| fill_glow | 0.002 |
| ACES exposure | 1.08 |
| Glow | true |
| ReflectionProbe intensity | 0.35 |
| top light energy / specular | 1.00 / 0.40 |
| contrast / saturation | 1.06 / 1.02 |
| softbox_gain | 0.78 |

## Capture set (per side, one Godot run)

Primary broadcast capture is unchanged from Stage 24–30: 1920×1080, camera `(0.0, 2.60, -4.60)`,
FOV 45, target `(0.0, 0.02, 0.30)`, 22 balls, fixed shader time, 120 perf samples, file
`captures/lucid_visual_capture.png` + `captures/capture-metadata.json`.

Additional fixed views are written by the harness to `captures/views/<name>.png`, each with its own
camera transform recorded in `capture-metadata.json` → `additional_views[]`:

| view | intent | camera rule | FOV |
|---|---|---|---|
| `w1` | white ball, cue side | white centre + (0.00, 0.26, −0.52) | 30 |
| `cw` | white ball, side low angle | white centre + (0.36, 0.11, −0.42) | 28 |
| `sr` | single red / red pack front | first red + (0.00, 0.26, −0.52) | 30 |
| `r1` | red pack wide close | red centroid + (0.00, 0.62, −1.35) | 34 |
| `colors` | colour balls close | blue/pink midpoint + (0.00, 0.30, −0.72) | 34 |
| `panorama` | venue wide | `(0.0, 3.20, −6.10)` target `(0.0, 0.02, 0.30)` | 50 |

At these distances a ball is ~200–260 px across, which is enough to judge highlight shape, surface
grading and clearcoat response.

## Required verification before running

1. Confirm both commits exist, resolve their trees, and confirm A and B are ancestors of the current
   `visual/broadcast-ultra` head.
2. Print the A→B diff. It must contain exactly one file (`base_view.gd`) and exactly one added comment
   line, and no changed numeric value.
3. Read the staged `base_view.gd` on both sides and print every ball-material parameter listed above.
4. Confirm the harness produced 6 view PNGs per side plus the primary capture, and that
   `additional_views[].status` is `VIEW_CREATED` for all six.

## Required measurements

- Determinism: A/B primary capture and each view must be byte-identical or at most JPEG-free PNG
  identical; report whole-image MAE per view (expected 0.000000).
- Broadcast legacy pixel audit must still run (unchanged method, unchanged coordinates).
- New close-up metrics per side, white ball in `w1` and `cw`: glow core area (all channels ≥ 250 and
  ≥ 245 pixel count), pure-white pixel count, core max channel value, surface luminance range inside
  the ball minus the core, and bottom-shadow luminance band.
- Red ball metrics in `sr` / `r1`: pixel count ≥ 250, pure white count, whether the red channel
  dominates the highlight, plus saturation at the highlight edge.
- Panorama: mean luminance and whether the venue/lamps/cloth stay identical between A and B.

## Report

`visual_audit/STAGE31_REPORT.md` must include: commit/blob verification, the printed diff, staged
parameter table, per-view A/B pairing, MAE per view, close-up metrics above, FPS / p95 / p99 /
>10 ms frame counts, shader and GDScript error counts, and a plain answer to:

- Is the ball-scale capture set deterministic and usable for judging material?
- What does the close-up actually show about the white ball's white core (is it a specular reflection
  of the softbox, or a shading/albedo problem)?
- Does clearcoat gloss read correctly at ball scale?

Diagnostic only. Do not add parameters, do not start Stage 32, do not merge, do not publish.

## Protections

- Work only inside `D:\Godot\test\`, in an independent run folder.
- Never modify `D:\Godot\projects\LUCID`, `main`, EOS, networking, room codes, physics, rules, shot
  parameters, or auto-update.
- Keep every existing `D:\Godot\test\LUCID*` directory.
- Stop after uploading evidence and the report.

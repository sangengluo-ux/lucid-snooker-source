# Stage 28 — Clearcoat Roughness A/B Diagnostic

> One variable only: `coat_roughness`. Do not change the base resin roughness, coat amount, lighting, exposure, shader, camera, or ball layout.

## 1. Immutable versions

Repository: `sangengluo-ux/lucid-snooker-source`  
Branch: `visual/broadcast-ultra`

- A approved baseline: `8b0666291d563073992bad4fa454220266b0c8af`
- B diagnostic: `d4c9cd7e14c3c4fc786738fb5774dedbf080968a`

Verified diff:
- Exactly one source file changed: `base_view.gd`
- Exactly one line changed:
  - A: `resin.set_shader_parameter("coat_roughness", 0.17)`
  - B: `resin.set_shader_parameter("coat_roughness", 0.22)`
- `base_view.gd` Git blob:
  - A: `b408c734856e3118b2e9cbaa3f4a2e046079b97b`
  - B: `4b554024504779086e9f7d5ce364b64f6a6963ea`

This diagnostic commit is not approved for production and must not be merged or installed.

## 2. Fixed parameters

The following must remain identical at runtime:

- `resin_roughness=0.20`
- `coat_amount=0.22`
- `coat_roughness`: A `0.17`; B `0.22` (only variable)
- Shader `SPECULAR=0.22`, `METALLIC=0.0`
- `albedo_gain=0.98`
- `fill_glow=0.002`
- ACES exposure `1.08`
- Glow enabled; intensity `0.24`, strength `0.82`, bloom `0.055`, threshold `1.06`, scale `1.2`
- ReflectionProbe intensity `0.35`
- Three overhead SpotLights: energy `1.00`, specular `0.40`
- Key DirectionalLight: energy `0.16`, specular `0.70`
- Fill DirectionalLight: energy `0.19`
- Contrast `1.06`, saturation `1.02`

Verify the source and runtime values before capture. If anything other than `coat_roughness` differs, stop and report.

## 3. Safety scope

- Create fresh A/B copies only below `D:\\Godot\\test\\LucidSnookerTestAgent\\runs\\`.
- Never overwrite or reuse the Stage 27 run directory.
- Do not change `main`, formal install folders, game rules, physics, shot parameters, EOS, online/P2P, or updater.
- Do not merge the diagnostic commit, publish a game build, or install B as the approved preview.
- Never close another game or unrelated Godot process.
- Graphical capture and report upload are permitted only after the user manually opens the V0.3 control panel and confirms the non-gaming-session prompt. The agent must not auto-start at Windows logon, run as a service, or start a task before that explicit user action.
- Game detection must remain enabled by default. The manual override is an explicit, visibly warned user control and must never turn on automatically. If a game or unrelated Godot process is detected while override is off, defer or stop the agent-owned capture without closing the other process.
- The user must retain visible pause, resume, and safe-stop controls. If capture was interrupted, resume creates a fresh attempt directory and preserves all earlier evidence. If a complete report is waiting for upload, resume retries that upload without recapturing or overwriting the report.

## 4. Capture and comparison

Use the same isolated Godot 4.7.2 Forward+ harness, 1920×1080 viewport, fixed ball layout, camera transform/FOV, warm-up, and sample count for A and B. Preserve both original lossless PNGs, metadata, and logs.

The current overview places the balls relatively small in frame. Therefore, treat whole-image similarity as a consistency check, not as sufficient visual evidence. Review native-resolution ball crops alongside the numeric ROI data.

## 5. Highlight metrics and correct interpretation

The previous audit's `clipped_any_fraction` counts a pixel if **any one** RGB channel is ≥250. This is not a reliable standalone specular-white metric for red balls because the red albedo channel can naturally be near 255.

For each valid ball ROI, record and compare:
- `near_white_fraction` (all three RGB channels ≥250), especially for white and red ball ROIs;
- pure-white fraction / count (RGB = 255,255,255), where available;
- per-ball mean luminance;
- the original A/B image crops.

Keep the broad any-channel ≥250 field but label it explicitly as a broad channel-saturation indicator. Do not label it "red-ball white-highlight clipping."

## 6. Visual acceptance checklist

1. Does B reduce the size/intensity of the hard white specular core on the white ball?
2. Do red-ball highlights retain red color instead of forming neutral white spots?
3. Is the highlight broadened smoothly, or does it create a larger washed-out patch?
4. Is clearcoat still visibly glossy and resin-like, without a cloudy/plastic/matte appearance?
5. Are the sphere silhouette, color saturation, and shadow-side gradients preserved?
6. Are cloth, rails, venue displays, and overall broadcast lighting unchanged?

Do not choose B from a single scalar metric. Combine native-resolution crops, near-white ROI values, and visual inspection.

## 7. Performance and errors

Record the 120 frame-time samples, mean/p05 FPS, p95 frame time, all import/shader/GDScript errors, and engine shutdown warnings for each group. The previously observed seven Texture RID shutdown warnings must be recorded and compared rather than silently discarded.

## 8. Report

Create `visual_audit/STAGE28_REPORT.md` on the visual branch with:
- actual commits, parent relationship, file diff, and blob hashes;
- source and runtime parameter checks;
- original A/B capture paths, hashes, dimensions, metadata, and log inventory;
- per-ball near-white ROI and luminance comparisons;
- native-resolution ball crops or their fixed coordinates;
- visual quality checklist conclusions;
- performance and error/warning comparison;
- explicit decision to retain A or recommend B for further review.

A report status of `READY_FOR_VISUAL_REVIEW` is only an evidence-completeness status, not approval of B.

Stop after the report. Do not proceed to another stage without review.

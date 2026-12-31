# Stage 30 — Clearcoat Amount Moderate Step A/B

> One variable only: `coat_amount`. This is a moderate-step follow-up after Stage 25 (extreme 0.10) and Stage 29 (roughness range, no measurable effect). Diagnostic only. Do not change any other material, shader, lighting, exposure, camera, scene, ball layout, or harness setting.

## 1. Immutable versions

Repository: `sangengluo-ux/lucid-snooker-source`
Branch: `visual/broadcast-ultra`

- A approved baseline commit: `a5f132027dfffe78900ed75c5a65d18dbf533e85`
- B diagnostic commit: `3812b3d01d6fbd2a2006b28ba07e12faae08ff2a`
- A parent: Stage 29 documentation commit `e35bbdc9e113d0d34e858205a4baebbf65ee030a`
- B parent: A commit `a5f132027dfffe78900ed75c5a65d18dbf533e85`
- A `base_view.gd` blob: `b408c734856e3118b2e9cbaa3f4a2e046079b97b` (byte-identical to the reviewed Stage 29 A baseline)
- B `base_view.gd` blob: `82c349601373cea9f49412d7ec4b79d4aa703c05`

Expected A/B diff:
- Exactly one changed file: `base_view.gd`
- Exactly one changed line:
  - A: `resin.set_shader_parameter("coat_amount", 0.22)`
  - B: `resin.set_shader_parameter("coat_amount", 0.16)`

Before staging, verify both commits are ancestors of the current `visual/broadcast-ultra` branch head, verify the exact one-line diff and blob hashes. If any identity, ancestry, or diff check fails, stop and report; do not repair or reinterpret the pair.

B is diagnostic only. Do not merge, install, release, or mark B as approved.

## 2. Unique variable and fixed parameters

- A: `coat_amount=0.22`
- B: `coat_amount=0.16`

All other values must remain identical and be verified from source/runtime:
- `resin_roughness=0.20`
- `coat_roughness=0.17`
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

If any non-target value differs, stop the pair and report the exact mismatch.

## 3. Why this test exists

Stage 29 compared `coat_roughness` 0.17 vs 0.30 and found almost no observable difference (mean absolute channel difference 0.0014, changed pixels 0.006%, white-ball and red-ball near-white fractions effectively unchanged). The roughness axis is therefore flat across its usable range.

Stage 25 already tested the extreme `coat_amount=0.10` and it was not adopted, because the clearcoat lacquer read degraded. The open question is whether a moderate reduction — 0.22 down to 0.16, halfway toward the rejected extreme — keeps the wet lacquer look while actually reducing the clipped white core on the white ball.

Do not infer that 0.16 is better merely because it is closer to the previously rejected value, and do not treat a smaller white-clipped pixel count as sufficient proof of improvement.

## 4. Safety and isolation

- Create a fresh run folder only below `D:\Godot\test\LucidSnookerTestAgent\runs\`.
- Do not overwrite, reuse, or delete any earlier run.
- Keep game detection enabled by default.
- Never close another game or unrelated Godot process. If one is detected, defer safely.
- Preserve visible pause, resume, and safe-stop behavior. An interrupted capture must be preserved and any retry must use a fresh attempt directory.
- Never modify formal `main`, the formal install, the updater, EOS, networking, P2P/room-code, physics, rules, or shot parameters.
- No PR merge, no production installation, and no EXE release.

## 5. Fixed capture conditions

Use the existing reviewed Godot 4.7.2 Forward+ isolated A/B harness exactly as implemented:
- 1920×1080 viewport
- camera position `(0.0, 2.60, -4.60)`, FOV `45°`
- fixed 22-ball layout and deterministic shader time
- same warm-up and 120 performance samples for A and B
- same A/B run order and capture path contract

Do not change the harness to make either version look better. Preserve both original lossless `lucid_visual_capture.png` files, metadata, runtime logs, source-stage manifests, and the complete evidence ZIP.

## 6. Required highlight analysis

For the white ball ROI and each of the 15 red-ball ROIs, record:
- near-white fraction where all three RGB channels are ≥250;
- near-white fraction at the ≥245 threshold;
- pure-white pixel count and fraction where RGB is exactly 255,255,255;
- broad any-channel ≥250 fraction, explicitly labelled as a channel-saturation indicator and not as white clipping for coloured balls;
- mean luminance and ROI sample count.

Additionally, for each side, anchor an 11×11 window at the brightest pixel inside the white-ball ROI, and another 11×11 window at the brightest pixel inside the red-ball ROI. Report for both windows:
- window mean RGB;
- pure-white pixel count in the window;
- maximum R channel value (does it still reach 255).

Do not force the windows to the same absolute coordinates across A and B; anchor them per capture and state the coordinates used, because the highlight centre may shift between the two coat amounts. Report absolute coordinates for both sides.

Also record whole-image mean absolute channel difference and changed-pixel fractions at threshold 8 and threshold 32. Compare the original A/B captures, not just resized contact sheets. A/B crops must use identical scaling.

## 7. Visual review criteria

Answer each item explicitly:
1. Does B restore recognisable surface texture and shading gradation at the white-ball centre, or does it only dim a smaller clipped spot?
2. Does the red ball keep a red highlight instead of a pure white one?
3. Is the dark-side gradient preserved, or does the ball lose volume and start to look flat/matte?
4. Are the coloured balls (red, yellow, blue, green, pink, brown, black) still saturated and clearly distinct?
5. Is the ball silhouette still clean, without grey haze or edge glow?
6. Does the clearcoat still read as wet lacquer gloss rather than frosted plastic?
7. Is the highlight edge natural, without a hard white patch or a hard step?
8. Are the cloth, rails, venue displays, audience, and overall broadcast brightness unchanged?

The white-ball and clearcoat items are mandatory for a positive decision. A small reduction in clipped pixel count alone is insufficient.

## 8. Performance and errors

Keep all 120 frame-time samples for each group. Report mean FPS, p05 FPS, p95, p99 and maximum frame time, and the number of frames over 10 ms and over 16.67 ms. Include import, shader, GDScript, runtime, and shutdown warnings. Compare known historical Texture RID warnings explicitly; do not suppress them.

## 9. Report and stop condition

The automatic evidence inventory status `READY_FOR_VISUAL_REVIEW` is not a quality pass. The report must keep that distinction.

After the local evidence bundle has been uploaded to `automation/local-agent/reports/stage30-clearcoat-amount-moderate-ab-20261230/`, stop. Do not automatically start Stage 31, do not merge B, and do not change the approved baseline. Wait for visual review.

The final review report should be added as `visual_audit/STAGE30_REPORT.md` after the evidence is examined. It must include the actual commit/diff/blob verification, runtime parameter checks, per-ROI metrics, the fixed 11×11 window results, original A/B capture links/paths and hashes, the visual checklist, performance/errors, and a clear decision to retain A or recommend B for further review.

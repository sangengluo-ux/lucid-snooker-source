# Stage 29 — Clearcoat Roughness Range A/B

> One variable only: `coat_roughness`. This is a wider-range follow-up to Stage 28, not a production change. Do not change any other material, shader, lighting, exposure, camera, scene, ball layout, or harness setting.

## 1. Immutable versions

Repository: `sangengluo-ux/lucid-snooker-source`  
Branch: `visual/broadcast-ultra`

- A approved baseline commit: `b4c25709899192cb1ddd9ffadfeca84145fb2604`
- B diagnostic commit: `9310564a1be08486303159e8daf71ce0f451012e`
- A parent: Stage 28 review/documentation commit `e43d4055201bef7e9d33d5046731a0f89c7da5f7`
- B parent: A commit `b4c25709899192cb1ddd9ffadfeca84145fb2604`
- A `base_view.gd` blob: `b408c734856e3118b2e9cbaa3f4a2e046079b97b`
- B `base_view.gd` blob: `02b6c450cd0096205b71c1c4afae2145a53f5bcb`

Expected A/B diff:
- Exactly one changed file: `base_view.gd`
- Exactly one changed line:
  - A: `resin.set_shader_parameter("coat_roughness", 0.17)`
  - B: `resin.set_shader_parameter("coat_roughness", 0.30)`

Before staging, verify the commits are ancestors of the current `visual/broadcast-ultra` branch head and verify the exact one-line diff and blob hashes. If any identity, ancestry, or diff check fails, stop and report; do not repair or reinterpret the pair.

B is diagnostic only. Do not merge, install, release, or mark B as approved.

## 2. Unique variable and fixed parameters

- A: `coat_roughness=0.17`
- B: `coat_roughness=0.30` (upper end of the shader's declared 0.01–0.30 range)

All other values must remain identical and be verified from source/runtime:
- `resin_roughness=0.20`
- `coat_amount=0.22`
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

Stage 28 compared 0.17 vs 0.22. The uploaded result showed:
- white-ball ROI near-white fraction unchanged at 1.4925%;
- average red-ball ROI near-white fraction decreased from 1.8554% to 1.1702%;
- whole-image changed-pixel fraction over threshold 8 was only 0.002315%;
- the contact sheets were visually almost indistinguishable at preview scale.

That result did not justify adopting 0.22. Stage 29 deliberately widens only the same variable to the declared upper bound, to determine whether the clearcoat roughness has a meaningful and controlled effect. Do not infer that 0.30 is better merely because it is a larger change.

## 4. Safety and isolation

- Create a fresh run folder only below `D:\\Godot\\test\\LucidSnookerTestAgent\\runs\\`.
- Do not overwrite, reuse, or delete Stage 28 or any earlier run.
- Only run after the user's manual V0.3 control-panel start and non-gaming-session confirmation. Keep game detection enabled by default.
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

For the white ball and each of the 15 red balls, record:
- near-white fraction where all three RGB channels are ≥250;
- pure-white pixel count/fraction where RGB is exactly 255,255,255, if available;
- broad any-channel ≥250 fraction, explicitly labelled as a channel-saturation indicator (not white-highlight clipping for red balls);
- mean luminance and ROI sample count.

Also record whole-image mean absolute channel difference and changed-pixel fractions at the defined thresholds. Compare the original A/B captures, not just resized contact sheets. A/B crops must use identical ROI coordinates and identical scaling.

## 7. Visual review criteria

Answer each item explicitly:
1. Does B reduce the hard white core on the white ball, or merely spread it into a larger bright patch?
2. Do red-ball highlights retain their red hue, or become neutral/washed out?
3. Is the highlight transition smoother without looking cloudy or matte?
4. Is the clearcoat still visibly glossy and resin-like?
5. Are ball color, silhouette, shadow-side gradient, and dark-side detail preserved?
6. Are the cloth, rails, venue displays, and overall broadcast lighting unchanged?

The white-ball result is mandatory for a positive decision; a small red-ROI improvement alone is insufficient.

## 8. Performance and errors

Keep all 120 frame-time samples for each group. Report mean/p05 FPS, p95 frame time, and any material performance difference. Include import, shader, GDScript, runtime, and shutdown warnings. Compare known historical Texture RID warnings explicitly; do not suppress them.

## 9. Report and stop condition

The automatic evidence inventory status `READY_FOR_VISUAL_REVIEW` is not a quality pass. The report must keep that distinction.

After the local evidence bundle has been uploaded to `automation/local-agent/reports/stage29-clearcoat-roughness-range-ab-20261230/`, stop. Do not automatically start Stage 30, do not merge B, and do not change the approved baseline. Wait for visual review.

The final review report should be added as `visual_audit/STAGE29_REPORT.md` after the evidence is examined. It must include the actual commit/diff/blob verification, runtime parameter checks, per-ball ROI metrics, original A/B capture links/paths and hashes, visual checklist, performance/errors, and a clear decision to retain A or recommend B for further review.

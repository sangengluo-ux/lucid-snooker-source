# Lucid Snooker — Broadcast Ultra Visual Upgrade

## Scope and safety
- Target: broadcast-style snooker presentation, Ultra quality target, hybrid camera language.
- This branch is isolated from `main`; do not merge or publish a desktop updater package until the project has been opened and tested in the target Godot version.
- No changes to EOS, online rooms, networking, game rules, physics, shot parameters, or updater behavior.
- Preserve existing venue, table, shader, and camera systems; refine them incrementally.

## Source audit
- Renderer: Forward+, 3D MSAA enabled, ACES tonemapping, SSAO, SSR, volumetric fog, glow, 4096 shadow maps.
- Lighting: three existing overhead spotlights, warm key/fill directional lights, venue pendant geometry, and a reflection probe. The visual problem to solve is calibration and shadow quality, not simply adding more lights.
- Ball finish: existing resin/clearcoat shader, Fresnel response, simulated softbox reflection, 64 x 40 sphere mesh, and reflection probe.
- Table finish: existing felt micro-detail/normal/roughness/AO textures, wood finish, pocket/leather treatment, and table model validation.
- Venue: existing multi-tier audience geometry/materials, perimeter boards, stage display, trophy, carpet, and pendant.
- Cameras: existing standard camera, free/orbit inspection, shot-follow director, low pocket angle, high overview, and dissolve transition.

## Implemented in this branch
### Stage 1 — restrained spotlight softening
- Updated only the three existing table spotlights in `base_view.gd`.
- Added a modest source size and shadow blur to soften overly hard CG shadow edges.
- Kept light count, energy, color, range, cone angle, positions, shadow biases, environment, materials, and gameplay untouched.
- This is a controlled first pass, not a claim that the lighting is fully calibrated.

## Implemented in this branch

### Stage 2 — restrained ball-resin highlights
- Slightly increased the base resin roughness and clearcoat roughness.
- Reduced clearcoat strength, simulated softbox reflection gain, and fill emission.
- Kept ball colors, mesh resolution, reflection probe, lighting, and all gameplay systems unchanged.
- Intent: broaden and calm the sharp plastic-like highlights while retaining readable polished-resin reflections.
- Runtime validation is still required, especially for the white ball and darker red/blue balls under the default camera.

## Stage 3 — screenshot-led material calibration

Based on the first local runtime screenshots:
- Reduced the synthetic hard pane highlight on ball resin and broadened its edge.
- Raised ball base/clearcoat roughness and reduced clearcoat strength, softbox gain, and fill emission to reduce the plastic-like pin highlights.
- Increased the ball sphere mesh from 64×40 to 96×64 segments to improve close-up silhouette and shading continuity.
- Slightly restrained the baize green and reduced its self-emission so the cloth reads less neon under the broadcast lights.
- No camera, gameplay, physics, EOS, networking, room-code, or updater changes.

Runtime acceptance is still required. In particular, verify the white ball for faceting, red/blue ball highlight shape, felt color under the main broadcast camera, and frame-time impact of the denser sphere mesh.

## Stage 4 — remove synthetic ball highlight geometry

Based on the latest runtime screenshots:
- Removed the procedural rectangular softbox/panel emission from the ball shader.
- Ball highlights now come from the actual overhead lights and ReflectionProbe, with only subtle arena rim fill retained.
- This directly targets the hard rectangular white blocks visible on red balls and the patchy white-ball appearance.
- No changes to ball physics, gameplay, EOS, networking, room codes, cameras, or updater.

## Required runtime validation before merge
Open the project in its configured Godot version and inspect:
1. Default broadcast camera: even illumination across the full baize, no washed-out white ball.
2. Four table corners: no obvious spotlight seams or dark falloff.
3. Ball close-up: readable color, controlled clearcoat highlights, no broad white clipping.
4. Ball contact shadows: soft but still visibly grounded; no detached dark halos.
5. Cushion and pocket close-ups: detail remains legible.
6. Venue wide shot: audience remains subordinate to the table; no excessive fog/glow.
7. Frame pacing and GPU load on the target PC; compare before/after at the same resolution.

If the new softness causes excessive blur or performance loss, revert the two added spotlight parameters before proceeding.

## Next stages (after screenshots and runtime checks)
1. Calibrate exposure, key/fill balance, spotlight overlap, and contact shadows using screenshots from the actual target PC.
2. Tune ball resin reflections against the physical pendant and reflection probe; do not stack stronger fake emission on top of the real light.
3. Tune baize response, wood clearcoat, pocket cavity darkness, and table-to-floor contact.
4. Improve venue depth and audience luminance hierarchy without adding expensive real-time lights indiscriminately.
5. Refine hybrid camera timing, composition, and depth of field; keep gameplay-critical table views sharp.
6. Add selectable Ultra / High / Balanced rendering profiles only after measuring actual frame time and GPU memory.

## Acceptance checklist
- No parser/runtime errors.
- No gameplay, physics, rules, EOS, networking, room-code, or updater regressions.
- Broadcast table view reads clearly at normal play distance.
- Close-ups retain ball color and material detail without clipped highlights.
- No visible shadow acne, detached contact shadows, reflection flicker, or excessive bloom.
- Stable frame pacing on the target PC.

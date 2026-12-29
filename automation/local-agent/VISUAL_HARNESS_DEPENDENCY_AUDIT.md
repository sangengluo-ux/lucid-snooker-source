# Lucid Snooker v0.2 — Visual Harness Dependency Audit

Date: 2026-12-29
Source ref audited: `automation/local-test-agent` (read-only static inspection)

## Result

**A clean visual harness is technically plausible, but this audit is not a runtime approval.** The proposed entry point is `base_view.gd`, instantiated by a separate test-only scene and supplied with a fixed ball layout and a dedicated camera. It builds the existing venue, table, lighting, reflection probe, and ball materials without needing the practice scene's `Online` startup path.

No harness files have been staged or launched yet. No game source was changed by this audit.

## Direct script dependency closure

The following scripts are directly preloaded by `base_view.gd`:

- `base_view.gd`
- `table_physics.gd`
- `table_pro.gd`
- `arena.gd`
- `event_type.gd`
- `shot_preview.gd`
- `aim_geometry.gd`

The following shaders are directly preloaded:

- `contact_shadow.gdshader`
- `aim_guide.gdshader`
- `cue_path.gdshader`
- `aim_lane.gdshader`
- `cue_ash.gdshader`
- `cue_wrap.gdshader`
- `cue_solid.gdshader`
- `ball_resin.gdshader`

Additional shaders loaded by `arena.gd` / `table_pro.gd`:

- `trophy.gdshader`
- `audience_live.gdshader`
- `table_finish.gdshader`

## Data and image resources identified

- `assets/table_ultra_data.bin` — loaded by `table_pro.gd`; required for the Ultra table geometry.
- `assets/broadcast_camera.glb` and its `.import` sidecar — used by the arena's TV-camera rig.
- `media/cup.bin`, `media/lounge.bin`, `media/side.bin` — read by arena construction.
- `media/audience/audience_rows.png` and its `.import` sidecar.
- `media/screen.jpg` and its `.import` sidecar.
- `media/lucid.jpg`, `media/leather.jpg` and their `.import` sidecars.
- `media/venue/sky.jpg`, `10-short.jpg`, `12-tunnel.jpg`, `A.png`, `B.jpg`, `C.png`, `Home.png`, `corner.png`, plus each corresponding `.import` sidecar.
- `external-assets/texturecan-snooker-cloth/fabrics_0075_color_1k.jpg`
- `external-assets/texturecan-snooker-cloth/fabrics_0075_normal_opengl_1k.png`
- `external-assets/texturecan-snooker-cloth/fabrics_0075_roughness_1k.jpg`
- `external-assets/texturecan-snooker-cloth/fabrics_0075_ao_1k.jpg`
- The cloth textures' `.import` sidecars.

The cloth ZIP, audio files, unrelated UI textures, and EOS addon are not part of this initial visual dependency list.

## Entry-point observations

- `base_view.gd` extends `Node3D`; its `_ready()` constructs `Arena.new()`, calls `TablePro.load_table()`, creates the lighting/environment/reflection probe, and prepares ball materials.
- Its public `show_balls(Array[Table.Ball])` method creates and positions the actual high-resolution ball meshes with the production resin shader and contact-shadow shader.
- Table coordinates map directly to world coordinates as `Vector3(x, height, z)`.
- `table_physics.gd` is a `RefCounted` data/physics class. A test harness can construct `Table.Ball` values without running the practice scene.
- `arena.gd` has a per-frame `_process` method that queries the active viewport camera for sightline fading. A harness must create and activate its own `Camera3D` before capture.
- `table_pro.gd` reads the Ultra table binary relative to the executable directory when not running in the editor, and falls back to the project resource in the editor. This path behavior must be explicitly tested in the staged harness.

## Important remaining checks before implementation

1. Read the complete `arena.gd` and `table_pro.gd` resource references and ensure every dynamic `load()` target is included. This audit lists the paths observed in static source inspection; it does not claim a complete transitive closure for dynamically assembled paths.
2. Inspect every `.import` sidecar for source paths and import settings. Preserve required sidecars for GLB/image resources.
3. Inspect `table_pro.gd` binary parsing and runtime path logic. Confirm whether editor import or packaged runtime needs the binary at a specific location.
4. Create a new project file only under the agent-owned run/harness area. It must have its own main scene and must not copy the production `project.godot`.
5. Build a minimal scene that instantiates `base_view.gd`, creates a fixed `Array[Table.Ball]`, calls `show_balls()`, and activates a fixed camera. Do not call practice, online, updater, shot execution, or network code.
6. Run headless parse/import validation and then a controlled graphical capture on the user's machine only after the allowlist and runtime boundary are reviewed.

## Exclusions

Do not stage or load:

- production `project.godot`
- `practice.gd` or `practice.tscn`
- `online.gd`, EOS addon files, or any EOS configuration
- `update_service.gd`
- production updater or user-data paths
- audio assets (unless a later visual requirement explicitly needs them)

## Safety status

Static dependency audit only. No Godot process was started. No EOS service or updater was invoked. No local files were modified. Automated capture, report upload, and preview remain disabled.


## Pinned source allowlist and staging prototype — 2026-12-29

A 56-file allowlist was added at `automation/local-agent/VISUAL_SOURCE_ALLOWLIST.json`, pinned to immutable visual-branch commit `8b0666291d563073992bad4fa454220266b0c8af`. It contains the seven required scripts, visual shaders, Ultra table binary, arena GLB/binary assets, venue/audience images, cloth textures, and their required import sidecars. Each entry carries its Git blob SHA-1.

`Stage-LucidVisualSource.ps1` downloads only those exact listed paths from the fixed `raw.githubusercontent.com` host and immutable commit URL, verifies each file's Git blob SHA-1 before accepting it, rejects path traversal and reparse points, and writes only below the agent-owned run folder. It does not fetch an archive or download unlisted files. The production project configuration, practice scene, online scripts, updater, and EOS addon are excluded.

This stager currently supports the one pinned baseline commit only. It is not yet an A/B source copier: candidate commits require a separately reviewed commit-diff allowlist and per-commit blob manifest before staging. The stager has not been deployed or run on the user's PC.

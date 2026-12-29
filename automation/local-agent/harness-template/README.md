# Isolated visual harness template

This directory is a **template**, not a runnable project by itself. A staging step must copy only the reviewed visual dependency allowlist into a disposable run directory, placing the production visual scripts and resources at the project root so their existing `res://...` paths resolve. Then copy this template's `project.godot`, `visual_harness.tscn`, and `visual_harness.gd` to that disposable root.

The template has no autoloads, no production main scene, no EOS addon, no online manager, and no updater. Do not copy the production `project.godot`, `practice.tscn`, `practice.gd`, EOS addon, `online.gd`, or `update_service.gd`.

## Fixed capture setup

- 1920×1080 windowed viewport, Forward Plus, MSAA 3D 8x (Godot setting value 3), fixed camera transform/FOV.
- Fixed ball positions are constructed as `Table.Ball` objects and passed to the existing `BaseView.show_balls()`.
- The harness waits 24 process frames and two post-draw frames before writing `user://lucid_visual_capture.png` and `user://capture-metadata.json`.
- The user-data path is isolated by the harness-specific `config/custom_user_dir_name`.

## Determinism gate

The production audience shader uses Godot's global `TIME`, so identical scene/camera captures at different wall-clock moments would not be pixel-identical. Before any A/B run, staging must create a **test-copy-only** shader variant by adding a `uniform float harness_time = 0.0` and replacing the shader's `TIME` references with `harness_time`. This modification must be applied identically to A and B copies, recorded in each run manifest, and never committed to the visual source branch. The production shader remains unchanged. Other nondeterministic sources (GPU/driver, reflection-probe timing, temporal effects) still require repeat-capture tolerance tests.

## Status semantics

A created PNG is not an accepted visual result. The report must distinguish process exit, image creation, parse/import errors, runtime errors, repeatability, pixel metrics, and human visual review. Do not infer visual quality or FPS success from file creation.

## Current limitation

This template has not yet been staged with source assets or run in Godot. The A/B source copier, PNG extraction from the isolated `user://` directory, runtime log scanner, and performance sampler are not implemented here.

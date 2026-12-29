# Lucid Snooker v0.2 — Local Run Manifest

This schema describes one isolated A/B test run below:

D:\Godot\test\LucidSnookerTestAgent\runs\<task_id>\

The manifest is data only. It must never contain shell commands, PowerShell, executable paths, arbitrary local paths, access tokens, EOS values, or URLs that the local agent might execute.

## Required manifest

~~~json
{
  "schema_version": 1,
  "task_id": "stage27-example-001",
  "stage": 27,
  "source_repository": "sangengluo-ux/lucid-snooker-source",
  "source_branch": "visual/broadcast-ultra",
  "a_commit": "0000000000000000000000000000000000000000",
  "b_commit": "1111111111111111111111111111111111111111",
  "created_utc": "2026-12-29T00:00:00Z"
}
~~~

The example SHAs above are placeholders, not valid test commits. A real run must use two independently reviewed, immutable 40-character commit IDs.

## Required run layout

~~~text
runs/
└── <task_id>/
    ├── manifest.json
    ├── ab-stage-manifest.json
    ├── A/
    │   ├── source-stage-manifest.json
    │   ├── harness-determinism-patch.json
    │   ├── project.godot
    │   ├── visual_harness.tscn
    │   ├── visual_harness.gd
    │   ├── captures/
    │   │   ├── lucid_visual_capture.png
    │   │   └── capture-metadata.json
    │   └── logs/
    │       └── godot.log
    ├── B/
    │   ├── source-stage-manifest.json
    │   ├── harness-determinism-patch.json
    │   ├── project.godot
    │   ├── visual_harness.tscn
    │   ├── visual_harness.gd
    │   ├── captures/
    │   │   ├── lucid_visual_capture.png
    │   │   └── capture-metadata.json
    │   └── logs/
    │       └── godot.log
    └── report/
        ├── pixel-audit.json
        ├── REPORT.md
        └── report.json
~~~

## Report builder behavior

New-LucidVisualReport.ps1 reads only the manifest and direct files in the fixed A/B capture and log folders. It verifies the task identity, fixed repository/branch, commit syntax, image readability, dimensions, matching capture names, file sizes, SHA-256 hashes, and reparse-point boundaries.

The builder writes only report/REPORT.md and report/report.json inside that run folder. It does not launch Godot, read project configuration, inspect file contents from logs, access the network, access credentials, upload, clean up, or modify game source.

## Status semantics

- READY_FOR_VISUAL_REVIEW: paired PNG files have matching names and dimensions, and the evidence inventory contains no detected structural issue. This is not a visual-quality pass, a pixel-audit pass, a performance pass, or proof that the camera and scene state were deterministic.
- INCOMPLETE: a required folder is missing, evidence files are malformed or mismatched, or another inventory issue was detected.

The report intentionally does not declare an A/B winner. Image review, region-specific pixel metrics, runtime parameter verification, frame-time analysis, and error-log interpretation remain separate acceptance steps.

## Activation state

The report builder is currently a branch prototype. It is not yet wired into the installed v0.1 monitor, is not included in the user's local installation, and has not passed a runtime acceptance test on the user's Windows computer. Report upload remains disabled.


## Capture metadata and quantitative pixel evidence

The isolated harness writes one lossless PNG and one `capture-metadata.json` per A/B side. Metadata records the fixed 1920×1080 viewport, camera transform/FOV, 24 warm-up frames, 120 frame-time samples, mean/P95 frame time, mean FPS, and P05 FPS estimate, and the projected screen-space center/radius of each of the 22 balls.

`New-LucidVisualPixelAudit.ps1` validates both source-stage manifests and deterministic patch records, checks that A/B camera and ball ROI metadata match, then invokes `LucidPixelAudit.cs` to compare the paired PNGs. The audit reports global mean absolute channel difference, changed-pixel fraction, overall brightness/saturation/clipping statistics, and per-ball clipped-pixel fractions. White-ball and red-ball highlight clipping are summarized separately.

`New-LucidVisualReport.ps1` includes the pixel-audit summary and A/B performance summaries when the evidence files are present. The report does not pick a winner or declare a visual-quality pass. Pixel metrics are diagnostic; GPU/driver repeatability and human review remain required.

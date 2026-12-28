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
    ├── A/
    │   ├── captures/
    │   │   └── <fixed-view-name>.png
    │   └── logs/
    │       └── <approved-log-name>.log
    ├── B/
    │   ├── captures/
    │   │   └── <same-fixed-view-name>.png
    │   └── logs/
    │       └── <approved-log-name>.log
    └── report/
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

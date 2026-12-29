# Lucid Snooker v0.2 — Startup Isolation Security Review

Date: 2026-12-29
Branch: `automation/local-test-agent`

## Decision

**BLOCK NORMAL-PROJECT LAUNCH FOR AUTOMATED CAPTURE AND PREVIEW.**

The current `project.godot` is not a safe test entry point. The automation runner must not launch it as-is, even from a copied A/B folder.

## Verified startup findings

1. `project.godot` declares multiple EOS-related autoloads, including the EOS runtime and platform/auth/lobby/P2P/session services.
2. The same project configuration contains EOS credential settings, including a client-secret field. The value is intentionally not reproduced in this report.
3. `Online` is an autoload. The practice scene's startup path calls its online UI setup and connects to online-manager signals.
4. `UpdateService` is also an autoload. Its `_ready()` path schedules an update check shortly after startup for a non-editor graphical run.
5. `EOSGRuntime` is an autoload whose runtime controller connects to EOS interfaces and ticks the EOS runtime each frame.

These findings mean a normal graphical launch can enter protected online/runtime and updater code paths. Merely copying the project to a test directory does not isolate those paths.

## Required safe direction

Do not edit the production project configuration or protected EOS/updater code to make tests easier.

Instead, investigate a **separate minimal harness project** under the agent-owned test area:

- A new, dedicated harness `project.godot` with no EOS, Online, or UpdateService autoloads.
- A test-only scene and scripts that load only the reviewed visual assets/materials needed for fixed camera shots.
- No reference to `Online`, EOS classes, updater APIs, room creation, network requests, or production user-data directories.
- A fixed scene/camera/ball-state contract and explicit capture points.
- A strict source allowlist. Do not copy `project.godot`, EOS addon binaries/configuration, `online.gd`, or `update_service.gd` into the harness.
- Before copying any source, inspect every dependency transitively. A visual script that references gameplay globals or protected autoloads is not eligible until replaced by a standalone test-only adapter.

## Secret hygiene

The tracked project configuration contains an EOS client-secret setting. Do not print, duplicate, log, or include its value in any test artifact. Because the setting is present in repository history, the owner should rotate/revoke the affected EOS client secret in the Epic developer portal and update the legitimate production configuration through the project's secure credential process. Removing a value from the current file alone would not remove it from Git history.

## Current capability

This review is static only. No game, EOS service, updater, or Godot process was launched. No local files or game source were modified. Automated capture, preview launch, and report publishing remain disabled.

## Gate to proceed

The next implementation task is to map the minimal visual dependency graph (starting with `base_view.gd`, `table_view.gd`, table/ball rendering, materials, and venue assets) and identify which parts can be loaded in a clean harness without protected autoloads. If that cannot be proven, capture remains disabled.

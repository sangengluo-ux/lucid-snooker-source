# Lucid Snooker Local Test Agent — Security Review

Version: 0.1 (monitor-only)  
Tool branch: `automation/local-test-agent`  
Game branch monitored by future test runners: `visual/broadcast-ultra`

## Current repository findings

- `.github/workflows/ai-playtest.yml` is a GitHub-hosted, headless AI match test. It is not a local visual A/B capture runner.
- `.github/workflows/release.yml`, `.github/scripts/publish_release.ps1`, and `update_service.gd` are part of the game-release/update path. This agent does not call, import, or modify them.
- Stage 26 now has `visual_audit/STAGE26_REPORT.md` and `visual_audit/stage26_pixel_audit.json`. The report rejects roughness 0.24 as an adopted setting; the accepted baseline is 0.20.
- No dedicated, tracked Stage 26 camera-positioning and screenshot-capture runner was found in the inspected project scripts. A deterministic visual runner must be built and reviewed before unattended A/B execution can be enabled.

## v0.1 scope

The agent polls one fixed public queue file every five minutes and records newly observed, schema-valid tasks under:

`%LOCALAPPDATA%\LucidSnookerTestAgent\inbox\`

Logs are written to:

`%LOCALAPPDATA%\LucidSnookerTestAgent\agent.log`

The agent is deliberately **monitor-only**. It detects a task but does not execute it. It does not yet clone/check out source, launch Godot, manipulate windows, capture screenshots, or upload reports. This is an intentional safety boundary until a deterministic local visual test adapter exists and has passed review.

## Security properties

1. User-level only. No administrator elevation, Windows service, scheduled task with elevated rights, or machine-wide registry changes.
2. Startup registration is limited to the current user's `HKCU\Software\Microsoft\Windows\CurrentVersion\Run` key.
3. Queue URL, repository, branch, and queue path are constants in the agent; no remote URL or command can override them.
4. No `Invoke-Expression`, `ScriptBlock::Create`, remote PowerShell execution, shell command fields, or remote executable download.
5. Only a small JSON manifest is read over HTTPS. A task is schema-checked; invalid tasks are rejected.
6. No GitHub token, EOS key, or other credential is stored by v0.1. The agent uses public read-only raw content.
7. It never reads or writes the formal game directory, never invokes the updater, never publishes a release, and never changes `main`.
8. It is single-instance and rotates its local log at approximately 2 MB.

## Installation

Run `Install-LucidTestAgent.ps1` in an ordinary, non-elevated Windows PowerShell 5.1 session. The installer downloads the agent from an immutable Git commit URL, puts it under the current user's LocalAppData, registers the HKCU Run entry, and starts the monitor once.

Uninstall with `Uninstall-LucidTestAgent.ps1`. The uninstall script removes only this user's Run entry and agent files.

## Not yet enabled

Unattended visual A/B tests and GitHub report uploads are **not enabled in v0.1**. Before enabling them, a separate, fixed local runner must:
- accept only explicitly allowlisted stage IDs and commit SHAs;
- materialize A/B copies only inside `D:\Godot\test\`;
- use fixed, reviewed Godot launch arguments and a deterministic camera/scene fixture;
- capture paired screenshots and metrics without reading arbitrary task-provided paths;
- upload only report artifacts to the approved report path;
- refuse any task that mentions or attempts to touch EOS, P2P, networking, rules, physics, hit parameters, updater files, formal installations, or `main`.

The queue must never contain executable commands or arbitrary PowerShell snippets.

# Lucid Snooker Local Test Agent — Security Review

Version: 0.1 (monitor-only)  
Tool branch: `automation/local-test-agent`  
Game branch permitted for future test runners: `visual/broadcast-ultra`

## Repository review

- `.github/workflows/ai-playtest.yml` runs a headless AI match test on GitHub-hosted Windows runners. It is not a local visual A/B screenshot runner.
- `.github/workflows/release.yml`, `.github/scripts/publish_release.ps1`, and `update_service.gd` belong to the game release/update path. The local agent does not call or modify them.
- Stage 26 now has `visual_audit/STAGE26_REPORT.md` and `visual_audit/stage26_pixel_audit.json`. Its result does not recommend adopting roughness 0.24. The visual branch was returned to the accepted 0.20 setting in a separate review commit; `main` was not changed.
- No dedicated, tracked deterministic Stage 26 camera/scene/screenshot capture runner was found in the inspected scripts. Therefore automatic game execution is not safe to enable yet.

## v0.1 behavior

The agent polls one fixed raw GitHub file every five minutes:

`automation/queue/current.json` on `automation/local-test-agent`.

It decodes only that small JSON manifest and records a newly observed, schema-valid task under:

`%LOCALAPPDATA%\LucidSnookerTestAgent\inbox\`

Logs are written to:

`%LOCALAPPDATA%\LucidSnookerTestAgent\agent.log`

The agent is deliberately **monitor-only**. It detects and records a task, then logs `TASK_NOT_EXECUTED`. It does not clone/check out source, execute commands from GitHub, download task scripts, launch Godot, manipulate windows, capture screenshots, edit game files, or upload reports.

## Security properties

1. User-level only. No administrator elevation, Windows service, machine-wide registry changes, or elevated scheduled task.
2. Startup registration is limited to the current user's `HKCU\Software\Microsoft\Windows\CurrentVersion\Run` key. This starts after that Windows user signs in (not before login).
3. Repository, branch, API path, and polling interval are constants in the local agent. Queue data cannot override network destinations.
4. No `Invoke-Expression`, dynamic scriptblock execution, arbitrary shell command fields, remote PowerShell execution, or remote executable download.
5. Only one small JSON manifest is read over HTTPS from the fixed raw.githubusercontent.com URL. The agent avoids the unauthenticated GitHub REST API rate limit. Schema, allowed source repository/branch, commit SHA formats, task type, stage range, and instruction path format are checked.
6. No GitHub token, EOS key, or other credential is stored by v0.1. The queue is public read-only.
7. The agent never accesses the formal game directory, never invokes the updater, never publishes a release, and never changes `main`.
8. It is single-instance, rotates its local log near 2 MB, and checks a local stop marker at least every ten seconds.

## Installer properties

- The installer refuses to run when the current PowerShell process is elevated.
- It downloads the monitor agent from a pinned immutable Git commit through a pinned raw.githubusercontent.com URL.
- It verifies the exact Git blob SHA before writing the local script.
- It installs only under `%LOCALAPPDATA%\LucidSnookerTestAgent`.
- It adds or updates only its dedicated value in the current user's Run registry key; it refuses to overwrite a conflicting value.
- It does not change the system/user PowerShell execution policy. The README's Bypass applies to the single installer process only.
- The uninstaller removes only the matching Run value and the agent's own LocalAppData directory.

## Not enabled

Unattended visual A/B tests and GitHub report uploads are **not enabled in v0.1**. A separate fixed local runner must be implemented and reviewed before enabling execution. It must:
- accept only explicit allowlisted stage IDs and commit SHAs;
- create A/B copies only under `D:\Godot\test\`;
- launch a reviewed local Godot executable with fixed, non-user-overridable arguments;
- use deterministic camera, scene, resolution, and sample positions;
- capture paired screenshots and metrics without taking arbitrary paths from queue data;
- upload only report artifacts to an allowlisted report path, using a credential obtained from a secure local credential store (never a plaintext token in the repository or queue);
- refuse any task that attempts to touch EOS, P2P, networking, rules, physics, hit parameters, updater files, formal installations, or `main`.

The queue must never contain executable commands, PowerShell snippets, or arbitrary file paths.

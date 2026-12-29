# Lucid Snooker Test Agent v0.1

This is an initial, safety-first Windows task monitor. It is not a game updater and does not control Doubao.

## Package files

- \`Install-LucidTestAgent.ps1\`: installs for the current Windows user.
- \`Lucid-TestAgent.ps1\`: polls the fixed GitHub queue every five minutes.
- \`Uninstall-LucidTestAgent.ps1\`: removes this user's startup entry and local agent files.
- \`SECURITY_AND_SETUP.md\`: security scope and staged activation plan.
- \`automation/queue/current.json\`: current task queue (currently idle).

## Install once

1. Download \`Install-LucidTestAgent.ps1\` from this branch's \`automation/local-agent/\` folder.
2. Open **Windows PowerShell** as the normal user, not as Administrator.
3. Run the downloaded installer. It retrieves the agent from an immutable Git commit and verifies its Git blob SHA before writing it.
4. It installs to \`%LOCALAPPDATA%\\LucidSnookerTestAgent\`, creates one \`HKCU\` logon-startup value, and starts the monitor.

Example (adjust the path if Windows saved the file elsewhere):

\`\`\`powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$HOME\\Downloads\\Install-LucidTestAgent.ps1"
\`\`\`

The Bypass option applies only to this one installer process. The installer does not change the machine or user execution-policy setting. The installed agent starts using RemoteSigned after the downloaded file is unblocked.

## Check status

Open:

\`\`\`text
%LOCALAPPDATA%\\LucidSnookerTestAgent\\agent.log
\`\`\`

The idle queue produces no task execution. When a valid task appears, the agent saves its JSON manifest in the local \`inbox\`, records the task ID, and writes \`TASK_NOT_EXECUTED\` to the log.

## Uninstall

Download \`Uninstall-LucidTestAgent.ps1\` from the same folder and run it in normal Windows PowerShell:

\`\`\`powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$HOME\\Downloads\\Uninstall-LucidTestAgent.ps1"
\`\`\`

It removes only the agent's own current-user startup value and its LocalAppData folder.

## Important limitation

v0.1 is **monitor-only**. It does not launch Godot, manipulate game windows, create A/B copies, capture screenshots, change game source, or upload reports. Stage 26 visual capture needs a deterministic, reviewed local runner before unattended execution can be enabled.


## v0.2 report-inventory prototype

The automation branch now contains a first local evidence-inventory prototype:

- New-LucidVisualReport.ps1
- RUN_MANIFEST_SCHEMA.md

The helper is designed to read only one run folder directly beneath D:\Godot\test\LucidSnookerTestAgent\runs\. It checks the fixed repository/branch and commit fields, A/B PNG readability, screenshot filename pairing, image dimensions, file size limits, SHA-256 hashes, and reparse-point boundaries. It writes a Markdown and JSON inventory inside that same run folder.

This is not the full v0.2 runner. It does not create A/B copies, launch Godot, capture screenshots, measure pixel regions or FPS, upload files, or alter the installed v0.1 monitor. It has not yet passed runtime acceptance on the user's PC. Do not run or install this prototype manually yet.


## v0.2 visual harness and pixel audit prototypes

The automation branch now contains these gated prototypes:

- `VISUAL_SOURCE_ALLOWLIST.json`: 56 exact source/resource paths pinned to an immutable visual commit, each with a Git blob SHA-1.
- `Stage-LucidVisualAB.ps1`: verifies that A/B commits are ancestors of the visual branch, rejects changes outside the fixed visual allowlist, downloads only allowlisted files, verifies each Git blob SHA-1, copies the isolated harness template, and applies the same deterministic test-copy patch to A and B.
- `harness-template/`: independent Godot project with no production autoloads, a fixed 1920×1080 viewport, fixed camera, fixed 22-ball snooker layout, 120 frame-time samples, ball screen-space ROI metadata, and lossless PNG capture. Automated captures are written directly to the exact agent-owned A/B `captures/` folder via a validated command-line output argument; manual preview defaults to `user://`.
- `Set-LucidHarnessDeterminism.ps1`: test-copy-only animation pinning for the audience shader and arena poster transition.
- `New-LucidVisualPixelAudit.ps1` and `LucidPixelAudit.cs`: A/B image comparison, global clipping/brightness/saturation metrics, and per-ball ROI clipping measurements.
- `Invoke-LucidVisualAB.ps1`: gated local runner prototype. Requires explicit non-gaming-session confirmation, checks known game install paths and fullscreen foreground windows, uses only the fixed Godot 4.7.2 executable, runs a headless import check then A/B windowed capture, stops only its own PID if a game appears, and generates the pixel audit/report locally.
- `New-LucidVisualReport.ps1`: now designed to combine paired screenshots, capture performance summaries, and pixel-audit metrics in the Markdown/JSON report.

The Windows static workflow now validates PowerShell parsing, immutable A/B source staging, allowlist closure, harness startup isolation, and disposable pixel-audit/report fixtures. A separate GitHub Actions job also verified the official Godot 4.7.2 archive, imported the staged resources, and parsed the isolated harness and its preloaded GDScript. The latest complete validation is run `52489372648`, with both Windows and Godot jobs successful.

This is still not local runtime acceptance. The runner has not opened a graphical Godot window or captured A/B screenshots on the user's PC; live game-detection, pause/stop behavior, repeated-capture stability, queue integration, preview shortcut, and report publishing remain gated. The installed v0.1 monitor remains unchanged and monitor-only. Do not treat CI success as approval for unattended capture.

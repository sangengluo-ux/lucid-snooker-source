# Lucid Snooker Local Test Agent

This repository contains three side-by-side generations of the Windows helper. The V0.1 monitor and V0.2 preview remain separate; V0.3 is the user-started automated visual A/B runner.

## V0.3 automated visual A/B agent

V0.3 is designed to:

- Poll the fixed `automation/queue/current.json` task manifest every 60 seconds.
- Accept only the fixed repository, visual branch, `visual_ab` task type, safe task ID, commit SHA pair, and Stage instruction path.
- Stage A/B source into fresh folders beneath `D:\Godot\test\LucidSnookerTestAgent\runs\`, using the fixed visual allowlist and immutable Git blob checks.
- Use only the reviewed Godot 4.7.2 executable at `D:\Godot\4.7.2\Godot_v4.7.2-stable_win64.exe`.
- Capture 1920×1080 lossless images, 120 performance samples, 22 ball ROIs, logs, pixel audit, report, and evidence bundle.
- Upload only the reviewed evidence files to `automation/local-agent/reports/<task-id>/` on `automation/local-test-agent`.

### User-controlled safety

- V0.3 does **not** install a Windows logon startup entry, service, scheduled task, or background auto-start. The user must manually open the desktop control panel and click **启动自动测试**.
- Before starting, the panel asks the user to confirm that no other game or unrelated Godot project is running.
- Game detection is enabled by default. If a game or unrelated Godot process appears during capture, the runner stops only the exact Godot process it launched and defers the task. It never closes the other game.
- **暂停当前任务** stops the agent-owned Godot phase and preserves the existing attempt. **恢复任务** starts a fresh attempt folder after an interrupted capture, or retries upload from an already completed report; earlier evidence is not overwritten.
- **安全关闭代理** safely stops the current agent-owned run and the polling process.
- **游戏检测覆盖** is off by default. Turning it on requires a separate warning confirmation and temporarily ignores game/fullscreen detection. Stopping the agent clears this override. Use only when the user intentionally accepts the conflict risk.
- The approved A/B task is not a production release. Diagnostic B must not be merged or installed as the approved preview.

### Prerequisites

- Windows PowerShell 5.1; run as the normal Windows user, not elevated.
- Godot 4.7.2 at the exact path above.
- Existing agent-owned run root: `D:\Godot\test\LucidSnookerTestAgent\runs\`.
- At least 30 GB free on D:.
- Git Credential Manager or GitHub CLI with access to this repository. The agent reads the task queue publicly, but evidence upload needs a GitHub write credential stored by the credential manager or CLI, never in the repository or log.

### Install V0.3 side-by-side

The installer is `Install-LucidTestAgentV03.ps1`. It installs the hash-pinned payload to:

`%LOCALAPPDATA%\LucidSnookerTestAgent\v0.3`

It creates one desktop shortcut named **Lucid Snooker 自动测试代理**. It does not overwrite V0.1 or V0.2, modify startup registry values, or start the agent automatically.

Download the installer from this branch's `automation/local-agent/` directory. In normal Windows PowerShell:

```powershell
$u='https://raw.githubusercontent.com/sangengluo-ux/lucid-snooker-source/automation/local-test-agent/automation/local-agent/Install-LucidTestAgentV03.ps1'
$p=Join-Path $env:TEMP 'Install-LucidTestAgentV03.ps1'
Invoke-WebRequest -UseBasicParsing -Uri $u -OutFile $p
powershell.exe -NoProfile -ExecutionPolicy Bypass -File $p
```

The installer verifies the pinned manifest and all payload Git blob hashes before installation. Do not install until the V0.3 validation workflow is green and the package pins match the branch.

### First run

1. Complete one-time GitHub authorization if needed:
   - Git Credential Manager: `git credential-manager github login`
   - Or GitHub CLI: `gh auth login -h github.com -s repo`
2. Open the desktop shortcut.
3. Confirm the non-gaming-session prompt.
4. Keep the control panel open to observe status and use pause/resume/stop.
5. The agent polls the queue and processes only a valid queued task.

Logs and state are stored under:

`%LOCALAPPDATA%\LucidSnookerTestAgent\v0.3\`

Test evidence is stored only under:

`D:\Godot\test\LucidSnookerTestAgent\runs\`

The agent never reads, writes, or deletes the formal project at `D:\Godot\projects\LUCID`, existing `D:\Godot\test\LUCID*` copies, the game updater, EOS, networking, rules, physics, or shot parameters.

## V0.2 preview

V0.2.2 has a locally accepted A-only preview repair. That acceptance covers opening the approved baseline visual preview only; it is not evidence that automated A/B capture and upload passed on the user's PC. V0.2 remains unchanged by V0.3.

## V0.1 monitor

V0.1 is the original monitor-only agent. It polls the fixed queue and records task notifications; it does not launch Godot or capture evidence. V0.3 is installed beside it and does not modify its startup entry or files.

## Acceptance boundary

GitHub static checks and the isolated Godot CI harness are necessary but do not prove the user's PC has completed a full A/B run. V0.3 is considered locally accepted only after a real Windows run demonstrates game detection, A/B staging, paired captures, metrics/logs, evidence bundling, GitHub upload, and pause/resume/stop behavior.

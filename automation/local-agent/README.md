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

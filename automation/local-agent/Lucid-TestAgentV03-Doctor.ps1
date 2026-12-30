#Requires -Version 5.1
# Lucid Snooker 自动测试代理 V0.3.1 — 环境自检 Doctor
# 只读检查：不改任何状态、不启动代理、不删除任何目录。
[CmdletBinding()]
param()

$ErrorActionPreference = 'Continue'
$InstallRoot = [IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'LucidSnookerTestAgent'))
$V03Root = Join-Path $InstallRoot 'v0.3'
$StatePath = Join-Path $V03Root 'state.json'
$LogPath = Join-Path $V03Root 'agent.log'
$PidPath = Join-Path $V03Root 'agent.pid'
$RunsRoot = [IO.Path]::GetFullPath('D:\Godot\test\LucidSnookerTestAgent\runs')
$Repository = 'sangengluo-ux/lucid-snooker-source'
$ToolBranch = 'automation/local-test-agent'
$QueueUrl = "https://raw.githubusercontent.com/$Repository/$ToolBranch/automation/queue/current.json"
$Godot = 'D:\Godot\4.7.2\Godot_v4.7.2-stable_win64.exe'
$GitExe = 'D:\Godot\tools\git\cmd\git.exe'
$GhExe = 'D:\Godot\tools\gh\bin\gh.exe'

$failures = 0
$warnings = 0

function Report([string]$Level, [string]$Code, [string]$Message) {
    Write-Output ("{0,-7} {1,-26} {2}" -f $Level, $Code, $Message)
}
function Fail([string]$Code, [string]$Message) { $script:failures++; Report 'FAIL' $Code $Message }
function Warn([string]$Code, [string]$Message) { $script:warnings++; Report 'WARN' $Code $Message }
function Ok([string]$Code, [string]$Message) { Report 'OK' $Code $Message }

Write-Output '=== Lucid Snooker V0.3.2 Doctor ==='
Write-Output ("time_utc={0}" -f [DateTime]::UtcNow.ToString('o'))

# 1 install integrity
if (-not (Test-Path -LiteralPath $V03Root -PathType Container)) {
    Fail 'INSTALL' "install folder missing: $V03Root"
} else {
    $required = @('Lucid-TestAgentV03.ps1','Lucid-TestAgentV03-Control.ps1','Stage-LucidVisualAB.ps1','Invoke-LucidVisualAB.ps1','New-LucidEvidenceBundle.ps1','Upload-LucidVisualEvidence.ps1','New-LucidVisualReport.ps1','New-LucidVisualPixelAudit.ps1','Set-LucidHarnessDeterminism.ps1','LucidPixelAudit.cs','VISUAL_SOURCE_ALLOWLIST.json','Lucid-TestAgentV03-Doctor.ps1')
    foreach ($name in $required) {
        if (-not (Test-Path -LiteralPath (Join-Path $V03Root $name) -PathType Leaf)) { Fail 'MODULE_MISSING' $name }
    }
    $manifestPath = Join-Path $V03Root 'v03-install-manifest.json'
    if (Test-Path -LiteralPath $manifestPath -PathType Leaf) {
        try {
            $manifest = Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
            $drift = @()
            if (Test-Path -LiteralPath $GitExe -PathType Leaf) {
                foreach ($entry in $manifest.files) {
                    $rel = ([string]$entry.relative_path) -replace '/', '\'
                    $full = Join-Path $V03Root $rel
                    if (-not (Test-Path -LiteralPath $full -PathType Leaf)) { $drift += ($rel + ' (missing)'); continue }
                    $actual = (& $GitExe hash-object -- $full)
                    if ($actual -ne [string]$entry.git_blob_sha) { $drift += $rel }
                }
            }
            if ($manifest.files.Count -lt $required.Count) { Warn 'MANIFEST_COVERAGE' 'manifest lists fewer files than the required module set' }
            if ($drift.Count -eq 0) { Ok 'MANIFEST' ("version=" + [string]$manifest.version + " all blobs match") }
            else { Fail 'MANIFEST_DRIFT' ($drift -join ', ') }
        } catch { Fail 'MANIFEST_READ' $_.Exception.Message }
    } else { Fail 'MANIFEST_MISSING' 'v03-install-manifest.json' }
}

# 2 processes
$agentPid = 0
if (Test-Path -LiteralPath $PidPath -PathType Leaf) {
    try { $agentPid = [int](Get-Content -LiteralPath $PidPath -Raw) } catch { $agentPid = 0 }
    if ($agentPid -gt 0) {
        try {
            $proc = Get-CimInstance -ClassName Win32_Process -Filter ("ProcessId = {0}" -f $agentPid) -ErrorAction Stop
            if ($null -ne $proc -and ([string]$proc.CommandLine).IndexOf('Lucid-TestAgentV03.ps1', [StringComparison]::OrdinalIgnoreCase) -ge 0) {
                Ok 'AGENT' ("running pid=" + $agentPid)
            } else { Warn 'STALE_PID' ("agent.pid points to a non-agent process: " + $agentPid) }
        } catch { Warn 'STALE_PID' ("agent.pid exists but process " + $agentPid + ' is gone') }
    } else { Warn 'STALE_PID' 'agent.pid is unreadable' }
} else { Ok 'AGENT' 'not running (no agent.pid)' }

$godotCount = @(Get-Process -Name 'Godot*' -ErrorAction SilentlyContinue).Count
if ($godotCount -gt 0) { Warn 'GAME_RUNNING' ("godot processes=" + $godotCount + ' -> capture would be deferred') } else { Ok 'GAME' 'no Godot process' }

# 3 state
$status = ''
$taskId = ''
$attempt = 0
$runDir = ''
if (Test-Path -LiteralPath $StatePath -PathType Leaf) {
    try {
        $state = Get-Content -LiteralPath $StatePath -Raw -Encoding UTF8 | ConvertFrom-Json
        $status = [string]$state.status
        $taskId = [string]$state.current_task_id
        $runDir = [string]$state.run_directory
        if ($state.PSObject.Properties.Name -contains 'run_attempt') { $attempt = [int]$state.run_attempt }
        Ok 'STATE' ("status=" + $status + ' task=' + $taskId + ' attempt=' + $attempt)
        if ($runDir -and -not (Test-Path -LiteralPath $runDir -PathType Container)) { Warn 'STATE_RUN_DIR' 'run_directory does not exist on disk' }
    } catch { Fail 'STATE_READ' $_.Exception.Message }
} else { Warn 'STATE_MISSING' 'state.json not present (never started)' }

# 4 queue vs local state
try {
    $queueText = Invoke-WebRequest -UseBasicParsing -Uri ($QueueUrl + '?doctor=' + [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()) -TimeoutSec 30
    $queue = $queueText.Content | ConvertFrom-Json
    Ok 'QUEUE' ("status=" + [string]$queue.status + ' task=' + [string]$queue.task_id + ' stage=' + [string]$queue.stage)
    if ([string]$queue.task_id -ne $taskId -and -not [string]::IsNullOrWhiteSpace($taskId)) {
        Warn 'QUEUE_NEW_TASK' ("local state holds " + $taskId + ' but queue holds ' + [string]$queue.task_id)
    }
    if ($status -eq 'CAPTURE_FAILED_PRESERVED' -and [string]$queue.status -eq 'queued' -and [string]$queue.task_id -eq $taskId) {
        Fail 'DEADLOCK' 'queue is queued but local state is preserved (would not retry)'
    }
} catch { Fail 'QUEUE_READ' $_.Exception.Message }

# 5 github auth and quota
$tokenOk = $false
if (Test-Path -LiteralPath $GhExe -PathType Leaf) {
    $authText = (& $GhExe auth status 2>&1) -join ' '
    if ($authText -match 'Logged in to github.com') { $tokenOk = $true; Ok 'GITHUB_AUTH' 'gh authenticated' } else { Warn 'GITHUB_AUTH' 'gh not authenticated' }
    try {
        $rl = & $GhExe api rate_limit 2>$null | ConvertFrom-Json
        Ok 'GITHUB_QUOTA' ("core remaining=" + [string]$rl.resources.core.remaining + '/' + [string]$rl.resources.core.limit)
    } catch { Warn 'GITHUB_QUOTA' 'rate_limit probe failed' }
} else { Warn 'GH_MISSING' $GhExe }
if (-not $tokenOk) { Warn 'TOKEN' 'agent staging would run anonymous and can hit HTTP 403' }

# 6 runs inventory (read only)
if (Test-Path -LiteralPath $RunsRoot -PathType Container) {
    $dirs = @(Get-ChildItem -LiteralPath $RunsRoot -Directory -Force)
    Ok 'RUNS' ("count=" + $dirs.Count)
    foreach ($d in $dirs) {
        $files = @(Get-ChildItem -LiteralPath $d.FullName -Recurse -File -Force -ErrorAction SilentlyContinue).Count
        Write-Output ("        run {0,-62} files={1}" -f $d.Name, $files)
    }
} else { Warn 'RUNS_ROOT' 'runs root missing' }

# 7 recent errors
if (Test-Path -LiteralPath $LogPath -PathType Leaf) {
    $tail = @(Get-Content -LiteralPath $LogPath -Tail 400 -ErrorAction SilentlyContinue)
    $errs = @($tail | Where-Object { $_ -match 'AGENT_ERROR|AGENT_FATAL' })
    $lastErr = ($errs | Select-Object -Last 1)
    if ($errs.Count -eq 0) { Ok 'LOG' 'no recent AGENT_ERROR/AGENT_FATAL in last 400 lines' }
    else { Warn 'LOG_ERRORS' ("recent errors=" + $errs.Count + ' last=' + [string]$lastErr) }
} else { Warn 'LOG_MISSING' 'agent.log not present' }

# 8 single-entry checks
$runValue = ''
try {
    $runProps = Get-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -ErrorAction SilentlyContinue
    if ($null -ne $runProps -and $runProps.PSObject.Properties.Name -contains 'LucidSnookerTestAgent') { $runValue = [string]$runProps.LucidSnookerTestAgent }
} catch { }
if (-not [string]::IsNullOrWhiteSpace($runValue)) { Warn 'AUTOSTART' ('legacy login autostart present: ' + $runValue) } else { Ok 'AUTOSTART' 'no login autostart entry' }

$desktop = Join-Path $env:USERPROFILE 'Desktop'
$lnks = @(Get-ChildItem -LiteralPath $desktop -Filter '*.lnk' -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -match 'Lucid' })
Ok 'DESKTOP' ("lucid shortcuts=" + $lnks.Count + ' -> ' + (($lnks | ForEach-Object { $_.Name }) -join ' | '))

$legacyV02 = Join-Path $InstallRoot 'v0.2'
if (Test-Path -LiteralPath $legacyV02 -PathType Container) { Warn 'LEGACY_V02' 'v0.2 folder still present (kept for rollback, must stay inactive)' }

# 9 user test dirs untouched (informational)
$testRoot = 'D:\Godot\test'
$userDirs = @(Get-ChildItem -LiteralPath $testRoot -Directory -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -like 'LUCID*' })
Ok 'USER_DIRS' ("LUCID* test folders=" + $userDirs.Count + ' (doctor never deletes these)')

Write-Output ''
if ($failures -gt 0) {
    Write-Output ("DOCTOR_SUMMARY FAIL failures=" + $failures + ' warnings=' + $warnings)
    exit 1
}
Write-Output ("DOCTOR_SUMMARY PASS failures=0 warnings=" + $warnings)
exit 0

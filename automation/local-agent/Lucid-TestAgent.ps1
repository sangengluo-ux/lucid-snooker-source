# Lucid Snooker Test Agent — v0.1 (monitor-only)
# This agent reads one fixed public GitHub queue. It NEVER executes remote commands,
# downloads scripts, edits game source, or touches the formal installation.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$Repo = 'sangengluo-ux/lucid-snooker-source'
$Branch = 'automation/local-test-agent'
$QueuePath = 'automation/queue/current.json'
$QueueUrl = 'https://api.github.com/repos/' + $Repo + '/contents/' + $QueuePath + '?ref=automation%2Flocal-test-agent'
$InstallRoot = Join-Path $env:LOCALAPPDATA 'LucidSnookerTestAgent'
$InboxRoot = Join-Path $InstallRoot 'inbox'
$LogPath = Join-Path $InstallRoot 'agent.log'
$StatePath = Join-Path $InstallRoot 'state.json'
$StopFile = Join-Path $InstallRoot 'stop.request'
$PollSeconds = 300
$Mutex = New-Object System.Threading.Mutex($false, 'Local\LucidSnookerTestAgent_v01')

function Write-AgentLog([string]$Message) {
    try {
        if (Test-Path -LiteralPath $LogPath -PathType Leaf) {
            if ((Get-Item -LiteralPath $LogPath).Length -gt 2MB) {
                Move-Item -LiteralPath $LogPath -Destination ($LogPath + '.1') -Force
            }
        }
        $line = '{0} {1}' -f ([DateTime]::UtcNow.ToString('o')), $Message
        Add-Content -LiteralPath $LogPath -Value $line -Encoding UTF8
    } catch { }
}

function Read-AgentState {
    if (Test-Path -LiteralPath $StatePath -PathType Leaf) {
        try { return (Get-Content -LiteralPath $StatePath -Raw -Encoding UTF8 | ConvertFrom-Json) } catch { }
    }
    return [pscustomobject]@{ last_task_id = '' }
}

function Save-AgentState([string]$TaskId) {
    $state = [pscustomobject]@{ last_task_id = $TaskId; updated_utc = [DateTime]::UtcNow.ToString('o') }
    $state | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $StatePath -Encoding UTF8
}

function Get-QueueManifest {
    $cacheBust = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    $url = '{0}?v={1}' -f $QueueUrl, $cacheBust
    $response = Invoke-RestMethod -Uri $url -Method Get -Headers @{
        Accept = 'application/vnd.github+json'
        'Cache-Control' = 'no-cache'
        'User-Agent' = 'LucidSnookerTestAgent/0.1'
    } -TimeoutSec 20
    if ([string]$response.path -ne $QueuePath -or [string]$response.type -ne 'file' -or [string]$response.encoding -ne 'base64') {
        throw 'GitHub queue response did not match the expected file format.'
    }
    $bytes = [Convert]::FromBase64String(([string]$response.content -replace '\s', ''))
    $json = [Text.Encoding]::UTF8.GetString($bytes)
    return ($json | ConvertFrom-Json)
}

function Test-QueueManifest($Task) {
    if ($null -eq $Task) { return $false }
    if ([int]$Task.schema_version -ne 1) { return $false }
    if ([string]$Task.status -ne 'queued') { return $false }
    if ([string]$Task.task_type -ne 'visual_ab') { return $false }
    if ([int]$Task.stage -lt 1 -or [int]$Task.stage -gt 99) { return $false }
    if ([string]$Task.source_repository -ne $Repo) { return $false }
    if ([string]$Task.source_branch -ne 'visual/broadcast-ultra') { return $false }
    if ([string]$Task.task_id -notmatch '^[a-z0-9][a-z0-9._-]{2,79}$') { return $false }
    if ([string]$Task.a_commit -notmatch '^[0-9a-f]{40}$') { return $false }
    if ([string]$Task.b_commit -notmatch '^[0-9a-f]{40}$') { return $false }
    if ([string]$Task.instructions_path -notmatch '^visual_audit/STAGE[0-9]{1,2}_INSTRUCTIONS\.md$') { return $false }
    return $true
}

try {
    if (-not $Mutex.WaitOne(0)) { exit 0 }
    New-Item -ItemType Directory -Force -Path $InstallRoot, $InboxRoot | Out-Null
    Write-AgentLog 'AGENT_START mode=MONITOR_ONLY poll_seconds=300'
    while ($true) {
        if (Test-Path -LiteralPath $StopFile -PathType Leaf) {
            Remove-Item -LiteralPath $StopFile -Force -ErrorAction SilentlyContinue
            Write-AgentLog 'AGENT_STOP requested_by_user'
            break
        }
        try {
            $task = Get-QueueManifest
            if ([string]$task.status -eq 'queued') {
                if (-not (Test-QueueManifest $task)) {
                    Write-AgentLog 'TASK_REJECTED reason=manifest_validation_failed'
                } else {
                    $state = Read-AgentState
                    if ([string]$state.last_task_id -ne [string]$task.task_id) {
                        $safeTaskId = [string]$task.task_id
                        $inboxFile = Join-Path $InboxRoot ($safeTaskId + '.json')
                        $task | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $inboxFile -Encoding UTF8
                        Save-AgentState $safeTaskId
                        Write-AgentLog ("TASK_DETECTED task_id={0} stage={1} mode=MONITOR_ONLY" -f $safeTaskId, [int]$task.stage)
                        Write-AgentLog 'TASK_NOT_EXECUTED reason=visual_capture_runner_not_yet_installed'
                    }
                }
            }
        } catch {
            Write-AgentLog ("POLL_ERROR type={0} message={1}" -f $_.Exception.GetType().Name, ($_.Exception.Message -replace '[\r\n]+',' '))
        }
        # Check for the local stop marker every ten seconds, including between polls.
        $slept = 0
        while ($slept -lt $PollSeconds) {
            if (Test-Path -LiteralPath $StopFile -PathType Leaf) {
                Remove-Item -LiteralPath $StopFile -Force -ErrorAction SilentlyContinue
                Write-AgentLog 'AGENT_STOP requested_by_user'
                break
            }
            Start-Sleep -Seconds 10
            $slept += 10
        }
        if (-not (Test-Path -LiteralPath $StopFile -PathType Leaf) -and $slept -ge $PollSeconds) {
            continue
        }
        if (Test-Path -LiteralPath $StopFile -PathType Leaf) {
            Remove-Item -LiteralPath $StopFile -Force -ErrorAction SilentlyContinue
            break
        }
    }
} finally {
    try { $Mutex.ReleaseMutex() } catch { }
    $Mutex.Dispose()
}

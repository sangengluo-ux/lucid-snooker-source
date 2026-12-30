#Requires -Version 5.1
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$Repository = 'sangengluo-ux/lucid-snooker-source'
$ToolBranch = 'automation/local-test-agent'
$QueuePath = 'automation/queue/current.json'
$QueueUrl = "https://raw.githubusercontent.com/$Repository/$ToolBranch/$QueuePath"
$Root = [IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'LucidSnookerTestAgent'))
$V03Root = Join-Path $Root 'v0.3'
$LogPath = Join-Path $V03Root 'agent.log'
$StatePath = Join-Path $V03Root 'state.json'
$StopPath = Join-Path $V03Root 'stop.request'
$PausePath = Join-Path $Root 'pause.request'
$OverridePath = Join-Path $V03Root 'allow-game-override.request'
$PidPath = Join-Path $V03Root 'agent.pid'
$RunsRoot = [IO.Path]::GetFullPath('D:\Godot\test\LucidSnookerTestAgent\runs')
$RunnerRoot = $PSScriptRoot
$StageScript = Join-Path $RunnerRoot 'Stage-LucidVisualAB.ps1'
$CaptureScript = Join-Path $RunnerRoot 'Invoke-LucidVisualAB.ps1'
$BundleScript = Join-Path $RunnerRoot 'New-LucidEvidenceBundle.ps1'
$UploadScript = Join-Path $RunnerRoot 'Upload-LucidVisualEvidence.ps1'
$PollSeconds = 60
$Mutex = New-Object System.Threading.Mutex($false, 'Local\LucidSnookerTestAgent_v03')

function Write-AgentLog([string]$Message) {
    try {
        if (Test-Path -LiteralPath $LogPath -PathType Leaf) {
            if ((Get-Item -LiteralPath $LogPath).Length -gt 4194304) {
                $old = $LogPath + '.1'
                if (Test-Path -LiteralPath $old) { Remove-Item -LiteralPath $old -Force }
                Move-Item -LiteralPath $LogPath -Destination $old
            }
        }
        Add-Content -LiteralPath $LogPath -Value ('{0} {1}' -f [DateTime]::UtcNow.ToString('o'), $Message) -Encoding UTF8
    } catch { }
}

function Save-AgentState($State) {
    $State.updated_utc = [DateTime]::UtcNow.ToString('o')
    $tmp = $StatePath + '.tmp'
    $State | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $tmp -Encoding UTF8
    if (Test-Path -LiteralPath $StatePath) {
        # File.Replace requires a valid backup path. Keep the backup beside
        # state.json so the replacement stays on the same volume.
        $backup = $StatePath + '.' + [Guid]::NewGuid().ToString('N') + '.bak'
        [IO.File]::Replace($tmp, $StatePath, $backup, $true)
        if (Test-Path -LiteralPath $backup -PathType Leaf) {
            try { Remove-Item -LiteralPath $backup -Force -ErrorAction Stop } catch { }
        }
    } else {
        Move-Item -LiteralPath $tmp -Destination $StatePath
    }
}

function Read-AgentState {
    if (Test-Path -LiteralPath $StatePath -PathType Leaf) {
        try { return (Get-Content -LiteralPath $StatePath -Raw -Encoding UTF8 | ConvertFrom-Json) } catch {
            throw 'Agent state file is unreadable; refusing to risk duplicate test execution.'
        }
    }
    return [pscustomobject]@{
        schema = 'lucid-local-agent-state-v1'
        current_task_id = ''
        status = 'IDLE'
        run_directory = ''
        last_uploaded_commit = ''
        updated_utc = [DateTime]::UtcNow.ToString('o')
    }
}

function Get-GitHubToken {
    $git = Get-Command git.exe -ErrorAction SilentlyContinue
    if ($null -eq $git) { $git = Get-Command git -ErrorAction SilentlyContinue }
    if ($null -ne $git) {
        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName = $git.Source
        $psi.Arguments = 'credential fill'
        $psi.UseShellExecute = $false
        $psi.CreateNoWindow = $true
        $psi.RedirectStandardInput = $true
        $psi.RedirectStandardOutput = $true
        $psi.RedirectStandardError = $true
        $p = New-Object System.Diagnostics.Process
        $p.StartInfo = $psi
        try {
            if ($p.Start()) {
                $outTask = $p.StandardOutput.ReadToEndAsync()
                $errTask = $p.StandardError.ReadToEndAsync()
                $p.StandardInput.WriteLine('protocol=https')
                $p.StandardInput.WriteLine('host=github.com')
                $p.StandardInput.WriteLine('path=sangengluo-ux/lucid-snooker-source')
                $p.StandardInput.WriteLine('')
                $p.StandardInput.Close()
                if ($p.WaitForExit(30000)) {
                    $line = @($outTask.Result -split '\r?\n' | Where-Object { $_ -like 'password=*' } | Select-Object -First 1)
                    if ($line.Count -gt 0) {
                        $value = $line[0].Substring(9).Trim()
                        if (-not [string]::IsNullOrWhiteSpace($value)) { return $value }
                    }
                } else {
                    try { $p.Kill() } catch { }
                }
            }
        } finally { $p.Dispose() }
    }

    $gh = Get-Command gh.exe -ErrorAction SilentlyContinue
    if ($null -eq $gh) { $gh = Get-Command gh -ErrorAction SilentlyContinue }
    if ($null -ne $gh) {
        $psi2 = New-Object System.Diagnostics.ProcessStartInfo
        $psi2.FileName = $gh.Source
        $psi2.Arguments = 'auth token --hostname github.com'
        $psi2.UseShellExecute = $false
        $psi2.CreateNoWindow = $true
        $psi2.RedirectStandardOutput = $true
        $psi2.RedirectStandardError = $true
        $p2 = New-Object System.Diagnostics.Process
        $p2.StartInfo = $psi2
        try {
            if ($p2.Start()) {
                $outTask2 = $p2.StandardOutput.ReadToEndAsync()
                $errTask2 = $p2.StandardError.ReadToEndAsync()
                if ($p2.WaitForExit(15000) -and $p2.ExitCode -eq 0) {
                    $candidate = $outTask2.Result.Trim()
                    if (-not [string]::IsNullOrWhiteSpace($candidate)) { return $candidate }
                } else {
                    try { $p2.Kill() } catch { }
                }
            }
        } finally { $p2.Dispose() }
    }
    return $null
}

function Test-GitHubReadAccess([string]$Token) {
    $headers = @{
        Authorization = 'Bearer ' + $Token
        Accept = 'application/vnd.github+json'
        'X-GitHub-Api-Version' = '2022-11-28'
        'User-Agent' = 'LucidSnookerTestAgent/0.3'
    }
    $repo = Invoke-RestMethod -Method Get -Uri "https://api.github.com/repos/$Repository" -Headers $headers -TimeoutSec 30
    return ([string]$repo.full_name -ceq $Repository)
}

function Get-QueueManifest {
    $url = $QueueUrl + '?v=' + [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    $response = Invoke-WebRequest -UseBasicParsing -Uri $url -Method Get -Headers @{
        'Cache-Control' = 'no-cache'
        'User-Agent' = 'LucidSnookerTestAgent/0.3'
    } -TimeoutSec 30
    if ([int]$response.StatusCode -ne 200) { throw "GitHub queue returned HTTP $([int]$response.StatusCode)." }
    $content = [string]$response.Content
    if ($content.Length -gt 32768) { throw 'Queue manifest exceeds the 32 KB safety limit.' }
    return ($content | ConvertFrom-Json)
}

function Test-QueueManifest($Task) {
    if ($null -eq $Task) { return $false }
    if ([int]$Task.schema_version -ne 1 -or [string]$Task.status -ne 'queued') { return $false }
    if ([string]$Task.task_type -ne 'visual_ab') { return $false }
    if ([int]$Task.stage -lt 1 -or [int]$Task.stage -gt 99) { return $false }
    if ([string]$Task.source_repository -cne $Repository) { return $false }
    if ([string]$Task.source_branch -cne 'visual/broadcast-ultra') { return $false }
    if ([string]$Task.task_id -notmatch '^[a-z0-9][a-z0-9._-]{2,79}$') { return $false }
    if ([string]$Task.a_commit -notmatch '^[0-9a-f]{40}$') { return $false }
    if ([string]$Task.b_commit -notmatch '^[0-9a-f]{40}$') { return $false }
    if ([string]$Task.a_commit -ceq [string]$Task.b_commit) { return $false }
    if ([string]$Task.instructions_path -notmatch '^visual_audit/STAGE[0-9]{1,2}_INSTRUCTIONS\.md$') { return $false }
    return $true
}

function Test-GameRunning {
    if (Test-Path -LiteralPath $OverridePath) {
        $overrideItem = Get-Item -LiteralPath $OverridePath -Force
        if ($overrideItem.PSIsContainer -or (($overrideItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0)) {
            throw 'Game-detection override marker is not a regular file.'
        }
        return $false
    }
    $knownGames = @(
        'cs2','csgo','valorant','valorant-win64-shipping','r5apex','apex',
        'fortniteclient-win64-shipping','overwatch','overwatch2','tslgame',
        'pubg','gta5','gta5_enhanced','cyberpunk2077','eldenring','bg3',
        'starfield','destiny2','dota2','leagueclient','genshinimpact','yuanshen',
        'honkaistarrail','zenlesszonezero','minecraft.windows','robloxplayerbeta',
        'rocketleague','warframe','warthunder','escapefromtarkov',
        'monsterhunterwilds','blackmythwukong','deltaforceclient','efootball',
        'fc24','fc25','forzahorizon5','f1_24','palworld','valheim','rust','dayz',
        'arma3','armareforger','readyornot','rainbowsix','r6','battlefield','cod',
        'modernwarfare','fallguys_client','helldivers2','hogwartslegacy'
    )
    $gameMarkers = @('\steamapps\common\','\epic games\','\xboxgames\','\gog games\','\ubisoft game launcher\games\','\ea games\')
    foreach ($process in [Diagnostics.Process]::GetProcesses()) {
        try {
            if ($process.HasExited) { continue }
            $name = $process.ProcessName.ToLowerInvariant()
            if ($name -like 'godot*') { return $true }
            if ($knownGames -contains $name) { return $true }
            if ($process.MainWindowHandle -ne [IntPtr]::Zero) {
                try {
                    $exe = $process.MainModule.FileName
                    if (-not [string]::IsNullOrWhiteSpace($exe)) {
                        $normalized = $exe.ToLowerInvariant()
                        foreach ($marker in $gameMarkers) {
                            if ($normalized.Contains($marker)) { return $true }
                        }
                    }
                } catch { }
            }
        } finally {
            $process.Dispose()
        }
    }
    return $false
}

function Show-AgentError([string]$Message) {
    try {
        Add-Type -AssemblyName System.Windows.Forms
        [System.Windows.Forms.MessageBox]::Show($Message, 'Lucid Snooker 自动测试代理', [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Warning) | Out-Null
    } catch { }
}

function Complete-PendingUpload($State) {
    $pendingRun = [string]$State.run_directory
    if ([string]::IsNullOrWhiteSpace($pendingRun) -or
        -not (Test-Path -LiteralPath (Join-Path $pendingRun 'report\REPORT.md') -PathType Leaf)) {
        throw 'Pending-upload state does not point to a complete local report.'
    }

    if (-not (Test-Path -LiteralPath (Join-Path $pendingRun 'report\evidence-bundle.zip') -PathType Leaf)) {
        Write-AgentLog 'REBUILDING_MISSING_EVIDENCE_BUNDLE'
        & $BundleScript -RunDirectory $pendingRun 2>&1 |
            Tee-Object -FilePath (Join-Path $pendingRun 'agent-bundle.log') -Append
        if (-not $?) { throw 'Evidence bundle rebuild failed; local files remain preserved.' }
    }

    Write-AgentLog ("RETRYING_EVIDENCE_UPLOAD task_id={0}" -f $State.current_task_id)
    & $UploadScript -RunDirectory $pendingRun 2>&1 |
        Tee-Object -FilePath (Join-Path $pendingRun 'agent-upload.log') -Append
    if (-not $?) { throw 'GitHub evidence upload retry failed; local files remain preserved.' }

    $uploadText = Get-Content -LiteralPath (Join-Path $pendingRun 'agent-upload.log') -Raw
    $match = [regex]::Match([string]$uploadText, '(?m)^GITHUB_EVIDENCE_COMMIT=([0-9a-f]{40})')
    if (-not $match.Success) { throw 'Upload log does not contain a verified GitHub commit SHA.' }
    $State.status = 'COMPLETED'
    $State.last_uploaded_commit = $match.Groups[1].Value
    Save-AgentState $State
    Write-AgentLog ("TASK_COMPLETED_AND_UPLOADED task_id={0} commit={1}" -f $State.current_task_id, $State.last_uploaded_commit)
}

function Complete-BackfillState([string]$RunDirectory, [string]$ReportTaskId, [string]$CommitSha) {
    $currentState = Read-AgentState
    $currentRun = [string]$currentState.run_directory
    $stateTaskId = [string]$currentState.current_task_id
    $stateStatus = [string]$currentState.status
    $targetRun = [IO.Path]::GetFullPath($RunDirectory)
    $sameRun = $false

    if (-not [string]::IsNullOrWhiteSpace($currentRun)) {
        try {
            $sameRun = ([IO.Path]::GetFullPath($currentRun) -ieq $targetRun)
        } catch {
            $sameRun = $false
        }
    }

    # Queue state keeps the base task ID; attempt folders and reports append
    # "-attempt-NN". Keep this normalization explicit and log every rejection.
    $reportBaseTaskId = [regex]::Replace([string]$ReportTaskId, '-attempt-[0-9]{2}

function Complete-BackfillEvidence([int]$MaximumCandidates = 5) {
    $completed = 0
    if (-not (Test-Path -LiteralPath $RunsRoot -PathType Container)) {
        return
    }

    $rootItem = Get-Item -LiteralPath $RunsRoot -Force
    if (($rootItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
        throw 'Agent-owned runs root reparse point rejected during evidence backfill.'
    }

    foreach ($candidate in @(Get-ChildItem -LiteralPath $RunsRoot -Directory -Force | Sort-Object LastWriteTime)) {
        if ($completed -ge $MaximumCandidates) {
            break
        }

        try {
            if (($candidate.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
                continue
            }

            $runDirectory = [IO.Path]::GetFullPath($candidate.FullName)
            if ((Split-Path -Parent $runDirectory).TrimEnd('\') -ine $RunsRoot.TrimEnd('\')) {
                continue
            }

            $required = @(
                'manifest.json',
                'ab-stage-manifest.json',
                'A\captures\lucid_visual_capture.png',
                'A\captures\capture-metadata.json',
                'B\captures\lucid_visual_capture.png',
                'B\captures\capture-metadata.json',
                'report\REPORT.md',
                'report\report.json',
                'report\pixel-audit.json'
            )

            $complete = $true
            foreach ($relative in $required) {
                if (-not (Test-Path -LiteralPath (Join-Path $runDirectory $relative) -PathType Leaf)) {
                    $complete = $false
                    break
                }
            }
            if (-not $complete) {
                continue
            }

            $reportData = Get-Content -LiteralPath (Join-Path $runDirectory 'report\report.json') -Raw -Encoding UTF8 | ConvertFrom-Json
            if ([string]$reportData.status -ne 'READY_FOR_VISUAL_REVIEW') {
                continue
            }

            $reportTaskId = [string]$reportData.task.task_id
            if ([string]::IsNullOrWhiteSpace($reportTaskId)) {
                throw "Report task identity is missing for $($candidate.Name)."
            }

            $candidateBaseId = [regex]::Replace([string]$candidate.Name, '-attempt-[0-9]{2}$', '')
            $reportBaseId = [regex]::Replace($reportTaskId, '-attempt-[0-9]{2}$', '')
            if ($candidate.Name -cne $reportTaskId -and $candidateBaseId -cne $reportBaseId) {
                throw "Report task identity does not match run folder $($candidate.Name)."
            }

            $completed++
            Write-AgentLog ("BACKFILL_EVIDENCE_FOUND run={0}" -f $candidate.Name)

            $receiptPath = Join-Path $runDirectory 'report\upload-receipt.json'
            $backfillCommit = ''

            if (Test-Path -LiteralPath $receiptPath -PathType Leaf) {
                $receiptItem = Get-Item -LiteralPath $receiptPath -Force
                if (($receiptItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0 -or
                    $receiptItem.Length -le 0 -or $receiptItem.Length -gt 1048576) {
                    throw "Existing upload receipt for $($candidate.Name) is not a valid regular file."
                }

                $uploadReceipt = Get-Content -LiteralPath $receiptPath -Raw -Encoding UTF8 | ConvertFrom-Json
                $receiptSchema = [string]$uploadReceipt.schema
                $receiptTaskId = [string]$uploadReceipt.task_id
                $receiptRepository = [string]$uploadReceipt.repository
                $receiptBranch = [string]$uploadReceipt.branch
                $backfillCommit = [string]$uploadReceipt.commit_sha
                $reportBlob = [string]$uploadReceipt.verified_report_blob
                $bundleBlob = [string]$uploadReceipt.verified_evidence_bundle_blob

                if ($receiptSchema -cne 'lucid-snooker-upload-receipt-v1' -or
                    $receiptTaskId -cne $reportTaskId -or
                    $receiptRepository -cne $Repository -or
                    $receiptBranch -cne $ToolBranch -or
                    $backfillCommit -notmatch '^[0-9a-f]{40}$' -or
                    $reportBlob -notmatch '^[0-9a-f]{40}$' -or
                    $bundleBlob -notmatch '^[0-9a-f]{40}$') {
                    throw "Existing upload receipt for $($candidate.Name) failed identity or verification checks."
                }

                Write-AgentLog ("BACKFILL_EXISTING_UPLOAD_RECEIPT_VERIFIED run={0} commit={1}" -f $candidate.Name, $backfillCommit)
            } else {
                $bundleZip = Join-Path $runDirectory 'report\evidence-bundle.zip'
                if (-not (Test-Path -LiteralPath $bundleZip -PathType Leaf)) {
                    & $BundleScript -RunDirectory $runDirectory 2>&1 |
                        Tee-Object -FilePath (Join-Path $runDirectory 'agent-bundle.log') -Append
                    if (-not $?) {
                        throw "Backfill evidence bundling failed for $($candidate.Name)."
                    }
                }

                & $UploadScript -RunDirectory $runDirectory 2>&1 |
                    Tee-Object -FilePath (Join-Path $runDirectory 'agent-upload.log') -Append
                if (-not $?) {
                    throw "Backfill evidence upload failed for $($candidate.Name)."
                }

                $uploadLogPath = Join-Path $runDirectory 'agent-upload.log'
                $uploadText = Get-Content -LiteralPath $uploadLogPath -Raw -Encoding UTF8
                $match = [regex]::Match([string]$uploadText, '(?m)^GITHUB_EVIDENCE_COMMIT=([0-9a-f]{40})')
                if (-not $match.Success) {
                    throw "Backfill upload for $($candidate.Name) lacks a verified commit SHA."
                }

                $backfillCommit = $match.Groups[1].Value
                Write-AgentLog ("BACKFILL_EVIDENCE_UPLOADED run={0} commit={1}" -f $candidate.Name, $backfillCommit)
            }

            # Only a validated uploader receipt or a freshly verified upload
            # may promote the matching local attempt to COMPLETED.
            $stateRecovered = Complete-BackfillState -RunDirectory $runDirectory -ReportTaskId $reportTaskId -CommitSha $backfillCommit
            if (-not $stateRecovered) {
                Write-AgentLog ("BACKFILL_STATE_RECOVERY_NOT_APPLIED run={0} report_task_id={1}; see preceding SKIPPED_REASON entry" -f $candidate.Name, $reportTaskId)
            }
        } catch {
            $safeMessage = ($_.Exception.Message -replace '[\r\n]+', ' ')
            Write-AgentLog ("BACKFILL_EVIDENCE_RETRY_PENDING run={0} error={1}" -f $candidate.Name, $safeMessage)
        }
    }
}

function Invoke-Task($Task, [int]$Attempt = 1) {
    $taskId = [string]$Task.task_id
    if ($Attempt -lt 1 -or $Attempt -gt 8) { throw 'Task attempt number is outside the fixed retry bound.' }
    $runName = $taskId
    if ($Attempt -gt 1) {
        $safeBase = $taskId
        if ($safeBase.Length -gt 60) { $safeBase = $safeBase.Substring(0, 60).TrimEnd('.','-','_') }
        $runName = '{0}-attempt-{1:D2}' -f $safeBase, $Attempt
    }
    $runDirectory = Join-Path $RunsRoot $runName
    if (Test-Path -LiteralPath $runDirectory) {
        throw "Task attempt run directory already exists; refusing overwrite: $runDirectory"
    }

    New-Item -ItemType Directory -Path $runDirectory | Out-Null
    $state = [pscustomobject]@{
        schema = 'lucid-local-agent-state-v1'
        current_task_id = $taskId
        run_attempt = $Attempt
        status = 'STAGING'
        run_directory = $runDirectory
        last_uploaded_commit = ''
        updated_utc = [DateTime]::UtcNow.ToString('o')
    }
    Save-AgentState $state
    Write-AgentLog ("TASK_ACCEPTED task_id={0} attempt={1} stage={2} A={3} B={4}" -f $taskId, $Attempt, [int]$Task.stage, $Task.a_commit, $Task.b_commit)

    $instructionsUrl = "https://raw.githubusercontent.com/$Repository/visual/broadcast-ultra/$($Task.instructions_path)"
    $instructionResponse = Invoke-WebRequest -UseBasicParsing -Uri $instructionsUrl -TimeoutSec 30
    $instructionText = [string]$instructionResponse.Content
    if (-not $instructionText.Contains([string]$Task.a_commit) -or -not $instructionText.Contains([string]$Task.b_commit)) {
        throw 'Task instruction document does not contain the exact queued A/B commit pair.'
    }
    $Task | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $runDirectory 'task-manifest.json') -Encoding UTF8
    Set-Content -LiteralPath (Join-Path $runDirectory 'task-instructions.md') -Value $instructionText -Encoding UTF8

    Write-AgentLog 'STAGING_A_B_SOURCE'
    & $StageScript -RunDirectory $runDirectory -CommitA ([string]$Task.a_commit) -CommitB ([string]$Task.b_commit) 2>&1 |
        Tee-Object -FilePath (Join-Path $runDirectory 'agent-staging.log') -Append
    if (-not $?) { throw 'A/B immutable source staging failed.' }
    if (Test-Path -LiteralPath $StopPath -PathType Leaf) {
        $state.status = 'STOPPED_BEFORE_CAPTURE'
        Save-AgentState $state
        Write-AgentLog 'STOP_REQUESTED_AFTER_STAGING; capture was not launched'
        return
    }

    $state.status = 'CAPTURING'
    Save-AgentState $state
    Write-AgentLog 'STARTING_LOCAL_AB_CAPTURE'

    $ps51 = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
    if (-not (Test-Path -LiteralPath $ps51 -PathType Leaf)) { throw 'Windows PowerShell 5.1 executable is unavailable.' }
    $stdout = Join-Path $runDirectory 'agent-capture.stdout.log'
    $stderr = Join-Path $runDirectory 'agent-capture.stderr.log'
    $arguments = @(
        '-NoProfile',
        '-ExecutionPolicy Bypass',
        '-File "' + $CaptureScript + '"',
        '-RunDirectory "' + $runDirectory + '"',
        '-Stage ' + [string][int]$Task.stage,
        '-ConfirmNonGamingSession'
    ) -join ' '
    $child = Start-Process -FilePath $ps51 -ArgumentList $arguments -PassThru -WindowStyle Hidden -RedirectStandardOutput $stdout -RedirectStandardError $stderr
    $stopSent = $false
    while ($true) {
        $child.Refresh()
        if ($child.HasExited) { break }
        if ((Test-Path -LiteralPath $StopPath -PathType Leaf) -and -not $stopSent) {
            $stopMarker = Join-Path $Root 'stop-run.request'
            if (-not (Test-Path -LiteralPath $stopMarker)) {
                Set-Content -LiteralPath $stopMarker -Value 'stop-current-agent-run' -Encoding ASCII
            }
            $stopSent = $true
            Write-AgentLog 'STOP_REQUEST_FORWARDED_TO_EXACT_AB_RUNNER'
        }
        Start-Sleep -Seconds 2
    }
    # WaitForExit synchronizes the Process object's final exit-code state.
    $child.WaitForExit()
    $child.Refresh()
    $exitCode = $null
    try {
        $exitCode = [int]$child.ExitCode
    } catch {
        Write-AgentLog ("CAPTURE_EXIT_CODE_READ_FAILED type={0} message={1}" -f $_.Exception.GetType().Name, ($_.Exception.Message -replace '[\r\n]+',' '))
    }
    if (Test-Path -LiteralPath $stdout) {
        Get-Content -LiteralPath $stdout -Tail 3000 -ErrorAction SilentlyContinue | Add-Content -LiteralPath (Join-Path $runDirectory 'agent-capture.log') -Encoding UTF8
    }
    if (Test-Path -LiteralPath $stderr) {
        Get-Content -LiteralPath $stderr -Tail 3000 -ErrorAction SilentlyContinue | Add-Content -LiteralPath (Join-Path $runDirectory 'agent-capture.log') -Encoding UTF8
    }

    $reportPath = Join-Path $runDirectory 'report\REPORT.md'
    $reportJsonPath = Join-Path $runDirectory 'report\report.json'
    $pixelAuditPath = Join-Path $runDirectory 'report\pixel-audit.json'
    if ($null -eq $exitCode) {
        # A missing process exit code may be recovered only from the full set of
        # independently generated capture, metadata, pixel-audit and report artifacts.
        $verifiedPostconditions = (Test-Path -LiteralPath $reportPath -PathType Leaf) -and
            (Test-Path -LiteralPath $reportJsonPath -PathType Leaf) -and
            (Test-Path -LiteralPath $pixelAuditPath -PathType Leaf)
        if ($verifiedPostconditions) {
            try {
                $reportData = Get-Content -LiteralPath $reportJsonPath -Raw -Encoding UTF8 | ConvertFrom-Json
                $verifiedPostconditions = ([string]$reportData.status -eq 'READY_FOR_VISUAL_REVIEW' -and
                    [int]$reportData.capture_summary.paired_count -ge 1)
                foreach ($side in @('A','B')) {
                    $captureImage = Join-Path $runDirectory ($side + '\captures\lucid_visual_capture.png')
                    $captureMetaPath = Join-Path $runDirectory ($side + '\captures\capture-metadata.json')
                    if (-not (Test-Path -LiteralPath $captureImage -PathType Leaf) -or
                        -not (Test-Path -LiteralPath $captureMetaPath -PathType Leaf)) {
                        $verifiedPostconditions = $false
                        break
                    }
                    $captureMeta = Get-Content -LiteralPath $captureMetaPath -Raw -Encoding UTF8 | ConvertFrom-Json
                    if ([int]$captureMeta.width -ne 1920 -or [int]$captureMeta.height -ne 1080 -or
                        @($captureMeta.performance_samples).Count -ne 120 -or
                        @($captureMeta.ball_regions).Count -ne 22) {
                        $verifiedPostconditions = $false
                        break
                    }
                }
            } catch {
                $verifiedPostconditions = $false
            }
        }
        if ($verifiedPostconditions) {
            $exitCode = 0
            Write-AgentLog 'CAPTURE_EXIT_CODE_RECOVERED_FROM_VERIFIED_ARTIFACTS'
        } else {
            throw 'Capture child exit code was unavailable and the required A/B evidence postconditions did not pass.'
        }
    }

    if ($exitCode -ne 0) {
        $state.status = if ($exitCode -eq 10) { 'DEFERRED_GAME_RUNNING' } elseif ($exitCode -eq 11) { 'PAUSED_BY_USER' } elseif ($exitCode -eq 12) { 'STOPPED_BY_USER' } else { 'CAPTURE_FAILED_PRESERVED' }
        Save-AgentState $state
        Write-AgentLog ("CAPTURE_NOT_COMPLETE task_id={0} attempt={1} exit_code={2}; run preserved" -f $taskId, $Attempt, $exitCode)
        return
    }

    if (-not (Test-Path -LiteralPath $reportPath -PathType Leaf)) {
        throw 'Capture runner returned success without a completed report.'
    }
    $state.status = 'CAPTURED_UPLOAD_PENDING'
    Save-AgentState $state
    Write-AgentLog 'CAPTURE_COMPLETE_BUILDING_EVIDENCE_BUNDLE'
    if (Test-Path -LiteralPath $LogPath -PathType Leaf) {
        Copy-Item -LiteralPath $LogPath -Destination (Join-Path $runDirectory 'agent-local.log')
    }

    & $BundleScript -RunDirectory $runDirectory 2>&1 |
        Tee-Object -FilePath (Join-Path $runDirectory 'agent-bundle.log') -Append
    if (-not $?) { throw 'Evidence bundle creation failed; capture files are preserved for upload retry.' }

    Write-AgentLog 'UPLOADING_EVIDENCE_TO_GITHUB'
    & $UploadScript -RunDirectory $runDirectory 2>&1 |
        Tee-Object -FilePath (Join-Path $runDirectory 'agent-upload.log') -Append
    if (-not $?) { throw 'GitHub evidence upload failed; completed local evidence is preserved for upload retry.' }

    $uploadText = Get-Content -LiteralPath (Join-Path $runDirectory 'agent-upload.log') -Raw -ErrorAction SilentlyContinue
    $commitMatch = [regex]::Match([string]$uploadText, '(?m)^GITHUB_EVIDENCE_COMMIT=([0-9a-f]{40})')
    if (-not $commitMatch.Success) { throw 'GitHub uploader did not emit a verified evidence commit SHA.' }
    $state.status = 'COMPLETED'
    $state.last_uploaded_commit = $commitMatch.Groups[1].Value
    Save-AgentState $state
    Write-AgentLog ("TASK_COMPLETED_AND_UPLOADED task_id={0} attempt={1} commit={2}" -f $taskId, $Attempt, $state.last_uploaded_commit)
}

try {
    if (-not $Mutex.WaitOne(0)) { exit 0 }
    New-Item -ItemType Directory -Force -Path $V03Root, $RunsRoot | Out-Null
    if (Test-Path -LiteralPath $StopPath) { Remove-Item -LiteralPath $StopPath -Force }
    if (Test-Path -LiteralPath (Join-Path $Root 'stop-run.request')) { Remove-Item -LiteralPath (Join-Path $Root 'stop-run.request') -Force }

    foreach ($required in @($StageScript,$CaptureScript,$BundleScript,$UploadScript)) {
        if (-not (Test-Path -LiteralPath $required -PathType Leaf)) { throw "Required V0.3 module is missing: $required" }
    }

    Write-AgentLog 'AGENT_START mode=AUTOMATED_VISUAL_AB_POLL_UPLOAD poll_seconds=60'
    Set-Content -LiteralPath $PidPath -Value ([string]$PID) -Encoding ASCII
    $token = Get-GitHubToken
    if ([string]::IsNullOrWhiteSpace($token)) {
        $nl = [Environment]::NewLine
        $message = '尚未找到本机 GitHub 授权。请先完成一次性授权：' + $nl + $nl +
            '若安装了 Git Credential Manager，可运行：' + $nl + 'git credential-manager github login' + $nl + $nl +
            '或者使用 GitHub CLI：' + $nl + 'gh auth login -h github.com -s repo' + $nl + $nl +
            '授权只保存在当前 Windows 用户的凭据管理器中，不会写入项目、脚本或日志。授权完成后重新启动代理。'
        Write-AgentLog 'AGENT_STOP reason=GITHUB_AUTH_REQUIRED'
        Show-AgentError $message
        exit 20
    }
    if (-not (Test-GitHubReadAccess $token)) {
        Write-AgentLog 'AGENT_STOP reason=GITHUB_REPOSITORY_AUTH_FAILED'
        Show-AgentError 'GitHub 凭据无法读取 Lucid Snooker 仓库。请检查是否已授权正确的 GitHub 账户。'
        exit 21
    }
    $token = $null
    Write-AgentLog 'GITHUB_AUTH_READ_CHECK_OK'

    $state = Read-AgentState
    if ([string]$state.status -eq 'CAPTURED_UPLOAD_PENDING') {
        Write-AgentLog ("RESUMING_UPLOAD_ONLY task_id={0}; upload will retry in the main loop" -f $state.current_task_id)
    } elseif ([string]$state.status -in @('STAGING','CAPTURING')) {
        $state.status = 'INTERRUPTED_PRESERVED'
        Save-AgentState $state
        Write-AgentLog 'PREVIOUS_RUN_INTERRUPTED; preserved old attempt and will retry in a new attempt folder'
    }

    Write-AgentLog 'SCANNING_COMPLETED_LEGACY_RUNS_FOR_AUTOMATIC_EVIDENCE_BACKFILL'
    Complete-BackfillEvidence -MaximumCandidates 5

    $pollCount = 0
    while ($true) {
        if (Test-Path -LiteralPath $StopPath -PathType Leaf) {
            Write-AgentLog 'AGENT_STOP requested_by_user'
            break
        }
        if (Test-Path -LiteralPath $PausePath) {
            $pauseItem = Get-Item -LiteralPath $PausePath -Force
            if ($pauseItem.PSIsContainer -or (($pauseItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0)) {
                throw 'Pause marker is not a regular file.'
            }
            $pausedState = Read-AgentState
            if ([string]$pausedState.status -in @('STAGING','CAPTURING','DEFERRED_GAME_RUNNING')) {
                $pausedState.status = 'PAUSED_BY_USER'
                Save-AgentState $pausedState
                Write-AgentLog 'AGENT_PAUSED_BY_USER; queue polling and new attempts suspended'
            }
            # Preserve COMPLETED and CAPTURED_UPLOAD_PENDING states while paused.
            Start-Sleep -Seconds 5
            continue
        }

        try {
            $state = Read-AgentState
            if ([string]$state.status -eq 'CAPTURED_UPLOAD_PENDING') {
                Complete-PendingUpload $state
            }

            $pollCount++
            if (($pollCount % 5) -eq 0) {
                Complete-BackfillEvidence -MaximumCandidates 5
            }

            $task = Get-QueueManifest
            if ([string]$task.status -eq 'queued') {
                if (-not (Test-QueueManifest $task)) {
                    Write-AgentLog 'TASK_REJECTED reason=queue_manifest_validation_failed'
                } else {
                    $state = Read-AgentState
                    if ([string]$state.current_task_id -eq [string]$task.task_id) {
                        $localStatus = [string]$state.status
                        if ($localStatus -eq 'COMPLETED') {
                            Write-AgentLog ("TASK_ALREADY_COMPLETED task_id={0}" -f $task.task_id)
                        } elseif ($localStatus -in @('DEFERRED_GAME_RUNNING','PAUSED_BY_USER','STOPPED_BY_USER','STOPPED_BEFORE_CAPTURE','INTERRUPTED_PRESERVED')) {
                            if (Test-GameRunning) {
                                Write-AgentLog ("TASK_RETRY_DEFERRED_GAME_RUNNING task_id={0} status={1}" -f $task.task_id, $localStatus)
                            } else {
                                $nextAttempt = 1
                                if ($state.PSObject.Properties.Name -contains 'run_attempt') {
                                    $nextAttempt = [int]$state.run_attempt + 1
                                }
                                if ($nextAttempt -gt 8) {
                                    $state.status = 'RETRY_LIMIT_REACHED'
                                    Save-AgentState $state
                                    Write-AgentLog ("TASK_RETRY_LIMIT_REACHED task_id={0}; old attempts preserved" -f $task.task_id)
                                } else {
                                    Write-AgentLog ("TASK_RETRY_START task_id={0} attempt={1} after={2}" -f $task.task_id, $nextAttempt, $localStatus)
                                    Invoke-Task -Task $task -Attempt $nextAttempt
                                }
                            }
                        } else {
                            Write-AgentLog ("TASK_NOT_REPEATED task_id={0} local_status={1}" -f $task.task_id, $localStatus)
                        }
                    } elseif ([string]$state.status -in @('CAPTURING','STAGING','CAPTURED_UPLOAD_PENDING')) {
                        Write-AgentLog ("TASK_WAITING_FOR_PREVIOUS_RUN task_id={0} status={1}" -f $state.current_task_id, $state.status)
                    } else {
                        if (Test-GameRunning) {
                            Write-AgentLog 'TASK_DEFERRED_GAME_OR_GODOT_RUNNING; will recheck on next poll'
                        } else {
                            Invoke-Task -Task $task -Attempt 1
                        }
                    }
                }
            }
        } catch {
            $safeMessage = ($_.Exception.Message -replace '[\r\n]+',' ')
            Write-AgentLog ("AGENT_ERROR type={0} message={1}" -f $_.Exception.GetType().Name, $safeMessage)
            $state = Read-AgentState
            if ([string]$state.status -eq 'CAPTURED_UPLOAD_PENDING') {
                Write-AgentLog 'UPLOAD_RETRY_PENDING_LOCAL_EVIDENCE_PRESERVED'
            } elseif ([string]$state.status -in @('STAGING','CAPTURING')) {
                $state.status = 'CAPTURE_FAILED_PRESERVED'
                Save-AgentState $state
                Write-AgentLog 'TASK_ERROR_CAPTURE_FAILED_PRESERVED; no automatic retry for an unclassified capture error'
            }
        }

        for ($i = 0; $i -lt $PollSeconds; $i += 5) {
            if (Test-Path -LiteralPath $StopPath -PathType Leaf) { break }
            Start-Sleep -Seconds 5
        }
    }
} catch {
    Write-AgentLog ("AGENT_FATAL type={0} message={1}" -f $_.Exception.GetType().Name, ($_.Exception.Message -replace '[\r\n]+',' '))
    Show-AgentError ("Lucid Snooker 自动测试代理已停止：" + [Environment]::NewLine + $_.Exception.Message)
    throw
} finally {
    if (Test-Path -LiteralPath $PidPath -PathType Leaf) {
        try {
            $storedPid = [int](Get-Content -LiteralPath $PidPath -Raw)
            if ($storedPid -eq $PID) { Remove-Item -LiteralPath $PidPath -Force }
        } catch { }
    }
    try { $Mutex.ReleaseMutex() } catch { }
    $Mutex.Dispose()
}
, '')
    $stateTaskIdIsExact = ($stateTaskId -ceq [string]$ReportTaskId)
    $stateTaskIdIsBase = ($stateTaskId -ceq $reportBaseTaskId)
    $sameTask = $stateTaskIdIsExact -or $stateTaskIdIsBase

    if (-not $sameTask) {
        Write-AgentLog ("BACKFILL_STATE_RECOVERY_SKIPPED_REASON=TASK_ID_MISMATCH state_task_id={0} report_task_id={1} run={2}" -f $stateTaskId, $ReportTaskId, (Split-Path -Leaf $targetRun))
        return $false
    }

    if ($stateStatus -notin @('CAPTURE_FAILED_PRESERVED', 'CAPTURED_UPLOAD_PENDING')) {
        if ($stateStatus -eq 'COMPLETED' -and [string]$currentState.last_uploaded_commit -ceq $CommitSha) {
            Write-AgentLog ("BACKFILL_STATE_RECOVERY_ALREADY_COMPLETED task_id={0} commit={1}" -f $stateTaskId, $CommitSha)
            return $true
        }
        Write-AgentLog ("BACKFILL_STATE_RECOVERY_SKIPPED_REASON=STATUS_NOT_RECOVERABLE status={0} task_id={1} run={2}" -f $stateStatus, $stateTaskId, (Split-Path -Leaf $targetRun))
        return $false
    }

    if ([string]$CommitSha -notmatch '^[0-9a-f]{40}

function Complete-BackfillEvidence([int]$MaximumCandidates = 5) {
    $completed = 0
    if (-not (Test-Path -LiteralPath $RunsRoot -PathType Container)) {
        return
    }

    $rootItem = Get-Item -LiteralPath $RunsRoot -Force
    if (($rootItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
        throw 'Agent-owned runs root reparse point rejected during evidence backfill.'
    }

    foreach ($candidate in @(Get-ChildItem -LiteralPath $RunsRoot -Directory -Force | Sort-Object LastWriteTime)) {
        if ($completed -ge $MaximumCandidates) {
            break
        }

        try {
            if (($candidate.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
                continue
            }

            $runDirectory = [IO.Path]::GetFullPath($candidate.FullName)
            if ((Split-Path -Parent $runDirectory).TrimEnd('\') -ine $RunsRoot.TrimEnd('\')) {
                continue
            }

            $required = @(
                'manifest.json',
                'ab-stage-manifest.json',
                'A\captures\lucid_visual_capture.png',
                'A\captures\capture-metadata.json',
                'B\captures\lucid_visual_capture.png',
                'B\captures\capture-metadata.json',
                'report\REPORT.md',
                'report\report.json',
                'report\pixel-audit.json'
            )

            $complete = $true
            foreach ($relative in $required) {
                if (-not (Test-Path -LiteralPath (Join-Path $runDirectory $relative) -PathType Leaf)) {
                    $complete = $false
                    break
                }
            }
            if (-not $complete) {
                continue
            }

            $reportData = Get-Content -LiteralPath (Join-Path $runDirectory 'report\report.json') -Raw -Encoding UTF8 | ConvertFrom-Json
            if ([string]$reportData.status -ne 'READY_FOR_VISUAL_REVIEW') {
                continue
            }

            $reportTaskId = [string]$reportData.task.task_id
            if ([string]::IsNullOrWhiteSpace($reportTaskId)) {
                throw "Report task identity is missing for $($candidate.Name)."
            }

            $candidateBaseId = [regex]::Replace([string]$candidate.Name, '-attempt-[0-9]{2}$', '')
            $reportBaseId = [regex]::Replace($reportTaskId, '-attempt-[0-9]{2}$', '')
            if ($candidate.Name -cne $reportTaskId -and $candidateBaseId -cne $reportBaseId) {
                throw "Report task identity does not match run folder $($candidate.Name)."
            }

            $completed++
            Write-AgentLog ("BACKFILL_EVIDENCE_FOUND run={0}" -f $candidate.Name)

            $receiptPath = Join-Path $runDirectory 'report\upload-receipt.json'
            $backfillCommit = ''

            if (Test-Path -LiteralPath $receiptPath -PathType Leaf) {
                $receiptItem = Get-Item -LiteralPath $receiptPath -Force
                if (($receiptItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0 -or
                    $receiptItem.Length -le 0 -or $receiptItem.Length -gt 1048576) {
                    throw "Existing upload receipt for $($candidate.Name) is not a valid regular file."
                }

                $uploadReceipt = Get-Content -LiteralPath $receiptPath -Raw -Encoding UTF8 | ConvertFrom-Json
                $receiptSchema = [string]$uploadReceipt.schema
                $receiptTaskId = [string]$uploadReceipt.task_id
                $receiptRepository = [string]$uploadReceipt.repository
                $receiptBranch = [string]$uploadReceipt.branch
                $backfillCommit = [string]$uploadReceipt.commit_sha
                $reportBlob = [string]$uploadReceipt.verified_report_blob
                $bundleBlob = [string]$uploadReceipt.verified_evidence_bundle_blob

                if ($receiptSchema -cne 'lucid-snooker-upload-receipt-v1' -or
                    $receiptTaskId -cne $reportTaskId -or
                    $receiptRepository -cne $Repository -or
                    $receiptBranch -cne $ToolBranch -or
                    $backfillCommit -notmatch '^[0-9a-f]{40}$' -or
                    $reportBlob -notmatch '^[0-9a-f]{40}$' -or
                    $bundleBlob -notmatch '^[0-9a-f]{40}$') {
                    throw "Existing upload receipt for $($candidate.Name) failed identity or verification checks."
                }

                Write-AgentLog ("BACKFILL_EXISTING_UPLOAD_RECEIPT_VERIFIED run={0} commit={1}" -f $candidate.Name, $backfillCommit)
            } else {
                $bundleZip = Join-Path $runDirectory 'report\evidence-bundle.zip'
                if (-not (Test-Path -LiteralPath $bundleZip -PathType Leaf)) {
                    & $BundleScript -RunDirectory $runDirectory 2>&1 |
                        Tee-Object -FilePath (Join-Path $runDirectory 'agent-bundle.log') -Append
                    if (-not $?) {
                        throw "Backfill evidence bundling failed for $($candidate.Name)."
                    }
                }

                & $UploadScript -RunDirectory $runDirectory 2>&1 |
                    Tee-Object -FilePath (Join-Path $runDirectory 'agent-upload.log') -Append
                if (-not $?) {
                    throw "Backfill evidence upload failed for $($candidate.Name)."
                }

                $uploadLogPath = Join-Path $runDirectory 'agent-upload.log'
                $uploadText = Get-Content -LiteralPath $uploadLogPath -Raw -Encoding UTF8
                $match = [regex]::Match([string]$uploadText, '(?m)^GITHUB_EVIDENCE_COMMIT=([0-9a-f]{40})')
                if (-not $match.Success) {
                    throw "Backfill upload for $($candidate.Name) lacks a verified commit SHA."
                }

                $backfillCommit = $match.Groups[1].Value
                Write-AgentLog ("BACKFILL_EVIDENCE_UPLOADED run={0} commit={1}" -f $candidate.Name, $backfillCommit)
            }

            # Only a validated uploader receipt or a freshly verified upload
            # may promote the matching local attempt to COMPLETED.
            $null = Complete-BackfillState -RunDirectory $runDirectory -ReportTaskId $reportTaskId -CommitSha $backfillCommit
        } catch {
            $safeMessage = ($_.Exception.Message -replace '[\r\n]+', ' ')
            Write-AgentLog ("BACKFILL_EVIDENCE_RETRY_PENDING run={0} error={1}" -f $candidate.Name, $safeMessage)
        }
    }
}

function Invoke-Task($Task, [int]$Attempt = 1) {
    $taskId = [string]$Task.task_id
    if ($Attempt -lt 1 -or $Attempt -gt 8) { throw 'Task attempt number is outside the fixed retry bound.' }
    $runName = $taskId
    if ($Attempt -gt 1) {
        $safeBase = $taskId
        if ($safeBase.Length -gt 60) { $safeBase = $safeBase.Substring(0, 60).TrimEnd('.','-','_') }
        $runName = '{0}-attempt-{1:D2}' -f $safeBase, $Attempt
    }
    $runDirectory = Join-Path $RunsRoot $runName
    if (Test-Path -LiteralPath $runDirectory) {
        throw "Task attempt run directory already exists; refusing overwrite: $runDirectory"
    }

    New-Item -ItemType Directory -Path $runDirectory | Out-Null
    $state = [pscustomobject]@{
        schema = 'lucid-local-agent-state-v1'
        current_task_id = $taskId
        run_attempt = $Attempt
        status = 'STAGING'
        run_directory = $runDirectory
        last_uploaded_commit = ''
        updated_utc = [DateTime]::UtcNow.ToString('o')
    }
    Save-AgentState $state
    Write-AgentLog ("TASK_ACCEPTED task_id={0} attempt={1} stage={2} A={3} B={4}" -f $taskId, $Attempt, [int]$Task.stage, $Task.a_commit, $Task.b_commit)

    $instructionsUrl = "https://raw.githubusercontent.com/$Repository/visual/broadcast-ultra/$($Task.instructions_path)"
    $instructionResponse = Invoke-WebRequest -UseBasicParsing -Uri $instructionsUrl -TimeoutSec 30
    $instructionText = [string]$instructionResponse.Content
    if (-not $instructionText.Contains([string]$Task.a_commit) -or -not $instructionText.Contains([string]$Task.b_commit)) {
        throw 'Task instruction document does not contain the exact queued A/B commit pair.'
    }
    $Task | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $runDirectory 'task-manifest.json') -Encoding UTF8
    Set-Content -LiteralPath (Join-Path $runDirectory 'task-instructions.md') -Value $instructionText -Encoding UTF8

    Write-AgentLog 'STAGING_A_B_SOURCE'
    & $StageScript -RunDirectory $runDirectory -CommitA ([string]$Task.a_commit) -CommitB ([string]$Task.b_commit) 2>&1 |
        Tee-Object -FilePath (Join-Path $runDirectory 'agent-staging.log') -Append
    if (-not $?) { throw 'A/B immutable source staging failed.' }
    if (Test-Path -LiteralPath $StopPath -PathType Leaf) {
        $state.status = 'STOPPED_BEFORE_CAPTURE'
        Save-AgentState $state
        Write-AgentLog 'STOP_REQUESTED_AFTER_STAGING; capture was not launched'
        return
    }

    $state.status = 'CAPTURING'
    Save-AgentState $state
    Write-AgentLog 'STARTING_LOCAL_AB_CAPTURE'

    $ps51 = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
    if (-not (Test-Path -LiteralPath $ps51 -PathType Leaf)) { throw 'Windows PowerShell 5.1 executable is unavailable.' }
    $stdout = Join-Path $runDirectory 'agent-capture.stdout.log'
    $stderr = Join-Path $runDirectory 'agent-capture.stderr.log'
    $arguments = @(
        '-NoProfile',
        '-ExecutionPolicy Bypass',
        '-File "' + $CaptureScript + '"',
        '-RunDirectory "' + $runDirectory + '"',
        '-Stage ' + [string][int]$Task.stage,
        '-ConfirmNonGamingSession'
    ) -join ' '
    $child = Start-Process -FilePath $ps51 -ArgumentList $arguments -PassThru -WindowStyle Hidden -RedirectStandardOutput $stdout -RedirectStandardError $stderr
    $stopSent = $false
    while ($true) {
        $child.Refresh()
        if ($child.HasExited) { break }
        if ((Test-Path -LiteralPath $StopPath -PathType Leaf) -and -not $stopSent) {
            $stopMarker = Join-Path $Root 'stop-run.request'
            if (-not (Test-Path -LiteralPath $stopMarker)) {
                Set-Content -LiteralPath $stopMarker -Value 'stop-current-agent-run' -Encoding ASCII
            }
            $stopSent = $true
            Write-AgentLog 'STOP_REQUEST_FORWARDED_TO_EXACT_AB_RUNNER'
        }
        Start-Sleep -Seconds 2
    }
    # WaitForExit synchronizes the Process object's final exit-code state.
    $child.WaitForExit()
    $child.Refresh()
    $exitCode = $null
    try {
        $exitCode = [int]$child.ExitCode
    } catch {
        Write-AgentLog ("CAPTURE_EXIT_CODE_READ_FAILED type={0} message={1}" -f $_.Exception.GetType().Name, ($_.Exception.Message -replace '[\r\n]+',' '))
    }
    if (Test-Path -LiteralPath $stdout) {
        Get-Content -LiteralPath $stdout -Tail 3000 -ErrorAction SilentlyContinue | Add-Content -LiteralPath (Join-Path $runDirectory 'agent-capture.log') -Encoding UTF8
    }
    if (Test-Path -LiteralPath $stderr) {
        Get-Content -LiteralPath $stderr -Tail 3000 -ErrorAction SilentlyContinue | Add-Content -LiteralPath (Join-Path $runDirectory 'agent-capture.log') -Encoding UTF8
    }

    $reportPath = Join-Path $runDirectory 'report\REPORT.md'
    $reportJsonPath = Join-Path $runDirectory 'report\report.json'
    $pixelAuditPath = Join-Path $runDirectory 'report\pixel-audit.json'
    if ($null -eq $exitCode) {
        # A missing process exit code may be recovered only from the full set of
        # independently generated capture, metadata, pixel-audit and report artifacts.
        $verifiedPostconditions = (Test-Path -LiteralPath $reportPath -PathType Leaf) -and
            (Test-Path -LiteralPath $reportJsonPath -PathType Leaf) -and
            (Test-Path -LiteralPath $pixelAuditPath -PathType Leaf)
        if ($verifiedPostconditions) {
            try {
                $reportData = Get-Content -LiteralPath $reportJsonPath -Raw -Encoding UTF8 | ConvertFrom-Json
                $verifiedPostconditions = ([string]$reportData.status -eq 'READY_FOR_VISUAL_REVIEW' -and
                    [int]$reportData.capture_summary.paired_count -ge 1)
                foreach ($side in @('A','B')) {
                    $captureImage = Join-Path $runDirectory ($side + '\captures\lucid_visual_capture.png')
                    $captureMetaPath = Join-Path $runDirectory ($side + '\captures\capture-metadata.json')
                    if (-not (Test-Path -LiteralPath $captureImage -PathType Leaf) -or
                        -not (Test-Path -LiteralPath $captureMetaPath -PathType Leaf)) {
                        $verifiedPostconditions = $false
                        break
                    }
                    $captureMeta = Get-Content -LiteralPath $captureMetaPath -Raw -Encoding UTF8 | ConvertFrom-Json
                    if ([int]$captureMeta.width -ne 1920 -or [int]$captureMeta.height -ne 1080 -or
                        @($captureMeta.performance_samples).Count -ne 120 -or
                        @($captureMeta.ball_regions).Count -ne 22) {
                        $verifiedPostconditions = $false
                        break
                    }
                }
            } catch {
                $verifiedPostconditions = $false
            }
        }
        if ($verifiedPostconditions) {
            $exitCode = 0
            Write-AgentLog 'CAPTURE_EXIT_CODE_RECOVERED_FROM_VERIFIED_ARTIFACTS'
        } else {
            throw 'Capture child exit code was unavailable and the required A/B evidence postconditions did not pass.'
        }
    }

    if ($exitCode -ne 0) {
        $state.status = if ($exitCode -eq 10) { 'DEFERRED_GAME_RUNNING' } elseif ($exitCode -eq 11) { 'PAUSED_BY_USER' } elseif ($exitCode -eq 12) { 'STOPPED_BY_USER' } else { 'CAPTURE_FAILED_PRESERVED' }
        Save-AgentState $state
        Write-AgentLog ("CAPTURE_NOT_COMPLETE task_id={0} attempt={1} exit_code={2}; run preserved" -f $taskId, $Attempt, $exitCode)
        return
    }

    if (-not (Test-Path -LiteralPath $reportPath -PathType Leaf)) {
        throw 'Capture runner returned success without a completed report.'
    }
    $state.status = 'CAPTURED_UPLOAD_PENDING'
    Save-AgentState $state
    Write-AgentLog 'CAPTURE_COMPLETE_BUILDING_EVIDENCE_BUNDLE'
    if (Test-Path -LiteralPath $LogPath -PathType Leaf) {
        Copy-Item -LiteralPath $LogPath -Destination (Join-Path $runDirectory 'agent-local.log')
    }

    & $BundleScript -RunDirectory $runDirectory 2>&1 |
        Tee-Object -FilePath (Join-Path $runDirectory 'agent-bundle.log') -Append
    if (-not $?) { throw 'Evidence bundle creation failed; capture files are preserved for upload retry.' }

    Write-AgentLog 'UPLOADING_EVIDENCE_TO_GITHUB'
    & $UploadScript -RunDirectory $runDirectory 2>&1 |
        Tee-Object -FilePath (Join-Path $runDirectory 'agent-upload.log') -Append
    if (-not $?) { throw 'GitHub evidence upload failed; completed local evidence is preserved for upload retry.' }

    $uploadText = Get-Content -LiteralPath (Join-Path $runDirectory 'agent-upload.log') -Raw -ErrorAction SilentlyContinue
    $commitMatch = [regex]::Match([string]$uploadText, '(?m)^GITHUB_EVIDENCE_COMMIT=([0-9a-f]{40})')
    if (-not $commitMatch.Success) { throw 'GitHub uploader did not emit a verified evidence commit SHA.' }
    $state.status = 'COMPLETED'
    $state.last_uploaded_commit = $commitMatch.Groups[1].Value
    Save-AgentState $state
    Write-AgentLog ("TASK_COMPLETED_AND_UPLOADED task_id={0} attempt={1} commit={2}" -f $taskId, $Attempt, $state.last_uploaded_commit)
}

try {
    if (-not $Mutex.WaitOne(0)) { exit 0 }
    New-Item -ItemType Directory -Force -Path $V03Root, $RunsRoot | Out-Null
    if (Test-Path -LiteralPath $StopPath) { Remove-Item -LiteralPath $StopPath -Force }
    if (Test-Path -LiteralPath (Join-Path $Root 'stop-run.request')) { Remove-Item -LiteralPath (Join-Path $Root 'stop-run.request') -Force }

    foreach ($required in @($StageScript,$CaptureScript,$BundleScript,$UploadScript)) {
        if (-not (Test-Path -LiteralPath $required -PathType Leaf)) { throw "Required V0.3 module is missing: $required" }
    }

    Write-AgentLog 'AGENT_START mode=AUTOMATED_VISUAL_AB_POLL_UPLOAD poll_seconds=60'
    Set-Content -LiteralPath $PidPath -Value ([string]$PID) -Encoding ASCII
    $token = Get-GitHubToken
    if ([string]::IsNullOrWhiteSpace($token)) {
        $nl = [Environment]::NewLine
        $message = '尚未找到本机 GitHub 授权。请先完成一次性授权：' + $nl + $nl +
            '若安装了 Git Credential Manager，可运行：' + $nl + 'git credential-manager github login' + $nl + $nl +
            '或者使用 GitHub CLI：' + $nl + 'gh auth login -h github.com -s repo' + $nl + $nl +
            '授权只保存在当前 Windows 用户的凭据管理器中，不会写入项目、脚本或日志。授权完成后重新启动代理。'
        Write-AgentLog 'AGENT_STOP reason=GITHUB_AUTH_REQUIRED'
        Show-AgentError $message
        exit 20
    }
    if (-not (Test-GitHubReadAccess $token)) {
        Write-AgentLog 'AGENT_STOP reason=GITHUB_REPOSITORY_AUTH_FAILED'
        Show-AgentError 'GitHub 凭据无法读取 Lucid Snooker 仓库。请检查是否已授权正确的 GitHub 账户。'
        exit 21
    }
    $token = $null
    Write-AgentLog 'GITHUB_AUTH_READ_CHECK_OK'

    $state = Read-AgentState
    if ([string]$state.status -eq 'CAPTURED_UPLOAD_PENDING') {
        Write-AgentLog ("RESUMING_UPLOAD_ONLY task_id={0}; upload will retry in the main loop" -f $state.current_task_id)
    } elseif ([string]$state.status -in @('STAGING','CAPTURING')) {
        $state.status = 'INTERRUPTED_PRESERVED'
        Save-AgentState $state
        Write-AgentLog 'PREVIOUS_RUN_INTERRUPTED; preserved old attempt and will retry in a new attempt folder'
    }

    Write-AgentLog 'SCANNING_COMPLETED_LEGACY_RUNS_FOR_AUTOMATIC_EVIDENCE_BACKFILL'
    Complete-BackfillEvidence -MaximumCandidates 5

    $pollCount = 0
    while ($true) {
        if (Test-Path -LiteralPath $StopPath -PathType Leaf) {
            Write-AgentLog 'AGENT_STOP requested_by_user'
            break
        }
        if (Test-Path -LiteralPath $PausePath) {
            $pauseItem = Get-Item -LiteralPath $PausePath -Force
            if ($pauseItem.PSIsContainer -or (($pauseItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0)) {
                throw 'Pause marker is not a regular file.'
            }
            $pausedState = Read-AgentState
            if ([string]$pausedState.status -in @('STAGING','CAPTURING','DEFERRED_GAME_RUNNING')) {
                $pausedState.status = 'PAUSED_BY_USER'
                Save-AgentState $pausedState
                Write-AgentLog 'AGENT_PAUSED_BY_USER; queue polling and new attempts suspended'
            }
            # Preserve COMPLETED and CAPTURED_UPLOAD_PENDING states while paused.
            Start-Sleep -Seconds 5
            continue
        }

        try {
            $state = Read-AgentState
            if ([string]$state.status -eq 'CAPTURED_UPLOAD_PENDING') {
                Complete-PendingUpload $state
            }

            $pollCount++
            if (($pollCount % 5) -eq 0) {
                Complete-BackfillEvidence -MaximumCandidates 5
            }

            $task = Get-QueueManifest
            if ([string]$task.status -eq 'queued') {
                if (-not (Test-QueueManifest $task)) {
                    Write-AgentLog 'TASK_REJECTED reason=queue_manifest_validation_failed'
                } else {
                    $state = Read-AgentState
                    if ([string]$state.current_task_id -eq [string]$task.task_id) {
                        $localStatus = [string]$state.status
                        if ($localStatus -eq 'COMPLETED') {
                            Write-AgentLog ("TASK_ALREADY_COMPLETED task_id={0}" -f $task.task_id)
                        } elseif ($localStatus -in @('DEFERRED_GAME_RUNNING','PAUSED_BY_USER','STOPPED_BY_USER','STOPPED_BEFORE_CAPTURE','INTERRUPTED_PRESERVED')) {
                            if (Test-GameRunning) {
                                Write-AgentLog ("TASK_RETRY_DEFERRED_GAME_RUNNING task_id={0} status={1}" -f $task.task_id, $localStatus)
                            } else {
                                $nextAttempt = 1
                                if ($state.PSObject.Properties.Name -contains 'run_attempt') {
                                    $nextAttempt = [int]$state.run_attempt + 1
                                }
                                if ($nextAttempt -gt 8) {
                                    $state.status = 'RETRY_LIMIT_REACHED'
                                    Save-AgentState $state
                                    Write-AgentLog ("TASK_RETRY_LIMIT_REACHED task_id={0}; old attempts preserved" -f $task.task_id)
                                } else {
                                    Write-AgentLog ("TASK_RETRY_START task_id={0} attempt={1} after={2}" -f $task.task_id, $nextAttempt, $localStatus)
                                    Invoke-Task -Task $task -Attempt $nextAttempt
                                }
                            }
                        } else {
                            Write-AgentLog ("TASK_NOT_REPEATED task_id={0} local_status={1}" -f $task.task_id, $localStatus)
                        }
                    } elseif ([string]$state.status -in @('CAPTURING','STAGING','CAPTURED_UPLOAD_PENDING')) {
                        Write-AgentLog ("TASK_WAITING_FOR_PREVIOUS_RUN task_id={0} status={1}" -f $state.current_task_id, $state.status)
                    } else {
                        if (Test-GameRunning) {
                            Write-AgentLog 'TASK_DEFERRED_GAME_OR_GODOT_RUNNING; will recheck on next poll'
                        } else {
                            Invoke-Task -Task $task -Attempt 1
                        }
                    }
                }
            }
        } catch {
            $safeMessage = ($_.Exception.Message -replace '[\r\n]+',' ')
            Write-AgentLog ("AGENT_ERROR type={0} message={1}" -f $_.Exception.GetType().Name, $safeMessage)
            $state = Read-AgentState
            if ([string]$state.status -eq 'CAPTURED_UPLOAD_PENDING') {
                Write-AgentLog 'UPLOAD_RETRY_PENDING_LOCAL_EVIDENCE_PRESERVED'
            } elseif ([string]$state.status -in @('STAGING','CAPTURING')) {
                $state.status = 'CAPTURE_FAILED_PRESERVED'
                Save-AgentState $state
                Write-AgentLog 'TASK_ERROR_CAPTURE_FAILED_PRESERVED; no automatic retry for an unclassified capture error'
            }
        }

        for ($i = 0; $i -lt $PollSeconds; $i += 5) {
            if (Test-Path -LiteralPath $StopPath -PathType Leaf) { break }
            Start-Sleep -Seconds 5
        }
    }
} catch {
    Write-AgentLog ("AGENT_FATAL type={0} message={1}" -f $_.Exception.GetType().Name, ($_.Exception.Message -replace '[\r\n]+',' '))
    Show-AgentError ("Lucid Snooker 自动测试代理已停止：" + [Environment]::NewLine + $_.Exception.Message)
    throw
} finally {
    if (Test-Path -LiteralPath $PidPath -PathType Leaf) {
        try {
            $storedPid = [int](Get-Content -LiteralPath $PidPath -Raw)
            if ($storedPid -eq $PID) { Remove-Item -LiteralPath $PidPath -Force }
        } catch { }
    }
    try { $Mutex.ReleaseMutex() } catch { }
    $Mutex.Dispose()
}
) {
        throw 'Verified backfill commit SHA is invalid; refusing to complete local task state.'
    }

    if (-not $sameRun) {
        # A stale state path may be repaired only when the persisted attempt
        # number exactly matches the attempt encoded by the verified report
        # directory. Never infer or overwrite a different attempt.
        $runLeaf = Split-Path -Leaf $targetRun
        $attemptMatch = [regex]::Match($runLeaf, '-attempt-([0-9]{2})

function Complete-BackfillEvidence([int]$MaximumCandidates = 5) {
    $completed = 0
    if (-not (Test-Path -LiteralPath $RunsRoot -PathType Container)) {
        return
    }

    $rootItem = Get-Item -LiteralPath $RunsRoot -Force
    if (($rootItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
        throw 'Agent-owned runs root reparse point rejected during evidence backfill.'
    }

    foreach ($candidate in @(Get-ChildItem -LiteralPath $RunsRoot -Directory -Force | Sort-Object LastWriteTime)) {
        if ($completed -ge $MaximumCandidates) {
            break
        }

        try {
            if (($candidate.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
                continue
            }

            $runDirectory = [IO.Path]::GetFullPath($candidate.FullName)
            if ((Split-Path -Parent $runDirectory).TrimEnd('\') -ine $RunsRoot.TrimEnd('\')) {
                continue
            }

            $required = @(
                'manifest.json',
                'ab-stage-manifest.json',
                'A\captures\lucid_visual_capture.png',
                'A\captures\capture-metadata.json',
                'B\captures\lucid_visual_capture.png',
                'B\captures\capture-metadata.json',
                'report\REPORT.md',
                'report\report.json',
                'report\pixel-audit.json'
            )

            $complete = $true
            foreach ($relative in $required) {
                if (-not (Test-Path -LiteralPath (Join-Path $runDirectory $relative) -PathType Leaf)) {
                    $complete = $false
                    break
                }
            }
            if (-not $complete) {
                continue
            }

            $reportData = Get-Content -LiteralPath (Join-Path $runDirectory 'report\report.json') -Raw -Encoding UTF8 | ConvertFrom-Json
            if ([string]$reportData.status -ne 'READY_FOR_VISUAL_REVIEW') {
                continue
            }

            $reportTaskId = [string]$reportData.task.task_id
            if ([string]::IsNullOrWhiteSpace($reportTaskId)) {
                throw "Report task identity is missing for $($candidate.Name)."
            }

            $candidateBaseId = [regex]::Replace([string]$candidate.Name, '-attempt-[0-9]{2}$', '')
            $reportBaseId = [regex]::Replace($reportTaskId, '-attempt-[0-9]{2}$', '')
            if ($candidate.Name -cne $reportTaskId -and $candidateBaseId -cne $reportBaseId) {
                throw "Report task identity does not match run folder $($candidate.Name)."
            }

            $completed++
            Write-AgentLog ("BACKFILL_EVIDENCE_FOUND run={0}" -f $candidate.Name)

            $receiptPath = Join-Path $runDirectory 'report\upload-receipt.json'
            $backfillCommit = ''

            if (Test-Path -LiteralPath $receiptPath -PathType Leaf) {
                $receiptItem = Get-Item -LiteralPath $receiptPath -Force
                if (($receiptItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0 -or
                    $receiptItem.Length -le 0 -or $receiptItem.Length -gt 1048576) {
                    throw "Existing upload receipt for $($candidate.Name) is not a valid regular file."
                }

                $uploadReceipt = Get-Content -LiteralPath $receiptPath -Raw -Encoding UTF8 | ConvertFrom-Json
                $receiptSchema = [string]$uploadReceipt.schema
                $receiptTaskId = [string]$uploadReceipt.task_id
                $receiptRepository = [string]$uploadReceipt.repository
                $receiptBranch = [string]$uploadReceipt.branch
                $backfillCommit = [string]$uploadReceipt.commit_sha
                $reportBlob = [string]$uploadReceipt.verified_report_blob
                $bundleBlob = [string]$uploadReceipt.verified_evidence_bundle_blob

                if ($receiptSchema -cne 'lucid-snooker-upload-receipt-v1' -or
                    $receiptTaskId -cne $reportTaskId -or
                    $receiptRepository -cne $Repository -or
                    $receiptBranch -cne $ToolBranch -or
                    $backfillCommit -notmatch '^[0-9a-f]{40}$' -or
                    $reportBlob -notmatch '^[0-9a-f]{40}$' -or
                    $bundleBlob -notmatch '^[0-9a-f]{40}$') {
                    throw "Existing upload receipt for $($candidate.Name) failed identity or verification checks."
                }

                Write-AgentLog ("BACKFILL_EXISTING_UPLOAD_RECEIPT_VERIFIED run={0} commit={1}" -f $candidate.Name, $backfillCommit)
            } else {
                $bundleZip = Join-Path $runDirectory 'report\evidence-bundle.zip'
                if (-not (Test-Path -LiteralPath $bundleZip -PathType Leaf)) {
                    & $BundleScript -RunDirectory $runDirectory 2>&1 |
                        Tee-Object -FilePath (Join-Path $runDirectory 'agent-bundle.log') -Append
                    if (-not $?) {
                        throw "Backfill evidence bundling failed for $($candidate.Name)."
                    }
                }

                & $UploadScript -RunDirectory $runDirectory 2>&1 |
                    Tee-Object -FilePath (Join-Path $runDirectory 'agent-upload.log') -Append
                if (-not $?) {
                    throw "Backfill evidence upload failed for $($candidate.Name)."
                }

                $uploadLogPath = Join-Path $runDirectory 'agent-upload.log'
                $uploadText = Get-Content -LiteralPath $uploadLogPath -Raw -Encoding UTF8
                $match = [regex]::Match([string]$uploadText, '(?m)^GITHUB_EVIDENCE_COMMIT=([0-9a-f]{40})')
                if (-not $match.Success) {
                    throw "Backfill upload for $($candidate.Name) lacks a verified commit SHA."
                }

                $backfillCommit = $match.Groups[1].Value
                Write-AgentLog ("BACKFILL_EVIDENCE_UPLOADED run={0} commit={1}" -f $candidate.Name, $backfillCommit)
            }

            # Only a validated uploader receipt or a freshly verified upload
            # may promote the matching local attempt to COMPLETED.
            $null = Complete-BackfillState -RunDirectory $runDirectory -ReportTaskId $reportTaskId -CommitSha $backfillCommit
        } catch {
            $safeMessage = ($_.Exception.Message -replace '[\r\n]+', ' ')
            Write-AgentLog ("BACKFILL_EVIDENCE_RETRY_PENDING run={0} error={1}" -f $candidate.Name, $safeMessage)
        }
    }
}

function Invoke-Task($Task, [int]$Attempt = 1) {
    $taskId = [string]$Task.task_id
    if ($Attempt -lt 1 -or $Attempt -gt 8) { throw 'Task attempt number is outside the fixed retry bound.' }
    $runName = $taskId
    if ($Attempt -gt 1) {
        $safeBase = $taskId
        if ($safeBase.Length -gt 60) { $safeBase = $safeBase.Substring(0, 60).TrimEnd('.','-','_') }
        $runName = '{0}-attempt-{1:D2}' -f $safeBase, $Attempt
    }
    $runDirectory = Join-Path $RunsRoot $runName
    if (Test-Path -LiteralPath $runDirectory) {
        throw "Task attempt run directory already exists; refusing overwrite: $runDirectory"
    }

    New-Item -ItemType Directory -Path $runDirectory | Out-Null
    $state = [pscustomobject]@{
        schema = 'lucid-local-agent-state-v1'
        current_task_id = $taskId
        run_attempt = $Attempt
        status = 'STAGING'
        run_directory = $runDirectory
        last_uploaded_commit = ''
        updated_utc = [DateTime]::UtcNow.ToString('o')
    }
    Save-AgentState $state
    Write-AgentLog ("TASK_ACCEPTED task_id={0} attempt={1} stage={2} A={3} B={4}" -f $taskId, $Attempt, [int]$Task.stage, $Task.a_commit, $Task.b_commit)

    $instructionsUrl = "https://raw.githubusercontent.com/$Repository/visual/broadcast-ultra/$($Task.instructions_path)"
    $instructionResponse = Invoke-WebRequest -UseBasicParsing -Uri $instructionsUrl -TimeoutSec 30
    $instructionText = [string]$instructionResponse.Content
    if (-not $instructionText.Contains([string]$Task.a_commit) -or -not $instructionText.Contains([string]$Task.b_commit)) {
        throw 'Task instruction document does not contain the exact queued A/B commit pair.'
    }
    $Task | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $runDirectory 'task-manifest.json') -Encoding UTF8
    Set-Content -LiteralPath (Join-Path $runDirectory 'task-instructions.md') -Value $instructionText -Encoding UTF8

    Write-AgentLog 'STAGING_A_B_SOURCE'
    & $StageScript -RunDirectory $runDirectory -CommitA ([string]$Task.a_commit) -CommitB ([string]$Task.b_commit) 2>&1 |
        Tee-Object -FilePath (Join-Path $runDirectory 'agent-staging.log') -Append
    if (-not $?) { throw 'A/B immutable source staging failed.' }
    if (Test-Path -LiteralPath $StopPath -PathType Leaf) {
        $state.status = 'STOPPED_BEFORE_CAPTURE'
        Save-AgentState $state
        Write-AgentLog 'STOP_REQUESTED_AFTER_STAGING; capture was not launched'
        return
    }

    $state.status = 'CAPTURING'
    Save-AgentState $state
    Write-AgentLog 'STARTING_LOCAL_AB_CAPTURE'

    $ps51 = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
    if (-not (Test-Path -LiteralPath $ps51 -PathType Leaf)) { throw 'Windows PowerShell 5.1 executable is unavailable.' }
    $stdout = Join-Path $runDirectory 'agent-capture.stdout.log'
    $stderr = Join-Path $runDirectory 'agent-capture.stderr.log'
    $arguments = @(
        '-NoProfile',
        '-ExecutionPolicy Bypass',
        '-File "' + $CaptureScript + '"',
        '-RunDirectory "' + $runDirectory + '"',
        '-Stage ' + [string][int]$Task.stage,
        '-ConfirmNonGamingSession'
    ) -join ' '
    $child = Start-Process -FilePath $ps51 -ArgumentList $arguments -PassThru -WindowStyle Hidden -RedirectStandardOutput $stdout -RedirectStandardError $stderr
    $stopSent = $false
    while ($true) {
        $child.Refresh()
        if ($child.HasExited) { break }
        if ((Test-Path -LiteralPath $StopPath -PathType Leaf) -and -not $stopSent) {
            $stopMarker = Join-Path $Root 'stop-run.request'
            if (-not (Test-Path -LiteralPath $stopMarker)) {
                Set-Content -LiteralPath $stopMarker -Value 'stop-current-agent-run' -Encoding ASCII
            }
            $stopSent = $true
            Write-AgentLog 'STOP_REQUEST_FORWARDED_TO_EXACT_AB_RUNNER'
        }
        Start-Sleep -Seconds 2
    }
    # WaitForExit synchronizes the Process object's final exit-code state.
    $child.WaitForExit()
    $child.Refresh()
    $exitCode = $null
    try {
        $exitCode = [int]$child.ExitCode
    } catch {
        Write-AgentLog ("CAPTURE_EXIT_CODE_READ_FAILED type={0} message={1}" -f $_.Exception.GetType().Name, ($_.Exception.Message -replace '[\r\n]+',' '))
    }
    if (Test-Path -LiteralPath $stdout) {
        Get-Content -LiteralPath $stdout -Tail 3000 -ErrorAction SilentlyContinue | Add-Content -LiteralPath (Join-Path $runDirectory 'agent-capture.log') -Encoding UTF8
    }
    if (Test-Path -LiteralPath $stderr) {
        Get-Content -LiteralPath $stderr -Tail 3000 -ErrorAction SilentlyContinue | Add-Content -LiteralPath (Join-Path $runDirectory 'agent-capture.log') -Encoding UTF8
    }

    $reportPath = Join-Path $runDirectory 'report\REPORT.md'
    $reportJsonPath = Join-Path $runDirectory 'report\report.json'
    $pixelAuditPath = Join-Path $runDirectory 'report\pixel-audit.json'
    if ($null -eq $exitCode) {
        # A missing process exit code may be recovered only from the full set of
        # independently generated capture, metadata, pixel-audit and report artifacts.
        $verifiedPostconditions = (Test-Path -LiteralPath $reportPath -PathType Leaf) -and
            (Test-Path -LiteralPath $reportJsonPath -PathType Leaf) -and
            (Test-Path -LiteralPath $pixelAuditPath -PathType Leaf)
        if ($verifiedPostconditions) {
            try {
                $reportData = Get-Content -LiteralPath $reportJsonPath -Raw -Encoding UTF8 | ConvertFrom-Json
                $verifiedPostconditions = ([string]$reportData.status -eq 'READY_FOR_VISUAL_REVIEW' -and
                    [int]$reportData.capture_summary.paired_count -ge 1)
                foreach ($side in @('A','B')) {
                    $captureImage = Join-Path $runDirectory ($side + '\captures\lucid_visual_capture.png')
                    $captureMetaPath = Join-Path $runDirectory ($side + '\captures\capture-metadata.json')
                    if (-not (Test-Path -LiteralPath $captureImage -PathType Leaf) -or
                        -not (Test-Path -LiteralPath $captureMetaPath -PathType Leaf)) {
                        $verifiedPostconditions = $false
                        break
                    }
                    $captureMeta = Get-Content -LiteralPath $captureMetaPath -Raw -Encoding UTF8 | ConvertFrom-Json
                    if ([int]$captureMeta.width -ne 1920 -or [int]$captureMeta.height -ne 1080 -or
                        @($captureMeta.performance_samples).Count -ne 120 -or
                        @($captureMeta.ball_regions).Count -ne 22) {
                        $verifiedPostconditions = $false
                        break
                    }
                }
            } catch {
                $verifiedPostconditions = $false
            }
        }
        if ($verifiedPostconditions) {
            $exitCode = 0
            Write-AgentLog 'CAPTURE_EXIT_CODE_RECOVERED_FROM_VERIFIED_ARTIFACTS'
        } else {
            throw 'Capture child exit code was unavailable and the required A/B evidence postconditions did not pass.'
        }
    }

    if ($exitCode -ne 0) {
        $state.status = if ($exitCode -eq 10) { 'DEFERRED_GAME_RUNNING' } elseif ($exitCode -eq 11) { 'PAUSED_BY_USER' } elseif ($exitCode -eq 12) { 'STOPPED_BY_USER' } else { 'CAPTURE_FAILED_PRESERVED' }
        Save-AgentState $state
        Write-AgentLog ("CAPTURE_NOT_COMPLETE task_id={0} attempt={1} exit_code={2}; run preserved" -f $taskId, $Attempt, $exitCode)
        return
    }

    if (-not (Test-Path -LiteralPath $reportPath -PathType Leaf)) {
        throw 'Capture runner returned success without a completed report.'
    }
    $state.status = 'CAPTURED_UPLOAD_PENDING'
    Save-AgentState $state
    Write-AgentLog 'CAPTURE_COMPLETE_BUILDING_EVIDENCE_BUNDLE'
    if (Test-Path -LiteralPath $LogPath -PathType Leaf) {
        Copy-Item -LiteralPath $LogPath -Destination (Join-Path $runDirectory 'agent-local.log')
    }

    & $BundleScript -RunDirectory $runDirectory 2>&1 |
        Tee-Object -FilePath (Join-Path $runDirectory 'agent-bundle.log') -Append
    if (-not $?) { throw 'Evidence bundle creation failed; capture files are preserved for upload retry.' }

    Write-AgentLog 'UPLOADING_EVIDENCE_TO_GITHUB'
    & $UploadScript -RunDirectory $runDirectory 2>&1 |
        Tee-Object -FilePath (Join-Path $runDirectory 'agent-upload.log') -Append
    if (-not $?) { throw 'GitHub evidence upload failed; completed local evidence is preserved for upload retry.' }

    $uploadText = Get-Content -LiteralPath (Join-Path $runDirectory 'agent-upload.log') -Raw -ErrorAction SilentlyContinue
    $commitMatch = [regex]::Match([string]$uploadText, '(?m)^GITHUB_EVIDENCE_COMMIT=([0-9a-f]{40})')
    if (-not $commitMatch.Success) { throw 'GitHub uploader did not emit a verified evidence commit SHA.' }
    $state.status = 'COMPLETED'
    $state.last_uploaded_commit = $commitMatch.Groups[1].Value
    Save-AgentState $state
    Write-AgentLog ("TASK_COMPLETED_AND_UPLOADED task_id={0} attempt={1} commit={2}" -f $taskId, $Attempt, $state.last_uploaded_commit)
}

try {
    if (-not $Mutex.WaitOne(0)) { exit 0 }
    New-Item -ItemType Directory -Force -Path $V03Root, $RunsRoot | Out-Null
    if (Test-Path -LiteralPath $StopPath) { Remove-Item -LiteralPath $StopPath -Force }
    if (Test-Path -LiteralPath (Join-Path $Root 'stop-run.request')) { Remove-Item -LiteralPath (Join-Path $Root 'stop-run.request') -Force }

    foreach ($required in @($StageScript,$CaptureScript,$BundleScript,$UploadScript)) {
        if (-not (Test-Path -LiteralPath $required -PathType Leaf)) { throw "Required V0.3 module is missing: $required" }
    }

    Write-AgentLog 'AGENT_START mode=AUTOMATED_VISUAL_AB_POLL_UPLOAD poll_seconds=60'
    Set-Content -LiteralPath $PidPath -Value ([string]$PID) -Encoding ASCII
    $token = Get-GitHubToken
    if ([string]::IsNullOrWhiteSpace($token)) {
        $nl = [Environment]::NewLine
        $message = '尚未找到本机 GitHub 授权。请先完成一次性授权：' + $nl + $nl +
            '若安装了 Git Credential Manager，可运行：' + $nl + 'git credential-manager github login' + $nl + $nl +
            '或者使用 GitHub CLI：' + $nl + 'gh auth login -h github.com -s repo' + $nl + $nl +
            '授权只保存在当前 Windows 用户的凭据管理器中，不会写入项目、脚本或日志。授权完成后重新启动代理。'
        Write-AgentLog 'AGENT_STOP reason=GITHUB_AUTH_REQUIRED'
        Show-AgentError $message
        exit 20
    }
    if (-not (Test-GitHubReadAccess $token)) {
        Write-AgentLog 'AGENT_STOP reason=GITHUB_REPOSITORY_AUTH_FAILED'
        Show-AgentError 'GitHub 凭据无法读取 Lucid Snooker 仓库。请检查是否已授权正确的 GitHub 账户。'
        exit 21
    }
    $token = $null
    Write-AgentLog 'GITHUB_AUTH_READ_CHECK_OK'

    $state = Read-AgentState
    if ([string]$state.status -eq 'CAPTURED_UPLOAD_PENDING') {
        Write-AgentLog ("RESUMING_UPLOAD_ONLY task_id={0}; upload will retry in the main loop" -f $state.current_task_id)
    } elseif ([string]$state.status -in @('STAGING','CAPTURING')) {
        $state.status = 'INTERRUPTED_PRESERVED'
        Save-AgentState $state
        Write-AgentLog 'PREVIOUS_RUN_INTERRUPTED; preserved old attempt and will retry in a new attempt folder'
    }

    Write-AgentLog 'SCANNING_COMPLETED_LEGACY_RUNS_FOR_AUTOMATIC_EVIDENCE_BACKFILL'
    Complete-BackfillEvidence -MaximumCandidates 5

    $pollCount = 0
    while ($true) {
        if (Test-Path -LiteralPath $StopPath -PathType Leaf) {
            Write-AgentLog 'AGENT_STOP requested_by_user'
            break
        }
        if (Test-Path -LiteralPath $PausePath) {
            $pauseItem = Get-Item -LiteralPath $PausePath -Force
            if ($pauseItem.PSIsContainer -or (($pauseItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0)) {
                throw 'Pause marker is not a regular file.'
            }
            $pausedState = Read-AgentState
            if ([string]$pausedState.status -in @('STAGING','CAPTURING','DEFERRED_GAME_RUNNING')) {
                $pausedState.status = 'PAUSED_BY_USER'
                Save-AgentState $pausedState
                Write-AgentLog 'AGENT_PAUSED_BY_USER; queue polling and new attempts suspended'
            }
            # Preserve COMPLETED and CAPTURED_UPLOAD_PENDING states while paused.
            Start-Sleep -Seconds 5
            continue
        }

        try {
            $state = Read-AgentState
            if ([string]$state.status -eq 'CAPTURED_UPLOAD_PENDING') {
                Complete-PendingUpload $state
            }

            $pollCount++
            if (($pollCount % 5) -eq 0) {
                Complete-BackfillEvidence -MaximumCandidates 5
            }

            $task = Get-QueueManifest
            if ([string]$task.status -eq 'queued') {
                if (-not (Test-QueueManifest $task)) {
                    Write-AgentLog 'TASK_REJECTED reason=queue_manifest_validation_failed'
                } else {
                    $state = Read-AgentState
                    if ([string]$state.current_task_id -eq [string]$task.task_id) {
                        $localStatus = [string]$state.status
                        if ($localStatus -eq 'COMPLETED') {
                            Write-AgentLog ("TASK_ALREADY_COMPLETED task_id={0}" -f $task.task_id)
                        } elseif ($localStatus -in @('DEFERRED_GAME_RUNNING','PAUSED_BY_USER','STOPPED_BY_USER','STOPPED_BEFORE_CAPTURE','INTERRUPTED_PRESERVED')) {
                            if (Test-GameRunning) {
                                Write-AgentLog ("TASK_RETRY_DEFERRED_GAME_RUNNING task_id={0} status={1}" -f $task.task_id, $localStatus)
                            } else {
                                $nextAttempt = 1
                                if ($state.PSObject.Properties.Name -contains 'run_attempt') {
                                    $nextAttempt = [int]$state.run_attempt + 1
                                }
                                if ($nextAttempt -gt 8) {
                                    $state.status = 'RETRY_LIMIT_REACHED'
                                    Save-AgentState $state
                                    Write-AgentLog ("TASK_RETRY_LIMIT_REACHED task_id={0}; old attempts preserved" -f $task.task_id)
                                } else {
                                    Write-AgentLog ("TASK_RETRY_START task_id={0} attempt={1} after={2}" -f $task.task_id, $nextAttempt, $localStatus)
                                    Invoke-Task -Task $task -Attempt $nextAttempt
                                }
                            }
                        } else {
                            Write-AgentLog ("TASK_NOT_REPEATED task_id={0} local_status={1}" -f $task.task_id, $localStatus)
                        }
                    } elseif ([string]$state.status -in @('CAPTURING','STAGING','CAPTURED_UPLOAD_PENDING')) {
                        Write-AgentLog ("TASK_WAITING_FOR_PREVIOUS_RUN task_id={0} status={1}" -f $state.current_task_id, $state.status)
                    } else {
                        if (Test-GameRunning) {
                            Write-AgentLog 'TASK_DEFERRED_GAME_OR_GODOT_RUNNING; will recheck on next poll'
                        } else {
                            Invoke-Task -Task $task -Attempt 1
                        }
                    }
                }
            }
        } catch {
            $safeMessage = ($_.Exception.Message -replace '[\r\n]+',' ')
            Write-AgentLog ("AGENT_ERROR type={0} message={1}" -f $_.Exception.GetType().Name, $safeMessage)
            $state = Read-AgentState
            if ([string]$state.status -eq 'CAPTURED_UPLOAD_PENDING') {
                Write-AgentLog 'UPLOAD_RETRY_PENDING_LOCAL_EVIDENCE_PRESERVED'
            } elseif ([string]$state.status -in @('STAGING','CAPTURING')) {
                $state.status = 'CAPTURE_FAILED_PRESERVED'
                Save-AgentState $state
                Write-AgentLog 'TASK_ERROR_CAPTURE_FAILED_PRESERVED; no automatic retry for an unclassified capture error'
            }
        }

        for ($i = 0; $i -lt $PollSeconds; $i += 5) {
            if (Test-Path -LiteralPath $StopPath -PathType Leaf) { break }
            Start-Sleep -Seconds 5
        }
    }
} catch {
    Write-AgentLog ("AGENT_FATAL type={0} message={1}" -f $_.Exception.GetType().Name, ($_.Exception.Message -replace '[\r\n]+',' '))
    Show-AgentError ("Lucid Snooker 自动测试代理已停止：" + [Environment]::NewLine + $_.Exception.Message)
    throw
} finally {
    if (Test-Path -LiteralPath $PidPath -PathType Leaf) {
        try {
            $storedPid = [int](Get-Content -LiteralPath $PidPath -Raw)
            if ($storedPid -eq $PID) { Remove-Item -LiteralPath $PidPath -Force }
        } catch { }
    }
    try { $Mutex.ReleaseMutex() } catch { }
    $Mutex.Dispose()
}
)
        $runAttempt = 1
        if ($attemptMatch.Success) { $runAttempt = [int]$attemptMatch.Groups[1].Value }
        $stateAttempt = 0
        if ($currentState.PSObject.Properties.Name -contains 'run_attempt') {
            try { $stateAttempt = [int]$currentState.run_attempt } catch { $stateAttempt = 0 }
        }
        if (-not $stateTaskIdIsBase -or $stateAttempt -ne $runAttempt) {
            Write-AgentLog ("BACKFILL_STATE_RECOVERY_SKIPPED_REASON=RUN_DIRECTORY_MISMATCH state_run={0} report_run={1} state_attempt={2} report_attempt={3}" -f $currentRun, $targetRun, $stateAttempt, $runAttempt)
            return $false
        }
        $currentState.run_directory = $targetRun
        Write-AgentLog ("BACKFILL_STATE_RECOVERY_RUN_PATH_RECONCILED task_id={0} attempt={1}" -f $stateTaskId, $runAttempt)
    }

    $currentState.status = 'COMPLETED'
    $currentState.last_uploaded_commit = $CommitSha
    Save-AgentState $currentState
    Write-AgentLog ("CURRENT_TASK_COMPLETED_FROM_VERIFIED_BACKFILL task_id={0} commit={1}" -f $currentState.current_task_id, $CommitSha)
    return $true
}

function Complete-BackfillEvidence([int]$MaximumCandidates = 5) {
    $completed = 0
    if (-not (Test-Path -LiteralPath $RunsRoot -PathType Container)) {
        return
    }

    $rootItem = Get-Item -LiteralPath $RunsRoot -Force
    if (($rootItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
        throw 'Agent-owned runs root reparse point rejected during evidence backfill.'
    }

    foreach ($candidate in @(Get-ChildItem -LiteralPath $RunsRoot -Directory -Force | Sort-Object LastWriteTime)) {
        if ($completed -ge $MaximumCandidates) {
            break
        }

        try {
            if (($candidate.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
                continue
            }

            $runDirectory = [IO.Path]::GetFullPath($candidate.FullName)
            if ((Split-Path -Parent $runDirectory).TrimEnd('\') -ine $RunsRoot.TrimEnd('\')) {
                continue
            }

            $required = @(
                'manifest.json',
                'ab-stage-manifest.json',
                'A\captures\lucid_visual_capture.png',
                'A\captures\capture-metadata.json',
                'B\captures\lucid_visual_capture.png',
                'B\captures\capture-metadata.json',
                'report\REPORT.md',
                'report\report.json',
                'report\pixel-audit.json'
            )

            $complete = $true
            foreach ($relative in $required) {
                if (-not (Test-Path -LiteralPath (Join-Path $runDirectory $relative) -PathType Leaf)) {
                    $complete = $false
                    break
                }
            }
            if (-not $complete) {
                continue
            }

            $reportData = Get-Content -LiteralPath (Join-Path $runDirectory 'report\report.json') -Raw -Encoding UTF8 | ConvertFrom-Json
            if ([string]$reportData.status -ne 'READY_FOR_VISUAL_REVIEW') {
                continue
            }

            $reportTaskId = [string]$reportData.task.task_id
            if ([string]::IsNullOrWhiteSpace($reportTaskId)) {
                throw "Report task identity is missing for $($candidate.Name)."
            }

            $candidateBaseId = [regex]::Replace([string]$candidate.Name, '-attempt-[0-9]{2}$', '')
            $reportBaseId = [regex]::Replace($reportTaskId, '-attempt-[0-9]{2}$', '')
            if ($candidate.Name -cne $reportTaskId -and $candidateBaseId -cne $reportBaseId) {
                throw "Report task identity does not match run folder $($candidate.Name)."
            }

            $completed++
            Write-AgentLog ("BACKFILL_EVIDENCE_FOUND run={0}" -f $candidate.Name)

            $receiptPath = Join-Path $runDirectory 'report\upload-receipt.json'
            $backfillCommit = ''

            if (Test-Path -LiteralPath $receiptPath -PathType Leaf) {
                $receiptItem = Get-Item -LiteralPath $receiptPath -Force
                if (($receiptItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0 -or
                    $receiptItem.Length -le 0 -or $receiptItem.Length -gt 1048576) {
                    throw "Existing upload receipt for $($candidate.Name) is not a valid regular file."
                }

                $uploadReceipt = Get-Content -LiteralPath $receiptPath -Raw -Encoding UTF8 | ConvertFrom-Json
                $receiptSchema = [string]$uploadReceipt.schema
                $receiptTaskId = [string]$uploadReceipt.task_id
                $receiptRepository = [string]$uploadReceipt.repository
                $receiptBranch = [string]$uploadReceipt.branch
                $backfillCommit = [string]$uploadReceipt.commit_sha
                $reportBlob = [string]$uploadReceipt.verified_report_blob
                $bundleBlob = [string]$uploadReceipt.verified_evidence_bundle_blob

                if ($receiptSchema -cne 'lucid-snooker-upload-receipt-v1' -or
                    $receiptTaskId -cne $reportTaskId -or
                    $receiptRepository -cne $Repository -or
                    $receiptBranch -cne $ToolBranch -or
                    $backfillCommit -notmatch '^[0-9a-f]{40}$' -or
                    $reportBlob -notmatch '^[0-9a-f]{40}$' -or
                    $bundleBlob -notmatch '^[0-9a-f]{40}$') {
                    throw "Existing upload receipt for $($candidate.Name) failed identity or verification checks."
                }

                Write-AgentLog ("BACKFILL_EXISTING_UPLOAD_RECEIPT_VERIFIED run={0} commit={1}" -f $candidate.Name, $backfillCommit)
            } else {
                $bundleZip = Join-Path $runDirectory 'report\evidence-bundle.zip'
                if (-not (Test-Path -LiteralPath $bundleZip -PathType Leaf)) {
                    & $BundleScript -RunDirectory $runDirectory 2>&1 |
                        Tee-Object -FilePath (Join-Path $runDirectory 'agent-bundle.log') -Append
                    if (-not $?) {
                        throw "Backfill evidence bundling failed for $($candidate.Name)."
                    }
                }

                & $UploadScript -RunDirectory $runDirectory 2>&1 |
                    Tee-Object -FilePath (Join-Path $runDirectory 'agent-upload.log') -Append
                if (-not $?) {
                    throw "Backfill evidence upload failed for $($candidate.Name)."
                }

                $uploadLogPath = Join-Path $runDirectory 'agent-upload.log'
                $uploadText = Get-Content -LiteralPath $uploadLogPath -Raw -Encoding UTF8
                $match = [regex]::Match([string]$uploadText, '(?m)^GITHUB_EVIDENCE_COMMIT=([0-9a-f]{40})')
                if (-not $match.Success) {
                    throw "Backfill upload for $($candidate.Name) lacks a verified commit SHA."
                }

                $backfillCommit = $match.Groups[1].Value
                Write-AgentLog ("BACKFILL_EVIDENCE_UPLOADED run={0} commit={1}" -f $candidate.Name, $backfillCommit)
            }

            # Only a validated uploader receipt or a freshly verified upload
            # may promote the matching local attempt to COMPLETED.
            $null = Complete-BackfillState -RunDirectory $runDirectory -ReportTaskId $reportTaskId -CommitSha $backfillCommit
        } catch {
            $safeMessage = ($_.Exception.Message -replace '[\r\n]+', ' ')
            Write-AgentLog ("BACKFILL_EVIDENCE_RETRY_PENDING run={0} error={1}" -f $candidate.Name, $safeMessage)
        }
    }
}

function Invoke-Task($Task, [int]$Attempt = 1) {
    $taskId = [string]$Task.task_id
    if ($Attempt -lt 1 -or $Attempt -gt 8) { throw 'Task attempt number is outside the fixed retry bound.' }
    $runName = $taskId
    if ($Attempt -gt 1) {
        $safeBase = $taskId
        if ($safeBase.Length -gt 60) { $safeBase = $safeBase.Substring(0, 60).TrimEnd('.','-','_') }
        $runName = '{0}-attempt-{1:D2}' -f $safeBase, $Attempt
    }
    $runDirectory = Join-Path $RunsRoot $runName
    if (Test-Path -LiteralPath $runDirectory) {
        throw "Task attempt run directory already exists; refusing overwrite: $runDirectory"
    }

    New-Item -ItemType Directory -Path $runDirectory | Out-Null
    $state = [pscustomobject]@{
        schema = 'lucid-local-agent-state-v1'
        current_task_id = $taskId
        run_attempt = $Attempt
        status = 'STAGING'
        run_directory = $runDirectory
        last_uploaded_commit = ''
        updated_utc = [DateTime]::UtcNow.ToString('o')
    }
    Save-AgentState $state
    Write-AgentLog ("TASK_ACCEPTED task_id={0} attempt={1} stage={2} A={3} B={4}" -f $taskId, $Attempt, [int]$Task.stage, $Task.a_commit, $Task.b_commit)

    $instructionsUrl = "https://raw.githubusercontent.com/$Repository/visual/broadcast-ultra/$($Task.instructions_path)"
    $instructionResponse = Invoke-WebRequest -UseBasicParsing -Uri $instructionsUrl -TimeoutSec 30
    $instructionText = [string]$instructionResponse.Content
    if (-not $instructionText.Contains([string]$Task.a_commit) -or -not $instructionText.Contains([string]$Task.b_commit)) {
        throw 'Task instruction document does not contain the exact queued A/B commit pair.'
    }
    $Task | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $runDirectory 'task-manifest.json') -Encoding UTF8
    Set-Content -LiteralPath (Join-Path $runDirectory 'task-instructions.md') -Value $instructionText -Encoding UTF8

    Write-AgentLog 'STAGING_A_B_SOURCE'
    & $StageScript -RunDirectory $runDirectory -CommitA ([string]$Task.a_commit) -CommitB ([string]$Task.b_commit) 2>&1 |
        Tee-Object -FilePath (Join-Path $runDirectory 'agent-staging.log') -Append
    if (-not $?) { throw 'A/B immutable source staging failed.' }
    if (Test-Path -LiteralPath $StopPath -PathType Leaf) {
        $state.status = 'STOPPED_BEFORE_CAPTURE'
        Save-AgentState $state
        Write-AgentLog 'STOP_REQUESTED_AFTER_STAGING; capture was not launched'
        return
    }

    $state.status = 'CAPTURING'
    Save-AgentState $state
    Write-AgentLog 'STARTING_LOCAL_AB_CAPTURE'

    $ps51 = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
    if (-not (Test-Path -LiteralPath $ps51 -PathType Leaf)) { throw 'Windows PowerShell 5.1 executable is unavailable.' }
    $stdout = Join-Path $runDirectory 'agent-capture.stdout.log'
    $stderr = Join-Path $runDirectory 'agent-capture.stderr.log'
    $arguments = @(
        '-NoProfile',
        '-ExecutionPolicy Bypass',
        '-File "' + $CaptureScript + '"',
        '-RunDirectory "' + $runDirectory + '"',
        '-Stage ' + [string][int]$Task.stage,
        '-ConfirmNonGamingSession'
    ) -join ' '
    $child = Start-Process -FilePath $ps51 -ArgumentList $arguments -PassThru -WindowStyle Hidden -RedirectStandardOutput $stdout -RedirectStandardError $stderr
    $stopSent = $false
    while ($true) {
        $child.Refresh()
        if ($child.HasExited) { break }
        if ((Test-Path -LiteralPath $StopPath -PathType Leaf) -and -not $stopSent) {
            $stopMarker = Join-Path $Root 'stop-run.request'
            if (-not (Test-Path -LiteralPath $stopMarker)) {
                Set-Content -LiteralPath $stopMarker -Value 'stop-current-agent-run' -Encoding ASCII
            }
            $stopSent = $true
            Write-AgentLog 'STOP_REQUEST_FORWARDED_TO_EXACT_AB_RUNNER'
        }
        Start-Sleep -Seconds 2
    }
    # WaitForExit synchronizes the Process object's final exit-code state.
    $child.WaitForExit()
    $child.Refresh()
    $exitCode = $null
    try {
        $exitCode = [int]$child.ExitCode
    } catch {
        Write-AgentLog ("CAPTURE_EXIT_CODE_READ_FAILED type={0} message={1}" -f $_.Exception.GetType().Name, ($_.Exception.Message -replace '[\r\n]+',' '))
    }
    if (Test-Path -LiteralPath $stdout) {
        Get-Content -LiteralPath $stdout -Tail 3000 -ErrorAction SilentlyContinue | Add-Content -LiteralPath (Join-Path $runDirectory 'agent-capture.log') -Encoding UTF8
    }
    if (Test-Path -LiteralPath $stderr) {
        Get-Content -LiteralPath $stderr -Tail 3000 -ErrorAction SilentlyContinue | Add-Content -LiteralPath (Join-Path $runDirectory 'agent-capture.log') -Encoding UTF8
    }

    $reportPath = Join-Path $runDirectory 'report\REPORT.md'
    $reportJsonPath = Join-Path $runDirectory 'report\report.json'
    $pixelAuditPath = Join-Path $runDirectory 'report\pixel-audit.json'
    if ($null -eq $exitCode) {
        # A missing process exit code may be recovered only from the full set of
        # independently generated capture, metadata, pixel-audit and report artifacts.
        $verifiedPostconditions = (Test-Path -LiteralPath $reportPath -PathType Leaf) -and
            (Test-Path -LiteralPath $reportJsonPath -PathType Leaf) -and
            (Test-Path -LiteralPath $pixelAuditPath -PathType Leaf)
        if ($verifiedPostconditions) {
            try {
                $reportData = Get-Content -LiteralPath $reportJsonPath -Raw -Encoding UTF8 | ConvertFrom-Json
                $verifiedPostconditions = ([string]$reportData.status -eq 'READY_FOR_VISUAL_REVIEW' -and
                    [int]$reportData.capture_summary.paired_count -ge 1)
                foreach ($side in @('A','B')) {
                    $captureImage = Join-Path $runDirectory ($side + '\captures\lucid_visual_capture.png')
                    $captureMetaPath = Join-Path $runDirectory ($side + '\captures\capture-metadata.json')
                    if (-not (Test-Path -LiteralPath $captureImage -PathType Leaf) -or
                        -not (Test-Path -LiteralPath $captureMetaPath -PathType Leaf)) {
                        $verifiedPostconditions = $false
                        break
                    }
                    $captureMeta = Get-Content -LiteralPath $captureMetaPath -Raw -Encoding UTF8 | ConvertFrom-Json
                    if ([int]$captureMeta.width -ne 1920 -or [int]$captureMeta.height -ne 1080 -or
                        @($captureMeta.performance_samples).Count -ne 120 -or
                        @($captureMeta.ball_regions).Count -ne 22) {
                        $verifiedPostconditions = $false
                        break
                    }
                }
            } catch {
                $verifiedPostconditions = $false
            }
        }
        if ($verifiedPostconditions) {
            $exitCode = 0
            Write-AgentLog 'CAPTURE_EXIT_CODE_RECOVERED_FROM_VERIFIED_ARTIFACTS'
        } else {
            throw 'Capture child exit code was unavailable and the required A/B evidence postconditions did not pass.'
        }
    }

    if ($exitCode -ne 0) {
        $state.status = if ($exitCode -eq 10) { 'DEFERRED_GAME_RUNNING' } elseif ($exitCode -eq 11) { 'PAUSED_BY_USER' } elseif ($exitCode -eq 12) { 'STOPPED_BY_USER' } else { 'CAPTURE_FAILED_PRESERVED' }
        Save-AgentState $state
        Write-AgentLog ("CAPTURE_NOT_COMPLETE task_id={0} attempt={1} exit_code={2}; run preserved" -f $taskId, $Attempt, $exitCode)
        return
    }

    if (-not (Test-Path -LiteralPath $reportPath -PathType Leaf)) {
        throw 'Capture runner returned success without a completed report.'
    }
    $state.status = 'CAPTURED_UPLOAD_PENDING'
    Save-AgentState $state
    Write-AgentLog 'CAPTURE_COMPLETE_BUILDING_EVIDENCE_BUNDLE'
    if (Test-Path -LiteralPath $LogPath -PathType Leaf) {
        Copy-Item -LiteralPath $LogPath -Destination (Join-Path $runDirectory 'agent-local.log')
    }

    & $BundleScript -RunDirectory $runDirectory 2>&1 |
        Tee-Object -FilePath (Join-Path $runDirectory 'agent-bundle.log') -Append
    if (-not $?) { throw 'Evidence bundle creation failed; capture files are preserved for upload retry.' }

    Write-AgentLog 'UPLOADING_EVIDENCE_TO_GITHUB'
    & $UploadScript -RunDirectory $runDirectory 2>&1 |
        Tee-Object -FilePath (Join-Path $runDirectory 'agent-upload.log') -Append
    if (-not $?) { throw 'GitHub evidence upload failed; completed local evidence is preserved for upload retry.' }

    $uploadText = Get-Content -LiteralPath (Join-Path $runDirectory 'agent-upload.log') -Raw -ErrorAction SilentlyContinue
    $commitMatch = [regex]::Match([string]$uploadText, '(?m)^GITHUB_EVIDENCE_COMMIT=([0-9a-f]{40})')
    if (-not $commitMatch.Success) { throw 'GitHub uploader did not emit a verified evidence commit SHA.' }
    $state.status = 'COMPLETED'
    $state.last_uploaded_commit = $commitMatch.Groups[1].Value
    Save-AgentState $state
    Write-AgentLog ("TASK_COMPLETED_AND_UPLOADED task_id={0} attempt={1} commit={2}" -f $taskId, $Attempt, $state.last_uploaded_commit)
}

try {
    if (-not $Mutex.WaitOne(0)) { exit 0 }
    New-Item -ItemType Directory -Force -Path $V03Root, $RunsRoot | Out-Null
    if (Test-Path -LiteralPath $StopPath) { Remove-Item -LiteralPath $StopPath -Force }
    if (Test-Path -LiteralPath (Join-Path $Root 'stop-run.request')) { Remove-Item -LiteralPath (Join-Path $Root 'stop-run.request') -Force }

    foreach ($required in @($StageScript,$CaptureScript,$BundleScript,$UploadScript)) {
        if (-not (Test-Path -LiteralPath $required -PathType Leaf)) { throw "Required V0.3 module is missing: $required" }
    }

    Write-AgentLog 'AGENT_START mode=AUTOMATED_VISUAL_AB_POLL_UPLOAD poll_seconds=60'
    Set-Content -LiteralPath $PidPath -Value ([string]$PID) -Encoding ASCII
    $token = Get-GitHubToken
    if ([string]::IsNullOrWhiteSpace($token)) {
        $nl = [Environment]::NewLine
        $message = '尚未找到本机 GitHub 授权。请先完成一次性授权：' + $nl + $nl +
            '若安装了 Git Credential Manager，可运行：' + $nl + 'git credential-manager github login' + $nl + $nl +
            '或者使用 GitHub CLI：' + $nl + 'gh auth login -h github.com -s repo' + $nl + $nl +
            '授权只保存在当前 Windows 用户的凭据管理器中，不会写入项目、脚本或日志。授权完成后重新启动代理。'
        Write-AgentLog 'AGENT_STOP reason=GITHUB_AUTH_REQUIRED'
        Show-AgentError $message
        exit 20
    }
    if (-not (Test-GitHubReadAccess $token)) {
        Write-AgentLog 'AGENT_STOP reason=GITHUB_REPOSITORY_AUTH_FAILED'
        Show-AgentError 'GitHub 凭据无法读取 Lucid Snooker 仓库。请检查是否已授权正确的 GitHub 账户。'
        exit 21
    }
    $token = $null
    Write-AgentLog 'GITHUB_AUTH_READ_CHECK_OK'

    $state = Read-AgentState
    if ([string]$state.status -eq 'CAPTURED_UPLOAD_PENDING') {
        Write-AgentLog ("RESUMING_UPLOAD_ONLY task_id={0}; upload will retry in the main loop" -f $state.current_task_id)
    } elseif ([string]$state.status -in @('STAGING','CAPTURING')) {
        $state.status = 'INTERRUPTED_PRESERVED'
        Save-AgentState $state
        Write-AgentLog 'PREVIOUS_RUN_INTERRUPTED; preserved old attempt and will retry in a new attempt folder'
    }

    Write-AgentLog 'SCANNING_COMPLETED_LEGACY_RUNS_FOR_AUTOMATIC_EVIDENCE_BACKFILL'
    Complete-BackfillEvidence -MaximumCandidates 5

    $pollCount = 0
    while ($true) {
        if (Test-Path -LiteralPath $StopPath -PathType Leaf) {
            Write-AgentLog 'AGENT_STOP requested_by_user'
            break
        }
        if (Test-Path -LiteralPath $PausePath) {
            $pauseItem = Get-Item -LiteralPath $PausePath -Force
            if ($pauseItem.PSIsContainer -or (($pauseItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0)) {
                throw 'Pause marker is not a regular file.'
            }
            $pausedState = Read-AgentState
            if ([string]$pausedState.status -in @('STAGING','CAPTURING','DEFERRED_GAME_RUNNING')) {
                $pausedState.status = 'PAUSED_BY_USER'
                Save-AgentState $pausedState
                Write-AgentLog 'AGENT_PAUSED_BY_USER; queue polling and new attempts suspended'
            }
            # Preserve COMPLETED and CAPTURED_UPLOAD_PENDING states while paused.
            Start-Sleep -Seconds 5
            continue
        }

        try {
            $state = Read-AgentState
            if ([string]$state.status -eq 'CAPTURED_UPLOAD_PENDING') {
                Complete-PendingUpload $state
            }

            $pollCount++
            if (($pollCount % 5) -eq 0) {
                Complete-BackfillEvidence -MaximumCandidates 5
            }

            $task = Get-QueueManifest
            if ([string]$task.status -eq 'queued') {
                if (-not (Test-QueueManifest $task)) {
                    Write-AgentLog 'TASK_REJECTED reason=queue_manifest_validation_failed'
                } else {
                    $state = Read-AgentState
                    if ([string]$state.current_task_id -eq [string]$task.task_id) {
                        $localStatus = [string]$state.status
                        if ($localStatus -eq 'COMPLETED') {
                            Write-AgentLog ("TASK_ALREADY_COMPLETED task_id={0}" -f $task.task_id)
                        } elseif ($localStatus -in @('DEFERRED_GAME_RUNNING','PAUSED_BY_USER','STOPPED_BY_USER','STOPPED_BEFORE_CAPTURE','INTERRUPTED_PRESERVED')) {
                            if (Test-GameRunning) {
                                Write-AgentLog ("TASK_RETRY_DEFERRED_GAME_RUNNING task_id={0} status={1}" -f $task.task_id, $localStatus)
                            } else {
                                $nextAttempt = 1
                                if ($state.PSObject.Properties.Name -contains 'run_attempt') {
                                    $nextAttempt = [int]$state.run_attempt + 1
                                }
                                if ($nextAttempt -gt 8) {
                                    $state.status = 'RETRY_LIMIT_REACHED'
                                    Save-AgentState $state
                                    Write-AgentLog ("TASK_RETRY_LIMIT_REACHED task_id={0}; old attempts preserved" -f $task.task_id)
                                } else {
                                    Write-AgentLog ("TASK_RETRY_START task_id={0} attempt={1} after={2}" -f $task.task_id, $nextAttempt, $localStatus)
                                    Invoke-Task -Task $task -Attempt $nextAttempt
                                }
                            }
                        } else {
                            Write-AgentLog ("TASK_NOT_REPEATED task_id={0} local_status={1}" -f $task.task_id, $localStatus)
                        }
                    } elseif ([string]$state.status -in @('CAPTURING','STAGING','CAPTURED_UPLOAD_PENDING')) {
                        Write-AgentLog ("TASK_WAITING_FOR_PREVIOUS_RUN task_id={0} status={1}" -f $state.current_task_id, $state.status)
                    } else {
                        if (Test-GameRunning) {
                            Write-AgentLog 'TASK_DEFERRED_GAME_OR_GODOT_RUNNING; will recheck on next poll'
                        } else {
                            Invoke-Task -Task $task -Attempt 1
                        }
                    }
                }
            }
        } catch {
            $safeMessage = ($_.Exception.Message -replace '[\r\n]+',' ')
            Write-AgentLog ("AGENT_ERROR type={0} message={1}" -f $_.Exception.GetType().Name, $safeMessage)
            $state = Read-AgentState
            if ([string]$state.status -eq 'CAPTURED_UPLOAD_PENDING') {
                Write-AgentLog 'UPLOAD_RETRY_PENDING_LOCAL_EVIDENCE_PRESERVED'
            } elseif ([string]$state.status -in @('STAGING','CAPTURING')) {
                $state.status = 'CAPTURE_FAILED_PRESERVED'
                Save-AgentState $state
                Write-AgentLog 'TASK_ERROR_CAPTURE_FAILED_PRESERVED; no automatic retry for an unclassified capture error'
            }
        }

        for ($i = 0; $i -lt $PollSeconds; $i += 5) {
            if (Test-Path -LiteralPath $StopPath -PathType Leaf) { break }
            Start-Sleep -Seconds 5
        }
    }
} catch {
    Write-AgentLog ("AGENT_FATAL type={0} message={1}" -f $_.Exception.GetType().Name, ($_.Exception.Message -replace '[\r\n]+',' '))
    Show-AgentError ("Lucid Snooker 自动测试代理已停止：" + [Environment]::NewLine + $_.Exception.Message)
    throw
} finally {
    if (Test-Path -LiteralPath $PidPath -PathType Leaf) {
        try {
            $storedPid = [int](Get-Content -LiteralPath $PidPath -Raw)
            if ($storedPid -eq $PID) { Remove-Item -LiteralPath $PidPath -Force }
        } catch { }
    }
    try { $Mutex.ReleaseMutex() } catch { }
    $Mutex.Dispose()
}

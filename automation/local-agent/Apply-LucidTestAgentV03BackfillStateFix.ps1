#Requires -Version 5.1
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

# Fixed, reviewed repair scope: one V0.3 agent script and its install receipt,
# plus the matching local task state after validating the existing upload receipt.
$Repository = 'sangengluo-ux/lucid-snooker-source'
$ToolBranch = 'automation/local-test-agent'

$PreviousPayloadCommit = 'da3eb3aaeb07d047d770312ed7f0891327ee4695'
$PreviousManifestBlob = 'fca56d1656e096bcf9936d29ad0475bdadd461e8'
$PreviousAgentHash = 'adbc299750822b8f39c10d96473aca222bbed5a0'
$PreviousBundlerHash = 'ac94a587e158a717f5b0b5d8e43512db66a372c2'

$FixedPayloadCommit = '3a51dd00094cd15ca0c92861012b9d7fcb805ff7'
$FixedManifestCommit = 'd289a5834a6fc8f800c0fa3bad7cc7f579e68a75'
$FixedManifestBlob = 'b4218f3d876d8b3e8477b2912255629939bdf490'
$FixedAgentHash = '6047daaffc1fc86f397fe71848d320020e939a69'

$ExpectedTaskId = 'stage28-clearcoat-roughness-ab-20261229'
$ExpectedRunName = 'stage28-clearcoat-roughness-ab-20261229-attempt-02'
$ExpectedReportTaskId = 'stage28-clearcoat-roughness-ab-20261229-attempt-02'
$ExpectedUploadCommit = 'cf3c5bbea9b59a97f5d83da1dadd6d87d8508190'

$InstallRoot = [IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'LucidSnookerTestAgent'))
$VersionRoot = [IO.Path]::GetFullPath((Join-Path $InstallRoot 'v0.3'))
$AgentPath = Join-Path $VersionRoot 'Lucid-TestAgentV03.ps1'
$InstallReceiptPath = Join-Path $VersionRoot 'v03-install-manifest.json'
$StatePath = Join-Path $VersionRoot 'state.json'
$PidPath = Join-Path $VersionRoot 'agent.pid'

$RunsRoot = [IO.Path]::GetFullPath('D:\Godot\test\LucidSnookerTestAgent\runs')
$RunDirectory = [IO.Path]::GetFullPath((Join-Path $RunsRoot $ExpectedRunName))
$ReportPath = Join-Path $RunDirectory 'report\report.json'
$UploadReceiptPath = Join-Path $RunDirectory 'report\upload-receipt.json'

$ManifestPath = 'automation/local-agent/V03_PAYLOAD_MANIFEST.json'
$AgentRelativePath = 'Lucid-TestAgentV03.ps1'
$TempRoot = Join-Path $env:TEMP ('LucidV03BackfillFix-' + [Guid]::NewGuid().ToString('N'))
$AgentBackupPath = $AgentPath + '.pre-backfill-state-fix-' + [Guid]::NewGuid().ToString('N') + '.bak'
$InstallReceiptBackupPath = $InstallReceiptPath + '.pre-backfill-state-fix-' + [Guid]::NewGuid().ToString('N') + '.bak'
$StateBackupPath = $StatePath + '.pre-backfill-state-fix-' + [Guid]::NewGuid().ToString('N') + '.bak'

$AgentReplaced = $false
$InstallReceiptReplaced = $false
$StateReplaced = $false

function Get-GitBlobSha1([byte[]]$Bytes) {
    $header = [Text.Encoding]::ASCII.GetBytes(('blob {0}' -f $Bytes.Length) + [char]0)
    $combined = New-Object byte[] ($header.Length + $Bytes.Length)
    [Array]::Copy($header, 0, $combined, 0, $header.Length)
    [Array]::Copy($Bytes, 0, $combined, $header.Length, $Bytes.Length)
    $sha = [Security.Cryptography.SHA1]::Create()
    try {
        return ([BitConverter]::ToString($sha.ComputeHash($combined))).Replace('-', '').ToLowerInvariant()
    } finally {
        $sha.Dispose()
    }
}

function Assert-RegularFile([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "Required file is missing: $Path"
    }
    $item = Get-Item -LiteralPath $Path -Force
    if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
        throw "Reparse-point file rejected: $Path"
    }
}

function Assert-RegularDirectory([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path -PathType Container)) {
        throw "Required directory is missing: $Path"
    }
    $item = Get-Item -LiteralPath $Path -Force
    if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
        throw "Reparse-point directory rejected: $Path"
    }
}

# Never replace a script while the agent or its UI is active.
if (Test-Path -LiteralPath $PidPath -PathType Leaf) {
    $agentPid = 0
    try { $agentPid = [int](Get-Content -LiteralPath $PidPath -Raw) } catch { }
    if ($agentPid -gt 0) {
        $runningAgent = Get-CimInstance Win32_Process -Filter ("ProcessId = {0}" -f $agentPid) -ErrorAction Stop
        if ($null -ne $runningAgent -and [string]$runningAgent.CommandLine -match 'Lucid-TestAgentV03\.ps1') {
            throw 'V0.3 agent is still running. Use safe-stop and close the control panel first.'
        }
    }
}
$runningPanels = @(Get-CimInstance Win32_Process -ErrorAction Stop | Where-Object {
    [string]$_.CommandLine -match 'Lucid-TestAgentV03-Control\.ps1'
})
if ($runningPanels.Count -gt 0) {
    throw 'V0.3 control panel is still open. Close it before this one-time repair.'
}

foreach ($dir in @($InstallRoot, $VersionRoot, $RunsRoot, $RunDirectory)) {
    Assert-RegularDirectory $dir
}
foreach ($file in @($AgentPath, $InstallReceiptPath, $StatePath, $ReportPath, $UploadReceiptPath)) {
    Assert-RegularFile $file
}

# Confirm that this is the exact already-uploaded Stage 28 attempt, not another run.
$reportData = Get-Content -LiteralPath $ReportPath -Raw -Encoding UTF8 | ConvertFrom-Json
if ([string]$reportData.status -cne 'READY_FOR_VISUAL_REVIEW' -or
    [string]$reportData.task.task_id -cne $ExpectedReportTaskId -or
    [int]$reportData.task.stage -ne 28) {
    throw 'Local Stage 28 report identity/status did not match the reviewed completed attempt.'
}

$uploadReceipt = Get-Content -LiteralPath $UploadReceiptPath -Raw -Encoding UTF8 | ConvertFrom-Json
if ([string]$uploadReceipt.schema -cne 'lucid-snooker-upload-receipt-v1' -or
    [string]$uploadReceipt.task_id -cne $ExpectedReportTaskId -or
    [string]$uploadReceipt.repository -cne $Repository -or
    [string]$uploadReceipt.branch -cne $ToolBranch -or
    [string]$uploadReceipt.commit_sha -cne $ExpectedUploadCommit -or
    [string]$uploadReceipt.verified_report_blob -notmatch '^[0-9a-f]{40}$' -or
    [string]$uploadReceipt.verified_evidence_bundle_blob -notmatch '^[0-9a-f]{40}$') {
    throw 'Existing GitHub upload receipt did not match the verified Stage 28 upload.'
}

$uploadFiles = @(
    [pscustomobject]@{ relative = 'report\REPORT.md'; remote = "automation/local-agent/reports/$ExpectedReportTaskId/REPORT.md" },
    [pscustomobject]@{ relative = 'report\report.json'; remote = "automation/local-agent/reports/$ExpectedReportTaskId/report.json" },
    [pscustomobject]@{ relative = 'report\pixel-audit.json'; remote = "automation/local-agent/reports/$ExpectedReportTaskId/pixel-audit.json" },
    [pscustomobject]@{ relative = 'report\evidence-bundle.zip'; remote = "automation/local-agent/reports/$ExpectedReportTaskId/evidence-bundle.zip" },
    [pscustomobject]@{ relative = 'report\evidence-bundle\A-ball-contact-sheet.png'; remote = "automation/local-agent/reports/$ExpectedReportTaskId/A-ball-contact-sheet.png" },
    [pscustomobject]@{ relative = 'report\evidence-bundle\B-ball-contact-sheet.png'; remote = "automation/local-agent/reports/$ExpectedReportTaskId/B-ball-contact-sheet.png" },
    [pscustomobject]@{ relative = 'report\upload-manifest.json'; remote = "automation/local-agent/reports/$ExpectedReportTaskId/upload-manifest.json" }
)
if (@($uploadReceipt.files).Count -ne $uploadFiles.Count) {
    throw 'Upload receipt does not contain the expected seven verified evidence files.'
}
foreach ($expectedFile in $uploadFiles) {
    $receiptEntry = @($uploadReceipt.files | Where-Object { [string]$_.path -ceq $expectedFile.remote })
    if ($receiptEntry.Count -ne 1) {
        throw "Upload receipt is missing or duplicates evidence path: $($expectedFile.remote)"
    }
    $localFile = Join-Path $RunDirectory $expectedFile.relative
    Assert-RegularFile $localFile
    $localItem = Get-Item -LiteralPath $localFile -Force
    $localHash = (Get-FileHash -LiteralPath $localFile -Algorithm SHA256).Hash.ToLowerInvariant()
    if ([int64]$receiptEntry[0].bytes -ne [int64]$localItem.Length -or
        [string]$receiptEntry[0].sha256 -cne $localHash) {
        throw "Local evidence does not match its post-upload receipt: $($expectedFile.relative)"
    }
}

$reportJsonGitBlob = Get-GitBlobSha1 ([IO.File]::ReadAllBytes((Join-Path $RunDirectory 'report\report.json')))
$bundleZipGitBlob = Get-GitBlobSha1 ([IO.File]::ReadAllBytes((Join-Path $RunDirectory 'report\evidence-bundle.zip')))
if ($reportJsonGitBlob -cne [string]$uploadReceipt.verified_report_blob -or
    $bundleZipGitBlob -cne [string]$uploadReceipt.verified_evidence_bundle_blob) {
    throw 'Local report/ZIP Git blob hashes do not match the uploader read-after-write receipt.'
}

# Verify the currently installed package against its own receipt before touching it.
$installReceipt = Get-Content -LiteralPath $InstallReceiptPath -Raw -Encoding UTF8 | ConvertFrom-Json
if ([string]$installReceipt.schema -cne 'lucid-snooker-v03-install-v1' -or
    [string]$installReceipt.version -cne '0.3.0' -or
    [string]$installReceipt.repository -cne $Repository -or
    [string]$installReceipt.payload_source_commit -cne $PreviousPayloadCommit -or
    [string]$installReceipt.payload_manifest_blob_sha -cne $PreviousManifestBlob -or
    [int]$installReceipt.verified_file_count -ne 15 -or
    @($installReceipt.files).Count -ne 15) {
    throw 'Installed V0.3 receipt is not the exact reviewed pre-fix baseline. No files were changed.'
}

$seen = @{}
$agentEntry = $null
foreach ($entry in $installReceipt.files) {
    $relative = [string]$entry.relative_path
    if ([string]::IsNullOrWhiteSpace($relative) -or
        [IO.Path]::IsPathRooted($relative) -or
        $relative.Contains(':') -or
        $relative -match '(^|[\\/])\.\.?([\\/]|$)') {
        throw "Unsafe relative path in V0.3 install receipt: $relative"
    }
    if ($seen.ContainsKey($relative)) {
        throw "Duplicate V0.3 install receipt path: $relative"
    }
    $seen[$relative] = $true
    $localPath = [IO.Path]::GetFullPath((Join-Path $VersionRoot ($relative.Replace('/', [IO.Path]::DirectorySeparatorChar))))
    $versionPrefix = $VersionRoot.TrimEnd('\') + '\'
    if (-not $localPath.StartsWith($versionPrefix, [StringComparison]::OrdinalIgnoreCase)) {
        throw "Installed receipt path escaped V0.3 directory: $relative"
    }
    Assert-RegularFile $localPath
    $actual = Get-GitBlobSha1 ([IO.File]::ReadAllBytes($localPath))
    if ($actual -cne [string]$entry.git_blob_sha) {
        throw "Installed V0.3 file does not match its receipt: $relative"
    }
    if ($relative -ceq $AgentRelativePath) {
        $agentEntry = $entry
    }
    if ($relative -ceq 'New-LucidEvidenceBundle.ps1' -and
        $actual -cne $PreviousBundlerHash) {
        throw 'Installed evidence bundler does not match the verified empty-log fix.'
    }
}
if ($null -eq $agentEntry -or [string]$agentEntry.git_blob_sha -cne $PreviousAgentHash) {
    throw 'Installed V0.3 agent is not the expected pre-state-fix version.'
}

# Match local state to the same run. The task state keeps the base queue ID,
# while the report/run folder includes "-attempt-02".
$state = Get-Content -LiteralPath $StatePath -Raw -Encoding UTF8 | ConvertFrom-Json
$currentRun = [IO.Path]::GetFullPath([string]$state.run_directory)
if ($currentRun -ine $RunDirectory -or
    [string]$state.current_task_id -cne $ExpectedTaskId -or
    [string]$state.status -notin @('CAPTURE_FAILED_PRESERVED', 'CAPTURED_UPLOAD_PENDING', 'COMPLETED')) {
    throw 'V0.3 local state does not point to the exact uploaded Stage 28 attempt. No files were changed.'
}

# Download and hash-check the new manifest and the single changed agent script.
New-Item -ItemType Directory -Path $TempRoot | Out-Null
try {
    $manifestTemp = Join-Path $TempRoot 'V03_PAYLOAD_MANIFEST.json'
    $agentTemp = Join-Path $TempRoot 'Lucid-TestAgentV03.ps1'
    $installReceiptTemp = Join-Path $TempRoot 'v03-install-manifest.json'
    $stateTemp = Join-Path $TempRoot 'state.json'

    $manifestUrl = "https://raw.githubusercontent.com/$Repository/$FixedManifestCommit/$ManifestPath"
    Invoke-WebRequest -UseBasicParsing -Uri $manifestUrl -OutFile $manifestTemp -TimeoutSec 30
    if ((Get-GitBlobSha1 ([IO.File]::ReadAllBytes($manifestTemp))) -cne $FixedManifestBlob) {
        throw 'Pinned repaired V0.3 manifest hash mismatch. No installed files were changed.'
    }
    $fixedManifest = Get-Content -LiteralPath $manifestTemp -Raw -Encoding UTF8 | ConvertFrom-Json
    if ([string]$fixedManifest.schema -cne 'lucid-snooker-v03-payload-v1' -or
        [string]$fixedManifest.version -cne '0.3.0' -or
        [string]$fixedManifest.repository -cne $Repository -or
        [string]$fixedManifest.payload_source_commit -cne $FixedPayloadCommit -or
        @($fixedManifest.files).Count -ne 15) {
        throw 'Repaired V0.3 manifest identity is invalid.'
    }

    $fixedAgentEntry = @($fixedManifest.files | Where-Object { [string]$_.path -ceq "automation/local-agent/$AgentRelativePath" })
    if ($fixedAgentEntry.Count -ne 1 -or [string]$fixedAgentEntry[0].git_blob_sha -cne $FixedAgentHash) {
        throw 'Repaired V0.3 manifest does not pin the expected agent hash.'
    }

    # Confirm every unchanged local payload file matches the fixed manifest too.
    foreach ($entry in $fixedManifest.files) {
        $relative = ([string]$entry.path).Substring('automation/local-agent/'.Length)
        if ($relative -ceq $AgentRelativePath) { continue }
        $prior = @($installReceipt.files | Where-Object { [string]$_.relative_path -ceq $relative })
        if ($prior.Count -ne 1 -or [string]$prior[0].git_blob_sha -cne [string]$entry.git_blob_sha) {
            throw "Repaired manifest changes an unapproved local payload file: $relative"
        }
    }

    $agentUrl = "https://raw.githubusercontent.com/$Repository/$FixedPayloadCommit/automation/local-agent/$AgentRelativePath"
    Invoke-WebRequest -UseBasicParsing -Uri $agentUrl -OutFile $agentTemp -TimeoutSec 30
    if ((Get-GitBlobSha1 ([IO.File]::ReadAllBytes($agentTemp))) -cne $FixedAgentHash) {
        throw 'Repaired V0.3 agent Git blob hash mismatch.'
    }
    $tokens = $null
    $parseErrors = $null
    [Management.Automation.Language.Parser]::ParseFile($agentTemp, [ref]$tokens, [ref]$parseErrors) | Out-Null
    if ($parseErrors.Count -gt 0) {
        throw 'Repaired V0.3 agent failed local PowerShell parser validation.'
    }

    # Prepare a new install receipt with exactly one payload file changed.
    $newInstallReceipt = $installReceipt | ConvertTo-Json -Depth 8 | ConvertFrom-Json
    $newAgentReceiptEntry = @($newInstallReceipt.files | Where-Object { [string]$_.relative_path -ceq $AgentRelativePath })
    if ($newAgentReceiptEntry.Count -ne 1) {
        throw 'Could not uniquely update V0.3 agent entry in install receipt.'
    }
    $oldAgentBytes = [int64](Get-Item -LiteralPath $AgentPath).Length
    $newAgentBytes = [int64](Get-Item -LiteralPath $agentTemp).Length
    $newInstallReceipt.total_bytes = [int64]$newInstallReceipt.total_bytes - $oldAgentBytes + $newAgentBytes
    $newAgentReceiptEntry[0].git_blob_sha = $FixedAgentHash
    $newAgentReceiptEntry[0].bytes = $newAgentBytes
    $newInstallReceipt.payload_source_commit = $FixedPayloadCommit
    $newInstallReceipt.payload_manifest_blob_sha = $FixedManifestBlob
    $newInstallReceipt | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $installReceiptTemp -Encoding UTF8

    # Prepare the completed state only after all existing evidence and receipt
    # hashes have been validated against the known successful GitHub upload.
    $state.status = 'COMPLETED'
    $state.last_uploaded_commit = $ExpectedUploadCommit
    $state.updated_utc = [DateTime]::UtcNow.ToString('o')
    $state | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $stateTemp -Encoding UTF8

    # Replace only the V0.3 agent, its install receipt, and this exact task state.
    [IO.File]::Replace($agentTemp, $AgentPath, $AgentBackupPath, $true)
    $AgentReplaced = $true
    if ((Get-GitBlobSha1 ([IO.File]::ReadAllBytes($AgentPath))) -cne $FixedAgentHash) {
        throw 'Post-replacement V0.3 agent hash verification failed.'
    }

    [IO.File]::Replace($installReceiptTemp, $InstallReceiptPath, $InstallReceiptBackupPath, $true)
    $InstallReceiptReplaced = $true

    [IO.File]::Replace($stateTemp, $StatePath, $StateBackupPath, $true)
    $StateReplaced = $true
    $finalState = Get-Content -LiteralPath $StatePath -Raw -Encoding UTF8 | ConvertFrom-Json
    if ([string]$finalState.status -cne 'COMPLETED' -or
        [string]$finalState.last_uploaded_commit -cne $ExpectedUploadCommit) {
        throw 'Final local state verification failed.'
    }

    $agentLog = Join-Path $VersionRoot 'agent.log'
    Add-Content -LiteralPath $agentLog -Value ('{0} CURRENT_TASK_COMPLETED_FROM_VERIFIED_BACKFILL task_id={1} commit={2} recovery=one_time_maintenance' -f [DateTime]::UtcNow.ToString('o'), $ExpectedTaskId, $ExpectedUploadCommit) -Encoding UTF8

    Write-Host 'V03_BACKFILL_STATE_FIX_OK: verified Stage 28 upload state restored to COMPLETED.'
    Write-Host ("Verified GitHub commit: " + $ExpectedUploadCommit)
    Write-Host ("Updated V0.3 agent Git blob: " + $FixedAgentHash)
    Write-Host ("Agent backup: " + $AgentBackupPath)
    Write-Host ("Install receipt backup: " + $InstallReceiptBackupPath)
    Write-Host ("State backup: " + $StateBackupPath)
    Write-Host 'Only the V0.3 agent, its install receipt and the matching local task state were updated. All run evidence, project files and main branch were untouched.'
} catch {
    if ($StateReplaced -and (Test-Path -LiteralPath $StateBackupPath -PathType Leaf)) {
        try { Copy-Item -LiteralPath $StateBackupPath -Destination $StatePath -Force } catch { }
    }
    if ($InstallReceiptReplaced -and (Test-Path -LiteralPath $InstallReceiptBackupPath -PathType Leaf)) {
        try { Copy-Item -LiteralPath $InstallReceiptBackupPath -Destination $InstallReceiptPath -Force } catch { }
    }
    if ($AgentReplaced -and (Test-Path -LiteralPath $AgentBackupPath -PathType Leaf)) {
        try { Copy-Item -LiteralPath $AgentBackupPath -Destination $AgentPath -Force } catch { }
    }
    throw
} finally {
    $tempItem = Get-Item -LiteralPath $TempRoot -Force -ErrorAction SilentlyContinue
    if ($null -ne $tempItem -and
        ($tempItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -eq 0 -and
        [IO.Path]::GetFullPath($tempItem.Parent.FullName) -ieq [IO.Path]::GetFullPath($env:TEMP)) {
        Remove-Item -LiteralPath $TempRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}

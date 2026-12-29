#Requires -Version 5.1
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$Repository = 'sangengluo-ux/lucid-snooker-source'
$PreviousPayloadCommit = '9a9b2fed3bc98942f474528558c81082d0a6837b'
$PreviousManifestCommit = '1cb644e0382dd2b2804fae1ecfb1caaa4be56cb5'
$PreviousManifestBlob = 'ac2c3cb4d6ae91f6e78a3da5137866ded2a3f4ea'
$PreviousHashes = @{
    'Lucid-TestAgentV03.ps1' = '78300ffba4b34101497bb8a51b9d339ffcf7bc61'
    'Lucid-TestAgentV03-Control.ps1' = '273c895d40964ddde9ef6ad80717c674821ebadd'
    'New-LucidEvidenceBundle.ps1' = '875e534fdbe27139d490a5c15c87da76a2776f89'
}

$FixedPayloadCommit = '729718f301c046c9b35e86f50fb17434babad225'
$FixedManifestCommit = '2495b996d466bf19d9a2e05119fa8d325ce8ccd5'
$FixedManifestBlob = '3127ad74061c00e602fe2610d02903e3ef47e235'
$FixedHashes = @{
    'Lucid-TestAgentV03.ps1' = 'adbc299750822b8f39c10d96473aca222bbed5a0'
    'Lucid-TestAgentV03-Control.ps1' = '6208dde82fd3813ac39b5bde8151c558225a5a97'
    'New-LucidEvidenceBundle.ps1' = 'ae57b34d0ebfa72ef552021348d8e96d322f2896'
}

$InstallRoot = [IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'LucidSnookerTestAgent'))
$VersionRoot = Join-Path $InstallRoot 'v0.3'
$ReceiptPath = Join-Path $VersionRoot 'v03-install-manifest.json'
$PidPath = Join-Path $VersionRoot 'agent.pid'
$Targets = @(
    [pscustomobject]@{ Name='Lucid-TestAgentV03.ps1'; Relative='Lucid-TestAgentV03.ps1' },
    [pscustomobject]@{ Name='Lucid-TestAgentV03-Control.ps1'; Relative='Lucid-TestAgentV03-Control.ps1' },
    [pscustomobject]@{ Name='New-LucidEvidenceBundle.ps1'; Relative='New-LucidEvidenceBundle.ps1' }
)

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
    $item = Get-Item -LiteralPath $Path -Force
    if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
        throw "Reparse-point file rejected: $Path"
    }
}

function Assert-RegularDirectory([string]$Path) {
    $item = Get-Item -LiteralPath $Path -Force
    if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
        throw "Reparse-point directory rejected: $Path"
    }
}

foreach ($required in @($InstallRoot,$VersionRoot,$ReceiptPath)) {
    if (-not (Test-Path -LiteralPath $required)) {
        throw "Required existing V0.3 install path is missing: $required"
    }
}
Assert-RegularDirectory $InstallRoot
Assert-RegularDirectory $VersionRoot
Assert-RegularFile $ReceiptPath

if (Test-Path -LiteralPath $PidPath -PathType Leaf) {
    try {
        $agentPid = [int](Get-Content -LiteralPath $PidPath -Raw)
        if ($agentPid -gt 0) {
            $runningAgent = Get-CimInstance Win32_Process -Filter ("ProcessId = {0}" -f $agentPid) -ErrorAction Stop
            if ($null -ne $runningAgent -and [string]$runningAgent.CommandLine -match 'Lucid-TestAgentV03\.ps1') {
                throw 'V0.3 agent is still running. Use its safe-stop control before this maintenance update.'
            }
        }
    } catch {
        if ($_.Exception.Message -like '*still running*') { throw }
    }
}

$runningPanel = @(Get-CimInstance Win32_Process -ErrorAction Stop | Where-Object {
    [string]$_.CommandLine -match 'Lucid-TestAgentV03-Control\.ps1'
})
if ($runningPanel.Count -gt 0) {
    throw 'V0.3 control panel is still open. Close it after safely stopping the agent, then run this update again.'
}

$receipt = Get-Content -LiteralPath $ReceiptPath -Raw -Encoding UTF8 | ConvertFrom-Json
if ($receipt.schema -cne 'lucid-snooker-v03-install-v1' -or
    $receipt.version -cne '0.3.0' -or
    $receipt.repository -cne $Repository -or
    $receipt.payload_source_commit -cne $PreviousPayloadCommit -or
    $receipt.payload_manifest_blob_sha -cne $PreviousManifestBlob -or
    [int]$receipt.verified_file_count -ne 15 -or
    @($receipt.files).Count -ne 15) {
    throw 'Local receipt does not match the expected V0.3 state-fix installation. No files were changed.'
}

$tempRoot = Join-Path $env:TEMP ('LucidV03Maintenance-' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tempRoot | Out-Null
$previousManifestTemp = Join-Path $tempRoot 'previous-manifest.json'
$fixedManifestTemp = Join-Path $tempRoot 'fixed-manifest.json'
$receiptTemp = Join-Path $VersionRoot ('v03-install-manifest.' + [Guid]::NewGuid().ToString('N') + '.tmp')
$receiptBackup = $ReceiptPath + '.pre-maintenance-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.bak'
$replaced = New-Object System.Collections.Generic.List[object]
$targetTempPaths = @{}
$targetBackupPaths = @{}

try {
    $previousManifestUrl = "https://raw.githubusercontent.com/$Repository/$PreviousManifestCommit/automation/local-agent/V03_PAYLOAD_MANIFEST.json"
    Invoke-WebRequest -UseBasicParsing -Uri $previousManifestUrl -OutFile $previousManifestTemp -TimeoutSec 30
    $previousManifestBytes = [IO.File]::ReadAllBytes($previousManifestTemp)
    if ((Get-GitBlobSha1 $previousManifestBytes) -cne $PreviousManifestBlob) {
        throw 'Previous V0.3 manifest hash verification failed. No installed files were changed.'
    }
    $previousManifest = [IO.File]::ReadAllText($previousManifestTemp,[Text.Encoding]::UTF8) | ConvertFrom-Json
    if ($previousManifest.payload_source_commit -cne $PreviousPayloadCommit -or @($previousManifest.files).Count -ne 15) {
        throw 'Previous V0.3 manifest metadata is invalid. No installed files were changed.'
    }

    # Verify every installed payload file against the prior immutable manifest.
    foreach ($entry in $previousManifest.files) {
        $sourcePath = [string]$entry.path
        $prefix = 'automation/local-agent/'
        if (-not $sourcePath.StartsWith($prefix,[StringComparison]::Ordinal) -or
            $sourcePath.Contains('..') -or $sourcePath.Contains('\')) {
            throw "Unsafe previous payload path: $sourcePath"
        }
        $relative = $sourcePath.Substring($prefix.Length)
        $localPath = [IO.Path]::GetFullPath((Join-Path $VersionRoot $relative))
        $rootPrefix = [IO.Path]::GetFullPath($VersionRoot).TrimEnd('\') + '\'
        if (-not $localPath.StartsWith($rootPrefix,[StringComparison]::OrdinalIgnoreCase)) {
            throw "Previous payload escaped V0.3 installation: $sourcePath"
        }
        if (-not (Test-Path -LiteralPath $localPath -PathType Leaf)) {
            throw "An installed V0.3 payload file is missing: $relative"
        }
        Assert-RegularFile $localPath
        $actual = Get-GitBlobSha1 ([IO.File]::ReadAllBytes($localPath))
        if ($actual -cne [string]$entry.git_blob_sha) {
            throw "Installed V0.3 payload file failed prior immutable hash verification: $relative"
        }
    }

    foreach ($target in $Targets) {
        $entry = @($receipt.files | Where-Object { $_.relative_path -ceq $target.Relative })
        if ($entry.Count -ne 1 -or [string]$entry[0].git_blob_sha -cne $PreviousHashes[$target.Name]) {
            throw "Local receipt does not contain the expected prior hash for $($target.Name). No files were changed."
        }
    }

    $fixedManifestUrl = "https://raw.githubusercontent.com/$Repository/$FixedManifestCommit/automation/local-agent/V03_PAYLOAD_MANIFEST.json"
    Invoke-WebRequest -UseBasicParsing -Uri $fixedManifestUrl -OutFile $fixedManifestTemp -TimeoutSec 30
    $fixedManifestBytes = [IO.File]::ReadAllBytes($fixedManifestTemp)
    if ((Get-GitBlobSha1 $fixedManifestBytes) -cne $FixedManifestBlob) {
        throw 'Pinned fixed V0.3 manifest hash verification failed. No installed files were changed.'
    }
    $fixedManifest = [IO.File]::ReadAllText($fixedManifestTemp,[Text.Encoding]::UTF8) | ConvertFrom-Json
    if ($fixedManifest.schema -cne 'lucid-snooker-v03-payload-v1' -or
        $fixedManifest.version -cne '0.3.0' -or
        $fixedManifest.repository -cne $Repository -or
        $fixedManifest.payload_source_commit -cne $FixedPayloadCommit -or
        @($fixedManifest.files).Count -ne 15) {
        throw 'Fixed V0.3 manifest metadata is invalid. No installed files were changed.'
    }

    foreach ($target in $Targets) {
        $manifestPath = 'automation/local-agent/' + $target.Relative
        $manifestEntry = @($fixedManifest.files | Where-Object { $_.path -ceq $manifestPath })
        if ($manifestEntry.Count -ne 1 -or [string]$manifestEntry[0].git_blob_sha -cne $FixedHashes[$target.Name]) {
            throw "Fixed manifest does not pin the expected file: $($target.Name). No installed files were changed."
        }

        $tempPath = Join-Path $tempRoot $target.Name
        $targetUrl = "https://raw.githubusercontent.com/$Repository/$FixedPayloadCommit/$manifestPath"
        Invoke-WebRequest -UseBasicParsing -Uri $targetUrl -OutFile $tempPath -TimeoutSec 30
        $bytes = [IO.File]::ReadAllBytes($tempPath)
        if ((Get-GitBlobSha1 $bytes) -cne $FixedHashes[$target.Name]) {
            throw "Fixed payload hash verification failed for $($target.Name). No installed files were changed."
        }
        if ($target.Name.EndsWith('.ps1',[StringComparison]::OrdinalIgnoreCase)) {
            $tokens = $null
            $parseErrors = $null
            [System.Management.Automation.Language.Parser]::ParseFile($tempPath,[ref]$tokens,[ref]$parseErrors) | Out-Null
            if ($parseErrors.Count -gt 0) { throw "PowerShell parser validation failed: $($target.Name)" }
        }
        $targetTempPaths[$target.Name] = $tempPath
        $targetBackupPaths[$target.Name] = (Join-Path $VersionRoot ($target.Name + '.pre-maintenance-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.bak'))
    }

    # Prepare the updated receipt completely before touching the installed payload.
    $newReceipt = $receipt | ConvertTo-Json -Depth 8 | ConvertFrom-Json
    $newReceipt.payload_source_commit = $FixedPayloadCommit
    $newReceipt.payload_manifest_blob_sha = $FixedManifestBlob
    foreach ($target in $Targets) {
        $localPath = Join-Path $VersionRoot $target.Relative
        $targetEntry = @($newReceipt.files | Where-Object { $_.relative_path -ceq $target.Relative })
        if ($targetEntry.Count -ne 1) { throw "Could not update receipt entry for $($target.Name)." }
        $oldSize = [int64](Get-Item -LiteralPath $localPath).Length
        $newSize = [int64](Get-Item -LiteralPath $targetTempPaths[$target.Name]).Length
        $newReceipt.total_bytes = [int64]$newReceipt.total_bytes - $oldSize + $newSize
        $targetEntry[0].git_blob_sha = $FixedHashes[$target.Name]
        $targetEntry[0].bytes = $newSize
    }
    $newReceipt | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $receiptTemp -Encoding UTF8

    foreach ($target in $Targets) {
        $localPath = Join-Path $VersionRoot $target.Relative
        Copy-Item -LiteralPath $localPath -Destination $targetBackupPaths[$target.Name]
        Move-Item -LiteralPath $targetTempPaths[$target.Name] -Destination $localPath -Force
        $replaced.Add($target.Name)
        if ((Get-GitBlobSha1 ([IO.File]::ReadAllBytes($localPath))) -cne $FixedHashes[$target.Name]) {
            throw "Post-replacement hash verification failed for $($target.Name)."
        }
    }

    [IO.File]::Replace($receiptTemp,$ReceiptPath,$receiptBackup,$true)
    $finalReceipt = Get-Content -LiteralPath $ReceiptPath -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($finalReceipt.payload_source_commit -cne $FixedPayloadCommit -or
        $finalReceipt.payload_manifest_blob_sha -cne $FixedManifestBlob) {
        throw 'Post-replacement install receipt verification failed.'
    }

    Write-Host 'V03_MAINTENANCE_FIX_OK: capture status recovery, bounded evidence logs and Chinese status alerts installed.'
    foreach ($target in $Targets) {
        Write-Host ("Backup: " + $targetBackupPaths[$target.Name])
    }
    Write-Host 'Only the V0.3 agent, control panel, evidence bundler and install receipt were updated.'
    Write-Host 'All previous run folders and source evidence were preserved. Formal project and main branch were untouched.'
} catch {
    if (Test-Path -LiteralPath $receiptBackup -PathType Leaf) {
        try { Copy-Item -LiteralPath $receiptBackup -Destination $ReceiptPath -Force } catch { }
    }
    foreach ($name in @($replaced.ToArray())) {
        $backup = $targetBackupPaths[$name]
        $destination = Join-Path $VersionRoot $name
        if (Test-Path -LiteralPath $backup -PathType Leaf) {
            try { Copy-Item -LiteralPath $backup -Destination $destination -Force } catch { }
        }
    }
    throw
} finally {
    if (Test-Path -LiteralPath $tempRoot) {
        Remove-Item -LiteralPath $tempRoot -Recurse -Force
    }
    if (Test-Path -LiteralPath $receiptTemp -PathType Leaf) {
        Remove-Item -LiteralPath $receiptTemp -Force -ErrorAction SilentlyContinue
    }
}

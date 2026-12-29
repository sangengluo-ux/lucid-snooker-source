#Requires -Version 5.1
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$Repository = 'sangengluo-ux/lucid-snooker-source'
$PreviousPayloadCommit = '7377640733d7bac1427e51ca2f588332e756c9b6'
$PreviousManifestBlob = 'cc9f3af29d3640d1fabddf95c9d1d4979f47e53e'
$PreviousBundlerHash = 'ae57b34d0ebfa72ef552021348d8e96d322f2896'
$FixedPayloadCommit = 'da3eb3aaeb07d047d770312ed7f0891327ee4695'
$FixedManifestCommit = '1b3a7af55a03b5006762095fcf94165f3a69f76e'
$FixedManifestBlob = 'fca56d1656e096bcf9936d29ad0475bdadd461e8'
$FixedBundlerHash = 'ac94a587e158a717f5b0b5d8e43512db66a372c2'

$InstallRoot = [IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'LucidSnookerTestAgent'))
$VersionRoot = [IO.Path]::GetFullPath((Join-Path $InstallRoot 'v0.3'))
$ReceiptPath = Join-Path $VersionRoot 'v03-install-manifest.json'
$TargetPath = Join-Path $VersionRoot 'New-LucidEvidenceBundle.ps1'
$PidPath = Join-Path $VersionRoot 'agent.pid'
$ManifestPath = 'automation/local-agent/V03_PAYLOAD_MANIFEST.json'
$PayloadPath = 'automation/local-agent/New-LucidEvidenceBundle.ps1'
$TempRoot = Join-Path $env:TEMP ('LucidV03EmptyLogFix-' + [Guid]::NewGuid().ToString('N'))
$BundlerBackup = $TargetPath + '.pre-empty-log-fix-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.bak'
$ReceiptBackup = $ReceiptPath + '.pre-empty-log-fix-' + [Guid]::NewGuid().ToString('N') + '.bak'
$BundlerReplaced = $false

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
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { throw "Required file is missing: $Path" }
    $item = Get-Item -LiteralPath $Path -Force
    if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
        throw "Reparse-point file rejected: $Path"
    }
}

foreach ($required in @($InstallRoot,$VersionRoot,$ReceiptPath,$TargetPath)) {
    if (-not (Test-Path -LiteralPath $required)) { throw "Required existing V0.3 install path is missing: $required" }
}
$installItem = Get-Item -LiteralPath $InstallRoot -Force
$versionItem = Get-Item -LiteralPath $VersionRoot -Force
if (($installItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0 -or
    ($versionItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
    throw 'V0.3 installation path contains a reparse point.'
}
Assert-RegularFile $ReceiptPath
Assert-RegularFile $TargetPath

if (Test-Path -LiteralPath $PidPath -PathType Leaf) {
    $agentPid = 0
    try { $agentPid = [int](Get-Content -LiteralPath $PidPath -Raw) } catch { }
    if ($agentPid -gt 0) {
        $runningAgent = Get-CimInstance Win32_Process -Filter ("ProcessId = {0}" -f $agentPid) -ErrorAction Stop
        if ($null -ne $runningAgent -and [string]$runningAgent.CommandLine -match 'Lucid-TestAgentV03\.ps1') {
            throw 'V0.3 agent is still running. Use safe-stop and close the control panel before this update.'
        }
    }
}
$runningPanel = @(Get-CimInstance Win32_Process -ErrorAction Stop | Where-Object {
    [string]$_.CommandLine -match 'Lucid-TestAgentV03-Control\.ps1'
})
if ($runningPanel.Count -gt 0) {
    throw 'V0.3 control panel is still open. Close it before this update.'
}

New-Item -ItemType Directory -Path $TempRoot | Out-Null
$receiptReplaced = $false
try {
    $receipt = Get-Content -LiteralPath $ReceiptPath -Raw -Encoding UTF8 | ConvertFrom-Json
    if ([string]$receipt.payload_source_commit -cne $PreviousPayloadCommit -or
        [string]$receipt.payload_manifest_blob_sha -cne $PreviousManifestBlob) {
        throw 'Installed V0.3 receipt is not the reviewed maintenance baseline. No files were changed.'
    }
    if (@($receipt.files).Count -ne 15) { throw 'Installed V0.3 receipt file inventory is unexpected.' }

    # Verify every installed payload file against the local receipt before replacing anything.
    $targetReceiptEntry = @()
    $rootPrefix = $VersionRoot.TrimEnd('\') + '\'
    foreach ($entry in $receipt.files) {
        $relative = [string]$entry.relative_path
        if ([string]::IsNullOrWhiteSpace($relative) -or [IO.Path]::IsPathRooted($relative) -or
            $relative.Contains(':') -or $relative -match '(^|[\\/])\.\.?([\\/]|$)') {
            throw "Unsafe path in installed receipt: $relative"
        }
        $localPath = [IO.Path]::GetFullPath((Join-Path $VersionRoot ($relative.Replace('/',[IO.Path]::DirectorySeparatorChar))))
        if (-not $localPath.StartsWith($rootPrefix,[StringComparison]::OrdinalIgnoreCase)) {
            throw "Installed receipt path escaped V0.3 root: $relative"
        }
        Assert-RegularFile $localPath
        $actualHash = Get-GitBlobSha1 ([IO.File]::ReadAllBytes($localPath))
        if ($actualHash -cne [string]$entry.git_blob_sha) {
            throw "Installed payload hash differs from receipt: $relative. No files were changed."
        }
        if ($relative -ceq 'New-LucidEvidenceBundle.ps1') { $targetReceiptEntry += $entry }
    }
    if ($targetReceiptEntry.Count -ne 1 -or [string]$targetReceiptEntry[0].git_blob_sha -cne $PreviousBundlerHash) {
        throw 'Installed bundler is not the expected prior version. No files were changed.'
    }

    $manifestTemp = Join-Path $TempRoot 'V03_PAYLOAD_MANIFEST.json'
    $bundlerTemp = Join-Path $TempRoot 'New-LucidEvidenceBundle.ps1'
    $manifestUrl = "https://raw.githubusercontent.com/$Repository/$FixedManifestCommit/$ManifestPath"
    Invoke-WebRequest -UseBasicParsing -Uri $manifestUrl -OutFile $manifestTemp -TimeoutSec 30
    $manifestBytes = [IO.File]::ReadAllBytes($manifestTemp)
    if ((Get-GitBlobSha1 $manifestBytes) -cne $FixedManifestBlob) {
        throw 'Pinned corrected V0.3 manifest hash mismatch. No installed files were changed.'
    }
    $manifest = [Text.Encoding]::UTF8.GetString($manifestBytes) | ConvertFrom-Json
    if ($manifest.schema -cne 'lucid-snooker-v03-payload-v1' -or
        $manifest.version -cne '0.3.0' -or
        $manifest.repository -cne $Repository -or
        $manifest.payload_source_commit -cne $FixedPayloadCommit -or
        @($manifest.files).Count -ne 15) {
        throw 'Corrected V0.3 manifest identity is invalid. No installed files were changed.'
    }
    $manifestEntry = @($manifest.files | Where-Object { $_.path -ceq $PayloadPath })
    if ($manifestEntry.Count -ne 1 -or [string]$manifestEntry[0].git_blob_sha -cne $FixedBundlerHash) {
        throw 'Corrected manifest does not pin the expected evidence bundler. No files were changed.'
    }

    $payloadUrl = "https://raw.githubusercontent.com/$Repository/$FixedPayloadCommit/$PayloadPath"
    Invoke-WebRequest -UseBasicParsing -Uri $payloadUrl -OutFile $bundlerTemp -TimeoutSec 30
    $newBytes = [IO.File]::ReadAllBytes($bundlerTemp)
    if ((Get-GitBlobSha1 $newBytes) -cne $FixedBundlerHash) {
        throw 'Corrected evidence bundler hash mismatch. No installed files were changed.'
    }
    $tokens = $null
    $parseErrors = $null
    [Management.Automation.Language.Parser]::ParseFile($bundlerTemp,[ref]$tokens,[ref]$parseErrors) | Out-Null
    if ($parseErrors.Count -gt 0) { throw 'Corrected evidence bundler failed PowerShell parser validation.' }

    $newReceipt = $receipt | ConvertTo-Json -Depth 8 | ConvertFrom-Json
    $newEntry = @($newReceipt.files | Where-Object { $_.relative_path -ceq 'New-LucidEvidenceBundle.ps1' })
    if ($newEntry.Count -ne 1) { throw 'Could not identify bundler in install receipt.' }
    $oldSize = [int64](Get-Item -LiteralPath $TargetPath).Length
    $newSize = [int64]$newBytes.Length
    $newReceipt.total_bytes = [int64]$newReceipt.total_bytes - $oldSize + $newSize
    $newEntry[0].git_blob_sha = $FixedBundlerHash
    $newEntry[0].bytes = $newSize
    $newReceipt.payload_source_commit = $FixedPayloadCommit
    $newReceipt.payload_manifest_blob_sha = $FixedManifestBlob
    $receiptTemp = Join-Path $TempRoot 'v03-install-manifest.json'
    $newReceipt | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $receiptTemp -Encoding UTF8

    Copy-Item -LiteralPath $TargetPath -Destination $BundlerBackup -ErrorAction Stop
    [IO.File]::Replace($bundlerTemp,$TargetPath,$null,$true)
    $BundlerReplaced = $true
    if ((Get-GitBlobSha1 ([IO.File]::ReadAllBytes($TargetPath))) -cne $FixedBundlerHash) {
        throw 'Post-replacement evidence bundler hash verification failed.'
    }

    Copy-Item -LiteralPath $ReceiptPath -Destination $ReceiptBackup -ErrorAction Stop
    [IO.File]::Replace($receiptTemp,$ReceiptPath,$null,$true)
    $receiptReplaced = $true
    $finalReceipt = Get-Content -LiteralPath $ReceiptPath -Raw -Encoding UTF8 | ConvertFrom-Json
    if ([string]$finalReceipt.payload_source_commit -cne $FixedPayloadCommit -or
        [string]$finalReceipt.payload_manifest_blob_sha -cne $FixedManifestBlob) {
        throw 'Updated V0.3 receipt verification failed.'
    }

    Write-Host 'V03_EMPTY_LOG_BUNDLE_FIX_OK: empty optional logs are skipped and incomplete bundle folders are preserved for safe retry.'
    Write-Host ("Bundler backup: " + $BundlerBackup)
    Write-Host ("Receipt backup: " + $ReceiptBackup)
    Write-Host 'Only the V0.3 evidence bundler and its install receipt were updated. Existing run folders and original evidence were not modified.'
} catch {
    if ($receiptReplaced -and (Test-Path -LiteralPath $ReceiptBackup -PathType Leaf)) {
        try { Copy-Item -LiteralPath $ReceiptBackup -Destination $ReceiptPath -Force } catch { }
    }
    if ($BundlerReplaced -and (Test-Path -LiteralPath $BundlerBackup -PathType Leaf)) {
        try { Copy-Item -LiteralPath $BundlerBackup -Destination $TargetPath -Force } catch { }
    }
    throw
} finally {
    if (Test-Path -LiteralPath $TempRoot) {
        Remove-Item -LiteralPath $TempRoot -Recurse -Force
    }
}

#Requires -Version 5.1
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$Repository = 'sangengluo-ux/lucid-snooker-source'
$InstallRoot = [IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'LucidSnookerTestAgent'))
$VersionRoot = Join-Path $InstallRoot 'v0.3'
$AgentPath = Join-Path $VersionRoot 'Lucid-TestAgentV03.ps1'
$ReceiptPath = Join-Path $VersionRoot 'v03-install-manifest.json'
$PidPath = Join-Path $VersionRoot 'agent.pid'

$PreviousPayloadCommit = '1594e587b26616d2870d1c8598503e163f62bcbb'
$PreviousManifestBlob = 'da68129ab7db058479fcf8f846819a6de078820b'
$PreviousAgentBlob = '0790424fe7a3aac18024893f29a4c02aced33e5d'

$FixedPayloadCommit = '9a9b2fed3bc98942f474528558c81082d0a6837b'
$FixedManifestCommit = '1cb644e0382dd2b2804fae1ecfb1caaa4be56cb5'
$FixedManifestBlob = 'ac2c3cb4d6ae91f6e78a3da5137866ded2a3f4ea'
$FixedAgentBlob = '78300ffba4b34101497bb8a51b9d339ffcf7bc61'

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

foreach ($required in @($InstallRoot, $VersionRoot, $AgentPath, $ReceiptPath)) {
    if (-not (Test-Path -LiteralPath $required)) {
        throw "Required existing V0.3 install path is missing: $required"
    }
}
Assert-RegularDirectory $InstallRoot
Assert-RegularDirectory $VersionRoot
Assert-RegularFile $AgentPath
Assert-RegularFile $ReceiptPath

if (Test-Path -LiteralPath $PidPath -PathType Leaf) {
    try {
        $agentPid = [int](Get-Content -LiteralPath $PidPath -Raw)
        if ($agentPid -gt 0) {
            $running = Get-CimInstance Win32_Process -Filter ("ProcessId = {0}" -f $agentPid) -ErrorAction Stop
            if ($null -ne $running -and [string]$running.CommandLine -match 'Lucid-TestAgentV03\.ps1') {
                throw 'The V0.3 agent is still running. Use its safe-stop control before applying this hotfix.'
            }
        }
    } catch {
        if ($_.Exception.Message -like '*still running*') { throw }
    }
}

$receipt = Get-Content -LiteralPath $ReceiptPath -Raw -Encoding UTF8 | ConvertFrom-Json
if ($receipt.schema -cne 'lucid-snooker-v03-install-v1' -or
    $receipt.version -cne '0.3.0' -or
    $receipt.repository -cne $Repository -or
    $receipt.payload_source_commit -cne $PreviousPayloadCommit -or
    $receipt.payload_manifest_blob_sha -cne $PreviousManifestBlob -or
    [int]$receipt.verified_file_count -ne 15) {
    throw 'The local receipt does not match the expected queue-size-fixed V0.3 package. No files were changed.'
}
if (@($receipt.files).Count -ne 15) {
    throw 'The local V0.3 receipt does not contain exactly 15 files. No files were changed.'
}

$agentReceiptEntry = @($receipt.files | Where-Object { $_.relative_path -ceq 'Lucid-TestAgentV03.ps1' })
if ($agentReceiptEntry.Count -ne 1 -or [string]$agentReceiptEntry[0].git_blob_sha -cne $PreviousAgentBlob) {
    throw 'The local receipt does not pin the expected pre-state-save-fix agent. No files were changed.'
}
if ((Get-GitBlobSha1 ([IO.File]::ReadAllBytes($AgentPath))) -cne $PreviousAgentBlob) {
    throw 'The installed agent script is not the expected pre-state-save-fix version. No files were changed.'
}

$tempRoot = Join-Path $env:TEMP ('LucidV03StateFix-' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tempRoot | Out-Null
$agentBackup = $AgentPath + '.pre-state-fix-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.bak'
$receiptTemp = Join-Path $VersionRoot ('v03-install-manifest.' + [Guid]::NewGuid().ToString('N') + '.tmp')
$receiptBackup = Join-Path $VersionRoot ('v03-install-manifest.' + [Guid]::NewGuid().ToString('N') + '.bak')
$agentReplaced = $false
$receiptReplaced = $false

try {
    $manifestTemp = Join-Path $tempRoot 'V03_PAYLOAD_MANIFEST.json'
    $manifestUrl = "https://raw.githubusercontent.com/$Repository/$FixedManifestCommit/automation/local-agent/V03_PAYLOAD_MANIFEST.json"
    Invoke-WebRequest -UseBasicParsing -Uri $manifestUrl -OutFile $manifestTemp -TimeoutSec 30
    $manifestBytes = [IO.File]::ReadAllBytes($manifestTemp)
    if ((Get-GitBlobSha1 $manifestBytes) -cne $FixedManifestBlob) {
        throw 'Pinned hotfix manifest hash verification failed. No installed files were changed.'
    }
    $manifest = [IO.File]::ReadAllText($manifestTemp, [Text.Encoding]::UTF8) | ConvertFrom-Json
    if ($manifest.schema -cne 'lucid-snooker-v03-payload-v1' -or
        $manifest.version -cne '0.3.0' -or
        $manifest.repository -cne $Repository -or
        $manifest.payload_source_commit -cne $FixedPayloadCommit -or
        @($manifest.files).Count -ne 15) {
        throw 'Pinned hotfix manifest metadata is invalid. No installed files were changed.'
    }

    $manifestAgent = @($manifest.files | Where-Object { $_.path -ceq 'automation/local-agent/Lucid-TestAgentV03.ps1' })
    if ($manifestAgent.Count -ne 1 -or [string]$manifestAgent[0].git_blob_sha -cne $FixedAgentBlob) {
        throw 'The hotfix manifest does not pin the expected corrected agent script. No installed files were changed.'
    }

    foreach ($entry in $manifest.files) {
        $sourcePath = [string]$entry.path
        $prefix = 'automation/local-agent/'
        if (-not $sourcePath.StartsWith($prefix, [StringComparison]::Ordinal) -or
            $sourcePath.Contains('..') -or $sourcePath.Contains('\')) {
            throw "Unsafe payload path in hotfix manifest: $sourcePath"
        }
        $relative = $sourcePath.Substring($prefix.Length)
        $localPath = [IO.Path]::GetFullPath((Join-Path $VersionRoot $relative))
        $rootPrefix = [IO.Path]::GetFullPath($VersionRoot).TrimEnd('\') + '\'
        if (-not $localPath.StartsWith($rootPrefix, [StringComparison]::OrdinalIgnoreCase)) {
            throw "Payload path escaped V0.3 installation: $sourcePath"
        }
        if (-not (Test-Path -LiteralPath $localPath -PathType Leaf)) {
            throw "An installed V0.3 payload file is missing: $relative"
        }
        Assert-RegularFile $localPath
        $actual = Get-GitBlobSha1 ([IO.File]::ReadAllBytes($localPath))
        if ($relative -ceq 'Lucid-TestAgentV03.ps1') {
            if ($actual -cne $PreviousAgentBlob) {
                throw 'The installed agent script changed unexpectedly. No installed files were changed.'
            }
        } elseif ($actual -cne [string]$entry.git_blob_sha) {
            throw "An unrelated installed V0.3 payload file failed verification: $relative. No installed files were changed."
        }
    }

    $agentTemp = Join-Path $tempRoot 'Lucid-TestAgentV03.ps1'
    $agentUrl = "https://raw.githubusercontent.com/$Repository/$FixedPayloadCommit/automation/local-agent/Lucid-TestAgentV03.ps1"
    Invoke-WebRequest -UseBasicParsing -Uri $agentUrl -OutFile $agentTemp -TimeoutSec 30
    $agentBytes = [IO.File]::ReadAllBytes($agentTemp)
    if ((Get-GitBlobSha1 $agentBytes) -cne $FixedAgentBlob) {
        throw 'Corrected V0.3 agent hash verification failed. No installed files were changed.'
    }

    $tokens = $null
    $parseErrors = $null
    [System.Management.Automation.Language.Parser]::ParseFile($agentTemp, [ref]$tokens, [ref]$parseErrors) | Out-Null
    if ($parseErrors.Count -gt 0) {
        throw 'Corrected V0.3 agent failed PowerShell parser validation. No installed files were changed.'
    }

    $newReceipt = $receipt | ConvertTo-Json -Depth 8 | ConvertFrom-Json
    $newReceipt.payload_source_commit = $FixedPayloadCommit
    $newReceipt.payload_manifest_blob_sha = $FixedManifestBlob
    $newReceiptAgent = @($newReceipt.files | Where-Object { $_.relative_path -ceq 'Lucid-TestAgentV03.ps1' })
    if ($newReceiptAgent.Count -ne 1) { throw 'Could not update the V0.3 receipt agent entry safely.' }
    $newReceiptAgent[0].git_blob_sha = $FixedAgentBlob
    $newReceiptAgent[0].bytes = $agentBytes.Length
    $newReceipt | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $receiptTemp -Encoding UTF8

    Copy-Item -LiteralPath $AgentPath -Destination $agentBackup
    Move-Item -LiteralPath $agentTemp -Destination $AgentPath -Force
    $agentReplaced = $true
    if ((Get-GitBlobSha1 ([IO.File]::ReadAllBytes($AgentPath))) -cne $FixedAgentBlob) {
        throw 'Post-replacement agent hash verification failed.'
    }

    [IO.File]::Replace($receiptTemp, $ReceiptPath, $receiptBackup, $true)
    $receiptReplaced = $true
    $finalReceipt = Get-Content -LiteralPath $ReceiptPath -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($finalReceipt.payload_source_commit -cne $FixedPayloadCommit -or
        $finalReceipt.payload_manifest_blob_sha -cne $FixedManifestBlob) {
        throw 'Post-replacement V0.3 receipt verification failed.'
    }

    if (Test-Path -LiteralPath $receiptBackup -PathType Leaf) {
        try { Remove-Item -LiteralPath $receiptBackup -Force -ErrorAction Stop } catch { }
    }

    Write-Host 'V03_STATE_FIX_OK: corrected state persistence script installed and hash-verified.'
    Write-Host "Backup: $agentBackup"
    Write-Host 'Only the V0.3 agent script and its installation receipt were updated. Existing test runs and evidence were preserved.'
} catch {
    if ($receiptReplaced -and (Test-Path -LiteralPath $receiptBackup -PathType Leaf)) {
        try { Copy-Item -LiteralPath $receiptBackup -Destination $ReceiptPath -Force } catch { }
    }
    if ($agentReplaced -and (Test-Path -LiteralPath $agentBackup -PathType Leaf)) {
        try { Copy-Item -LiteralPath $agentBackup -Destination $AgentPath -Force } catch { }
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

#Requires -Version 5.1
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$Repository = 'sangengluo-ux/lucid-snooker-source'
$InstallRoot = Join-Path $env:LOCALAPPDATA 'LucidSnookerTestAgent'
$VersionRoot = Join-Path $InstallRoot 'v0.3'
$AgentPath = Join-Path $VersionRoot 'Lucid-TestAgentV03.ps1'
$ReceiptPath = Join-Path $VersionRoot 'v03-install-manifest.json'

$OldPayloadCommit = '422624d4205459cd79735e7d6278c0aa8df4deeb'
$OldManifestBlob = 'db989e0a71afcf23c490ff9a9c5700c4c7f28859'
$OldAgentBlob = '1b6c88d14414ab978c5139ba32f29dd20498e9b6'

$NewPayloadCommit = '1594e587b26616d2870d1c8598503e163f62bcbb'
$NewManifestCommit = '7067c8f8cd9634536d110c2c697d3839c5b5a9f7'
$NewManifestBlob = 'da68129ab7db058479fcf8f846819a6de078820b'
$NewAgentBlob = '0790424fe7a3aac18024893f29a4c02aced33e5d'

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

function Assert-NotReparsePoint([string]$Path) {
    $item = Get-Item -LiteralPath $Path -Force
    if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
        throw "Reparse-point path rejected: $Path"
    }
}

if (-not (Test-Path -LiteralPath $VersionRoot -PathType Container) -or
    -not (Test-Path -LiteralPath $AgentPath -PathType Leaf) -or
    -not (Test-Path -LiteralPath $ReceiptPath -PathType Leaf)) {
    throw 'The expected V0.3 installation or installation receipt is missing. No files were changed.'
}
Assert-NotReparsePoint $InstallRoot
Assert-NotReparsePoint $VersionRoot
Assert-NotReparsePoint $AgentPath
Assert-NotReparsePoint $ReceiptPath

$pidPath = Join-Path $VersionRoot 'agent.pid'
if (Test-Path -LiteralPath $pidPath -PathType Leaf) {
    try {
        $agentPid = [int](Get-Content -LiteralPath $pidPath -Raw)
        $running = Get-CimInstance Win32_Process -Filter ("ProcessId = {0}" -f $agentPid) -ErrorAction Stop
        if ($null -ne $running -and [string]$running.CommandLine -match 'Lucid-TestAgentV03\.ps1') {
            throw 'The V0.3 agent is still running. Close it safely before applying this hotfix.'
        }
    } catch {
        if ($_.Exception.Message -like '*still running*') { throw }
    }
}

$receipt = Get-Content -LiteralPath $ReceiptPath -Raw -Encoding UTF8 | ConvertFrom-Json
if ($receipt.schema -cne 'lucid-snooker-v03-install-v1' -or
    $receipt.version -cne '0.3.0' -or
    $receipt.repository -cne $Repository -or
    $receipt.payload_source_commit -cne $OldPayloadCommit -or
    $receipt.payload_manifest_blob_sha -cne $OldManifestBlob -or
    [int]$receipt.verified_file_count -ne 15) {
    throw 'The local V0.3 receipt does not match the expected original package. No files were changed.'
}
if (@($receipt.files).Count -ne 15) {
    throw 'The local V0.3 receipt does not contain exactly 15 verified files. No files were changed.'
}

$tempRoot = Join-Path $env:TEMP ('LucidV03QueueFix-' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tempRoot | Out-Null
try {
    $manifestTemp = Join-Path $tempRoot 'V03_PAYLOAD_MANIFEST.json'
    $manifestUrl = "https://raw.githubusercontent.com/$Repository/$NewManifestCommit/automation/local-agent/V03_PAYLOAD_MANIFEST.json"
    Invoke-WebRequest -UseBasicParsing -Uri $manifestUrl -OutFile $manifestTemp -TimeoutSec 30
    $manifestBytes = [IO.File]::ReadAllBytes($manifestTemp)
    if ((Get-GitBlobSha1 $manifestBytes) -cne $NewManifestBlob) {
        throw 'Hotfix manifest hash verification failed. No installed files were changed.'
    }
    $manifest = [IO.File]::ReadAllText($manifestTemp, [Text.Encoding]::UTF8) | ConvertFrom-Json
    if ($manifest.schema -cne 'lucid-snooker-v03-payload-v1' -or
        $manifest.version -cne '0.3.0' -or
        $manifest.repository -cne $Repository -or
        $manifest.payload_source_commit -cne $NewPayloadCommit -or
        @($manifest.files).Count -ne 15) {
        throw 'Hotfix manifest metadata is invalid. No installed files were changed.'
    }

    $agentEntry = @($manifest.files | Where-Object { $_.path -ceq 'automation/local-agent/Lucid-TestAgentV03.ps1' })
    if ($agentEntry.Count -ne 1 -or [string]$agentEntry[0].git_blob_sha -cne $NewAgentBlob) {
        throw 'Hotfix manifest does not pin the expected corrected agent script. No installed files were changed.'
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
            throw "Payload path escaped the V0.3 installation: $sourcePath"
        }
        if (-not (Test-Path -LiteralPath $localPath -PathType Leaf)) {
            throw "An installed V0.3 payload file is missing: $relative"
        }
        Assert-NotReparsePoint $localPath
        $actual = Get-GitBlobSha1 ([IO.File]::ReadAllBytes($localPath))
        if ($relative -ceq 'Lucid-TestAgentV03.ps1') {
            if ($actual -cne $OldAgentBlob) {
                throw 'The installed agent script is not the expected pre-hotfix version. No files were changed.'
            }
        } elseif ($actual -cne [string]$entry.git_blob_sha) {
            throw "An unrelated installed V0.3 payload file failed verification: $relative. No files were changed."
        }
    }

    $receiptAgent = @($receipt.files | Where-Object { $_.relative_path -ceq 'Lucid-TestAgentV03.ps1' })
    if ($receiptAgent.Count -ne 1 -or [string]$receiptAgent[0].git_blob_sha -cne $OldAgentBlob) {
        throw 'The V0.3 receipt does not pin the expected pre-hotfix agent script. No files were changed.'
    }

    $agentTemp = Join-Path $tempRoot 'Lucid-TestAgentV03.ps1'
    $agentUrl = "https://raw.githubusercontent.com/$Repository/$NewPayloadCommit/automation/local-agent/Lucid-TestAgentV03.ps1"
    Invoke-WebRequest -UseBasicParsing -Uri $agentUrl -OutFile $agentTemp -TimeoutSec 30
    $agentBytes = [IO.File]::ReadAllBytes($agentTemp)
    if ((Get-GitBlobSha1 $agentBytes) -cne $NewAgentBlob) {
        throw 'Corrected agent script hash verification failed. No installed files were changed.'
    }

    $tokens = $null
    $parseErrors = $null
    [System.Management.Automation.Language.Parser]::ParseFile($agentTemp, [ref]$tokens, [ref]$parseErrors) | Out-Null
    if ($parseErrors.Count -gt 0) {
        throw 'Corrected agent script failed PowerShell parser validation. No installed files were changed.'
    }

    $backupPath = $AgentPath + '.pre-queue-fix-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.bak'
    Copy-Item -LiteralPath $AgentPath -Destination $backupPath
    Move-Item -LiteralPath $agentTemp -Destination $AgentPath -Force
    if ((Get-GitBlobSha1 ([IO.File]::ReadAllBytes($AgentPath))) -cne $NewAgentBlob) {
        Copy-Item -LiteralPath $backupPath -Destination $AgentPath -Force
        throw 'Post-install verification failed; original agent script was restored.'
    }

    $receipt.payload_source_commit = $NewPayloadCommit
    $receipt.payload_manifest_blob_sha = $NewManifestBlob
    $receiptAgent[0].git_blob_sha = $NewAgentBlob
    $receiptAgent[0].bytes = (Get-Item -LiteralPath $AgentPath).Length
    $receiptTemp = Join-Path $tempRoot 'v03-install-manifest.json'
    $receipt | ConvertTo-Json -Depth 7 | Set-Content -LiteralPath $receiptTemp -Encoding UTF8
    Move-Item -LiteralPath $receiptTemp -Destination $ReceiptPath -Force

    Write-Host 'V03_QUEUE_FIX_OK: corrected agent script installed and hash-verified.'
    Write-Host "Backup: $backupPath"
    Write-Host 'Only the V0.3 agent script and its installation receipt were updated.'
} finally {
    if (Test-Path -LiteralPath $tempRoot) {
        Remove-Item -LiteralPath $tempRoot -Recurse -Force
    }
}

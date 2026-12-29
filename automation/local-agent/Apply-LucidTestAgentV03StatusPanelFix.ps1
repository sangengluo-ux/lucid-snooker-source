#Requires -Version 5.1
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$Repository = 'sangengluo-ux/lucid-snooker-source'
$PreviousPayloadCommit = '9a9b2fed3bc98942f474528558c81082d0a6837b'
$PreviousManifestBlob = 'ac2c3cb4d6ae91f6e78a3da5137866ded2a3f4ea'
$PreviousControlBlob = '273c895d40964ddde9ef6ad80717c674821ebadd'
$FixedPayloadCommit = 'a2a7c9ba87db3696e2a660ed89e5c0a618396be1'
$FixedManifestCommit = '234b3312ad2efb58c92863b9ba27fd9e376a5f37'
$FixedManifestBlob = '45290ebfc81aa52ed914466e6e6327c03d57e9e3'
$FixedControlBlob = '550bfbb439ce5bb9fea4171e4cdbd823e0143fd9'

$InstallRoot = [IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'LucidSnookerTestAgent'))
$VersionRoot = Join-Path $InstallRoot 'v0.3'
$ControlPath = Join-Path $VersionRoot 'Lucid-TestAgentV03-Control.ps1'
$AgentPath = Join-Path $VersionRoot 'Lucid-TestAgentV03.ps1'
$ReceiptPath = Join-Path $VersionRoot 'v03-install-manifest.json'
$PidPath = Join-Path $VersionRoot 'agent.pid'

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

foreach ($required in @($InstallRoot,$VersionRoot,$ControlPath,$AgentPath,$ReceiptPath)) {
    if (-not (Test-Path -LiteralPath $required)) {
        throw "Required existing V0.3 install path is missing: $required"
    }
}
Assert-RegularDirectory $InstallRoot
Assert-RegularDirectory $VersionRoot
Assert-RegularFile $ControlPath
Assert-RegularFile $AgentPath
Assert-RegularFile $ReceiptPath

if (Test-Path -LiteralPath $PidPath -PathType Leaf) {
    try {
        $agentPid = [int](Get-Content -LiteralPath $PidPath -Raw)
        if ($agentPid -gt 0) {
            $runningAgent = Get-CimInstance Win32_Process -Filter ("ProcessId = {0}" -f $agentPid) -ErrorAction Stop
            if ($null -ne $runningAgent -and [string]$runningAgent.CommandLine -match 'Lucid-TestAgentV03\.ps1') {
                throw 'V0.3 agent is still running. Safely stop it before applying the panel update.'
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
    throw 'The V0.3 control panel is still open. Close the panel after safely stopping the agent, then run this update again.'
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

$oldControlEntry = @($receipt.files | Where-Object { $_.relative_path -ceq 'Lucid-TestAgentV03-Control.ps1' })
$fixedAgentEntry = @($receipt.files | Where-Object { $_.relative_path -ceq 'Lucid-TestAgentV03.ps1' })
if ($oldControlEntry.Count -ne 1 -or [string]$oldControlEntry[0].git_blob_sha -cne $PreviousControlBlob -or
    $fixedAgentEntry.Count -ne 1 -or [string]$fixedAgentEntry[0].git_blob_sha -cne '78300ffba4b34101497bb8a51b9d339ffcf7bc61') {
    throw 'Local receipt does not contain the expected control-panel and state-fix agent hashes. No files were changed.'
}
if ((Get-GitBlobSha1 ([IO.File]::ReadAllBytes($ControlPath))) -cne $PreviousControlBlob) {
    throw 'Installed control panel is not the expected original V0.3 panel. No files were changed.'
}

$tempRoot = Join-Path $env:TEMP ('LucidV03PanelFix-' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tempRoot | Out-Null
$manifestTemp = Join-Path $tempRoot 'V03_PAYLOAD_MANIFEST.json'
$controlTemp = Join-Path $tempRoot 'Lucid-TestAgentV03-Control.ps1'
$receiptTemp = Join-Path $VersionRoot ('v03-install-manifest.' + [Guid]::NewGuid().ToString('N') + '.tmp')
$controlBackup = $ControlPath + '.pre-status-panel-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.bak'
$receiptBackup = $ReceiptPath + '.' + [Guid]::NewGuid().ToString('N') + '.bak'
$controlReplaced = $false
$receiptReplaced = $false

try {
    $manifestUrl = "https://raw.githubusercontent.com/$Repository/$FixedManifestCommit/automation/local-agent/V03_PAYLOAD_MANIFEST.json"
    Invoke-WebRequest -UseBasicParsing -Uri $manifestUrl -OutFile $manifestTemp -TimeoutSec 30
    $manifestBytes = [IO.File]::ReadAllBytes($manifestTemp)
    if ((Get-GitBlobSha1 $manifestBytes) -cne $FixedManifestBlob) {
        throw 'Pinned V0.3 panel manifest hash verification failed. No installed files were changed.'
    }
    $manifest = [IO.File]::ReadAllText($manifestTemp, [Text.Encoding]::UTF8) | ConvertFrom-Json
    if ($manifest.schema -cne 'lucid-snooker-v03-payload-v1' -or
        $manifest.version -cne '0.3.0' -or
        $manifest.repository -cne $Repository -or
        $manifest.payload_source_commit -cne $FixedPayloadCommit -or
        @($manifest.files).Count -ne 15) {
        throw 'Pinned V0.3 panel manifest metadata is invalid. No installed files were changed.'
    }

    $manifestControl = @($manifest.files | Where-Object { $_.path -ceq 'automation/local-agent/Lucid-TestAgentV03-Control.ps1' })
    if ($manifestControl.Count -ne 1 -or [string]$manifestControl[0].git_blob_sha -cne $FixedControlBlob) {
        throw 'Manifest does not pin the expected status-notification panel. No installed files were changed.'
    }

    foreach ($entry in $manifest.files) {
        $sourcePath = [string]$entry.path
        $prefix = 'automation/local-agent/'
        if (-not $sourcePath.StartsWith($prefix, [StringComparison]::Ordinal) -or
            $sourcePath.Contains('..') -or $sourcePath.Contains('\')) {
            throw "Unsafe payload path in manifest: $sourcePath"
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
        if ($relative -ceq 'Lucid-TestAgentV03-Control.ps1') {
            if ($actual -cne $PreviousControlBlob) {
                throw 'Installed control panel changed unexpectedly. No installed files were changed.'
            }
        } elseif ($actual -cne [string]$entry.git_blob_sha) {
            throw "An unrelated installed V0.3 payload file failed verification: $relative. No installed files were changed."
        }
    }

    $controlUrl = "https://raw.githubusercontent.com/$Repository/$FixedPayloadCommit/automation/local-agent/Lucid-TestAgentV03-Control.ps1"
    Invoke-WebRequest -UseBasicParsing -Uri $controlUrl -OutFile $controlTemp -TimeoutSec 30
    $controlBytes = [IO.File]::ReadAllBytes($controlTemp)
    if ((Get-GitBlobSha1 $controlBytes) -cne $FixedControlBlob) {
        throw 'Updated control panel hash verification failed. No installed files were changed.'
    }
    $tokens = $null
    $parseErrors = $null
    [System.Management.Automation.Language.Parser]::ParseFile($controlTemp, [ref]$tokens, [ref]$parseErrors) | Out-Null
    if ($parseErrors.Count -gt 0) {
        throw 'Updated control panel failed PowerShell parser validation. No installed files were changed.'
    }

    $newReceipt = $receipt | ConvertTo-Json -Depth 8 | ConvertFrom-Json
    $newReceipt.payload_source_commit = $FixedPayloadCommit
    $newReceipt.payload_manifest_blob_sha = $FixedManifestBlob
    $newControlEntry = @($newReceipt.files | Where-Object { $_.relative_path -ceq 'Lucid-TestAgentV03-Control.ps1' })
    if ($newControlEntry.Count -ne 1) { throw 'Could not update the V0.3 control-panel receipt entry safely.' }
    $oldBytes = [IO.File]::ReadAllBytes($ControlPath).Length
    $newControlEntry[0].git_blob_sha = $FixedControlBlob
    $newControlEntry[0].bytes = $controlBytes.Length
    $newReceipt.total_bytes = [int64]$newReceipt.total_bytes - [int64]$oldBytes + [int64]$controlBytes.Length
    $newReceipt | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $receiptTemp -Encoding UTF8

    Copy-Item -LiteralPath $ControlPath -Destination $controlBackup
    Move-Item -LiteralPath $controlTemp -Destination $ControlPath -Force
    $controlReplaced = $true
    if ((Get-GitBlobSha1 ([IO.File]::ReadAllBytes($ControlPath))) -cne $FixedControlBlob) {
        throw 'Post-replacement control-panel hash verification failed.'
    }

    [IO.File]::Replace($receiptTemp, $ReceiptPath, $receiptBackup, $true)
    $receiptReplaced = $true
    $finalReceipt = Get-Content -LiteralPath $ReceiptPath -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($finalReceipt.payload_source_commit -cne $FixedPayloadCommit -or
        $finalReceipt.payload_manifest_blob_sha -cne $FixedManifestBlob) {
        throw 'Post-replacement V0.3 receipt verification failed.'
    }

    Write-Host 'V03_STATUS_PANEL_FIX_OK: Chinese task phases and completion/failure alerts are installed.'
    Write-Host "Control panel backup: $controlBackup"
    Write-Host 'Only the V0.3 control panel and its installation receipt were updated.'
    Write-Host 'The agent, project files, previous run folders and evidence were not changed.'
} catch {
    if ($receiptReplaced -and (Test-Path -LiteralPath $receiptBackup -PathType Leaf)) {
        try { Copy-Item -LiteralPath $receiptBackup -Destination $ReceiptPath -Force } catch { }
    }
    if ($controlReplaced -and (Test-Path -LiteralPath $controlBackup -PathType Leaf)) {
        try { Copy-Item -LiteralPath $controlBackup -Destination $ControlPath -Force } catch { }
    }
    throw
} finally {
    if (Test-Path -LiteralPath $tempRoot) {
        Remove-Item -LiteralPath $tempRoot -Recurse -Force
    }
    if (Test-Path -LiteralPath $receiptTemp -PathType Leaf) {
        Remove-Item -LiteralPath $receiptTemp -Force -ErrorAction SilentlyContinue
    }
    if (Test-Path -LiteralPath $receiptBackup -PathType Leaf) {
        Remove-Item -LiteralPath $receiptBackup -Force -ErrorAction SilentlyContinue
    }
}

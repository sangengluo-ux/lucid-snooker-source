#Requires -Version 5.1
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$Repository = 'sangengluo-ux/lucid-snooker-source'
$AgentCommit = 'd143ee08d7cdd5d5e02c0b62040f65fdecc10ef9'
$ExpectedAgentBlobSha = 'f13ee17a93cdbff29eff5b4b8827a34cd63a5f60'
$InstallRoot = [IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'LucidSnookerTestAgent\v0.3'))
$AgentPath = Join-Path $InstallRoot 'Lucid-TestAgentV03.ps1'
$ReceiptPath = Join-Path $InstallRoot 'v03-install-manifest.json'
$StopPath = Join-Path $InstallRoot 'stop.request'
$MutexName = 'Local\LucidSnookerTestAgent_v03'
$RawUrl = "https://raw.githubusercontent.com/$Repository/$AgentCommit/automation/local-agent/Lucid-TestAgentV03.ps1"
$TempPath = Join-Path $InstallRoot ('Lucid-TestAgentV03.ps1.repair-' + [Guid]::NewGuid().ToString('N') + '.tmp')
$BackupPath = Join-Path $InstallRoot ('Lucid-TestAgentV03.ps1.pre-recovery-' + [DateTime]::UtcNow.ToString('yyyyMMddTHHmmssfffZ') + '.bak')

function Get-GitBlobSha1([byte[]]$Bytes) {
    $header = [Text.Encoding]::ASCII.GetBytes(('blob ' + $Bytes.Length + [char]0))
    $object = New-Object byte[] ($header.Length + $Bytes.Length)
    [Buffer]::BlockCopy($header, 0, $object, 0, $header.Length)
    [Buffer]::BlockCopy($Bytes, 0, $object, $header.Length, $Bytes.Length)
    $sha = [Security.Cryptography.SHA1]::Create()
    try {
        return ([BitConverter]::ToString($sha.ComputeHash($object))).Replace('-', '').ToLowerInvariant()
    } finally {
        $sha.Dispose()
    }
}

function Assert-RegularPath([string]$Path, [bool]$MustExist = $true) {
    if ($MustExist -and -not (Test-Path -LiteralPath $Path)) {
        throw "Required V0.3 installation path is missing: $Path"
    }
    if (Test-Path -LiteralPath $Path) {
        $item = Get-Item -LiteralPath $Path -Force
        if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
            throw "V0.3 recovery updater rejected a reparse point: $Path"
        }
    }
}

if ([string]::IsNullOrWhiteSpace($env:LOCALAPPDATA)) { throw 'LOCALAPPDATA is unavailable.' }
Assert-RegularPath -Path $InstallRoot
Assert-RegularPath -Path $AgentPath
Assert-RegularPath -Path $ReceiptPath

$receipt = Get-Content -LiteralPath $ReceiptPath -Raw -Encoding UTF8 | ConvertFrom-Json
if ([string]$receipt.schema -cne 'lucid-snooker-v03-install-v1' -or
    [string]$receipt.version -cne '0.3.0' -or
    [int]$receipt.verified_file_count -ne 15) {
    throw 'The existing V0.3 installation receipt does not match the reviewed package. No files were changed.'
}

# Ask the running agent to stop through its own safe-stop path. Never terminate
# PowerShell or Godot processes from this updater.
$mutex = $null
$mutexOwned = $false
try {
    try {
        $mutex = [Threading.Mutex]::OpenExisting($MutexName)
    } catch [Threading.WaitHandleCannotBeOpenedException] {
        $mutex = $null
    }

    if ($null -ne $mutex) {
        try {
            try {
                $mutexOwned = $mutex.WaitOne(0)
            } catch [Threading.AbandonedMutexException] {
                $mutexOwned = $true
            }

            if (-not $mutexOwned) {
                Set-Content -LiteralPath $StopPath -Value 'safe-stop-before-v03-recovery-update' -Encoding ASCII
                $deadline = [DateTime]::UtcNow.AddSeconds(120)
                while (-not $mutexOwned -and [DateTime]::UtcNow -lt $deadline) {
                    try {
                        $mutexOwned = $mutex.WaitOne(1000)
                    } catch [Threading.AbandonedMutexException] {
                        $mutexOwned = $true
                    }
                }
                if (-not $mutexOwned) {
                    throw 'V0.3 agent did not release its safe-stop mutex within 120 seconds. The installed script was not changed.'
                }
            }
        } finally {
            if ($mutexOwned) { $mutex.ReleaseMutex() }
            $mutex.Dispose()
        }
    }
} catch {
    throw
}

[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$request = [Net.HttpWebRequest]::Create([Uri]$RawUrl)
$request.Method = 'GET'
$request.UserAgent = 'LucidSnookerV03-RecoveryUpdater/0.3'
$request.Timeout = 60000
$request.ReadWriteTimeout = 60000
$request.Headers.Add('Cache-Control', 'no-cache')
$response = $null
$memory = New-Object IO.MemoryStream
try {
    $response = $request.GetResponse()
    if ([int]$response.StatusCode -ne 200) {
        throw "Pinned V0.3 agent download failed: HTTP $([int]$response.StatusCode)"
    }
    $response.GetResponseStream().CopyTo($memory)
    $bytes = $memory.ToArray()
} finally {
    if ($response) { $response.Close() }
    $memory.Dispose()
}

if ($bytes.Length -lt 10000 -or $bytes.Length -gt 2000000) {
    throw 'Downloaded V0.3 agent size is outside the reviewed range.'
}
$actualBlobSha = Get-GitBlobSha1 $bytes
if ($actualBlobSha -cne $ExpectedAgentBlobSha) {
    throw "Pinned V0.3 agent Git blob SHA mismatch. Expected $ExpectedAgentBlobSha, received $actualBlobSha. The installed file was not changed."
}

[IO.File]::WriteAllBytes($TempPath, $bytes)
Assert-RegularPath -Path $TempPath
$tokens = $null
$parseErrors = $null
[System.Management.Automation.Language.Parser]::ParseFile($TempPath, [ref]$tokens, [ref]$parseErrors) | Out-Null
if ($parseErrors.Count -gt 0) {
    throw 'Downloaded V0.3 agent failed the Windows PowerShell parser. The installed file was not changed.'
}

$downloadedText = [Text.Encoding]::UTF8.GetString($bytes)
foreach ($marker in @(
    'BACKFILL_STATE_RECOVERY_SKIPPED_REASON=TASK_ID_MISMATCH',
    'BACKFILL_STATE_RECOVERY_SKIPPED_REASON=RUN_DIRECTORY_MISMATCH',
    'BACKFILL_STATE_RECOVERY_RUN_PATH_RECONCILED',
    'BACKFILL_STATE_RECOVERY_NOT_APPLIED',
    'CURRENT_TASK_COMPLETED_FROM_VERIFIED_BACKFILL'
)) {
    if (-not $downloadedText.Contains($marker)) {
        throw "Downloaded V0.3 agent is missing a required recovery marker: $marker"
    }
}

# File.Replace is atomic on the same volume and preserves the previous script.
[IO.File]::Replace($TempPath, $AgentPath, $BackupPath, $true)
Assert-RegularPath -Path $AgentPath
Assert-RegularPath -Path $BackupPath
$installedBlobSha = Get-GitBlobSha1 ([IO.File]::ReadAllBytes($AgentPath))
if ($installedBlobSha -cne $ExpectedAgentBlobSha) {
    throw "Post-update V0.3 agent verification failed. Previous script backup remains at $BackupPath."
}

Write-Output 'V03_RECOVERY_UPDATE_OK'
Write-Output ("V03_AGENT_BLOB_SHA=" + $installedBlobSha)
Write-Output ("V03_PREVIOUS_SCRIPT_BACKUP=" + $BackupPath)
Write-Output 'V03_UPDATE_SCOPE=LucidSnookerTestAgent\v0.3\Lucid-TestAgentV03.ps1 only'
Write-Output 'V03_AGENT_NOT_STARTED=true'

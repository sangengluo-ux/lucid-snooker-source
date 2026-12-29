[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$RunDirectory
)

$ErrorActionPreference = 'Stop'
$Repository = 'sangengluo-ux/lucid-snooker-source'
$SourceBranch = 'visual/broadcast-ultra'
$OwnedRoot = [IO.Path]::GetFullPath('D:\Godot\test\LucidSnookerTestAgent\runs')
$RunPath = [IO.Path]::GetFullPath($RunDirectory)
$OwnedPrefix = $OwnedRoot.TrimEnd('\') + '\'

if (-not (Test-Path -LiteralPath $OwnedRoot -PathType Container)) {
    throw 'Agent-owned runs root does not exist.'
}
$ownedItem = Get-Item -LiteralPath $OwnedRoot -Force
if (($ownedItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
    throw 'Agent-owned runs root reparse point rejected.'
}
if (-not $RunPath.StartsWith($OwnedPrefix, [StringComparison]::OrdinalIgnoreCase)) {
    throw 'RunDirectory must be a child of the fixed agent-owned runs root.'
}
if (-not (Test-Path -LiteralPath $RunPath -PathType Container)) {
    throw 'RunDirectory must already exist.'
}

# Reject redirected directories between the run folder and the fixed owned root.
$cursor = $RunPath
while ($cursor.StartsWith($OwnedPrefix, [StringComparison]::OrdinalIgnoreCase)) {
    $item = Get-Item -LiteralPath $cursor -Force
    if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
        throw "Reparse point rejected: $cursor"
    }
    $parent = Split-Path -Parent $cursor
    if ([string]::IsNullOrWhiteSpace($parent) -or $parent -eq $cursor) { break }
    $cursor = $parent
}

$ManifestPath = Join-Path $PSScriptRoot 'VISUAL_SOURCE_ALLOWLIST.json'
if (-not (Test-Path -LiteralPath $ManifestPath -PathType Leaf)) {
    throw 'Pinned visual source allowlist is missing beside this script.'
}
$ManifestBytes = [IO.File]::ReadAllBytes($ManifestPath)
$ManifestHash = (Get-FileHash -LiteralPath $ManifestPath -Algorithm SHA256).Hash.ToLowerInvariant()
$manifestHeader = [Text.Encoding]::ASCII.GetBytes(('blob ' + $ManifestBytes.Length + [char]0))
$manifestObject = New-Object byte[] ($manifestHeader.Length + $ManifestBytes.Length)
[Buffer]::BlockCopy($manifestHeader, 0, $manifestObject, 0, $manifestHeader.Length)
[Buffer]::BlockCopy($ManifestBytes, 0, $manifestObject, $manifestHeader.Length, $ManifestBytes.Length)
$manifestSha1 = [Security.Cryptography.SHA1]::Create()
try { $manifestBlob = ([BitConverter]::ToString($manifestSha1.ComputeHash($manifestObject))).Replace('-', '').ToLowerInvariant() }
finally { $manifestSha1.Dispose() }
if ($manifestBlob -ne '75b5ffc6f2c3b924b9f1a532b496c9b05a2909bf') { throw 'Pinned allowlist Git blob SHA-1 mismatch.' }
$Manifest = [Text.Encoding]::UTF8.GetString($ManifestBytes) | ConvertFrom-Json
if ($Manifest.schema -ne 'lucid-visual-source-allowlist-v1' -or
    $Manifest.repository -ne $Repository -or
    $Manifest.branch -ne $SourceBranch -or
    $Manifest.source_commit -ne '8b0666291d563073992bad4fa454220266b0c8af') {
    throw 'Pinned source manifest identity or commit is not the reviewed value.'
}
if (-not ($Manifest.files -is [array]) -or $Manifest.files.Count -lt 1) {
    throw 'Source manifest has no allowlisted files.'
}

$TargetRoot = Join-Path $RunPath 'source'
if (Test-Path -LiteralPath $TargetRoot) {
    throw 'Run source folder already exists; refusing to overwrite or mix staged files.'
}
New-Item -ItemType Directory -Path $TargetRoot | Out-Null

$verified = New-Object System.Collections.Generic.List[object]
$totalBytes = [int64]0
foreach ($entry in $Manifest.files) {
    $relative = [string]$entry.path
    $expectedBlob = [string]$entry.git_blob_sha
    if ([string]::IsNullOrWhiteSpace($relative) -or
        $relative.StartsWith('/') -or
        $relative.Contains('\') -or
        $relative -match '(^|/)\.\.?(/|$)' -or
        $relative -notmatch '^[A-Za-z0-9._/-]+$' -or
        $expectedBlob -notmatch '^[0-9a-f]{40}$') {
        throw "Unsafe or malformed allowlist entry rejected: $relative"
    }

    $destination = Join-Path $TargetRoot ($relative.Replace('/', [IO.Path]::DirectorySeparatorChar))
    $destinationFull = [IO.Path]::GetFullPath($destination)
    $targetPrefix = [IO.Path]::GetFullPath($TargetRoot).TrimEnd('\') + '\'
    if (-not $destinationFull.StartsWith($targetPrefix, [StringComparison]::OrdinalIgnoreCase)) {
        throw "Allowlist path escaped staging root: $relative"
    }
    $parent = Split-Path -Parent $destinationFull
    if (-not (Test-Path -LiteralPath $parent -PathType Container)) {
        New-Item -ItemType Directory -Force -Path $parent | Out-Null
    }

    # Check every existing parent component for reparse points before writing.
    $check = $parent
    while ($check.StartsWith($targetPrefix, [StringComparison]::OrdinalIgnoreCase)) {
        $dirItem = Get-Item -LiteralPath $check -Force
        if (($dirItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
            throw "Staging path reparse point rejected: $check"
        }
        $next = Split-Path -Parent $check
        if ([string]::IsNullOrWhiteSpace($next) -or $next -eq $check) { break }
        $check = $next
    }
    if (Test-Path -LiteralPath $destinationFull) {
        throw "Destination already exists; refusing overwrite: $relative"
    }

    $uri = 'https://raw.githubusercontent.com/' + $Repository + '/' + $Manifest.source_commit + '/' + $relative
    Invoke-WebRequest -Uri $uri -OutFile $destinationFull -UseBasicParsing -TimeoutSec 60

    $bytes = [IO.File]::ReadAllBytes($destinationFull)
    $header = [Text.Encoding]::ASCII.GetBytes(('blob ' + $bytes.Length + [char]0))
    $gitObject = New-Object byte[] ($header.Length + $bytes.Length)
    [Buffer]::BlockCopy($header, 0, $gitObject, 0, $header.Length)
    [Buffer]::BlockCopy($bytes, 0, $gitObject, $header.Length, $bytes.Length)
    $sha1 = [Security.Cryptography.SHA1]::Create()
    try {
        $actualBlob = ([BitConverter]::ToString($sha1.ComputeHash($gitObject))).Replace('-', '').ToLowerInvariant()
    } finally {
        $sha1.Dispose()
    }
    if ($actualBlob -ne $expectedBlob) {
        throw "Git blob verification failed for $relative. Expected $expectedBlob, got $actualBlob."
    }
    $totalBytes += $bytes.Length
    $verified.Add([pscustomobject]@{
        path = $relative
        git_blob_sha = $actualBlob
        bytes = $bytes.Length
    })
    Write-Output "SOURCE_FILE_VERIFIED $relative"
}

$record = [ordered]@{
    schema = 'lucid-visual-source-stage-v1'
    repository = $Repository
    branch = $SourceBranch
    commit = $Manifest.source_commit
    allowlist_sha256 = $ManifestHash
    verified_file_count = $verified.Count
    total_bytes = $totalBytes
    files = @($verified)
    created_utc = [DateTime]::UtcNow.ToString('o')
    source_downloaded_from_fixed_raw_host = $true
    unlisted_files_downloaded = $false
    production_project_config_copied = $false
}
$recordPath = Join-Path $TargetRoot 'source-stage-manifest.json'
$record | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $recordPath -Encoding UTF8
Write-Output "SOURCE_STAGE_VERIFIED files=$($verified.Count) bytes=$totalBytes"
Write-Output "SOURCE_STAGE_MANIFEST=$recordPath"

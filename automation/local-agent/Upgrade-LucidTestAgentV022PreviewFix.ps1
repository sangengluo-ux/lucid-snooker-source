[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$Repository = 'sangengluo-ux/lucid-snooker-source'
$InstallRoot = [IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'LucidSnookerTestAgent'))
$VersionRoot = Join-Path $InstallRoot 'v0.2'
$ManifestPath = 'automation/local-agent/V02_PAYLOAD_MANIFEST.json'
$LegacyManifestCommit = '081403c5a0cf7e95d07eb4be02661e7c2a34801f'
$LegacyManifestBlobSha = '9de478f593468ee6db13aa41dd01b4b86b8e3a7e'
$LegacyPayloadCommit = '5cd3420ad6394a73505adad6b075e75d1033f213'
$ManifestCommit = 'de326f18d96547fe23309edebab1121ffbdbdd51'
$ManifestBlobSha = '6c114f191c035556ef163804c69fad3dde95c82f'
$ExpectedPayloadCommit = '861f7364fcd5a2972c8568d4a4a7e17757853bc2'
$StagingRoot = $null

function Get-GitBlobSha1([byte[]]$Bytes) {
    $header = [Text.Encoding]::ASCII.GetBytes(('blob ' + $Bytes.Length + [char]0))
    $gitObject = New-Object byte[] ($header.Length + $Bytes.Length)
    [Buffer]::BlockCopy($header, 0, $gitObject, 0, $header.Length)
    [Buffer]::BlockCopy($Bytes, 0, $gitObject, $header.Length, $Bytes.Length)
    $algorithm = [Security.Cryptography.SHA1]::Create()
    try { return ([BitConverter]::ToString($algorithm.ComputeHash($gitObject))).Replace('-', '').ToLowerInvariant() }
    finally { $algorithm.Dispose() }
}

function Get-PinnedRawBytes([string]$Url) {
    $uri = [Uri]::new($Url)
    if ($uri.Scheme -ne 'https' -or $uri.Host -ne 'raw.githubusercontent.com') { throw 'Only the pinned raw.githubusercontent.com host is allowed.' }
    $request = [Net.HttpWebRequest]::Create($uri)
    $request.Method = 'GET'
    $request.UserAgent = 'LucidSnookerV022PreviewFix/1.0'
    $request.Timeout = 60000
    $request.ReadWriteTimeout = 60000
    $response = $null
    $memory = New-Object IO.MemoryStream
    try {
        $response = $request.GetResponse()
        if ([int]$response.StatusCode -ne 200) { throw 'Pinned raw download did not return HTTP 200.' }
        $response.GetResponseStream().CopyTo($memory)
        return ,$memory.ToArray()
    } finally {
        if ($response) { $response.Close() }
        $memory.Dispose()
    }
}

function Get-ManifestRelativePath([string]$SourcePath) {
    if ($SourcePath -notmatch '^automation/local-agent/[A-Za-z0-9._/-]+$' -or
        $SourcePath -match '(^|/)\.\.?(/|$)' -or $SourcePath.Contains('\')) {
        throw "Unsafe V0.2 payload path rejected: $SourcePath"
    }
    $relative = $SourcePath.Substring('automation/local-agent/'.Length)
    if ([string]::IsNullOrWhiteSpace($relative)) { throw 'Empty V0.2 payload path rejected.' }
    return $relative
}

function Assert-PathTreeNoReparse([string]$BasePath, [string]$TargetPath) {
    $base = [IO.Path]::GetFullPath($BasePath)
    $target = [IO.Path]::GetFullPath($TargetPath)
    $prefix = $base.TrimEnd('\') + '\'
    if (-not $target.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase) -and $target -ine $base) { throw 'Update path escaped the installed V0.2 directory.' }
    $cursor = $target
    while ($cursor.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase) -or $cursor -ieq $base) {
        if (Test-Path -LiteralPath $cursor) {
            $item = Get-Item -LiteralPath $cursor -Force
            if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw "Reparse point rejected: $cursor" }
        }
        $parent = Split-Path -Parent $cursor
        if ([string]::IsNullOrWhiteSpace($parent) -or $parent -eq $cursor) { break }
        $cursor = $parent
    }
}

if ([string]::IsNullOrWhiteSpace($env:LOCALAPPDATA) -or -not (Test-Path -LiteralPath $InstallRoot -PathType Container)) { throw 'Existing Lucid Snooker V0.2 installation was not found.' }
Assert-PathTreeNoReparse -BasePath $InstallRoot -TargetPath $VersionRoot
$receiptPath = Join-Path $VersionRoot 'v02-install-manifest.json'
Assert-PathTreeNoReparse -BasePath $VersionRoot -TargetPath $receiptPath
if (-not (Test-Path -LiteralPath $receiptPath -PathType Leaf)) { throw 'V0.2 install receipt is missing; refusing to modify the installation.' }
$receipt = Get-Content -LiteralPath $receiptPath -Raw -Encoding UTF8 | ConvertFrom-Json
if ($receipt.schema -ne 'lucid-snooker-v02-install-v1' -or $receipt.verified_file_count -ne 13) { throw 'V0.2 install receipt identity is invalid.' }

[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Write-Host 'Verifying the pinned V0.2.2 package manifest...'
$newManifestUrl = 'https://raw.githubusercontent.com/' + $Repository + '/' + $ManifestCommit + '/' + $ManifestPath
$newManifestBytes = Get-PinnedRawBytes $newManifestUrl
if ((Get-GitBlobSha1 $newManifestBytes) -ne $ManifestBlobSha) { throw 'V0.2.2 manifest Git blob SHA mismatch.' }
$newManifest = [Text.Encoding]::UTF8.GetString($newManifestBytes) | ConvertFrom-Json
if ($newManifest.schema -ne 'lucid-snooker-v02-payload-v1' -or
    $newManifest.version -ne '0.2.2' -or
    $newManifest.repository -ne $Repository -or
    $newManifest.payload_source_commit -ne $ExpectedPayloadCommit -or
    $newManifest.files.Count -ne 13 -or
    $newManifest.modifies_v01_monitor -ne $false -or $newManifest.starts_capture -ne $false) {
    throw 'V0.2.2 manifest identity or safety contract is invalid.'
}

if ($receipt.version -eq '0.2.2' -and $receipt.payload_source_commit -eq $ExpectedPayloadCommit -and $receipt.payload_manifest_blob_sha -eq $ManifestBlobSha) {
    foreach ($entry in $newManifest.files) {
        $relative = Get-ManifestRelativePath ([string]$entry.path)
        $localPath = Join-Path $VersionRoot ($relative.Replace('/', [IO.Path]::DirectorySeparatorChar))
        Assert-PathTreeNoReparse -BasePath $VersionRoot -TargetPath $localPath
        if (-not (Test-Path -LiteralPath $localPath -PathType Leaf) -or (Get-GitBlobSha1 ([IO.File]::ReadAllBytes($localPath))) -ne [string]$entry.git_blob_sha) {
            throw "Installed V0.2.2 payload hash mismatch: $relative"
        }
    }
    Write-Host 'V02_UPGRADE_ALREADY_CURRENT'
    return
}

if ($receipt.version -ne '0.2.2' -or $receipt.payload_source_commit -ne $LegacyPayloadCommit -or $receipt.payload_manifest_blob_sha -ne $LegacyManifestBlobSha) {
    throw 'Only the exact verified V0.2.2 installation can be upgraded by this helper.'
}

Write-Host 'Verifying the previous V0.2.2 manifest and all 13 installed files...'
$legacyManifestUrl = 'https://raw.githubusercontent.com/' + $Repository + '/' + $LegacyManifestCommit + '/' + $ManifestPath
$legacyManifestBytes = Get-PinnedRawBytes $legacyManifestUrl
if ((Get-GitBlobSha1 $legacyManifestBytes) -ne $LegacyManifestBlobSha) { throw 'V0.2.2 manifest Git blob SHA mismatch.' }
$legacyManifest = [Text.Encoding]::UTF8.GetString($legacyManifestBytes) | ConvertFrom-Json
if ($legacyManifest.schema -ne 'lucid-snooker-v02-payload-v1' -or $legacyManifest.version -ne '0.2.2' -or
    $legacyManifest.repository -ne $Repository -or $legacyManifest.payload_source_commit -ne $LegacyPayloadCommit -or $legacyManifest.files.Count -ne 13) {
    throw 'V0.2.2 manifest identity is invalid.'
}

$legacyHashes = @{}
$newHashes = @{}
foreach ($entry in $legacyManifest.files) { $legacyHashes[(Get-ManifestRelativePath ([string]$entry.path))] = [string]$entry.git_blob_sha }
foreach ($entry in $newManifest.files) { $newHashes[(Get-ManifestRelativePath ([string]$entry.path))] = [string]$entry.git_blob_sha }
if ($legacyHashes.Count -ne 13 -or $newHashes.Count -ne 13 -or $legacyHashes.Count -ne $newHashes.Count) { throw 'Previous and refreshed V0.2.2 payload inventories do not match.' }

$changedPaths = @()
foreach ($relative in $legacyHashes.Keys) {
    if (-not $newHashes.ContainsKey($relative)) { throw "Refreshed V0.2.2 payload removed a previous file: $relative" }
    if ($legacyHashes[$relative] -ne $newHashes[$relative]) { $changedPaths += $relative }
}
$expectedChanges = @('Start-LucidVisualPreview.ps1', 'harness-template/visual_harness.gd')
$unexpectedChanges = @($changedPaths | Where-Object { $_ -notin $expectedChanges })
$missingChanges = @($expectedChanges | Where-Object { $_ -notin $changedPaths })
if ($changedPaths.Count -ne 2 -or $unexpectedChanges.Count -ne 0 -or $missingChanges.Count -ne 0) {
    throw 'The V0.2.2 update must change only the preview launcher and fail-fast visual harness.'
}

$receiptFiles = @{}
foreach ($entry in $receipt.files) {
    $relative = [string]$entry.relative_path
    if ($receiptFiles.ContainsKey($relative)) { throw "Duplicate install receipt file entry: $relative" }
    $receiptFiles[$relative] = $entry
}
if ($receiptFiles.Count -ne 13) { throw 'Install receipt file inventory is incomplete.' }

foreach ($entry in $legacyManifest.files) {
    $relative = Get-ManifestRelativePath ([string]$entry.path)
    if (-not $receiptFiles.ContainsKey($relative) -or $receiptFiles[$relative].git_blob_sha -ne [string]$entry.git_blob_sha) { throw "Install receipt does not match the V0.2.2 manifest: $relative" }
    $localPath = Join-Path $VersionRoot ($relative.Replace('/', [IO.Path]::DirectorySeparatorChar))
    Assert-PathTreeNoReparse -BasePath $VersionRoot -TargetPath $localPath
    if (-not (Test-Path -LiteralPath $localPath -PathType Leaf)) { throw "Installed V0.2.2 file is missing: $relative" }
    if ((Get-GitBlobSha1 ([IO.File]::ReadAllBytes($localPath))) -ne [string]$entry.git_blob_sha) { throw "Installed V0.2.2 file failed hash verification: $relative" }
}

$StagingRoot = Join-Path $InstallRoot ('v022-previewfix-staging-' + [Guid]::NewGuid().ToString('N'))
$updates = New-Object System.Collections.Generic.List[object]
foreach ($entry in $newManifest.files) {
    $relative = Get-ManifestRelativePath ([string]$entry.path)
    if ($legacyHashes[$relative] -eq [string]$entry.git_blob_sha) { continue }

    $url = 'https://raw.githubusercontent.com/' + $Repository + '/' + $ExpectedPayloadCommit + '/' + [string]$entry.path
    $bytes = Get-PinnedRawBytes $url
    $blob = Get-GitBlobSha1 $bytes
    if ($bytes.Length -lt 1 -or $bytes.Length -gt 12000000 -or $blob -ne [string]$entry.git_blob_sha) {
        throw "V0.2.2 payload size or Git blob SHA is invalid: $relative"
    }

    $localPath = Join-Path $VersionRoot ($relative.Replace('/', [IO.Path]::DirectorySeparatorChar))
    Assert-PathTreeNoReparse -BasePath $VersionRoot -TargetPath $localPath
    if (-not (Test-Path -LiteralPath $localPath -PathType Leaf)) { throw "V0.2.2 target file is missing: $relative" }

    $updates.Add([pscustomobject]@{
        RelativePath = $relative
        LocalPath = $localPath
        Bytes = $bytes
        Blob = $blob
        TempPath = Join-Path (Split-Path -Parent $localPath) ((Split-Path -Leaf $localPath) + '.updating-' + [Guid]::NewGuid().ToString('N'))
        ReplaceBackupPath = Join-Path $StagingRoot ((Split-Path -Leaf $localPath) + '.replace-backup-' + [Guid]::NewGuid().ToString('N') + '.bak')
    })
}

if ($updates.Count -ne 2) { throw 'Exactly two V0.2.2 payload files must be downloaded.' }

# Do not allocate an on-disk staging directory until all network downloads are verified.
New-Item -ItemType Directory -Path $StagingRoot | Out-Null
Assert-PathTreeNoReparse -BasePath $InstallRoot -TargetPath $StagingRoot

$replaced = New-Object System.Collections.Generic.List[object]
$backupPaths = @{}
$temporaryReceiptPath = Join-Path $VersionRoot ('v02-install-manifest.json.updating-' + [Guid]::NewGuid().ToString('N'))
$receiptBackupPath = Join-Path $StagingRoot 'v02-install-manifest.backup.json'
$replaceReceiptBackupPath = Join-Path $StagingRoot ('v02-install-manifest.replace-backup-' + [Guid]::NewGuid().ToString('N') + '.bak')

try {
    foreach ($update in $updates) {
        [IO.File]::WriteAllBytes($update.TempPath, $update.Bytes)
        $backupPath = Join-Path $StagingRoot ((Split-Path -Leaf $update.LocalPath) + '.original-' + [Guid]::NewGuid().ToString('N') + '.bak')
        Copy-Item -LiteralPath $update.LocalPath -Destination $backupPath
        $backupPaths[$update.RelativePath] = $backupPath

        if ($update.RelativePath -eq 'Start-LucidVisualPreview.ps1') {
            $tokens = $null
            $parseErrors = $null
            [System.Management.Automation.Language.Parser]::ParseFile($update.TempPath, [ref]$tokens, [ref]$parseErrors) | Out-Null
            if ($parseErrors.Count -gt 0) { throw 'Updated visual preview launcher failed PowerShell parser validation.' }
        }
    }

    $oldTotalBytes = [int64]$receipt.total_bytes
    foreach ($update in $updates) {
        $receiptEntry = $receiptFiles[$update.RelativePath]
        $oldTotalBytes -= [int64]$receiptEntry.bytes
        $oldTotalBytes += [int64]$update.Bytes.Length
        $receiptEntry.git_blob_sha = $update.Blob
        $receiptEntry.bytes = $update.Bytes.Length
    }
    $receipt.version = '0.2.2'
    $receipt.payload_source_commit = $ExpectedPayloadCommit
    $receipt.payload_manifest_blob_sha = $ManifestBlobSha
    $receipt.total_bytes = $oldTotalBytes
    $receipt.installed_utc = [DateTime]::UtcNow.ToString('o')

    Copy-Item -LiteralPath $receiptPath -Destination $receiptBackupPath
    $receipt | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $temporaryReceiptPath -Encoding UTF8

    foreach ($update in $updates) {
        if (Test-Path -LiteralPath $update.ReplaceBackupPath) { throw "Replacement backup unexpectedly exists: $($update.RelativePath)" }
        [IO.File]::Replace($update.TempPath, $update.LocalPath, $update.ReplaceBackupPath)
        $replaced.Add($update)
        if ((Get-GitBlobSha1 ([IO.File]::ReadAllBytes($update.LocalPath))) -ne $update.Blob) {
            throw "Post-replacement verification failed: $($update.RelativePath)"
        }
    }

    if (Test-Path -LiteralPath $replaceReceiptBackupPath) { throw 'Receipt replacement backup unexpectedly exists.' }
    [IO.File]::Replace($temporaryReceiptPath, $receiptPath, $replaceReceiptBackupPath)
    if ((Get-Content -LiteralPath $receiptPath -Raw -Encoding UTF8 | ConvertFrom-Json).version -ne '0.2.2') {
        throw 'Updated install receipt failed post-replacement verification.'
    }

    Write-Host 'V02_UPGRADE_OK: upgraded only Start-LucidVisualPreview.ps1, harness-template/visual_harness.gd, and the install receipt.'
    Write-Host 'Existing desktop shortcuts, V0.1 monitor, startup settings, and game files were not changed.'
    Write-Host 'The first preview launch will import the isolated A-stage resources before opening the Godot window.'
} catch {
    for ($rollbackIndex = $replaced.Count - 1; $rollbackIndex -ge 0; $rollbackIndex--) {
        $update = $replaced[$rollbackIndex]
        $backupPath = $backupPaths[$update.RelativePath]
        if ($backupPath -and (Test-Path -LiteralPath $backupPath -PathType Leaf)) {
            Copy-Item -LiteralPath $backupPath -Destination $update.LocalPath -Force
        }
    }
    if (Test-Path -LiteralPath $receiptBackupPath -PathType Leaf) {
        Copy-Item -LiteralPath $receiptBackupPath -Destination $receiptPath -Force
    }
    throw
} finally {
    foreach ($update in $updates) {
        if (Test-Path -LiteralPath $update.TempPath -PathType Leaf) {
            Remove-Item -LiteralPath $update.TempPath -Force -ErrorAction SilentlyContinue
        }
    }
    if (Test-Path -LiteralPath $temporaryReceiptPath -PathType Leaf) {
        Remove-Item -LiteralPath $temporaryReceiptPath -Force -ErrorAction SilentlyContinue
    }
    if ($StagingRoot -and (Test-Path -LiteralPath $StagingRoot -PathType Container)) {
        try {
            $full = [IO.Path]::GetFullPath($StagingRoot)
            $prefix = $InstallRoot.TrimEnd('\') + '\'
            $leaf = Split-Path -Leaf $full
            $item = Get-Item -LiteralPath $full -Force
            if ($full.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase) -and
                $leaf -match '^v022-previewfix-staging-[0-9a-f]{32}$' -and
                ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -eq 0) {
                Remove-Item -LiteralPath $full -Recurse -Force -ErrorAction SilentlyContinue
            }
        } catch { }
    }
}

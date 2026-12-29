[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$Repository = 'sangengluo-ux/lucid-snooker-source'
$InstallRoot = [IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'LucidSnookerTestAgent'))
$VersionRoot = Join-Path $InstallRoot 'v0.2'
$ManifestPath = 'automation/local-agent/V02_PAYLOAD_MANIFEST.json'
$LegacyManifestCommit = '2f52408124f6cd263b303dcc66f15563161f1ef1'
$LegacyManifestBlobSha = '386c79aef652b243e155e7294c1dafa3608788b8'
$LegacyPayloadCommit = '62f877a5d73c787da0f9b862af076b2fe69c8dd7'
$ManifestCommit = '081403c5a0cf7e95d07eb4be02661e7c2a34801f'
$ManifestBlobSha = '9de478f593468ee6db13aa41dd01b4b86b8e3a7e'
$ExpectedPayloadCommit = '5cd3420ad6394a73505adad6b075e75d1033f213'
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
    $request.UserAgent = 'LucidSnookerV022Upgrade/1.0'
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
        $localPath = Join-Path $VersionRoot $relative
        Assert-PathTreeNoReparse -BasePath $VersionRoot -TargetPath $localPath
        if (-not (Test-Path -LiteralPath $localPath -PathType Leaf) -or (Get-GitBlobSha1 ([IO.File]::ReadAllBytes($localPath))) -ne [string]$entry.git_blob_sha) {
            throw "Installed V0.2.2 payload hash mismatch: $relative"
        }
    }
    Write-Host 'V02_UPGRADE_ALREADY_CURRENT'
    return
}

if ($receipt.version -ne '0.2.1' -or $receipt.payload_source_commit -ne $LegacyPayloadCommit -or $receipt.payload_manifest_blob_sha -ne $LegacyManifestBlobSha) {
    throw 'Only the exact verified V0.2.1 installation can be upgraded by this helper.'
}
Write-Host 'Verifying the previous V0.2.1 manifest and all 13 installed files...'
$legacyManifestUrl = 'https://raw.githubusercontent.com/' + $Repository + '/' + $LegacyManifestCommit + '/' + $ManifestPath
$legacyManifestBytes = Get-PinnedRawBytes $legacyManifestUrl
if ((Get-GitBlobSha1 $legacyManifestBytes) -ne $LegacyManifestBlobSha) { throw 'V0.2.1 manifest Git blob SHA mismatch.' }
$legacyManifest = [Text.Encoding]::UTF8.GetString($legacyManifestBytes) | ConvertFrom-Json
if ($legacyManifest.schema -ne 'lucid-snooker-v02-payload-v1' -or $legacyManifest.version -ne '0.2.1' -or
    $legacyManifest.repository -ne $Repository -or $legacyManifest.payload_source_commit -ne $LegacyPayloadCommit -or $legacyManifest.files.Count -ne 13) {
    throw 'V0.2.1 manifest identity is invalid.'
}
$legacyHashes = @{}
$newHashes = @{}
foreach ($entry in $legacyManifest.files) { $legacyHashes[(Get-ManifestRelativePath ([string]$entry.path))] = [string]$entry.git_blob_sha }
foreach ($entry in $newManifest.files) { $newHashes[(Get-ManifestRelativePath ([string]$entry.path))] = [string]$entry.git_blob_sha }
if ($legacyHashes.Count -ne 13 -or $newHashes.Count -ne 13 -or $legacyHashes.Count -ne $newHashes.Count) { throw 'V0.2.1 and V0.2.2 payload inventories do not match.' }
$changedPaths = @()
foreach ($relative in $legacyHashes.Keys) {
    if (-not $newHashes.ContainsKey($relative)) { throw "V0.2.2 removed a V0.2.1 payload file: $relative" }
    if ($legacyHashes[$relative] -ne $newHashes[$relative]) { $changedPaths += $relative }
}
if ($changedPaths.Count -ne 1 -or $changedPaths[0] -ne 'Stage-LucidVisualAB.ps1') { throw 'The update must change only Stage-LucidVisualAB.ps1.' }

$receiptFiles = @{}
foreach ($entry in $receipt.files) {
    $relative = [string]$entry.relative_path
    if ($receiptFiles.ContainsKey($relative)) { throw "Duplicate install receipt file entry: $relative" }
    $receiptFiles[$relative] = $entry
}
if ($receiptFiles.Count -ne 13) { throw 'Install receipt file inventory is incomplete.' }
foreach ($entry in $legacyManifest.files) {
    $relative = Get-ManifestRelativePath ([string]$entry.path)
    if (-not $receiptFiles.ContainsKey($relative) -or $receiptFiles[$relative].git_blob_sha -ne [string]$entry.git_blob_sha) { throw "Install receipt does not match the legacy manifest: $relative" }
    $localPath = Join-Path $VersionRoot $relative
    Assert-PathTreeNoReparse -BasePath $VersionRoot -TargetPath $localPath
    if (-not (Test-Path -LiteralPath $localPath -PathType Leaf)) { throw "Installed V0.2.1 file is missing: $relative" }
    if ((Get-GitBlobSha1 ([IO.File]::ReadAllBytes($localPath))) -ne [string]$entry.git_blob_sha) { throw "Installed V0.2.1 file failed hash verification: $relative" }
}

$stageEntry = @($newManifest.files | Where-Object { (Get-ManifestRelativePath ([string]$_.path)) -eq 'Stage-LucidVisualAB.ps1' })
if ($stageEntry.Count -ne 1) { throw 'V0.2.2 manifest must contain exactly one A/B stager entry.' }
$stageUrl = 'https://raw.githubusercontent.com/' + $Repository + '/' + $ExpectedPayloadCommit + '/' + [string]$stageEntry[0].path
$stageBytes = Get-PinnedRawBytes $stageUrl
$stageBlob = Get-GitBlobSha1 $stageBytes
if ($stageBytes.Length -lt 1 -or $stageBytes.Length -gt 12000000 -or $stageBlob -ne [string]$stageEntry[0].git_blob_sha) { throw 'Updated A/B stager size or Git blob SHA is invalid.' }

$StagingRoot = Join-Path $InstallRoot ('v02-staging-' + [Guid]::NewGuid().ToString('N'))
try {
    New-Item -ItemType Directory -Path $StagingRoot | Out-Null
    Assert-PathTreeNoReparse -BasePath $InstallRoot -TargetPath $StagingRoot
    $stagedStagePath = Join-Path $StagingRoot 'Stage-LucidVisualAB.ps1'
    [IO.File]::WriteAllBytes($stagedStagePath, $stageBytes)
    $tokens = $null; $parseErrors = $null
    [System.Management.Automation.Language.Parser]::ParseFile($stagedStagePath, [ref]$tokens, [ref]$parseErrors) | Out-Null
    if ($parseErrors.Count -gt 0) { throw 'Updated A/B stager failed PowerShell parser validation.' }

    $stageReceipt = $receiptFiles['Stage-LucidVisualAB.ps1']
    if ($stageReceipt.git_blob_sha -ne $legacyHashes['Stage-LucidVisualAB.ps1']) { throw 'Install receipt A/B stager hash does not match the old manifest.' }
    $oldStageBytes = [int64]$stageReceipt.bytes
    $stageReceipt.git_blob_sha = $stageBlob
    $stageReceipt.bytes = $stageBytes.Length
    $receipt.version = '0.2.2'
    $receipt.payload_source_commit = $ExpectedPayloadCommit
    $receipt.payload_manifest_blob_sha = $ManifestBlobSha
    $receipt.total_bytes = [int64]$receipt.total_bytes - $oldStageBytes + [int64]$stageBytes.Length
    $receipt.installed_utc = [DateTime]::UtcNow.ToString('o')

    $liveStagePath = Join-Path $VersionRoot 'Stage-LucidVisualAB.ps1'
    $liveReceiptPath = Join-Path $VersionRoot 'v02-install-manifest.json'
    $backupStagePath = Join-Path $StagingRoot 'Stage-LucidVisualAB.backup.ps1'
    $backupReceiptPath = Join-Path $StagingRoot 'v02-install-manifest.backup.json'
    Copy-Item -LiteralPath $liveStagePath -Destination $backupStagePath
    Copy-Item -LiteralPath $liveReceiptPath -Destination $backupReceiptPath
    $temporaryStagePath = Join-Path $VersionRoot ('Stage-LucidVisualAB.ps1.updating-' + [Guid]::NewGuid().ToString('N'))
    $temporaryReceiptPath = Join-Path $VersionRoot ('v02-install-manifest.json.updating-' + [Guid]::NewGuid().ToString('N'))
    $replaceStageBackupPath = Join-Path $StagingRoot ('Stage-LucidVisualAB.replace-backup-' + [Guid]::NewGuid().ToString('N') + '.bak')
    $replaceReceiptBackupPath = Join-Path $StagingRoot ('v02-install-manifest.replace-backup-' + [Guid]::NewGuid().ToString('N') + '.bak')
    try {
        [IO.File]::WriteAllBytes($temporaryStagePath, $stageBytes)
        if (Test-Path -LiteralPath $replaceStageBackupPath) { throw 'Unique A/B stager replacement-backup path unexpectedly exists.' }
        [IO.File]::Replace($temporaryStagePath, $liveStagePath, $replaceStageBackupPath)
        if ((Get-GitBlobSha1 ([IO.File]::ReadAllBytes($liveStagePath))) -ne $stageBlob) { throw 'Updated A/B stager failed post-replacement hash verification.' }
        $receipt | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $temporaryReceiptPath -Encoding UTF8
        if (Test-Path -LiteralPath $replaceReceiptBackupPath) { throw 'Unique receipt replacement-backup path unexpectedly exists.' }
        [IO.File]::Replace($temporaryReceiptPath, $liveReceiptPath, $replaceReceiptBackupPath)
    } catch {
        Copy-Item -LiteralPath $backupStagePath -Destination $liveStagePath -Force
        Copy-Item -LiteralPath $backupReceiptPath -Destination $liveReceiptPath -Force
        throw
    } finally {
        foreach ($temporaryPath in @($temporaryStagePath, $temporaryReceiptPath)) { if (Test-Path -LiteralPath $temporaryPath -PathType Leaf) { Remove-Item -LiteralPath $temporaryPath -Force -ErrorAction SilentlyContinue } }
    }
    Write-Host 'V02_UPGRADE_OK: upgraded only Stage-LucidVisualAB.ps1 and the install receipt.'
    Write-Host 'Existing desktop shortcuts, V0.1 monitor, startup settings, and game files were not changed.'
} finally {
    if ($StagingRoot -and (Test-Path -LiteralPath $StagingRoot -PathType Container)) {
        try {
            $full = [IO.Path]::GetFullPath($StagingRoot)
            $prefix = $InstallRoot.TrimEnd('\') + '\'
            $leaf = Split-Path -Leaf $full
            $item = Get-Item -LiteralPath $full -Force
            if ($full.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase) -and $leaf -match '^v02-staging-[0-9a-f]{32}$' -and ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -eq 0) {
                Remove-Item -LiteralPath $full -Recurse -Force -ErrorAction SilentlyContinue
            }
        } catch { }
    }
}

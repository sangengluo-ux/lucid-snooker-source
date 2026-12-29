[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$RunDirectory,

    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[0-9a-fA-F]{40}$')]
    [string]$CommitA,

    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[0-9a-fA-F]{40}$')]
    [string]$CommitB
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$Repository = 'sangengluo-ux/lucid-snooker-source'
$SourceBranch = 'visual/broadcast-ultra'
$OwnedRoot = [IO.Path]::GetFullPath('D:\Godot\test\LucidSnookerTestAgent\runs')
$RunPath = [IO.Path]::GetFullPath($RunDirectory)
$EncodedBranch = [Uri]::EscapeDataString($SourceBranch)
$OwnedPrefix = $OwnedRoot.TrimEnd('\') + '\'
$CommitA = $CommitA.ToLowerInvariant()
$CommitB = $CommitB.ToLowerInvariant()

if ($CommitA -eq $CommitB) { throw 'A and B commits must be different.' }
if (-not (Test-Path -LiteralPath $OwnedRoot -PathType Container)) { throw 'Agent-owned runs root does not exist.' }
$ownedItem = Get-Item -LiteralPath $OwnedRoot -Force
if (($ownedItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw 'Agent-owned runs root reparse point rejected.' }
if (-not $RunPath.StartsWith($OwnedPrefix, [StringComparison]::OrdinalIgnoreCase)) { throw 'RunDirectory must be beneath the fixed agent-owned runs root.' }
if (-not (Test-Path -LiteralPath $RunPath -PathType Container)) { throw 'RunDirectory must already exist.' }
$drive = Get-PSDrive -Name ([IO.Path]::GetPathRoot($RunPath).TrimEnd('\\').TrimEnd(':')) -ErrorAction Stop
if ($drive.Free -lt 30GB) { throw 'Disk free space is below the required 30 GB reserve; staging is deferred.' }

$cursor = $RunPath
while ($cursor.StartsWith($OwnedPrefix, [StringComparison]::OrdinalIgnoreCase)) {
    $item = Get-Item -LiteralPath $cursor -Force
    if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw "Reparse point rejected: $cursor" }
    $parent = Split-Path -Parent $cursor
    if ([string]::IsNullOrWhiteSpace($parent) -or $parent -eq $cursor) { break }
    $cursor = $parent
}

$manifestPath = Join-Path $PSScriptRoot 'VISUAL_SOURCE_ALLOWLIST.json'
$manifestBytes = [IO.File]::ReadAllBytes($manifestPath)
$manifestHeader = [Text.Encoding]::ASCII.GetBytes(('blob ' + $manifestBytes.Length + [char]0))
$manifestObject = New-Object byte[] ($manifestHeader.Length + $manifestBytes.Length)
[Buffer]::BlockCopy($manifestHeader, 0, $manifestObject, 0, $manifestHeader.Length)
[Buffer]::BlockCopy($manifestBytes, 0, $manifestObject, $manifestHeader.Length, $manifestBytes.Length)
$manifestSha1 = [Security.Cryptography.SHA1]::Create()
try { $manifestBlob = ([BitConverter]::ToString($manifestSha1.ComputeHash($manifestObject))).Replace('-', '').ToLowerInvariant() }
finally { $manifestSha1.Dispose() }
if ($manifestBlob -ne '75b5ffc6f2c3b924b9f1a532b496c9b05a2909bf') { throw 'Pinned allowlist Git blob SHA-1 mismatch.' }
$manifest = [Text.Encoding]::UTF8.GetString($manifestBytes) | ConvertFrom-Json
if ($manifest.schema -ne 'lucid-visual-source-allowlist-v1' -or
    $manifest.repository -ne $Repository -or
    $manifest.branch -ne $SourceBranch -or
    $manifest.source_commit -ne '8b0666291d563073992bad4fa454220266b0c8af') {
    throw 'Pinned visual allowlist identity mismatch.'
}
$allowPaths = @{}
foreach ($entry in $manifest.files) {
    $relative = [string]$entry.path
    if ($relative -notmatch '^[A-Za-z0-9._/-]+$' -or $relative.StartsWith('/') -or
        $relative -match '(^|/)\.\.?(/|$)' -or $relative.Contains('\')) {
        throw "Unsafe allowlist path: $relative"
    }
    $allowPaths[$relative] = $true
}
if ($allowPaths.Count -ne $manifest.files.Count) { throw 'Duplicate paths exist in the pinned allowlist.' }

$PinnedReviewedCommitPairs = @(
    [pscustomobject]@{
        CommitA = '3fda2935051562089dd903b7d1e2518a561ae1e2'
        CommitB = '40875e084f3d07d4ed460244544e011514aafb62'
        BBaseViewBlob = '3afdfa991dcc6f2b2f68505f18b3207f2db968f9'
        ExcludedUnallowlistedPaths = @()
    },
    [pscustomobject]@{
        CommitA = '8b0666291d563073992bad4fa454220266b0c8af'
        CommitB = '40875e084f3d07d4ed460244544e011514aafb62'
        BBaseViewBlob = '3afdfa991dcc6f2b2f68505f18b3207f2db968f9'
        ExcludedUnallowlistedPaths = @(
            'visual_audit/STAGE26_INSTRUCTIONS.md',
            'visual_audit/STAGE26_REPORT.md',
            'visual_audit/stage26_pixel_audit.json'
        )
    },
    [pscustomobject]@{
        CommitA = '8b0666291d563073992bad4fa454220266b0c8af'
        CommitB = 'd4c9cd7e14c3c4fc786738fb5774dedbf080968a'
        BBaseViewBlob = '4b554024504779086e9f7d5ce364b64f6a6963ea'
        ExcludedUnallowlistedPaths = @(
            'visual_audit/STAGE28_INSTRUCTIONS.md'
        )
    }
)

$knownPair = $PinnedReviewedCommitPairs |
    Where-Object { $_.CommitA -eq $CommitA -and $_.CommitB -eq $CommitB } |
    Select-Object -First 1

$changedPaths = @()
$excludedDiffPaths = @()
$treeA = @{}
$treeB = @{}

if ($null -ne $knownPair) {
    $validationMode = 'PINNED_REVIEWED_COMMIT_PAIR'
    $branchHead = 'PINNED_REVIEWED_PAIR_CATALOG'
    $excludedDiffPaths = @($knownPair.ExcludedUnallowlistedPaths)

    foreach ($entry in $manifest.files) {
        $relative = [string]$entry.path
        $expectedBlob = [string]$entry.git_blob_sha
        if (-not $allowPaths.ContainsKey($relative) -or $expectedBlob -notmatch '^[0-9a-f]{40}$') {
            throw "Pinned allowlist entry is invalid for the reviewed commit pair: $relative"
        }
        $treeA[$relative] = $expectedBlob
        $treeB[$relative] = $expectedBlob
    }

    if (-not $treeA.ContainsKey('base_view.gd')) {
        throw 'Pinned reviewed pair does not contain the required base_view.gd allowlist entry.'
    }
    # The exact B-side base_view blob is pinned per reviewed pair.
    if ([string]$knownPair.BBaseViewBlob -notmatch '^[0-9a-f]{40}$') {
        throw 'Pinned reviewed pair has an invalid B-side base_view blob SHA.'
    }
    $treeB['base_view.gd'] = [string]$knownPair.BBaseViewBlob
    $changedPaths = @('base_view.gd')
} else {
    # Uncatalogued pairs keep the stricter REST-backed ancestry and tree validation.
    $validationMode = 'GITHUB_REST_VALIDATION'
    $headers = @{ 'User-Agent' = 'LucidSnookerTestAgent'; 'Accept' = 'application/vnd.github+json' }
    $apiRoot = 'https://api.github.com/repos/' + $Repository
    $branchInfo = Invoke-RestMethod -Uri ($apiRoot + '/branches/' + $EncodedBranch) -Headers $headers -TimeoutSec 30
    $branchHead = [string]$branchInfo.commit.sha
    if ($branchHead -notmatch '^[0-9a-f]{40}$') { throw 'Could not resolve the visual branch head.' }

    function Get-CommitTreeMap {
        param([string]$Commit)
        $commitInfo = Invoke-RestMethod -Uri ($apiRoot + '/commits/' + $Commit) -Headers $headers -TimeoutSec 30
        $treeSha = [string]$commitInfo.commit.tree.sha
        if ($treeSha -notmatch '^[0-9a-f]{40}$') { throw "Invalid tree SHA for $Commit." }
        $treeInfo = Invoke-RestMethod -Uri ($apiRoot + '/git/trees/' + $treeSha + '?recursive=1') -Headers $headers -TimeoutSec 60
        if ($treeInfo.truncated -eq $true) { throw "Git tree was truncated for $Commit; refusing incomplete allowlist validation." }
        $map = @{}
        foreach ($node in $treeInfo.tree) {
            if ($node.type -eq 'blob') { $map[[string]$node.path] = [string]$node.sha }
        }
        return ,$map
    }

    function Assert-CommitOnVisualBranch {
        param([string]$Commit, [string]$BranchHead)
        $comparison = Invoke-RestMethod -Uri ($apiRoot + '/compare/' + $Commit + '...' + $BranchHead) -Headers $headers -TimeoutSec 60
        if (($comparison.status -ne 'ahead' -and $comparison.status -ne 'identical') -or
            [int]$comparison.behind_by -ne 0) {
            throw "Commit $Commit is not an ancestor of the current visual branch head."
        }
    }

    Assert-CommitOnVisualBranch -Commit $CommitA -BranchHead $branchHead
    Assert-CommitOnVisualBranch -Commit $CommitB -BranchHead $branchHead

    $pairComparison = Invoke-RestMethod -Uri ($apiRoot + '/compare/' + $CommitA + '...' + $CommitB) -Headers $headers -TimeoutSec 60
    if ($pairComparison.files.Count -ge 300) { throw 'A/B diff is at the GitHub API file cap; refusing potentially incomplete allowlist validation.' }
    foreach ($changed in $pairComparison.files) {
        $changedPath = [string]$changed.filename
        if (-not $allowPaths.ContainsKey($changedPath)) {
            throw "A/B commit changes a path outside the visual allowlist: $changedPath"
        }
        $changedPaths += $changedPath
    }

    $treeA = Get-CommitTreeMap -Commit $CommitA
    $treeB = Get-CommitTreeMap -Commit $CommitB
}
$sourceRoots = @{}
foreach ($item in @(@{ Name = 'A'; Commit = $CommitA; Tree = $treeA }, @{ Name = 'B'; Commit = $CommitB; Tree = $treeB })) {
    $stageRoot = Join-Path $RunPath $item.Name
    if (Test-Path -LiteralPath $stageRoot) { throw "A/B stage folder already exists: $($item.Name)" }
    New-Item -ItemType Directory -Path $stageRoot | Out-Null
    $sourceRoots[$item.Name] = $stageRoot

    $verified = New-Object System.Collections.Generic.List[object]
    $totalBytes = [int64]0
    foreach ($entry in $manifest.files) {
        $relative = [string]$entry.path
        if (-not $item.Tree.ContainsKey($relative)) { throw "Allowlisted file missing at $($item.Name) commit: $relative" }
        $expectedBlob = [string]$item.Tree[$relative]
        if ($expectedBlob -notmatch '^[0-9a-f]{40}$') { throw "Invalid Git blob SHA for $relative" }

        $destination = Join-Path $stageRoot ($relative.Replace('/', [IO.Path]::DirectorySeparatorChar))
        $destinationFull = [IO.Path]::GetFullPath($destination)
        $stagePrefix = [IO.Path]::GetFullPath($stageRoot).TrimEnd('\') + '\'
        if (-not $destinationFull.StartsWith($stagePrefix, [StringComparison]::OrdinalIgnoreCase)) { throw "Path escaped stage root: $relative" }
        $parent = Split-Path -Parent $destinationFull
        if (-not (Test-Path -LiteralPath $parent -PathType Container)) { New-Item -ItemType Directory -Force -Path $parent | Out-Null }
        $check = $parent
        while ($check.StartsWith($stagePrefix, [StringComparison]::OrdinalIgnoreCase)) {
            $dirItem = Get-Item -LiteralPath $check -Force
            if (($dirItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw "Stage path reparse point rejected: $check" }
            $next = Split-Path -Parent $check
            if ([string]::IsNullOrWhiteSpace($next) -or $next -eq $check) { break }
            $check = $next
        }
        if (Test-Path -LiteralPath $destinationFull) { throw "Refusing overwrite: $relative" }

        $reuseFromA = $item.Name -eq 'B' -and
            $relative -notin @('arena.gd', 'audience_live.gdshader') -and
            $treeA.ContainsKey($relative) -and
            [string]$treeA[$relative] -eq $expectedBlob
        if ($reuseFromA) {
            $sourceAPath = Join-Path (Join-Path $RunPath 'A') ($relative.Replace('/', [IO.Path]::DirectorySeparatorChar))
            if (-not (Test-Path -LiteralPath $sourceAPath -PathType Leaf)) { throw "A-side reuse source missing: $relative" }
            Copy-Item -LiteralPath $sourceAPath -Destination $destinationFull
        } else {
            $uri = 'https://raw.githubusercontent.com/' + $Repository + '/' + $item.Commit + '/' + $relative
            Invoke-WebRequest -Uri $uri -OutFile $destinationFull -UseBasicParsing -TimeoutSec 120
        }
        $bytes = [IO.File]::ReadAllBytes($destinationFull)
        $header = [Text.Encoding]::ASCII.GetBytes(('blob ' + $bytes.Length + [char]0))
        $gitObject = New-Object byte[] ($header.Length + $bytes.Length)
        [Buffer]::BlockCopy($header, 0, $gitObject, 0, $header.Length)
        [Buffer]::BlockCopy($bytes, 0, $gitObject, $header.Length, $bytes.Length)
        $sha1 = [Security.Cryptography.SHA1]::Create()
        try { $actualBlob = ([BitConverter]::ToString($sha1.ComputeHash($gitObject))).Replace('-', '').ToLowerInvariant() }
        finally { $sha1.Dispose() }
        if ($actualBlob -ne $expectedBlob) { throw "Git blob verification failed for $($item.Name): $relative" }

        $totalBytes += $bytes.Length
        $verified.Add([pscustomobject]@{ path = $relative; git_blob_sha = $actualBlob; bytes = $bytes.Length })
    }

    $templateRoot = Join-Path $PSScriptRoot 'harness-template'
    foreach ($templateFile in @('project.godot', 'visual_harness.tscn', 'visual_harness.gd')) {
        $templatePath = Join-Path $templateRoot $templateFile
        if (-not (Test-Path -LiteralPath $templatePath -PathType Leaf)) { throw "Harness template file missing: $templateFile" }
        Copy-Item -LiteralPath $templatePath -Destination (Join-Path $stageRoot $templateFile)
    }

    $patcherPath = Join-Path $PSScriptRoot 'Set-LucidHarnessDeterminism.ps1'
    if (-not (Test-Path -LiteralPath $patcherPath -PathType Leaf)) { throw 'Harness determinism patcher is missing.' }
    & $patcherPath -StageRoot $stageRoot | Out-Null
    $patchRecordPath = Join-Path $stageRoot 'harness-determinism-patch.json'
    if (-not (Test-Path -LiteralPath $patchRecordPath -PathType Leaf)) { throw 'Harness determinism patch record was not created.' }
    $patchRecordHash = (Get-FileHash -LiteralPath $patchRecordPath -Algorithm SHA256).Hash.ToLowerInvariant()

    $stageRecord = [ordered]@{
        schema = 'lucid-visual-ab-stage-v1'
        repository = $Repository
        branch = $SourceBranch
        commit = $item.Commit
        branch_head_at_stage = $branchHead
        source_validation_mode = $validationMode
        excluded_unallowlisted_diff_paths = @($excludedDiffPaths)
        verified_file_count = $verified.Count
        total_bytes = $totalBytes
        files = $verified.ToArray()
        harness_template_files = @('project.godot', 'visual_harness.tscn', 'visual_harness.gd')
        deterministic_patch_record_sha256 = $patchRecordHash
        created_utc = [DateTime]::UtcNow.ToString('o')
    }
    $stageRecord | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath (Join-Path $stageRoot 'source-stage-manifest.json') -Encoding UTF8
    Write-Output "AB_SOURCE_STAGE_VERIFIED group=$($item.Name) commit=$($item.Commit) files=$($verified.Count) bytes=$totalBytes"
}

$runRecord = [ordered]@{
    schema = 'lucid-visual-ab-run-v1'
    repository = $Repository
    source_branch = $SourceBranch
    branch_head_at_stage = $branchHead
    source_validation_mode = $validationMode
    excluded_unallowlisted_diff_paths = @($excludedDiffPaths)
    commit_a = $CommitA
    commit_b = $CommitB
    changed_paths = @($changedPaths)
    allowlist_file_count = $allowPaths.Count
    stage_a = 'A'
    stage_b = 'B'
    production_project_config_copied = $false
    unlisted_files_downloaded = $false
    created_utc = [DateTime]::UtcNow.ToString('o')
}
$runRecord | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $RunPath 'ab-stage-manifest.json') -Encoding UTF8
Write-Output "AB_SOURCE_STAGING_COMPLETE A=$CommitA B=$CommitB changed_files=$($changedPaths.Count)"
) {
        throw 'Pinned reviewed pair has an invalid B-side base_view blob SHA.'
    }
    $treeB['base_view.gd'] = [string]$knownPair.BBaseViewBlob
    $changedPaths = @('base_view.gd')
} else {
    # Uncatalogued pairs keep the stricter REST-backed ancestry and tree validation.
    $validationMode = 'GITHUB_REST_VALIDATION'
    $headers = @{ 'User-Agent' = 'LucidSnookerTestAgent'; 'Accept' = 'application/vnd.github+json' }
    $apiRoot = 'https://api.github.com/repos/' + $Repository
    $branchInfo = Invoke-RestMethod -Uri ($apiRoot + '/branches/' + $EncodedBranch) -Headers $headers -TimeoutSec 30
    $branchHead = [string]$branchInfo.commit.sha
    if ($branchHead -notmatch '^[0-9a-f]{40}$') { throw 'Could not resolve the visual branch head.' }

    function Get-CommitTreeMap {
        param([string]$Commit)
        $commitInfo = Invoke-RestMethod -Uri ($apiRoot + '/commits/' + $Commit) -Headers $headers -TimeoutSec 30
        $treeSha = [string]$commitInfo.commit.tree.sha
        if ($treeSha -notmatch '^[0-9a-f]{40}$') { throw "Invalid tree SHA for $Commit." }
        $treeInfo = Invoke-RestMethod -Uri ($apiRoot + '/git/trees/' + $treeSha + '?recursive=1') -Headers $headers -TimeoutSec 60
        if ($treeInfo.truncated -eq $true) { throw "Git tree was truncated for $Commit; refusing incomplete allowlist validation." }
        $map = @{}
        foreach ($node in $treeInfo.tree) {
            if ($node.type -eq 'blob') { $map[[string]$node.path] = [string]$node.sha }
        }
        return ,$map
    }

    function Assert-CommitOnVisualBranch {
        param([string]$Commit, [string]$BranchHead)
        $comparison = Invoke-RestMethod -Uri ($apiRoot + '/compare/' + $Commit + '...' + $BranchHead) -Headers $headers -TimeoutSec 60
        if (($comparison.status -ne 'ahead' -and $comparison.status -ne 'identical') -or
            [int]$comparison.behind_by -ne 0) {
            throw "Commit $Commit is not an ancestor of the current visual branch head."
        }
    }

    Assert-CommitOnVisualBranch -Commit $CommitA -BranchHead $branchHead
    Assert-CommitOnVisualBranch -Commit $CommitB -BranchHead $branchHead

    $pairComparison = Invoke-RestMethod -Uri ($apiRoot + '/compare/' + $CommitA + '...' + $CommitB) -Headers $headers -TimeoutSec 60
    if ($pairComparison.files.Count -ge 300) { throw 'A/B diff is at the GitHub API file cap; refusing potentially incomplete allowlist validation.' }
    foreach ($changed in $pairComparison.files) {
        $changedPath = [string]$changed.filename
        if (-not $allowPaths.ContainsKey($changedPath)) {
            throw "A/B commit changes a path outside the visual allowlist: $changedPath"
        }
        $changedPaths += $changedPath
    }

    $treeA = Get-CommitTreeMap -Commit $CommitA
    $treeB = Get-CommitTreeMap -Commit $CommitB
}
$sourceRoots = @{}
foreach ($item in @(@{ Name = 'A'; Commit = $CommitA; Tree = $treeA }, @{ Name = 'B'; Commit = $CommitB; Tree = $treeB })) {
    $stageRoot = Join-Path $RunPath $item.Name
    if (Test-Path -LiteralPath $stageRoot) { throw "A/B stage folder already exists: $($item.Name)" }
    New-Item -ItemType Directory -Path $stageRoot | Out-Null
    $sourceRoots[$item.Name] = $stageRoot

    $verified = New-Object System.Collections.Generic.List[object]
    $totalBytes = [int64]0
    foreach ($entry in $manifest.files) {
        $relative = [string]$entry.path
        if (-not $item.Tree.ContainsKey($relative)) { throw "Allowlisted file missing at $($item.Name) commit: $relative" }
        $expectedBlob = [string]$item.Tree[$relative]
        if ($expectedBlob -notmatch '^[0-9a-f]{40}$') { throw "Invalid Git blob SHA for $relative" }

        $destination = Join-Path $stageRoot ($relative.Replace('/', [IO.Path]::DirectorySeparatorChar))
        $destinationFull = [IO.Path]::GetFullPath($destination)
        $stagePrefix = [IO.Path]::GetFullPath($stageRoot).TrimEnd('\') + '\'
        if (-not $destinationFull.StartsWith($stagePrefix, [StringComparison]::OrdinalIgnoreCase)) { throw "Path escaped stage root: $relative" }
        $parent = Split-Path -Parent $destinationFull
        if (-not (Test-Path -LiteralPath $parent -PathType Container)) { New-Item -ItemType Directory -Force -Path $parent | Out-Null }
        $check = $parent
        while ($check.StartsWith($stagePrefix, [StringComparison]::OrdinalIgnoreCase)) {
            $dirItem = Get-Item -LiteralPath $check -Force
            if (($dirItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw "Stage path reparse point rejected: $check" }
            $next = Split-Path -Parent $check
            if ([string]::IsNullOrWhiteSpace($next) -or $next -eq $check) { break }
            $check = $next
        }
        if (Test-Path -LiteralPath $destinationFull) { throw "Refusing overwrite: $relative" }

        $reuseFromA = $item.Name -eq 'B' -and
            $relative -notin @('arena.gd', 'audience_live.gdshader') -and
            $treeA.ContainsKey($relative) -and
            [string]$treeA[$relative] -eq $expectedBlob
        if ($reuseFromA) {
            $sourceAPath = Join-Path (Join-Path $RunPath 'A') ($relative.Replace('/', [IO.Path]::DirectorySeparatorChar))
            if (-not (Test-Path -LiteralPath $sourceAPath -PathType Leaf)) { throw "A-side reuse source missing: $relative" }
            Copy-Item -LiteralPath $sourceAPath -Destination $destinationFull
        } else {
            $uri = 'https://raw.githubusercontent.com/' + $Repository + '/' + $item.Commit + '/' + $relative
            Invoke-WebRequest -Uri $uri -OutFile $destinationFull -UseBasicParsing -TimeoutSec 120
        }
        $bytes = [IO.File]::ReadAllBytes($destinationFull)
        $header = [Text.Encoding]::ASCII.GetBytes(('blob ' + $bytes.Length + [char]0))
        $gitObject = New-Object byte[] ($header.Length + $bytes.Length)
        [Buffer]::BlockCopy($header, 0, $gitObject, 0, $header.Length)
        [Buffer]::BlockCopy($bytes, 0, $gitObject, $header.Length, $bytes.Length)
        $sha1 = [Security.Cryptography.SHA1]::Create()
        try { $actualBlob = ([BitConverter]::ToString($sha1.ComputeHash($gitObject))).Replace('-', '').ToLowerInvariant() }
        finally { $sha1.Dispose() }
        if ($actualBlob -ne $expectedBlob) { throw "Git blob verification failed for $($item.Name): $relative" }

        $totalBytes += $bytes.Length
        $verified.Add([pscustomobject]@{ path = $relative; git_blob_sha = $actualBlob; bytes = $bytes.Length })
    }

    $templateRoot = Join-Path $PSScriptRoot 'harness-template'
    foreach ($templateFile in @('project.godot', 'visual_harness.tscn', 'visual_harness.gd')) {
        $templatePath = Join-Path $templateRoot $templateFile
        if (-not (Test-Path -LiteralPath $templatePath -PathType Leaf)) { throw "Harness template file missing: $templateFile" }
        Copy-Item -LiteralPath $templatePath -Destination (Join-Path $stageRoot $templateFile)
    }

    $patcherPath = Join-Path $PSScriptRoot 'Set-LucidHarnessDeterminism.ps1'
    if (-not (Test-Path -LiteralPath $patcherPath -PathType Leaf)) { throw 'Harness determinism patcher is missing.' }
    & $patcherPath -StageRoot $stageRoot | Out-Null
    $patchRecordPath = Join-Path $stageRoot 'harness-determinism-patch.json'
    if (-not (Test-Path -LiteralPath $patchRecordPath -PathType Leaf)) { throw 'Harness determinism patch record was not created.' }
    $patchRecordHash = (Get-FileHash -LiteralPath $patchRecordPath -Algorithm SHA256).Hash.ToLowerInvariant()

    $stageRecord = [ordered]@{
        schema = 'lucid-visual-ab-stage-v1'
        repository = $Repository
        branch = $SourceBranch
        commit = $item.Commit
        branch_head_at_stage = $branchHead
        source_validation_mode = $validationMode
        excluded_unallowlisted_diff_paths = @($excludedDiffPaths)
        verified_file_count = $verified.Count
        total_bytes = $totalBytes
        files = $verified.ToArray()
        harness_template_files = @('project.godot', 'visual_harness.tscn', 'visual_harness.gd')
        deterministic_patch_record_sha256 = $patchRecordHash
        created_utc = [DateTime]::UtcNow.ToString('o')
    }
    $stageRecord | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath (Join-Path $stageRoot 'source-stage-manifest.json') -Encoding UTF8
    Write-Output "AB_SOURCE_STAGE_VERIFIED group=$($item.Name) commit=$($item.Commit) files=$($verified.Count) bytes=$totalBytes"
}

$runRecord = [ordered]@{
    schema = 'lucid-visual-ab-run-v1'
    repository = $Repository
    source_branch = $SourceBranch
    branch_head_at_stage = $branchHead
    source_validation_mode = $validationMode
    excluded_unallowlisted_diff_paths = @($excludedDiffPaths)
    commit_a = $CommitA
    commit_b = $CommitB
    changed_paths = @($changedPaths)
    allowlist_file_count = $allowPaths.Count
    stage_a = 'A'
    stage_b = 'B'
    production_project_config_copied = $false
    unlisted_files_downloaded = $false
    created_utc = [DateTime]::UtcNow.ToString('o')
}
$runRecord | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $RunPath 'ab-stage-manifest.json') -Encoding UTF8
Write-Output "AB_SOURCE_STAGING_COMPLETE A=$CommitA B=$CommitB changed_files=$($changedPaths.Count)"
) {
        throw 'Pinned reviewed pair has an invalid B-side base_view blob SHA.'
    }
    $treeB['base_view.gd'] = [string]$knownPair.BBaseViewBlob
    $changedPaths = @('base_view.gd')
} else {
    # Uncatalogued pairs keep the stricter REST-backed ancestry and tree validation.
    $validationMode = 'GITHUB_REST_VALIDATION'
    $headers = @{ 'User-Agent' = 'LucidSnookerTestAgent'; 'Accept' = 'application/vnd.github+json' }
    $apiRoot = 'https://api.github.com/repos/' + $Repository
    $branchInfo = Invoke-RestMethod -Uri ($apiRoot + '/branches/' + $EncodedBranch) -Headers $headers -TimeoutSec 30
    $branchHead = [string]$branchInfo.commit.sha
    if ($branchHead -notmatch '^[0-9a-f]{40}$') { throw 'Could not resolve the visual branch head.' }

    function Get-CommitTreeMap {
        param([string]$Commit)
        $commitInfo = Invoke-RestMethod -Uri ($apiRoot + '/commits/' + $Commit) -Headers $headers -TimeoutSec 30
        $treeSha = [string]$commitInfo.commit.tree.sha
        if ($treeSha -notmatch '^[0-9a-f]{40}$') { throw "Invalid tree SHA for $Commit." }
        $treeInfo = Invoke-RestMethod -Uri ($apiRoot + '/git/trees/' + $treeSha + '?recursive=1') -Headers $headers -TimeoutSec 60
        if ($treeInfo.truncated -eq $true) { throw "Git tree was truncated for $Commit; refusing incomplete allowlist validation." }
        $map = @{}
        foreach ($node in $treeInfo.tree) {
            if ($node.type -eq 'blob') { $map[[string]$node.path] = [string]$node.sha }
        }
        return ,$map
    }

    function Assert-CommitOnVisualBranch {
        param([string]$Commit, [string]$BranchHead)
        $comparison = Invoke-RestMethod -Uri ($apiRoot + '/compare/' + $Commit + '...' + $BranchHead) -Headers $headers -TimeoutSec 60
        if (($comparison.status -ne 'ahead' -and $comparison.status -ne 'identical') -or
            [int]$comparison.behind_by -ne 0) {
            throw "Commit $Commit is not an ancestor of the current visual branch head."
        }
    }

    Assert-CommitOnVisualBranch -Commit $CommitA -BranchHead $branchHead
    Assert-CommitOnVisualBranch -Commit $CommitB -BranchHead $branchHead

    $pairComparison = Invoke-RestMethod -Uri ($apiRoot + '/compare/' + $CommitA + '...' + $CommitB) -Headers $headers -TimeoutSec 60
    if ($pairComparison.files.Count -ge 300) { throw 'A/B diff is at the GitHub API file cap; refusing potentially incomplete allowlist validation.' }
    foreach ($changed in $pairComparison.files) {
        $changedPath = [string]$changed.filename
        if (-not $allowPaths.ContainsKey($changedPath)) {
            throw "A/B commit changes a path outside the visual allowlist: $changedPath"
        }
        $changedPaths += $changedPath
    }

    $treeA = Get-CommitTreeMap -Commit $CommitA
    $treeB = Get-CommitTreeMap -Commit $CommitB
}
$sourceRoots = @{}
foreach ($item in @(@{ Name = 'A'; Commit = $CommitA; Tree = $treeA }, @{ Name = 'B'; Commit = $CommitB; Tree = $treeB })) {
    $stageRoot = Join-Path $RunPath $item.Name
    if (Test-Path -LiteralPath $stageRoot) { throw "A/B stage folder already exists: $($item.Name)" }
    New-Item -ItemType Directory -Path $stageRoot | Out-Null
    $sourceRoots[$item.Name] = $stageRoot

    $verified = New-Object System.Collections.Generic.List[object]
    $totalBytes = [int64]0
    foreach ($entry in $manifest.files) {
        $relative = [string]$entry.path
        if (-not $item.Tree.ContainsKey($relative)) { throw "Allowlisted file missing at $($item.Name) commit: $relative" }
        $expectedBlob = [string]$item.Tree[$relative]
        if ($expectedBlob -notmatch '^[0-9a-f]{40}$') { throw "Invalid Git blob SHA for $relative" }

        $destination = Join-Path $stageRoot ($relative.Replace('/', [IO.Path]::DirectorySeparatorChar))
        $destinationFull = [IO.Path]::GetFullPath($destination)
        $stagePrefix = [IO.Path]::GetFullPath($stageRoot).TrimEnd('\') + '\'
        if (-not $destinationFull.StartsWith($stagePrefix, [StringComparison]::OrdinalIgnoreCase)) { throw "Path escaped stage root: $relative" }
        $parent = Split-Path -Parent $destinationFull
        if (-not (Test-Path -LiteralPath $parent -PathType Container)) { New-Item -ItemType Directory -Force -Path $parent | Out-Null }
        $check = $parent
        while ($check.StartsWith($stagePrefix, [StringComparison]::OrdinalIgnoreCase)) {
            $dirItem = Get-Item -LiteralPath $check -Force
            if (($dirItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw "Stage path reparse point rejected: $check" }
            $next = Split-Path -Parent $check
            if ([string]::IsNullOrWhiteSpace($next) -or $next -eq $check) { break }
            $check = $next
        }
        if (Test-Path -LiteralPath $destinationFull) { throw "Refusing overwrite: $relative" }

        $reuseFromA = $item.Name -eq 'B' -and
            $relative -notin @('arena.gd', 'audience_live.gdshader') -and
            $treeA.ContainsKey($relative) -and
            [string]$treeA[$relative] -eq $expectedBlob
        if ($reuseFromA) {
            $sourceAPath = Join-Path (Join-Path $RunPath 'A') ($relative.Replace('/', [IO.Path]::DirectorySeparatorChar))
            if (-not (Test-Path -LiteralPath $sourceAPath -PathType Leaf)) { throw "A-side reuse source missing: $relative" }
            Copy-Item -LiteralPath $sourceAPath -Destination $destinationFull
        } else {
            $uri = 'https://raw.githubusercontent.com/' + $Repository + '/' + $item.Commit + '/' + $relative
            Invoke-WebRequest -Uri $uri -OutFile $destinationFull -UseBasicParsing -TimeoutSec 120
        }
        $bytes = [IO.File]::ReadAllBytes($destinationFull)
        $header = [Text.Encoding]::ASCII.GetBytes(('blob ' + $bytes.Length + [char]0))
        $gitObject = New-Object byte[] ($header.Length + $bytes.Length)
        [Buffer]::BlockCopy($header, 0, $gitObject, 0, $header.Length)
        [Buffer]::BlockCopy($bytes, 0, $gitObject, $header.Length, $bytes.Length)
        $sha1 = [Security.Cryptography.SHA1]::Create()
        try { $actualBlob = ([BitConverter]::ToString($sha1.ComputeHash($gitObject))).Replace('-', '').ToLowerInvariant() }
        finally { $sha1.Dispose() }
        if ($actualBlob -ne $expectedBlob) { throw "Git blob verification failed for $($item.Name): $relative" }

        $totalBytes += $bytes.Length
        $verified.Add([pscustomobject]@{ path = $relative; git_blob_sha = $actualBlob; bytes = $bytes.Length })
    }

    $templateRoot = Join-Path $PSScriptRoot 'harness-template'
    foreach ($templateFile in @('project.godot', 'visual_harness.tscn', 'visual_harness.gd')) {
        $templatePath = Join-Path $templateRoot $templateFile
        if (-not (Test-Path -LiteralPath $templatePath -PathType Leaf)) { throw "Harness template file missing: $templateFile" }
        Copy-Item -LiteralPath $templatePath -Destination (Join-Path $stageRoot $templateFile)
    }

    $patcherPath = Join-Path $PSScriptRoot 'Set-LucidHarnessDeterminism.ps1'
    if (-not (Test-Path -LiteralPath $patcherPath -PathType Leaf)) { throw 'Harness determinism patcher is missing.' }
    & $patcherPath -StageRoot $stageRoot | Out-Null
    $patchRecordPath = Join-Path $stageRoot 'harness-determinism-patch.json'
    if (-not (Test-Path -LiteralPath $patchRecordPath -PathType Leaf)) { throw 'Harness determinism patch record was not created.' }
    $patchRecordHash = (Get-FileHash -LiteralPath $patchRecordPath -Algorithm SHA256).Hash.ToLowerInvariant()

    $stageRecord = [ordered]@{
        schema = 'lucid-visual-ab-stage-v1'
        repository = $Repository
        branch = $SourceBranch
        commit = $item.Commit
        branch_head_at_stage = $branchHead
        source_validation_mode = $validationMode
        excluded_unallowlisted_diff_paths = @($excludedDiffPaths)
        verified_file_count = $verified.Count
        total_bytes = $totalBytes
        files = $verified.ToArray()
        harness_template_files = @('project.godot', 'visual_harness.tscn', 'visual_harness.gd')
        deterministic_patch_record_sha256 = $patchRecordHash
        created_utc = [DateTime]::UtcNow.ToString('o')
    }
    $stageRecord | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath (Join-Path $stageRoot 'source-stage-manifest.json') -Encoding UTF8
    Write-Output "AB_SOURCE_STAGE_VERIFIED group=$($item.Name) commit=$($item.Commit) files=$($verified.Count) bytes=$totalBytes"
}

$runRecord = [ordered]@{
    schema = 'lucid-visual-ab-run-v1'
    repository = $Repository
    source_branch = $SourceBranch
    branch_head_at_stage = $branchHead
    source_validation_mode = $validationMode
    excluded_unallowlisted_diff_paths = @($excludedDiffPaths)
    commit_a = $CommitA
    commit_b = $CommitB
    changed_paths = @($changedPaths)
    allowlist_file_count = $allowPaths.Count
    stage_a = 'A'
    stage_b = 'B'
    production_project_config_copied = $false
    unlisted_files_downloaded = $false
    created_utc = [DateTime]::UtcNow.ToString('o')
}
$runRecord | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $RunPath 'ab-stage-manifest.json') -Encoding UTF8
Write-Output "AB_SOURCE_STAGING_COMPLETE A=$CommitA B=$CommitB changed_files=$($changedPaths.Count)"
) {
        throw 'Pinned reviewed pair has an invalid B-side base_view blob SHA.'
    }
    $treeB['base_view.gd'] = [string]$knownPair.BBaseViewBlob
    $changedPaths = @('base_view.gd')
} else {
    # Uncatalogued pairs keep the stricter REST-backed ancestry and tree validation.
    $validationMode = 'GITHUB_REST_VALIDATION'
    $headers = @{ 'User-Agent' = 'LucidSnookerTestAgent'; 'Accept' = 'application/vnd.github+json' }
    $apiRoot = 'https://api.github.com/repos/' + $Repository
    $branchInfo = Invoke-RestMethod -Uri ($apiRoot + '/branches/' + $EncodedBranch) -Headers $headers -TimeoutSec 30
    $branchHead = [string]$branchInfo.commit.sha
    if ($branchHead -notmatch '^[0-9a-f]{40}$') { throw 'Could not resolve the visual branch head.' }

    function Get-CommitTreeMap {
        param([string]$Commit)
        $commitInfo = Invoke-RestMethod -Uri ($apiRoot + '/commits/' + $Commit) -Headers $headers -TimeoutSec 30
        $treeSha = [string]$commitInfo.commit.tree.sha
        if ($treeSha -notmatch '^[0-9a-f]{40}$') { throw "Invalid tree SHA for $Commit." }
        $treeInfo = Invoke-RestMethod -Uri ($apiRoot + '/git/trees/' + $treeSha + '?recursive=1') -Headers $headers -TimeoutSec 60
        if ($treeInfo.truncated -eq $true) { throw "Git tree was truncated for $Commit; refusing incomplete allowlist validation." }
        $map = @{}
        foreach ($node in $treeInfo.tree) {
            if ($node.type -eq 'blob') { $map[[string]$node.path] = [string]$node.sha }
        }
        return ,$map
    }

    function Assert-CommitOnVisualBranch {
        param([string]$Commit, [string]$BranchHead)
        $comparison = Invoke-RestMethod -Uri ($apiRoot + '/compare/' + $Commit + '...' + $BranchHead) -Headers $headers -TimeoutSec 60
        if (($comparison.status -ne 'ahead' -and $comparison.status -ne 'identical') -or
            [int]$comparison.behind_by -ne 0) {
            throw "Commit $Commit is not an ancestor of the current visual branch head."
        }
    }

    Assert-CommitOnVisualBranch -Commit $CommitA -BranchHead $branchHead
    Assert-CommitOnVisualBranch -Commit $CommitB -BranchHead $branchHead

    $pairComparison = Invoke-RestMethod -Uri ($apiRoot + '/compare/' + $CommitA + '...' + $CommitB) -Headers $headers -TimeoutSec 60
    if ($pairComparison.files.Count -ge 300) { throw 'A/B diff is at the GitHub API file cap; refusing potentially incomplete allowlist validation.' }
    foreach ($changed in $pairComparison.files) {
        $changedPath = [string]$changed.filename
        if (-not $allowPaths.ContainsKey($changedPath)) {
            throw "A/B commit changes a path outside the visual allowlist: $changedPath"
        }
        $changedPaths += $changedPath
    }

    $treeA = Get-CommitTreeMap -Commit $CommitA
    $treeB = Get-CommitTreeMap -Commit $CommitB
}
$sourceRoots = @{}
foreach ($item in @(@{ Name = 'A'; Commit = $CommitA; Tree = $treeA }, @{ Name = 'B'; Commit = $CommitB; Tree = $treeB })) {
    $stageRoot = Join-Path $RunPath $item.Name
    if (Test-Path -LiteralPath $stageRoot) { throw "A/B stage folder already exists: $($item.Name)" }
    New-Item -ItemType Directory -Path $stageRoot | Out-Null
    $sourceRoots[$item.Name] = $stageRoot

    $verified = New-Object System.Collections.Generic.List[object]
    $totalBytes = [int64]0
    foreach ($entry in $manifest.files) {
        $relative = [string]$entry.path
        if (-not $item.Tree.ContainsKey($relative)) { throw "Allowlisted file missing at $($item.Name) commit: $relative" }
        $expectedBlob = [string]$item.Tree[$relative]
        if ($expectedBlob -notmatch '^[0-9a-f]{40}$') { throw "Invalid Git blob SHA for $relative" }

        $destination = Join-Path $stageRoot ($relative.Replace('/', [IO.Path]::DirectorySeparatorChar))
        $destinationFull = [IO.Path]::GetFullPath($destination)
        $stagePrefix = [IO.Path]::GetFullPath($stageRoot).TrimEnd('\') + '\'
        if (-not $destinationFull.StartsWith($stagePrefix, [StringComparison]::OrdinalIgnoreCase)) { throw "Path escaped stage root: $relative" }
        $parent = Split-Path -Parent $destinationFull
        if (-not (Test-Path -LiteralPath $parent -PathType Container)) { New-Item -ItemType Directory -Force -Path $parent | Out-Null }
        $check = $parent
        while ($check.StartsWith($stagePrefix, [StringComparison]::OrdinalIgnoreCase)) {
            $dirItem = Get-Item -LiteralPath $check -Force
            if (($dirItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw "Stage path reparse point rejected: $check" }
            $next = Split-Path -Parent $check
            if ([string]::IsNullOrWhiteSpace($next) -or $next -eq $check) { break }
            $check = $next
        }
        if (Test-Path -LiteralPath $destinationFull) { throw "Refusing overwrite: $relative" }

        $reuseFromA = $item.Name -eq 'B' -and
            $relative -notin @('arena.gd', 'audience_live.gdshader') -and
            $treeA.ContainsKey($relative) -and
            [string]$treeA[$relative] -eq $expectedBlob
        if ($reuseFromA) {
            $sourceAPath = Join-Path (Join-Path $RunPath 'A') ($relative.Replace('/', [IO.Path]::DirectorySeparatorChar))
            if (-not (Test-Path -LiteralPath $sourceAPath -PathType Leaf)) { throw "A-side reuse source missing: $relative" }
            Copy-Item -LiteralPath $sourceAPath -Destination $destinationFull
        } else {
            $uri = 'https://raw.githubusercontent.com/' + $Repository + '/' + $item.Commit + '/' + $relative
            Invoke-WebRequest -Uri $uri -OutFile $destinationFull -UseBasicParsing -TimeoutSec 120
        }
        $bytes = [IO.File]::ReadAllBytes($destinationFull)
        $header = [Text.Encoding]::ASCII.GetBytes(('blob ' + $bytes.Length + [char]0))
        $gitObject = New-Object byte[] ($header.Length + $bytes.Length)
        [Buffer]::BlockCopy($header, 0, $gitObject, 0, $header.Length)
        [Buffer]::BlockCopy($bytes, 0, $gitObject, $header.Length, $bytes.Length)
        $sha1 = [Security.Cryptography.SHA1]::Create()
        try { $actualBlob = ([BitConverter]::ToString($sha1.ComputeHash($gitObject))).Replace('-', '').ToLowerInvariant() }
        finally { $sha1.Dispose() }
        if ($actualBlob -ne $expectedBlob) { throw "Git blob verification failed for $($item.Name): $relative" }

        $totalBytes += $bytes.Length
        $verified.Add([pscustomobject]@{ path = $relative; git_blob_sha = $actualBlob; bytes = $bytes.Length })
    }

    $templateRoot = Join-Path $PSScriptRoot 'harness-template'
    foreach ($templateFile in @('project.godot', 'visual_harness.tscn', 'visual_harness.gd')) {
        $templatePath = Join-Path $templateRoot $templateFile
        if (-not (Test-Path -LiteralPath $templatePath -PathType Leaf)) { throw "Harness template file missing: $templateFile" }
        Copy-Item -LiteralPath $templatePath -Destination (Join-Path $stageRoot $templateFile)
    }

    $patcherPath = Join-Path $PSScriptRoot 'Set-LucidHarnessDeterminism.ps1'
    if (-not (Test-Path -LiteralPath $patcherPath -PathType Leaf)) { throw 'Harness determinism patcher is missing.' }
    & $patcherPath -StageRoot $stageRoot | Out-Null
    $patchRecordPath = Join-Path $stageRoot 'harness-determinism-patch.json'
    if (-not (Test-Path -LiteralPath $patchRecordPath -PathType Leaf)) { throw 'Harness determinism patch record was not created.' }
    $patchRecordHash = (Get-FileHash -LiteralPath $patchRecordPath -Algorithm SHA256).Hash.ToLowerInvariant()

    $stageRecord = [ordered]@{
        schema = 'lucid-visual-ab-stage-v1'
        repository = $Repository
        branch = $SourceBranch
        commit = $item.Commit
        branch_head_at_stage = $branchHead
        source_validation_mode = $validationMode
        excluded_unallowlisted_diff_paths = @($excludedDiffPaths)
        verified_file_count = $verified.Count
        total_bytes = $totalBytes
        files = $verified.ToArray()
        harness_template_files = @('project.godot', 'visual_harness.tscn', 'visual_harness.gd')
        deterministic_patch_record_sha256 = $patchRecordHash
        created_utc = [DateTime]::UtcNow.ToString('o')
    }
    $stageRecord | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath (Join-Path $stageRoot 'source-stage-manifest.json') -Encoding UTF8
    Write-Output "AB_SOURCE_STAGE_VERIFIED group=$($item.Name) commit=$($item.Commit) files=$($verified.Count) bytes=$totalBytes"
}

$runRecord = [ordered]@{
    schema = 'lucid-visual-ab-run-v1'
    repository = $Repository
    source_branch = $SourceBranch
    branch_head_at_stage = $branchHead
    source_validation_mode = $validationMode
    excluded_unallowlisted_diff_paths = @($excludedDiffPaths)
    commit_a = $CommitA
    commit_b = $CommitB
    changed_paths = @($changedPaths)
    allowlist_file_count = $allowPaths.Count
    stage_a = 'A'
    stage_b = 'B'
    production_project_config_copied = $false
    unlisted_files_downloaded = $false
    created_utc = [DateTime]::UtcNow.ToString('o')
}
$runRecord | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $RunPath 'ab-stage-manifest.json') -Encoding UTF8
Write-Output "AB_SOURCE_STAGING_COMPLETE A=$CommitA B=$CommitB changed_files=$($changedPaths.Count)"

#Requires -Version 5.1
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$RunDirectory
)

# Lucid Snooker v0.2 — local evidence inventory and report builder.
# This script does NOT launch Godot, read project credentials, access the network,
# upload reports, delete files, or modify game source.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$ExpectedRunsRoot = 'D:\Godot\test\LucidSnookerTestAgent\runs'
$MaximumManifestBytes = 32768
$MaximumCaptureFiles = 500
$MaximumEvidenceFileBytes = 209715200
$MaximumLogFiles = 100
$MaximumLogFileBytes = 52428800

function Assert-NotReparsePoint([string]$Path) {
    $item = Get-Item -LiteralPath $Path -Force -ErrorAction Stop
    if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
        throw "Reparse points are not permitted in agent-owned run paths: $Path"
    }
}

function Get-ImageEvidence([string]$Folder, [string]$RelativeFolder) {
    $result = New-Object System.Collections.Generic.List[object]
    $problems = New-Object System.Collections.Generic.List[string]

    if (-not (Test-Path -LiteralPath $Folder -PathType Container)) {
        $problems.Add("Missing capture directory: $RelativeFolder")
        return [pscustomobject]@{
            files = @()
            problems = $problems.ToArray()
        }
    }

    Assert-NotReparsePoint $Folder
    $entries = @(Get-ChildItem -LiteralPath $Folder -Force)
    if ($entries.Count -gt $MaximumCaptureFiles) {
        throw "Capture directory exceeds the $MaximumCaptureFiles-file safety limit: $RelativeFolder"
    }

    foreach ($entry in $entries) {
        if ($entry.PSIsContainer) {
            $problems.Add("Unexpected subdirectory: $RelativeFolder/$($entry.Name)")
            continue
        }
        Assert-NotReparsePoint $entry.FullName

        if ($entry.Name -ieq 'capture-metadata.json') {
            continue
        }
        if ($entry.Extension -ine '.png') {
            $problems.Add("Unexpected non-PNG file: $RelativeFolder/$($entry.Name)")
            continue
        }
        if ($entry.Length -le 0 -or $entry.Length -gt $MaximumEvidenceFileBytes) {
            $problems.Add("PNG file size outside the permitted range: $RelativeFolder/$($entry.Name)")
            continue
        }

        $width = $null
        $height = $null
        $image = $null
        try {
            $image = [System.Drawing.Image]::FromFile($entry.FullName)
            $width = [int]$image.Width
            $height = [int]$image.Height
            if ($width -lt 1 -or $height -lt 1 -or $width -gt 16384 -or $height -gt 16384) {
                throw 'Image dimensions are outside the permitted range.'
            }
        } catch {
            $problems.Add("Unreadable PNG: $RelativeFolder/$($entry.Name)")
            continue
        } finally {
            if ($null -ne $image) { $image.Dispose() }
        }

        $hash = (Get-FileHash -LiteralPath $entry.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
        $result.Add([pscustomobject]@{
            name = $entry.Name
            relative_path = "$RelativeFolder/$($entry.Name)"
            bytes = [int64]$entry.Length
            width = $width
            height = $height
            sha256 = $hash
        })
    }

    return [pscustomobject]@{
        files = $result.ToArray()
        problems = $problems.ToArray()
    }
}

function Get-LogEvidence([string]$Folder, [string]$RelativeFolder) {
    $result = New-Object System.Collections.Generic.List[object]
    $problems = New-Object System.Collections.Generic.List[string]

    if (-not (Test-Path -LiteralPath $Folder -PathType Container)) {
        return [pscustomobject]@{
            files = @()
            problems = @("Missing log directory: $RelativeFolder")
        }
    }

    Assert-NotReparsePoint $Folder
    $entries = @(Get-ChildItem -LiteralPath $Folder -Force)
    if ($entries.Count -gt $MaximumLogFiles) {
        throw "Log directory exceeds the $MaximumLogFiles-file safety limit: $RelativeFolder"
    }

    foreach ($entry in $entries) {
        if ($entry.PSIsContainer) {
            $problems.Add("Unexpected log subdirectory: $RelativeFolder/$($entry.Name)")
            continue
        }
        Assert-NotReparsePoint $entry.FullName
        if ($entry.Extension -notin @('.log', '.txt', '.json')) {
            $problems.Add("Unexpected log file type: $RelativeFolder/$($entry.Name)")
            continue
        }
        if ($entry.Length -gt $MaximumLogFileBytes) {
            $problems.Add("Log file exceeds the 50 MB safety limit: $RelativeFolder/$($entry.Name)")
            continue
        }

        $hash = (Get-FileHash -LiteralPath $entry.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
        $result.Add([pscustomobject]@{
            name = $entry.Name
            relative_path = "$RelativeFolder/$($entry.Name)"
            bytes = [int64]$entry.Length
            sha256 = $hash
        })
    }

    return [pscustomobject]@{
        files = $result.ToArray()
        problems = $problems.ToArray()
    }
}

try {
    if (-not (Test-Path -LiteralPath $ExpectedRunsRoot -PathType Container)) {
        throw "Agent-owned runs root does not exist: $ExpectedRunsRoot"
    }
    foreach ($protectedPath in @('D:\Godot', 'D:\Godot\test', 'D:\Godot\test\LucidSnookerTestAgent', $ExpectedRunsRoot)) {
        if (-not (Test-Path -LiteralPath $protectedPath -PathType Container)) {
            throw "Required agent-owned path component is missing: $protectedPath"
        }
        Assert-NotReparsePoint $protectedPath
    }
    $resolvedRoot = (Resolve-Path -LiteralPath $ExpectedRunsRoot).Path.TrimEnd('\')
    $resolvedRun = (Resolve-Path -LiteralPath $RunDirectory).Path.TrimEnd('\')

    if ([string]::Compare(
        (Split-Path -Parent $resolvedRun),
        $resolvedRoot,
        [StringComparison]::OrdinalIgnoreCase
    ) -ne 0) {
        throw 'RunDirectory must be one direct child of the fixed agent-owned runs root.'
    }
    Assert-NotReparsePoint $resolvedRun

    $manifestPath = Join-Path $resolvedRun 'manifest.json'
    if (-not (Test-Path -LiteralPath $manifestPath -PathType Leaf)) {
        throw 'Run manifest is missing. Expected manifest.json in the run directory.'
    }
    Assert-NotReparsePoint $manifestPath
    $manifestItem = Get-Item -LiteralPath $manifestPath
    if ($manifestItem.Length -le 0 -or $manifestItem.Length -gt $MaximumManifestBytes) {
        throw 'Run manifest size is outside the permitted range.'
    }

    $manifest = Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach ($requiredName in @('schema_version', 'task_id', 'stage', 'source_repository', 'source_branch', 'a_commit', 'b_commit')) {
        if ($manifest.PSObject.Properties.Name -notcontains $requiredName) {
            throw "Run manifest is missing required field: $requiredName"
        }
    }

    if ([int]$manifest.schema_version -ne 1) { throw 'Unsupported run manifest schema_version.' }
    if ([string]$manifest.task_id -notmatch '^[a-z0-9][a-z0-9._-]{2,79}$') { throw 'Invalid task_id in run manifest.' }
    if ([string]$manifest.task_id -ine (Split-Path -Leaf $resolvedRun)) { throw 'Run directory name must exactly match manifest task_id.' }
    if ([int]$manifest.stage -lt 1 -or [int]$manifest.stage -gt 99) { throw 'Invalid stage in run manifest.' }
    if ([string]$manifest.source_repository -cne 'sangengluo-ux/lucid-snooker-source') { throw 'Unexpected source repository in run manifest.' }
    if ([string]$manifest.source_branch -cne 'visual/broadcast-ultra') { throw 'Unexpected source branch in run manifest.' }
    if ([string]$manifest.a_commit -notmatch '^[0-9a-f]{40}$') { throw 'Invalid A commit SHA in run manifest.' }
    if ([string]$manifest.b_commit -notmatch '^[0-9a-f]{40}$') { throw 'Invalid B commit SHA in run manifest.' }
    if ([string]$manifest.a_commit -ceq [string]$manifest.b_commit) { throw 'A and B commits must be different for an A/B run.' }

    foreach ($sidePath in @('A', 'B')) {
        $sideRoot = Join-Path $resolvedRun $sidePath
        if (Test-Path -LiteralPath $sideRoot -PathType Container) { Assert-NotReparsePoint $sideRoot }
        foreach ($childName in @('captures', 'logs')) {
            $childPath = Join-Path $sideRoot $childName
            if (Test-Path -LiteralPath $childPath -PathType Container) { Assert-NotReparsePoint $childPath }
        }
    }

    Add-Type -AssemblyName System.Drawing
    $aCapture = Get-ImageEvidence (Join-Path $resolvedRun 'A\captures') 'A/captures'
    $bCapture = Get-ImageEvidence (Join-Path $resolvedRun 'B\captures') 'B/captures'
    $aLogs = Get-LogEvidence (Join-Path $resolvedRun 'A\logs') 'A/logs'
    $bLogs = Get-LogEvidence (Join-Path $resolvedRun 'B\logs') 'B/logs'

    $metadataProblems = New-Object System.Collections.Generic.List[string]
    $captureMetadata = @{}
    foreach ($side in @('A', 'B')) {
        $metadataPath = Join-Path $resolvedRun ($side + '\captures\capture-metadata.json')
        if (-not (Test-Path -LiteralPath $metadataPath -PathType Leaf)) {
            $metadataProblems.Add("Missing capture metadata for $side.")
            continue
        }
        Assert-NotReparsePoint $metadataPath
        $metadataItem = Get-Item -LiteralPath $metadataPath
        if ($metadataItem.Length -le 0 -or $metadataItem.Length -gt 1048576) {
            $metadataProblems.Add("Capture metadata size is invalid for $side.")
            continue
        }
        $meta = Get-Content -LiteralPath $metadataPath -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($meta.schema -ne 'lucid-visual-capture-v1' -or
            $meta.width -ne 1920 -or $meta.height -ne 1080 -or
            $meta.performance_samples.Count -ne 120 -or
            $meta.ball_regions.Count -ne 22) {
            $metadataProblems.Add("Capture metadata schema or fixed capture contract is invalid for $side.")
            continue
        }
        $samples = @($meta.performance_samples | ForEach-Object { [double]$_ } | Sort-Object)
        $sampleCount = $samples.Count
        $rank99 = [Math]::Min($sampleCount - 1, [Math]::Max(0, [int][Math]::Ceiling(0.99 * $sampleCount) - 1))
        $rank95 = [Math]::Min($sampleCount - 1, [Math]::Max(0, [int][Math]::Ceiling(0.95 * $sampleCount) - 1))
        $over10 = @($samples | Where-Object { $_ -gt 10.0 }).Count
        $over167 = @($samples | Where-Object { $_ -gt 16.67 }).Count
        $captureMetadata[$side] = [pscustomobject]@{
            sha256 = (Get-FileHash -LiteralPath $metadataPath -Algorithm SHA256).Hash.ToLowerInvariant()
            width = [int]$meta.width
            height = [int]$meta.height
            camera_fov = [double]$meta.camera_fov
            camera_position = @($meta.camera_position)
            mean_frame_ms = [double]$meta.performance.mean_frame_ms
            p95_frame_ms = [double]$meta.performance.p95_frame_ms
            p99_frame_ms = [double]$samples[$rank99]
            p95_recomputed_frame_ms = [double]$samples[$rank95]
            max_frame_ms = [double]$samples[$sampleCount - 1]
            frames_over_10ms = [int]$over10
            frames_over_16_67ms = [int]$over167
            mean_fps = [double]$meta.performance.mean_fps
            p05_fps = [double]$meta.performance.p05_fps
            performance_sample_count = [int]$meta.performance.sample_count
            ball_count = @($meta.ball_regions).Count
        }
    }
    if ($captureMetadata.ContainsKey('A') -and $captureMetadata.ContainsKey('B')) {
        if ([Math]::Abs($captureMetadata.A.camera_fov - $captureMetadata.B.camera_fov) -gt 0.001) {
            $metadataProblems.Add('A/B camera FOV differs.')
        }
        for ($cameraIndex = 0; $cameraIndex -lt 3; $cameraIndex++) {
            if ([Math]::Abs([double]$captureMetadata.A.camera_position[$cameraIndex] - [double]$captureMetadata.B.camera_position[$cameraIndex]) -gt 0.001) {
                $metadataProblems.Add('A/B camera positions differ.')
                break
            }
        }
    }

    $pixelAuditSummary = $null
    $pixelAuditPath = Join-Path $resolvedRun 'report\pixel-audit.json'
    if (-not (Test-Path -LiteralPath $pixelAuditPath -PathType Leaf)) {
        $metadataProblems.Add('Pixel audit report is missing.')
    } else {
        Assert-NotReparsePoint $pixelAuditPath
        $pixelAuditItem = Get-Item -LiteralPath $pixelAuditPath
        if ($pixelAuditItem.Length -le 0 -or $pixelAuditItem.Length -gt 4194304) {
            $metadataProblems.Add('Pixel audit report size is invalid.')
        } else {
            $pixelAudit = Get-Content -LiteralPath $pixelAuditPath -Raw -Encoding UTF8 | ConvertFrom-Json
            if ($pixelAudit.schema -ne 'lucid-pixel-audit-v1' -or
                $pixelAudit.status -ne 'PIXEL_AUDIT_COMPLETED_NOT_VISUALLY_ACCEPTED' -or
                $pixelAudit.width -ne 1920 -or $pixelAudit.height -ne 1080) {
                $metadataProblems.Add('Pixel audit report schema or dimensions are invalid.')
            } else {
                $pixelAuditSummary = [pscustomobject]@{
                    status = [string]$pixelAudit.status
                    width = [int]$pixelAudit.width
                    height = [int]$pixelAudit.height
                    mean_absolute_channel_difference = [double]$pixelAudit.mean_absolute_channel_difference
                    changed_pixel_fraction_over_8 = [double]$pixelAudit.changed_pixel_fraction_over_8
                    white_ball_clipped_fraction_a = [double]$pixelAudit.white_ball_clipped_fraction_a
                    white_ball_clipped_fraction_b = [double]$pixelAudit.white_ball_clipped_fraction_b
                    red_balls_mean_clipped_fraction_a = [double]$pixelAudit.red_balls_mean_clipped_fraction_a
                    red_balls_mean_clipped_fraction_b = [double]$pixelAudit.red_balls_mean_clipped_fraction_b
                    sha256 = (Get-FileHash -LiteralPath $pixelAuditPath -Algorithm SHA256).Hash.ToLowerInvariant()
                }
            }
        }
    }

    $aByName = @{}
    foreach ($file in $aCapture.files) { $aByName[$file.name.ToLowerInvariant()] = $file }
    $bByName = @{}
    foreach ($file in $bCapture.files) { $bByName[$file.name.ToLowerInvariant()] = $file }

    $pairs = New-Object System.Collections.Generic.List[object]
    $onlyA = New-Object System.Collections.Generic.List[string]
    $onlyB = New-Object System.Collections.Generic.List[string]
    foreach ($key in @($aByName.Keys | Sort-Object)) {
        if ($bByName.ContainsKey($key)) {
            $left = $aByName[$key]
            $right = $bByName[$key]
            $pairs.Add([pscustomobject]@{
                name = $left.name
                a_sha256 = $left.sha256
                b_sha256 = $right.sha256
                a_width = $left.width
                a_height = $left.height
                b_width = $right.width
                b_height = $right.height
                dimensions_match = ($left.width -eq $right.width -and $left.height -eq $right.height)
                byte_identical = ($left.sha256 -ceq $right.sha256)
            })
        } else {
            $onlyA.Add($aByName[$key].name)
        }
    }
    foreach ($key in @($bByName.Keys | Sort-Object)) {
        if (-not $aByName.ContainsKey($key)) { $onlyB.Add($bByName[$key].name) }
    }

    $problems = New-Object System.Collections.Generic.List[string]
    foreach ($problem in $metadataProblems) { $problems.Add([string]$problem) }
    foreach ($problem in @($aCapture.problems) + @($bCapture.problems) + @($aLogs.problems) + @($bLogs.problems)) {
        $problems.Add([string]$problem)
    }
    if ($pairs.Count -eq 0) { $problems.Add('No paired PNG screenshots were found.') }
    if ($onlyA.Count -gt 0) { $problems.Add('A contains screenshots that are missing from B.') }
    if ($onlyB.Count -gt 0) { $problems.Add('B contains screenshots that are missing from A.') }
    foreach ($pair in $pairs) {
        if (-not $pair.dimensions_match) {
            $problems.Add("Paired screenshot dimensions differ: $($pair.name)")
        }
    }

    $status = 'READY_FOR_VISUAL_REVIEW'
    if ($problems.Count -gt 0) { $status = 'INCOMPLETE' }

    $report = [pscustomobject]@{
        schema_version = 1
        report_type = 'LucidSnooker-v0.2-local-evidence-inventory'
        created_utc = [DateTime]::UtcNow.ToString('o')
        status = $status
        task = [pscustomobject]@{
            task_id = [string]$manifest.task_id
            stage = [int]$manifest.stage
            source_repository = [string]$manifest.source_repository
            source_branch = [string]$manifest.source_branch
            a_commit = [string]$manifest.a_commit
            b_commit = [string]$manifest.b_commit
        }
        capture_summary = [pscustomobject]@{
            a_count = @($aCapture.files).Count
            b_count = @($bCapture.files).Count
            paired_count = $pairs.Count
            only_in_a = $onlyA.ToArray()
            only_in_b = $onlyB.ToArray()
            pairs = $pairs.ToArray()
        }
        screenshots = [pscustomobject]@{
            a = @($aCapture.files)
            b = @($bCapture.files)
        }
        logs = [pscustomobject]@{
            a = @($aLogs.files)
            b = @($bLogs.files)
        }
        capture_metadata = [pscustomobject]@{ a = $captureMetadata['A']; b = $captureMetadata['B'] }
        pixel_audit = $pixelAuditSummary
        problems = $problems.ToArray()
        interpretation = 'Quantitative evidence inventory and pixel metrics only. Metrics do not constitute a subjective visual-quality judgement, game correctness pass, online subsystem validation, or automatic A/B winner decision.'
        safety = [pscustomobject]@{
            scope = 'This report-builder execution only; earlier workflow steps are not represented.'
            godot_launched = $false
            game_source_modified = $false
            network_accessed = $false
            credentials_read = $false
            report_uploaded = $false
            files_deleted = $false
        }
    }

    $reportDirectory = Join-Path $resolvedRun 'report'
    if (Test-Path -LiteralPath $reportDirectory) {
        Assert-NotReparsePoint $reportDirectory
    } else {
        New-Item -ItemType Directory -Path $reportDirectory | Out-Null
    }
    $reportJsonPath = Join-Path $reportDirectory 'report.json'
    $reportMarkdownPath = Join-Path $reportDirectory 'REPORT.md'
    foreach ($outputPath in @($reportJsonPath, $reportMarkdownPath)) {
        if (Test-Path -LiteralPath $outputPath) { Assert-NotReparsePoint $outputPath }
    }

    $report | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $reportJsonPath -Encoding UTF8

    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add('# Lucid Snooker — Local Evidence Inventory')
    $lines.Add('')
    $lines.Add(('- Status: **{0}**' -f $status))
    $lines.Add(('- Task: {0}' -f [string]$manifest.task_id))
    $lines.Add(('- Stage: {0}' -f [int]$manifest.stage))
    $lines.Add(('- A commit: {0}' -f [string]$manifest.a_commit))
    $lines.Add(('- B commit: {0}' -f [string]$manifest.b_commit))
    $lines.Add(('- Created UTC: {0}' -f $report.created_utc))
    $lines.Add('')
    $lines.Add('## Screenshot pairing')
    $lines.Add('')
    $lines.Add(('- A screenshots: {0}' -f @($aCapture.files).Count))
    $lines.Add(('- B screenshots: {0}' -f @($bCapture.files).Count))
    $lines.Add(('- Matched names: {0}' -f $pairs.Count))
    $lines.Add('')
    $lines.Add('| File | A dimensions | B dimensions | Dimensions match | SHA-256 identical |')
    $lines.Add('|---|---:|---:|---|---|')
    foreach ($pair in $pairs) {
        $aSize = '{0}x{1}' -f $pair.a_width, $pair.a_height
        $bSize = '{0}x{1}' -f $pair.b_width, $pair.b_height
        $lines.Add(('| {0} | {1} | {2} | {3} | {4} |' -f $pair.name, $aSize, $bSize, $pair.dimensions_match, $pair.byte_identical))
    }

    $lines.Add('')
    $lines.Add('## Pixel and performance metrics')
    $lines.Add('')
    if ($null -eq $pixelAuditSummary) {
        $lines.Add('Pixel audit unavailable.')
    } else {
        $lines.Add(('- Mean absolute channel difference: {0:N4}' -f $pixelAuditSummary.mean_absolute_channel_difference))
        $lines.Add(('- Changed pixel fraction (>8): {0:P3}' -f $pixelAuditSummary.changed_pixel_fraction_over_8))
        $lines.Add(('- White-ball clipped fraction A/B: {0:P3} / {1:P3}' -f $pixelAuditSummary.white_ball_clipped_fraction_a, $pixelAuditSummary.white_ball_clipped_fraction_b))
        $lines.Add(('- Red-ball mean clipped fraction A/B: {0:P3} / {1:P3}' -f $pixelAuditSummary.red_balls_mean_clipped_fraction_a, $pixelAuditSummary.red_balls_mean_clipped_fraction_b))
    }
    if ($captureMetadata.ContainsKey('A') -and $captureMetadata.ContainsKey('B')) {
        $lines.Add(('- Mean FPS A/B: {0:N1} / {1:N1}' -f $captureMetadata.A.mean_fps, $captureMetadata.B.mean_fps))
        $lines.Add(('- P05 FPS estimate A/B: {0:N1} / {1:N1}' -f $captureMetadata.A.p05_fps, $captureMetadata.B.p05_fps))
        $lines.Add(('- P95 frame time A/B: {0:N2} ms / {1:N2} ms' -f $captureMetadata.A.p95_frame_ms, $captureMetadata.B.p95_frame_ms))
        $lines.Add(('- P99 frame time A/B: {0:N2} ms / {1:N2} ms' -f $captureMetadata.A.p99_frame_ms, $captureMetadata.B.p99_frame_ms))
        $lines.Add(('- Max frame time A/B: {0:N2} ms / {1:N2} ms' -f $captureMetadata.A.max_frame_ms, $captureMetadata.B.max_frame_ms))
        $lines.Add(('- Frames over 10 ms A/B: {0} / {1} of {2} / {3}' -f $captureMetadata.A.frames_over_10ms, $captureMetadata.B.frames_over_10ms, $captureMetadata.A.performance_sample_count, $captureMetadata.B.performance_sample_count))
        $lines.Add(('- Frames over 16.67 ms A/B: {0} / {1}' -f $captureMetadata.A.frames_over_16_67ms, $captureMetadata.B.frames_over_16_67ms))
    }
    $lines.Add('')
    $lines.Add('## Issues')
    $lines.Add('')
    if ($problems.Count -eq 0) {
        $lines.Add('No inventory or pairing issues were detected.')
    } else {
        foreach ($problem in $problems) { $lines.Add(('- {0}' -f $problem)) }
    }
    $lines.Add('')
    $lines.Add('## Evidence hashes')
    $lines.Add('')
    foreach ($side in @(
        [pscustomobject]@{ label = 'A'; files = @($aCapture.files) },
        [pscustomobject]@{ label = 'B'; files = @($bCapture.files) }
    )) {
        $lines.Add(('### {0}' -f $side.label))
        $lines.Add('')
        foreach ($file in $side.files) {
            $lines.Add(('- {0} — {1} bytes — SHA-256 {2}' -f $file.relative_path, $file.bytes, $file.sha256))
        }
        $lines.Add('')
    }
    $lines.Add('## Scope and limitations')
    $lines.Add('')
    $lines.Add('This report includes quantitative pixel and frame-time metrics when paired capture metadata is present. These metrics are diagnostic evidence, not an automatic quality pass or A/B winner. Matching image dimensions alone do not prove identical camera state or comparable rendering conditions. Log contents are not copied into this report; only file names, sizes, and hashes are recorded.')
    $lines.Add('')
    $lines.Add('This report-builder step itself did not launch Godot, modify game source, access a network or credential store, upload a report, or delete files. The capture process and its runtime logs are recorded separately in this run.')

    $lines | Set-Content -LiteralPath $reportMarkdownPath -Encoding UTF8

    Write-Host ''
    Write-Host 'Lucid Snooker v0.2 local evidence inventory completed.'
    Write-Host ('Status: {0}' -f $status)
    Write-Host ('Paired screenshots: {0}' -f $pairs.Count)
    Write-Host ('A-only / B-only: {0} / {1}' -f $onlyA.Count, $onlyB.Count)
    Write-Host ('Report: {0}' -f $reportMarkdownPath)
    Write-Host ('JSON: {0}' -f $reportJsonPath)
    Write-Host 'Safety: no game launch, source modification, network access, credential access, upload, or deletion.'
    if ($status -ne 'READY_FOR_VISUAL_REVIEW') { throw 'Evidence inventory is incomplete; inspect report.json and REPORT.md.' }
} catch {
    $failure = $_
    $message = "Evidence inventory stopped safely: " + $failure.Exception.Message
    if ($failure.InvocationInfo -and $failure.InvocationInfo.PositionMessage) {
        $message += [Environment]::NewLine + $failure.InvocationInfo.PositionMessage
    }
    if ($failure.ScriptStackTrace) {
        $message += [Environment]::NewLine + $failure.ScriptStackTrace
    }
    Write-Error $message
    throw $message
}

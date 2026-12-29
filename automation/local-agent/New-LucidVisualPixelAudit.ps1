[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$RunDirectory
)

$ErrorActionPreference = 'Stop'
$OwnedRoot = [IO.Path]::GetFullPath('D:\Godot\test\LucidSnookerTestAgent\runs')
$RunPath = [IO.Path]::GetFullPath($RunDirectory)
$OwnedPrefix = $OwnedRoot.TrimEnd('\') + '\'

if (-not (Test-Path -LiteralPath $OwnedRoot -PathType Container)) { throw 'Agent-owned runs root does not exist.' }
$ownedItem = Get-Item -LiteralPath $OwnedRoot -Force
if (($ownedItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw 'Agent-owned runs root reparse point rejected.' }
if (-not $RunPath.StartsWith($OwnedPrefix, [StringComparison]::OrdinalIgnoreCase)) { throw 'RunDirectory must be beneath the fixed agent-owned runs root.' }
if (-not (Test-Path -LiteralPath $RunPath -PathType Container)) { throw 'RunDirectory does not exist.' }

$cursor = $RunPath
while ($cursor.StartsWith($OwnedPrefix, [StringComparison]::OrdinalIgnoreCase)) {
    $item = Get-Item -LiteralPath $cursor -Force
    if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw "Reparse point rejected: $cursor" }
    $parent = Split-Path -Parent $cursor
    if ([string]::IsNullOrWhiteSpace($parent) -or $parent -eq $cursor) { break }
    $cursor = $parent
}

$runManifestPath = Join-Path $RunPath 'ab-stage-manifest.json'
if (-not (Test-Path -LiteralPath $runManifestPath -PathType Leaf)) { throw 'A/B source stage manifest is missing.' }
$runManifest = Get-Content -LiteralPath $runManifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
if ($runManifest.schema -ne 'lucid-visual-ab-run-v1' -or $runManifest.stage_a -ne 'A' -or $runManifest.stage_b -ne 'B') {
    throw 'A/B source stage manifest schema is invalid.'
}

$captures = @{}
$regions = @{}
foreach ($group in @('A', 'B')) {
    $stageRoot = Join-Path $RunPath $group
    $stageManifestPath = Join-Path $stageRoot 'source-stage-manifest.json'
    $patchRecordPath = Join-Path $stageRoot 'harness-determinism-patch.json'
    if (-not (Test-Path -LiteralPath $stageManifestPath -PathType Leaf) -or
        -not (Test-Path -LiteralPath $patchRecordPath -PathType Leaf)) {
        throw "Source stage or deterministic patch record is missing for group $group."
    }
    $stageManifest = Get-Content -LiteralPath $stageManifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $patchRecord = Get-Content -LiteralPath $patchRecordPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $expectedCommit = if ($group -eq 'A') { $runManifest.commit_a } else { $runManifest.commit_b }
    if ($stageManifest.schema -ne 'lucid-visual-ab-stage-v1' -or
        $stageManifest.commit -ne $expectedCommit -or
        $stageManifest.verified_file_count -ne 56 -or
        $patchRecord.schema -ne 'lucid-harness-determinism-patch-v2' -or
        $patchRecord.production_source_modified -ne $false) {
        throw "Source stage or deterministic patch validation failed for group $group."
    }
    $captureRoot = Join-Path $stageRoot 'captures'
    $metadataPath = Join-Path $captureRoot 'capture-metadata.json'
    $imagePath = Join-Path $captureRoot 'lucid_visual_capture.png'
    if (-not (Test-Path -LiteralPath $metadataPath -PathType Leaf) -or
        -not (Test-Path -LiteralPath $imagePath -PathType Leaf)) {
        throw "Missing capture image or metadata for group $group."
    }
    foreach ($candidate in @($stageRoot, $captureRoot, $metadataPath, $imagePath)) {
        $candidateItem = Get-Item -LiteralPath $candidate -Force
        if (($candidateItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
            throw "Capture path reparse point rejected: $candidate"
        }
    }
    $meta = Get-Content -LiteralPath $metadataPath -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($meta.schema -ne 'lucid-visual-capture-v1' -or
        [double]$meta.fixed_shader_time -ne 0.0 -or
        $meta.status -ne 'CAPTURE_CREATED_NOT_VISUALLY_ACCEPTED' -or
        $meta.width -ne 1920 -or $meta.height -ne 1080 -or
        $meta.viewport_width -ne 1920 -or $meta.viewport_height -ne 1080 -or
        $meta.performance_samples.Count -ne 120 -or
        $meta.ball_regions.Count -ne 22) {
        throw "Capture metadata failed fixed resolution, sample count, or ball-layout checks for $group."
    }
    if ($meta.capture_output_mode -ne 'direct_agent_run_folder' -or
        [IO.Path]::GetFullPath([string]$meta.capture_output_dir) -ine [IO.Path]::GetFullPath($captureRoot)) {
        throw "Capture output directory is not the exact agent-owned capture folder for group $group."
    }
    $captures[$group] = $imagePath
    $regions[$group] = $meta
}

for ($i = 0; $i -lt 3; $i++) {
    if ([Math]::Abs([double]$regions.A.camera_position[$i] - [double]$regions.B.camera_position[$i]) -gt 0.001) {
        throw 'A/B camera positions differ; pixel comparison would not be controlled.'
    }
}
if ([Math]::Abs([double]$regions.A.camera_fov - [double]$regions.B.camera_fov) -gt 0.001) {
    throw 'A/B camera FOV differs; pixel comparison would not be controlled.'
}

# Compile the C# audit types before constructing typed BallRegion arrays.
$auditSource = Join-Path $PSScriptRoot 'LucidPixelAudit.cs'
if (-not (Test-Path -LiteralPath $auditSource -PathType Leaf)) { throw 'Pixel audit engine source is missing.' }
if (-not ('LucidSnooker.Automation.PixelAudit' -as [type])) {
    Add-Type -Path $auditSource -ReferencedAssemblies @('System.dll', 'System.Core.dll', 'System.Drawing.dll')
}

$regionA = New-Object 'LucidSnooker.Automation.BallRegion[]' 22
$regionB = New-Object 'LucidSnooker.Automation.BallRegion[]' 22
for ($i = 0; $i -lt 22; $i++) {
    foreach ($pair in @(@{ Group = 'A'; Target = $regionA }, @{ Group = 'B'; Target = $regionB })) {
        $source = $regions[$pair.Group].ball_regions[$i]
        $target = [LucidSnooker.Automation.BallRegion]::new()
        $target.index = [int]$source.index
        $target.value = [int]$source.value
        $target.screen_x = [double]$source.screen_x
        $target.screen_y = [double]$source.screen_y
        $target.radius_pixels = [double]$source.radius_pixels
        $pair.Target[$i] = $target
    }
}

$result = [LucidSnooker.Automation.PixelAudit]::Analyze(
    $captures.A,
    $captures.B,
    $regionA,
    $regionB
)

$reportRoot = Join-Path $RunPath 'report'
if (-not (Test-Path -LiteralPath $reportRoot -PathType Container)) {
    New-Item -ItemType Directory -Path $reportRoot | Out-Null
}
$reportItem = Get-Item -LiteralPath $reportRoot -Force
if (($reportItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw 'Report folder reparse point rejected.' }
$outputPath = Join-Path $reportRoot 'pixel-audit.json'
if (Test-Path -LiteralPath $outputPath) { throw 'Pixel audit output already exists; refusing overwrite.' }
$result | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $outputPath -Encoding UTF8

Write-Output "PIXEL_AUDIT_COMPLETE width=$($result.width) height=$($result.height)"
Write-Output ("MEAN_ABS_CHANNEL_DIFF={0:N4}" -f $result.mean_absolute_channel_difference)
Write-Output ("CHANGED_PIXEL_FRACTION_OVER_8={0:P3}" -f $result.changed_pixel_fraction_over_8)
Write-Output ("WHITE_BALL_CLIPPED_A={0:P3} WHITE_BALL_CLIPPED_B={1:P3}" -f $result.white_ball_clipped_fraction_a, $result.white_ball_clipped_fraction_b)
Write-Output ("RED_BALLS_MEAN_CLIPPED_A={0:P3} RED_BALLS_MEAN_CLIPPED_B={1:P3}" -f $result.red_balls_mean_clipped_fraction_a, $result.red_balls_mean_clipped_fraction_b)
Write-Output "PIXEL_AUDIT_REPORT=$outputPath"

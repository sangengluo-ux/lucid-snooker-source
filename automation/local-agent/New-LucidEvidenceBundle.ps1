#Requires -Version 5.1
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$RunDirectory
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.IO.Compression.FileSystem

$OwnedRoot = [IO.Path]::GetFullPath('D:\Godot\test\LucidSnookerTestAgent\runs')
$RunPath = [IO.Path]::GetFullPath($RunDirectory)
$Prefix = $OwnedRoot.TrimEnd('\') + '\'

function Assert-OwnedPath([string]$Path, [bool]$MustExist = $true) {
    $full = [IO.Path]::GetFullPath($Path)
    if (-not $full.StartsWith($Prefix, [StringComparison]::OrdinalIgnoreCase)) {
        throw "Evidence path is outside the fixed agent-owned runs root: $Path"
    }
    if ($MustExist -and -not (Test-Path -LiteralPath $full)) {
        throw "Required evidence path is missing: $Path"
    }
    $cursor = $full
    while ($cursor.StartsWith($Prefix, [StringComparison]::OrdinalIgnoreCase)) {
        if (Test-Path -LiteralPath $cursor) {
            $item = Get-Item -LiteralPath $cursor -Force
            if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
                throw "Evidence path reparse point rejected: $cursor"
            }
        }
        $parent = Split-Path -Parent $cursor
        if ([string]::IsNullOrWhiteSpace($parent) -or $parent -eq $cursor) { break }
        $cursor = $parent
    }
    return $full
}

function New-BallContactSheet([string]$ImagePath, [string]$MetadataPath, [string]$OutputPath, [string]$Label) {
    $image = $null
    $canvas = $null
    $graphics = $null
    $font = $null
    $brush = $null
    $frameBrush = $null
    try {
        $image = [System.Drawing.Bitmap]::FromFile($ImagePath)
        $metadata = Get-Content -LiteralPath $MetadataPath -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($image.Width -ne 1920 -or $image.Height -ne 1080 -or $metadata.ball_regions.Count -ne 22) {
            throw "Contact sheet input contract failed for group $Label."
        }

        $columns = 4
        $rows = 6
        $cellWidth = 168
        $cellHeight = 168
        $canvasWidth = [int]($columns * $cellWidth)
        $canvasHeight = [int]($rows * $cellHeight)
        $canvas = [System.Drawing.Bitmap]::new($canvasWidth, $canvasHeight)
        $graphics = [System.Drawing.Graphics]::FromImage($canvas)
        $graphics.Clear([System.Drawing.Color]::FromArgb(24, 28, 35))
        $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
        $font = [System.Drawing.Font]::new('Arial', 9, [System.Drawing.FontStyle]::Bold)
        $brush = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::White)
        $frameBrush = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(42, 48, 58))

        for ($i = 0; $i -lt 22; $i++) {
            $region = $metadata.ball_regions[$i]
            $radius = [Math]::Max(3.0, [double]$region.radius_pixels)
            $side = [int][Math]::Ceiling($radius * 3.0)
            $left = [int][Math]::Floor([double]$region.screen_x - ($side / 2.0))
            $top = [int][Math]::Floor([double]$region.screen_y - ($side / 2.0))
            $left = [int][Math]::Max(0, [Math]::Min($image.Width - $side, $left))
            $top = [int][Math]::Max(0, [Math]::Min($image.Height - $side, $top))
            $side = [int][Math]::Min($side, [Math]::Min($image.Width - $left, $image.Height - $top))
            if ($side -lt 3) { throw "Ball ROI $i is too small for contact sheet." }

            $column = [int]($i % $columns)
            $rowIndex = [int][Math]::Floor($i / [double]$columns)
            $x = [int]($column * $cellWidth)
            $y = [int]($rowIndex * $cellHeight)
            $frameLeft = [int]($x + 5)
            $frameTop = [int]($y + 5)
            $frameWidth = [int]($cellWidth - 10)
            $frameHeight = [int]($cellHeight - 10)
            $graphics.FillRectangle($frameBrush, $frameLeft, $frameTop, $frameWidth, $frameHeight)

            $sourceRect = [System.Drawing.Rectangle]::new([int]$left, [int]$top, [int]$side, [int]$side)
            $destLeft = [int]($x + 15)
            $destTop = [int]($y + 12)
            $destWidth = [int]($cellWidth - 30)
            $destHeight = 126
            $destRect = [System.Drawing.Rectangle]::new($destLeft, $destTop, $destWidth, $destHeight)
            $graphics.DrawImage($image, $destRect, $sourceRect, [System.Drawing.GraphicsUnit]::Pixel)
            $caption = 'Ball {0} | value {1}' -f [int]$region.index, [int]$region.value
            $captionX = [single]($x + 13)
            $captionY = [single]($y + 142)
            $graphics.DrawString($caption, $font, $brush, $captionX, $captionY)
        }

        $canvas.Save($OutputPath, [System.Drawing.Imaging.ImageFormat]::Png)
    } finally {
        if ($frameBrush) { $frameBrush.Dispose() }
        if ($brush) { $brush.Dispose() }
        if ($font) { $font.Dispose() }
        if ($graphics) { $graphics.Dispose() }
        if ($canvas) { $canvas.Dispose() }
        if ($image) { $image.Dispose() }
    }
}

$RunPath = Assert-OwnedPath $RunPath
$reportRoot = Assert-OwnedPath (Join-Path $RunPath 'report')
$bundleRoot = Join-Path $reportRoot 'evidence-bundle'
$zipPath = Join-Path $reportRoot 'evidence-bundle.zip'
if (!(Test-Path -LiteralPath $reportRoot -PathType Container)) { throw 'Completed report folder is missing.' }
if (Test-Path -LiteralPath $zipPath) { throw 'Evidence bundle ZIP already exists; refusing overwrite.' }
if (Test-Path -LiteralPath $bundleRoot) {
    $existingBundle = Get-Item -LiteralPath $bundleRoot -Force
    if (($existingBundle.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
        throw 'Existing evidence bundle path is a reparse point; refusing to move it.'
    }
    $preservedName = 'evidence-bundle.partial-preserved-{0}-{1}' -f [DateTime]::UtcNow.ToString('yyyyMMdd-HHmmss'), [Guid]::NewGuid().ToString('N').Substring(0,8)
    $preservedPath = Join-Path $reportRoot $preservedName
    Move-Item -LiteralPath $bundleRoot -Destination $preservedPath -ErrorAction Stop
    Write-Output ("INCOMPLETE_EVIDENCE_BUNDLE_PRESERVED={0}" -f $preservedPath)
}
New-Item -ItemType Directory -Path $bundleRoot | Out-Null
$bundleRoot = Assert-OwnedPath $bundleRoot

$copied = New-Object System.Collections.Generic.List[object]
$skippedOptional = New-Object System.Collections.Generic.List[object]
$zipTempPath = $null
function Add-EvidenceFile([string]$SourceRelative, [string]$BundleRelative) {
    $source = Assert-OwnedPath (Join-Path $RunPath $SourceRelative)
    $destination = Join-Path $bundleRoot $BundleRelative
    $parent = Split-Path -Parent $destination
    if (!(Test-Path -LiteralPath $parent -PathType Container)) { New-Item -ItemType Directory -Force -Path $parent | Out-Null }
    $null = Assert-OwnedPath $parent
    if (Test-Path -LiteralPath $destination) { throw "Duplicate evidence destination: $BundleRelative" }
    Copy-Item -LiteralPath $source -Destination $destination
    $null = Assert-OwnedPath $destination
    $item = Get-Item -LiteralPath $destination
    if ($item.Length -le 0 -or $item.Length -gt 209715200) { throw "Evidence file size outside safe limit: $BundleRelative" }
    $hash = (Get-FileHash -LiteralPath $destination -Algorithm SHA256).Hash.ToLowerInvariant()
    $copied.Add([pscustomobject]@{
        path = ($BundleRelative -replace '\\','/')
        bytes = [int64]$item.Length
        sha256 = $hash
    })
}

function Add-EvidenceTailFile([string]$SourceRelative, [string]$BundleRelative, [long]$TailBytes = 4194304) {
    $source = Assert-OwnedPath (Join-Path $RunPath $SourceRelative)
    $sourceItem = Get-Item -LiteralPath $source -Force
    if ($sourceItem.Length -le 0) { throw "Oversized evidence log is empty: $SourceRelative" }
    $destination = Join-Path $bundleRoot $BundleRelative
    $parent = Split-Path -Parent $destination
    if (!(Test-Path -LiteralPath $parent -PathType Container)) { New-Item -ItemType Directory -Force -Path $parent | Out-Null }
    $null = Assert-OwnedPath $parent
    if (Test-Path -LiteralPath $destination) { throw "Duplicate evidence destination: $BundleRelative" }

    $originalHash = (Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash.ToLowerInvariant()
    $stream = [IO.File]::OpenRead($source)
    try {
        $offset = [Math]::Max([int64]0, [int64]($sourceItem.Length - $TailBytes))
        $null = $stream.Seek($offset, [IO.SeekOrigin]::Begin)
        $length = [int]($sourceItem.Length - $offset)
        $buffer = New-Object byte[] $length
        $readTotal = 0
        while ($readTotal -lt $length) {
            $read = $stream.Read($buffer, $readTotal, $length - $readTotal)
            if ($read -le 0) { break }
            $readTotal += $read
        }
        if ($readTotal -ne $length) { throw "Could not read the complete tail of oversized log: $SourceRelative" }
    } finally {
        $stream.Dispose()
    }

    $header = @(
        'LUCID EVIDENCE LOG TAIL — ORIGINAL FILE PRESERVED LOCALLY'
        ('Original relative path: {0}' -f $SourceRelative)
        ('Original bytes: {0}' -f $sourceItem.Length)
        ('Original SHA-256: {0}' -f $originalHash)
        ('Bundled tail begins at byte offset: {0}' -f $offset)
        'Only this bounded tail is included in the upload bundle. The original local log was not modified.'
        '----- BEGIN UTF-8 TAIL -----'
        ''
    ) -join [Environment]::NewLine
    $tailText = [Text.Encoding]::UTF8.GetString($buffer)
    [IO.File]::WriteAllText($destination, $header + $tailText, (New-Object Text.UTF8Encoding($false)))
    $null = Assert-OwnedPath $destination
    $item = Get-Item -LiteralPath $destination -Force
    if ($item.Length -le 0 -or $item.Length -gt 209715200) {
        throw "Bounded evidence log tail is outside the safe size range: $BundleRelative"
    }
    $hash = (Get-FileHash -LiteralPath $destination -Algorithm SHA256).Hash.ToLowerInvariant()
    $copied.Add([pscustomobject]@{
        path = ($BundleRelative -replace '\\','/')
        bytes = [int64]$item.Length
        sha256 = $hash
        original_bytes = [int64]$sourceItem.Length
        original_sha256 = $originalHash
        truncated_to_tail = $true
    })
}

function Add-EvidenceLogFile([string]$SourceRelative, [string]$BundleRelative) {
    $source = Assert-OwnedPath (Join-Path $RunPath $SourceRelative)
    $sourceItem = Get-Item -LiteralPath $source -Force
    if (($sourceItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
        throw "Evidence log reparse point rejected: $SourceRelative"
    }
    if ($sourceItem.Length -eq 0) {
        $skippedOptional.Add([pscustomobject]@{
            path = ($BundleRelative -replace '\\','/')
            bytes = [int64]0
            sha256 = (Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash.ToLowerInvariant()
            skipped = $true
            reason = 'empty_optional_log'
        })
        Write-Output ("EMPTY_OPTIONAL_LOG_SKIPPED={0}" -f $SourceRelative)
        return
    }
    if ($sourceItem.Length -gt 8388608) {
        Add-EvidenceTailFile -SourceRelative $SourceRelative -BundleRelative $BundleRelative -TailBytes 4194304
    } else {
        Add-EvidenceFile -SourceRelative $SourceRelative -BundleRelative $BundleRelative
    }
}

try {
foreach ($required in @('manifest.json','ab-stage-manifest.json','task-manifest.json','task-instructions.md')) {
    if (Test-Path -LiteralPath (Join-Path $RunPath $required) -PathType Leaf) {
        Add-EvidenceFile -SourceRelative $required -BundleRelative $required
    } elseif ($required -in @('manifest.json','ab-stage-manifest.json')) {
        throw "Required run contract file is missing: $required"
    }
}
foreach ($group in @('A','B')) {
    Add-EvidenceFile -SourceRelative "$group/captures/lucid_visual_capture.png" -BundleRelative "$group/captures/lucid_visual_capture.png"
    Add-EvidenceFile -SourceRelative "$group/captures/capture-metadata.json" -BundleRelative "$group/captures/capture-metadata.json"
    Add-EvidenceFile -SourceRelative "$group/source-stage-manifest.json" -BundleRelative "$group/source-stage-manifest.json"
    Add-EvidenceFile -SourceRelative "$group/harness-determinism-patch.json" -BundleRelative "$group/harness-determinism-patch.json"

    $logRoot = Join-Path $RunPath "$group\logs"
    if (Test-Path -LiteralPath $logRoot -PathType Container) {
        $null = Assert-OwnedPath $logRoot
        foreach ($log in @(Get-ChildItem -LiteralPath $logRoot -File -Force)) {
            $null = Assert-OwnedPath $log.FullName
            Add-EvidenceLogFile -SourceRelative "$group/logs/$($log.Name)" -BundleRelative "$group/logs/$($log.Name)"
        }
    }

    $imagePath = Join-Path $RunPath "$group\captures\lucid_visual_capture.png"
    $metadataPath = Join-Path $RunPath "$group\captures\capture-metadata.json"
    $sheetPath = Join-Path $bundleRoot "$group-ball-contact-sheet.png"
    New-BallContactSheet -ImagePath $imagePath -MetadataPath $metadataPath -OutputPath $sheetPath -Label $group
    $sheetItem = Get-Item -LiteralPath $sheetPath
    $sheetHash = (Get-FileHash -LiteralPath $sheetPath -Algorithm SHA256).Hash.ToLowerInvariant()
    $copied.Add([pscustomobject]@{
        path = "$group-ball-contact-sheet.png"
        bytes = [int64]$sheetItem.Length
        sha256 = $sheetHash
    })
}
foreach ($rootLog in @('agent-staging.log','agent-capture.log','agent-capture.stdout.log','agent-capture.stderr.log','agent-local.log')) {
    $rootLogPath = Join-Path $RunPath $rootLog
    if (Test-Path -LiteralPath $rootLogPath -PathType Leaf) {
        $rootLogItem = Get-Item -LiteralPath $rootLogPath -Force
        if (($rootLogItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
            throw "Evidence log reparse point rejected: $rootLog"
        }
        Add-EvidenceLogFile -SourceRelative $rootLog -BundleRelative "logs/$rootLog"
    }
}
foreach ($reportFile in @('REPORT.md','report.json','pixel-audit.json')) {
    Add-EvidenceFile -SourceRelative "report/$reportFile" -BundleRelative "report/$reportFile"
}

$reportData = Get-Content -LiteralPath (Join-Path $RunPath 'report\report.json') -Raw -Encoding UTF8 | ConvertFrom-Json
if ([string]$reportData.status -ne 'READY_FOR_VISUAL_REVIEW') {
    throw "Report is not ready for visual review; refusing to label evidence bundle ready. Status=$($reportData.status)"
}
$bundleManifest = [ordered]@{
    schema = 'lucid-snooker-evidence-bundle-v1'
    task_id = (Split-Path -Leaf $RunPath)
    created_utc = [DateTime]::UtcNow.ToString('o')
    repository = 'sangengluo-ux/lucid-snooker-source'
    report_status = [string]$reportData.status
    original_capture_dimensions = '1920x1080'
    contents = $copied.ToArray()
    skipped_optional_files = $skippedOptional.ToArray()
}
$bundleManifest | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $bundleRoot 'evidence-manifest.json') -Encoding UTF8

$zipTempPath = Join-Path $reportRoot ('evidence-bundle.zip.staging-' + [Guid]::NewGuid().ToString('N'))
[System.IO.Compression.ZipFile]::CreateFromDirectory($bundleRoot, $zipTempPath, [System.IO.Compression.CompressionLevel]::Optimal, $false)
$null = Assert-OwnedPath $zipTempPath
if (Test-Path -LiteralPath $zipPath) { throw 'Evidence bundle ZIP appeared during packaging; refusing overwrite.' }
Move-Item -LiteralPath $zipTempPath -Destination $zipPath -ErrorAction Stop
$zipTempPath = $null
$null = Assert-OwnedPath $zipPath
$zipItem = Get-Item -LiteralPath $zipPath
$zipHash = (Get-FileHash -LiteralPath $zipPath -Algorithm SHA256).Hash.ToLowerInvariant()
Write-Output "EVIDENCE_BUNDLE_CREATED=$zipPath"
Write-Output "EVIDENCE_BUNDLE_BYTES=$($zipItem.Length)"
Write-Output "EVIDENCE_BUNDLE_SHA256=$zipHash"
Write-Output "EVIDENCE_BUNDLE_FILES=$($copied.Count + 1)"
} catch {
    $failureSuffix = '{0}-{1}' -f [DateTime]::UtcNow.ToString('yyyyMMdd-HHmmss'), [Guid]::NewGuid().ToString('N').Substring(0,8)
    if (Test-Path -LiteralPath $bundleRoot -PathType Container) {
        $failedBundle = Join-Path $reportRoot ('evidence-bundle.failed-preserved-' + $failureSuffix)
        try {
            Move-Item -LiteralPath $bundleRoot -Destination $failedBundle -ErrorAction Stop
            Write-Output ("FAILED_EVIDENCE_STAGING_PRESERVED={0}" -f $failedBundle)
        } catch {
            Write-Output ("FAILED_EVIDENCE_STAGING_COULD_NOT_BE_MOVED={0}" -f $_.Exception.Message)
        }
    }
    if (-not [string]::IsNullOrWhiteSpace([string]$zipTempPath) -and (Test-Path -LiteralPath $zipTempPath -PathType Leaf)) {
        $failedZip = Join-Path $reportRoot ('evidence-bundle.zip.failed-preserved-' + $failureSuffix)
        try {
            Move-Item -LiteralPath $zipTempPath -Destination $failedZip -ErrorAction Stop
            Write-Output ("FAILED_EVIDENCE_ZIP_PRESERVED={0}" -f $failedZip)
        } catch {
            Write-Output ("FAILED_EVIDENCE_ZIP_COULD_NOT_BE_MOVED={0}" -f $_.Exception.Message)
        }
    }
    throw
}

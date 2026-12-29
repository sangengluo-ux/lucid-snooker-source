[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$RunDirectory,

    [Parameter(Mandatory = $true)]
    [ValidateRange(1, 99)]
    [int]$Stage,

    [switch]$ConfirmNonGamingSession,

    [string]$GodotExecutable = 'D:\Godot\4.7.2\Godot_v4.7.2-stable_win64.exe'
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Lucid-RunControl.ps1')
$OwnedRoot = [IO.Path]::GetFullPath('D:\Godot\test\LucidSnookerTestAgent\runs')
$RunPath = [IO.Path]::GetFullPath($RunDirectory)
$OwnedPrefix = $OwnedRoot.TrimEnd('\') + '\'
$AllowedGodot = @(
    [IO.Path]::GetFullPath('D:\Godot\4.7.2\Godot_v4.7.2-stable_win64.exe')
)
$GodotPath = [IO.Path]::GetFullPath($GodotExecutable)

if (-not $ConfirmNonGamingSession) { throw 'First runtime acceptance requires -ConfirmNonGamingSession.' }
if ($AllowedGodot -notcontains $GodotPath) { throw 'Godot executable is not the fixed reviewed 4.7.2 GUI executable.' }
if (-not (Test-Path -LiteralPath $GodotPath -PathType Leaf)) { throw 'The fixed Godot executable was not found.' }
if (-not (Test-Path -LiteralPath $OwnedRoot -PathType Container)) { throw 'Agent-owned runs root does not exist.' }
$ownedItem = Get-Item -LiteralPath $OwnedRoot -Force
if (($ownedItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw 'Agent-owned runs root reparse point rejected.' }
if (-not $RunPath.StartsWith($OwnedPrefix, [StringComparison]::OrdinalIgnoreCase)) { throw 'RunDirectory must be beneath the fixed agent-owned runs root.' }
if (-not (Test-Path -LiteralPath $RunPath -PathType Container)) { throw 'RunDirectory must already exist.' }
if ((Split-Path -Leaf $RunPath) -notmatch '^[a-z0-9][a-z0-9._-]{2,79}$') { throw 'Run folder name must be a lowercase task ID.' }
$driveName = [IO.Path]::GetPathRoot($RunPath).TrimEnd('\').TrimEnd(':')
$drive = Get-PSDrive -Name $driveName -ErrorAction Stop
if ($drive.Free -lt 30GB) { throw 'Disk free space is below the required 30 GB reserve; capture is deferred.' }

$cursor = $RunPath
while ($cursor.StartsWith($OwnedPrefix, [StringComparison]::OrdinalIgnoreCase)) {
    $item = Get-Item -LiteralPath $cursor -Force
    if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw "Reparse point rejected: $cursor" }
    $parent = Split-Path -Parent $cursor
    if ([string]::IsNullOrWhiteSpace($parent) -or $parent -eq $cursor) { break }
    $cursor = $parent
}

$runStagePath = Join-Path $RunPath 'ab-stage-manifest.json'
if (-not (Test-Path -LiteralPath $runStagePath -PathType Leaf)) { throw 'A/B source staging manifest is missing.' }
$runStage = Get-Content -LiteralPath $runStagePath -Raw -Encoding UTF8 | ConvertFrom-Json
$allowlistPath = Join-Path $PSScriptRoot 'VISUAL_SOURCE_ALLOWLIST.json'
if (-not (Test-Path -LiteralPath $allowlistPath -PathType Leaf)) { throw 'Pinned visual allowlist is missing.' }
$allowlistBytes = [IO.File]::ReadAllBytes($allowlistPath)
$allowlistHeader = [Text.Encoding]::ASCII.GetBytes(('blob ' + $allowlistBytes.Length + [char]0))
$allowlistObject = New-Object byte[] ($allowlistHeader.Length + $allowlistBytes.Length)
[Buffer]::BlockCopy($allowlistHeader, 0, $allowlistObject, 0, $allowlistHeader.Length)
[Buffer]::BlockCopy($allowlistBytes, 0, $allowlistObject, $allowlistHeader.Length, $allowlistBytes.Length)
$allowlistSha1 = [Security.Cryptography.SHA1]::Create()
try { $allowlistBlob = ([BitConverter]::ToString($allowlistSha1.ComputeHash($allowlistObject))).Replace('-', '').ToLowerInvariant() }
finally { $allowlistSha1.Dispose() }
if ($allowlistBlob -ne '75b5ffc6f2c3b924b9f1a532b496c9b05a2909bf') { throw 'Pinned visual allowlist Git blob SHA mismatch.' }
$allowlist = [Text.Encoding]::UTF8.GetString($allowlistBytes) | ConvertFrom-Json
if ($allowlist.schema -ne 'lucid-visual-source-allowlist-v1' -or $allowlist.files.Count -ne 56) { throw 'Pinned visual allowlist schema or file count is invalid.' }
$allowedPaths = @{}
foreach ($allowEntry in $allowlist.files) { $allowedPaths[[string]$allowEntry.path] = $true }
if ($runStage.schema -ne 'lucid-visual-ab-run-v1' -or
    $runStage.commit_a -notmatch '^[0-9a-f]{40}$' -or
    $runStage.commit_b -notmatch '^[0-9a-f]{40}$') {
    throw 'A/B source staging manifest is invalid.'
}

$taskId = Split-Path -Leaf $RunPath
$manifestPath = Join-Path $RunPath 'manifest.json'
if (Test-Path -LiteralPath $manifestPath) {
    throw 'Run manifest already exists; this capture runner does not overwrite existing run metadata.'
}
$runManifest = [ordered]@{
    schema_version = 1
    task_id = $taskId
    stage = $Stage
    source_repository = 'sangengluo-ux/lucid-snooker-source'
    source_branch = 'visual/broadcast-ultra'
    a_commit = $runStage.commit_a
    b_commit = $runStage.commit_b
    created_utc = [DateTime]::UtcNow.ToString('o')
}
$runManifest | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $manifestPath -Encoding UTF8

if (-not ('LucidSnooker.Automation.WindowProbe' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
namespace LucidSnooker.Automation {
    public static class WindowProbe {
        [StructLayout(LayoutKind.Sequential)]
        public struct RECT { public int Left; public int Top; public int Right; public int Bottom; }
        [DllImport("user32.dll")] private static extern IntPtr GetForegroundWindow();
        [DllImport("user32.dll")] private static extern bool GetWindowRect(IntPtr hWnd, out RECT rect);
        [DllImport("user32.dll")] private static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint processId);
        [DllImport("user32.dll")] private static extern int GetSystemMetrics(int index);
        public static object Foreground() {
            IntPtr h = GetForegroundWindow();
            RECT r;
            uint pid = 0;
            if (h == IntPtr.Zero || !GetWindowRect(h, out r)) return null;
            GetWindowThreadProcessId(h, out pid);
            return new { ProcessId = (int)pid, Left = r.Left, Top = r.Top, Right = r.Right, Bottom = r.Bottom,
                ScreenWidth = GetSystemMetrics(0), ScreenHeight = GetSystemMetrics(1) };
        }
    }
}
'@
}

function Get-GitBlobSha1([string]$Path) {
    $bytes = [IO.File]::ReadAllBytes($Path)
    $header = [Text.Encoding]::ASCII.GetBytes(('blob ' + $bytes.Length + [char]0))
    $gitObject = New-Object byte[] ($header.Length + $bytes.Length)
    [Buffer]::BlockCopy($header, 0, $gitObject, 0, $header.Length)
    [Buffer]::BlockCopy($bytes, 0, $gitObject, $header.Length, $bytes.Length)
    $sha1 = [Security.Cryptography.SHA1]::Create()
    try { return ([BitConverter]::ToString($sha1.ComputeHash($gitObject))).Replace('-', '').ToLowerInvariant() }
    finally { $sha1.Dispose() }
}

function Test-GameActivity([int]$IgnoreProcessId = 0) {
    $overridePath = Join-Path $env:LOCALAPPDATA 'LucidSnookerTestAgent\v0.3\allow-game-override.request'
    if (Test-Path -LiteralPath $overridePath) {
        $overrideItem = Get-Item -LiteralPath $overridePath -Force
        if ($overrideItem.PSIsContainer -or (($overrideItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0)) {
            throw 'Game-detection override marker is not a regular file.'
        }
        return $false
    }
    $knownLauncherNames = @('steam', 'steamwebhelper', 'epicgameslauncher', 'epicwebhelper', 'battle.net', 'battle.net helper', 'ubisoftconnect', 'eadesktop', 'riotclientservices', 'riotclientux', 'rockstarlauncher', 'rockstarservice', 'goggalaxy', 'itch', 'playnite')
    $knownGameNames = @(
        'cs2', 'csgo', 'valorant', 'valorant-win64-shipping', 'r5apex', 'apex',
        'fortniteclient-win64-shipping', 'overwatch', 'overwatch2', 'tslgame',
        'pubg', 'gta5', 'gta5_enhanced', 'cyberpunk2077', 'eldenring',
        'bg3', 'starfield', 'destiny2', 'dota2', 'leagueclient',
        'genshinimpact', 'yuanshen', 'honkaistarrail', 'zenlesszonezero',
        'minecraft.windows', 'minecraftlauncher', 'robloxplayerbeta',
        'rocketleague', 'warframe', 'warthunder', 'escapefromtarkov',
        'monsterhunterwilds', 'blackmythwukong', 'deltaforceclient',
        'efootball', 'fc24', 'fc25', 'forzahorizon5', 'f1_24',
        'palworld', 'valheim', 'rust', 'dayz', 'arma3', 'armareforger',
        'readyornot', 'rainbowsix', 'r6', 'battlefield', 'cod',
        'modernwarfare', 'fallguys_client', 'helldivers2', 'hogwartslegacy'
    )
    $safeFullscreenNames = @(
        'chrome', 'msedge', 'firefox', 'brave', 'opera', 'vivaldi',
        'vlc', 'potplayer', 'mpv', 'wmplayer', 'moviesandtv', 'photos',
        'explorer', 'powerpnt', 'obs64', 'notepad', 'code', 'devenv',
        'discord', 'wechat', 'telegram', 'whatsapp', 'qq', 'dingtalk', 'feishu', 'lark', 'slack', 'teams', 'zoom', 'doubao', 'muse', 'bilibili', 'netflix', 'youku', 'iqiyi', 'tencentvideo', 'qqmusic', 'cloudmusic', 'word', 'excel', 'powerpnt', 'outlook', 'onenote', 'wps', 'wpswriter', 'wpsspreadsheet', 'wpspresentation'
    )
    $gameMarkers = @(
        '\steamapps\common\',
        '\epic games\',
        '\xboxgames\',
        '\gog games\',
        '\ubisoft game launcher\games\',
        '\ea games\'
    )

    foreach ($process in [Diagnostics.Process]::GetProcesses()) {
        try {
            if ($process.HasExited) { continue }
            $name = $process.ProcessName.ToLowerInvariant()
            if ($knownLauncherNames -contains $name) { continue }
            if ($knownGameNames -contains $name) { return $true }
            if ($process.MainWindowHandle -eq [IntPtr]::Zero) { continue }
            $exePath = $process.MainModule.FileName
            if ([string]::IsNullOrWhiteSpace($exePath)) { continue }
            $normalized = $exePath.ToLowerInvariant()
            foreach ($marker in $gameMarkers) {
                if ($normalized.Contains($marker)) { return $true }
            }
        } catch {
            # Access-denied or short-lived processes are ignored here; fullscreen foreground check follows.
        } finally {
            $process.Dispose()
        }
    }

    $foreground = [LucidSnooker.Automation.WindowProbe]::Foreground()
    if ($null -ne $foreground -and $foreground.ProcessId -gt 0 -and $foreground.ProcessId -ne $IgnoreProcessId) {
        $width = $foreground.Right - $foreground.Left
        $height = $foreground.Bottom - $foreground.Top
        $fullscreen = ($foreground.Left -le 2 -and $foreground.Top -le 2 -and
            $width -ge ($foreground.ScreenWidth - 4) -and
            $height -ge ($foreground.ScreenHeight - 4))
        if ($fullscreen) {
            try {
                $foregroundProcess = Get-Process -Id $foreground.ProcessId -ErrorAction Stop
                $foregroundName = $foregroundProcess.ProcessName.ToLowerInvariant()
                if ($safeFullscreenNames -notcontains $foregroundName) { return $true }
            } catch {
                return $true
            }
        }
    }
    return $false
}

function Stop-OwnedGodotProcess([int]$ProcessId, [long]$StartTicks) {
    try {
        $current = Get-Process -Id $ProcessId -ErrorAction SilentlyContinue
        if ($null -eq $current) { return $true }
        $current.Refresh()
        if ($current.HasExited) { return $true }
        if ($current.StartTime.ToUniversalTime().Ticks -ne $StartTicks) { return $false }
        $currentPath = $current.MainModule.FileName
        if ([IO.Path]::GetFullPath($currentPath) -ine $GodotPath) { return $false }
        Stop-Process -Id $ProcessId -Force -ErrorAction Stop
        $current.WaitForExit(5000)
        return $current.HasExited
    } catch {
        return $false
    }
}

function New-ControlledExitResult([string]$ControlRequest, [int]$ProcessId = 0) {
    $status = if ($ControlRequest -eq 'STOP') { 'STOPPED_BY_USER' } else { 'PAUSED_BY_USER' }
    $exitCode = if ($ControlRequest -eq 'STOP') { 12 } else { 11 }
    $record = [ordered]@{
        schema = 'lucid-runner-control-v1'
        status = $status
        phase_utc = [DateTime]::UtcNow.ToString('o')
        process_id = $ProcessId
        controlled_process_closed = ($ProcessId -gt 0)
    }
    $record | ConvertTo-Json -Depth 3 | Set-Content -LiteralPath (Join-Path $RunPath 'runner-control-status.json') -Encoding UTF8
    return [pscustomobject]@{
        deferred = $false
        paused = ($ControlRequest -eq 'PAUSE')
        stopped = ($ControlRequest -eq 'STOP')
        exit_code = $exitCode
        process_id = $ProcessId
    }
}

function Invoke-GodotPhase([string]$StageRoot, [string]$LogPath, [bool]$Headless, [string]$CaptureOutputDirectory) {
    $initialControl = Get-LucidRunControlRequest
    if ($initialControl -ne 'NONE') { return (New-ControlledExitResult -ControlRequest $initialControl) }
    if (Test-GameActivity) {
        Write-Output 'DEFERRED_GAME_RUNNING'
        return [pscustomobject]@{ deferred = $true; exit_code = 10; process_id = 0 }
    }
    $argumentLine = '--path "' + $StageRoot + '" --log-file "' + $LogPath + '"'
    if ($Headless) { $argumentLine = '--headless --editor ' + $argumentLine + ' --quit' }
    else { $argumentLine = '--windowed --resolution 1920x1080 ' + $argumentLine + ' -- --capture-output="' + $CaptureOutputDirectory + '"' }
    $windowStyle = if ($Headless) { 'Hidden' } else { 'Normal' }
    $process = Start-Process -FilePath $GodotPath -ArgumentList $argumentLine -PassThru -WindowStyle $windowStyle
    $processId = $process.Id
    $startTicks = $process.StartTime.ToUniversalTime().Ticks
    $deadline = [DateTime]::UtcNow.AddMinutes($(if ($Headless) { 3 } else { 2 }))

    while (-not $process.HasExited) {
        Start-Sleep -Seconds 1
        $process.Refresh()
        $controlRequest = Get-LucidRunControlRequest
        if ($controlRequest -ne 'NONE') {
            if (-not (Stop-OwnedGodotProcess -ProcessId $processId -StartTicks $startTicks)) {
                throw 'User control request arrived, but the exact agent-launched Godot process could not be confirmed closed.'
            }
            return (New-ControlledExitResult -ControlRequest $controlRequest -ProcessId $processId)
        }
        if (Test-GameActivity -IgnoreProcessId $processId) {
            if (-not (Stop-OwnedGodotProcess -ProcessId $processId -StartTicks $startTicks)) {
                throw 'Safety stop failed; the agent-launched Godot process could not be confirmed closed.'
            }
            return [pscustomobject]@{ deferred = $true; exit_code = 10; process_id = $processId }
        }
        if ([DateTime]::UtcNow -gt $deadline) {
            if (-not (Stop-OwnedGodotProcess -ProcessId $processId -StartTicks $startTicks)) {
                throw 'Godot phase timed out and the exact agent-launched process could not be confirmed closed.'
            }
            throw 'Godot phase exceeded its fixed timeout.'
        }
    }
    $process.Refresh()
    return [pscustomobject]@{ deferred = $false; exit_code = $process.ExitCode; process_id = $processId }
}

foreach ($group in @('A', 'B')) {
    $stageRoot = Join-Path $RunPath $group
    if (-not (Test-Path -LiteralPath $stageRoot -PathType Container)) { throw "Stage folder missing for $group." }
    $stageRootItem = Get-Item -LiteralPath $stageRoot -Force
    if (($stageRootItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw "Stage folder reparse point rejected for $group." }
    $stageManifestPath = Join-Path $stageRoot 'source-stage-manifest.json'
    $patchRecordPath = Join-Path $stageRoot 'harness-determinism-patch.json'
    if (-not (Test-Path -LiteralPath $stageManifestPath -PathType Leaf) -or
        -not (Test-Path -LiteralPath $patchRecordPath -PathType Leaf)) {
        throw "Stage manifest or deterministic patch record missing for $group."
    }
    foreach ($metadataFile in @($stageManifestPath, $patchRecordPath)) {
        $metadataItem = Get-Item -LiteralPath $metadataFile -Force
        if (($metadataItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw "Stage metadata reparse point rejected: $metadataFile" }
    }
    $projectPath = Join-Path $stageRoot 'project.godot'
    $harnessScriptPath = Join-Path $stageRoot 'visual_harness.gd'
    if (-not (Test-Path -LiteralPath $projectPath -PathType Leaf) -or
        -not (Test-Path -LiteralPath $harnessScriptPath -PathType Leaf)) {
        throw "Isolated harness project or script is missing for $group."
    }
    foreach ($templatePath in @($projectPath, $harnessScriptPath)) {
        $templateItem = Get-Item -LiteralPath $templatePath -Force
        if (($templateItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw "Harness template reparse point rejected: $templatePath" }
    }
    $projectText = Get-Content -LiteralPath $projectPath -Raw -Encoding UTF8
    if ($projectText -match '(?im)^\[autoload\]|EOS|Online|UpdateService|practice\.tscn' -or
        $projectText -notmatch 'run/main_scene="res://visual_harness.tscn"') {
        throw "Isolated project startup configuration failed validation for $group."
    }
    $stageManifest = Get-Content -LiteralPath $stageManifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $patchRecord = Get-Content -LiteralPath $patchRecordPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $expectedCommit = if ($group -eq 'A') { $runStage.commit_a } else { $runStage.commit_b }
    if ($stageManifest.commit -ne $expectedCommit -or
        $stageManifest.verified_file_count -ne 56 -or
        $stageManifest.files.Count -ne 56 -or
        $patchRecord.schema -ne 'lucid-harness-determinism-patch-v2' -or
        $patchRecord.production_source_modified -ne $false -or
        $patchRecord.patches.Count -ne 2) {
        throw "Stage validation failed for $group."
    }
    $patchByPath = @{}
    foreach ($patch in $patchRecord.patches) { $patchByPath[[string]$patch.file] = $patch }
    if (-not $patchByPath.ContainsKey('audience_live.gdshader') -or -not $patchByPath.ContainsKey('arena.gd')) {
        throw "Deterministic patch record does not contain the exact two reviewed patches for $group."
    }
    $stagePrefix = [IO.Path]::GetFullPath($stageRoot).TrimEnd('\') + '\'
    $seenPaths = @{}
    foreach ($entry in $stageManifest.files) {
        $relative = [string]$entry.path
        if (-not $allowedPaths.ContainsKey($relative) -or $seenPaths.ContainsKey($relative)) {
            throw "Staged file is not allowlisted or is duplicated: $relative"
        }
        $seenPaths[$relative] = $true
        $filePath = Join-Path $stageRoot ($relative.Replace('/', [IO.Path]::DirectorySeparatorChar))
        $fileFullPath = [IO.Path]::GetFullPath($filePath)
        if (-not $fileFullPath.StartsWith($stagePrefix, [StringComparison]::OrdinalIgnoreCase) -or
            -not (Test-Path -LiteralPath $fileFullPath -PathType Leaf)) {
            throw "Staged source file is missing or escaped the stage root: $relative"
        }
        $fileItem = Get-Item -LiteralPath $fileFullPath -Force
        if (($fileItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw "Staged source reparse point rejected: $relative" }
        if ($patchByPath.ContainsKey($relative)) {
            $patch = $patchByPath[$relative]
            if ([string]$entry.git_blob_sha -ne [string]$patch.original_git_blob_sha) {
                throw "Deterministic patch does not match the original Git blob for $relative"
            }
            $actualPatchedSha = (Get-FileHash -LiteralPath $fileFullPath -Algorithm SHA256).Hash.ToLowerInvariant()
            if ($actualPatchedSha -ne [string]$patch.patched_sha256) {
                throw "Deterministic patched file SHA256 mismatch: $relative"
            }
        } elseif ((Get-GitBlobSha1 -Path $fileFullPath) -ne [string]$entry.git_blob_sha) {
            throw "Staged source Git blob SHA mismatch: $relative"
        }
    }
    if ($seenPaths.Count -ne 56) { throw "Staged source allowlist is incomplete for $group." }
    $actualPatchHash = (Get-FileHash -LiteralPath $patchRecordPath -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($actualPatchHash -ne [string]$stageManifest.deterministic_patch_record_sha256) {
        throw "Deterministic patch record hash mismatch for $group."
    }

    $captureRoot = Join-Path $stageRoot 'captures'
    $logRoot = Join-Path $stageRoot 'logs'
    foreach ($folder in @($captureRoot, $logRoot)) {
        if (-not (Test-Path -LiteralPath $folder -PathType Container)) { New-Item -ItemType Directory -Path $folder | Out-Null }
        $folderItem = Get-Item -LiteralPath $folder -Force
        if (($folderItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw "Capture/log folder reparse point rejected: $folder" }
    }

    $expectedPng = Join-Path $captureRoot 'lucid_visual_capture.png'
    $expectedMetadata = Join-Path $captureRoot 'capture-metadata.json'
    if ((Test-Path -LiteralPath $expectedPng) -or (Test-Path -LiteralPath $expectedMetadata)) {
        throw "Capture artifacts already exist for $group; refusing to reuse stale evidence."
    }

    $importLog = Join-Path $logRoot 'import.log'
    $importResult = Invoke-GodotPhase -StageRoot $stageRoot -LogPath $importLog -Headless $true -CaptureOutputDirectory $captureRoot
    if ($importResult.stopped) { Write-Output 'STOPPED_BY_USER'; exit 12 }
    if ($importResult.paused) { Write-Output 'PAUSED_BY_USER'; exit 11 }
    if ($importResult.deferred) { Write-Output 'DEFERRED_GAME_RUNNING'; exit 10 }
    if ($importResult.exit_code -ne 0) { throw "Godot headless import/parse failed for $group with exit code $($importResult.exit_code)." }

    $captureLog = Join-Path $logRoot 'godot.log'
    $captureResult = Invoke-GodotPhase -StageRoot $stageRoot -LogPath $captureLog -Headless $false -CaptureOutputDirectory $captureRoot
    if ($captureResult.stopped) { Write-Output 'STOPPED_BY_USER'; exit 12 }
    if ($captureResult.paused) { Write-Output 'PAUSED_BY_USER'; exit 11 }
    if ($captureResult.deferred) { Write-Output 'DEFERRED_GAME_RUNNING'; exit 10 }
    if ($captureResult.exit_code -ne 0) { throw "Godot capture failed for $group with exit code $($captureResult.exit_code)." }
    if (-not (Test-Path -LiteralPath $captureLog -PathType Leaf)) { throw "Godot capture log missing for $group." }

    $logText = Get-Content -LiteralPath $captureLog -Raw -Encoding UTF8
    if ($logText -match '(?im)SCRIPT ERROR|Parse Error|ERROR:.*(Failed to load|TableUltra|Shader)') {
        throw "Godot log contains a script, parse, asset, or shader error for $group."
    }
    $destinationPng = Join-Path $captureRoot 'lucid_visual_capture.png'
    $destinationMetadata = Join-Path $captureRoot 'capture-metadata.json'
    if (-not (Test-Path -LiteralPath $destinationPng -PathType Leaf) -or
        -not (Test-Path -LiteralPath $destinationMetadata -PathType Leaf)) {
        throw "Godot did not create both direct-to-run capture artifacts for $group."
    }
    $captureMetadata = Get-Content -LiteralPath $destinationMetadata -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($captureMetadata.capture_output_mode -ne 'direct_agent_run_folder' -or
        [IO.Path]::GetFullPath([string]$captureMetadata.capture_output_dir) -ine [IO.Path]::GetFullPath($captureRoot)) {
        throw "Godot capture output escaped the agent-owned run folder for $group."
    }

    Add-Type -AssemblyName System.Drawing
    $image = [System.Drawing.Image]::FromFile($destinationPng)
    try {
        if ($image.Width -ne 1920 -or $image.Height -ne 1080) { throw "Unexpected capture dimensions for $group." }
    } finally {
        $image.Dispose()
    }
    $meta = Get-Content -LiteralPath $destinationMetadata -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($meta.performance_samples.Count -ne 120 -or $meta.ball_regions.Count -ne 22) {
        throw "Capture metadata is incomplete for $group."
    }
    Write-Output "GODOT_CAPTURE_COMPLETE group=$group commit=$expectedCommit"
}

$finalControl = Get-LucidRunControlRequest
if ($finalControl -ne 'NONE') {
    $controlledResult = New-ControlledExitResult -ControlRequest $finalControl
    if ($controlledResult.stopped) { Write-Output 'STOPPED_BY_USER'; exit 12 }
    Write-Output 'PAUSED_BY_USER'
    exit 11
}

& (Join-Path $PSScriptRoot 'New-LucidVisualPixelAudit.ps1') -RunDirectory $RunPath
if (-not $?) { throw 'Pixel audit did not complete successfully.' }
& (Join-Path $PSScriptRoot 'New-LucidVisualReport.ps1') -RunDirectory $RunPath
if (-not $?) { throw 'Evidence report did not complete successfully.' }
Write-Output 'LUCID_VISUAL_AB_RUN_COMPLETE'
Write-Output ("REPORT=" + (Join-Path $RunPath 'report\REPORT.md'))

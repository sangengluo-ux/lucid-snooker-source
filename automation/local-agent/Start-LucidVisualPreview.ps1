#Requires -Version 5.1
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
Add-Type -AssemblyName System.Windows.Forms

$GodotPath = 'D:\Godot\4.7.2\Godot_v4.7.2-stable_win64.exe'
$TestRoot = 'D:\Godot\test'
$OwnedRoot = Join-Path $TestRoot 'LucidSnookerTestAgent'
$RunsRoot = Join-Path $OwnedRoot 'runs'
$StageScript = Join-Path $PSScriptRoot 'Stage-LucidVisualAB.ps1'

# Approved preview baseline. B is staged only to reuse the immutable A/B stager;
# this preview launcher opens A and never launches the diagnostic B build.
$ApprovedCommitA = '8b0666291d563073992bad4fa454220266b0c8af'
$DiagnosticCommitB = '40875e084f3d07d4ed460244544e011514aafb62'

$BlockedProcessNames = @(
    'cs2','csgo','valorant-win64-shipping','r5apex','apex_legends',
    'fortniteclient-win64-shipping','overwatch','overwatch2','pubg','tslgame',
    'eldenring','gta5','cyberpunk2077','witcher3','dota2','rocketleague',
    'destiny2','helldivers2','starfield','baldursgate3','rainbowsix',
    'rainbowsix_vulkan','escape_from_tarkov','thefinals','palworld'
)

function Assert-NoKnownGameRunning([string]$Phase) {
    $runningGames = @(Get-Process -ErrorAction SilentlyContinue | Where-Object {
        $BlockedProcessNames -contains $_.ProcessName.ToLowerInvariant()
    })
    if ($runningGames.Count -gt 0) {
        $names = ($runningGames | Select-Object -ExpandProperty ProcessName -Unique) -join ', '
        throw "A known game process is running ($names) during $Phase. Preview cancelled; no game process was closed."
    }
}

function Show-PreviewMessage([string]$Message, [string]$Title, [System.Windows.Forms.MessageBoxIcon]$Icon = [System.Windows.Forms.MessageBoxIcon]::Information) {
    [System.Windows.Forms.MessageBox]::Show($Message, $Title, [System.Windows.Forms.MessageBoxButtons]::OK, $Icon) | Out-Null
}

function Assert-NoReparsePointInPath([string]$Path) {
    $cursor = [IO.Path]::GetFullPath($Path)
    while (-not [string]::IsNullOrWhiteSpace($cursor)) {
        if (Test-Path -LiteralPath $cursor) {
            $item = Get-Item -LiteralPath $cursor -Force
            if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
                throw "Reparse point directory rejected: $cursor"
            }
        }
        $parent = Split-Path -Parent $cursor
        if ([string]::IsNullOrWhiteSpace($parent) -or $parent -eq $cursor) { break }
        $cursor = $parent
    }
}

try {
    if (-not (Test-Path -LiteralPath $GodotPath -PathType Leaf)) {
        throw "Godot 4.7.2 was not found at the pinned path: $GodotPath"
    }
    if (-not (Test-Path -LiteralPath $TestRoot -PathType Container)) {
        throw "Test root does not exist: $TestRoot"
    }
    if (-not (Test-Path -LiteralPath $StageScript -PathType Leaf)) {
        throw "The immutable A/B source stager is missing: $StageScript"
    }


    Assert-NoKnownGameRunning -Phase 'before preview confirmation'

    $confirmationLines = @(
        'This opens the approved Lucid Snooker visual baseline in a separate Godot 4.7.2 window.',
        'Please confirm that no other game is running.',
        'The preview uses the isolated visual harness, not the production practice scene, EOS, or updater.',
        'It will not send keyboard or mouse input.',
        '',
        "A (approved baseline): $ApprovedCommitA",
        "B (diagnostic only; staged but never launched): $DiagnosticCommitB",
        '',
        'Continue?'
    )
    $answer = [System.Windows.Forms.MessageBox]::Show(
        ($confirmationLines -join [Environment]::NewLine),
        'Lucid Snooker visual preview',
        [System.Windows.Forms.MessageBoxButtons]::YesNo,
        [System.Windows.Forms.MessageBoxIcon]::Question
    )
    if ($answer -ne [System.Windows.Forms.DialogResult]::Yes) {
        Write-Host 'Preview cancelled by user.'
        exit 0
    }

    Assert-NoReparsePointInPath $TestRoot
    if (-not (Test-Path -LiteralPath $OwnedRoot -PathType Container)) {
        New-Item -ItemType Directory -Path $OwnedRoot | Out-Null
    }
    Assert-NoReparsePointInPath $OwnedRoot
    if (-not (Test-Path -LiteralPath $RunsRoot -PathType Container)) {
        New-Item -ItemType Directory -Path $RunsRoot | Out-Null
    }
    Assert-NoReparsePointInPath $RunsRoot

    $drive = Get-PSDrive -Name 'D'
    if ($drive.Free -lt 30GB) {
        throw "D: free space is below 30 GB. Available: $([math]::Round($drive.Free / 1GB, 1)) GB"
    }

    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $RunDirectory = $null
    for ($index = 0; $index -lt 100; $index++) {
        $suffix = '{0:D2}' -f $index
        $candidate = Join-Path $RunsRoot ("preview-{0}-{1}" -f $stamp, $suffix)
        if (-not (Test-Path -LiteralPath $candidate)) {
            New-Item -ItemType Directory -Path $candidate | Out-Null
            $RunDirectory = $candidate
            break
        }
    }
    if (-not $RunDirectory) { throw 'Unable to allocate a unique preview run directory.' }
    Assert-NoReparsePointInPath $RunDirectory

    Write-Host 'Staging the approved visual baseline...'
    Write-Host ('Preview A: ' + $ApprovedCommitA)
    Write-Host ('Diagnostic B (not launched): ' + $DiagnosticCommitB)
    & $StageScript -RunDirectory $RunDirectory -CommitA $ApprovedCommitA -CommitB $DiagnosticCommitB

    $StageA = Join-Path $RunDirectory 'A'
    foreach ($requiredFile in @('project.godot', 'visual_harness.tscn', 'visual_harness.gd', 'harness-determinism-patch.json')) {
        $requiredPath = Join-Path $StageA $requiredFile
        if (-not (Test-Path -LiteralPath $requiredPath -PathType Leaf)) {
            throw "Preview staging is incomplete. Missing file: $requiredFile"
        }
    }

    # Godot does not import source assets merely because a project is launched.
    # Import the isolated stage first, then require the GLB's generated scene cache.
    $ImportLogPath = Join-Path $RunDirectory 'godot-resource-import.log'
    Write-Host 'Importing Godot project resources before preview launch...'
    $importArguments = '--headless --editor --path "' + $StageA + '" --import --log-file "' + $ImportLogPath + '"'
    $importProcess = Start-Process -FilePath $GodotPath -ArgumentList $importArguments -WorkingDirectory $StageA -PassThru -Wait
    if ($null -eq $importProcess -or $importProcess.ExitCode -ne 0) {
        $importExitCode = if ($null -eq $importProcess) { 'NO_PROCESS' } else { [string]$importProcess.ExitCode }
        $importTail = if (Test-Path -LiteralPath $ImportLogPath -PathType Leaf) {
            (Get-Content -LiteralPath $ImportLogPath -Tail 40 -ErrorAction SilentlyContinue) -join [Environment]::NewLine
        } else {
            'Godot did not create the expected import log.'
        }
        throw ("Godot resource import failed. Exit code: " + $importExitCode + ". Log: " + $ImportLogPath + [Environment]::NewLine + $importTail)
    }

    $importedRoot = Join-Path $StageA '.godot\imported'
    if (-not (Test-Path -LiteralPath $importedRoot -PathType Container)) {
        throw "Godot import completed without creating the imported-resource cache: $importedRoot"
    }
    $cameraScene = @(Get-ChildItem -LiteralPath $importedRoot -Filter 'broadcast_camera*.scn' -File -ErrorAction SilentlyContinue)
    if ($cameraScene.Count -lt 1) {
        throw "Godot import did not produce the required broadcast_camera scene. Inspect: $ImportLogPath"
    }
    Write-Host ('GODOT_RESOURCE_IMPORT_OK broadcast_camera=' + $cameraScene[0].Name)

    Assert-NoKnownGameRunning -Phase 'immediately before Godot launch'

    $launchArguments = '--path "' + $StageA + '" --windowed --resolution 1920x1080 -- --preview'
    $process = Start-Process -FilePath $GodotPath -ArgumentList $launchArguments -WorkingDirectory $StageA -PassThru
    if ($null -eq $process) { throw 'Godot preview process did not start.' }

    $launchRecord = [ordered]@{
        schema = 'lucid-visual-preview-launch-v1'
        status = 'PREVIEW_STARTED'
        started_utc = [DateTime]::UtcNow.ToString('o')
        godot_executable = $GodotPath
        godot_process_id = $process.Id
        approved_preview_commit = $ApprovedCommitA
        diagnostic_commit_staged_only = $DiagnosticCommitB
        opened_stage = 'A'
        project_path = $StageA
        preview_argument = '--preview'
        eos_or_updater_loaded = $false
    }
    $launchRecord | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Join-Path $RunDirectory 'preview-launch.json') -Encoding UTF8

    Write-Host ('Godot preview started. PID: ' + $process.Id)
    Write-Host ('Staged preview: ' + $StageA)
    Show-PreviewMessage(
        "The 1920x1080 visual preview is running. Close the Godot window to exit." + [Environment]::NewLine + [Environment]::NewLine + "Staged preview: $StageA",
        'Lucid Snooker preview started',
        [System.Windows.Forms.MessageBoxIcon]::Information
    )
} catch {
    Show-PreviewMessage $_.Exception.Message 'Lucid Snooker preview was not started' ([System.Windows.Forms.MessageBoxIcon]::Warning)
    Write-Error $_
    exit 1
}

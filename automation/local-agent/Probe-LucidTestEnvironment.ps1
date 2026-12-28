# Lucid Snooker Test Agent v0.2 — Local environment preflight
# Read-only discovery except for writing this report under the agent's own LocalAppData folder.
# Does not launch the game, open a project, access credentials, contact the network, or modify source.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$AgentRoot = Join-Path $env:LOCALAPPDATA 'LucidSnookerTestAgent'
$ReportRoot = Join-Path $AgentRoot 'preflight'
$ProjectRoot = 'D:\Godot\projects\LUCID'
$TestRoot = 'D:\Godot\test'
$SearchRoots = @('D:\Godot', (Join-Path $env:LOCALAPPDATA 'Programs\Godot'))
$GodotCandidates = New-Object System.Collections.Generic.List[string]

function Add-GodotCandidate([string]$Path) {
    if ([string]::IsNullOrWhiteSpace($Path)) { return }
    try {
        $resolved = (Resolve-Path -LiteralPath $Path -ErrorAction Stop).Path
        if ((Test-Path -LiteralPath $resolved -PathType Leaf) -and
            [IO.Path]::GetFileName($resolved) -match '(?i)^godot.*\.exe$' -and
            -not $GodotCandidates.Contains($resolved)) {
            $GodotCandidates.Add($resolved)
        }
    } catch { }
}

foreach ($commandName in @('godot.exe', 'godot_console.exe')) {
    $cmd = Get-Command $commandName -ErrorAction SilentlyContinue
    if ($cmd -and $cmd.Source) { Add-GodotCandidate $cmd.Source }
}

# Bounded directory discovery: at most three directory levels below the known Godot root.
foreach ($root in $SearchRoots) {
    if (-not (Test-Path -LiteralPath $root -PathType Container)) { continue }
    $queue = New-Object System.Collections.Queue
    $queue.Enqueue([pscustomobject]@{ Path = $root; Depth = 0 })
    $visited = 0
    while ($queue.Count -gt 0 -and $visited -lt 250) {
        $item = $queue.Dequeue()
        $dir = [string]$item.Path
        $depth = [int]$item.Depth
        $visited++
        try {
            foreach ($file in Get-ChildItem -LiteralPath $dir -File -Filter 'Godot*.exe' -ErrorAction SilentlyContinue) {
                Add-GodotCandidate $file.FullName
            }
            if ($depth -lt 3) {
                foreach ($child in Get-ChildItem -LiteralPath $dir -Directory -ErrorAction SilentlyContinue) {
                    $queue.Enqueue([pscustomobject]@{ Path = $child.FullName; Depth = ($depth + 1) })
                }
            }
        } catch { }
    }
}

$GodotResults = @()
foreach ($exe in $GodotCandidates) {
    $version = 'unavailable'
    $probeError = $null
    $proc = $null
    try {
        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName = $exe
        $psi.Arguments = '--version'
        $psi.UseShellExecute = $false
        $psi.CreateNoWindow = $true
        $psi.RedirectStandardOutput = $true
        $psi.RedirectStandardError = $true
        $proc = New-Object System.Diagnostics.Process
        $proc.StartInfo = $psi
        [void]$proc.Start()
        if ($proc.WaitForExit(5000)) {
            $stdout = $proc.StandardOutput.ReadToEnd().Trim()
            $stderr = $proc.StandardError.ReadToEnd().Trim()
            if ($stdout) { $version = $stdout }
            elseif ($stderr) { $version = $stderr }
        } else {
            $probeError = 'version_probe_timeout'
            try { $proc.Kill() } catch { }
        }
    } catch {
        $probeError = $_.Exception.GetType().Name
    } finally {
        if ($proc) { $proc.Dispose() }
    }
    $GodotResults += [pscustomobject]@{
        path = $exe.Replace($env:USERPROFILE, '%USERPROFILE%')
        version = $version
        probe_error = $probeError
    }
}

$ProjectExists = Test-Path -LiteralPath $ProjectRoot -PathType Container
$ProjectVersion = $null
$MainScene = $null
if ($ProjectExists) {
    $configPath = Join-Path $ProjectRoot 'project.godot'
    if (Test-Path -LiteralPath $configPath -PathType Leaf) {
        # Read only the two non-sensitive settings needed for preflight, then stop
        # before later project sections (including plugin credentials/autoload settings).
        $reader = [IO.File]::OpenText($configPath)
        try {
            while (($line = $reader.ReadLine()) -ne $null) {
                $m = [regex]::Match($line, '^config/version="([^"]+)"')
                if ($m.Success) { $ProjectVersion = $m.Groups[1].Value }
                $m = [regex]::Match($line, '^run/main_scene="([^"]+)"')
                if ($m.Success) { $MainScene = $m.Groups[1].Value }
                if ($ProjectVersion -and $MainScene) { break }
            }
        } finally {
            $reader.Dispose()
        }
    }
}

$TestDirs = @()
if (Test-Path -LiteralPath $TestRoot -PathType Container) {
    $TestDirs = @(Get-ChildItem -LiteralPath $TestRoot -Directory -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -like 'LUCID*' } |
        Sort-Object LastWriteTime -Descending |
        Select-Object -First 30 |
        ForEach-Object {
            [pscustomobject]@{
                name = $_.Name
                last_write_utc = $_.LastWriteTimeUtc.ToString('o')
            }
        })
}

$Screens = @()
try {
    Add-Type -AssemblyName System.Windows.Forms
    foreach ($screen in [System.Windows.Forms.Screen]::AllScreens) {
        $Screens += [pscustomobject]@{
            primary = [bool]$screen.Primary
            width = [int]$screen.Bounds.Width
            height = [int]$screen.Bounds.Height
        }
    }
} catch { }

$DriveInfo = $null
try {
    $drive = New-Object System.IO.DriveInfo('D')
    $DriveInfo = [pscustomobject]@{
        name = $drive.Name
        ready = $drive.IsReady
        free_bytes = if ($drive.IsReady) { [int64]$drive.AvailableFreeSpace } else { $null }
    }
} catch { }

$AgentVersion = 'unknown'
$AgentScript = Join-Path $AgentRoot 'Lucid-TestAgent.ps1'
if (Test-Path -LiteralPath $AgentScript -PathType Leaf) {
    $agentText = [string]::Join("`n", [string[]](Get-Content -LiteralPath $AgentScript -TotalCount 3))
    $agentMatch = [regex]::Match($agentText, 'v0\.([0-9]+)')
    if ($agentMatch.Success) { $AgentVersion = '0.' + $agentMatch.Groups[1].Value }
}

$Report = [pscustomobject]@{
    schema_version = 1
    probe = 'LucidSnookerTestAgent-v0.2-preflight'
    created_utc = [DateTime]::UtcNow.ToString('o')
    windows_version = [Environment]::OSVersion.Version.ToString()
    powershell_version = $PSVersionTable.PSVersion.ToString()
    agent_version = $AgentVersion
    known_paths = [pscustomobject]@{
        project_root = $ProjectRoot
        project_exists = $ProjectExists
        project_version = $ProjectVersion
        main_scene = $MainScene
        test_root = $TestRoot
        test_root_exists = (Test-Path -LiteralPath $TestRoot -PathType Container)
    }
    godot_candidates = @($GodotResults)
    displays = @($Screens)
    d_drive = $DriveInfo
    existing_test_copies = @($TestDirs)
    safety = [pscustomobject]@{
        game_launched = $false
        project_modified = $false
        network_accessed = $false
        credentials_read = $false
        report_upload_attempted = $false
    }
}

New-Item -ItemType Directory -Force -Path $ReportRoot | Out-Null
$stamp = [DateTime]::UtcNow.ToString('yyyyMMdd-HHmmss')
$ReportPath = Join-Path $ReportRoot ("preflight-" + $stamp + ".json")
$Report | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $ReportPath -Encoding UTF8

Write-Host ''
Write-Host 'Lucid Snooker v0.2 preflight completed.'
Write-Host ('Godot executables found: {0}' -f $GodotResults.Count)
foreach ($g in $GodotResults) {
    Write-Host ('  {0} | {1}' -f $g.version, $g.path)
}
Write-Host ('Project folder exists: {0}' -f $ProjectExists)
Write-Host ('Project version / main scene: {0} / {1}' -f $ProjectVersion, $MainScene)
Write-Host ('Test folder exists: {0}' -f (Test-Path -LiteralPath $TestRoot -PathType Container))
foreach ($screen in $Screens) {
    Write-Host ('Display: {0}x{1} primary={2}' -f $screen.width, $screen.height, $screen.primary)
}
if ($DriveInfo -and $DriveInfo.ready) {
    Write-Host ('D: free space: {0:N1} GB' -f ($DriveInfo.free_bytes / 1GB))
}
Write-Host ('Report: %LOCALAPPDATA%\LucidSnookerTestAgent\preflight\' + (Split-Path -Leaf $ReportPath))
Write-Host 'Safety: game not launched; project not modified; no network or credentials accessed.'

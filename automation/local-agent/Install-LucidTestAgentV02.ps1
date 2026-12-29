#Requires -Version 5.1
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

# Side-by-side V0.2 toolbox installer. It never replaces or starts the v0.1 monitor.
$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($identity)
if ($principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Run this installer as the ordinary interactive Windows user, not as Administrator.'
}
if ([string]::IsNullOrWhiteSpace($env:LOCALAPPDATA)) { throw 'LOCALAPPDATA is unavailable.' }

$Repository = 'sangengluo-ux/lucid-snooker-source'
$ManifestCommit = 'cdc60fa583e27cc2b28b98bf097f171203ac697f'
$ManifestBlobSha = '8eedcfd4940d9a8529d6738a37d02e17633e426a'
$ExpectedPayloadCommit = '7c9f31c332133f5f158a7dfc01b64ac56ac5d594'
$ManifestPath = 'automation/local-agent/V02_PAYLOAD_MANIFEST.json'
$InstallRoot = [IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'LucidSnookerTestAgent'))
$VersionRoot = Join-Path $InstallRoot 'v0.2'
$ShortcutName = 'Lucid Snooker 自动测试控制台.lnk'
$DesktopPath = [Environment]::GetFolderPath([Environment+SpecialFolder]::Desktop)
$ControlPanelPath = Join-Path $VersionRoot 'Lucid-TestAgent-Control.ps1'
$StagingRoot = $null
$sha1 = [Security.Cryptography.SHA1]::Create()

function Get-GitBlobSha1([byte[]]$Bytes) {
    $header = [Text.Encoding]::ASCII.GetBytes(('blob ' + $Bytes.Length + [char]0))
    $gitObject = New-Object byte[] ($header.Length + $Bytes.Length)
    [Buffer]::BlockCopy($header, 0, $gitObject, 0, $header.Length)
    [Buffer]::BlockCopy($Bytes, 0, $gitObject, $header.Length, $Bytes.Length)
    return ([BitConverter]::ToString($sha1.ComputeHash($gitObject))).Replace('-', '').ToLowerInvariant()
}

function Get-PinnedRawBytes([string]$Url) {
    $uri = [Uri]::new($Url)
    if ($uri.Scheme -ne 'https' -or $uri.Host -ne 'raw.githubusercontent.com') {
        throw 'Only the pinned raw.githubusercontent.com host is allowed.'
    }
    $request = [Net.HttpWebRequest]::Create($uri)
    $request.Method = 'GET'
    $request.UserAgent = 'LucidSnookerV02-Installer/0.2'
    $request.Timeout = 60000
    $request.ReadWriteTimeout = 60000
    $response = $null
    $memory = New-Object IO.MemoryStream
    try {
        $response = $request.GetResponse()
        if ([int]$response.StatusCode -ne 200) {
            throw "Pinned payload download failed: HTTP $([int]$response.StatusCode)"
        }
        $response.GetResponseStream().CopyTo($memory)
        return ,$memory.ToArray()
    } finally {
        if ($response) { $response.Close() }
        $memory.Dispose()
    }
}

function Assert-NoReparsePoint([string]$Path) {
    $item = Get-Item -LiteralPath $Path -Force
    if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
        throw "Reparse point rejected: $Path"
    }
}

if ([string]::IsNullOrWhiteSpace($DesktopPath) -or -not (Test-Path -LiteralPath $DesktopPath -PathType Container)) {
    throw 'The current user's desktop folder is unavailable.'
}

if (-not (Test-Path -LiteralPath $InstallRoot -PathType Container)) {
    New-Item -ItemType Directory -Path $InstallRoot | Out-Null
}
Assert-NoReparsePoint $InstallRoot

# If this exact payload is already installed, verify every file instead of overwriting it.
$alreadyInstalled = $false
if (Test-Path -LiteralPath $VersionRoot) {
    Assert-NoReparsePoint $VersionRoot
    $installedManifestPath = Join-Path $VersionRoot 'v02-install-manifest.json'
    if (-not (Test-Path -LiteralPath $installedManifestPath -PathType Leaf)) {
        throw 'A V0.2 folder exists without this installer's receipt. Refusing to overwrite it.'
    }
    $installedManifest = Get-Content -LiteralPath $installedManifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($installedManifest.schema -ne 'lucid-snooker-v02-install-v1' -or
        $installedManifest.payload_source_commit -ne $ExpectedPayloadCommit -or
        $installedManifest.payload_manifest_blob_sha -ne $ManifestBlobSha -or
        $installedManifest.files.Count -ne 12) {
        throw 'An existing V0.2 folder does not match this pinned package. Refusing to overwrite it.'
    }
    foreach ($entry in $installedManifest.files) {
        $path = Join-Path $VersionRoot ([string]$entry.relative_path)
        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) {
            throw "An installed V0.2 file is missing: $($entry.relative_path)"
        }
        $bytes = [IO.File]::ReadAllBytes($path)
        if ((Get-GitBlobSha1 $bytes) -ne [string]$entry.git_blob_sha) {
            throw "An installed V0.2 file failed hash verification: $($entry.relative_path)"
        }
    }
    $alreadyInstalled = $true
} else {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    Write-Host 'Downloading and verifying the pinned V0.2 package manifest...'
    $manifestUrl = "https://raw.githubusercontent.com/$Repository/$ManifestCommit/$ManifestPath"
    $manifestBytes = Get-PinnedRawBytes $manifestUrl
    if ((Get-GitBlobSha1 $manifestBytes) -ne $ManifestBlobSha) {
        throw 'Pinned package manifest Git blob SHA mismatch.'
    }
    $manifest = [Text.Encoding]::UTF8.GetString($manifestBytes) | ConvertFrom-Json
    if ($manifest.schema -ne 'lucid-snooker-v02-payload-v1' -or
        $manifest.version -ne '0.2.0' -or
        $manifest.repository -ne $Repository -or
        $manifest.payload_source_commit -ne $ExpectedPayloadCommit -or
        $manifest.files.Count -ne 12 -or
        $manifest.modifies_v01_monitor -ne $false -or
        $manifest.starts_capture -ne $false) {
        throw 'Pinned V0.2 package manifest identity or safety contract is invalid.'
    }

    $StagingRoot = Join-Path $InstallRoot ('v02-staging-' + [Guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $StagingRoot | Out-Null
    Assert-NoReparsePoint $StagingRoot

    $verifiedFiles = New-Object System.Collections.Generic.List[object]
    $seenPaths = @{}
    $totalBytes = [int64]0
    foreach ($entry in $manifest.files) {
        $sourcePath = [string]$entry.path
        $expectedHash = [string]$entry.git_blob_sha
        if ($sourcePath -notmatch '^automation/local-agent/[A-Za-z0-9._/-]+$' -or
            $sourcePath -match '(^|/)\.\.?(/|$)' -or
            $sourcePath.Contains('\') -or
            $expectedHash -notmatch '^[0-9a-f]{40}$' -or
            $seenPaths.ContainsKey($sourcePath)) {
            throw "Unsafe or duplicate payload entry: $sourcePath"
        }
        $seenPaths[$sourcePath] = $true
        $relativePath = $sourcePath.Substring('automation/local-agent/'.Length)
        $destination = [IO.Path]::GetFullPath((Join-Path $StagingRoot ($relativePath.Replace('/', [IO.Path]::DirectorySeparatorChar))))
        $stagingPrefix = [IO.Path]::GetFullPath($StagingRoot).TrimEnd('\') + '\'
        if (-not $destination.StartsWith($stagingPrefix, [StringComparison]::OrdinalIgnoreCase)) {
            throw "Payload path escaped the V0.2 staging folder: $relativePath"
        }
        $parent = Split-Path -Parent $destination
        if (-not (Test-Path -LiteralPath $parent -PathType Container)) {
            New-Item -ItemType Directory -Force -Path $parent | Out-Null
        }
        if (Test-Path -LiteralPath $destination) {
            throw "Unexpected file already exists in the new staging folder: $relativePath"
        }

        $fileUrl = "https://raw.githubusercontent.com/$Repository/$ExpectedPayloadCommit/$sourcePath"
        $fileBytes = Get-PinnedRawBytes $fileUrl
        if ($fileBytes.Length -lt 1 -or $fileBytes.Length -gt 12000000) {
            throw "Payload file size is outside the allowed range: $relativePath"
        }
        $actualHash = Get-GitBlobSha1 $fileBytes
        if ($actualHash -ne $expectedHash) {
            throw "Payload Git blob SHA mismatch for $relativePath. Expected $expectedHash, got $actualHash."
        }
        $totalBytes += $fileBytes.Length
        if ($totalBytes -gt 40000000) { throw 'Total V0.2 package size exceeds the fixed 40 MB cap.' }
        [IO.File]::WriteAllBytes($destination, $fileBytes)
        if ($destination.EndsWith('.ps1', [StringComparison]::OrdinalIgnoreCase)) {
            $tokens = $null
            $parseErrors = $null
            [System.Management.Automation.Language.Parser]::ParseFile($destination, [ref]$tokens, [ref]$parseErrors) | Out-Null
            if ($parseErrors.Count -gt 0) {
                throw "Installed PowerShell script failed parser validation: $relativePath"
            }
        }
        Unblock-File -LiteralPath $destination -ErrorAction SilentlyContinue
        $verifiedFiles.Add([pscustomobject]@{
            relative_path = $relativePath
            git_blob_sha = $actualHash
            bytes = $fileBytes.Length
        })
    }
    if ($verifiedFiles.Count -ne 12) { throw 'V0.2 payload file count did not match the pinned package manifest.' }

    $receipt = [ordered]@{
        schema = 'lucid-snooker-v02-install-v1'
        version = '0.2.0'
        repository = $Repository
        payload_source_commit = $ExpectedPayloadCommit
        payload_manifest_blob_sha = $ManifestBlobSha
        verified_file_count = $verifiedFiles.Count
        total_bytes = $totalBytes
        files = @($verifiedFiles.ToArray())
        installed_utc = [DateTime]::UtcNow.ToString('o')
        v01_monitor_modified = $false
        startup_registry_modified = $false
        test_capture_started = $false
    }
    $receipt | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath (Join-Path $StagingRoot 'v02-install-manifest.json') -Encoding UTF8
    Move-Item -LiteralPath $StagingRoot -Destination $VersionRoot
    $StagingRoot = $null
}

$controlPanel = Join-Path $VersionRoot 'Lucid-TestAgent-Control.ps1'
if (-not (Test-Path -LiteralPath $controlPanel -PathType Leaf)) {
    throw 'Verified V0.2 control panel is missing after installation.'
}
$powerShellExe = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
if (-not (Test-Path -LiteralPath $powerShellExe -PathType Leaf)) {
    throw 'Windows PowerShell 5.1 executable was not found.'
}
$shortcutPath = Join-Path $DesktopPath $ShortcutName
$wsh = New-Object -ComObject WScript.Shell
if (Test-Path -LiteralPath $shortcutPath) {
    $existingShortcut = $wsh.CreateShortcut($shortcutPath)
    if ([IO.Path]::GetFullPath($existingShortcut.TargetPath) -ine [IO.Path]::GetFullPath($powerShellExe) -or
        $existingShortcut.Arguments -notlike ('*' + $controlPanel + '*')) {
        throw "A different desktop shortcut already uses this name: $shortcutPath"
    }
}
$shortcut = $wsh.CreateShortcut($shortcutPath)
$shortcut.TargetPath = $powerShellExe
$shortcut.Arguments = '-NoLogo -NoProfile -ExecutionPolicy RemoteSigned -File "' + $controlPanel + '"'
$shortcut.WorkingDirectory = $VersionRoot
$shortcut.IconLocation = (Join-Path $env:WINDIR 'System32\shell32.dll') + ',167'
$shortcut.Description = 'Lucid Snooker V0.2 local test control panel'
$shortcut.Save()

$logPath = Join-Path $InstallRoot 'install.log'
Add-Content -LiteralPath $logPath -Value ('{0} V02_TOOLBOX_INSTALLED payload={1} files=12 v01_unchanged=true capture_started=false' -f [DateTime]::UtcNow.ToString('o'), $ExpectedPayloadCommit) -Encoding UTF8
$sha1.Dispose()

Write-Host ''
Write-Host 'Lucid Snooker V0.2 toolbox installed successfully.'
Write-Host ('Installed files: ' + $VersionRoot)
Write-Host ('Desktop shortcut: ' + $shortcutPath)
Write-Host 'The v0.1 monitor and its startup registry entry were not changed.'
Write-Host 'No Godot process was started and no capture was run.'
if ($alreadyInstalled) { Write-Host 'The existing V0.2 payload was re-verified; no payload files were overwritten.' }

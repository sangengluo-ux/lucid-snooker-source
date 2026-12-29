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
$ManifestCommit = '2f52408124f6cd263b303dcc66f15563161f1ef1'
$ManifestBlobSha = '386c79aef652b243e155e7294c1dafa3608788b8'
$ExpectedPayloadCommit = '62f877a5d73c787da0f9b862af076b2fe69c8dd7'
$ManifestPath = 'automation/local-agent/V02_PAYLOAD_MANIFEST.json'
$InstallRoot = [IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'LucidSnookerTestAgent'))
$VersionRoot = Join-Path $InstallRoot 'v0.2'
$ShortcutName = 'Lucid Snooker 自动测试控制台.lnk'
$PreviewShortcutName = 'Lucid Snooker 画质预览.lnk'
$DesktopPath = [Environment]::GetFolderPath([Environment+SpecialFolder]::Desktop)
$StagingRoot = $null

function Get-GitBlobSha1([byte[]]$Bytes) {
    $header = [Text.Encoding]::ASCII.GetBytes(('blob ' + $Bytes.Length + [char]0))
    $gitObject = New-Object byte[] ($header.Length + $Bytes.Length)
    [Buffer]::BlockCopy($header, 0, $gitObject, 0, $header.Length)
    [Buffer]::BlockCopy($Bytes, 0, $gitObject, $header.Length, $Bytes.Length)
    $algorithm = [Security.Cryptography.SHA1]::Create()
    try {
        return ([BitConverter]::ToString($algorithm.ComputeHash($gitObject))).Replace('-', '').ToLowerInvariant()
    } finally {
        $algorithm.Dispose()
    }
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

function Assert-PathTreeNoReparse([string]$BasePath, [string]$TargetPath) {
    $base = [IO.Path]::GetFullPath($BasePath)
    $target = [IO.Path]::GetFullPath($TargetPath)
    $prefix = $base.TrimEnd('\') + '\'
    if (-not $target.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase) -and
        $target -ine $base) {
        throw "Path escaped the fixed base directory: $TargetPath"
    }
    $cursor = $target
    while ($cursor.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase) -or $cursor -ieq $base) {
        if (Test-Path -LiteralPath $cursor) {
            $item = Get-Item -LiteralPath $cursor -Force
            if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
                throw "Reparse point rejected: $cursor"
            }
        }
        $parent = Split-Path -Parent $cursor
        if ([string]::IsNullOrWhiteSpace($parent) -or $parent -eq $cursor) { break }
        if ($cursor -ieq $base) { break }
        $cursor = $parent
    }
}

function Get-ManifestRelativePath([string]$SourcePath) {
    if ($SourcePath -notmatch '^automation/local-agent/[A-Za-z0-9._/-]+$' -or
        $SourcePath -match '(^|/)\.\.?(/|$)' -or
        $SourcePath.Contains('\')) {
        throw "Unsafe V0.2 payload path rejected: $SourcePath"
    }
    $relative = $SourcePath.Substring('automation/local-agent/'.Length)
    if ([string]::IsNullOrWhiteSpace($relative)) { throw 'Empty V0.2 payload path rejected.' }
    return $relative
}

if ([string]::IsNullOrWhiteSpace($DesktopPath) -or
    -not (Test-Path -LiteralPath $DesktopPath -PathType Container)) {
    throw "The current user's desktop folder is unavailable."
}
if (-not (Test-Path -LiteralPath $InstallRoot -PathType Container)) {
    New-Item -ItemType Directory -Path $InstallRoot | Out-Null
}
Assert-PathTreeNoReparse -BasePath $InstallRoot -TargetPath $InstallRoot

[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Write-Host 'Downloading and verifying the pinned V0.2 package manifest...'
$manifestUrl = "https://raw.githubusercontent.com/$Repository/$ManifestCommit/$ManifestPath"
$manifestBytes = Get-PinnedRawBytes $manifestUrl
if ((Get-GitBlobSha1 $manifestBytes) -ne $ManifestBlobSha) {
    throw 'Pinned package manifest Git blob SHA mismatch.'
}
$manifest = [Text.Encoding]::UTF8.GetString($manifestBytes) | ConvertFrom-Json
if ($manifest.schema -ne 'lucid-snooker-v02-payload-v1' -or
    $manifest.version -ne '0.2.1' -or
    $manifest.repository -ne $Repository -or
    $manifest.payload_source_commit -ne $ExpectedPayloadCommit -or
    $manifest.files.Count -ne 13 -or
    $manifest.install_destination -ne '%LOCALAPPDATA%\LucidSnookerTestAgent\v0.2' -or
    $manifest.modifies_v01_monitor -ne $false -or
    $manifest.starts_capture -ne $false -or
    $manifest.creates_shortcut -ne 'Lucid Snooker 自动测试控制台.lnk' -or
    $manifest.creates_preview_shortcut -ne 'Lucid Snooker 画质预览.lnk') {
    throw 'Pinned V0.2 package manifest identity or safety contract is invalid.'
}

$alreadyInstalled = $false
$verifiedFiles = New-Object System.Collections.Generic.List[object]
try {
    if (Test-Path -LiteralPath $VersionRoot -PathType Container) {
        Assert-PathTreeNoReparse -BasePath $InstallRoot -TargetPath $VersionRoot
        $receiptPath = Join-Path $VersionRoot 'v02-install-manifest.json'
        Assert-PathTreeNoReparse -BasePath $VersionRoot -TargetPath $receiptPath
        if (-not (Test-Path -LiteralPath $receiptPath -PathType Leaf)) {
            throw 'A V0.2 folder exists without an install receipt. Refusing to overwrite it.'
        }
        $receipt = Get-Content -LiteralPath $receiptPath -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($receipt.schema -ne 'lucid-snooker-v02-install-v1' -or
            $receipt.version -ne $manifest.version -or
            $receipt.payload_source_commit -ne $ExpectedPayloadCommit -or
            $receipt.payload_manifest_blob_sha -ne $ManifestBlobSha -or
            $receipt.verified_file_count -ne 13) {
            throw 'Existing V0.2 install receipt does not match the pinned package. Refusing to overwrite it.'
        }

        $seenInstalled = @{}
        foreach ($entry in $manifest.files) {
            $relative = Get-ManifestRelativePath ([string]$entry.path)
            $destination = Join-Path $VersionRoot ($relative.Replace('/', [IO.Path]::DirectorySeparatorChar))
            Assert-PathTreeNoReparse -BasePath $VersionRoot -TargetPath $destination
            if (-not (Test-Path -LiteralPath $destination -PathType Leaf)) {
                throw "An installed V0.2 file is missing: $relative"
            }
            $actualHash = Get-GitBlobSha1 ([IO.File]::ReadAllBytes($destination))
            if ($actualHash -ne [string]$entry.git_blob_sha) {
                throw "An installed V0.2 file failed pinned hash verification: $relative"
            }
            $seenInstalled[$relative] = $true
        }
        if ($seenInstalled.Count -ne 13) { throw 'Existing V0.2 file set is incomplete or duplicated.' }
        $alreadyInstalled = $true
    } else {
        $StagingRoot = Join-Path $InstallRoot ('v02-staging-' + [Guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Path $StagingRoot | Out-Null
        Assert-PathTreeNoReparse -BasePath $InstallRoot -TargetPath $StagingRoot
        $seenPaths = @{}
        $totalBytes = [int64]0

        foreach ($entry in $manifest.files) {
            $sourcePath = [string]$entry.path
            $relative = Get-ManifestRelativePath $sourcePath
            $expectedHash = [string]$entry.git_blob_sha
            if ($expectedHash -notmatch '^[0-9a-f]{40}$' -or $seenPaths.ContainsKey($relative)) {
                throw "Invalid or duplicate V0.2 payload entry: $relative"
            }
            $seenPaths[$relative] = $true

            $destination = [IO.Path]::GetFullPath((Join-Path $StagingRoot ($relative.Replace('/', [IO.Path]::DirectorySeparatorChar))))
            $stagingPrefix = [IO.Path]::GetFullPath($StagingRoot).TrimEnd('\') + '\'
            if (-not $destination.StartsWith($stagingPrefix, [StringComparison]::OrdinalIgnoreCase)) {
                throw "Payload path escaped the V0.2 staging folder: $relative"
            }
            $parent = Split-Path -Parent $destination
            if (-not (Test-Path -LiteralPath $parent -PathType Container)) {
                New-Item -ItemType Directory -Force -Path $parent | Out-Null
            }
            Assert-PathTreeNoReparse -BasePath $StagingRoot -TargetPath $parent
            if (Test-Path -LiteralPath $destination) {
                throw "Unexpected file already exists in the new staging folder: $relative"
            }

            $fileUrl = "https://raw.githubusercontent.com/$Repository/$ExpectedPayloadCommit/$sourcePath"
            $fileBytes = Get-PinnedRawBytes $fileUrl
            if ($fileBytes.Length -lt 1 -or $fileBytes.Length -gt 12000000) {
                throw "Payload file size is outside the allowed range: $relative"
            }
            $actualHash = Get-GitBlobSha1 $fileBytes
            if ($actualHash -ne $expectedHash) {
                throw "Payload Git blob SHA mismatch for $relative. Expected $expectedHash, got $actualHash."
            }
            $totalBytes += $fileBytes.Length
            if ($totalBytes -gt 40000000) { throw 'Total V0.2 package size exceeds the fixed 40 MB cap.' }

            [IO.File]::WriteAllBytes($destination, $fileBytes)
            Assert-PathTreeNoReparse -BasePath $StagingRoot -TargetPath $destination
            if ($destination.EndsWith('.ps1', [StringComparison]::OrdinalIgnoreCase)) {
                $tokens = $null
                $parseErrors = $null
                [System.Management.Automation.Language.Parser]::ParseFile($destination, [ref]$tokens, [ref]$parseErrors) | Out-Null
                if ($parseErrors.Count -gt 0) {
                    throw "Installed PowerShell script failed parser validation: $relative"
                }
            }
            Unblock-File -LiteralPath $destination -ErrorAction SilentlyContinue
            $verifiedFiles.Add([pscustomobject]@{
                relative_path = $relative
                git_blob_sha = $actualHash
                bytes = $fileBytes.Length
            })
        }

        if ($verifiedFiles.Count -ne 13) { throw 'V0.2 payload file count did not match the pinned package manifest.' }
        $receipt = [ordered]@{
            schema = 'lucid-snooker-v02-install-v1'
            version = '0.2.1'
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

    $powerShellExe = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
    if (-not (Test-Path -LiteralPath $powerShellExe -PathType Leaf)) {
        throw 'Windows PowerShell 5.1 executable was not found.'
    }
    $wsh = New-Object -ComObject WScript.Shell

    function Set-LucidDesktopShortcut([string]$Name, [string]$ScriptName, [string]$Description) {
        $scriptPath = Join-Path $VersionRoot $ScriptName
        Assert-PathTreeNoReparse -BasePath $VersionRoot -TargetPath $scriptPath
        if (-not (Test-Path -LiteralPath $scriptPath -PathType Leaf)) {
            throw "Verified V0.2 script is missing: $ScriptName"
        }
        $shortcutPath = Join-Path $DesktopPath $Name
        if (Test-Path -LiteralPath $shortcutPath) {
            $shortcutItem = Get-Item -LiteralPath $shortcutPath -Force
            if ($shortcutItem.PSIsContainer -or
                ($shortcutItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
                throw "Desktop shortcut path is occupied by a directory or reparse point: $shortcutPath"
            }
            $existing = $wsh.CreateShortcut($shortcutPath)
            if ([IO.Path]::GetFullPath($existing.TargetPath) -ine [IO.Path]::GetFullPath($powerShellExe) -or
                $existing.Arguments -notlike ('*' + $scriptPath + '*')) {
                throw "A different shortcut already uses this name: $shortcutPath"
            }
        }
        $shortcut = $wsh.CreateShortcut($shortcutPath)
        $shortcut.TargetPath = $powerShellExe
        $shortcut.Arguments = '-NoLogo -NoProfile -STA -ExecutionPolicy RemoteSigned -File "' + $scriptPath + '"'
        $shortcut.WorkingDirectory = $VersionRoot
        $shortcut.IconLocation = (Join-Path $env:WINDIR 'System32\shell32.dll') + ',167'
        $shortcut.Description = $Description
        $shortcut.Save()
        return $shortcutPath
    }

    $controlShortcutPath = Set-LucidDesktopShortcut $ShortcutName 'Lucid-TestAgent-Control.ps1' 'Lucid Snooker V0.2 local test control panel'
    $previewShortcutPath = Set-LucidDesktopShortcut $PreviewShortcutName 'Start-LucidVisualPreview.ps1' 'Lucid Snooker approved visual baseline preview'

    $logPath = Join-Path $InstallRoot 'install.log'
    Assert-PathTreeNoReparse -BasePath $InstallRoot -TargetPath $logPath
    Add-Content -LiteralPath $logPath -Value ('{0} V02_TOOLBOX_INSTALLED payload={1} files=13 shortcuts=2 v01_unchanged=true capture_started=false' -f [DateTime]::UtcNow.ToString('o'), $ExpectedPayloadCommit) -Encoding UTF8

    Write-Host ''
    Write-Host 'Lucid Snooker V0.2 toolbox installed successfully.'
    Write-Host ('Installed files: ' + $VersionRoot)
    Write-Host ('Control panel shortcut: ' + $controlShortcutPath)
    Write-Host ('Visual preview shortcut: ' + $previewShortcutPath)
    Write-Host 'The v0.1 monitor and its startup registry entry were not changed.'
    Write-Host 'No Godot process was started and no capture was run.'
    if ($alreadyInstalled) { Write-Host 'The existing V0.2 payload was re-verified; no payload files were overwritten.' }
} finally {
    if ($StagingRoot -and (Test-Path -LiteralPath $StagingRoot -PathType Container)) {
        try {
            $stagingFull = [IO.Path]::GetFullPath($StagingRoot)
            $installPrefix = $InstallRoot.TrimEnd('\') + '\'
            $leaf = Split-Path -Leaf $stagingFull
            $stageItem = Get-Item -LiteralPath $stagingFull -Force
            if ($stagingFull.StartsWith($installPrefix, [StringComparison]::OrdinalIgnoreCase) -and
                $leaf -match '^v02-staging-[0-9a-f]{32}$' -and
                ($stageItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -eq 0) {
                Remove-Item -LiteralPath $stagingFull -Recurse -Force -ErrorAction SilentlyContinue
            }
        } catch { }
    }
}
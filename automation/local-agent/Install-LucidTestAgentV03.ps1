#Requires -Version 5.1
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($identity)
if ($principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw '请使用普通 Windows 用户运行安装器，不要使用管理员身份。'
}
if ([string]::IsNullOrWhiteSpace($env:LOCALAPPDATA)) { throw 'LOCALAPPDATA is unavailable.' }

$Repository = 'sangengluo-ux/lucid-snooker-source'
$ManifestCommit = '7ce804be556c09a88b3d89fd28a3fb2ace4130e3'
$ManifestBlobSha = 'cf1c46c4bf8b4aed55a216176372b081a28b97f3'
$ExpectedPayloadCommit = 'a17241e614e5bf8322e6552e9a69f50de47c5b06'
$ManifestPath = 'automation/local-agent/V03_PAYLOAD_MANIFEST.json'
$InstallRoot = [IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'LucidSnookerTestAgent'))
$VersionRoot = Join-Path $InstallRoot 'v0.3'
$ShortcutName = 'Lucid Snooker 自动测试代理.lnk'
$DesktopPath = [Environment]::GetFolderPath([Environment+SpecialFolder]::Desktop)
$GodotPath = 'D:\Godot\4.7.2\Godot_v4.7.2-stable_win64.exe'
$RunsRoot = 'D:\Godot\test\LucidSnookerTestAgent\runs'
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
    $request.UserAgent = 'LucidSnookerV03-Installer/0.3'
    $request.Timeout = 60000
    $request.ReadWriteTimeout = 60000
    $request.Headers.Add('Cache-Control', 'no-cache')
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
    if (-not $target.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase) -and $target -ine $base) {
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
        if ([string]::IsNullOrWhiteSpace($parent) -or $parent -eq $cursor -or $cursor -ieq $base) { break }
        $cursor = $parent
    }
}

function Get-ManifestRelativePath([string]$SourcePath) {
    if ($SourcePath -notmatch '^automation/local-agent/[A-Za-z0-9._/-]+$' -or
        $SourcePath -match '(^|/)\.\.?(/|$)' -or $SourcePath.Contains('\')) {
        throw "Unsafe V0.3 payload path rejected: $SourcePath"
    }
    $relative = $SourcePath.Substring('automation/local-agent/'.Length)
    if ([string]::IsNullOrWhiteSpace($relative)) { throw 'Empty V0.3 payload path rejected.' }
    return $relative
}

if (-not (Test-Path -LiteralPath $GodotPath -PathType Leaf)) {
    throw "Godot 4.7.2 not found at the reviewed path: $GodotPath"
}
if (-not (Test-Path -LiteralPath $RunsRoot -PathType Container)) {
    throw "Agent-owned test root is missing: $RunsRoot"
}
if (-not (Test-Path -LiteralPath $DesktopPath -PathType Container)) {
    throw 'The current user's desktop folder is unavailable.'
}
$drive = Get-PSDrive -Name 'D' -ErrorAction Stop
if ($drive.Free -lt 30GB) { throw 'D: free space is below the 30 GB reserve.' }

if (-not (Test-Path -LiteralPath $InstallRoot -PathType Container)) {
    New-Item -ItemType Directory -Path $InstallRoot | Out-Null
}
Assert-PathTreeNoReparse -BasePath $InstallRoot -TargetPath $InstallRoot
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

Write-Host 'Downloading and verifying the pinned V0.3 package manifest...'
$manifestUrl = "https://raw.githubusercontent.com/$Repository/$ManifestCommit/$ManifestPath"
$manifestBytes = Get-PinnedRawBytes $manifestUrl
if ((Get-GitBlobSha1 $manifestBytes) -cne $ManifestBlobSha) {
    throw 'Pinned V0.3 package manifest Git blob SHA mismatch.'
}
$manifest = [Text.Encoding]::UTF8.GetString($manifestBytes) | ConvertFrom-Json
if ($manifest.schema -cne 'lucid-snooker-v03-payload-v1' -or
    $manifest.version -cne '0.3.0' -or
    $manifest.repository -cne $Repository -or
    $manifest.payload_source_commit -cne $ExpectedPayloadCommit -or
    $manifest.files.Count -ne 15 -or
    $manifest.install_destination -cne '%LOCALAPPDATA%\LucidSnookerTestAgent\v0.3' -or
    $manifest.modifies_v01_monitor -ne $false -or
    $manifest.modifies_v02_installation -ne $false -or
    $manifest.modifies_startup_registry -ne $false -or
    $manifest.starts_agent -ne $false -or
    $manifest.creates_shortcut -cne $ShortcutName) {
    throw 'Pinned V0.3 package manifest identity or safety contract is invalid.'
}

$verifiedFiles = New-Object System.Collections.Generic.List[object]
$alreadyInstalled = $false
try {
    if (Test-Path -LiteralPath $VersionRoot -PathType Container) {
        Assert-PathTreeNoReparse -BasePath $InstallRoot -TargetPath $VersionRoot
        $receiptPath = Join-Path $VersionRoot 'v03-install-manifest.json'
        if (-not (Test-Path -LiteralPath $receiptPath -PathType Leaf)) {
            throw 'V0.3 directory exists without an install receipt. Refusing to overwrite it.'
        }
        $receipt = Get-Content -LiteralPath $receiptPath -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($receipt.schema -cne 'lucid-snooker-v03-install-v1' -or
            $receipt.version -cne '0.3.0' -or
            $receipt.payload_source_commit -cne $ExpectedPayloadCommit -or
            $receipt.payload_manifest_blob_sha -cne $ManifestBlobSha -or
            $receipt.verified_file_count -ne 15) {
            throw 'Existing V0.3 receipt does not match the pinned package. Refusing overwrite.'
        }

        foreach ($entry in $manifest.files) {
            $relative = Get-ManifestRelativePath ([string]$entry.path)
            $destination = Join-Path $VersionRoot ($relative.Replace('/', [IO.Path]::DirectorySeparatorChar))
            Assert-PathTreeNoReparse -BasePath $VersionRoot -TargetPath $destination
            if (-not (Test-Path -LiteralPath $destination -PathType Leaf)) {
                throw "An installed V0.3 file is missing: $relative"
            }
            $actual = Get-GitBlobSha1 ([IO.File]::ReadAllBytes($destination))
            if ($actual -cne [string]$entry.git_blob_sha) {
                throw "An installed V0.3 file failed pinned hash verification: $relative"
            }
            $verifiedFiles.Add([pscustomobject]@{ relative_path = $relative; git_blob_sha = $actual })
        }
        $alreadyInstalled = $true
        Write-Host 'Existing V0.3 installation verified; no payload files will be overwritten.'
    } else {
        $StagingRoot = Join-Path $InstallRoot ('v03-staging-' + [Guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Path $StagingRoot | Out-Null
        Assert-PathTreeNoReparse -BasePath $InstallRoot -TargetPath $StagingRoot
        $seenPaths = @{}
        $totalBytes = [int64]0
        foreach ($entry in $manifest.files) {
            $sourcePath = [string]$entry.path
            $relative = Get-ManifestRelativePath $sourcePath
            $expectedHash = [string]$entry.git_blob_sha
            if ($expectedHash -notmatch '^[0-9a-f]{40}$' -or $seenPaths.ContainsKey($relative)) {
                throw "Invalid or duplicate V0.3 payload entry: $relative"
            }
            $seenPaths[$relative] = $true

            $destination = [IO.Path]::GetFullPath((Join-Path $StagingRoot ($relative.Replace('/', [IO.Path]::DirectorySeparatorChar))))
            $stagingPrefix = [IO.Path]::GetFullPath($StagingRoot).TrimEnd('\') + '\'
            if (-not $destination.StartsWith($stagingPrefix, [StringComparison]::OrdinalIgnoreCase)) {
                throw "Payload path escaped the V0.3 staging folder: $relative"
            }
            $parent = Split-Path -Parent $destination
            if (-not (Test-Path -LiteralPath $parent -PathType Container)) {
                New-Item -ItemType Directory -Force -Path $parent | Out-Null
            }
            Assert-PathTreeNoReparse -BasePath $StagingRoot -TargetPath $parent
            if (Test-Path -LiteralPath $destination) { throw "Unexpected file already exists in the new staging folder: $relative" }

            $fileUrl = "https://raw.githubusercontent.com/$Repository/$ExpectedPayloadCommit/$sourcePath"
            $fileBytes = Get-PinnedRawBytes $fileUrl
            if ($fileBytes.Length -lt 1 -or $fileBytes.Length -gt 12000000) {
                throw "Payload file size is outside the permitted range: $relative"
            }
            $actualHash = Get-GitBlobSha1 $fileBytes
            if ($actualHash -cne $expectedHash) {
                throw "Payload Git blob SHA mismatch for $relative. Installation stopped."
            }
            $totalBytes += $fileBytes.Length
            if ($totalBytes -gt 50000000) { throw 'Total V0.3 package size exceeds the 50 MB limit.' }

            [IO.File]::WriteAllBytes($destination, $fileBytes)
            Assert-PathTreeNoReparse -BasePath $StagingRoot -TargetPath $destination
            if ($destination.EndsWith('.ps1', [StringComparison]::OrdinalIgnoreCase)) {
                $tokens = $null
                $parseErrors = $null
                [System.Management.Automation.Language.Parser]::ParseFile($destination, [ref]$tokens, [ref]$parseErrors) | Out-Null
                if ($parseErrors.Count -gt 0) { throw "PowerShell parser validation failed: $relative" }
            }
            Unblock-File -LiteralPath $destination -ErrorAction SilentlyContinue
            $verifiedFiles.Add([pscustomobject]@{
                relative_path = $relative
                git_blob_sha = $actualHash
                bytes = $fileBytes.Length
            })
        }
        if ($verifiedFiles.Count -ne 15) { throw 'V0.3 payload file count does not match the pinned manifest.' }

        $receipt = [ordered]@{
            schema = 'lucid-snooker-v03-install-v1'
            version = '0.3.0'
            repository = $Repository
            payload_source_commit = $ExpectedPayloadCommit
            payload_manifest_blob_sha = $ManifestBlobSha
            verified_file_count = $verifiedFiles.Count
            total_bytes = $totalBytes
            files = @($verifiedFiles.ToArray())
            installed_utc = [DateTime]::UtcNow.ToString('o')
            v01_monitor_modified = $false
            v02_installation_modified = $false
            startup_registry_modified = $false
            agent_started = $false
        }
        $receipt | ConvertTo-Json -Depth 7 | Set-Content -LiteralPath (Join-Path $StagingRoot 'v03-install-manifest.json') -Encoding UTF8
        Move-Item -LiteralPath $StagingRoot -Destination $VersionRoot
        $StagingRoot = $null
        Write-Host 'V03_INSTALL_OK: all 15 files were hash-verified and installed side-by-side.'
    }

    $controlScript = Join-Path $VersionRoot 'Lucid-TestAgentV03-Control.ps1'
    Assert-PathTreeNoReparse -BasePath $VersionRoot -TargetPath $controlScript
    $shortcutPath = Join-Path $DesktopPath $ShortcutName
    $wsh = New-Object -ComObject WScript.Shell
    if (Test-Path -LiteralPath $shortcutPath) {
        $existing = $wsh.CreateShortcut($shortcutPath)
        if ($existing.TargetPath -ine (Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe') -or
            $existing.Arguments -notlike ('*' + $controlScript + '*')) {
            throw "A different shortcut already uses $ShortcutName. Refusing to overwrite it."
        }
    }
    $shortcut = $wsh.CreateShortcut($shortcutPath)
    $shortcut.TargetPath = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $shortcut.Arguments = '-NoLogo -NoProfile -STA -ExecutionPolicy Bypass -File "' + $controlScript + '"'
    $shortcut.WorkingDirectory = $VersionRoot
    $shortcut.Description = 'Start or safely stop the Lucid Snooker V0.3 automatic visual test agent.'
    $shortcut.Save()

    Write-Host ''
    Write-Host 'Lucid Snooker 自动测试代理 V0.3 安装完成。'
    Write-Host ('桌面入口：' + $shortcutPath)
    Write-Host '没有修改 V0.1 监控器、V0.2 安装、启动注册表、正式游戏或 main 分支。'
    Write-Host '安装器不会自动启动代理；日常只需打开桌面入口，启动或安全关闭代理窗口。'
} catch {
    if ($StagingRoot -and (Test-Path -LiteralPath $StagingRoot)) {
        $full = [IO.Path]::GetFullPath($StagingRoot)
        $prefix = $InstallRoot.TrimEnd('\') + '\'
        if ($full.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase) -and
            (Split-Path -Leaf $full) -match '^v03-staging-[0-9a-f]{32}$') {
            Remove-Item -LiteralPath $full -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
    throw
}

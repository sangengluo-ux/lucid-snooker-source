#Requires -Version 5.1
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$RunDirectory
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$Repository = 'sangengluo-ux/lucid-snooker-source'
$Branch = 'automation/local-test-agent'
$RunRoot = [IO.Path]::GetFullPath('D:\Godot\test\LucidSnookerTestAgent\runs')
$RunPath = [IO.Path]::GetFullPath($RunDirectory)
$RunPrefix = $RunRoot.TrimEnd('\') + '\'
$ApiRoot = "https://api.github.com/repos/$Repository"
$UserAgent = 'LucidSnookerTestAgent/0.3'

function Assert-RunPath([string]$Path) {
    if (-not $Path.StartsWith($RunPrefix, [StringComparison]::OrdinalIgnoreCase)) {
        throw 'Upload source must be beneath the fixed agent-owned runs root.'
    }
    if (-not (Test-Path -LiteralPath $Path -PathType Container)) { throw 'Upload run directory does not exist.' }
    $cursor = $Path
    while ($cursor.StartsWith($RunPrefix, [StringComparison]::OrdinalIgnoreCase)) {
        $item = Get-Item -LiteralPath $cursor -Force
        if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
            throw "Upload source reparse point rejected: $cursor"
        }
        $parent = Split-Path -Parent $cursor
        if ([string]::IsNullOrWhiteSpace($parent) -or $parent -eq $cursor) { break }
        $cursor = $parent
    }
}

function Get-GitBlobSha1([byte[]]$Bytes) {
    $header = [Text.Encoding]::ASCII.GetBytes(('blob ' + $Bytes.Length + [char]0))
    $object = New-Object byte[] ($header.Length + $Bytes.Length)
    [Buffer]::BlockCopy($header, 0, $object, 0, $header.Length)
    [Buffer]::BlockCopy($Bytes, 0, $object, $header.Length, $Bytes.Length)
    $sha = [Security.Cryptography.SHA1]::Create()
    try { return ([BitConverter]::ToString($sha.ComputeHash($object))).Replace('-', '').ToLowerInvariant() }
    finally { $sha.Dispose() }
}

function Get-GitHubTokenFromCredentialManager {
    $git = Get-Command git.exe -ErrorAction SilentlyContinue
    if ($null -eq $git) { $git = Get-Command git -ErrorAction SilentlyContinue }
    if ($null -eq $git) { return $null }

    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $git.Source
    $psi.Arguments = 'credential fill'
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.RedirectStandardInput = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $process = New-Object System.Diagnostics.Process
    $process.StartInfo = $psi
    try {
        if (-not $process.Start()) { return $null }
        $stdoutTask = $process.StandardOutput.ReadToEndAsync()
        $stderrTask = $process.StandardError.ReadToEndAsync()
        $process.StandardInput.WriteLine('protocol=https')
        $process.StandardInput.WriteLine('host=github.com')
        $process.StandardInput.WriteLine('path=sangengluo-ux/lucid-snooker-source')
        $process.StandardInput.WriteLine('')
        $process.StandardInput.Close()
        if (-not $process.WaitForExit(30000)) {
            try { $process.Kill() } catch { }
            throw 'Git Credential Manager did not return credentials within 30 seconds.'
        }
        $output = $stdoutTask.Result
        $tokenLine = @($output -split '\r?\n' | Where-Object { $_ -like 'password=*' } | Select-Object -First 1)
        if ($tokenLine.Count -gt 0) {
            $token = $tokenLine[0].Substring('password='.Length).Trim()
            if (-not [string]::IsNullOrWhiteSpace($token)) { return $token }
        }
    } finally {
        $process.Dispose()
    }

    $gh = Get-Command gh.exe -ErrorAction SilentlyContinue
    if ($null -eq $gh) { $gh = Get-Command gh -ErrorAction SilentlyContinue }
    if ($null -ne $gh) {
        $psi2 = New-Object System.Diagnostics.ProcessStartInfo
        $psi2.FileName = $gh.Source
        $psi2.Arguments = 'auth token --hostname github.com'
        $psi2.UseShellExecute = $false
        $psi2.CreateNoWindow = $true
        $psi2.RedirectStandardOutput = $true
        $psi2.RedirectStandardError = $true
        $p2 = New-Object System.Diagnostics.Process
        $p2.StartInfo = $psi2
        try {
            if ($p2.Start()) {
                $outTask = $p2.StandardOutput.ReadToEndAsync()
                $errTask = $p2.StandardError.ReadToEndAsync()
                if ($p2.WaitForExit(15000) -and $p2.ExitCode -eq 0) {
                    $candidate = $outTask.Result.Trim()
                    if (-not [string]::IsNullOrWhiteSpace($candidate)) { return $candidate }
                } else {
                    try { $p2.Kill() } catch { }
                }
            }
        } finally { $p2.Dispose() }
    }
    return $null
}

function Invoke-GitHubApi {
    param(
        [string]$Method,
        [string]$Uri,
        [string]$Token,
        [object]$Body = $null
    )
    $headers = @{
        Authorization = 'Bearer ' + $Token
        Accept = 'application/vnd.github+json'
        'X-GitHub-Api-Version' = '2022-11-28'
        'User-Agent' = $UserAgent
    }
    if ($null -eq $Body) {
        return Invoke-RestMethod -Method $Method -Uri $Uri -Headers $headers -TimeoutSec 120
    }
    $json = $Body | ConvertTo-Json -Depth 12 -Compress
    return Invoke-RestMethod -Method $Method -Uri $Uri -Headers $headers -Body $json -ContentType 'application/json; charset=utf-8' -TimeoutSec 120
}

Assert-RunPath $RunPath
$taskId = Split-Path -Leaf $RunPath
if ($taskId -notmatch '^[a-z0-9][a-z0-9._-]{2,79}$') { throw 'Run directory is not a valid task ID.' }

$filesToUpload = @(
    [pscustomobject]@{ local = 'report/REPORT.md'; remote = "automation/local-agent/reports/$taskId/REPORT.md" },
    [pscustomobject]@{ local = 'report/report.json'; remote = "automation/local-agent/reports/$taskId/report.json" },
    [pscustomobject]@{ local = 'report/pixel-audit.json'; remote = "automation/local-agent/reports/$taskId/pixel-audit.json" },
    [pscustomobject]@{ local = 'report/evidence-bundle.zip'; remote = "automation/local-agent/reports/$taskId/evidence-bundle.zip" },
    [pscustomobject]@{ local = 'report/evidence-bundle/A-ball-contact-sheet.png'; remote = "automation/local-agent/reports/$taskId/A-ball-contact-sheet.png" },
    [pscustomobject]@{ local = 'report/evidence-bundle/B-ball-contact-sheet.png'; remote = "automation/local-agent/reports/$taskId/B-ball-contact-sheet.png" }
)
$preManifest = New-Object System.Collections.Generic.List[object]
foreach ($entry in $filesToUpload) {
    $path = Join-Path $RunPath ($entry.local.Replace('/', [IO.Path]::DirectorySeparatorChar))
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Required upload artifact is missing: $($entry.local)" }
    $item = Get-Item -LiteralPath $path -Force
    if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw "Upload file reparse point rejected: $($entry.local)" }
    if ($item.Length -le 0 -or $item.Length -gt 45000000) { throw "Upload file exceeds the 45 MB per-file limit: $($entry.local)" }
    $preManifest.Add([pscustomobject]@{
        path = $entry.remote
        bytes = [int64]$item.Length
        sha256 = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()
    })
}
$uploadManifestPath = Join-Path $RunPath 'report\upload-manifest.json'
$uploadManifest = [ordered]@{
    schema = 'lucid-snooker-upload-manifest-v1'
    task_id = $taskId
    repository = $Repository
    branch = $Branch
    created_utc = [DateTime]::UtcNow.ToString('o')
    files = $preManifest.ToArray()
}
$uploadManifest | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $uploadManifestPath -Encoding UTF8
$filesToUpload += [pscustomobject]@{ local = 'report/upload-manifest.json'; remote = "automation/local-agent/reports/$taskId/upload-manifest.json" }

$uploadList = New-Object System.Collections.Generic.List[object]
$totalBytes = [int64]0
foreach ($entry in $filesToUpload) {
    $path = Join-Path $RunPath ($entry.local.Replace('/', [IO.Path]::DirectorySeparatorChar))
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Required upload artifact is missing: $($entry.local)" }
    $item = Get-Item -LiteralPath $path -Force
    if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw "Upload file reparse point rejected: $($entry.local)" }
    if ($item.Length -le 0 -or $item.Length -gt 45000000) { throw "Upload file exceeds the 45 MB per-file limit: $($entry.local)" }
    $totalBytes += $item.Length
    $uploadList.Add([pscustomobject]@{
        local_path = $path
        local_relative = $entry.local
        remote_path = $entry.remote
        bytes = [int64]$item.Length
        sha256 = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()
    })
}
if ($totalBytes -gt 90000000) { throw 'Total upload exceeds the 90 MB safety cap.' }

$token = Get-GitHubTokenFromCredentialManager
if ([string]::IsNullOrWhiteSpace($token)) {
    throw 'GITHUB_AUTH_REQUIRED: No GitHub write credential was found in Windows Git Credential Manager or GitHub CLI. Authorize this PC once; no test evidence was uploaded.'
}

$repoInfo = Invoke-GitHubApi -Method Get -Uri $ApiRoot -Token $token
if ($repoInfo.full_name -cne $Repository) { throw 'Authenticated GitHub repository identity did not match the fixed repository.' }
Write-Output 'GITHUB_UPLOAD_AUTH_OK'

$blobEntries = New-Object System.Collections.Generic.List[object]
foreach ($entry in $uploadList) {
    $bytes = [IO.File]::ReadAllBytes($entry.local_path)
    $body = @{
        content = [Convert]::ToBase64String($bytes)
        encoding = 'base64'
    }
    $expectedGitBlob = Get-GitBlobSha1 $bytes
    $blob = Invoke-GitHubApi -Method Post -Uri ($ApiRoot + '/git/blobs') -Token $token -Body $body
    if ([string]$blob.sha -notmatch '^[0-9a-f]{40}$' -or [string]$blob.sha -cne $expectedGitBlob) {
        throw "GitHub Git-blob read-after-write verification failed for $($entry.local_relative)."
    }
    $blobEntries.Add([pscustomobject]@{
        path = $entry.remote_path
        mode = '100644'
        type = 'blob'
        sha = [string]$blob.sha
    })
    Write-Output ("GITHUB_BLOB_UPLOADED path={0} bytes={1} sha256={2}" -f $entry.remote_path, $entry.bytes, $entry.sha256)
}

$committed = $false
$commitSha = $null
for ($attempt = 1; $attempt -le 3; $attempt++) {
    $branchInfo = Invoke-GitHubApi -Method Get -Uri ($ApiRoot + '/branches/' + [Uri]::EscapeDataString($Branch)) -Token $token
    $parentSha = [string]$branchInfo.commit.sha
    $baseTreeSha = [string]$branchInfo.commit.commit.tree.sha
    if ($parentSha -notmatch '^[0-9a-f]{40}$' -or $baseTreeSha -notmatch '^[0-9a-f]{40}$') {
        throw 'GitHub returned invalid branch commit/tree metadata.'
    }

    $treeBody = @{
        base_tree = $baseTreeSha
        tree = @($blobEntries.ToArray())
    }
    $tree = Invoke-GitHubApi -Method Post -Uri ($ApiRoot + '/git/trees') -Token $token -Body $treeBody
    if ([string]$tree.sha -notmatch '^[0-9a-f]{40}$') { throw 'GitHub did not return a valid evidence tree SHA.' }

    $commitBody = @{
        message = "Upload automated visual test evidence: $taskId"
        tree = [string]$tree.sha
        parents = @($parentSha)
    }
    $commit = Invoke-GitHubApi -Method Post -Uri ($ApiRoot + '/git/commits') -Token $token -Body $commitBody
    if ([string]$commit.sha -notmatch '^[0-9a-f]{40}$') { throw 'GitHub did not return a valid evidence commit SHA.' }

    try {
        $refBody = @{ sha = [string]$commit.sha; force = $false }
        $null = Invoke-GitHubApi -Method Patch -Uri ($ApiRoot + '/git/refs/heads/' + $Branch) -Token $token -Body $refBody
        $committed = $true
        $commitSha = [string]$commit.sha
        break
    } catch {
        if ($attempt -eq 3) { throw 'GitHub evidence commit was created but branch update failed after three non-destructive retries.' }
        Start-Sleep -Seconds (2 * $attempt)
    }
}
if (-not $committed) { throw 'GitHub evidence branch update did not complete.' }

$verify = Invoke-GitHubApi -Method Get -Uri ($ApiRoot + '/contents/automation/local-agent/reports/' + $taskId + '/report.json?ref=' + [Uri]::EscapeDataString($Branch)) -Token $token
$expectedReportBlob = [string](($blobEntries | Where-Object { $_.path -eq "automation/local-agent/reports/$taskId/report.json" } | Select-Object -First 1).sha)
if ([string]$verify.sha -cne $expectedReportBlob) { throw 'GitHub read-back verification of report.json did not match the uploaded Git blob.' }
$zipBlob = [string](($blobEntries | Where-Object { $_.path -eq "automation/local-agent/reports/$taskId/evidence-bundle.zip" } | Select-Object -First 1).sha)
$zipReadBack = Invoke-GitHubApi -Method Get -Uri ($ApiRoot + '/git/blobs/' + $zipBlob) -Token $token
if ([string]$zipReadBack.sha -cne $zipBlob) { throw 'GitHub read-back verification of evidence-bundle.zip failed.' }

Write-Output 'GITHUB_EVIDENCE_UPLOAD_OK'
Write-Output "GITHUB_EVIDENCE_COMMIT=$commitSha"
Write-Output "GITHUB_EVIDENCE_PATH=automation/local-agent/reports/$taskId"
Write-Output "GITHUB_EVIDENCE_FILES=$($uploadList.Count)"
Write-Output "GITHUB_EVIDENCE_TOTAL_BYTES=$totalBytes"
 -or [string]$blob.sha -cne $expectedGitBlob) {
        throw "GitHub Git-blob read-after-write verification failed for $($entry.local_relative)."
    }
    $blobEntries.Add([pscustomobject]@{
        path = $entry.remote_path
        mode = '100644'
        type = 'blob'
        sha = [string]$blob.sha
    })
    Write-Output ("GITHUB_BLOB_UPLOADED path={0} bytes={1} sha256={2}" -f $entry.remote_path, $entry.bytes, $entry.sha256)
}

$committed = $false
$commitSha = $null
for ($attempt = 1; $attempt -le 3; $attempt++) {
    $branchInfo = Invoke-GitHubApi -Method Get -Uri ($ApiRoot + '/branches/' + [Uri]::EscapeDataString($Branch)) -Token $token
    $parentSha = [string]$branchInfo.commit.sha
    $baseTreeSha = [string]$branchInfo.commit.commit.tree.sha
    if ($parentSha -notmatch '^[0-9a-f]{40}$' -or $baseTreeSha -notmatch '^[0-9a-f]{40}$') {
        throw 'GitHub returned invalid branch commit/tree metadata.'
    }

    $treeBody = @{
        base_tree = $baseTreeSha
        tree = @($blobEntries.ToArray())
    }
    $tree = Invoke-GitHubApi -Method Post -Uri ($ApiRoot + '/git/trees') -Token $token -Body $treeBody
    if ([string]$tree.sha -notmatch '^[0-9a-f]{40}$') { throw 'GitHub did not return a valid evidence tree SHA.' }

    $commitBody = @{
        message = "Upload automated visual test evidence: $taskId"
        tree = [string]$tree.sha
        parents = @($parentSha)
    }
    $commit = Invoke-GitHubApi -Method Post -Uri ($ApiRoot + '/git/commits') -Token $token -Body $commitBody
    if ([string]$commit.sha -notmatch '^[0-9a-f]{40}$') { throw 'GitHub did not return a valid evidence commit SHA.' }

    try {
        $refBody = @{ sha = [string]$commit.sha; force = $false }
        $null = Invoke-GitHubApi -Method Patch -Uri ($ApiRoot + '/git/refs/heads/' + [Uri]::EscapeDataString($Branch)) -Token $token -Body $refBody
        $committed = $true
        $commitSha = [string]$commit.sha
        break
    } catch {
        if ($attempt -eq 3) { throw 'GitHub evidence commit was created but branch update failed after three non-destructive retries.' }
        Start-Sleep -Seconds (2 * $attempt)
    }
}
if (-not $committed) { throw 'GitHub evidence branch update did not complete.' }

$verify = Invoke-GitHubApi -Method Get -Uri ($ApiRoot + '/contents/automation/local-agent/reports/' + $taskId + '/report.json?ref=' + [Uri]::EscapeDataString($Branch)) -Token $token
if ([string]$verify.sha -notmatch '^[0-9a-f]{40}$') { throw 'GitHub read-back verification of report.json failed.' }

Write-Output 'GITHUB_EVIDENCE_UPLOAD_OK'
Write-Output "GITHUB_EVIDENCE_COMMIT=$commitSha"
Write-Output "GITHUB_EVIDENCE_PATH=automation/local-agent/reports/$taskId"
Write-Output "GITHUB_EVIDENCE_FILES=$($uploadList.Count)"
Write-Output "GITHUB_EVIDENCE_TOTAL_BYTES=$totalBytes"

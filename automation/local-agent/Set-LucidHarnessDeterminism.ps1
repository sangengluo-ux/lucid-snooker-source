[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$StageRoot
)

$ErrorActionPreference = 'Stop'

function Get-GitBlobSha1FromBytes([byte[]]$Bytes) {
    $header = [Text.Encoding]::ASCII.GetBytes(('blob ' + $Bytes.Length + [char]0))
    $gitObject = New-Object byte[] ($header.Length + $Bytes.Length)
    [Buffer]::BlockCopy($header, 0, $gitObject, 0, $header.Length)
    [Buffer]::BlockCopy($Bytes, 0, $gitObject, $header.Length, $Bytes.Length)
    $sha1 = [Security.Cryptography.SHA1]::Create()
    try { return ([BitConverter]::ToString($sha1.ComputeHash($gitObject))).Replace('-', '').ToLowerInvariant() }
    finally { $sha1.Dispose() }
}
$OwnedRoot = [IO.Path]::GetFullPath('D:\Godot\test\LucidSnookerTestAgent\runs')
$ResolvedRoot = [IO.Path]::GetFullPath($StageRoot)
$prefix = $OwnedRoot.TrimEnd('\') + '\'
if (-not (Test-Path -LiteralPath $OwnedRoot -PathType Container)) { throw 'Agent-owned runs root does not exist.' }
$ownedItem = Get-Item -LiteralPath $OwnedRoot -Force
if (($ownedItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw 'Agent-owned runs root reparse point rejected.' }
if (-not $ResolvedRoot.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)) {
    throw 'StageRoot must be a child of the fixed agent-owned runs directory.'
}
if (-not (Test-Path -LiteralPath $ResolvedRoot -PathType Container)) {
    throw 'StageRoot does not exist.'
}

# Reject reparse points in every path component between the owned root and stage root.
$cursor = $ResolvedRoot
while ($cursor.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)) {
    $item = Get-Item -LiteralPath $cursor -Force
    if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
        throw "Reparse point rejected: $cursor"
    }
    $parent = Split-Path -Parent $cursor
    if ([string]::IsNullOrWhiteSpace($parent) -or $parent -eq $cursor) { break }
    $cursor = $parent
}
$shaderPath = Join-Path $ResolvedRoot 'audience_live.gdshader'
if (-not (Test-Path -LiteralPath $shaderPath -PathType Leaf)) {
    throw 'Expected staged audience_live.gdshader was not found.'
}
$shaderItem = Get-Item -LiteralPath $shaderPath -Force
if (($shaderItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
    throw 'Shader file reparse point rejected.'
}

$shaderOriginalBytes = [IO.File]::ReadAllBytes($shaderPath)
$shaderGitBlobSha = Get-GitBlobSha1FromBytes -Bytes $shaderOriginalBytes
$source = [IO.File]::ReadAllText($shaderPath)
if ($source -match '\bharness_time\b') {
    throw 'Harness time pin appears to have already been applied; refusing a second patch.'
}
$matches = [regex]::Matches($source, '\bTIME\b')
if ($matches.Count -lt 1) {
    throw 'Expected Godot TIME tokens were not found; source differs from the audited shader.'
}
$originalHash = (Get-FileHash -LiteralPath $shaderPath -Algorithm SHA256).Hash.ToLowerInvariant()
$patched = [regex]::Replace($source, '\bTIME\b', '0.0')
[IO.File]::WriteAllText($shaderPath, $patched, (New-Object Text.UTF8Encoding($false)))
$patchedHash = (Get-FileHash -LiteralPath $shaderPath -Algorithm SHA256).Hash.ToLowerInvariant()

$arenaPath = Join-Path $ResolvedRoot 'arena.gd'
if (-not (Test-Path -LiteralPath $arenaPath -PathType Leaf)) {
    throw 'Expected staged arena.gd was not found.'
}
$arenaItem = Get-Item -LiteralPath $arenaPath -Force
if (($arenaItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
    throw 'Arena script reparse point rejected.'
}
$arenaOriginalBytes = [IO.File]::ReadAllBytes($arenaPath)
$arenaGitBlobSha = Get-GitBlobSha1FromBytes -Bytes $arenaOriginalBytes
$arenaSource = [IO.File]::ReadAllText($arenaPath)
$arenaPattern = '(?s)func _process\(delta: float\) -> void\s*:\s*_clear_sightline\(\).*?(?=\r?\nfunc _perimeter\()'
$arenaMatches = [regex]::Matches($arenaSource, $arenaPattern)
if ($arenaMatches.Count -ne 1) {
    throw "Expected exactly one audited arena _process block; found $($arenaMatches.Count)."
}
$arenaHash = (Get-FileHash -LiteralPath $arenaPath -Algorithm SHA256).Hash.ToLowerInvariant()
$arenaReplacement = @(
    'func _process(delta: float) -> void :'
    "`t_clear_sightline()"
    "`tfor mat in walls:"
    "`t`tmat.set_shader_parameter(`"blend`", 1.0)"
    ''
) -join [Environment]::NewLine
$arenaPatched = [regex]::Replace($arenaSource, $arenaPattern, [System.Text.RegularExpressions.MatchEvaluator]{ param($m) $arenaReplacement }, 1)
[IO.File]::WriteAllText($arenaPath, $arenaPatched, (New-Object Text.UTF8Encoding($false)))
$arenaPatchedHash = (Get-FileHash -LiteralPath $arenaPath -Algorithm SHA256).Hash.ToLowerInvariant()

$record = [ordered]@{
    schema = 'lucid-harness-determinism-patch-v2'
    patches = @(
        [ordered]@{
            file = 'audience_live.gdshader'
            operation = 'replace Godot TIME tokens with constant 0.0'
            replacements = $matches.Count
            original_sha256 = $originalHash
            original_git_blob_sha = $shaderGitBlobSha
            patched_sha256 = $patchedHash
        },
        [ordered]@{
            file = 'arena.gd'
            operation = 'retain sightline update; freeze animated poster transition at blend 1.0'
            replacements = $arenaMatches.Count
            original_sha256 = $arenaHash
            original_git_blob_sha = $arenaGitBlobSha
            patched_sha256 = $arenaPatchedHash
        }
    )
    scope = 'test-copy-only'
    production_source_modified = $false
    created_utc = [DateTime]::UtcNow.ToString('o')
}
$recordPath = Join-Path $ResolvedRoot 'harness-determinism-patch.json'
$record | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $recordPath -Encoding UTF8
Write-Output "HARNESS_SHADER_TIME_PIN_OK replacements=$($matches.Count)"
Write-Output 'HARNESS_ARENA_POSTER_FREEZE_OK'
Write-Output "PATCH_RECORD=$recordPath"

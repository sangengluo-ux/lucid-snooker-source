[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$StageRoot
)

$ErrorActionPreference = 'Stop'
$OwnedRoot = [IO.Path]::GetFullPath('D:\Godot\test\LucidSnookerTestAgent\runs')
$ResolvedRoot = [IO.Path]::GetFullPath($StageRoot)
$prefix = $OwnedRoot.TrimEnd('\') + '\'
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

$record = [ordered]@{
    schema = 'lucid-harness-determinism-patch-v1'
    patch = 'audience_live.gdshader: Godot TIME replaced by constant 0.0'
    replacements = $matches.Count
    original_sha256 = $originalHash
    patched_sha256 = $patchedHash
    scope = 'test-copy-only'
    production_source_modified = $false
    created_utc = [DateTime]::UtcNow.ToString('o')
}
$recordPath = Join-Path $ResolvedRoot 'harness-determinism-patch.json'
$record | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $recordPath -Encoding UTF8
Write-Output "HARNESS_SHADER_TIME_PIN_OK replacements=$($matches.Count)"
Write-Output "PATCH_RECORD=$recordPath"

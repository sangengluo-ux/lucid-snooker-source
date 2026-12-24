param(
  [Parameter(Mandatory = $true)][string]$Root,
  [string]$PckPath = ''
)

$ErrorActionPreference = 'Stop'
$scriptRel = '.github\scripts\check_brand.ps1'
$skipTopDirs = @('.git', '.godot', '.autoconverted', 'build', 'addons', 'external-assets', 'brand-assets', 'brand-backups', 'code-backups')
$textExts = @('.gd', '.tscn', '.tres', '.cfg', '.json', '.txt', '.md', '.csv', '.godot', '.gdshader', '.shader', '.ps1', '.yml', '.yaml')
$rx = [regex]::new('(莫里斯|莫里丝|墨里斯|Moleis|\bMLS\b)', [Text.RegularExpressions.RegexOptions]::IgnoreCase)

$hits = New-Object System.Collections.Generic.List[string]
$rootFull = [IO.Path]::GetFullPath($Root).TrimEnd('\') + '\'
$files = Get-ChildItem -LiteralPath $Root -Recurse -File -Force | Where-Object {
  $rel = $_.FullName.Substring($rootFull.Length)
  $top = ($rel -split '[\\/]')[0]
  if ($skipTopDirs -contains $top) { return $false }
  if ($rel -eq $scriptRel) { return $false }
  if ($textExts -contains $_.Extension.ToLowerInvariant()) { return $true }
  return $false
}

foreach ($f in $files) {
  $rel = $f.FullName.Substring($rootFull.Length)
  if ($rx.IsMatch($rel)) { $hits.Add("$rel :: filename") }
  $content = [IO.File]::ReadAllText($f.FullName)
  foreach ($m in $rx.Matches($content)) {
    $hits.Add("$rel :: $($m.Value)")
  }
}

if ($hits.Count -gt 0) {
  $hits | Select-Object -First 40 | ForEach-Object { Write-Host "OLD_BRAND $_" }
  throw "Found $($hits.Count) old-brand occurrence(s) in source text files."
}
Write-Host 'BRAND_AUDIT_SOURCE_OK'

if (-not [string]::IsNullOrWhiteSpace($PckPath)) {
  if (-not (Test-Path -LiteralPath $PckPath)) { throw "PCK not found: $PckPath" }
  $data = [IO.File]::ReadAllBytes($PckPath)
  $latin1 = [Text.Encoding]::GetEncoding(28591)
  $s = $latin1.GetString($data)
  $longTokens = @('莫里斯', '莫里丝', '墨里斯', 'Moleis', 'MOLEIS', 'mOLEIS')
  $pckHits = 0
  foreach ($tok in $longTokens) {
    foreach ($bytes in @([Text.Encoding]::UTF8.GetBytes($tok), [Text.Encoding]::Unicode.GetBytes($tok))) {
      $needle = $latin1.GetString($bytes)
      if ($s.IndexOf($needle, [StringComparison]::Ordinal) -ge 0) {
        Write-Host "OLD_BRAND_PCK token=$tok"
        $pckHits++
      }
    }
  }
  if ($pckHits -gt 0) { throw "Found $pckHits old-brand occurrence(s) in PCK." }
  Write-Host 'BRAND_AUDIT_PCK_OK'
}
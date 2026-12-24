param(
  [Parameter(Mandatory = $true)][string]$Repo,
  [Parameter(Mandatory = $true)][string]$Token,
  [Parameter(Mandatory = $true)][string]$Tag,
  [Parameter(Mandatory = $true)][string]$Version,
  [Parameter(Mandatory = $true)][string]$ManifestPath,
  [Parameter(Mandatory = $true)][string[]]$AssetPaths
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Net.Http

if ([string]::IsNullOrWhiteSpace($Token)) { throw 'UPDATE_REPO_TOKEN is empty' }
if (-not (Test-Path -LiteralPath $ManifestPath)) { throw "Manifest not found: $ManifestPath" }
foreach ($p in $AssetPaths) {
  if (-not (Test-Path -LiteralPath $p)) { throw "Asset not found: $p" }
}

$headers = @{
  Authorization = "Bearer $Token"
  Accept = 'application/vnd.github+json'
  'User-Agent' = 'LucidSnooker-CI'
  'X-GitHub-Api-Version' = '2022-11-28'
}
$api = "https://api.github.com/repos/$Repo"
$name = "露西德斯诺克 v$Version"
$manifest = Get-Content -LiteralPath $ManifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
$body = [string]$manifest.notes

$release = $null
try {
  $release = Invoke-RestMethod -Uri "$api/releases/tags/$Tag" -Headers $headers -Method Get
  Write-Output "RELEASE_EXISTS id=$($release.id) draft=$($release.draft)"
} catch {
  $status = $null
  if ($_.Exception.Response) { $status = [int]$_.Exception.Response.StatusCode }
  if ($status -ne 404) { throw }
}

if ($null -eq $release) {
  $payload = @{
    tag_name = $Tag
    target_commitish = 'main'
    name = $name
    body = $body
    draft = $true
    prerelease = $false
  } | ConvertTo-Json -Depth 5
  $release = Invoke-RestMethod -Uri "$api/releases" -Headers $headers -Method Post -Body $payload -ContentType 'application/json; charset=utf-8'
  Write-Output "RELEASE_CREATED_DRAFT id=$($release.id) tag=$Tag"
} else {
  $patch = @{ name = $name; body = $body } | ConvertTo-Json -Depth 5
  $release = Invoke-RestMethod -Uri "$api/releases/$($release.id)" -Headers $headers -Method Patch -Body $patch -ContentType 'application/json; charset=utf-8'
  Write-Output "RELEASE_PREPARING id=$($release.id)"
}

function Remove-RemoteAsset([string]$AssetName) {
  $existing = @()
  try { $existing = Invoke-RestMethod -Uri "$api/releases/$($release.id)/assets" -Headers $headers -Method Get } catch {}
  foreach ($a in $existing) {
    if ($a.name -eq $AssetName) {
      Invoke-RestMethod -Uri "$api/releases/assets/$($a.id)" -Headers $headers -Method Delete | Out-Null
      Write-Output "ASSET_REMOVED $AssetName"
    }
  }
}

function Upload-Asset([string]$FilePath, [string]$AssetName) {
  Remove-RemoteAsset $AssetName
  $uploadUrl = "https://uploads.github.com/repos/$Repo/releases/$($release.id)/assets?name=$([uri]::EscapeDataString($AssetName))"
  $size = (Get-Item -LiteralPath $FilePath).Length
  Write-Output "ASSET_UPLOAD_START $AssetName bytes=$size"
  $client = New-Object System.Net.Http.HttpClient
  $client.Timeout = [TimeSpan]::FromHours(1)
  $client.DefaultRequestHeaders.Authorization = New-Object System.Net.Http.Headers.AuthenticationHeaderValue('Bearer', $Token)
  $client.DefaultRequestHeaders.UserAgent.ParseAdd('LucidSnooker-CI')
  $client.DefaultRequestHeaders.Accept.ParseAdd('application/vnd.github+json')
  $stream = [System.IO.File]::OpenRead($FilePath)
  $content = New-Object System.Net.Http.StreamContent($stream)
  $content.Headers.ContentType = New-Object System.Net.Http.Headers.MediaTypeHeaderValue('application/octet-stream')
  try {
    $resp = $client.PostAsync($uploadUrl, $content).GetAwaiter().GetResult()
    $text = $resp.Content.ReadAsStringAsync().GetAwaiter().GetResult()
    if (-not $resp.IsSuccessStatusCode) { throw "upload failed HTTP $([int]$resp.StatusCode): $text" }
    Write-Output "ASSET_UPLOADED $AssetName"
  } finally {
    $stream.Dispose()
    $content.Dispose()
    $client.Dispose()
  }
}

# Upload binary assets first, then version.json last so a running game never sees a manifest
# pointing at a PCK that has not finished uploading yet.
foreach ($p in $AssetPaths) {
  Upload-Asset $p (Split-Path -Leaf $p)
}
Upload-Asset $ManifestPath 'version.json'

$finalPayload = @{
  name = $name
  body = $body
  draft = $false
  prerelease = $false
  make_latest = 'true'
} | ConvertTo-Json -Depth 5
$final = Invoke-RestMethod -Uri "$api/releases/$($release.id)" -Headers $headers -Method Patch -Body $finalPayload -ContentType 'application/json; charset=utf-8'
$assetNames = (@($final.assets) | ForEach-Object { $_.name }) -join ','
Write-Output "RELEASE_DONE id=$($final.id) tag=$($final.tag_name) draft=$($final.draft) prerelease=$($final.prerelease) assets=$assetNames"
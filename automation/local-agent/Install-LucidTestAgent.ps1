#Requires -Version 5.1
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

# This installer must run as the ordinary interactive user, never elevated.
$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($identity)
if ($principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Run this installer in normal Windows PowerShell, not as Administrator.'
}
if ([string]::IsNullOrWhiteSpace($env:LOCALAPPDATA)) { throw 'LOCALAPPDATA is unavailable.' }

$InstallRoot = Join-Path $env:LOCALAPPDATA 'LucidSnookerTestAgent'
$AgentPath = Join-Path $InstallRoot 'Lucid-TestAgent.ps1'
$RunKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
$RunValueName = 'LucidSnookerTestAgent'

# Pinned immutable commit and expected Git blob SHA for the monitor-only agent.
$AgentCommit = '0079a490cef6bdeefbd2e466cf6a3c9476239a16'
$ExpectedBlobSha = 'c14bcaa3312dfc171b30925d5c9bc2a58f1861ea'
$RawUrl = "https://raw.githubusercontent.com/sangengluo-ux/lucid-snooker-source/$AgentCommit/automation/local-agent/Lucid-TestAgent.ps1"

$existing = $null
$runValueProperty = $null
if (Test-Path -LiteralPath $RunKey) {
    $runProperties = Get-ItemProperty -Path $RunKey
    $runValueProperty = $runProperties.PSObject.Properties[$RunValueName]
    if ($null -ne $runValueProperty) { $existing = [string]$runValueProperty.Value }
}
if ($existing -and $existing -notlike ('*' + $AgentPath + '*')) {
    throw "A different startup command already uses $RunValueName. No registry value was overwritten."
}

[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
New-Item -ItemType Directory -Force -Path $InstallRoot, (Join-Path $InstallRoot 'inbox') | Out-Null

Write-Host 'Retrieving the reviewed agent from its pinned raw Git commit...'
# Use raw.githubusercontent.com to avoid the unauthenticated GitHub REST API rate limit.
# Read bytes directly so the Git object hash is verified against the exact downloaded payload.
$request = [Net.HttpWebRequest]::Create($RawUrl)
$request.Method = 'GET'
$request.UserAgent = 'LucidSnookerTestAgent-Installer/0.1'
$request.Timeout = 30000
$response = $null
$memory = New-Object IO.MemoryStream
try {
    $response = $request.GetResponse()
    if ([int]$response.StatusCode -ne 200) { throw "Agent download failed: HTTP $([int]$response.StatusCode)" }
    $response.GetResponseStream().CopyTo($memory)
    $bytes = $memory.ToArray()
} finally {
    if ($response) { $response.Close() }
    $memory.Dispose()
}
if ($bytes.Length -lt 1000 -or $bytes.Length -gt 200000) {
    throw 'Downloaded agent size is outside the expected range. Installation stopped.'
}

# Git blob SHA-1 = SHA1(UTF8("blob <length>\\0") + exact file bytes).
$header = [Text.Encoding]::ASCII.GetBytes(('blob ' + $bytes.Length + [char]0))
$gitObject = New-Object byte[] ($header.Length + $bytes.Length)
[Buffer]::BlockCopy($header, 0, $gitObject, 0, $header.Length)
[Buffer]::BlockCopy($bytes, 0, $gitObject, $header.Length, $bytes.Length)
$sha1 = [Security.Cryptography.SHA1]::Create()
try {
    $actualBlobSha = ([BitConverter]::ToString($sha1.ComputeHash($gitObject))).Replace('-', '').ToLowerInvariant()
} finally {
    $sha1.Dispose()
}
if ($actualBlobSha -ne $ExpectedBlobSha) {
    throw "Downloaded agent SHA mismatch. expected=$ExpectedBlobSha actual=$actualBlobSha. Installation stopped."
}

$agentText = [Text.Encoding]::UTF8.GetString($bytes)
if ($agentText -notmatch 'Lucid Snooker Test Agent' -or
    $agentText -notmatch 'TASK_NOT_EXECUTED' -or
    $agentText -match 'Invoke-Expression|ScriptBlock::Create|Start-Process.*https?://') {
    throw 'Agent safety-marker validation failed. Installation stopped.'
}
[IO.File]::WriteAllBytes($AgentPath, $bytes)
Unblock-File -LiteralPath $AgentPath -ErrorAction SilentlyContinue

$powerShellExe = Join-Path $PSHOME 'powershell.exe'
$runCommand = '"' + $powerShellExe + '" -NoLogo -NoProfile -WindowStyle Hidden -ExecutionPolicy RemoteSigned -File "' + $AgentPath + '"'
New-Item -Path $RunKey -Force | Out-Null
if ($null -eq $runValueProperty) {
    New-ItemProperty -Path $RunKey -Name $RunValueName -Value $runCommand -PropertyType String -Force | Out-Null
} else {
    Set-ItemProperty -Path $RunKey -Name $RunValueName -Value $runCommand
}

$log = Join-Path $InstallRoot 'install.log'
Add-Content -LiteralPath $log -Value ('{0} INSTALLED version=0.1 mode=MONITOR_ONLY agent_blob={1}' -f [DateTime]::UtcNow.ToString('o'), $ExpectedBlobSha) -Encoding UTF8

Write-Host ''
Write-Host 'Lucid Snooker Test Agent v0.1 installed for the current Windows user.'
Write-Host 'Startup: current-user logon entry only. No administrator rights or Windows service.'
Write-Host 'Mode: MONITOR ONLY. It records valid task manifests but never runs them.'
Write-Host ('Install folder: ' + $InstallRoot)
Write-Host 'The monitor will start now and on future sign-ins.'
$startArgs = @('-NoLogo','-NoProfile','-WindowStyle','Hidden','-ExecutionPolicy','RemoteSigned','-File',('"' + $AgentPath + '"'))
Start-Process -FilePath $powerShellExe -ArgumentList $startArgs

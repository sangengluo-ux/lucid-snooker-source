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
$ApiUrl = 'https://api.github.com/repos/sangengluo-ux/lucid-snooker-source/contents/automation/local-agent/Lucid-TestAgent.ps1?ref=' + $AgentCommit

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

Write-Host 'Retrieving the reviewed agent from its pinned Git commit...'
$apiFile = Invoke-RestMethod -Uri $ApiUrl -Method Get -Headers @{
    Accept = 'application/vnd.github+json'
    'User-Agent' = 'LucidSnookerTestAgent-Installer/0.1'
} -TimeoutSec 30

if ([string]$apiFile.sha -ne $ExpectedBlobSha) {
    throw 'The downloaded agent blob SHA does not match the reviewed version. Installation stopped.'
}
if ([string]$apiFile.encoding -ne 'base64' -or [string]$apiFile.type -ne 'file') {
    throw 'GitHub did not return the expected base64 file object. Installation stopped.'
}

$bytes = [Convert]::FromBase64String(([string]$apiFile.content -replace '\s', ''))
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

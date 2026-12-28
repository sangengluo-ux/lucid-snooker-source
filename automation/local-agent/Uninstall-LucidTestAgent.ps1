#Requires -Version 5.1
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$InstallRoot = Join-Path $env:LOCALAPPDATA 'LucidSnookerTestAgent'
$AgentPath = Join-Path $InstallRoot 'Lucid-TestAgent.ps1'
$RunKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
$RunValueName = 'LucidSnookerTestAgent'

$value = (Get-ItemProperty -Path $RunKey -Name $RunValueName -ErrorAction SilentlyContinue).$RunValueName
if ($value) {
    if ($value -notlike ('*' + $AgentPath + '*')) {
        throw 'Startup registry value does not point to this agent. Refusing to remove an unrelated value.'
    }
    Remove-ItemProperty -Path $RunKey -Name $RunValueName
}

if (Test-Path -LiteralPath $InstallRoot -PathType Container) {
    # Ask the monitor to exit cleanly.
    $stopFile = Join-Path $InstallRoot 'stop.request'
    Set-Content -LiteralPath $stopFile -Value 'stop' -Encoding ASCII
    Start-Sleep -Seconds 12

    # Stop only PowerShell processes whose command line includes this exact installed script.
    try {
        $escaped = [regex]::Escape($AgentPath)
        Get-CimInstance -ClassName Win32_Process -ErrorAction SilentlyContinue |
            Where-Object {
                $_.ProcessId -ne $PID -and
                $_.Name -match '^(powershell|pwsh)\.exe$' -and
                $_.CommandLine -and
                $_.CommandLine -match $escaped
            } |
            ForEach-Object {
                Stop-Process -Id ([int]$_.ProcessId) -Force -ErrorAction SilentlyContinue
            }
    } catch { }

    Remove-Item -LiteralPath $InstallRoot -Recurse -Force
}
Write-Host 'Lucid Snooker Test Agent removed for the current Windows user.'
Write-Host 'No game files, EOS files, updater files, or formal installation paths were modified.'

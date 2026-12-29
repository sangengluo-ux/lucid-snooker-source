#Requires -Version 5.1
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

if ([string]::IsNullOrWhiteSpace($env:LOCALAPPDATA)) {
    throw 'LOCALAPPDATA is unavailable.'
}
$AgentRoot = [IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'LucidSnookerTestAgent'))
if (-not (Test-Path -LiteralPath $AgentRoot -PathType Container)) {
    throw 'Lucid Snooker Test Agent is not installed for this Windows user.'
}
$rootItem = Get-Item -LiteralPath $AgentRoot -Force
if (($rootItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
    throw 'Agent folder reparse point rejected.'
}
$LogPath = Join-Path $AgentRoot 'agent.log'

function Get-ControlMarkerPath([string]$Name) {
    if ($Name -notin @('pause.request', 'stop-run.request', 'stop.request')) {
        throw "Unsupported control marker: $Name"
    }
    $path = [IO.Path]::GetFullPath((Join-Path $AgentRoot $Name))
    $prefix = $AgentRoot.TrimEnd('\') + '\'
    if (-not $path.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)) {
        throw 'Control marker path escaped the fixed agent root.'
    }
    return $path
}

function Assert-ControlMarkerIsSafe([string]$Path) {
    if (Test-Path -LiteralPath $Path) {
        $item = Get-Item -LiteralPath $Path -Force
        if ($item.PSIsContainer -or
            ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
            throw 'Refusing to modify a directory or reparse-point control marker.'
        }
    }
}

function Set-ControlMarker([string]$Name, [string]$Value) {
    $path = Get-ControlMarkerPath $Name
    Assert-ControlMarkerIsSafe $path
    Set-Content -LiteralPath $path -Value $Value -Encoding ASCII
}

function Remove-ControlMarker([string]$Name) {
    $path = Get-ControlMarkerPath $Name
    Assert-ControlMarkerIsSafe $path
    if (Test-Path -LiteralPath $path -PathType Leaf) {
        Remove-Item -LiteralPath $path -Force
    }
}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$form = New-Object System.Windows.Forms.Form
$form.Text = 'Lucid Snooker — 自动测试控制台'
$form.StartPosition = 'CenterScreen'
$form.Size = New-Object System.Drawing.Size(700, 500)
$form.MinimumSize = New-Object System.Drawing.Size(700, 500)
$form.MaximizeBox = $false
$form.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 9)

$header = New-Object System.Windows.Forms.Label
$header.Text = 'Lucid Snooker V0.2 测试控制'
$header.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 15, [System.Drawing.FontStyle]::Bold)
$header.Location = New-Object System.Drawing.Point(22, 18)
$header.Size = New-Object System.Drawing.Size(640, 34)
$form.Controls.Add($header)

$status = New-Object System.Windows.Forms.Label
$status.Location = New-Object System.Drawing.Point(24, 62)
$status.Size = New-Object System.Drawing.Size(640, 28)
$status.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 10, [System.Drawing.FontStyle]::Bold)
$form.Controls.Add($status)

$details = New-Object System.Windows.Forms.TextBox
$details.Location = New-Object System.Drawing.Point(24, 96)
$details.Size = New-Object System.Drawing.Size(640, 82)
$details.Multiline = $true
$details.ReadOnly = $true
$details.ScrollBars = 'Vertical'
$details.Font = New-Object System.Drawing.Font('Consolas', 8.5)
$form.Controls.Add($details)

function Update-ControlStatus {
    $pausePath = Get-ControlMarkerPath 'pause.request'
    $runStopPath = Get-ControlMarkerPath 'stop-run.request'
    $agentStopPath = Get-ControlMarkerPath 'stop.request'

    if (Test-Path -LiteralPath $runStopPath -PathType Leaf) {
        $status.Text = '状态：已请求停止当前视觉测试'
    } elseif (Test-Path -LiteralPath $pausePath -PathType Leaf) {
        $status.Text = '状态：视觉测试已暂停'
    } elseif (Test-Path -LiteralPath $agentStopPath -PathType Leaf) {
        $status.Text = '状态：已请求停止本地监控器'
    } else {
        $status.Text = '状态：没有暂停或停止请求'
    }

    $lines = @()
    $lines += '安装目录：' + $AgentRoot
    $lines += '监控器：' + $(if (Test-Path -LiteralPath (Join-Path $AgentRoot 'Lucid-TestAgent.ps1') -PathType Leaf) { '已安装' } else { '未找到代理脚本' })
    $lines += '日志文件：' + $(if (Test-Path -LiteralPath $LogPath -PathType Leaf) { (Get-Item -LiteralPath $LogPath).LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss') } else { '尚无日志' })
    if (Test-Path -LiteralPath $LogPath -PathType Leaf) {
        $lines += ''
        $lines += Get-Content -LiteralPath $LogPath -Tail 5 -ErrorAction SilentlyContinue
    }
    $details.Text = $lines -join [Environment]::NewLine
}

function New-ControlButton([string]$Text, [int]$X, [int]$Y, [int]$Width = 195) {
    $button = New-Object System.Windows.Forms.Button
    $button.Text = $Text
    $button.Location = New-Object System.Drawing.Point($X, $Y)
    $button.Size = New-Object System.Drawing.Size($Width, 42)
    $form.Controls.Add($button)
    return $button
}

$pauseButton = New-ControlButton '暂停视觉测试' 24 198
$resumeButton = New-ControlButton '继续 / 清除测试停止' 250 198
$stopRunButton = New-ControlButton '停止当前测试' 476 198

$stopAgentButton = New-ControlButton '停止本地监控器' 24 254
$openFolderButton = New-ControlButton '打开代理文件夹' 250 254
$openLogButton = New-ControlButton '打开运行日志' 476 254

$previewButton = New-ControlButton '启动画质预览' 24 310
$previewButton.Add_Click({
    $previewScript = Join-Path $PSScriptRoot 'Start-LucidVisualPreview.ps1'
    $powerShellExe = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
    if (-not (Test-Path -LiteralPath $previewScript -PathType Leaf) -or
        -not (Test-Path -LiteralPath $powerShellExe -PathType Leaf)) {
        [System.Windows.Forms.MessageBox]::Show('预览启动脚本或 Windows PowerShell 5.1 不存在。', 'Lucid Snooker') | Out-Null
    } else {
        Start-Process -FilePath $powerShellExe -ArgumentList ('-NoLogo -NoProfile -STA -ExecutionPolicy RemoteSigned -File "' + $previewScript + '"') -WorkingDirectory $PSScriptRoot
    }
})

$pauseButton.Add_Click({
    Set-ControlMarker 'pause.request' 'pause'
    Update-ControlStatus
})
$resumeButton.Add_Click({
    Remove-ControlMarker 'pause.request'
    Remove-ControlMarker 'stop-run.request'
    Update-ControlStatus
})
$stopRunButton.Add_Click({
    Set-ControlMarker 'stop-run.request' 'stop-current-run'
    Update-ControlStatus
})
$stopAgentButton.Add_Click({
    Set-ControlMarker 'stop.request' 'stop-agent'
    Update-ControlStatus
})
$openFolderButton.Add_Click({
    Start-Process -FilePath (Join-Path $env:WINDIR 'explorer.exe') -ArgumentList @('"' + $AgentRoot + '"')
})
$openLogButton.Add_Click({
    if (Test-Path -LiteralPath $LogPath -PathType Leaf) {
        Start-Process -FilePath (Join-Path $env:WINDIR 'System32\notepad.exe') -ArgumentList @('"' + $LogPath + '"')
    } else {
        [System.Windows.Forms.MessageBox]::Show('目前还没有运行日志。', 'Lucid Snooker') | Out-Null
    }
})

$footer = New-Object System.Windows.Forms.Label
$footer.Text = '停止当前测试不会结束其他游戏，也不会修改正式工程。停止监控器与停止当前测试是两件不同的事。'
$footer.Location = New-Object System.Drawing.Point(24, 375)
$footer.Size = New-Object System.Drawing.Size(640, 48)
$footer.ForeColor = [System.Drawing.Color]::DimGray
$form.Controls.Add($footer)

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 2500
$timer.Add_Tick({ Update-ControlStatus })
$timer.Start()
$form.Add_FormClosed({ $timer.Stop(); $timer.Dispose() })
Update-ControlStatus
[void]$form.ShowDialog()

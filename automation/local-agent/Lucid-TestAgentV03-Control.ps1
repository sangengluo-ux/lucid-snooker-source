#Requires -Version 5.1
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$InstallRoot = [IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'LucidSnookerTestAgent'))
$V03Root = Join-Path $InstallRoot 'v0.3'
$AgentScript = Join-Path $V03Root 'Lucid-TestAgentV03.ps1'
$StopPath = Join-Path $V03Root 'stop.request'
$PidPath = Join-Path $V03Root 'agent.pid'
$StatePath = Join-Path $V03Root 'state.json'
$LogPath = Join-Path $V03Root 'agent.log'
$PowerShellExe = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
$closingRequested = $false
$closeReady = $false

if (-not (Test-Path -LiteralPath $V03Root -PathType Container)) {
    throw 'Lucid Snooker 自动测试代理 V0.3 尚未安装。'
}
$rootItem = Get-Item -LiteralPath $V03Root -Force
if (($rootItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
    throw 'V0.3 install folder reparse point rejected.'
}

function Get-AgentProcess {
    if (-not (Test-Path -LiteralPath $PidPath -PathType Leaf)) { return $null }
    try { $agentPid = [int](Get-Content -LiteralPath $PidPath -Raw) } catch { return $null }
    if ($agentPid -le 0) { return $null }
    try {
        $processInfo = Get-CimInstance -ClassName Win32_Process -Filter ("ProcessId = {0}" -f $agentPid) -ErrorAction Stop
        if ($null -eq $processInfo -or [string]::IsNullOrWhiteSpace([string]$processInfo.CommandLine)) { return $null }
        if ($processInfo.CommandLine.IndexOf('Lucid-TestAgentV03.ps1', [StringComparison]::OrdinalIgnoreCase) -lt 0) { return $null }
        return $processInfo
    } catch { return $null }
}

function Update-Panel {
    $running = $null -ne (Get-AgentProcess)
    if ($running) {
        $status.Text = '运行状态：自动测试代理正在运行'
        $status.ForeColor = [System.Drawing.Color]::ForestGreen
        $startButton.Enabled = $false
        $stopButton.Enabled = $true
    } else {
        $status.Text = '运行状态：代理已停止'
        $status.ForeColor = [System.Drawing.Color]::DimGray
        $startButton.Enabled = $true
        $stopButton.Enabled = $false
    }

    $stateText = '尚无测试任务'
    if (Test-Path -LiteralPath $StatePath -PathType Leaf) {
        try {
            $state = Get-Content -LiteralPath $StatePath -Raw -Encoding UTF8 | ConvertFrom-Json
            if (-not [string]::IsNullOrWhiteSpace([string]$state.current_task_id)) {
                $stateText = "任务：$($state.current_task_id)    状态：$($state.status)"
            }
        } catch { $stateText = '状态文件暂时无法读取' }
    }
    $taskStatus.Text = $stateText

    $details = @()
    if (Test-Path -LiteralPath $LogPath -PathType Leaf) {
        $details = @(Get-Content -LiteralPath $LogPath -Tail 10 -ErrorAction SilentlyContinue)
    }
    $logBox.Text = ($details -join [Environment]::NewLine)
    if (-not $closingRequested) { $form.Text = 'Lucid Snooker — 自动测试代理 V0.3' }
}

function Request-AgentStop {
    if (-not (Test-Path -LiteralPath $StopPath)) {
        Set-Content -LiteralPath $StopPath -Value 'stop-agent-v03' -Encoding ASCII
    }
    $status.Text = '运行状态：正在安全停止当前测试和代理……'
    $status.ForeColor = [System.Drawing.Color]::DarkOrange
    $startButton.Enabled = $false
    $stopButton.Enabled = $false
}

$form = New-Object System.Windows.Forms.Form
$form.Text = 'Lucid Snooker — 自动测试代理 V0.3'
$form.StartPosition = 'CenterScreen'
$form.Size = New-Object System.Drawing.Size(760, 520)
$form.MinimumSize = New-Object System.Drawing.Size(760, 520)
$form.MaximizeBox = $false
$form.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 9)

$header = New-Object System.Windows.Forms.Label
$header.Text = 'Lucid Snooker 自动画质测试代理'
$header.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 16, [System.Drawing.FontStyle]::Bold)
$header.Location = New-Object System.Drawing.Point(22, 18)
$header.Size = New-Object System.Drawing.Size(700, 36)
$form.Controls.Add($header)

$description = New-Object System.Windows.Forms.Label
$description.Text = '启动后自动领取任务、检测游戏状态、运行 A/B 测试、采集证据并上传 GitHub。关闭此窗口会安全停止代理。'
$description.Location = New-Object System.Drawing.Point(24, 60)
$description.Size = New-Object System.Drawing.Size(700, 42)
$form.Controls.Add($description)

$status = New-Object System.Windows.Forms.Label
$status.Location = New-Object System.Drawing.Point(24, 108)
$status.Size = New-Object System.Drawing.Size(700, 28)
$status.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 10, [System.Drawing.FontStyle]::Bold)
$form.Controls.Add($status)

$taskStatus = New-Object System.Windows.Forms.Label
$taskStatus.Location = New-Object System.Drawing.Point(24, 140)
$taskStatus.Size = New-Object System.Drawing.Size(700, 24)
$taskStatus.ForeColor = [System.Drawing.Color]::DimGray
$form.Controls.Add($taskStatus)

$startButton = New-Object System.Windows.Forms.Button
$startButton.Text = '启动自动测试'
$startButton.Location = New-Object System.Drawing.Point(24, 178)
$startButton.Size = New-Object System.Drawing.Size(210, 48)
$startButton.BackColor = [System.Drawing.Color]::FromArgb(224, 242, 232)
$form.Controls.Add($startButton)

$stopButton = New-Object System.Windows.Forms.Button
$stopButton.Text = '安全关闭代理'
$stopButton.Location = New-Object System.Drawing.Point(248, 178)
$stopButton.Size = New-Object System.Drawing.Size(210, 48)
$form.Controls.Add($stopButton)

$openRunButton = New-Object System.Windows.Forms.Button
$openRunButton.Text = '打开最近测试材料'
$openRunButton.Location = New-Object System.Drawing.Point(472, 178)
$openRunButton.Size = New-Object System.Drawing.Size(230, 48)
$form.Controls.Add($openRunButton)

$logLabel = New-Object System.Windows.Forms.Label
$logLabel.Text = '运行记录'
$logLabel.Location = New-Object System.Drawing.Point(24, 246)
$logLabel.Size = New-Object System.Drawing.Size(200, 24)
$form.Controls.Add($logLabel)

$logBox = New-Object System.Windows.Forms.TextBox
$logBox.Location = New-Object System.Drawing.Point(24, 274)
$logBox.Size = New-Object System.Drawing.Size(678, 150)
$logBox.Multiline = $true
$logBox.ReadOnly = $true
$logBox.ScrollBars = 'Vertical'
$logBox.Font = New-Object System.Drawing.Font('Consolas', 8.5)
$form.Controls.Add($logBox)

$hint = New-Object System.Windows.Forms.Label
$hint.Text = '日常只需启动或关闭本窗口。首次运行需要一次性 GitHub 写入授权；之后所有截图和报告由代理自动上传。'
$hint.Location = New-Object System.Drawing.Point(24, 438)
$hint.Size = New-Object System.Drawing.Size(678, 34)
$hint.ForeColor = [System.Drawing.Color]::DimGray
$form.Controls.Add($hint)

$startButton.Add_Click({
    if ($null -ne (Get-AgentProcess)) {
        Update-Panel
        return
    }
    if (-not (Test-Path -LiteralPath $AgentScript -PathType Leaf) -or
        -not (Test-Path -LiteralPath $PowerShellExe -PathType Leaf)) {
        [System.Windows.Forms.MessageBox]::Show('V0.3 代理脚本或 Windows PowerShell 5.1 不存在。', 'Lucid Snooker') | Out-Null
        return
    }
    if (Test-Path -LiteralPath $StopPath) { Remove-Item -LiteralPath $StopPath -Force }
    $arguments = '-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "' + $AgentScript + '"'
    Start-Process -FilePath $PowerShellExe -ArgumentList $arguments -WindowStyle Hidden -WorkingDirectory $V03Root
    Start-Sleep -Milliseconds 500
    Update-Panel
})

$stopButton.Add_Click({ Request-AgentStop })

$openRunButton.Add_Click({
    try {
        $state = Get-Content -LiteralPath $StatePath -Raw -Encoding UTF8 | ConvertFrom-Json
        $run = [string]$state.run_directory
        if (-not [string]::IsNullOrWhiteSpace($run) -and (Test-Path -LiteralPath $run -PathType Container)) {
            Start-Process -FilePath (Join-Path $env:WINDIR 'explorer.exe') -ArgumentList @('"' + $run + '"')
        } else {
            [System.Windows.Forms.MessageBox]::Show('目前还没有测试材料。', 'Lucid Snooker') | Out-Null
        }
    } catch {
        [System.Windows.Forms.MessageBox]::Show('目前还没有可打开的测试材料。', 'Lucid Snooker') | Out-Null
    }
})

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 1500
$timer.Add_Tick({
    Update-Panel
    if ($closingRequested -and $null -eq (Get-AgentProcess)) {
        $script:closeReady = $true
        $timer.Stop()
        $form.Close()
    }
})
$form.Add_FormClosing({
    param($sender, $eventArgs)
    if (-not $closeReady -and $null -ne (Get-AgentProcess)) {
        $eventArgs.Cancel = $true
        if (-not $closingRequested) {
            $script:closingRequested = $true
            Request-AgentStop
        }
    }
})
$form.Add_FormClosed({ $timer.Stop(); $timer.Dispose() })

Update-Panel
$timer.Start()
[void]$form.ShowDialog()

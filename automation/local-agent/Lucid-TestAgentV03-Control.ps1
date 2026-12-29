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
$PausePath = Join-Path $InstallRoot 'pause.request'
$OverridePath = Join-Path $V03Root 'allow-game-override.request'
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
    $paused = Test-Path -LiteralPath $PausePath
    $overrideActive = Test-Path -LiteralPath $OverridePath
    if ($running -and $paused) {
        $status.Text = '运行状态：已暂停，当前任务材料已保留'
        $status.ForeColor = [System.Drawing.Color]::DarkOrange
    } elseif ($running) {
        $status.Text = '运行状态：自动测试代理正在运行'
        $status.ForeColor = [System.Drawing.Color]::ForestGreen
    } else {
        $status.Text = '运行状态：代理已停止'
        $status.ForeColor = [System.Drawing.Color]::DimGray
    }
    $startButton.Enabled = -not $running
    $stopButton.Enabled = $running
    $pauseButton.Enabled = $running -and -not $paused
    $resumeButton.Enabled = $running -and $paused
    $overrideButton.Text = if ($overrideActive) { '游戏检测覆盖：已开启（危险）' } else { '游戏检测覆盖：关闭（安全）' }
    $overrideButton.BackColor = if ($overrideActive) { [System.Drawing.Color]::MistyRose } else { [System.Drawing.Color]::FromArgb(235, 240, 246) }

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
    if (Test-Path -LiteralPath $PausePath) { Remove-Item -LiteralPath $PausePath -Force }
    if (Test-Path -LiteralPath $OverridePath) { Remove-Item -LiteralPath $OverridePath -Force }
    $status.Text = '运行状态：正在安全停止当前测试和代理……'
    $status.ForeColor = [System.Drawing.Color]::DarkOrange
    $startButton.Enabled = $false
    $stopButton.Enabled = $false
    $pauseButton.Enabled = $false
    $resumeButton.Enabled = $false
    $overrideButton.Enabled = $false
}

$form = New-Object System.Windows.Forms.Form
$form.Text = 'Lucid Snooker — 自动测试代理 V0.3'
$form.StartPosition = 'CenterScreen'
$form.Size = New-Object System.Drawing.Size(760, 560)
$form.MinimumSize = New-Object System.Drawing.Size(760, 560)
$form.MaximizeBox = $false
$form.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 9)

$header = New-Object System.Windows.Forms.Label
$header.Text = 'Lucid Snooker 自动画质测试代理'
$header.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 16, [System.Drawing.FontStyle]::Bold)
$header.Location = New-Object System.Drawing.Point(22, 18)
$header.Size = New-Object System.Drawing.Size(700, 36)
$form.Controls.Add($header)

$description = New-Object System.Windows.Forms.Label
$description.Text = '手动启动后才会领取任务；启动前会要求确认当前没有在玩其他游戏。不会随 Windows 登录自动运行。'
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
$startButton.Size = New-Object System.Drawing.Size(210, 46)
$startButton.BackColor = [System.Drawing.Color]::FromArgb(224, 242, 232)
$form.Controls.Add($startButton)

$stopButton = New-Object System.Windows.Forms.Button
$stopButton.Text = '安全关闭代理'
$stopButton.Location = New-Object System.Drawing.Point(248, 178)
$stopButton.Size = New-Object System.Drawing.Size(210, 46)
$form.Controls.Add($stopButton)

$openRunButton = New-Object System.Windows.Forms.Button
$openRunButton.Text = '打开最近测试材料'
$openRunButton.Location = New-Object System.Drawing.Point(472, 178)
$openRunButton.Size = New-Object System.Drawing.Size(230, 46)
$form.Controls.Add($openRunButton)

$pauseButton = New-Object System.Windows.Forms.Button
$pauseButton.Text = '暂停当前任务'
$pauseButton.Location = New-Object System.Drawing.Point(24, 234)
$pauseButton.Size = New-Object System.Drawing.Size(210, 42)
$form.Controls.Add($pauseButton)

$resumeButton = New-Object System.Windows.Forms.Button
$resumeButton.Text = '恢复任务（重新执行）'
$resumeButton.Location = New-Object System.Drawing.Point(248, 234)
$resumeButton.Size = New-Object System.Drawing.Size(210, 42)
$form.Controls.Add($resumeButton)

$overrideButton = New-Object System.Windows.Forms.Button
$overrideButton.Location = New-Object System.Drawing.Point(472, 234)
$overrideButton.Size = New-Object System.Drawing.Size(230, 42)
$form.Controls.Add($overrideButton)

$logLabel = New-Object System.Windows.Forms.Label
$logLabel.Text = '运行记录（最近 10 条）'
$logLabel.Location = New-Object System.Drawing.Point(24, 292)
$logLabel.Size = New-Object System.Drawing.Size(260, 24)
$form.Controls.Add($logLabel)

$logBox = New-Object System.Windows.Forms.TextBox
$logBox.Location = New-Object System.Drawing.Point(24, 320)
$logBox.Size = New-Object System.Drawing.Size(678, 145)
$logBox.Multiline = $true
$logBox.ReadOnly = $true
$logBox.ScrollBars = 'Vertical'
$logBox.Font = New-Object System.Drawing.Font('Consolas', 8.5)
$form.Controls.Add($logBox)

$hint = New-Object System.Windows.Forms.Label
$hint.Text = '暂停会停止代理启动的 Godot 进程并保留材料；恢复会重新执行未完成的采集，或继续待上传报告。游戏检测覆盖默认关闭，开启后会忽略游戏进程，请谨慎使用。'
$hint.Location = New-Object System.Drawing.Point(24, 478)
$hint.Size = New-Object System.Drawing.Size(678, 42)
$hint.ForeColor = [System.Drawing.Color]::DimGray
$form.Controls.Add($hint)

# V03_USER_START_CONFIRMATION: explicit interactive opt-in is mandatory.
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
    $confirmText = '请确认当前没有在玩其他游戏，也没有打开其他 Godot 项目。启动后代理会自动领取已审核任务并执行 A/B 测试、采集证据和上传 GitHub。是否继续？'
    if (Test-Path -LiteralPath $OverridePath) {
        $confirmText += [Environment]::NewLine + [Environment]::NewLine + '警告：游戏检测覆盖当前已开启，代理将忽略游戏进程检测。'
    }
    $answer = [System.Windows.Forms.MessageBox]::Show($confirmText, '启动前确认', [System.Windows.Forms.MessageBoxButtons]::YesNo, [System.Windows.Forms.MessageBoxIcon]::Warning)
    if ($answer -ne [System.Windows.Forms.DialogResult]::Yes) { return }
    if (Test-Path -LiteralPath $StopPath) { Remove-Item -LiteralPath $StopPath -Force }
    if (Test-Path -LiteralPath $PausePath) { Remove-Item -LiteralPath $PausePath -Force }
    $arguments = '-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "' + $AgentScript + '"'
    Start-Process -FilePath $PowerShellExe -ArgumentList $arguments -WindowStyle Hidden -WorkingDirectory $V03Root
    Start-Sleep -Milliseconds 500
    Update-Panel
})

$stopButton.Add_Click({ Request-AgentStop })

$pauseButton.Add_Click({
    if ($null -eq (Get-AgentProcess)) { Update-Panel; return }
    if (-not (Test-Path -LiteralPath $PausePath)) {
        Set-Content -LiteralPath $PausePath -Value 'pause-agent-v03' -Encoding ASCII
    }
    Update-Panel
})

$resumeButton.Add_Click({
    if (Test-Path -LiteralPath $PausePath) { Remove-Item -LiteralPath $PausePath -Force }
    Update-Panel
})

$overrideButton.Add_Click({
    if (Test-Path -LiteralPath $OverridePath) {
        Remove-Item -LiteralPath $OverridePath -Force
    } else {
        $warning = '开启后会暂时忽略所有游戏进程和全屏游戏窗口检测。只有你明确知道当前不会与游戏冲突、并主动要求继续测试时才开启。确定开启？'
        $answer = [System.Windows.Forms.MessageBox]::Show($warning, '危险：覆盖游戏检测', [System.Windows.Forms.MessageBoxButtons]::YesNo, [System.Windows.Forms.MessageBoxIcon]::Warning)
        if ($answer -eq [System.Windows.Forms.DialogResult]::Yes) {
            Set-Content -LiteralPath $OverridePath -Value 'user-explicit-game-detection-override' -Encoding ASCII
        }
    }
    Update-Panel
})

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

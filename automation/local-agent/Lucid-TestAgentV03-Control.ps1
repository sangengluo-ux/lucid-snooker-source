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
$NotifyStatePath = Join-Path $V03Root 'notify-watermark.json'
$DoctorScript = Join-Path $V03Root 'Lucid-TestAgentV03-Doctor.ps1'
$PowerShellExe = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
$closingRequested = $false
$closeReady = $false
$script:lastNotificationKey = ''
$script:wasAgentRunning = $false
$script:trayIcon = $null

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

function Get-FriendlyTaskStatus([string]$RawStatus, [bool]$AgentRunning, [bool]$Paused) {
    switch ($RawStatus) {
        'STAGING' { if (-not $AgentRunning) { return '代理已停止：A/B 源码准备未确认完成，材料已保留。' }; return '正在准备 A/B 测试副本并校验源码。' }
        'CAPTURING' { if (-not $AgentRunning) { return '代理已停止：A/B 采集未确认完成，材料已保留。' }; return '正在运行 A/B 测试，采集截图、性能数据和日志。' }
        'CAPTURED_UPLOAD_PENDING' { if (-not $AgentRunning) { return '采集已完成，但代理已停止；GitHub 上传尚未确认，材料已保留。' }; return '采集已完成，正在打包并上传 GitHub 报告。' }
        'COMPLETED' { return '全部完成：测试报告和证据已成功上传 GitHub。' }
        'DEFERRED_GAME_RUNNING' { return '检测到游戏或其他 Godot 正在运行，任务已安全延后。' }
        'PAUSED_BY_USER' { return '任务已暂停，已有材料已保留；可以恢复任务。' }
        'STOPPED_BY_USER' { return '任务已由用户停止；已有材料已保留。' }
        'STOPPED_BEFORE_CAPTURE' { return '源码准备已结束，但采集尚未开始，任务已停止。' }
        'INTERRUPTED_PRESERVED' { return '上次运行中断，旧材料已保留，等待重新尝试。' }
        'CAPTURE_FAILED_PRESERVED' { return '本轮测试未成功；现场材料已保留，请打开材料查看错误。' }
        'CAPTURE_FAILED_RETRYABLE' { return '本轮失败属于网络/配额类，代理会自动用新的尝试目录重试。' }
        'RETRY_LIMIT_REACHED' { return '自动重试次数已用尽；材料已保留，需要检查错误。' }
        'IDLE' { return '等待可执行的测试任务。' }
        default {
            if ($Paused) { return '代理已暂停。' }
            if (-not $AgentRunning -and $RawStatus -in @('STAGING','CAPTURING')) {
                return '代理意外停止：当前任务可能未完成，请检查错误记录；材料已保留。'
            }
            if ([string]::IsNullOrWhiteSpace($RawStatus)) { return '尚无测试任务。' }
            return ('当前任务状态：' + $RawStatus)
        }
    }
}

function Show-NoticeOnce([string]$Key, [string]$Title, [string]$Message, [bool]$Success) {
    # Non-modal by design. A modal MessageBox raised from the 1.5s timer tick re-
    # enters itself (the dialog pumps messages, the tick fires again, the de-dup
    # key is written only after the dialog closes) and stacks popups forever.
    try {
        if (-not ($Success)) { [System.Media.SystemSounds]::Exclamation.Play() } else { [System.Media.SystemSounds]::Asterisk.Play() }
        $lastKey = ''
        if (Test-Path -LiteralPath $NotifyStatePath -PathType Leaf) {
            try {
                $notifyState = Get-Content -LiteralPath $NotifyStatePath -Raw -Encoding UTF8 | ConvertFrom-Json
                $lastKey = [string]$notifyState.last_key
            } catch { $lastKey = '' }
        }
        if ($Key -ceq $lastKey) { return }
        $stateRecord = [pscustomobject]@{
            last_key = $Key
            last_notice_utc = [DateTime]::UtcNow.ToString('o')
        }
        $stateRecord | ConvertTo-Json -Depth 3 | Set-Content -LiteralPath $NotifyStatePath -Encoding UTF8
        if ($null -ne $script:trayIcon) {
            $script:trayIcon.BalloonTipTitle = $Title
            $script:trayIcon.BalloonTipText = $Message
            $script:trayIcon.BalloonTipIcon = $(if ($Success) { [System.Windows.Forms.ToolTipIcon]::Info } else { [System.Windows.Forms.ToolTipIcon]::Warning })
            $script:trayIcon.ShowBalloonTip(10000)
        }
    } catch { }
}

function Update-Panel {
    $agentProcess = Get-AgentProcess
    $running = $null -ne $agentProcess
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

    $state = $null
    $taskId = ''
    $rawStatus = 'IDLE'
    $attemptText = ''
    $runDirectory = ''
    $commit = ''
    if (Test-Path -LiteralPath $StatePath -PathType Leaf) {
        try {
            $state = Get-Content -LiteralPath $StatePath -Raw -Encoding UTF8 | ConvertFrom-Json
            $taskId = [string]$state.current_task_id
            $rawStatus = [string]$state.status
            $runDirectory = [string]$state.run_directory
            $commit = [string]$state.last_uploaded_commit
            if ($state.PSObject.Properties.Name -contains 'run_attempt') {
                $attemptText = '    第 ' + [string]$state.run_attempt + ' 次尝试'
            }
        } catch {
            $rawStatus = 'STATE_READ_ERROR'
        }
    }

    if (-not [string]::IsNullOrWhiteSpace($taskId)) {
        $taskStatus.Text = "当前任务：$taskId$attemptText"
    } elseif ($rawStatus -eq 'STATE_READ_ERROR') {
        $taskStatus.Text = '任务状态文件暂时无法读取'
    } else {
        $taskStatus.Text = '当前任务：暂无'
    }
    $phaseStatus.Text = '当前阶段：' + (Get-FriendlyTaskStatus -RawStatus $rawStatus -AgentRunning $running -Paused $paused)
    switch ($rawStatus) {
        'COMPLETED' { $phaseStatus.ForeColor = [System.Drawing.Color]::ForestGreen }
        'CAPTURE_FAILED_PRESERVED' { $phaseStatus.ForeColor = [System.Drawing.Color]::Firebrick }
        'RETRY_LIMIT_REACHED' { $phaseStatus.ForeColor = [System.Drawing.Color]::Firebrick }
        'PAUSED_BY_USER' { $phaseStatus.ForeColor = [System.Drawing.Color]::DarkOrange }
        'DEFERRED_GAME_RUNNING' { $phaseStatus.ForeColor = [System.Drawing.Color]::DarkOrange }
        default { $phaseStatus.ForeColor = [System.Drawing.Color]::FromArgb(45, 78, 116) }
    }
    if (-not $running -and $rawStatus -in @('STAGING','CAPTURING')) { $phaseStatus.ForeColor = [System.Drawing.Color]::Firebrick }

    $noticeKey = $taskId + '|' + $rawStatus
    if (-not [string]::IsNullOrWhiteSpace($taskId)) {
        if ($rawStatus -eq 'COMPLETED') {
            $message = '测试已全部完成，报告和证据已经上传 GitHub。GitHub 提交：' + $commit + '。本机材料：' + $runDirectory
            Show-NoticeOnce -Key $noticeKey -Title 'Lucid Snooker：测试已完成' -Message $message -Success $true
        } elseif ($rawStatus -in @('CAPTURE_FAILED_PRESERVED','RETRY_LIMIT_REACHED')) {
            $message = '本轮测试未成功，现场材料已保留（' + $rawStatus + '）。材料目录：' + $runDirectory + '。请打开最近测试材料查看 agent 日志。'
            Show-NoticeOnce -Key $noticeKey -Title 'Lucid Snooker：测试需要检查' -Message $message -Success $false
        }
    }

    if (-not $running -and $script:wasAgentRunning -and
        $rawStatus -notin @('COMPLETED','STOPPED_BY_USER','STOPPED_BEFORE_CAPTURE','INTERRUPTED_PRESERVED','IDLE','DEFERRED_GAME_RUNNING','PAUSED_BY_USER','CAPTURE_FAILED_PRESERVED','CAPTURE_FAILED_RETRYABLE','RETRY_LIMIT_REACHED') -and
        -not [string]::IsNullOrWhiteSpace($taskId)) {
        $exitKey = $taskId + '|UNEXPECTED_AGENT_EXIT|' + $rawStatus
        $message = '自动测试代理意外停止，不能视为测试完成。最后状态：' + $rawStatus + '。材料目录：' + $runDirectory
        Show-NoticeOnce -Key $exitKey -Title 'Lucid Snooker：代理意外停止' -Message $message -Success $false
    }
    $script:wasAgentRunning = $running

    $details = @()
    if (Test-Path -LiteralPath $LogPath -PathType Leaf) {
        $details = @(Get-Content -LiteralPath $LogPath -Tail 10 -ErrorAction SilentlyContinue)
    }
    $logBox.Text = ($details -join [Environment]::NewLine)
    if (-not $closingRequested) {
        if ($rawStatus -eq 'COMPLETED') {
            $form.Text = 'Lucid Snooker — 测试已完成'
        } else {
            $form.Text = 'Lucid Snooker — 自动测试代理 V0.3'
        }
    }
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
$form.Text = 'Lucid Snooker — 自动测试代理 V0.3.1'
$form.StartPosition = 'CenterScreen'
$form.Size = New-Object System.Drawing.Size(760, 700)
$form.MinimumSize = New-Object System.Drawing.Size(760, 700)
$form.MaximizeBox = $false
$form.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 9)

$script:trayIcon = New-Object System.Windows.Forms.NotifyIcon
$script:trayIcon.Icon = [System.Drawing.SystemIcons]::Information
$script:trayIcon.Text = 'Lucid Snooker 自动测试代理'
$script:trayIcon.Visible = $true

$header = New-Object System.Windows.Forms.Label
$header.Text = 'Lucid Snooker 自动画质测试代理'
$header.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 16, [System.Drawing.FontStyle]::Bold)
$header.Location = New-Object System.Drawing.Point(22, 18)
$header.Size = New-Object System.Drawing.Size(700, 36)
$form.Controls.Add($header)

$description = New-Object System.Windows.Forms.Label
$description.Text = '手动启动后才会领取任务；启动前会要求确认当前没有在玩其他游戏。Windows 登录自启动已移除，只有这一个入口。'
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

$phaseStatus = New-Object System.Windows.Forms.Label
$phaseStatus.Location = New-Object System.Drawing.Point(24, 168)
$phaseStatus.Size = New-Object System.Drawing.Size(700, 28)
$phaseStatus.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 10, [System.Drawing.FontStyle]::Bold)
$phaseStatus.ForeColor = [System.Drawing.Color]::FromArgb(45, 78, 116)
$form.Controls.Add($phaseStatus)

$startButton = New-Object System.Windows.Forms.Button
$startButton.Text = '启动自动测试'
$startButton.Location = New-Object System.Drawing.Point(24, 202)
$startButton.Size = New-Object System.Drawing.Size(210, 46)
$startButton.BackColor = [System.Drawing.Color]::FromArgb(224, 242, 232)
$form.Controls.Add($startButton)

$stopButton = New-Object System.Windows.Forms.Button
$stopButton.Text = '安全关闭代理'
$stopButton.Location = New-Object System.Drawing.Point(248, 202)
$stopButton.Size = New-Object System.Drawing.Size(210, 46)
$form.Controls.Add($stopButton)

$openRunButton = New-Object System.Windows.Forms.Button
$openRunButton.Text = '打开最近测试材料'
$openRunButton.Location = New-Object System.Drawing.Point(472, 202)
$openRunButton.Size = New-Object System.Drawing.Size(230, 46)
$form.Controls.Add($openRunButton)

$pauseButton = New-Object System.Windows.Forms.Button
$pauseButton.Text = '暂停当前任务'
$pauseButton.Location = New-Object System.Drawing.Point(24, 256)
$pauseButton.Size = New-Object System.Drawing.Size(210, 42)
$form.Controls.Add($pauseButton)

$resumeButton = New-Object System.Windows.Forms.Button
$resumeButton.Text = '恢复任务（重新执行）'
$resumeButton.Location = New-Object System.Drawing.Point(248, 256)
$resumeButton.Size = New-Object System.Drawing.Size(210, 42)
$form.Controls.Add($resumeButton)

$overrideButton = New-Object System.Windows.Forms.Button
$overrideButton.Location = New-Object System.Drawing.Point(472, 256)
$overrideButton.Size = New-Object System.Drawing.Size(230, 42)
$form.Controls.Add($overrideButton)

$logLabel = New-Object System.Windows.Forms.Label
$logLabel.Text = '运行记录（最近 10 条）'
$logLabel.Location = New-Object System.Drawing.Point(24, 310)
$logLabel.Size = New-Object System.Drawing.Size(260, 24)
$form.Controls.Add($logLabel)

$logBox = New-Object System.Windows.Forms.TextBox
$logBox.Location = New-Object System.Drawing.Point(24, 336)
$logBox.Size = New-Object System.Drawing.Size(678, 145)
$logBox.Multiline = $true
$logBox.ReadOnly = $true
$logBox.ScrollBars = 'Vertical'
$logBox.Font = New-Object System.Drawing.Font('Consolas', 8.5)
$form.Controls.Add($logBox)

$doctorButton = New-Object System.Windows.Forms.Button
$doctorButton.Text = '环境自检 Doctor'
$doctorButton.Location = New-Object System.Drawing.Point(24, 492)
$doctorButton.Size = New-Object System.Drawing.Size(210, 40)
$form.Controls.Add($doctorButton)

$doctorResult = New-Object System.Windows.Forms.Label
$doctorResult.Text = '尚未自检。'
$doctorResult.Location = New-Object System.Drawing.Point(248, 492)
$doctorResult.Size = New-Object System.Drawing.Size(454, 40)
$doctorResult.ForeColor = [System.Drawing.Color]::DimGray
$form.Controls.Add($doctorResult)

$hint = New-Object System.Windows.Forms.Label
$hint.Text = '暂停会停止代理启动的 Godot 进程并保留材料；恢复会重新执行未完成的采集，或继续待上传报告。游戏检测覆盖默认关闭，开启后会忽略游戏进程，请谨慎使用。'
$hint.Location = New-Object System.Drawing.Point(24, 540)
$hint.Size = New-Object System.Drawing.Size(678, 60)
$hint.ForeColor = [System.Drawing.Color]::DimGray
$form.Controls.Add($hint)

$doctorButton.Add_Click({
    try {
        $doctorResult.Text = '正在自检……'
        $doctorResult.ForeColor = [System.Drawing.Color]::DimGray
        $form.Refresh()
        if (-not (Test-Path -LiteralPath $DoctorScript -PathType Leaf)) {
            $doctorResult.Text = '自检脚本缺失：' + $DoctorScript
            $doctorResult.ForeColor = [System.Drawing.Color]::Firebrick
            return
        }
        $doctorOut = & $PowerShellExe -NoProfile -ExecutionPolicy Bypass -File $DoctorScript 2>&1
        $doctorExit = $LASTEXITCODE
        $summary = ($doctorOut | Where-Object { $_ -like 'DOCTOR_SUMMARY*' } | Select-Object -Last 1)
        if ([string]::IsNullOrWhiteSpace([string]$summary)) { $summary = ($doctorOut | Select-Object -Last 1) }
        $doctorResult.Text = [string]$summary
        if ($doctorExit -eq 0) { $doctorResult.ForeColor = [System.Drawing.Color]::ForestGreen } else { $doctorResult.ForeColor = [System.Drawing.Color]::Firebrick }
    } catch {
        $doctorResult.Text = '自检执行失败：' + $_.Exception.Message
        $doctorResult.ForeColor = [System.Drawing.Color]::Firebrick
    }
})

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
$form.Add_FormClosed({ $timer.Stop(); $timer.Dispose(); try { if ($null -ne $script:trayIcon) { $script:trayIcon.Visible = $false; $script:trayIcon.Dispose() } } catch { } })

Update-Panel
$timer.Start()
[void]$form.ShowDialog()

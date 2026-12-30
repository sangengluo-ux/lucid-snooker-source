#Requires -Version 5.1
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$TaskId,
    [string]$CommitSha = '',
    [int]$Seconds = 10
)

# Standalone one-shot notice card. It runs in its own PowerShell process because
# a WinForms window created inside the hidden, long-running agent host does not
# render reliably; this is the same launch pattern the control panel uses.

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$card = New-Object System.Windows.Forms.Form
$card.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::FixedSingle
$card.Text = 'Lucid Snooker：测试已完成'
$card.StartPosition = [System.Windows.Forms.FormStartPosition]::Manual
$card.TopMost = $true
$card.ShowInTaskbar = $true
$card.MinimizeBox = $false
$card.MaximizeBox = $false
$card.BackColor = [System.Drawing.Color]::FromArgb(24, 26, 30)
$card.ClientSize = New-Object System.Drawing.Size(440, 138)
$area = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
$card.StartPosition = [System.Windows.Forms.FormStartPosition]::Manual
$card.Location = New-Object System.Drawing.Point([Math]::Max(0, [int](($area.Width - $card.Width) / 2)), [Math]::Max(0, $area.Top + 90))

$title = New-Object System.Windows.Forms.Label
$title.Text = '测试已完成，证据已上传 GitHub'
$title.ForeColor = [System.Drawing.Color]::FromArgb(240, 240, 240)
$title.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 11, [System.Drawing.FontStyle]::Bold)
$title.Bounds = New-Object System.Drawing.Rectangle(16, 14, 408, 26)
$card.Controls.Add($title)

$detailText = $TaskId
if (-not [string]::IsNullOrWhiteSpace($CommitSha)) { $detailText += [Environment]::NewLine + 'commit ' + $CommitSha.Substring(0, 8) }
$detail = New-Object System.Windows.Forms.Label
$detail.Text = $detailText
$detail.ForeColor = [System.Drawing.Color]::FromArgb(190, 190, 195)
$detail.Font = New-Object System.Drawing.Font('Consolas', 9)
$detail.Bounds = New-Object System.Drawing.Rectangle(16, 46, 408, 46)
$card.Controls.Add($detail)

$hint = New-Object System.Windows.Forms.Label
$hint.Text = '窗口自动关闭；打开桌面入口可查看报告与自检。'
$hint.ForeColor = [System.Drawing.Color]::FromArgb(150, 150, 155)
$hint.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 8)
$hint.Bounds = New-Object System.Drawing.Rectangle(16, 100, 408, 20)
$card.Controls.Add($hint)

$card.Show()
$deadline = (Get-Date).AddSeconds([Math]::Max(3, $Seconds))
while ((Get-Date) -lt $deadline -and $card.Visible) {
    [System.Windows.Forms.Application]::DoEvents()
    Start-Sleep -Milliseconds 100
}
$card.Close()
$card.Dispose()
Write-Output 'LUCID_NOTICE_SHOWN'

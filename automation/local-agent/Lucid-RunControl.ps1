# Lucid Snooker v0.2 local run-control marker reader.
# This file reads only two fixed marker names beneath the current user's agent folder.
function Get-LucidRunControlRequest {
    if ([string]::IsNullOrWhiteSpace($env:LOCALAPPDATA)) {
        throw 'LOCALAPPDATA is unavailable; run-control state cannot be checked safely.'
    }

    $installRoot = [IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'LucidSnookerTestAgent'))
    if (-not (Test-Path -LiteralPath $installRoot -PathType Container)) {
        return 'NONE'
    }

    $rootItem = Get-Item -LiteralPath $installRoot -Force
    if (($rootItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
        throw 'Agent control root reparse point rejected.'
    }

    # Stop takes precedence over pause. Neither marker is removed here.
    foreach ($markerName in @('stop.request', 'pause.request')) {
        $markerPath = Join-Path $installRoot $markerName
        if (Test-Path -LiteralPath $markerPath) {
            $markerItem = Get-Item -LiteralPath $markerPath -Force
            if (-not $markerItem.PSIsContainer -or
                ($markerItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
                throw "Agent control marker is not a regular file: $markerName"
            }
            if ($markerName -eq 'stop.request') { return 'STOP' }
            return 'PAUSE'
        }
    }
    return 'NONE'
}

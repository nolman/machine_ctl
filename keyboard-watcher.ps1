# Polls for Keychron K2 HE USB presence and switches monitor input on change.
# Present (Cable)  -> DP1  (Windows)
# Absent  (BT/Off) -> HDMI1 (Mac)

$ErrorActionPreference = 'Stop'

$VidPid       = 'VID_3434&PID_0E20'
$SwitchScript = Join-Path $PSScriptRoot 'switch.ps1'
$LogPath      = Join-Path $PSScriptRoot 'keyboard-watcher.log'
$PollSeconds  = 1

if (-not (Test-Path $SwitchScript)) {
    throw "switch.ps1 not found at $SwitchScript"
}

function Write-Log($msg) {
    $line = "{0}  {1}" -f (Get-Date -Format 's'), $msg
    Add-Content -Path $LogPath -Value $line
    Write-Host $line
}

function Test-KeychronPresent {
    $d = Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue |
         Where-Object { $_.InstanceId -like "USB\$VidPid*" } |
         Select-Object -First 1
    return [bool]$d
}

# Initialize to current state so we don't fire on startup.
$present = Test-KeychronPresent
Write-Log ("watcher started (pid $PID); initial present=$present")

while ($true) {
    Start-Sleep -Seconds $PollSeconds
    try {
        $now = Test-KeychronPresent
    } catch {
        Write-Log "poll error: $_"
        continue
    }
    if ($now -ne $present) {
        $present = $now
        $target = if ($now) { 'dp1' } else { 'hdmi1' }
        Write-Log "keychron present=$now -> $target"
        try {
            & $SwitchScript $target | ForEach-Object { Write-Log "  $_" }
        } catch {
            Write-Log "switch failed: $_"
        }
    }
}

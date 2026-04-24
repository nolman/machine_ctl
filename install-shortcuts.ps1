# Creates a Desktop shortcut that switches monitor input to Mac (HDMI1),
# bound to Ctrl+F12.

$scriptDir    = $PSScriptRoot
$switchScript = Join-Path $scriptDir 'switch.ps1'
$desktop      = [Environment]::GetFolderPath('Desktop')

if (-not (Test-Path $switchScript)) {
    throw "switch.ps1 not found at $switchScript"
}

$path = Join-Path $desktop 'SwitchMonitor-Mac.lnk'
$sh   = New-Object -ComObject WScript.Shell
$lnk  = $sh.CreateShortcut($path)
$lnk.TargetPath       = 'powershell.exe'
$lnk.Arguments        = "-ExecutionPolicy Bypass -WindowStyle Hidden -File `"$switchScript`" hdmi1"
$lnk.WorkingDirectory = $scriptDir
$lnk.WindowStyle      = 7
$lnk.Hotkey           = 'CTRL+F12'
$lnk.Save()
Write-Host "created: $path  (CTRL+F12 -> hdmi1)"

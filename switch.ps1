param(
    [Parameter(Position = 0)]
    [ValidateSet('dp1', 'dp2', 'hdmi1', 'hdmi2', 'status')]
    [string]$Target = 'status'
)

$map = @{
    'dp1'   = 0x0F
    'dp2'   = 0x10
    'hdmi1' = 0x11
    'hdmi2' = 0x12
}
$reverse = @{}
foreach ($k in $map.Keys) { $reverse[$map[$k]] = $k }

Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;

public static class Dxva2 {
    [StructLayout(LayoutKind.Sequential)]
    public struct PHYSICAL_MONITOR {
        public IntPtr hPhysicalMonitor;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)]
        public string szPhysicalMonitorDescription;
    }

    [DllImport("dxva2.dll")]
    public static extern bool GetNumberOfPhysicalMonitorsFromHMONITOR(IntPtr hMonitor, ref uint pdwNumberOfPhysicalMonitors);
    [DllImport("dxva2.dll")]
    public static extern bool GetPhysicalMonitorsFromHMONITOR(IntPtr hMonitor, uint dwPhysicalMonitorArraySize, [Out] PHYSICAL_MONITOR[] pPhysicalMonitorArray);
    [DllImport("dxva2.dll")]
    public static extern bool DestroyPhysicalMonitors(uint dwPhysicalMonitorArraySize, [In] PHYSICAL_MONITOR[] pPhysicalMonitorArray);
    [DllImport("dxva2.dll")]
    public static extern bool GetVCPFeatureAndVCPFeatureReply(IntPtr hMonitor, byte bVCPCode, IntPtr pvct, out uint pdwCurrentValue, out uint pdwMaximumValue);
    [DllImport("dxva2.dll")]
    public static extern bool SetVCPFeature(IntPtr hMonitor, byte bVCPCode, uint dwNewValue);
    [DllImport("user32.dll")]
    public static extern bool EnumDisplayMonitors(IntPtr hdc, IntPtr lprcClip, MonitorEnumProc lpfnEnum, IntPtr dwData);
    public delegate bool MonitorEnumProc(IntPtr hMonitor, IntPtr hdcMonitor, IntPtr lprcMonitor, IntPtr dwData);
}
"@

$monitors = New-Object System.Collections.ArrayList
$cb = [Dxva2+MonitorEnumProc]{
    param($hMon, $hdc, $rect, $data)
    $count = 0
    [void][Dxva2]::GetNumberOfPhysicalMonitorsFromHMONITOR($hMon, [ref]$count)
    if ($count -gt 0) {
        $arr = New-Object 'Dxva2+PHYSICAL_MONITOR[]' $count
        [void][Dxva2]::GetPhysicalMonitorsFromHMONITOR($hMon, $count, $arr)
        foreach ($pm in $arr) { [void]$monitors.Add($pm) }
    }
    return $true
}
[void][Dxva2]::EnumDisplayMonitors([IntPtr]::Zero, [IntPtr]::Zero, $cb, [IntPtr]::Zero)

if ($monitors.Count -eq 0) { Write-Error "No physical monitors found"; exit 1 }

$VCP = 0x60
try {
    $mon = $monitors[0].hPhysicalMonitor

    if ($Target -eq 'status') {
        $cur = 0; $max = 0
        $ok = [Dxva2]::GetVCPFeatureAndVCPFeatureReply($mon, $VCP, [IntPtr]::Zero, [ref]$cur, [ref]$max)
        if ($ok) {
            $label = if ($reverse.ContainsKey([int]$cur)) { $reverse[[int]$cur] } else { '?' }
            Write-Host ("current: 0x{0:X2} ({1})" -f $cur, $label)
        } else {
            Write-Error "DDC/CI read failed"
            exit 1
        }
    } else {
        $val = $map[$Target]
        $ok = [Dxva2]::SetVCPFeature($mon, $VCP, [uint32]$val)
        if ($ok) { Write-Host ("-> {0} (0x{1:X2})" -f $Target, $val) }
        else { Write-Error "DDC/CI set failed"; exit 1 }
    }
} finally {
    $arr = [Dxva2+PHYSICAL_MONITOR[]]$monitors.ToArray([Dxva2+PHYSICAL_MONITOR])
    [void][Dxva2]::DestroyPhysicalMonitors($arr.Length, $arr)
}

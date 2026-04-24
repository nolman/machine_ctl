param(
    [ValidateSet('get', 'set')]
    [string]$Action = 'get',
    [int]$Value
)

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
$callback = [Dxva2+MonitorEnumProc]{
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

[void][Dxva2]::EnumDisplayMonitors([IntPtr]::Zero, [IntPtr]::Zero, $callback, [IntPtr]::Zero)

if ($monitors.Count -eq 0) {
    Write-Error "No physical monitors found"
    exit 1
}

$VCP_INPUT_SOURCE = 0x60

try {
    for ($i = 0; $i -lt $monitors.Count; $i++) {
        $mon = $monitors[$i]
        Write-Host "Monitor $i`: $($mon.szPhysicalMonitorDescription)"

        if ($Action -eq 'get') {
            $current = 0
            $max = 0
            $ok = [Dxva2]::GetVCPFeatureAndVCPFeatureReply($mon.hPhysicalMonitor, $VCP_INPUT_SOURCE, [IntPtr]::Zero, [ref]$current, [ref]$max)
            if ($ok) {
                Write-Host ("  VCP 0x60 (input) current: 0x{0:X2} ({0})  max: 0x{1:X2}" -f $current, $max)
            } else {
                Write-Host "  GetVCPFeature failed (monitor may not support DDC/CI or this VCP code)"
            }
        } elseif ($Action -eq 'set') {
            if (-not $PSBoundParameters.ContainsKey('Value')) {
                Write-Error "Set requires -Value <int>"
                exit 1
            }
            $ok = [Dxva2]::SetVCPFeature($mon.hPhysicalMonitor, $VCP_INPUT_SOURCE, [uint32]$Value)
            if ($ok) {
                Write-Host ("  Set VCP 0x60 -> 0x{0:X2} ({0})" -f $Value)
            } else {
                Write-Host "  SetVCPFeature failed"
            }
        }
    }
} finally {
    $arr = [Dxva2+PHYSICAL_MONITOR[]]$monitors.ToArray([Dxva2+PHYSICAL_MONITOR])
    [void][Dxva2]::DestroyPhysicalMonitors($arr.Length, $arr)
}

Get-WmiObject WmiMonitorID -Namespace root\wmi | ForEach-Object {
    $name = ($_.UserFriendlyName | Where-Object { $_ -ne 0 } | ForEach-Object { [char]$_ }) -join ''
    $manu = ($_.ManufacturerName | Where-Object { $_ -ne 0 } | ForEach-Object { [char]$_ }) -join ''
    $serial = ($_.SerialNumberID | Where-Object { $_ -ne 0 } | ForEach-Object { [char]$_ }) -join ''
    [PSCustomObject]@{
        Name         = $name
        Manufacturer = $manu
        Serial       = $serial
        InstanceName = $_.InstanceName
    }
} | Format-List

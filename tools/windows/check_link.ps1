param(
    [string]$TargetIp = '192.168.2.99'
)

$ErrorActionPreference = 'Continue'
$lines = [System.Collections.Generic.List[string]]::new()
function Add-ReportLine {
    param([string]$Text)
    $lines.Add($Text)
}

Add-ReportLine "PYNQ-Z2 Windows link check - $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz')"
Add-ReportLine "Target IP: $TargetIp"
Add-ReportLine ''
Add-ReportLine '=== Network adapters (Get-NetAdapter) ==='
$adapters = @(Get-NetAdapter -ErrorAction Continue)
$addresses = @(Get-NetIPAddress -AddressFamily IPv4 -ErrorAction Continue)
foreach ($adapter in $adapters) {
    $highlight = if (@($addresses | Where-Object { $_.InterfaceIndex -eq $adapter.ifIndex -and $_.IPAddress -eq '192.168.2.1' }).Count -gt 0) { ' [PC 192.168.2.1]' } else { '' }
    Add-ReportLine ("{0}{1} | Status: {2} | Link speed: {3}" -f $adapter.Name, $highlight, $adapter.Status, $adapter.LinkSpeed)
    $adapterAddresses = @($addresses | Where-Object { $_.InterfaceIndex -eq $adapter.ifIndex })
    if ($adapterAddresses.Count -eq 0) {
        Add-ReportLine '  IPv4: (none)'
    } else {
        foreach ($address in $adapterAddresses) {
            Add-ReportLine ("  IPv4: {0}/{1}" -f $address.IPAddress, $address.PrefixLength)
        }
    }
}

Add-ReportLine ''
Add-ReportLine '=== ARP entries containing 192.168.2 ==='
$arpLines = @(arp -a 2>&1 | Where-Object { $_ -match '192\.168\.2' })
if ($arpLines.Count -eq 0) { Add-ReportLine '(none)' } else { foreach ($line in $arpLines) { Add-ReportLine ([string]$line) } }

Add-ReportLine ''
Add-ReportLine "=== ping -n 4 $TargetIp ==="
$pingLines = @(ping -n 4 $TargetIp 2>&1)
foreach ($line in $pingLines) { Add-ReportLine ([string]$line) }

$reportPath = Join-Path $PSScriptRoot ("check_link_{0}.txt" -f (Get-Date -Format 'yyyyMMdd_HHmmss'))
Add-ReportLine ''
Add-ReportLine "Report saved: $reportPath"
$lines | Set-Content -LiteralPath $reportPath -Encoding UTF8
$lines | ForEach-Object { Write-Output $_ }

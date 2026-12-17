#requires -Modules DnsServer,DhcpServer
[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string] $DnsServer,
    [Parameter(Mandatory)] [string] $DhcpServer,
    [Parameter(Mandatory)] [string] $DomainName,
    [Parameter(Mandatory)] [string] $ClientScopeId,
    [string] $ReverseZoneName,
    [string] $ExpectedDnsServer,
    [switch] $SkipDhcpLeaseQuery
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$failures = 0

function Report-Check {
    param([string]$Name, [scriptblock]$Action)
    try {
        $result = & $Action
        Write-Host "PASS: $Name" -ForegroundColor Green
        if ($null -ne $result) { $result | Format-List | Out-Host }
    } catch {
        $script:failures++
        Write-Host "FAIL: $Name — $($_.Exception.Message)" -ForegroundColor Red
    }
}

Report-Check 'DNS service reachable and forward zone exists' {
    $zones = Get-DnsServerZone -ComputerName $DnsServer
    $zone = $zones | Where-Object { $_.ZoneName -eq $DomainName }
    if (-not $zone) { throw "No zone named $DomainName on $DnsServer" }
    $zone | Select-Object ZoneName,ZoneType,IsDsIntegrated,DynamicUpdate
}

Report-Check 'DNS SRV records resolve for domain controllers' {
    $records = Resolve-DnsName -Name "_ldap._tcp.dc._msdcs.$DomainName" -Type SRV -Server $DnsServer -ErrorAction Stop
    if (-not ($records | Where-Object Type -eq 'SRV')) { throw 'No SRV records returned.' }
    $records | Select-Object Name,NameTarget,Port
}

if ($ReverseZoneName) {
    Report-Check 'Reverse zone exists' {
        $zone = Get-DnsServerZone -ComputerName $DnsServer | Where-Object ZoneName -eq $ReverseZoneName
        if (-not $zone) { throw "No reverse zone named $ReverseZoneName" }
        $zone | Select-Object ZoneName,ZoneType,IsDsIntegrated,DynamicUpdate
    }
}

Report-Check 'DHCP scope exists and is active' {
    $scope = Get-DhcpServerv4Scope -ComputerName $DhcpServer -ScopeId $ClientScopeId
    if (-not $scope) { throw "No IPv4 scope $ClientScopeId on $DhcpServer" }
    if ($scope.State -ne 'Active') { throw "Scope state is $($scope.State), not Active" }
    $scope | Select-Object ScopeId,Name,StartRange,EndRange,SubnetMask,State
}

Report-Check 'DHCP options include expected router and DNS values' {
    $options = Get-DhcpServerv4OptionValue -ComputerName $DhcpServer -ScopeId $ClientScopeId
    $router = $options | Where-Object OptionId -eq 3
    $dns = $options | Where-Object OptionId -eq 6
    $domain = $options | Where-Object OptionId -eq 15
    if (-not $router) { throw 'Scope option 003 (router) is missing.' }
    if (-not $dns) { throw 'Scope option 006 (DNS server) is missing.' }
    if (-not $domain) { throw 'Scope option 015 (DNS domain name) is missing.' }
    if ($ExpectedDnsServer -and ($ExpectedDnsServer -notin @($dns.Value | ForEach-Object { [string]$_ }))) {
        throw "Expected DNS $ExpectedDnsServer not found in option 006."
    }
    [pscustomobject]@{ Router = ($router.Value -join ', '); DNS = ($dns.Value -join ', '); Domain = ($domain.Value -join ', ') }
}

if (-not $SkipDhcpLeaseQuery) {
    Report-Check 'DHCP server returns leases for scope' {
        Get-DhcpServerv4Lease -ComputerName $DhcpServer -ScopeId $ClientScopeId -ErrorAction Stop |
            Select-Object -First 5 IPAddress,HostName,ClientId,AddressState
    }
}

if ($failures -gt 0) {
    Write-Error "$failures check(s) failed. Investigate service state, permissions, DNS reachability, scope configuration, and firewall policy."
    exit 1
}
Write-Output 'All requested DNS/DHCP checks passed. This confirms only the checks performed, not end-to-end domain health.'

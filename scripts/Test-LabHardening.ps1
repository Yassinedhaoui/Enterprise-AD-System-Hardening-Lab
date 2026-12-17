[CmdletBinding()]
param(
    [switch] $RequireNlaWhenRdpEnabled,
    [switch] $IncludePolicyReports
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Continue'
$findings = [System.Collections.Generic.List[object]]::new()

function Add-Finding {
    param([ValidateSet('PASS','FAIL','REVIEW','INFO')][string]$Status, [string]$Control, [string]$Evidence)
    $findings.Add([pscustomobject]@{ Status = $Status; Control = $Control; Evidence = $Evidence })
}

# ActiveStore shows the effective firewall profile state, including policy-applied settings.
try {
    $profiles = Get-NetFirewallProfile -PolicyStore ActiveStore -ErrorAction Stop
    foreach ($profile in $profiles) {
        $status = if ($profile.Enabled) { 'PASS' } else { 'FAIL' }
        Add-Finding $status "Windows Firewall ($($profile.Name))" "Enabled=$($profile.Enabled); DefaultInboundAction=$($profile.DefaultInboundAction); DefaultOutboundAction=$($profile.DefaultOutboundAction)"
    }
} catch { Add-Finding 'REVIEW' 'Windows Firewall' "Could not query effective profiles: $($_.Exception.Message)" }

# SMB server setting applies to the SMB server role on this host; feature state can differ by OS.
try {
    $smb = Get-SmbServerConfiguration -ErrorAction Stop
    $status = if ($smb.EnableSMB1Protocol) { 'FAIL' } else { 'PASS' }
    Add-Finding $status 'SMBv1 server protocol' "EnableSMB1Protocol=$($smb.EnableSMB1Protocol)"
} catch { Add-Finding 'REVIEW' 'SMBv1 server protocol' "Could not query SMB server configuration: $($_.Exception.Message)" }

# RDP is not required on all hosts. If enabled, require NLA as a baseline check.
try {
    $rdp = Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server' -Name fDenyTSConnections -ErrorAction Stop
    $rdpEnabled = ($rdp.fDenyTSConnections -eq 0)
    if (-not $rdpEnabled) {
        Add-Finding 'PASS' 'Remote Desktop exposure' 'RDP is disabled by the local registry setting.'
    } else {
        $tcp = Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp' -Name UserAuthentication -ErrorAction SilentlyContinue
        $nla = ($null -ne $tcp -and $tcp.UserAuthentication -eq 1)
        if ($nla) { Add-Finding 'PASS' 'RDP Network Level Authentication' 'RDP is enabled and UserAuthentication=1; confirm firewall source restrictions separately.' }
        elseif ($RequireNlaWhenRdpEnabled) { Add-Finding 'FAIL' 'RDP Network Level Authentication' 'RDP enabled but NLA is not confirmed.' }
        else { Add-Finding 'REVIEW' 'RDP Network Level Authentication' 'RDP enabled; NLA is not confirmed. Verify policy, firewall scope, and account rights.' }
    }
} catch { Add-Finding 'REVIEW' 'Remote Desktop' "Could not query RDP settings: $($_.Exception.Message)" }

# Audit policy output is localized and is therefore reported for human review, not parsed as a pass/fail.
try {
    $audit = & auditpol.exe /get /category:* 2>&1
    if ($LASTEXITCODE -eq 0) {
        Add-Finding 'INFO' 'Advanced audit policy' 'See auditpol output below; compare with the approved baseline for this OS.'
        $audit | ForEach-Object { Write-Output $_ }
    } else { Add-Finding 'REVIEW' 'Advanced audit policy' "auditpol returned exit code $LASTEXITCODE" }
} catch { Add-Finding 'REVIEW' 'Advanced audit policy' "Could not run auditpol: $($_.Exception.Message)" }

if ($IncludePolicyReports) {
    Write-Output "`n--- Computer Group Policy summary (gpresult /scope computer /r) ---"
    & gpresult.exe /scope computer /r
    Write-Output "`n--- User Group Policy summary (gpresult /scope user /r) ---"
    & gpresult.exe /scope user /r
}

Write-Output "`n--- Hardening check summary ---"
$findings | Format-Table -AutoSize -Wrap | Out-String | Write-Output
$failed = @($findings | Where-Object Status -eq 'FAIL').Count
$review = @($findings | Where-Object Status -eq 'REVIEW').Count
Write-Output "FAIL findings: $failed; REVIEW findings: $review. This script is a limited local check, not a security certification or full GPO audit. Confirm resultant policy, firewall rule scope, SMB client state, patch status, audit retention, and domain controls separately."
if ($failed -gt 0) { exit 1 }

# Verification checklist and evidence record

Run checks from the appropriate host/context. Replace placeholders first. Mark a result only after performing the check; this repository contains no test output or assertion that these checks have passed.

## 1. Domain controller and directory

- [ ] Confirm AD DS, DNS, and (if installed) DHCP services are running and startup configuration is appropriate.
- [ ] Run from a DC or management host with required tools:

```powershell
dcdiag /v
dcdiag /test:dns /v
repadmin /replsummary                 # if more than one DC
Get-ADDomain
Get-ADForest
Get-ADGroupMember 'Domain Admins'
```

Review errors, replication status, time, DNS registration and privileged membership; do not paste sensitive account data into public issues.

## 2. DNS and DHCP

- [ ] Client NIC points only to internal AD DNS; check with `ipconfig /all`.
- [ ] Resolve DC and SRV records against internal DNS:

```powershell
Resolve-DnsName <DC-FQDN> -Server <INTERNAL-DNS-IP>
Resolve-DnsName -Type SRV _ldap._tcp.dc._msdcs.<AD-DNS-DOMAIN> -Server <INTERNAL-DNS-IP>
nslookup <DC-FQDN> <INTERNAL-DNS-IP>
```

- [ ] Confirm forward and reverse zones, secure dynamic update configuration, and approved forwarders.
- [ ] Confirm DHCP server authorization, active scope, exclusions/reservations, lease, and options 003/006/015:

```powershell
Get-DhcpServerInDC
Get-DhcpServerv4Scope -ComputerName <DHCP-SERVER>
Get-DhcpServerv4OptionValue -ComputerName <DHCP-SERVER> -ScopeId <CLIENT-SUBNET-ID>
Get-DhcpServerv4Lease -ComputerName <DHCP-SERVER> -ScopeId <CLIENT-SUBNET-ID>
ipconfig /release
ipconfig /renew
ipconfig /all
```

For a routed VLAN, verify relay/IP helper configuration and return path. Ensure only intended DHCP servers answer.

## 3. Client domain join and Group Policy

- [ ] Confirm address, gateway, DNS and time are correct before joining.
- [ ] Join a disposable client to the intended domain; confirm computer account OU placement.
- [ ] Run `nltest /dsgetdc:<AD-DNS-DOMAIN>` and `nltest /sc_verify:<AD-DNS-DOMAIN>`.
- [ ] Run `gpupdate /force`, then `gpresult /scope computer /r` and `gpresult /scope user /r`. Save `gpresult /h <SAFE-LOCAL-PATH>` for review.
- [ ] Confirm expected GPOs applied and unexpected GPOs/denied filters are understood. Inspect Group Policy operational log.
- [ ] Test user logon, authorized file/application access, update behavior, local admin restrictions and support/rollback path.

## 4. Network and edge firewall

From an approved client, test only planned services and destinations:

```powershell
Test-NetConnection <DC-FQDN> -Port 53
Test-NetConnection <DC-FQDN> -Port 88
Test-NetConnection <DC-FQDN> -Port 389
Test-NetConnection <DC-FQDN> -Port 445
```

`Test-NetConnection` tests a TCP connection only; it does not validate UDP, application semantics, all dynamic RPC ports, or successful authentication. Use DNS queries, domain join, secure-channel and policy tests as well. Confirm:

- [ ] Allowed traffic (DNS, authentication, policy, management as explicitly designed) works from approved source VLANs.
- [ ] Client-to-management, guest-to-internal, and WAN-to-DC/admin traffic is denied as designed, including IPv6 paths if enabled.
- [ ] Firewall logs show the expected interface, policy/rule, source/destination, and action; avoid broad `any/any` exceptions.
- [ ] DHCP relay, gateway routing, NAT/egress, VLAN tags and return routes are correct.

## 5. Local hardening checks

```powershell
Get-NetFirewallProfile -PolicyStore ActiveStore | Format-Table Name,Enabled,DefaultInboundAction,DefaultOutboundAction
Get-SmbServerConfiguration | Select-Object EnableSMB1Protocol,EnableSecuritySignature,RequireSecuritySignature
Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server' -Name fDenyTSConnections
Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp' -Name UserAuthentication
auditpol /get /category:*
```

Run `scripts/Test-LabHardening.ps1` elevated on the target to collect a limited posture summary. A successful script exit is not proof of full compliance; validate SMB client configuration, effective GPO, firewall rule scope, OS patch state, account policy, and audit retention separately.

## Troubleshooting quick map

| Symptom | First checks |
|---|---|
| Domain join cannot find domain | Client uses internal DNS; SRV lookup succeeds; DC reachable; time skew; firewall policy/logs |
| Logon/Kerberos failure | Time hierarchy/skew, DNS records, account status/lockout, `nltest`, System/Security logs |
| GPO not applied | OU/link, security filtering, inheritance/WMI filter, replication, SYSVOL/NETLOGON reachability, `gpresult` |
| No DHCP lease on routed client VLAN | Relay target, firewall policy, scope state/free addresses, DHCP authorization, helper/return route, rogue server |
| DNS resolves inconsistently | NIC DNS order, stale records, zone replication/dynamic update, cache, forwarder, split-horizon design |
| Firewall flow unexpectedly denied/allowed | Ingress interface, rule order, aliases, IPv6, NAT, state table, logs, policy lookup |

## Evidence log template

| Date/time (UTC) | Host/OS/build | Check and command | Expected criterion | Actual result | Ticket/change/remediation |
|---|---|---|---|---|---|
| `<YYYY-MM-DD HH:MM>` | `<sanitized>` | `<command>` | `<criterion>` | `<actual; no secrets>` | `<reference>` |

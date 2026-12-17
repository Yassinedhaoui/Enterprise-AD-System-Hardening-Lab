# Implementation guide

Use an isolated lab and take snapshots before role installation, forest promotion, GPO enforcement, or firewall changes. Commands below are examples, not a substitute for the version-specific Windows Server deployment documentation.

## 1. Plan and prepare

1. Select unique private subnets and document VLANs, gateways, server IPs, DNS name, time source, and recovery route in `architecture/topology.md`.
2. Build firewall and switch/VLAN configuration first. Ensure console access remains available if a policy locks out remote access.
3. Patch the server, set hostname (example `DC01`), configure static IP, preferred DNS during initial promotion as appropriate, and verify time.
4. Keep local administrator credentials and DSRM password in an approved password vault; never add them to scripts or Git.

## 2. AD DS and DNS

On a clean Windows Server host, use Server Manager or the supported PowerShell role cmdlets. Example sequence (review and adapt):

```powershell
Install-WindowsFeature AD-Domain-Services,DNS -IncludeManagementTools
# Forest promotion is intentionally not automated in this sample guide.
# Use Server Manager or Install-ADDSForest with your approved DNS/forest options.
```

Choose a DNS domain deliberately and verify the NetBIOS name. After promotion and restart:

- Confirm AD DS/DNS services and `dcdiag /test:dns /v`.
- Confirm AD-integrated forward zone, `_msdcs` records, and SRV record resolution.
- Configure secure dynamic updates and a reverse lookup zone for the exact server/client subnet(s) if reverse resolution is needed.
- Configure upstream DNS forwarders at the DNS service. Do not put ISP/public resolvers as alternate DNS on domain-joined NICs.
- If adding DC02, verify replication, site/subnet configuration, DNS, backup, and time hierarchy.

## 3. OUs, groups, and users

Review `scripts/New-LabDirectory.ps1`; update the OU path and group names for the organization's role model. Run from an elevated session with the ActiveDirectory module and suitable delegated permissions. Use `-WhatIf` first. The script creates OU containers, role groups, and optional named test users; it prompts for a temporary password only when user creation is requested. Change that password at first logon and avoid real employee data.

Keep user/computer objects in separate OUs so policy scope is understandable. Use global role groups and resource/domain-local groups where appropriate (AGDLP/AGUDLP patterns); do not grant rights directly to individual users. Never make routine accounts Domain Admins. Delegation should be documented, scoped to selected OUs, and tested.

Example invocation from an authorized PowerShell session (replace the DN and review group intent):

```powershell
$testUsers = @(
    @{ SamAccountName = 'lab.user01'; GivenName = 'Lab'; Surname = 'User01'; OU = 'Users'; Groups = @() }
)
.\scripts\New-LabDirectory.ps1 -BaseDn 'DC=corp,DC=example,DC=test' -Users $testUsers -WhatIf
# After reviewing the planned changes, repeat without -WhatIf to perform them.
.\scripts\New-LabDirectory.ps1 -BaseDn 'DC=corp,DC=example,DC=test' -Users $testUsers
```

The example creates a disposable test identity and prompts for its temporary password. Do not reuse that password. With no `-Users` argument the script creates only the lab OU/group structure. It does not assign delegated ACLs or place real users in privileged groups.

## 4. DNS and DHCP

DHCP role may be installed on the DC in a small disposable lab, but a dedicated member server provides clearer role separation. In AD, authorize the DHCP server before serving clients. Create one scope per client subnet with correct mask, start/end range, exclusions, lease duration, reservation policy and options:

- 003 Router: that subnet's firewall gateway.
- 006 DNS Servers: internal AD DNS addresses only.
- 015 DNS Domain Name: the AD DNS suffix for domain clients.

Configure DNS dynamic update credentials/behavior to avoid insecure updates. Add a reverse zone and DHCP DNS registration settings where appropriate. Configure the firewall's DHCP relay/IP helper toward the DHCP service for routed client VLANs. Test with one client before expanding; ensure there is only one authorized DHCP server per broadcast domain.

## 5. Group Policy

Use Group Policy Management to create separate, clearly named GPOs. Follow `gpo-baselines/baseline-settings.md`. Back up baseline GPOs and capture links, filtering, inheritance, and precedence. Begin with a pilot OU/group; test policy conflicts, event logs, remote support access, applications, and rollback. Security filtering and WMI filters are powerful and easy to mis-scope.

A GPO can configure Windows Firewall, audit policies, account policies (domain account policies normally belong at the domain level or use fine-grained password policies), RDP restrictions, removable storage, SMBv1, screen lock, and update behavior. Do not disable a service/protocol until dependent systems have been inventoried. Use Microsoft security baselines as version-specific references rather than copying settings without review.

## 6. pfSense / FortiGate segmentation

Create VLAN interfaces and gateway addresses matching the topology. Use the firewall as L3 gateway, then add ordered, logged, source/destination-specific rules for required DNS, DHCP relay, authentication, policy and approved management traffic. Deny unsolicited guest-to-internal and client-to-management access. Restrict firewall administration to a dedicated management subnet and named admin accounts. Keep WAN inbound blocked unless there is an explicit, reviewed service requirement (a domain controller is not a public-facing service).

See `firewall/pfsense.md` and `firewall/fortigate.md`. Their rule/CLI examples are templates and must be adapted to platform version, interface names, address objects, NAT and any upstream network. Validate routing, relay, DNS and each allow/deny case from both sides.

## 7. Verification and operations

Use `verification/checklist.md` and the provided diagnostic scripts. Run the DNS/DHCP checks from a Windows management host with the DNS Server and DHCP Server PowerShell modules available, and appropriate read permissions:

```powershell
.\scripts\Test-LabDnsDhcp.ps1 -DnsServer '<DC-FQDN>' -DhcpServer '<DHCP-SERVER>' -DomainName '<AD-DNS-DOMAIN>' -ClientScopeId '<CLIENT-SUBNET-ID>' -ExpectedDnsServer '<INTERNAL-DNS-IP>'
```

On each endpoint or server, run the local hardening review from an elevated PowerShell session:

```powershell
.\scripts\Test-LabHardening.ps1 -IncludePolicyReports
```

Capture sanitized evidence and record actual result/date/version. Review Windows DNS Server, DHCP Server, Directory Service, System, Security, Group Policy operational logs and firewall logs. Set up system-state backups and a restore test before considering the lab complete.

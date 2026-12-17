# Enterprise AD & System Hardening Lab

**Personal Lab · Windows Server Administration · Security & Firewalls · Systems & Virtualization**

A reproducible portfolio lab for centralized identity, name/address services, Group Policy hardening, endpoint troubleshooting, and policy-controlled network segmentation. This repository contains implementation notes and parameterized PowerShell examples; it does **not** claim that a deployment or test has been run. Replace every `<PLACEHOLDER>` and sample value with values from your isolated lab before execution.

> **Safety:** Build this in an isolated virtual network. Do not expose domain controllers or management interfaces to the public Internet. Review scripts and firewall rules, take VM snapshots, and test changes with a non-production account/client before broad rollout. Windows Server role/GPO behavior varies by version and licensing.

## Problem & objectives

Enterprise environments depend on centralized identity and policy. The lab exercises directory services, name resolution, and group-based hardening on Windows Server, with edge firewall controls to constrain traffic between VLANs and toward the WAN.

Objectives:

- Design an AD DS domain with OU boundaries, role-based security groups, least privilege, and delegated administration.
- Deliver internal DNS and DHCP with secure dynamic updates, forward/reverse lookups, and documented scopes/options.
- Apply and verify layered computer/user policy: account, audit, host firewall, remote administration, removable media, and legacy protocol controls.
- Segment server, client, management, and optional guest networks using pfSense or FortiGate policy.
- Record repeatable validation and troubleshooting evidence without publishing secrets or fabricated results.

## Repository map

```text
.
├── README.md
├── .gitignore
├── architecture/
│   ├── topology.md                 # IP/VLAN plan and design choices
│   ├── topology-gns3.png           # GNS3-style topology image
│   └── data-flow.md                # DNS, DHCP, authentication and firewall flows
├── docs/
│   ├── implementation-guide.md     # build sequence and operational notes
│   └── lessons-and-roadmap.md      # lessons learned template and next steps
├── firewall/
│   ├── pfsense.md                  # pfSense interface/rule reference
│   └── fortigate.md                # FortiGate policy reference/CLI skeleton
├── gns3/
│   ├── README.md                   # GNS3 node inventory, wiring, VLANs and build steps
│   └── topology.svg                # editable vector topology reference
├── gpo-baselines/
│   └── baseline-settings.md        # settings, scope, caveats and rollout
├── scripts/
│   ├── New-LabDirectory.ps1        # OU, groups and optional users
│   ├── Test-LabDnsDhcp.ps1         # DNS/DHCP health checks
│   └── Test-LabHardening.ps1       # endpoint/DC posture evidence checks
└── verification/
    └── checklist.md                # repeatable checks and evidence log template
```

## Architecture at a glance

The domain controller provides AD DS and integrated DNS. DHCP may run on the DC for a small isolated lab, or on a dedicated authorized server; clients in routed VLANs require a DHCP relay/IP helper at the L3 gateway. Clients use only internal AD DNS. The firewall routes between VLANs and applies least-privilege rules; it is not a replacement for Windows host firewall or AD authorization. View the [GNS3-style topology image](architecture/topology-gns3.png). For an appliance-level build plan with GNS3 nodes, interface wiring, switch VLAN example, and firewall workflow, see [`gns3/README.md`](gns3/README.md).

```text
                      Internet / WAN
                            |
                   [pfSense or FortiGate]
                    L3 gateway + policy
             _________|___________|___________
            |         |           |           |
      VLAN 10     VLAN 20     VLAN 99     VLAN 30 (optional)
      Servers     Clients     Management    Guest/Untrusted
       |             |           |              |
   DC01: AD DS,   WS01/WS02   Admin workstation  Internet only
   DNS, DHCP*     domain joined; RSAT as needed

   *DHCP can be separate. Configure DHCP relay from routed client VLANs
   to the authorized DHCP server if the server is not on that VLAN.
```

### Sample addressing plan (replace before use)

These private subnets are illustrative only. Keep the chosen ranges unique across VPNs, home/office networks, and virtual switches.

| VLAN | Purpose | Sample network / gateway | Example static/reserved addresses | DHCP guidance |
|---|---|---|---|---|
| 10 | Servers | `10.20.10.0/24`, GW `10.20.10.1` | DC/DNS/DHCP `10.20.10.10`; member server `.20` | Static or reservation; exclude infrastructure |
| 20 | Domain clients | `10.20.20.0/24`, GW `10.20.20.1` | — | `10.20.20.100–199`; option 003 gateway `.1`, 006 DNS `.10`, 015 `<AD-DNS-DOMAIN>` |
| 30 | Guest/untrusted (optional) | `10.20.30.0/24`, GW `10.20.30.1` | — | Guest DHCP; no route to internal networks |
| 99 | Admin/management | `10.20.99.0/24`, GW `10.20.99.1` | Admin jump host `10.20.99.10` | Prefer static/reserved; restrict management-plane access |

**Domain placeholders:** `<AD-DNS-DOMAIN>` (example only: `corp.example.test`), `<NETBIOS-NAME>`, `<DC-FQDN>`, `<DHCP-SERVER>`, and `<AUTHORIZED-ADMIN-GROUP>`. `.test` is reserved for testing; do not use a real organization domain without approval. In a production-like design, choose an owned subdomain and plan DNS ownership carefully.

## Implementation sequence

1. **Prepare and isolate:** Create a host-only/internal virtual switch and firewall VM; document hypervisor, server/client OS versions, snapshots, VLAN support, and recovery path. Set unique static IPs for gateways and servers. Never bridge a lab DC directly to an untrusted network.
2. **Build Windows Server:** Patch, set hostname and static IP, configure time source, and install AD DS/DNS. Promote the first server to a new forest using a planned DNS name. Store the Directory Services Restore Mode (DSRM) password securely; it is not in this repository. See [implementation guide](docs/implementation-guide.md).
3. **Design directory:** Create role-based OUs, groups, and test users with `scripts/New-LabDirectory.ps1`. Run first with `-WhatIf`; review distinguished names and group membership before actual changes. Delegate only narrowly scoped tasks; avoid routine use of Domain Admins.
4. **DNS:** Verify AD-integrated forward zone and `_msdcs` records, create a reverse zone matching the actual subnet if appropriate, configure secure dynamic updates, and set approved forwarders. Do not configure public DNS directly on domain members/DC NICs; use internal DNS and forward from the DNS service.
5. **DHCP:** Authorize the Windows DHCP server in AD, create non-overlapping scopes, exclusions/reservations, and options 003/006/015. Use internal DNS server IPs only. Configure firewall DHCP relay on routed client VLANs. Avoid competing DHCP services on the same segment.
6. **Join endpoints:** Confirm client DNS points to internal DNS and time is in sync, then join the intended domain. Place computer and user objects in their delegated OUs. Install RSAT only on approved admin workstations.
7. **Create and stage GPOs:** Follow [baseline settings](gpo-baselines/baseline-settings.md). Separate computer and user policies, link at the narrowest OU, use security filtering intentionally, and start with audit/report-only or a pilot group. Back up GPOs and test rollback before enforcement.
8. **Segment at the edge:** Configure VLAN interfaces, DHCP relay, routing and explicit inter-VLAN rules using the [pfSense](firewall/pfsense.md) or [FortiGate](firewall/fortigate.md) reference. Permit required AD/DNS/DHCP traffic from approved sources; deny lateral access by default. Do not expose LDAP/SMB/RDP from WAN.
9. **Validate and record:** Follow [verification checklist](verification/checklist.md), collect sanitized command output/screenshots, and write actual date, OS/build, result and remediation. Remove hostnames, usernames, public IPs, domain secrets and tokens from public evidence.

## Security controls in scope

- **Identity:** Separate named admin and standard-user accounts; role-based groups; least privilege; scoped delegation; strong password/lockout policy; privileged access restrictions; disable or remove stale test identities.
- **AD:** Keep domain controllers in a protected server VLAN; restrict interactive logon and remote management; patch promptly; audit directory and privileged-group changes; back up system state and test recovery.
- **DNS/DHCP:** Secure dynamic DNS updates; restrict zone transfers; use authorized DHCP only; audit DHCP administration; prevent rogue-client access where supported. Scope DHCP options narrowly.
- **Endpoints/GPO:** Windows Defender Firewall enabled with inbound deny-by-default; auditing; SMBv1 disabled after compatibility checks; RDP limited to approved admin sources and Network Level Authentication; removable-storage controls based on business need; secure screen lock and update policy.
- **Network:** VLAN segmentation, explicit allow rules, deny/log rules for prohibited flows, egress control where practical, management-plane ACLs, and no implicit guest-to-internal access. Maintain a documented emergency rollback path.
- **Operations:** Change control, backups, time synchronization, event review, vulnerability/patch tracking, and sanitized evidence. Policy examples are starting points, not a compliance certification.

## Verification & troubleshooting

Use elevated PowerShell where required. Examples are commands to run; no output is implied.

```powershell
# Domain controller / domain health
 dcdiag /v
 dcdiag /test:dns /v
 nltest /dsgetdc:<AD-DNS-DOMAIN>
 nltest /sc_verify:<AD-DNS-DOMAIN>

# Client identity, IP, DNS and Group Policy
 ipconfig /all
 ipconfig /renew
 nltest /dsgetdc:<AD-DNS-DOMAIN>
 gpupdate /force
 gpresult /scope computer /r
 gpresult /scope user /r
 gpresult /h "$env:TEMP\gpresult.html"

# Reachability checks (run from a client; replace names/ports)
 Test-NetConnection <DC-FQDN> -Port 53
 Test-NetConnection <DC-FQDN> -Port 88
 Test-NetConnection <DC-FQDN> -Port 389
 Resolve-DnsName -Server <INTERNAL-DNS-IP> <DC-FQDN>
 nslookup -type=SRV _ldap._tcp.dc._msdcs.<AD-DNS-DOMAIN> <INTERNAL-DNS-IP>

# Server role checks
 Get-Service NTDS,DNS,DHCPServer
 Get-DnsServerZone
 Get-DhcpServerv4Scope -ComputerName <DHCP-SERVER>
 Get-DhcpServerv4Lease -ComputerName <DHCP-SERVER> -ScopeId <CLIENT-SUBNET-ID>
```

Ports should be validated against current Microsoft guidance and the actual design. AD may require RPC endpoint mapper and dynamic RPC, Kerberos, LDAP/LDAPS, SMB, DNS, and time services; a simplistic single-port test does not prove domain health. See [verification checklist](verification/checklist.md) and [data flows](architecture/data-flow.md).

## Lessons learned & future improvements

Capture real observations in [lessons and roadmap](docs/lessons-and-roadmap.md): what failed, evidence, root cause, fix, and prevention. Suggested next increments: a second DC and replication/DNS failover; dedicated DHCP; Windows LAPS; tiered admin/jump host; certificate services only with a documented PKI threat model; centralized logs/SIEM; automated GPO backup/drift reports; IPv6 plan; tested restore exercise; infrastructure-as-code for VM/network provisioning; and formal firewall rule review. Do not claim completion until implemented and verified.

## Git and GitHub upload guide

For a **new local project directory** only, replace the URL with your repository URL and run:

```bash
git init
git add .gitignore README.md architecture docs firewall gpo-baselines scripts verification
git commit -m "Build Enterprise AD and system hardening lab"
git branch -M main
git remote add origin https://github.com/<GITHUB-USER>/<REPOSITORY>.git
git push -u origin main
```

If the GitHub repository already contains a README/license, clone it first and reconcile histories rather than blindly pushing. This checkout is already a Git repository on a managed working branch; do **not** run `git init`, rename the branch, or push to `main` here. For this workspace, review with `git status` and `git diff`, then push only the current branch if requested. Never commit passwords, private keys, exported GPO backups with sensitive data, real network inventories, or unredacted evidence.

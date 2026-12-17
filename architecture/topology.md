# Lab topology and addressing

All names and IPs in this file are examples. Replace them consistently before deployment. Sample `10.20.x.0/24` networks are private RFC1918 space and may overlap with existing networks; verify uniqueness first.

## Logical topology

![GNS3 topology capture showing Cloud1, pfSense, Switch1, and the lab endpoints](topology-gns3.png)

*Figure. Topology image supplied from GNS3. The image shows node/link layout; the VLAN/IP assignments below are the documented example addressing plan and should be reconciled with the actual GNS3 project before use.*

Firewall is the default gateway for each VLAN. Use trunk/access ports appropriately on the virtual or physical switch. If Windows DHCP is centralized on VLAN 10, configure an IP helper/relay on VLAN 20 (and any other authorized client VLAN), targeting the DHCP server. Do not relay guest requests into the domain DHCP service.

| VLAN | Role | Sample subnet | Gateway | Sample assignment |
|---|---|---|---|---|
| 10 | Server | `10.20.10.0/24` | `10.20.10.1` | DC01 `10.20.10.10`; DHCP exclude `.1–.49` |
| 20 | Domain endpoint | `10.20.20.0/24` | `10.20.20.1` | DHCP `.100–.199`, DNS `10.20.10.10` |
| 30 | Guest | `10.20.30.0/24` | `10.20.30.1` | Guest-only scope, no internal DNS/domain access |
| 99 | Admin | `10.20.99.0/24` | `10.20.99.1` | Admin jump host `.10`, management interfaces restricted |

### Example identifiers to replace

- AD DNS name: `<AD-DNS-DOMAIN>`; NetBIOS: `<NETBIOS-NAME>`
- Domain controller: `<DC-FQDN>` / `<DC-IP>`; DHCP server: `<DHCP-SERVER>`
- Internal DNS: `<INTERNAL-DNS-IP>`; client network: `<CLIENT-SUBNET-ID>`
- Ensure DHCP scope excludes every gateway, server, appliance, and statically assigned address.

## Design decisions to record

- Hypervisor and virtual switch/VLAN implementation:
- Windows Server/client versions and patch baseline:
- Forest/domain name and DNS naming rationale:
- DC/DHCP/DNS placement, backup and recovery approach:
- VLANs, gateways, routing/relay path and WAN egress:
- Allowed admin source networks and emergency management path:
- IPv6 enabled/disabled decision and corresponding controls:

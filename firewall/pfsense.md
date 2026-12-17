# pfSense segmentation reference

This is a platform-neutral rule plan, not a ready-to-import configuration. pfSense releases and package layouts differ. Replace interface/VLAN names and addresses, use the web UI or version-matched documentation, and test from a console-backed maintenance window.

## Interfaces and services

1. Create VLANs on the trunk parent interface and assign interfaces: e.g. `SERVERS_V10`, `CLIENTS_V20`, `GUEST_V30`, `MGMT_V99`.
2. Set the firewall interface address/gateway from `architecture/topology.md`; enable only the required interfaces. Avoid overlapping subnets.
3. If Windows DHCP is centralized on VLAN 10, configure DHCP relay/IP helper for the client VLAN(s) to `<DHCP-SERVER-IP>`. Do not relay guest requests. Use one DHCP authority per segment.
4. Keep firewall GUI/SSH management on MGMT only, restrict source to `<ADMIN-JUMP-HOST-IP>` (or a narrow admin alias), use unique admin accounts/MFA where supported, and keep packages/firmware updated.

## Rule matrix (evaluate top-down on each ingress interface)

| Ingress | Source | Destination | Service | Action |
|---|---|---|---|---|
| CLIENTS | Client VLAN | `<INTERNAL-DNS-IP>` | DNS TCP/UDP 53 | Pass/log as appropriate |
| CLIENTS | Client VLAN | `<DHCP-SERVER-IP>` via relay | DHCP relay | Configure relay; rules depend on relay implementation |
| CLIENTS | Client VLAN | approved DCs | AD services required by design | Pass narrowly; validate RPC dynamic range and current Microsoft port guidance |
| CLIENTS | Client VLAN | MGMT subnet | Any | Block/log |
| GUEST | Guest VLAN | RFC1918/internal networks | Any | Block/log (include IPv6 equivalents) |
| GUEST | Guest VLAN | WAN | DNS/NTP/HTTP(S) as policy allows | Pass with appropriate NAT/egress policy |
| MGMT | Admin jump host | Firewall management / managed hosts | HTTPS/SSH/RDP/WinRM as approved | Pass narrowly |
| WAN | Any | Domain controllers/internal management | Any | Block; no public AD exposure |

pfSense evaluates rules on the interface where traffic enters. State tracking means return traffic for an allowed stateful flow usually does not need a reverse rule. Add explicit logging strategically; excessive logging can obscure useful events. Review floating rules, aliases, NAT and IPv6 so they do not bypass intended segmentation. Default-deny should be explicit and documented.

## Validation

- Check interface status, gateway monitoring, VLAN tagging and routing table.
- From each VLAN, test required DNS/AD services and prohibited routes. Record both positive and negative tests.
- Review firewall live logs/state table for the exact source, destination and rule.
- Verify DHCP relay and lease acquisition without enabling a second DHCP server.
- Export a configuration backup to protected storage; redact secrets before sharing.

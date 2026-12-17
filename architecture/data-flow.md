# Service flows and firewall planning

This is a design aid, not a complete universal port list. Confirm the requirements for the exact Windows Server version, enabled features, and management tools against current Microsoft documentation. AD communication can use dynamic RPC; permitting TCP 135 alone is insufficient. Restrict flows by source/destination and interface, not just by port.

| Initiator | Destination | Service / protocol | Purpose / policy |
|---|---|---|---|
| Domain clients | Internal DNS/DC | DNS TCP/UDP 53 | Name lookups and service discovery; block client use of arbitrary external DNS where feasible |
| Domain clients | DCs | Kerberos TCP/UDP 88; time UDP 123 | Authentication and time synchronization |
| Domain clients | DCs | LDAP TCP/UDP 389; LDAPS TCP 636 only if configured | Directory queries; protect/sign/seal per policy |
| Domain clients | DCs | SMB TCP 445 | SYSVOL/NETLOGON and policy; do not expose externally |
| Admin jump host | Servers/DCs | RDP TCP 3389 only if approved; WinRM TCP 5985/5986 if configured | Restrict to dedicated admin source; prefer secure management channels |
| Domain clients/admin tools | DCs | RPC TCP 135 + configured dynamic RPC range | AD operations/management; narrow endpoints and scope where feasible |
| DHCP relay/gateway | DHCP server | DHCP relay to server UDP 67/68 | Only authorized client VLANs; relay at L3 gateway |
| DHCP server | DNS server | DNS TCP/UDP 53 | Dynamic registration and resolution |
| Approved internal hosts | NTP source | UDP 123 | Time hierarchy; DC PDC emulator uses trusted time source |

DHCP is broadcast-based within a subnet; routed clients need relay/IP helper. DHCP snooping/rogue-server protections depend on the switching platform. Guest VLAN should have no route to private lab networks; permit only required gateway services and WAN egress. Default-deny inter-VLAN policy should be paired with logging and planned rule validation.

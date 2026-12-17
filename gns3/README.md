# GNS3 build guide — Enterprise AD & System Hardening Lab

This is a **GNS3 implementation blueprint** for the repository's lab, with node inventory, interfaces, VLAN plan, configuration sequence, and validation steps. See the [GNS3-desktop-style PNG topology image](topology.png) or the [editable logical SVG](topology.svg). The PNG is a designed visual reference, not a screenshot from a running GNS3 session; no GNS3 appliances were launched here. This guide does not bundle GNS3 appliance images, Windows ISOs, or pfSense/FortiGate firmware: obtain those only from their authorized sources and import them into your own GNS3 installation. The VLAN/IP values below are examples; replace them consistently if they overlap with your local networks.

## Topology

```text
                         GNS3 NAT node
                      (outbound only / optional)
                              |
                           em0 / WAN
                    +-------------------+
                    | FW1: pfSense CE    |
                    | inter-VLAN routing |
                    | firewall + relay  |
                    +---------+---------+
                              | em1: 802.1Q trunk (10,20,30,99)
                     Gi0/0 trunk (SW1)
                    +---------+---------+
                    | SW1: IOSvL2 or a  |
                    | VLAN-capable GNS3 |
                    | switch appliance  |
       +------------+----------+----------+------------+
       |            |          |          |            |
 VLAN 10         VLAN 20    VLAN 99    VLAN 30      (other ports)
 Servers         Clients    Admin      Guest         optional
       |            |          |          |
 DC01             WS01       ADMIN01    GUEST01
 Windows Server   Windows    Windows    VPCS or
 AD DS/DNS/DHCP   client     + RSAT     test client
```

**Control-plane choice:** The example uses pfSense as the one active edge router/firewall. FortiGate can replace FW1, but do not run both as competing gateways unless intentionally designing a routed firewall chain. See `../firewall/fortigate.md` for an alternative rule reference.

## GNS3 node inventory

| Node | GNS3 appliance/type | Role | Example resources |
|---|---|---|---|
| NAT1 | Built-in GNS3 NAT | Optional outbound-only WAN access for updates | Built-in |
| FW1 | pfSense CE QEMU appliance | VLAN gateways, inter-VLAN rules, DHCP relay, WAN NAT | 2 vCPU, 2 GB RAM, 2+ NICs |
| SW1 | IOSvL2 or another VLAN-capable switch | 802.1Q trunk and access VLANs | 1 vCPU, 512 MB–1 GB RAM |
| DC01 | Windows Server evaluation VM | AD DS, DNS, authorized DHCP | 2–4 vCPU, 4–6 GB RAM |
| WS01 | Windows client evaluation VM | Domain-joined user endpoint | 2 vCPU, 4 GB RAM |
| ADMIN01 | Windows client evaluation VM with RSAT | Dedicated admin workstation | 2 vCPU, 4 GB RAM |
| GUEST01 | VPCS or lightweight guest VM | Guest-isolation tests | 1 vCPU, 128–512 MB RAM |

A host with 32 GB RAM is a practical starting point for running the Windows VMs concurrently; actual requirements depend on OS version and host/VM engine. Use a GNS3 VM where needed for QEMU appliances. Do not commit proprietary images, licenses, evaluation media, or exported VM disks to this repository.

## Example interfaces and addresses

| Link / segment | Example endpoint settings |
|---|---|
| NAT1 `nat0` ↔ FW1 `em0` | WAN obtains an address from GNS3 NAT; do not forward inbound WAN connections |
| FW1 `em1` ↔ SW1 `Gi0/0` | Tagged trunk, allow VLANs `10,20,30,99`; no user endpoint on native VLAN |
| VLAN 10 Servers | FW1 `10.20.10.1/24`; DC01 `10.20.10.10/24`, gateway `.1`, DNS `.10` |
| VLAN 20 Clients | FW1 `10.20.20.1/24`; DHCP pool `10.20.20.100–199`, gateway `.1`, DNS `.10`, DNS suffix `<AD-DNS-DOMAIN>` |
| VLAN 30 Guest | FW1 `10.20.30.1/24`; optional guest pool; no internal routes permitted |
| VLAN 99 Management | FW1 `10.20.99.1/24`; ADMIN01 `10.20.99.10/24`, gateway `.1`, DNS `.10` |

Sample domain: `corp.example.test`; DC FQDN: `dc01.corp.example.test`. These are documentation examples. Keep the lab isolated and replace the domain/subnets if they collide with local networks.

## Build sequence in GNS3

1. Install GNS3 and configure the local/GNS3 VM compute. Import authorized pfSense, IOSvL2 (or other VLAN switch), and Windows VM appliances. For Windows VMs, use official evaluation media and comply with its license.
2. Create a new project named `Enterprise-AD-System-Hardening-Lab`. Add NAT1, FW1, SW1, DC01, WS01, ADMIN01, and GUEST01. Set appliance NIC counts before starting them: FW1 needs WAN plus a trunk NIC; SW1 needs at least five ports; endpoints need one NIC each.
3. Wire FW1 `em0` to NAT1 and FW1 `em1` to SW1 `Gi0/0`. Connect SW1 access ports to DC01 (VLAN 10), WS01 (VLAN 20), ADMIN01 (VLAN 99), and GUEST01 (VLAN 30). Interface labels vary by appliance; map actual adapter names before applying configs.
4. Configure VLANs and the trunk/access ports on SW1. IOSvL2-style example (replace interface identifiers to match the appliance):

```text
vlan 10
 name SERVERS
vlan 20
 name CLIENTS
vlan 30
 name GUEST
vlan 99
 name MANAGEMENT
!
interface GigabitEthernet0/0
 description TRUNK_TO_FW1_em1
 switchport mode trunk
 switchport trunk allowed vlan 10,20,30,99
!
interface GigabitEthernet0/1
 description DC01
 switchport mode access
 switchport access vlan 10
 spanning-tree portfast
!
interface GigabitEthernet0/2
 description WS01
 switchport mode access
 switchport access vlan 20
 spanning-tree portfast
!
interface GigabitEthernet0/3
 description ADMIN01
 switchport mode access
 switchport access vlan 99
 spanning-tree portfast
!
interface GigabitEthernet0/4
 description GUEST01
 switchport mode access
 switchport access vlan 30
 spanning-tree portfast
```

Some IOSvL2 images or alternative switch appliances require slightly different syntax; consult the exact appliance documentation. Do not use `switchport trunk encapsulation dot1q` unless the platform requires and supports it.

5. On pfSense, assign WAN to `em0`. Create VLAN interfaces 10, 20, 30, and 99 on parent `em1`, assign them, and set interface IPs to the gateway addresses in the table. Do not assign an IP to the trunk parent. Enable WAN DHCP only if that matches the GNS3 NAT setup; retain default-deny WAN inbound.
6. Configure Windows Server hostname/static addressing, install AD DS/DNS, and promote it into the planned forest. Set DC01 DNS to itself. Install and authorize DHCP in AD, create the VLAN 20 scope, reserve/exclude infrastructure addresses, and set DHCP options 003, 006 and 015. Use secure DNS dynamic updates.
7. Configure DHCP relay on FW1 for VLAN 20 (and any other intended domain-client VLAN) to `10.20.10.10`. Do not enable an overlapping pfSense DHCP scope on the relayed VLAN. Do not relay the guest VLAN to Windows DHCP.
8. Add explicit pfSense rules: allow only required DNS/AD traffic from VLAN 20 to DC01; allow management only from ADMIN01 or an approved admin range; deny VLAN 20 to VLAN 99; deny VLAN 30 to all internal networks; allow guest WAN egress only as needed. Account for Windows AD's RPC requirements and current Microsoft port guidance—do not assume a few TCP tests represent full AD reachability.
9. Install Windows client VMs. Configure the clients to use DHCP/internal DNS; join WS01 to the domain and move its computer object to the intended OU. Keep ADMIN01 as a separate administrative workstation and install RSAT only if required. Use a test account, then apply the GPO pilot from `../gpo-baselines/baseline-settings.md`.
10. Take a clean snapshot before domain/GPO/firewall policy tests. Record appliance versions, VM resource allocations, VLAN mapping and the actual results in `../verification/checklist.md`.

## Policy intent and test matrix

| Source | Destination | Expected behavior |
|---|---|---|
| VLAN 20 client | DC01 DNS / authentication / SYSVOL services | Required services permitted only to approved DC addresses |
| VLAN 20 client | VLAN 99 management | Denied |
| VLAN 99 ADMIN01 | DC01/admin targets | Only approved management services permitted |
| VLAN 30 guest | VLANs 10/20/99 and private lab subnets | Denied, including IPv6 if enabled |
| VLAN 30 guest | WAN | Optional restricted egress; no inbound mapping |
| WAN/NAT side | DC01 or management interfaces | Denied; no inbound port forwarding |

Verify with the commands in `../verification/checklist.md`: `ipconfig /all`, `Resolve-DnsName`, `nltest /dsgetdc:<AD-DNS-DOMAIN>`, `nltest /sc_verify:<AD-DNS-DOMAIN>`, `gpresult`, `dcdiag`, and `Test-NetConnection` for specific TCP services. Also test negative reachability from guest/client networks and inspect the firewall's matching rule and logs. Do not record expected behavior as a test result until it has actually been run.

## Troubleshooting notes

- **No DHCP lease on VLAN 20:** check SW1 access VLAN, FW1 VLAN tag/interface state, relay target, Windows DHCP authorization/scope, firewall policy and return path.
- **Client cannot find domain:** verify client DNS option 006 is `10.20.10.10`; check SRV records, client/DC time, firewall policy, and DC service state.
- **VLAN interface is down:** confirm the parent NIC and trunk are connected, switch trunk allows the VLAN, tag IDs agree, and the VM adapter order maps to the intended interface.
- **No Internet from lab:** verify NAT1 link, pfSense WAN address/default route, DNS forwarders and egress policy. Internet access is optional; do not solve it by exposing AD services.
- **Appliance won't boot:** review GNS3 VM/compute, virtualization acceleration, memory, appliance image version, and licensing. This guide does not distribute device images.

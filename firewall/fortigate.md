# FortiGate segmentation reference

The following CLI is a **syntax-oriented skeleton only**. Interface names, VLAN parent, VDOM, firmware syntax, object names, services, policy order, NAT and routing vary by platform/version. Review in a lab against the FortiOS CLI reference before applying. Do not paste placeholders unchanged into production.

## Planning

- Create VLAN interfaces on the correct trunk with gateway IPs from `architecture/topology.md`.
- Configure routes/default route and DHCP relay/IP helper from approved client VLANs to `<DHCP-SERVER-IP>`; keep guest relay disabled.
- Define address objects for each network, DC/DNS and admin jump host; use narrow service objects for required flows.
- Apply explicit inter-VLAN policy with least privilege. FortiGate policies are ordered; ensure broad accepts do not precede intended denies. Enable logging for relevant allowed and denied traffic.
- Restrict GUI/SSH administrative access to the management interface/source, use named administrators and MFA where available, and back up configuration securely.

## Illustrative object/policy pattern (adapt and validate)

```text
# Illustrative only — replace every angle-bracket value and verify syntax.
config firewall address
    edit "LAB_CLIENTS_V20"
        set subnet <CLIENT-NETWORK-IP> <CLIENT-NETMASK>
    next
    edit "LAB_DNS_DC"
        set subnet <DC-IP> 255.255.255.255
    next
    edit "LAB_GUEST_V30"
        set subnet <GUEST-NETWORK-IP> <GUEST-NETMASK>
    next
end

# Build narrow services/address groups using the FortiOS version's syntax.
# Add policy: CLIENTS -> SERVERS, source LAB_CLIENTS_V20,
# destination approved DCs, only required AD/DNS services, NAT disabled
# for internal routing, logging enabled. Place before broad deny.
# Add GUEST -> internal RFC1918 deny, then guest -> WAN allow as required.
# Do not create WAN -> DC / management policies.
```

Angle-bracket placeholders are not valid literal subnet values. Create a distinct, reviewed policy for DNS (TCP/UDP 53) and DHCP relay as needed. AD requires additional services, including RPC behavior; use Microsoft's current port guidance and restrict sources/destinations. Do not use an unrestricted `ALL` service as a shortcut.

## Review and validation

- Inspect interface/VLAN status, routing table, policy order, NAT, local-in policy and IPv6 settings.
- Use FortiGate traffic logs and policy lookup/diagnostics supported by the installed version to prove the matching policy and deny reason.
- Test intended DNS/domain join and management flows from their authorized VLANs; test that guest/client-to-management and WAN-to-DC paths fail.
- Validate DHCP relay, scope leases, and return routing.
- Save an encrypted/private configuration backup and record FortiOS build; sanitize configuration before publishing.

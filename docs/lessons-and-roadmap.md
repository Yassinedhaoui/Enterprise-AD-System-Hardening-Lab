# Lessons learned and roadmap

Keep this file factual. Record only observations from your own deployment; do not treat the prompts below as test results.

## Lessons learned (fill in after implementation)

| Date / build | Symptom and evidence | Root cause | Corrective action | Prevention / follow-up |
|---|---|---|---|---|
| `<YYYY-MM-DD>` | `<actual observation; sanitized>` | `<confirmed cause>` | `<change made>` | `<monitoring, test or documentation>` |

Useful topics to reflect on: DNS client configuration and SRV records; time skew/Kerberos; DHCP relay and scope options; GPO precedence/security filtering; firewall state/rule ordering; RPC behavior; snapshot/restore limitations; and balancing least privilege with supportability.

## Future improvements (not yet implemented unless evidenced)

- Add a second DC, validate replication and site/subnet design, and rehearse DC recovery.
- Separate DHCP from the DC; add DHCP failover only if the lab warrants it.
- Implement Windows LAPS, a dedicated hardened admin workstation/jump host, and tiered administration.
- Centralize event collection and alert on privileged group changes, repeated failures, DNS/DHCP anomalies, and firewall denies.
- Automate GPO backups, policy comparison and configuration drift reporting.
- Validate IPv6 policy, endpoint detection, patch orchestration, and restore procedures.
- Add repeatable VM/network provisioning and a change-control/rule-review workflow.
- Consider PKI/certificate services only with a documented lifecycle, recovery and threat model.

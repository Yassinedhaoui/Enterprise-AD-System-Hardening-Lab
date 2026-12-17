# GPO baseline reference

These are review points, not an exported or universally approved policy. Match settings to Windows Server/client versions, application dependencies, organizational policy, and current Microsoft Security Baselines. Pilot and document exceptions before enforcement. Export/backup GPOs and preserve a tested recovery path.

| GPO / scope | Suggested control | Validation / caution |
|---|---|---|
| Domain Account Policy (domain root) | Set password length/history/complexity, lockout threshold/duration/reset window using approved policy; prefer strong passphrases and MFA for privileged access | Domain account policy generally applies at domain level. Fine-Grained Password Policies can target groups. Do not set arbitrary short lockout durations that enable denial of service. |
| Privileged accounts | Separate admin identities; restrict logon rights and interactive logon to tier-appropriate systems; monitor privileged group changes | Avoid routine Domain Admin use; preserve a separately protected recovery account. |
| Computer: Advanced Audit Policy | Enable relevant account logon, account management, directory service access/changes, policy change, logon/logoff, process and system events | Balance event volume and privacy. Validate Security log size/retention and forwarding. |
| Computer: Windows Defender Firewall | Firewall on for all profiles; inbound block by default; allow only required services and source ranges; log dropped traffic as appropriate | Do not disable firewall to troubleshoot. Avoid duplicate/contradictory local and GPO rules. |
| Computer: Remote Desktop | Disable where not required; otherwise require NLA, restrict access group and network source, use host firewall; deny WAN exposure | Validate remote management path and account rights before link/enforcement. |
| Computer: SMB | Disable SMBv1 after inventory/compatibility validation; require SMB signing where supported and required by baseline; restrict inbound SMB to necessary subnets | SMB signing/encryption choices affect performance/interoperability; test NAS and legacy devices. Check SMB1 feature status as well as GPO. |
| Computer: Removable storage | Deny write or all access only where business requirements permit; use device-control exceptions with ownership | A blanket deny can disrupt approved backup/recovery workflows. Validate exception process. |
| Computer: Screen lock | Require interactive logon notice only if approved; configure inactivity lock and secure unlock | Test shared kiosk/service workflows separately. |
| Computer: Updates | Configure supported update source, deadlines/restart behavior and maintenance windows | Coordinate with patch rings and recovery plans; avoid indefinite deferrals. |
| User: environment | Screen saver/lock, approved drive/printer mappings, user rights and shell restrictions only where needed | Keep user settings separate from machine security controls; avoid broad logon scripts with embedded secrets. |
| Domain Controller OU | Apply version-matched DC baseline, restrict interactive logon, audit directory changes, secure backup and administration | Do not unlink default policies without understanding dependencies. Test DC-specific policies separately from member servers. |

## Rollout pattern

1. Inventory applications, OS builds, local policy and dependencies.
2. Back up GPOs; review settings with a second administrator.
3. Link to a pilot OU and use a small test cohort. Confirm security filtering and inheritance.
4. Run `gpresult /h`, `gpupdate /force`, and review Group Policy operational and Security logs.
5. Validate both desired control and operational functions (logon, DNS, DHCP, file access, remote support, printing, updates).
6. Expand in rings with change approval. Document exceptions, owner and expiry; test rollback.

Microsoft Security Compliance Toolkit baselines are useful source material, but import only matching product/version baselines and review all changes before applying.

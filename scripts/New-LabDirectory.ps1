#requires -Modules ActiveDirectory
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
param(
    # Existing domain/parent distinguished name, e.g. DC=corp,DC=example,DC=test
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string] $BaseDn,

    # Optional test identities only. Each item: SamAccountName, GivenName, Surname, OU (Users/Admins), Groups (array).
    [object[]] $Users = @()
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$requiredOUs = @('Lab', 'Users', 'Workstations', 'Servers', 'Admins', 'Groups')
$groupNames = @('GG-Lab-Workstation-Admins', 'GG-Lab-Server-Admins', 'GG-Lab-Helpdesk')

try {
    $null = Get-ADDomain -ErrorAction Stop
    $null = Get-ADObject -Identity $BaseDn -ErrorAction Stop
} catch {
    throw "Could not contact AD or resolve BaseDn '$BaseDn'. Run on a domain-connected system with the ActiveDirectory module and verify the DN. $($_.Exception.Message)"
}

$labDn = "OU=Lab,$BaseDn"
if (-not (Get-ADOrganizationalUnit -LDAPFilter '(ou=Lab)' -SearchBase $BaseDn -SearchScope OneLevel -ErrorAction SilentlyContinue)) {
    if ($PSCmdlet.ShouldProcess($labDn, 'Create lab OU')) {
        New-ADOrganizationalUnit -Name 'Lab' -Path $BaseDn -ProtectedFromAccidentalDeletion $true | Out-Null
    }
}

# Resolve parent after possible WhatIf: subsequent operations are skipped naturally if parent does not yet exist.
$labExists = Get-ADOrganizationalUnit -Identity $labDn -ErrorAction SilentlyContinue
if ($labExists) {
    foreach ($ouName in ($requiredOUs | Where-Object { $_ -ne 'Lab' })) {
        $ouDn = "OU=$ouName,$labDn"
        if (-not (Get-ADOrganizationalUnit -Identity $ouDn -ErrorAction SilentlyContinue)) {
            if ($PSCmdlet.ShouldProcess($ouDn, 'Create child OU')) {
                New-ADOrganizationalUnit -Name $ouName -Path $labDn -ProtectedFromAccidentalDeletion $true | Out-Null
            }
        }
    }

    $groupsOuDn = "OU=Groups,$labDn"
    foreach ($groupName in $groupNames) {
        if (-not (Get-ADGroup -Identity $groupName -ErrorAction SilentlyContinue)) {
            if ($PSCmdlet.ShouldProcess($groupName, "Create global security group in $groupsOuDn")) {
                New-ADGroup -Name $groupName -SamAccountName $groupName -GroupCategory Security -GroupScope Global -Path $groupsOuDn -Description 'Lab role group; grant only documented least-privilege rights.' | Out-Null
            }
        }
    }
} elseif (-not $WhatIfPreference) {
    throw "Lab OU was not created or found at '$labDn'. Check permissions and BaseDn."
}

if ($Users.Count -gt 0) {
    if (-not $labExists -and $WhatIfPreference) {
        Write-Warning 'User creation skipped: the parent OU does not exist yet. Run again after creating the Lab OU.'
        return
    }
    $password = if ($WhatIfPreference) { $null } else { Read-Host 'Enter a temporary password for these disposable lab users (not stored in this script)' -AsSecureString }
    foreach ($user in $Users) {
        if ($user -isnot [System.Collections.IDictionary]) { throw 'Each user must be a hashtable/IDictionary with SamAccountName, GivenName, and Surname keys.' }
        foreach ($field in @('SamAccountName', 'GivenName', 'Surname')) {
            if (-not $user.Contains($field) -or -not $user[$field]) { throw "Each user object requires a non-empty $field." }
        }
        $targetOu = if ($user.Contains('OU') -and $user['OU']) { [string]$user['OU'] } else { 'Users' }
        if ($targetOu -notin @('Users', 'Admins')) { throw "User OU must be Users or Admins, not '$targetOu'." }
        $targetDn = "OU=$targetOu,$labDn"
        if (-not (Get-ADOrganizationalUnit -Identity $targetDn -ErrorAction SilentlyContinue)) {
            throw "Target OU '$targetDn' does not exist."
        }

        $sam = [string]$user.SamAccountName
        $existingUser = Get-ADUser -Identity $sam -ErrorAction SilentlyContinue
        if (-not $existingUser) {
            if ($PSCmdlet.ShouldProcess($sam, "Create enabled test user in $targetDn")) {
                New-ADUser -Name "$($user.GivenName) $($user.Surname)" -SamAccountName $sam -UserPrincipalName "$sam@$((Get-ADDomain).DNSRoot)" -GivenName ([string]$user.GivenName) -Surname ([string]$user.Surname) -Path $targetDn -AccountPassword $password -Enabled $true -ChangePasswordAtLogon $true -Description 'Disposable lab test account; review and remove when no longer needed.' | Out-Null
            }
        }
        $requestedGroups = if ($user.Contains('Groups')) { @($user['Groups']) } else { @() }
        foreach ($groupName in $requestedGroups) {
            if ($groupName -notin $groupNames) { throw "Group '$groupName' is not in this script's approved lab group list." }
            $alreadyMember = $false
            if ($existingUser) {
                $alreadyMember = [bool](Get-ADPrincipalGroupMembership -Identity $sam | Where-Object Name -eq $groupName)
            }
            if (-not $alreadyMember -and $PSCmdlet.ShouldProcess($sam, "Add to $groupName")) {
                Add-ADGroupMember -Identity $groupName -Members $sam -ErrorAction Stop
            }
        }
    }
}

Write-Output "Directory setup complete (or planned under -WhatIf). Review OUs and group memberships in ADUC/PowerShell. No delegated permissions are assigned by this script."

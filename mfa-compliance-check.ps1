<#
.SYNOPSIS
    Reports Entra ID users without MFA registered, flagging admin accounts.

.DESCRIPTION
    Uses Microsoft Graph PowerShell SDK to pull authentication method registration
    status for all users, cross-references directory role assignments to flag
    privileged accounts without MFA as high priority.

.EXAMPLE
    ./mfa-compliance-check.ps1
#>

Connect-MgGraph -Scopes "User.Read.All", "UserAuthenticationMethod.Read.All", "RoleManagement.Read.Directory"

Write-Host "Fetching all users..."
$users = Get-MgUser -All -Property Id, DisplayName, UserPrincipalName, AccountEnabled |
    Where-Object { $_.AccountEnabled -eq $true }

Write-Host "Fetching privileged role assignments..."
$adminRoleAssignments = Get-MgDirectoryRole -All | ForEach-Object {
    Get-MgDirectoryRoleMember -DirectoryRoleId $_.Id
}
$adminUserIds = $adminRoleAssignments.Id | Select-Object -Unique

$results = foreach ($user in $users) {
    $methods = Get-MgUserAuthenticationMethod -UserId $user.Id
    $hasMfa = $methods | Where-Object {
        $_.AdditionalProperties["@odata.type"] -match "microsoftAuthenticator|phone|fido2|windowsHelloForBusiness"
    }

    [PSCustomObject]@{
        DisplayName = $user.DisplayName
        UPN         = $user.UserPrincipalName
        IsAdmin     = $adminUserIds -contains $user.Id
        MfaRegistered = [bool]$hasMfa
    }
}

$noMfa = $results | Where-Object { -not $_.MfaRegistered }
$noMfaAdmins = $noMfa | Where-Object { $_.IsAdmin }

Write-Host ""
Write-Host "=== MFA Compliance Summary ==="
Write-Host "Total active users checked: $($results.Count)"
Write-Host "Users without MFA:          $($noMfa.Count)"
Write-Host "ADMIN accounts without MFA: $($noMfaAdmins.Count)  <-- fix these first"
Write-Host ""

$results | Export-Csv -Path "./mfa-compliance-$(Get-Date -Format 'yyyyMMdd').csv" -NoTypeInformation
Write-Host "Full report exported to mfa-compliance-$(Get-Date -Format 'yyyyMMdd').csv"

if ($noMfaAdmins.Count -gt 0) {
    Write-Warning "Privileged accounts without MFA:"
    $noMfaAdmins | Format-Table DisplayName, UPN
}

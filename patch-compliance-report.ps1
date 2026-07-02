<#
.SYNOPSIS
    Reports VM patch compliance status across a subscription and emails a summary.

.DESCRIPTION
    Queries Azure Update Manager assessment data for all VMs in the given subscription,
    classifies them as Compliant / Pending / NonCompliant, and sends an HTML summary email.

.PARAMETER SubscriptionId
    The Azure subscription to scan.

.PARAMETER RecipientEmail
    Email address to receive the compliance summary.

.EXAMPLE
    ./patch-compliance-report.ps1 -SubscriptionId "00000000-0000-0000-0000-000000000000" -RecipientEmail "ops@company.com"
#>

param(
    [Parameter(Mandatory = $true)]
    [string]$SubscriptionId,

    [Parameter(Mandatory = $true)]
    [string]$RecipientEmail
)

Set-AzContext -SubscriptionId $SubscriptionId | Out-Null

Write-Host "Fetching VM list for subscription $SubscriptionId..."
$vms = Get-AzVM -Status

$report = foreach ($vm in $vms) {
    try {
        $assessment = Get-AzVMPatchAssessmentResult -ResourceGroupName $vm.ResourceGroupName -VMName $vm.Name -ErrorAction Stop
        $pendingCount = ($assessment.AvailablePatches | Where-Object { $_.Classifications -contains "Critical" -or $_.Classifications -contains "Security" }).Count

        [PSCustomObject]@{
            VMName          = $vm.Name
            ResourceGroup   = $vm.ResourceGroupName
            PowerState      = $vm.PowerState
            PendingCritical = $pendingCount
            Status          = if ($pendingCount -eq 0) { "Compliant" } elseif ($pendingCount -le 3) { "Pending" } else { "NonCompliant" }
        }
    }
    catch {
        [PSCustomObject]@{
            VMName          = $vm.Name
            ResourceGroup   = $vm.ResourceGroupName
            PowerState      = $vm.PowerState
            PendingCritical = "N/A"
            Status          = "AssessmentUnavailable"
        }
    }
}

$nonCompliant = $report | Where-Object { $_.Status -eq "NonCompliant" }

Write-Host "Scan complete: $($report.Count) VMs assessed, $($nonCompliant.Count) non-compliant."

$htmlBody = $report | ConvertTo-Html -Property VMName, ResourceGroup, PowerState, PendingCritical, Status `
    -Title "Patch Compliance Report" -PreContent "<h2>Patch Compliance Report - $(Get-Date -Format 'yyyy-MM-dd')</h2>"

# Send via your mail relay / Graph API of choice — placeholder shown here
Send-MailMessage -To $RecipientEmail -From "azure-ops@company.com" `
    -Subject "Patch Compliance Report - $(Get-Date -Format 'yyyy-MM-dd')" `
    -Body $htmlBody -BodyAsHtml -SmtpServer "smtp.company.com"

$report | Export-Csv -Path "./patch-compliance-$(Get-Date -Format 'yyyyMMdd').csv" -NoTypeInformation
Write-Host "Report exported to CSV and emailed to $RecipientEmail"

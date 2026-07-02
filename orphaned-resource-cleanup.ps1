<#
.SYNOPSIS
    Finds orphaned/unused Azure resources that are quietly costing money.

.DESCRIPTION
    Scans a subscription for unattached managed disks, unassociated public IPs,
    and empty NSGs. Outputs a CSV for review — does NOT delete anything by default.
    Pass -Delete to remove flagged resources after review.

.PARAMETER SubscriptionId
    The Azure subscription to scan.

.PARAMETER Delete
    If set, deletes the flagged orphaned resources. Use with caution.

.EXAMPLE
    ./orphaned-resource-cleanup.ps1 -SubscriptionId "00000000-0000-0000-0000-000000000000"
#>

param(
    [Parameter(Mandatory = $true)]
    [string]$SubscriptionId,

    [switch]$Delete
)

Set-AzContext -SubscriptionId $SubscriptionId | Out-Null

Write-Host "Scanning for unattached disks..."
$orphanedDisks = Get-AzDisk | Where-Object { $_.DiskState -eq "Unattached" } | ForEach-Object {
    [PSCustomObject]@{
        Type          = "Disk"
        Name          = $_.Name
        ResourceGroup = $_.ResourceGroupName
        SizeGB        = $_.DiskSizeGB
        Id            = $_.Id
    }
}

Write-Host "Scanning for unassociated public IPs..."
$orphanedIps = Get-AzPublicIpAddress | Where-Object { -not $_.IpConfiguration } | ForEach-Object {
    [PSCustomObject]@{
        Type          = "PublicIP"
        Name          = $_.Name
        ResourceGroup = $_.ResourceGroupName
        SizeGB        = "N/A"
        Id            = $_.Id
    }
}

Write-Host "Scanning for empty NSGs (no subnet or NIC associations)..."
$orphanedNsgs = Get-AzNetworkSecurityGroup | Where-Object {
    $_.Subnets.Count -eq 0 -and $_.NetworkInterfaces.Count -eq 0
} | ForEach-Object {
    [PSCustomObject]@{
        Type          = "NSG"
        Name          = $_.Name
        ResourceGroup = $_.ResourceGroupName
        SizeGB        = "N/A"
        Id            = $_.Id
    }
}

$allOrphans = @($orphanedDisks) + @($orphanedIps) + @($orphanedNsgs)

$csvPath = "./orphaned-resources-$(Get-Date -Format 'yyyyMMdd').csv"
$allOrphans | Export-Csv -Path $csvPath -NoTypeInformation

Write-Host "Found $($allOrphans.Count) orphaned resources. Report saved to $csvPath"

if ($Delete) {
    Write-Warning "Delete flag set — removing flagged resources in 5 seconds. Ctrl+C to abort."
    Start-Sleep -Seconds 5
    foreach ($item in $allOrphans) {
        Write-Host "Deleting $($item.Type): $($item.Name)"
        Remove-AzResource -ResourceId $item.Id -Force
    }
}
else {
    Write-Host "Dry-run only. Review $csvPath, then re-run with -Delete to remove."
}

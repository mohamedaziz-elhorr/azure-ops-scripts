# Azure Ops Scripts

A collection of PowerShell and Bash scripts I use to keep Azure environments clean, secure, and audit-ready — generalized from real day-to-day operations work (no client data).

## Scripts

| Script | Language | What it does |
|---|---|---|
| `patch-compliance-report.ps1` | PowerShell | Queries Azure Update Manager for VM patch status across subscriptions and emails a summary report |
| `orphaned-resource-cleanup.ps1` | PowerShell | Finds unattached disks, unused public IPs, and empty NSGs across a subscription, outputs a CSV for review before deletion |
| `mfa-compliance-check.ps1` | PowerShell | Reports which Entra ID users don't have MFA registered, flags admin accounts specifically |
| `cost-alert-digest.sh` | Bash | Pulls daily cost data via Azure CLI, compares to a threshold, posts a summary to a Teams/Slack webhook |
| `vm-tag-audit.sh` | Bash | Scans VMs for missing required tags (owner, environment, cost-center) and outputs non-compliant resources |

## Why these scripts

These map directly to recurring pain points in Azure operations: patch compliance for audits, cost control, tagging governance, and MFA enforcement. Each one is designed to run standalone or be dropped into a scheduled Azure Automation runbook / GitHub Actions cron job.

## Usage

```bash
# PowerShell scripts — run with Az module authenticated
Connect-AzAccount
./patch-compliance-report.ps1 -SubscriptionId "xxxx" -RecipientEmail "you@company.com"

# Bash scripts — run with Azure CLI authenticated
az login
./cost-alert-digest.sh --threshold 500 --webhook-url "$TEAMS_WEBHOOK"
```

## Requirements

- Az PowerShell module (`Install-Module -Name Az`)
- Azure CLI
- Appropriate RBAC (Reader minimum, Contributor for cleanup script)

## What I'd add next

- Wrap these as Azure Automation runbooks with scheduled triggers
- Add Pester tests for the PowerShell scripts
- Parameterize for multi-tenant use

## Skills demonstrated

`PowerShell` · `Bash` · `Azure CLI` · `Az module` · `Automation` · `Governance & cost management`

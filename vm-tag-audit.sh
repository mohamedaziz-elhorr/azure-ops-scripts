#!/usr/bin/env bash
#
# vm-tag-audit.sh
# Flags VMs missing required governance tags (owner, environment, cost-center).
#
# Usage:
#   ./vm-tag-audit.sh

set -euo pipefail

REQUIRED_TAGS=("owner" "environment" "cost-center")

echo "Fetching all VMs in current subscription..."
VMS=$(az vm list --show-details --output json)

echo "Auditing tags: ${REQUIRED_TAGS[*]}"
echo ""

echo "$VMS" | jq -c '.[]' | while read -r vm; do
  NAME=$(echo "$vm" | jq -r '.name')
  RG=$(echo "$vm" | jq -r '.resourceGroup')
  TAGS=$(echo "$vm" | jq -r '.tags // {}')

  MISSING=()
  for tag in "${REQUIRED_TAGS[@]}"; do
    HAS_TAG=$(echo "$TAGS" | jq -r --arg t "$tag" 'has($t)')
    if [[ "$HAS_TAG" != "true" ]]; then
      MISSING+=("$tag")
    fi
  done

  if [[ ${#MISSING[@]} -gt 0 ]]; then
    echo "❌ $NAME (rg: $RG) — missing: ${MISSING[*]}"
  fi
done

echo ""
echo "Audit complete."

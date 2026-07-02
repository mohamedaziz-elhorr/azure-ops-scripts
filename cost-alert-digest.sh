#!/usr/bin/env bash
#
# cost-alert-digest.sh
# Pulls yesterday's Azure cost, compares to a threshold, and posts
# a summary to a Teams/Slack incoming webhook.
#
# Usage:
#   ./cost-alert-digest.sh --threshold 500 --webhook-url "https://..."

set -euo pipefail

THRESHOLD=100
WEBHOOK_URL=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --threshold) THRESHOLD="$2"; shift 2 ;;
    --webhook-url) WEBHOOK_URL="$2"; shift 2 ;;
    *) echo "Unknown argument: $1"; exit 1 ;;
  esac
done

if [[ -z "$WEBHOOK_URL" ]]; then
  echo "Error: --webhook-url is required" >&2
  exit 1
fi

YESTERDAY=$(date -d "yesterday" +%Y-%m-%d 2>/dev/null || date -v-1d +%Y-%m-%d)

echo "Fetching cost data for $YESTERDAY..."

COST_JSON=$(az consumption usage list \
  --start-date "$YESTERDAY" \
  --end-date "$YESTERDAY" \
  --output json)

TOTAL_COST=$(echo "$COST_JSON" | jq '[.[].pretaxCost | tonumber] | add // 0')
TOP_SERVICES=$(echo "$COST_JSON" | jq -r '
  group_by(.instanceName) |
  map({name: .[0].instanceName, cost: ([.[].pretaxCost | tonumber] | add)}) |
  sort_by(-.cost) | limit(5; .[]) |
  "- \(.name): $\(.cost | tostring)"
')

echo "Total cost for $YESTERDAY: \$$TOTAL_COST"

STATUS="✅ Under threshold"
if (( $(echo "$TOTAL_COST > $THRESHOLD" | bc -l) )); then
  STATUS="⚠️ OVER THRESHOLD (\$$THRESHOLD)"
fi

PAYLOAD=$(cat <<EOF
{
  "text": "**Azure Daily Cost Digest — $YESTERDAY**\n\nTotal: \$$TOTAL_COST\nStatus: $STATUS\n\nTop services:\n$TOP_SERVICES"
}
EOF
)

curl -s -X POST -H "Content-Type: application/json" -d "$PAYLOAD" "$WEBHOOK_URL" > /dev/null

echo "Digest posted to webhook."

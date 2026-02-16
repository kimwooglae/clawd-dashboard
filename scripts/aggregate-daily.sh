#!/bin/bash
# Aggregate daily cost/token data from OpenClaw session logs
# Usage: ./aggregate-daily.sh [YYYY-MM-DD] (defaults to yesterday)
# Output: data/YYYY-MM-DD.json + updates data/index.json

set -euo pipefail

DASHBOARD_DIR="$(cd "$(dirname "$0")/.." && pwd)"
DATA_DIR="$DASHBOARD_DIR/data"
OC_DIR="$HOME/.openclaw"

DATE="${1:-$(date -v-1d +%Y-%m-%d 2>/dev/null || date -d yesterday +%Y-%m-%d)}"
YEAR="${DATE:0:4}"
MONTH="${DATE:5:2}"
DAY="${DATE:8:2}"

mkdir -p "$DATA_DIR"

# Find all session log files modified on the target date
# OpenClaw stores logs in ~/.openclaw/agents/*/sessions/*.jsonl
echo "Aggregating data for $DATE..."

TOTAL_COST=0
TOTAL_TOKENS=0
declare -A AGENT_COST AGENT_TOKENS MODEL_COST MODEL_TOKENS

# Process each agent's session logs
for agent_dir in "$OC_DIR"/agents/*/; do
  [ -d "$agent_dir" ] || continue
  agent=$(basename "$agent_dir")
  
  sessions_dir="$agent_dir/sessions"
  [ -d "$sessions_dir" ] || continue
  
  for log in "$sessions_dir"/*.jsonl; do
    [ -f "$log" ] || continue
    
    # Check if log has activity on target date
    if ! grep -q "\"$DATE" "$log" 2>/dev/null; then
      continue
    fi
    
    # Extract cost and token info from session logs
    # Look for usage/cost entries on the target date
    while IFS= read -r line; do
      cost=$(echo "$line" | jq -r 'select(.type == "usage" or .type == "result") | .cost // .usage.cost // 0' 2>/dev/null || echo 0)
      tokens=$(echo "$line" | jq -r 'select(.type == "usage" or .type == "result") | .tokens // .usage.totalTokens // 0' 2>/dev/null || echo 0)
      model=$(echo "$line" | jq -r 'select(.type == "usage" or .type == "result") | .model // .usage.model // "unknown"' 2>/dev/null || echo "unknown")
      
      if [ "$cost" != "0" ] && [ "$cost" != "null" ] && [ -n "$cost" ]; then
        TOTAL_COST=$(echo "$TOTAL_COST + $cost" | bc 2>/dev/null || echo "$TOTAL_COST")
        AGENT_COST[$agent]=$(echo "${AGENT_COST[$agent]:-0} + $cost" | bc 2>/dev/null || echo "${AGENT_COST[$agent]:-0}")
        MODEL_COST[$model]=$(echo "${MODEL_COST[$model]:-0} + $cost" | bc 2>/dev/null || echo "${MODEL_COST[$model]:-0}")
      fi
      if [ "$tokens" != "0" ] && [ "$tokens" != "null" ] && [ -n "$tokens" ]; then
        TOTAL_TOKENS=$(echo "$TOTAL_TOKENS + $tokens" | bc 2>/dev/null || echo "$TOTAL_TOKENS")
        AGENT_TOKENS[$agent]=$(echo "${AGENT_TOKENS[$agent]:-0} + $tokens" | bc 2>/dev/null || echo "${AGENT_TOKENS[$agent]:-0}")
        MODEL_TOKENS[$model]=$(echo "${MODEL_TOKENS[$model]:-0} + $tokens" | bc 2>/dev/null || echo "${MODEL_TOKENS[$model]:-0}")
      fi
    done < <(grep "\"$DATE" "$log" 2>/dev/null || true)
  done
done

# Build JSON output
{
echo "{"
echo "  \"date\": \"$DATE\","
echo "  \"totalCost\": $TOTAL_COST,"
echo "  \"totalTokens\": $TOTAL_TOKENS,"

# byAgent
echo "  \"byAgent\": {"
first=true
for agent in "${!AGENT_COST[@]}"; do
  $first || echo ","
  printf "    \"%s\": {\"cost\": %s, \"tokens\": %s}" "$agent" "${AGENT_COST[$agent]}" "${AGENT_TOKENS[$agent]:-0}"
  first=false
done
echo ""
echo "  },"

# byModel
echo "  \"byModel\": {"
first=true
for model in "${!MODEL_COST[@]}"; do
  $first || echo ","
  printf "    \"%s\": {\"cost\": %s, \"tokens\": %s}" "$model" "${MODEL_COST[$model]}" "${MODEL_TOKENS[$model]:-0}"
  first=false
done
echo ""
echo "  }"

echo "}"
} > "$DATA_DIR/$DATE.json"

# Update index.json
cd "$DATA_DIR"
ls -1 *.json | grep -v index.json | sed 's/.json//' | sort | jq -R '.' | jq -s '.' > index.json.tmp
mv index.json.tmp index.json

echo "Done: $DATA_DIR/$DATE.json"
echo "Total cost: \$$TOTAL_COST | Tokens: $TOTAL_TOKENS"

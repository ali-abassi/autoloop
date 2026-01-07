#!/bin/bash

# Autoloop v4 Stop Hook
# Supports: multi-session, elapsed time tracking

set -euo pipefail

HOOK_INPUT=$(cat)
TRANSCRIPT_PATH=$(echo "$HOOK_INPUT" | jq -r '.transcript_path' 2>/dev/null || echo "")

if [[ -z "$TRANSCRIPT_PATH" ]] || [[ ! -f "$TRANSCRIPT_PATH" ]]; then
  exit 0
fi

# Find matching state file for this session
STATE_FILE=""
SESSION_ID=""

for f in .claude/autoloop-*.local.md 2>/dev/null; do
  [[ -f "$f" ]] || continue
  [[ "$f" == *"-next.txt" ]] && continue

  SID=$(basename "$f" | sed 's/autoloop-//' | sed 's/.local.md//')
  STORED_TRANSCRIPT=$(sed -n '/^---$/,/^---$/{ /^---$/d; p; }' "$f" | grep '^transcript_path:' | sed 's/transcript_path: *//' || echo "")

  if [[ "$STORED_TRANSCRIPT" == "$TRANSCRIPT_PATH" ]]; then
    STATE_FILE="$f"
    SESSION_ID="$SID"
    break
  elif [[ -z "$STORED_TRANSCRIPT" ]]; then
    TASK_TEXT=$(awk '/^---$/{i++; next} i>=2' "$f" | head -5)
    if grep -qF "$TASK_TEXT" "$TRANSCRIPT_PATH" 2>/dev/null; then
      STATE_FILE="$f"
      SESSION_ID="$SID"
      sed -i '' "s/^---$/---\ntranscript_path: $TRANSCRIPT_PATH/" "$f" 2>/dev/null || \
      sed -i "s/^---$/---\ntranscript_path: $TRANSCRIPT_PATH/" "$f"
      break
    fi
  fi
done

[[ -z "$STATE_FILE" ]] && exit 0

NEXT_FILE=".claude/autoloop-${SESSION_ID}-next.txt"
PID_FILE=".claude/autoloop-${SESSION_ID}.pid"

# Parse state
FRONTMATTER=$(sed -n '/^---$/,/^---$/{ /^---$/d; p; }' "$STATE_FILE")
ITERATION=$(echo "$FRONTMATTER" | grep '^iteration:' | sed 's/iteration: *//' || echo "1")
MAX_ITERATIONS=$(echo "$FRONTMATTER" | grep '^max_iterations:' | sed 's/max_iterations: *//' || echo "100")
AUTO_CHAIN=$(echo "$FRONTMATTER" | grep '^auto_chain:' | sed 's/auto_chain: *//' || echo "true")
CHAIN_COUNT=$(echo "$FRONTMATTER" | grep '^chain_count:' | sed 's/chain_count: *//' || echo "0")
STARTED=$(echo "$FRONTMATTER" | grep '^started:' | sed 's/started: *//' || echo "0")

# Validate
[[ ! "$ITERATION" =~ ^[0-9]+$ ]] && { rm -f "$STATE_FILE"; exit 0; }
[[ ! "$MAX_ITERATIONS" =~ ^[0-9]+$ ]] && { rm -f "$STATE_FILE"; exit 0; }
[[ ! "$CHAIN_COUNT" =~ ^[0-9]+$ ]] && CHAIN_COUNT=0

# Calculate elapsed time
NOW=$(date +%s)
[[ "$STARTED" =~ ^[0-9]+$ ]] || STARTED=$NOW
ELAPSED=$((NOW - STARTED))
ELAPSED_MIN=$((ELAPSED / 60))

# Handle auto-chain waiting
if [[ -f "$NEXT_FILE" ]]; then
  NEXT_TASK=$(cat "$NEXT_FILE")
  rm -f "$NEXT_FILE"

  CHAIN_COUNT=$((CHAIN_COUNT + 1))

  if [[ $CHAIN_COUNT -gt 3 ]]; then
    echo "🛑 [$SESSION_ID] Auto-chain limit (3) reached."
    echo "💡 Suggested: $NEXT_TASK"
    [[ -f "$PID_FILE" ]] && { kill $(cat "$PID_FILE") 2>/dev/null || true; rm -f "$PID_FILE"; }
    rm -f "$STATE_FILE"
    exit 0
  fi

  cat > "$STATE_FILE" << EOF
---
iteration: 1
max_iterations: 100
started: $(date +%s)
auto_chain: true
chain_count: $CHAIN_COUNT
transcript_path: $TRANSCRIPT_PATH
---
$NEXT_TASK
EOF

  jq -n \
    --arg prompt "$NEXT_TASK" \
    --arg msg "🔗 [$SESSION_ID] Chain $CHAIN_COUNT/3 - Starting: $NEXT_TASK" \
    '{
      "decision": "block",
      "reason": $prompt,
      "systemMessage": $msg
    }'
  exit 0
fi

# Extract last assistant message
LAST_OUTPUT=$(grep '"role":"assistant"' "$TRANSCRIPT_PATH" | tail -1 | jq -r '
  .message.content |
  map(select(.type == "text")) |
  map(.text) |
  join("\n")
' 2>/dev/null || echo "")

# Check completion signals
if echo "$LAST_OUTPUT" | grep -qE "<autoloop-complete>(PASS|FAIL|BLOCKED|NEED_INPUT)"; then
  SIGNAL=$(echo "$LAST_OUTPUT" | grep -oE "<autoloop-complete>[^<]+" | sed 's/<autoloop-complete>//')

  case "$SIGNAL" in
    PASS*)
      SUGGESTED_NEXT=$(echo "$LAST_OUTPUT" | grep -oE '/autoloop "[^"]+"|/autoloop [^"[:space:]]+' | head -1 | sed 's/^\/autoloop //' || echo "")

      if [[ "$AUTO_CHAIN" == "true" ]] && [[ -n "$SUGGESTED_NEXT" ]]; then
        echo "✅ [$SESSION_ID] Done in ${ELAPSED_MIN}m! Chaining in 60s..."
        echo "💡 Next: $SUGGESTED_NEXT"
        echo "(Type to cancel)"

        echo "$SUGGESTED_NEXT" > "$NEXT_FILE"

        jq -n \
          --arg msg "⏳ [$SESSION_ID] Continuing in 60s: $SUGGESTED_NEXT (type to cancel)" \
          '{
            "decision": "block",
            "reason": "",
            "systemMessage": $msg
          }'
        exit 0
      fi

      echo "✅ [$SESSION_ID] Complete! (${ELAPSED_MIN}m, ${ITERATION} iterations)"
      ;;

    FAIL*)
      REASON=$(echo "$SIGNAL" | sed 's/^FAIL: *//')
      echo "❌ [$SESSION_ID] Failed: $REASON"
      ;;

    BLOCKED*)
      REASON=$(echo "$SIGNAL" | sed 's/^BLOCKED: *//')
      echo "🚧 [$SESSION_ID] Blocked: $REASON"
      ;;

    NEED_INPUT*)
      QUESTION=$(echo "$SIGNAL" | sed 's/^NEED_INPUT: *//')
      echo "❓ [$SESSION_ID] Input needed: $QUESTION"
      ;;
  esac

  [[ -f "$PID_FILE" ]] && { kill $(cat "$PID_FILE") 2>/dev/null || true; rm -f "$PID_FILE"; }
  rm -f "$STATE_FILE"
  exit 0
fi

# Check max iterations
if [[ $MAX_ITERATIONS -gt 0 ]] && [[ $ITERATION -ge $MAX_ITERATIONS ]]; then
  echo "🛑 [$SESSION_ID] Max iterations ($MAX_ITERATIONS) after ${ELAPSED_MIN}m"
  [[ -f "$PID_FILE" ]] && { kill $(cat "$PID_FILE") 2>/dev/null || true; rm -f "$PID_FILE"; }
  rm -f "$STATE_FILE"
  exit 0
fi

# Continue loop
NEXT_ITERATION=$((ITERATION + 1))
TASK_TEXT=$(awk '/^---$/{i++; next} i>=2' "$STATE_FILE")

# Update iteration
sed -i '' "s/^iteration: .*/iteration: $NEXT_ITERATION/" "$STATE_FILE" 2>/dev/null || \
sed -i "s/^iteration: .*/iteration: $NEXT_ITERATION/" "$STATE_FILE"

jq -n \
  --arg prompt "$TASK_TEXT" \
  --arg msg "🔄 [$SESSION_ID] Iter $NEXT_ITERATION/$MAX_ITERATIONS | ${ELAPSED_MIN}m - Continue. Output <autoloop-complete>PASS</autoloop-complete> when done." \
  '{
    "decision": "block",
    "reason": $prompt,
    "systemMessage": $msg
  }'

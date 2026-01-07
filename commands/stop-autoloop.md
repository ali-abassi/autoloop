---
description: Stop autoloop sessions (all or specific)
allowed-tools: Bash, Read, Write
argument-hint: "[session-id] or 'all'"
---

# Stop Autoloop

```bash
# List active sessions
echo "🔍 Active autoloop sessions:"
for f in .claude/autoloop-*.local.md 2>/dev/null; do
  [[ -f "$f" ]] || continue
  SID=$(basename "$f" | sed 's/autoloop-//' | sed 's/.local.md//')
  TASK=$(awk '/^---$/{i++; next} i>=2' "$f" | head -1)
  echo "  • $SID: $TASK"
done

# Stop all sessions
echo ""
echo "🛑 Stopping all autoloop sessions..."

for f in .claude/autoloop-*.local.md 2>/dev/null; do
  [[ -f "$f" ]] || continue
  SID=$(basename "$f" | sed 's/autoloop-//' | sed 's/.local.md//')

  # Kill caffeinate for this session
  if [[ -f ".claude/autoloop-${SID}.pid" ]]; then
    kill $(cat ".claude/autoloop-${SID}.pid") 2>/dev/null || true
    rm -f ".claude/autoloop-${SID}.pid"
  fi

  # Remove next file if exists
  rm -f ".claude/autoloop-${SID}-next.txt"

  # Remove state file
  rm -f "$f"

  echo "  ✓ Stopped session $SID"
done

echo ""
echo "✅ All autoloop sessions stopped."
```

You can start a new one with `/autoloop "your task"`.

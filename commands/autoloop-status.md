---
description: Show status of all autoloop sessions
allowed-tools: Bash, Read
argument-hint: ""
---

# Autoloop Status

```bash
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "📊 AUTOLOOP SESSIONS"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

FOUND=0
NOW=$(date +%s)

for f in .claude/autoloop-*.local.md 2>/dev/null; do
  [[ -f "$f" ]] || continue
  [[ "$f" == *"-next.txt" ]] && continue
  FOUND=1

  SID=$(basename "$f" | sed 's/autoloop-//' | sed 's/.local.md//')

  FRONTMATTER=$(sed -n '/^---$/,/^---$/{ /^---$/d; p; }' "$f")
  ITERATION=$(echo "$FRONTMATTER" | grep '^iteration:' | sed 's/iteration: *//' || echo "1")
  MAX_ITER=$(echo "$FRONTMATTER" | grep '^max_iterations:' | sed 's/max_iterations: *//' || echo "100")
  STARTED=$(echo "$FRONTMATTER" | grep '^started:' | sed 's/started: *//' || echo "$NOW")
  CHAIN_COUNT=$(echo "$FRONTMATTER" | grep '^chain_count:' | sed 's/chain_count: *//' || echo "0")

  ELAPSED=$((NOW - STARTED))
  ELAPSED_MIN=$((ELAPSED / 60))
  ELAPSED_SEC=$((ELAPSED % 60))

  TASK=$(awk '/^---$/{i++; next} i>=2' "$f" | head -1 | cut -c1-45)
  [[ ${#TASK} -ge 45 ]] && TASK="${TASK}..."

  echo "🔑 $SID | Iter $ITERATION/$MAX_ITER | ${ELAPSED_MIN}m${ELAPSED_SEC}s"
  echo "   $TASK"
  [[ "$CHAIN_COUNT" -gt 0 ]] && echo "   🔗 Chain $CHAIN_COUNT/3"
  echo ""
done

if [[ $FOUND -eq 0 ]]; then
  echo "No active sessions."
  echo ""
  echo "Start: /autoloop \"your task\""
fi

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
```

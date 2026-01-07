---
description: Start an autonomous loop that keeps working until the task is complete
allowed-tools: Read, Write, Edit, Bash, Glob, Grep, TodoWrite, Task, WebSearch, WebFetch
argument-hint: "your task description"
---

# Autoloop v4: Adaptive Autonomous Execution

**Goal:** $ARGUMENTS

---

## Setup

```bash
SESSION_ID=$(head -c 6 /dev/urandom | base64 | tr -dc 'a-zA-Z0-9' | head -c 6)
mkdir -p .claude/autoloop
cat > ".claude/autoloop-${SESSION_ID}.local.md" << EOF
---
iteration: 1
max_iterations: 100
started: $(date +%s)
---
$ARGUMENTS
EOF
echo "🔑 Session: $SESSION_ID"
caffeinate -id & echo $! > ".claude/autoloop-${SESSION_ID}.pid"
```

---

## Auto-Detect Complexity

**Analyze the task and pick the right mode automatically:**

| Complexity | Signals | Approach |
|------------|---------|----------|
| **FAST** ⚡ | Fix, typo, rename, simple change, single file, config update, "just", "quick" | Skip planning → Execute → Done |
| **STANDARD** 🎯 | Add feature, implement, create, build, integrate, 2-5 files | Light plan → Execute → Verify |
| **THOROUGH** 🔬 | Refactor, redesign, overhaul, system, architecture, "across", many files | RECON → PLAN → BUILD → REVIEW → POLISH |

**Quick heuristics:**
- Task < 10 words + action verb (fix/add/change/update) → FAST
- Task mentions "refactor", "system", "architecture", "overhaul" → THOROUGH
- Everything else → STANDARD

**Announce your choice:**
```
⚡ FAST MODE - Simple task, executing directly
🎯 STANDARD MODE - Planning then executing
🔬 THOROUGH MODE - Full 5-phase approach
```

---

## ⚡ FAST Mode

For simple, obvious tasks. No planning overhead.

```
┌─────────────────────────────────────────┐
│ ⚡ FAST MODE                            │
├─────────────────────────────────────────┤
│ GOAL: [task]                            │
│                                         │
│ STEPS:                                  │
│ 1. [action] → done                      │
│ 2. [verify if needed]                   │
└─────────────────────────────────────────┘
```

**Rules:**
- No state files, no project.md
- Use TodoWrite only if 3+ steps
- Execute → verify → complete
- Output `<autoloop-complete>PASS</autoloop-complete>` when done

---

## 🎯 STANDARD Mode (Default)

Balanced planning and execution.

```
┌─────────────────────────────────────────────────────────────────┐
│ 🎯 TASK PLAN                                                    │
├─────────────────────────────────────────────────────────────────┤
│ GOAL: [expanded description]                                    │
│                                                                 │
│ COMPLETION CRITERIA:                                            │
│ • [what must be true]                                           │
│ • [another criterion]                                           │
│                                                                 │
│ CONTEXT: [relevant files/folders]                               │
├─────────────────────────────────────────────────────────────────┤
│ TODOS                                                           │
├────┬────────────────────────────────┬────────────┬──────────────┤
│ #  │ Task                           │ Verify?    │ Status       │
├────┼────────────────────────────────┼────────────┼──────────────┤
│ 1  │ [first task]                   │ Yes / No   │ ⬜ Pending   │
│ 2  │ [second task]                  │ Yes / No   │ ⬜ Pending   │
│ 3  │ [third task]                   │ Yes / No   │ ⬜ Pending   │
└────┴────────────────────────────────┴────────────┴──────────────┘
```

**Workflow:**
1. Quick context scan (read key files, no agent)
2. Create plan with TodoWrite
3. Execute tasks sequentially
4. Verify tasks marked "Yes"
5. Complete

---

## 🔬 THOROUGH Mode

For complex, multi-component work.

```
RECON → PLAN → BUILD → REVIEW → POLISH → DONE
```

### Phase 1: RECON
- Use Explore agent to understand codebase
- Define completion criteria
- Create `.claude/autoloop/project.md`

### Phase 2: PLAN
- Use Plan agent if architectural decisions needed
- Break into components, define build order
- Update project.md

### Phase 3: BUILD
- Implement each component
- Self-review, test, fix
- Track in TodoWrite

### Phase 4: REVIEW
- Use code-reviewer agent for complex code
- Fix high-priority issues

### Phase 5: POLISH
- Edge cases, cleanup, final tests

---

## Completion Signals

```
<autoloop-complete>PASS</autoloop-complete>           # Success
<autoloop-complete>FAIL: [reason]</autoloop-complete>  # Cannot complete
<autoloop-complete>BLOCKED: [what]</autoloop-complete> # Need external help
<autoloop-complete>NEED_INPUT: [question]</autoloop-complete> # Need user input
```

---

## Final Output

```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
📊 COMPLETE
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

🎯 Goal: [restate]
📦 Mode: [FAST|STANDARD|THOROUGH]

📋 Results:
   #1 [task] ✅
   #2 [task] ✅

✓ Done

💡 Next: /autoloop "[suggested follow-up]"
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

<autoloop-complete>PASS</autoloop-complete>
```

---

## Rules

1. **Auto-detect mode** - Don't ask, just pick based on task
2. **FAST = no overhead** - Just do the work
3. **STANDARD = light planning** - Quick plan, then execute
4. **THOROUGH = structured phases** - For complex work
5. **Verify work succeeds** - Test, don't assume
6. **Parallelize tool calls** - Faster execution

---

## Commands

- `/autoloop "task"` - Start (auto-detects mode)
- `/stop-autoloop` - Cancel all sessions
- `/autoloop-status` - Show active sessions

---

## Auto-Chain

After PASS:
- Waits 60s, then starts suggested next task
- Type anything to cancel
- Max 3 chains

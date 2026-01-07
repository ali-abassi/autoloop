# Autoloop v4

Adaptive autonomous task loop for Claude Code. Auto-detects task complexity and adjusts its approach.

## Install

```bash
claude plugins add github:ali-abassi/autoloop
```

## Usage

```bash
/autoloop "your task description"
```

That's it. It figures out the rest.

## How It Works

Autoloop analyzes your task and picks the right mode:

| Task Type | Mode | What Happens |
|-----------|------|--------------|
| Simple (fix typo, rename, quick change) | ⚡ FAST | Executes directly, no planning |
| Standard (add feature, implement, build) | 🎯 STANDARD | Light planning → execute → verify |
| Complex (refactor, redesign, architecture) | 🔬 THOROUGH | Full 5-phase approach |

## Commands

| Command | Description |
|---------|-------------|
| `/autoloop "task"` | Start autonomous loop |
| `/autoloop-status` | Show active sessions |
| `/stop-autoloop` | Stop all sessions |

## Features

- **Auto-complexity detection** - No flags needed
- **Multi-session support** - Run multiple autoloops in parallel
- **Auto-chaining** - Suggests and starts follow-up tasks
- **Sleep prevention** - Keeps Mac awake during long tasks
- **Iteration tracking** - Shows progress and elapsed time

## Completion Signals

The loop ends when Claude outputs one of:

```
<autoloop-complete>PASS</autoloop-complete>      # Success
<autoloop-complete>FAIL: reason</autoloop-complete>   # Failed
<autoloop-complete>BLOCKED: what</autoloop-complete>  # Needs help
<autoloop-complete>NEED_INPUT: question</autoloop-complete>  # Question for user
```

## License

MIT

# Skills

The plugin ships 16 skills under [`../skills/`](../skills). Skills are Markdown files that Zcode loads on demand — they teach the agent when to use each tool and how to interpret the results.

This document groups the skills by purpose and points to the most useful entry points.

## Invocable skills (8)

These skills expose slash commands. Invoke them with `/<name>` in any Zcode session.

### `/recall`

Search memory by meaning or keyword. Wraps the `memory_recall` and `memory_smart_search` MCP tools.

**Use when:** you need to find something the agent did in a previous session but cannot remember the exact words.

Example:

```
> /recall "what was the bug in the auth refresh last week?"
```

### `/recap`

Summarise recent work in the current project. Wraps `memory_recap`.

**Use when:** you are starting a new session and want a quick overview of what was last done.

Example:

```
> /recap
```

### `/handoff`

Resume a previous session explicitly. Wraps `memory_handoff`.

**Use when:** you want to pick up exactly where a prior session left off, with full context loaded.

Example:

```
> /handoff sess_abc123
```

### `/remember`

Save a fact, decision, or lesson to memory. Wraps `memory_save` and `memory_lesson_save`.

**Use when:** you make a decision or learn something that should survive across sessions.

Example:

```
> /remember "the auth refresh bug was caused by clock skew between app and DB, fix is NTP sync not code"
```

### `/forget`

Delete memories (with audit trail). Wraps `memory_governance_delete`.

**Use when:** you want to remove a memory that turned out to be wrong or sensitive.

Example:

```
> /forget memory_id_xyz
```

### `/session-history`

List and inspect past sessions. Wraps `memory_sessions` and `memory_session_history`.

**Use when:** you want to find a specific session by date, project, or first prompt.

Example:

```
> /session-history --project my-app --since "last week"
```

### `/commit-context`

Show the conversation behind a commit. Wraps `memory_commit_lookup` and `memory_session_history`.

**Use when:** you see a commit and want to know why it was made.

Example:

```
> /commit-context 1783213712
```

### `/commit-history`

List commits tied to a session. Wraps `memory_commits`.

**Use when:** you want to enumerate everything a session produced.

Example:

```
> /commit-history sess_abc123
```

## Reference skills (7)

These skills are loaded automatically when the situation matches. They are not invoked directly but they shape how the agent uses memory.

### `agentmemory`

Top-level guide to the memory layer. Loaded when the agent needs to understand what memory is available.

### `agentmemory-architecture`

Internal architecture and data model. Loaded when debugging capture or planning a new integration.

### `agentmemory-config`

Configuration flags and environment variables. Loaded when the user asks how to tune capture behaviour.

### `agentmemory-hooks`

Hook reference. A condensed version of [events reference](./02-events-reference.md). Loaded when the agent is debugging hooks.

### `agentmemory-mcp-tools`

Reference for the 50+ MCP tools exposed by `@agentmemory/mcp`. Loaded when the agent is unsure which tool to call.

### `agentmemory-rest-api`

REST API reference. Loaded when the agent needs to make HTTP calls directly.

### `agentmemory-agents`

Multi-agent coordination patterns (subagents, mesh sync, team share). Loaded when the agent is orchestrating subagents.

## Meta skill (1)

### `write-agentmemory-skill`

Author new skills backed by memory. Loaded when the user asks the agent to create a new skill.

## File layout

Each skill is a directory under [`../skills/`](../skills) containing a `SKILL.md` (required) and optionally:

- `REFERENCE.md` — deep reference loaded on demand
- `EXAMPLES.md` — worked examples loaded on demand

```
skills/
├── recall/
│   ├── SKILL.md
│   └── EXAMPLES.md
├── recap/
│   ├── SKILL.md
│   └── EXAMPLES.md
└── ... (one directory per skill)
```

## Adding a new skill

1. Create a directory under `skills/` with a `SKILL.md` file.
2. Follow the skill authoring conventions in `skills/write-agentmemory-skill/SKILL.md`.
3. Run `./scripts/probe-hook.sh` to confirm no existing skill conflicts.
4. Open a PR.

## MCP tools exposed by the plugin

The `@agentmemory/mcp` package exposes 50+ tools. The most commonly used:

| Tool | Purpose |
|---|---|
| `memory_recall` | Search memory by meaning or keyword |
| `memory_save` | Save a fact with type and tags |
| `memory_lesson_save` | Save a lesson with confidence and decay |
| `memory_session_history` | List or inspect past sessions |
| `memory_session_lookup` | Look up a session by ID |
| `memory_recap` | Summarise recent work in a project |
| `memory_handoff` | Resume a previous session |
| `memory_crystallize` | Compress completed action chains into crystals |
| `memory_reflect` | Synthesise higher-order insights across memories |
| `memory_consolidate` | Run the 4-tier consolidation pipeline |
| `memory_health` | Server health check |
| `memory_diagnose` | Run subsystem health checks |
| `memory_heal` | Auto-fix issues found by diagnose |

See [`skills/agentmemory-mcp-tools/REFERENCE.md`](../skills/agentmemory-mcp-tools/REFERENCE.md) for the full list.
---
name: agentmemory
description: Use this for long-running projects needing continuity. Automatically captures sessions/prompts/tools via hooks. Explicitly save and recall facts, decisions, code patterns, user prefs with tags. Call when context is missing, for handoff/resume, or to store lessons. The full memory_* toolset is provided by this plugin.
---

This plugin provides unified agent memory.

## Automatic background capture (hooks)
The plugin registers hooks that automatically observe and record:
- Session start / resume
- User prompts
- Tool use (input + output, with limits)
- Tool failures
- Session stop

You do **not** need to manually call remember for routine work — the hooks do zero-LLM capture in the background. This is the main value for long-running projects.

## Explicit memory tools (via MCP)
When this plugin is active you get the full set of agentmemory tools (memory_*). Main ones:

- `remember` — save facts, decisions, code patterns, user preferences with concept tags.
- `recall` / `memory_smart_search` / `memory_facet_query` — retrieve relevant past context (hybrid search).
- `handoff` — resume a previous session with its context.
- `recap` — rollup of recent sessions.
- `memory_timeline`, `memory_sessions`, `memory_file_history` — inspect history.
- `memory_slot_*` — structured persistent slots.
- `memory_graph_query`, `memory_relations` — knowledge graph.

Configuration (if needed) lives in `~/.agentmemory/.env` (AGENTMEMORY_URL, secret, auto-compress etc.). The MCP bridge talks to the memory server (default http://localhost:3111).

## When to use
- Long projects spanning many sessions → rely on automatic hooks + explicit recall when context is missing.
- User preferences or recurring gotchas → remember with tags.
- Debugging or "what did we decide last time" → recall or timeline.
- Switching context or resuming work → handoff.

The memory is shared across agents if they all connect to the same backend.

See also the other memory skills (recap, handoff, remember, recall, commit-context etc.) if installed globally.
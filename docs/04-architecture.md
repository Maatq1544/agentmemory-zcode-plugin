# Architecture

This document explains how a tool call in Zcode becomes an observation in agentmemory, and what guarantees the plugin provides along the way.

## Bird's-eye view

```
┌──────────────────────────────────────────────────────────────────────┐
│                          Zcode runtime                              │
│                                                                      │
│  user prompt ──► agent ──► tool call ──► result ──► response        │
│       │            │           │            │            │           │
│       ▼            │           ▼            ▼            │           │
│  ┌──────────┐      │    ┌──────────┐  ┌──────────┐      │           │
│  │ session- │      │    │pre-tool- │  │post-tool-│      │           │
│  │ start    │      │    │use.mjs   │  │use.mjs   │      │           │
│  └────┬─────┘      │    └────┬─────┘  └────┬─────┘      │           │
│       │            │         │             │            │           │
└───────┼────────────┼─────────┼─────────────┼────────────┘           │
        │            │         │             │                        │
        ▼            │         ▼             ▼                        │
   ┌────────────────────────────────────────────────┐                 │
   │           hooks/run-hook (bash)                │                 │
   │     dispatches event name → Node script        │                 │
   └────────────────────────┬───────────────────────┘                 │
                            │                                         │
                            ▼                                         │
            ┌───────────────────────────────────────┐                 │
            │     hooks/scripts/<event>.mjs         │                 │
            │                                       │                 │
            │  1. read JSON from stdin              │                 │
            │  2. resolve project (git toplevel)    │                 │
            │  3. truncate output to 8 KB           │                 │
            │  4. extract base64 images             │                 │
            │  5. skip if SDK_CHILD=1               │                 │
            │  6. POST /agentmemory/observe (3 s)   │                 │
            │  7. self-exit after 500 ms            │                 │
            └────────────────┬──────────────────────┘                 │
                             │                                        │
                             ▼                                        │
                  ┌──────────────────────┐                            │
                  │   agentmemory        │                            │
                  │   REST server        │                            │
                  │   localhost:3111     │                            │
                  │                      │                            │
                  │  stores observations │                            │
                  │  serves viewer @3113 │                            │
                  │  exposes MCP @stdio  │                            │
                  └──────────────────────┘                            │
                                                                      │
   ┌──────────────────────────────────────────────────────┐           │
   │              @agentmemory/mcp (MCP server)           │           │
   │                                                       │           │
   │  memory_recall, memory_save, memory_lesson_save, ... │◄──────────┤
   │                                                       │  agent    │
   └──────────────────────────────────────────────────────┘  uses     │
                                                                 tools  │
```

## The four boundaries

The plugin crosses four boundaries in the lifecycle of an observation:

### 1. Zcode runtime → hook process

Zcode spawns a child process for each lifecycle event and pipes the JSON payload to its stdin. The hook script reads stdin to completion, parses the JSON, and proceeds.

**Cost:** one process spawn + one JSON parse. ~1 ms typical.

**Failure mode:** if the child process takes longer than Zcode's hook timeout (default 60 s per Zcode config), the runtime kills it. Our hooks self-exit after 500 ms so this never fires.

### 2. Hook script → dispatcher

Each hook script is launched by `hooks/run-hook <event>`, a tiny bash dispatcher. The dispatcher resolves the event name to the script path and `exec`s it with `node`.

**Cost:** one `exec` call. Sub-millisecond.

**Why a dispatcher?** Without it, `hooks.json` would have to hard-code all 13 script paths. The dispatcher lets us add new events without touching `hooks.json` — just drop a new script in `scripts/` and add one line to `run-hook`.

### 3. Hook script → REST server

The hook `POST`s the normalised observation to `${AGENTMEMORY_URL}/agentmemory/observe`. Fire-and-forget with `AbortSignal.timeout(3000)`.

**Cost:** one HTTP round-trip. ~5–50 ms typical on localhost.

**Failure handling:** errors are caught and swallowed. The agent never sees a failed capture.

**Why fire-and-forget?** Capture is a side-effect, not a critical path. If the server is down or slow, the agent should keep working — observations can be backfilled later (or not; they are best-effort by design).

### 4. REST server → MCP server → agent

The agentmemory REST server stores observations and exposes them through:

- A viewer at `http://localhost:3113` for humans.
- An MCP server at `@agentmemory/mcp` for the agent.

When the agent invokes a tool like `memory_recall`, the MCP server translates it into a REST call (`POST /agentmemory/search`), fetches the matching observations, and returns them in a format the agent can consume.

## Key design decisions

### Single dispatcher, many scripts

We could have inlined all 13 hook handlers into one large script. We split them because:

- Each script is small (~100 lines) and easy to review.
- A bug in one script cannot crash the others.
- Adding a new event is one file + one line in `run-hook`, no merge conflicts.

### 8 KB output truncation

Tool outputs can be megabytes (e.g. reading a large file). Capturing the full output would:

- Bloat the observation store.
- Slow down `memory_recall` (every search would scan those megabytes).
- Make LLM context injection expensive.

8 KB is empirically the sweet spot: enough for most tool responses, small enough to keep the store fast.

### Image extraction

Some tools return base64 image data (screenshots, vision results). Storing that inline makes the observation huge and hard to search. We extract images to a separate field and store the raw bytes — `memory_vision_search` can then match images semantically without polluting text search.

### SDK child skip

If the agentmemory SDK is writing observations directly (e.g. from inside another tool), the hooks would double-record. The `AGENTMEMORY_SDK_CHILD` env var lets the SDK signal "I'm handling this" and the hooks step aside.

### Project-scoped memory

`git rev-parse --show-toplevel` + `basename` gives a stable project name without configuration. Two repos in different directories automatically have isolated memory.

## What the plugin does not do

- **It does not decide what is important.** All observations are recorded equally. Selection happens later, in `memory_save` / `memory_lesson_save` / `memory_crystallize`.
- **It does not delete or modify observations.** Cleanup is a separate operation (`memory_forget`, `memory_retention_evict`).
- **It does not run LLM compression by default.** That is `AGENTMEMORY_AUTO_COMPRESS=true`, opt-in.
- **It does not implement context injection by default.** That is `AGENTMEMORY_INJECT_CONTEXT=true`, opt-in.
- **It does not block the agent.** Every operation is bounded by a timeout, and errors are swallowed.

## Operational characteristics

| Metric | Value |
|---|---|
| Hook process spawn cost | ~5 ms |
| HTTP round-trip to server | ~5–50 ms (localhost) |
| Total overhead per tool call | ~10–60 ms |
| Maximum blocking time on agent | 500 ms (self-exit) |
| Storage per observation | ~9 KB max (8 KB output + metadata) |
| HTTP timeout | 3 s |
| Server health-check interval | n/a (on-demand) |

These numbers come from measuring the plugin against a local agentmemory server on macOS 15 / Apple Silicon. They will vary on different hardware but the order of magnitude is stable.
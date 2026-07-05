# Events Reference

This document specifies the payload that each lifecycle hook receives from Zcode and the observation it writes back to the agentmemory server. Use this as the authoritative reference when:

- Writing custom hooks that piggy-back on the same dispatcher.
- Debugging why a particular observation is or is not being recorded.
- Building tooling that consumes the observation stream.

## Wire format

All hooks receive a single JSON object on stdin. The shape varies slightly by event but the top-level fields are stable:

```json
{
  "session_id":  "sess_<uuid>",
  "sessionId":   "sess_<uuid>",   // legacy alias — same value
  "cwd":         "/absolute/path",
  "event":       "PostToolUse",   // event name (sometimes present)
  "tool_name":   "Read",          // only for tool events
  "tool_input":  { ... },         // only for tool events
  "tool_response": "..."          // only for PostToolUse / PostToolUseFailure
}
```

Scripts normalise this to a unified observation payload:

```json
{
  "hookType":   "post_tool_use",
  "sessionId":  "sess_<uuid>",
  "project":    "<resolved project name>",
  "cwd":        "/absolute/path",
  "timestamp":  "2026-07-05T04:00:00.000Z",
  "data": {
    "tool_name":    "Read",
    "tool_input":   { ... },
    "tool_output":  "...",
    "image_data":   "data:image/png;base64,..."   // optional
  }
}
```

This is `POST`-ed to `${AGENTMEMORY_URL}/agentmemory/observe` with a 3-second timeout. Failures are swallowed silently — capture must never block the agent.

## Common normalisation rules

These apply to every event.

### Project resolution

```
AGENTMEMORY_PROJECT_NAME env → git rev-parse --show-toplevel basename → basename(cwd)
```

See [docs/01-configuration.md](./01-configuration.md) for the full resolution order.

### Output truncation

String outputs over 8 000 characters are truncated with `[...truncated]` appended. Object outputs are `JSON.stringify`'d first, then truncated. This is intentional: the goal is to capture what the agent saw, not to duplicate large files.

### Image extraction

If a string output starts with `data:image/`, `iVBORw0K` (PNG header), or `/9j/` (JPEG header), it is treated as base64 image data and moved to `data.image_data`. The `tool_output` field is replaced with `[image data extracted]` and the raw bytes are stored separately for vision search.

Objects are scanned recursively for image-data fields; the first match wins.

### SDK child skip

If `AGENTMEMORY_SDK_CHILD=1` in the environment, or the payload's `entrypoint === "sdk-ts"`, the hook exits immediately without writing. This prevents double-recording when the agentmemory SDK writes observations directly.

## Per-event schemas

### SessionStart

**Fires when:** A new Zcode session starts, resumes, or clears.

**Input payload:**

```json
{
  "session_id": "sess_<uuid>",
  "cwd":        "/abs/path",
  "event":      "startup" | "resume" | "clear"
}
```

**Script behaviour:**

1. Resolves `sessionId` (uses payload's `session_id` or generates `ses_<base36-timestamp>`).
2. Resolves `project`.
3. If `AGENTMEMORY_INJECT_CONTEXT` is unset or `false`:
   - `POST /agentmemory/session/start` with `sessionId`, `project`, `cwd` — fire-and-forget, 800 ms timeout.
   - Exits.
4. If `AGENTMEMORY_INJECT_CONTEXT=true`:
   - `POST /agentmemory/session/start` synchronously, 1500 ms timeout.
   - On 200 response with `result.context`, writes `context` to stdout. Zcode merges this into the system prompt.

**No observation is written.** This hook only registers the session.

### UserPromptSubmit

**Fires when:** The user submits any message.

**Input payload:** The raw prompt text (no structured `tool_*` fields).

**Observation written:**

```json
{
  "hookType":  "user_prompt_submit",
  "data": {
    "prompt": "<the full prompt text>"
  }
}
```

### PreToolUse

**Fires when:** Before any of `Edit`, `Write`, `Read`, `Glob`, `Grep` runs.

Matcher is `Edit|Write|Read|Glob|Grep`. Other tools (Bash, Agent, Skill) do not trigger this hook by default.

**Input payload:**

```json
{
  "tool_name":  "Edit",
  "tool_input": { "file_path": "...", "old_string": "...", "new_string": "..." }
}
```

**Observation written:**

```json
{
  "hookType": "pre_tool_use",
  "data": {
    "tool_name":  "Edit",
    "tool_input": { ... }
  }
}
```

Use this to reconstruct *intent* — what the agent was about to do — before the tool actually ran.

### PostToolUse

**Fires when:** After any tool completes successfully.

**Input payload:**

```json
{
  "tool_name":     "Read",
  "tool_input":    { "file_path": "..." },
  "tool_response": "<the result>"
}
```

**Observation written:**

```json
{
  "hookType": "post_tool_use",
  "data": {
    "tool_name":   "Read",
    "tool_input":  { ... },
    "tool_output": "<truncated to 8 KB>"
    // + optional image_data when output is base64 image
  }
}
```

### PostToolUseFailure

**Fires when:** Any tool call fails.

Same payload shape as `PostToolUse`, but `tool_response` contains the error message.

**Observation written:**

```json
{
  "hookType": "post_tool_use_failure",
  "data": {
    "tool_name":   "Bash",
    "tool_input":  { "command": "..." },
    "tool_output": "<error message>"
  }
}
```

Use this to reconstruct debugging history — what the agent tried, why it failed, and how it recovered.

### PreCompact

**Fires when:** Right before Zcode trims long-session context.

**No structured payload** — the script reads from stdin whatever Zcode provides, which is typically `{ session_id, cwd }`.

**Observation written:**

```json
{
  "hookType": "pre_compact",
  "data": {
    "compaction_boundary": "<ISO timestamp>"
  }
}
```

This is the hook that lets you restore context after compaction: the boundary timestamp is the last point at which the full session history was preserved.

### SubagentStart / SubagentStop

**Fire when:** A subagent is dispatched or finishes.

**Observation written (Start):**

```json
{
  "hookType": "subagent_start",
  "data": {
    "subagent_id":   "<id>",
    "subagent_type": "general-purpose" | "Explore" | "...",
    "parent_id":     "<parent session id>"
  }
}
```

**Observation written (Stop):**

```json
{
  "hookType": "subagent_stop",
  "data": {
    "subagent_id":   "<id>",
    "subagent_type": "...",
    "parent_id":     "<parent session id>",
    "result_count":  "<n observations>"
  }
}
```

### Notification

**Fires when:** A system notification fires (permission prompt, idle timeout, etc.).

**Observation written:**

```json
{
  "hookType": "notification",
  "data": {
    "notification_type": "permission_prompt" | "idle_timeout" | "...",
    "message":           "<the notification text>"
  }
}
```

### TaskCompleted

**Fires when:** A todo task is marked complete.

**Observation written:**

```json
{
  "hookType": "task_completed",
  "data": {
    "task_id":    "<id>",
    "task_title": "<human-readable title>",
    "result":     "<optional completion summary>"
  }
}
```

### Stop

**Fires when:** Generation finishes in a session (each turn end).

**Observation written:**

```json
{
  "hookType": "stop",
  "data": {
    "stop_reason": "end_turn" | "max_tokens" | "tool_use" | "..."
  }
}
```

### SessionEnd

**Fires when:** A Zcode session is closed.

**No observation written by default** in the upstream script — the hook only fires the `POST /agentmemory/session/end` request to finalise the session record.

If you need explicit end-of-session observation, see the upstream plugin source and modify `session-end.mjs` accordingly.

### post-commit (git hook, not a Zcode lifecycle event)

**Fires when:** After `git commit` runs.

**Script behaviour:**

1. Reads the commit SHA via `git rev-parse HEAD` (or `AGENTMEMORY_COMMIT_SHA` env).
2. Reads branch, remote URL, message, author, authoredAt, files via `git log`/`git diff-tree`.
3. Resolves the session from `AGENTMEMORY_SESSION_ID` env or the hook payload.
4. `POST /agentmemory/session/commit` with the assembled payload.

**No observation written.** This hook links a commit to the active session, powering `commit-context` and `commit-history` skills.

## Runtime guarantees

Every script makes these guarantees regardless of event:

- **Fire-and-forget capture.** The hook `POST`s the observation and returns immediately. Network errors are swallowed.
- **Self-exit after 500 ms.** Even if the HTTP request hangs, the hook process kills itself within 500 ms of starting the request. Total blocking time on the Zcode runtime is bounded.
- **3-second HTTP timeout.** `AbortSignal.timeout(3000)` ensures no single request blocks forever.
- **No stdout except for `SessionStart` context injection.** Other hooks never write to stdout, so they cannot interfere with Zcode's IO.

## Extending with custom hooks

To add a new hook:

1. Add a new case to the `case` block in `hooks/run-hook`.
2. Add a new script in `hooks/scripts/`.
3. Add the event registration to `hooks/hooks.json`.

Always follow the runtime guarantees above. Custom hooks that block or write to stdout will break the agent.
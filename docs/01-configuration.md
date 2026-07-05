# Configuration

The plugin is configured entirely through environment variables and the `.zcode-plugin/plugin.json` manifest. There is no separate config file to maintain.

## Environment variables

All scripts in [`hooks/scripts/`](../hooks/scripts) read the same set of variables. Defaults are baked in; override with the environment when you need non-standard behaviour.

| Variable | Default | Purpose |
|---|---|---|
| `AGENTMEMORY_URL` | `http://localhost:3111` | Base URL of the agentmemory REST server. Change this if you run the server on a different host or port. |
| `AGENTMEMORY_SECRET` | *(empty)* | Bearer token sent in the `Authorization` header. Leave empty for unauthenticated local servers; set to a non-empty value for authenticated deployments. |
| `AGENTMEMORY_PROJECT_NAME` | *(resolved from `git rev-parse --show-toplevel` → `basename`)* | Project name used to scope observations. Override when running outside a git repo or when you want a synthetic project name. |
| `AGENTMEMORY_INJECT_CONTEXT` | `false` | When `true`, `SessionStart` blocks for up to 1.5 seconds to fetch and inject prior session context into the new session. Useful for resuming work; costs a small amount of latency on every session start. |
| `AGENTMEMORY_AUTO_COMPRESS` | `false` | When `true`, observations are LLM-compressed before storage. Reduces storage and recall latency; spends tokens. Off by default. |
| `AGENTMEMORY_TOOLS` | `all` | Comma-separated subset of MCP tool names exposed by `@agentmemory/mcp`. Use to reduce tool-set noise when the agent has many MCP servers. |
| `AGENTMEMORY_SDK_CHILD` | *(unset)* | When set to `1`, hooks short-circuit and do not capture. Used when the agentmemory SDK is writing observations directly, to prevent double-recording. |
| `AGENTMEMORY_SESSION_ID` | *(from hook payload)* | Override the session ID. Used by the git `post-commit` hook to attribute commits to the active session. |
| `AGENTMEMORY_COMMIT_SHA` | *(resolved from `git rev-parse HEAD`)* | Override the commit SHA. Used by the git `post-commit` hook. |

## Setting environment variables

### Shell session

```bash
export AGENTMEMORY_URL=http://localhost:3111
export AGENTMEMORY_SECRET="<paste-token-here>"
zcode
```

### Per-project `.env`

Zcode reads `.env` from the working directory. Create one in your project root:

```bash
AGENTMEMORY_URL=http://localhost:3111
AGENTMEMORY_PROJECT_NAME=my-project
```

**Do not commit secrets** to `.env`. Add `.env` to `.gitignore`.

### In `.zcode-plugin/plugin.json`

The MCP server block in `.zcode-plugin/plugin.json` is the canonical place for non-secret environment defaults:

```json
{
  "mcpServers": {
    "agentmemory": {
      "command": "npx",
      "args": ["-y", "@agentmemory/mcp"],
      "env": {
        "AGENTMEMORY_URL": "http://localhost:3111",
        "AGENTMEMORY_SECRET": "",
        "AGENTMEMORY_TOOLS": "all"
      }
    }
  }
}
```

Secrets (`AGENTMEMORY_SECRET`) should be left empty in the manifest and provided through the shell environment or `.env`.

## Project name resolution

When `AGENTMEMORY_PROJECT_NAME` is unset, each script resolves the project name by:

1. Running `git rev-parse --show-toplevel` in the hook payload's `cwd` (or `process.cwd()` if absent), with a 500 ms timeout.
2. Taking `basename` of the toplevel path.
3. Falling back to `basename(cwd)` if the `git` call fails (not a git repo, git not installed, timeout).

This means **memory is automatically scoped per repository**. Two unrelated projects in different directories will not contaminate each other's observations, even if you run Zcode from `/Users/you/work` while editing files in `/Users/you/personal`.

If you want to override this — for example, to treat all your work as one project — set:

```bash
export AGENTMEMORY_PROJECT_NAME=ivan-work
```

## Opt-in LLM features

Two features spend tokens. Keep them off unless you have a clear reason.

### `AGENTMEMORY_INJECT_CONTEXT=true`

On `SessionStart`, the server returns a context block summarising the most relevant memories for the current project. The plugin writes that block to the hook's stdout, which Zcode merges into the new session's system prompt.

**Cost:** one extra HTTP round-trip per session start, blocked for up to 1.5 seconds. **Benefit:** the agent picks up prior work without you having to run `/recall` manually.

Recommended for long-running projects; not recommended for short-lived scripts.

### `AGENTMEMORY_AUTO_COMPRESS=true`

Each captured observation is sent through an LLM compressor before storage. Raw tool output is summarised into a compact representation.

**Cost:** one LLM call per observation. **Benefit:** smaller storage footprint, faster recall.

Recommended when storage cost matters more than capture latency. Off by default because the raw observation is usually more useful than the LLM summary for debugging.

## MCP tool subset

`AGENTMEMORY_TOOLS` lets you expose a subset of the 50+ memory tools through the MCP server. Useful when:

- The agent has multiple MCP servers and tool-set bloat slows down tool selection.
- You want to enforce a read-only mode by exposing only `memory_recall`, `memory_recap`, `memory_session_history`.

Examples:

```bash
# Read-only mode
export AGENTMEMORY_TOOLS=memory_recall,memory_recap,memory_session_history,memory_health

# Capture-only mode (no reads — agent can't query, but observations still flow)
export AGENTMEMORY_TOOLS=memory_observe
```

See [docs/03-skills.md](./03-skills.md) for the full tool list.

## Verifying your configuration

After changing environment variables, restart Zcode and run:

```bash
./scripts/probe-hook.sh session-start
```

The probe prints the resolved configuration. If `project` in the output does not match what you expect, `AGENTMEMORY_PROJECT_NAME` is not being honoured.
# Installation Guide

This document walks you through installing `agentmemory-zcode-plugin` end-to-end and verifying, with explicit checks at each stage, that capture is working before you trust it with a real session.

## Prerequisites

- **Zcode** ≥ 0.4.0 installed and on `PATH` (`zcode --version` should print a version)
- **Node.js** ≥ 18 (`node --version`)
- **Git** on `PATH` (`git --version`) — required for the post-commit hook
- **macOS, Linux, or Windows** with WSL — the bash dispatcher requires a POSIX shell on Unix, and `run-hook.cmd` covers Windows

## Step 1 — Install the agentmemory server

The server is a local REST API that stores observations and exposes a viewer at <http://localhost:3113>. It runs entirely on your machine; nothing is sent to a third party.

```bash
npm install -g @agentmemory/cli
agentmemory serve
```

You should see:

```
agentmemory server listening on http://localhost:3111
viewer available at   http://localhost:3113
```

Leave this running in a dedicated terminal. To run it as a background service instead, see the [agentmemory deployment docs](https://github.com/rohitg00/agentmemory/blob/main/deploy/README.md).

### Verify

In a new terminal:

```bash
curl -s http://localhost:3111/agentmemory/health | head -c 200
```

You should see `"status":"healthy"`. If you get a connection error, the server is not running or is bound to a different host/port.

## Step 2 — Install the plugin

### Option A — From the Zcode marketplace (recommended)

```bash
zcode plugin install agentmemory-zcode-plugin
```

### Option B — From this repository (for development or unreleased versions)

```bash
git clone https://github.com/Maatq1544/agentmemory-zcode-plugin.git
cd agentmemory-zcode-plugin
zcode plugin install .
```

### Option C — Manual install (no marketplace)

This option is for users who want full control over their Zcode configuration or are not using the marketplace. Two changes are required:

**1. Copy the plugin into the Zcode plugins directory:**

```bash
git clone https://github.com/Maatq1544/agentmemory-zcode-plugin.git \
  ~/.zcode/plugins/agentmemory-zcode-plugin
```

**2. Add the MCP server entry to `~/.zcode/cli/config.json`.**

Open `~/.zcode/cli/config.json` in your editor and locate the `mcp.servers` object. Add (or merge) the following block:

```json
{
  "agentmemory": {
    "type": "stdio",
    "command": "npx",
    "args": [
      "-y",
      "@agentmemory/mcp"
    ],
    "env": {
      "AGENTMEMORY_SECRET": "",
      "AGENTMEMORY_TOOLS": "all",
      "AGENTMEMORY_URL": "http://localhost:3111"
    }
  }
}
```

The resulting `mcp.servers` section should look like:

```json
{
  "mcp": {
    "servers": {
      "agentmemory": {
        "type": "stdio",
        "command": "npx",
        "args": ["-y", "@agentmemory/mcp"],
        "env": {
          "AGENTMEMORY_SECRET": "",
          "AGENTMEMORY_TOOLS": "all",
          "AGENTMEMORY_URL": "http://localhost:3111"
        }
      }
    }
  }
}
```

Notes:

- `"type": "stdio"` is the default transport in Zcode. If your existing config uses the shorthand form (omitting `type`), that is equivalent.
- Merge by hand if you already have other MCP servers configured — do not overwrite the entire `servers` block.
- If `AGENTMEMORY_URL` differs from `http://localhost:3111` (for example, you run the server on a different port), update the value here.
- For an authenticated server, leave `AGENTMEMORY_SECRET` empty in the file and provide it through the shell environment instead — see [docs/01-configuration.md](./docs/01-configuration.md).

**3. Register the hooks (if not using marketplace auto-discovery):**

The plugin's `hooks/hooks.json` registers all 12 lifecycle events. To activate them, copy the file's contents into `~/.zcode/cli/config.json` under a top-level `hooks` block:

```json
{
  "hooks": {
    "enabled": true,
    "events": {
      "SessionStart":         [ { "hooks": [ { "type": "command", "command": "/Users/you/.zcode/plugins/agentmemory-zcode-plugin/hooks/run-hook session-start" } ] } ],
      "UserPromptSubmit":     [ { "hooks": [ { "type": "command", "command": "/Users/you/.zcode/plugins/agentmemory-zcode-plugin/hooks/run-hook prompt-submit" } ] } ],
      "PreToolUse":           [ { "matcher": "Edit|Write|Read|Glob|Grep", "hooks": [ { "type": "command", "command": "/Users/you/.zcode/plugins/agentmemory-zcode-plugin/hooks/run-hook pre-tool-use" } ] } ],
      "PostToolUse":          [ { "hooks": [ { "type": "command", "command": "/Users/you/.zcode/plugins/agentmemory-zcode-plugin/hooks/run-hook post-tool-use" } ] } ],
      "PostToolUseFailure":   [ { "hooks": [ { "type": "command", "command": "/Users/you/.zcode/plugins/agentmemory-zcode-plugin/hooks/run-hook post-tool-failure" } ] } ],
      "PreCompact":           [ { "hooks": [ { "type": "command", "command": "/Users/you/.zcode/plugins/agentmemory-zcode-plugin/hooks/run-hook pre-compact" } ] } ],
      "SubagentStart":        [ { "hooks": [ { "type": "command", "command": "/Users/you/.zcode/plugins/agentmemory-zcode-plugin/hooks/run-hook subagent-start" } ] } ],
      "SubagentStop":         [ { "hooks": [ { "type": "command", "command": "/Users/you/.zcode/plugins/agentmemory-zcode-plugin/hooks/run-hook subagent-stop" } ] } ],
      "Notification":         [ { "hooks": [ { "type": "command", "command": "/Users/you/.zcode/plugins/agentmemory-zcode-plugin/hooks/run-hook notification" } ] } ],
      "TaskCompleted":        [ { "hooks": [ { "type": "command", "command": "/Users/you/.zcode/plugins/agentmemory-zcode-plugin/hooks/run-hook task-completed" } ] } ],
      "Stop":                 [ { "hooks": [ { "type": "command", "command": "/Users/you/.zcode/plugins/agentmemory-zcode-plugin/hooks/run-hook stop" } ] } ],
      "SessionEnd":           [ { "hooks": [ { "type": "command", "command": "/Users/you/.zcode/plugins/agentmemory-zcode-plugin/hooks/run-hook session-end" } ] } ]
    }
  }
}
```

Replace `/Users/you/.zcode/plugins/agentmemory-zcode-plugin` with the actual path where you cloned the repository. Make the scripts executable:

```bash
chmod +x ~/.zcode/plugins/agentmemory-zcode-plugin/hooks/run-hook
chmod +x ~/.zcode/plugins/agentmemory-zcode-plugin/hooks/scripts/*.mjs
```

> **Warning:** Do not register the same hook event in both `~/.zcode/cli/config.json` and the plugin's own `hooks/hooks.json` simultaneously. Doing so causes each tool call to fire two observation POSTs (see [docs/05-troubleshooting.md](./docs/05-troubleshooting.md)).

### Verify

```bash
zcode plugin list | grep agentmemory
```

You should see `agentmemory-zcode-plugin` listed and marked as enabled.

## Step 3 — Confirm hooks are registered

```bash
cat ~/.zcode/cli/config.json | jq '.hooks.events | keys'
```

You should see the seven Zcode event names (or twelve, depending on whether you also have other plugins contributing the same hooks):

```json
[
  "SessionStart",
  "UserPromptSubmit",
  "PreToolUse",
  "PostToolUse",
  "PostToolUseFailure",
  "PreCompact",
  "Stop",
  "SessionEnd",
  "SubagentStart",
  "SubagentStop",
  "Notification",
  "TaskCompleted"
]
```

If any event is missing, your plugin is not installed correctly. Re-run `zcode plugin install` and check `~/.zcode/cli/config.json` for a `hooks` block with `"enabled": true`.

## Step 4 — Probe a single hook manually

This is the **most important step**. Before you start a real Zcode session, prove that the capture path works by running one hook by hand.

```bash
./scripts/probe-hook.sh post-tool-use
```

The probe script feeds a realistic JSON payload into `hooks/run-hook post-tool-use`, which delegates to `hooks/scripts/post-tool-use.mjs`. The script posts an observation to the agentmemory server. If everything is wired correctly, you will see `exit=0` and a curl in the probe will return the observation you just wrote.

If the probe fails, do not start a real session — fix the wiring first. See [docs/05-troubleshooting.md](./docs/05-troubleshooting.md).

### Verify

```bash
curl -s "http://localhost:3111/agentmemory/observations?sessionId=manual-probe" | jq
```

You should see the observation you just wrote, with your tool name, input, and output.

## Step 5 — Start a real Zcode session

```bash
zcode
```

In the session, run a single tool call:

```
> read /etc/hostname
```

The agent will execute `Read /etc/hostname`. Within a few seconds, open <http://localhost:3113> in your browser — you should see the observation land in the live feed, tagged with your project name and session ID.

## Step 6 — Verify a session is registered

In the Zcode session, invoke the recall skill:

```
> /recall "what did I just do?"
```

You should get back the observation you just generated (the hostname read). If you do, capture is working end-to-end.

## Step 7 — Install the post-commit hook (optional but recommended)

The git hook links every commit to the active session, which powers `commit-context` and `commit-history`.

```bash
git config core.hooksPath /path/to/agentmemory-zcode-plugin/hooks/git
```

Or symlink the hook into your existing hooks directory:

```bash
ln -s /path/to/agentmemory-zcode-plugin/hooks/scripts/post-commit.mjs \
      .git/hooks/post-commit
```

After the next `git commit`, `commit-history` should list the commit alongside the session that produced it.

## Uninstall

```bash
zcode plugin uninstall agentmemory-zcode-plugin
```

To remove all captured data, stop the server and delete its data directory (location depends on your install method — see the agentmemory CLI docs).

## Next steps

- Read [docs/04-architecture.md](./docs/04-architecture.md) to understand how capture flows end-to-end.
- Read [docs/01-configuration.md](./docs/01-configuration.md) to tune environment variables.
- Read [docs/05-troubleshooting.md](./docs/05-troubleshooting.md) before opening an issue.
- Subscribe to [CHANGELOG.md](./CHANGELOG.md) for release notes.
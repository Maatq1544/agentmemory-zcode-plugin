# Troubleshooting

Use this document when something is not working. It is organised by symptom — find your symptom, follow the diagnostic, fix the root cause.

## Diagnostic flowchart

```
                  ┌────────────────────────────────┐
                  │  Observations are missing?     │
                  └───────────────┬────────────────┘
                                  │
                                  ▼
                  ┌────────────────────────────────┐
                  │  Is the server reachable?      │
                  │  curl localhost:3111/health    │
                  └───────────────┬────────────────┘
                                  │
                  ┌───────────────┴────────────────┐
                  │ NO                             │ YES
                  ▼                                ▼
        ┌──────────────────┐            ┌──────────────────────────┐
        │ Start the server │            │ Run ./scripts/probe-hook.sh│
        │ agentmemory serve│            │ post-tool-use             │
        └──────────────────┘            └──────────────┬───────────┘
                                                     │
                                  ┌──────────────────┴──────────────┐
                                  │ Does the probe succeed?         │
                                  └──────────────┬──────────────────┘
                                                 │
                          ┌──────────────────────┴──────────────────┐
                          │ NO                                      │ YES
                          ▼                                         ▼
              ┌────────────────────────┐               ┌──────────────────────────┐
              │ Check the probe output │               │ Capture works. Look for  │
              │ for the failing layer  │               │ hook registration bugs   │
              └────────────────────────┘               │ or project scope issues  │
                                                      └──────────────────────────┘
```

## Symptom: no observations recorded

Run the probe:

```bash
./scripts/probe-hook.sh post-tool-use
```

If the probe succeeds, capture is working. The issue is upstream of the hook — most likely:

1. **Hook not registered.** Check `~/.zcode/cli/config.json`:
   ```bash
   jq '.hooks.events | keys' ~/.zcode/cli/config.json
   ```
   If `PostToolUse` is missing, run `zcode plugin install agentmemory-zcode-plugin`.

2. **Hook registered but matcher does not match.** The `PreToolUse` hook only fires for `Edit|Write|Read|Glob|Grep`. If you are debugging a different tool (`Bash`, `Skill`), use `PostToolUse` instead.

3. **Project scope mismatch.** If you set `AGENTMEMORY_PROJECT_NAME`, the observation is tagged with that project. `memory_recall` defaults to the current project — so observations recorded under one project name will not be visible from another. Run:
   ```bash
   curl 'http://localhost:3111/agentmemory/observations?sessionId=any' | jq '.observations[].project' | sort -u
   ```
   to see all projects in the store.

## Symptom: probe fails with "cannot reach server"

The agentmemory server is not running or is bound to a different host.

```bash
# Check if the server process is running
pgrep -f agentmemory
# or
lsof -i :3111
```

If nothing is listening, start the server:

```bash
agentmemory serve
```

If the server is on a different port, set `AGENTMEMORY_URL`:

```bash
export AGENTMEMORY_URL=http://localhost:4111
```

## Symptom: probe fails with "hook exited non-zero"

The hook script crashed before it could POST.

Common causes:

1. **Script is not executable.** All scripts in `hooks/scripts/` must have the executable bit. Verify:
   ```bash
   ls -l hooks/scripts/*.mjs
   ```
   Fix:
   ```bash
   chmod +x hooks/scripts/*.mjs
   ```

2. **Node version too old.** Hooks require Node ≥ 18. Check:
   ```bash
   node --version
   ```

3. **Stdin is not valid JSON.** Run the hook by hand with a clean payload:
   ```bash
   echo '{"session_id":"x","cwd":"/tmp"}' | hooks/run-hook session-start
   ```
   If this works, your real payload is malformed.

## Symptom: observations are duplicated

This is the most common configuration gotcha. If you have both a plugin-level hook registration (in `~/.zcode/cli/plugins/.../agentmemory/0.1.0/hooks/hooks.json`) and a config-level one (in `~/.zcode/cli/config.json` under `hooks.events`), every event fires twice.

**Diagnostic:**

```bash
# Count how many PostToolUse hooks are registered
jq '[.hooks.events.PostToolUse[]] | length' ~/.zcode/cli/config.json
```

If the answer is greater than 1, you have duplicate registration.

**Fix:** remove the `hooks.events` block from `~/.zcode/cli/config.json`. Keep `"hooks": { "enabled": true, ... }` — this enables the plugin-level hooks. The plugin's own `hooks.json` already declares the right events and matchers.

## Symptom: observationCount is 0 for a session

A session with zero observations means either:

1. **The session ended before any tool ran.** If you typed `/help` and quit, no tools fired. This is normal.
2. **All hooks were filtered out.** Check the `AGENTMEMORY_SDK_CHILD` env var. If it is `1`, hooks skip.
3. **The session crashed before hooks could fire.** Look at the Zcode log for a stack trace.

To distinguish 1 from 2 and 3, start a new session, run a single `Read`, and check `observationCount` for the new session.

## Symptom: observation landed but `memory_recall` cannot find it

`memory_recall` indexes observations asynchronously. There is typically a delay of 100 ms – 5 s between an observation being written and becoming searchable.

If the delay is longer, check the server's indexer:

```bash
curl -s 'http://localhost:3111/agentmemory/health' | jq '.functionMetrics[] | select(.functionId | contains("search"))'
```

High `failureCount` or `avgLatencyMs > 5000` indicates the indexer is overloaded. Restart the server.

## Symptom: server reports circuit breaker open

The agentmemory server has a circuit breaker around its LLM-backed operations (`mem::compress`, `mem::summarize`). When the breaker opens, those operations are paused.

```bash
curl -s 'http://localhost:3111/agentmemory/health' | jq '.circuitBreaker'
```

If `state: "open"`, you can:

1. **Wait.** The breaker auto-resets after a cooldown.
2. **Restart the server.** This clears the breaker state.
3. **Disable LLM features.** Set `AGENTMEMORY_AUTO_COMPRESS=false` to avoid tripping the breaker.

Raw observation capture (the `/observe` endpoint) is **not** behind the breaker — it keeps working even when the breaker is open. So you can still capture observations; you just cannot run LLM-driven compression on them.

## Symptom: post-commit hook does not link commits

The git hook is registered separately from the lifecycle hooks — it requires `core.hooksPath` to point to a directory containing the hook script, or a symlink in `.git/hooks/`.

Verify:

```bash
git config --get core.hooksPath
ls -l .git/hooks/post-commit
```

If neither is set, install the hook:

```bash
ln -s /path/to/agentmemory-zcode-plugin/hooks/scripts/post-commit.mjs \
      .git/hooks/post-commit
chmod +x .git/hooks/post-commit
```

Then commit something and check `commit-history`:

```
> /commit-history <session-id>
```

## Getting more help

If this document does not solve your problem:

1. Search [existing issues](https://github.com/Maatq1544/agentmemory-zcode-plugin/issues).
2. Capture the output of `./scripts/probe-hook.sh` and attach it to your issue.
3. Include the output of `curl localhost:3111/agentmemory/health | jq`.
4. Open a [new issue](https://github.com/Maatq1544/agentmemory-zcode-plugin/issues/new) with the above.
---
name: Bug report
about: Report something that is broken
title: "[BUG] "
labels: ["bug"]
assignees: []
---

## What happened

A clear and concise description of what the bug is.

## Reproduction steps

1. Install with command: `...`
2. Run command: `...`
3. Observe: `...`

## Expected behaviour

What you expected to happen.

## Actual behaviour

What actually happened. Include error messages, stack traces, log excerpts.

## Environment

- Zcode version (`zcode --version`):
- Node version (`node --version`):
- OS (e.g. macOS 15.4, Ubuntu 24.04, Windows 11 + WSL):
- agentmemory server version (`agentmemory --version`):
- Plugin version (the `version` field in `.zcode-plugin/plugin.json`):

## Probe output

Run `./scripts/probe-hook.sh post-tool-use` and paste the output here:

```
<paste probe output>
```

## Health check

Run `curl -s http://localhost:3111/agentmemory/health | jq` and paste relevant sections:

```
<paste health output>
```

## Additional context

Anything else that might be relevant — other plugins installed, custom hooks, etc.
# Contributing

Thanks for your interest in improving `agentmemory-zcode-plugin`. This document explains how to set up a development environment, the conventions we follow, and the PR process.

## Code of conduct

Be respectful, be specific, assume good intent. We are all here to make the plugin better.

## Development setup

```bash
# Fork and clone
git clone https://github.com/<your-username>/agentmemory-zcode-plugin.git
cd agentmemory-zcode-plugin

# Install the agentmemory server (required for live testing)
npm install -g @agentmemory/cli
agentmemory serve &

# Make scripts executable
chmod +x hooks/scripts/*.mjs hooks/run-hook scripts/probe-hook.sh

# Run the probe to confirm your environment works
./scripts/probe-hook.sh post-tool-use
```

If the probe exits 0, you are ready to develop.

## Repository layout

```
.
├── README.md                  # user-facing documentation
├── INSTALL.md                 # step-by-step install guide
├── docs/                      # deep-dive documentation
├── hooks/                     # the plugin code itself
│   ├── hooks.json             # lifecycle event registrations
│   ├── run-hook               # bash dispatcher
│   └── scripts/               # one Node script per event
├── skills/                    # SKILL.md files loaded by Zcode
├── scripts/                   # developer tooling (probe-hook.sh)
└── .zcode-plugin/plugin.json  # Zcode marketplace manifest
```

**Do not commit to `hooks/scripts/` without running the probe first.**

## Conventions

### Hook scripts

- Written in Node.js (`.mjs`) — no transpilation, runs directly under Node 18+.
- Read JSON from stdin, parse, normalise, POST, exit.
- Always set `AbortSignal.timeout(3000)` on fetch calls.
- Always use the `setTimeout(() => process.exit(0), 500).unref()` pattern at the end so the hook does not outlive its usefulness.
- Never write to stdout except `SessionStart` (which writes injected context).
- Never throw uncaught — capture is a side-effect and must not crash the agent.
- Project name resolution: use `resolveProject(cwd)` helper as defined in the existing scripts. Do not duplicate the logic.

### Skills

- One directory per skill.
- `SKILL.md` is required. `REFERENCE.md` and `EXAMPLES.md` are optional but encouraged.
- Use the format documented in `skills/write-agentmemory-skill/SKILL.md`.
- Skills should be self-contained — do not assume the agent has loaded other skills.

### Documentation

- Write in English, second person, present tense.
- One sentence per line where possible (easier to review diffs).
- Code samples must be copy-pasteable. Test them.
- Cross-reference with relative links (`./docs/02-events-reference.md`).
- Keep the README scannable — move detail into `docs/`.

## Adding a new hook

1. Create `hooks/scripts/<event>.mjs`. Copy an existing script as a starting point.
2. Add a case to the `case` block in `hooks/run-hook` mapping the event name to the script.
3. Add the event registration to `hooks/hooks.json` with the right matcher (if any).
4. Update `docs/02-events-reference.md` with the payload schema.
5. Update `README.md` hook table.
6. Run `./scripts/probe-hook.sh <event>` to verify.
7. Run `./scripts/probe-hook.sh` (all events) to verify nothing else regressed.

## Adding a new skill

1. Create `skills/<skill-name>/SKILL.md`.
2. Follow the authoring guide at `skills/write-agentmemory-skill/SKILL.md`.
3. Optionally add `REFERENCE.md` and `EXAMPLES.md`.
4. Update `docs/03-skills.md` table.
5. Update `README.md` skills table.

## Testing

This plugin does not have a unit test suite by design — the hooks are simple enough that integration testing via `probe-hook.sh` is sufficient.

Before opening a PR:

```bash
# 1. Confirm server is running
curl -fsS http://localhost:3111/agentmemory/health > /dev/null

# 2. Run probe against every event
for event in session-start prompt-submit pre-tool-use post-tool-use \
             post-tool-failure pre-compact subagent-start subagent-stop \
             notification task-completed stop session-end; do
  ./scripts/probe-hook.sh "$event"
done

# 3. Confirm zero secrets in your changes
git diff main | grep -E '(gho_|ghp_|sk-[a-zA-Z0-9]{20,}|AGENTMEMORY_SECRET=[^[:space:]]{5,})' && echo "FAIL: secret in diff" || echo "OK: no secrets"
```

If any probe fails or any secret is found, fix before opening the PR.

## Commit messages

We follow [Conventional Commits](https://www.conventionalcommits.org/):

```
feat(hooks): add permission-request handler
fix(probe): handle missing cwd gracefully
docs(readme): clarify quick start
chore(deps): bump @agentmemory/mcp to 0.5.0
```

## Pull request process

1. Fork the repo and create a feature branch (`feat/<name>` or `fix/<name>`).
2. Make your changes following the conventions above.
3. Run the testing checklist.
4. Open a PR with a clear description of what changed and why.
5. Address review feedback. PRs are squash-merged.

## Release process

Releases are tagged with `vX.Y.Z` following [Semantic Versioning](https://semver.org/). The CHANGELOG is updated as part of each release.

Maintainer: [@Maatq1544](https://github.com/Maatq1544).

## Questions?

Open a [discussion](https://github.com/Maatq1544/agentmemory-zcode-plugin/discussions) — not an issue.
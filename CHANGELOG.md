# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- Initial public release.

### Changed
- N/A.

### Deprecated
- N/A.

### Removed
- N/A.

### Fixed
- N/A.

### Security
- N/A.

## [0.1.0] — 2026-07-05

### Added
- 12 lifecycle hooks (`SessionStart`, `UserPromptSubmit`, `PreToolUse`, `PostToolUse`, `PostToolUseFailure`, `PreCompact`, `SubagentStart`, `SubagentStop`, `Notification`, `TaskCompleted`, `Stop`, `SessionEnd`).
- Git `post-commit` hook for commit↔session linking.
- 16 skills: 8 invocable (`recall`, `recap`, `handoff`, `remember`, `forget`, `session-history`, `commit-context`, `commit-history`) + 7 reference (`agentmemory`, `agentmemory-architecture`, `agentmemory-config`, `agentmemory-hooks`, `agentmemory-mcp-tools`, `agentmemory-rest-api`, `agentmemory-agents`) + 1 meta (`write-agentmemory-skill`).
- MCP server block for `@agentmemory/mcp`.
- Probe utility (`scripts/probe-hook.sh`) for manual hook verification.
- Full documentation suite: README, INSTALL, docs/01–05, CONTRIBUTING, SECURITY, CHANGELOG, LICENSE.

[Unreleased]: https://github.com/Maatq1544/agentmemory-zcode-plugin/compare/v0.1.0...HEAD
[0.1.0]: https://github.com/Maatq1544/agentmemory-zcode-plugin/releases/tag/v0.1.0
#!/usr/bin/env bash
#
# probe-hook.sh — manually fire a single hook with a synthetic payload and
# confirm the observation lands in the agentmemory server.
#
# Usage:
#   ./scripts/probe-hook.sh                          # probe the default event (PostToolUse)
#   ./scripts/probe-hook.sh session-start            # probe a specific event
#   ./scripts/probe-hook.sh post-tool-use /tmp/payload.json   # probe with a custom payload file
#
# Exit codes:
#   0  probe succeeded — observation was written and read back
#   1  hook script exited non-zero
#   2  observation was not visible after a short wait
#   3  agentmemory server is unreachable
#

set -euo pipefail

PLUGIN_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
EVENT="${1:-post-tool-use}"
PAYLOAD_FILE="${2:-}"

# Events whose server response is not echoed through /agentmemory/observations.
# For these, the hook firing cleanly (exit 0) is sufficient evidence that
# capture works; we do not wait for an echoed observation.
NON_ECHOED_EVENTS="session-start session-end pre-tool-use pre-compact post-commit stop notification"

if [[ ! -x "$PLUGIN_ROOT/hooks/run-hook" ]]; then
  echo "error: $PLUGIN_ROOT/hooks/run-hook is missing or not executable" >&2
  echo "       run: chmod +x $PLUGIN_ROOT/hooks/run-hook" >&2
  exit 1
fi

REST_URL="${AGENTMEMORY_URL:-http://localhost:3111}"
SESSION_ID="probe-$(date +%s)-$$"

echo "[probe] event       = $EVENT"
echo "[probe] plugin root = $PLUGIN_ROOT"
echo "[probe] rest url    = $REST_URL"
echo "[probe] session id  = $SESSION_ID"
echo

# --- 1. check the server is reachable -------------------------------------
if ! curl -fsS -m 2 "$REST_URL/agentmemory/health" > /dev/null; then
  echo "[probe] FAIL: cannot reach $REST_URL — is 'agentmemory serve' running?" >&2
  exit 3
fi
echo "[probe] server reachable"

# --- 2. build a synthetic payload ------------------------------------------
build_payload() {
  cat <<EOF
{
  "session_id": "$SESSION_ID",
  "sessionId":  "$SESSION_ID",
  "cwd":        "$PLUGIN_ROOT",
  "tool_name":  "Read",
  "tool_input": { "file_path": "/tmp/probe-target" },
  "tool_response": "probe output from $EVENT at $(date -Iseconds 2>/dev/null || date)"
}
EOF
}

if [[ -n "$PAYLOAD_FILE" ]]; then
  PAYLOAD=$(cat "$PAYLOAD_FILE")
else
  PAYLOAD=$(build_payload)
fi

echo "[probe] feeding payload to run-hook..."
echo "$PAYLOAD" | "$PLUGIN_ROOT/hooks/run-hook" "$EVENT"
HOOK_EXIT=$?

if [[ $HOOK_EXIT -ne 0 ]]; then
  echo "[probe] FAIL: hook exited with code $HOOK_EXIT" >&2
  exit 1
fi

echo "[probe] hook exited 0 — observation POST fired"

# --- 3. read it back (best effort) -----------------------------------------
#
# For events whose observation is echoed through /agentmemory/observations
# (post-tool-use, post-tool-failure, user-prompt-submit, stop, notification,
# task-completed, subagent-*), wait up to 16 s for the observation to land
# and PASS with the visible payload.
#
# For events that register sessions or fire side-effect calls but are not
# echoed (session-start, session-end, pre-tool-use, pre-compact, post-commit),
# a clean hook exit (0) is sufficient evidence that capture works.
#
if [[ " $NON_ECHOED_EVENTS " == *" $EVENT "* ]]; then
  echo "[probe] PASS — $EVENT is a non-echoed event, hook exit 0 is sufficient"
  exit 0
fi

echo "[probe] waiting for observation to land..."
WINDOWS=(0.4 0.8 1.2 2.0 4.0 8.0)
TOTAL_WAIT=0.0
for wait in "${WINDOWS[@]}"; do
  sleep "$wait"
  TOTAL_WAIT=$(awk -v a="$TOTAL_WAIT" -v b="$wait" 'BEGIN{printf "%.1f", a+b}')
  OBS=$(curl -fsS -m 2 "$REST_URL/agentmemory/observations?sessionId=$SESSION_ID" || true)
  if echo "$OBS" | grep -q "$SESSION_ID"; then
    echo
    echo "[probe] PASS — observation visible after ~${TOTAL_WAIT}s:"
    echo "$OBS" | head -c 800
    echo
    exit 0
  fi
done

echo "[probe] FAIL: observation did not appear within ${TOTAL_WAIT}s" >&2
echo "         check $REST_URL/agentmemory/health and the agentmemory server logs" >&2
exit 2
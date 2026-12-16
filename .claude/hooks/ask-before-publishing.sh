#!/usr/bin/env bash
# PreToolUse hook for Bash: asks the owner before any command that publishes to GitHub (push, PR, issue or
# review activity, gh api writes). Matches anywhere in the command, so `cd <checkout> && git push` is caught too.

set -euo pipefail

command=$(jq -r '.tool_input.command // empty')

publishing='(^|[^[:alnum:]_-])(git([[:space:]]+-[Cc][[:space:]]+[^[:space:]]+)*[[:space:]]+push|gh[[:space:]]+(pr|issue)[[:space:]]+(create|comment|review|edit|close|reopen|merge|ready|lock)|gh[[:space:]]+api[[:space:]].*(-X|--method|-f|-F|--field|--raw-field|--input))([^[:alnum:]_-]|$)'

if grep -qE "${publishing}" <<< "${command}"; then
    jq -n '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "ask",
        permissionDecisionReason: "Publishes to GitHub; AGENTS.md requires the owner to ask for it first."}}'
fi

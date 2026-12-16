#!/usr/bin/env bash
# PreToolUse hook for Bash: asks the owner before any command that publishes to GitHub (push, PR, issue, release,
# repo or workflow activity, gh api writes). Matches anywhere in the command, so `cd <checkout> && git push` is
# caught too.

set -euo pipefail

command=$(jq -r '.tool_input.command // empty')

# git global options before the subcommand: -C/-c with a (possibly quoted) value, or any --option.
git_options='([[:space:]]+(-[Cc][[:space:]]+("[^"]*"|'"'"'[^'"'"']*'"'"'|[^[:space:]]+)|--[^[:space:]]+))*'
gh_writes='(pr|issue)[[:space:]]+(create|comment|review|edit|close|reopen|merge|ready|lock)|release[[:space:]]+(create|edit|upload|delete)|repo[[:space:]]+(create|fork|edit|rename|archive|delete)|workflow[[:space:]]+(run|enable|disable)|run[[:space:]]+(rerun|cancel)'
publishing="(^|[^[:alnum:]_-])(git${git_options}[[:space:]]+push|gh[[:space:]]+(${gh_writes})|gh[[:space:]]+api[[:space:]].*(-X|--method|-f|-F|--field|--raw-field|--input))([^[:alnum:]_-]|$)"

if [[ ${command} =~ ${publishing} ]]; then
    jq -n '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "ask",
        permissionDecisionReason: "Publishes to GitHub; AGENTS.md requires the owner to ask for it first."}}'
fi

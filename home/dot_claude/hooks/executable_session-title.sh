#!/bin/bash
# UserPromptSubmit hook: show Claude Code's automatic title on the prompt border.
#
# The border shows only a custom title, so copy the automatic one into it. The
# automatic title is written after the first prompt, so this takes effect on the
# second. A name that is already set (`/rename`, `--name`) is kept.
#
# Plain `/clear` carries the custom title into the new session. The mod in
# `~/.claude/mods/session-title` stops that, so each session gets its own.

# Always exit 0: exit code 2 from this event blocks the user's prompt.
trap 'exit 0' EXIT

input=$(cat)
[ -z "$(jq -r '.session_title // empty' <<<"$input")" ] || exit 0

transcript=$(jq -r '.transcript_path // empty' <<<"$input")
[ -f "$transcript" ] || exit 0

grep '^{"type":"ai-title"' "$transcript" | tail -n 1 | jq -c '
  select((.aiTitle // "") != "")
  | {hookSpecificOutput: {hookEventName: "UserPromptSubmit", sessionTitle: .aiTitle}}
'

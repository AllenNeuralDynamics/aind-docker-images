#!/usr/bin/env bash

# Locate the Claude binary from the VS Code extension directories
# then execute it with the provided arguments
# see https://github.com/anthropics/claude-code/issues/113648

set -euo pipefail

EXT_BASE_DIRS=(
  "/.vscode/extensions"
  "$HOME/.vscode/extensions"
  "$HOME/.vscode-server/extensions"
  "$HOME/.vscode-server-insiders/extensions"
)

find_from_json() {
  local base="$1"
  local json="$base/extensions.json"

  [ -f "$json" ] || return 1

  if command -v jq >/dev/null 2>&1; then
    jq -r '
      .[]
      | select(.identifier.id=="anthropic.claude-code")
      | .relativeLocation
    ' "$json" | tail -n 1
  else
    grep -A 20 '"id": "anthropic.claude-code"' "$json" \
      | grep '"relativeLocation"' \
      | tail -n 1 \
      | awk -F'"' '{print $4}'
  fi
}

find_from_fs() {
  local base="$1"

  ls -d "$base"/anthropic.claude-code-* 2>/dev/null \
    | sort -V \
    | tail -n 1 \
    | xargs -n1 basename
}

resolve_claude_bin() {
  for base in "${EXT_BASE_DIRS[@]}"; do
    [ -d "$base" ] || continue

    # 1. Try JSON (preferred)
    rel=$(find_from_json "$base" || true)

    if [ -n "${rel:-}" ]; then
      candidate="$base/$rel/resources/native-binary/claude"
      if [ -x "$candidate" ]; then
        echo "$candidate"
        return 0
      fi
    fi

    # 2. Fallback: filesystem scan
    rel=$(find_from_fs "$base" || true)

    if [ -n "${rel:-}" ]; then
      candidate="$base/$rel/resources/native-binary/claude"
      if [ -x "$candidate" ]; then
        echo "$candidate"
        return 0
      fi
    fi
  done

  return 1
}

CLAUDE_BIN=$(resolve_claude_bin || true)

if [ -z "${CLAUDE_BIN:-}" ]; then
  echo "Error: Could not locate Claude binary in any VS Code extension directory" >&2
  exit 1
fi


exec "$CLAUDE_BIN" "$@"
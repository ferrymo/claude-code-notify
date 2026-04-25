#!/usr/bin/env bash
# run-hook.sh — Cross-platform hook launcher for claude-code-notify
# Dispatches to notify.ps1 (Windows) or notify.sh (macOS/Linux)
# Usage: run-hook.sh <info|warning|error>

set -euo pipefail
TYPE="${1:-info}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

case "$(uname -s)" in
  MINGW*|MSYS*|CYGWIN*|Windows_NT)
    # Windows — use PowerShell
    exec pwsh -ExecutionPolicy Bypass -File "$SCRIPT_DIR/notify.ps1" -Type "$TYPE"
    ;;
  *)
    # macOS / Linux
    exec bash "$SCRIPT_DIR/notify.sh" "$TYPE"
    ;;
esac

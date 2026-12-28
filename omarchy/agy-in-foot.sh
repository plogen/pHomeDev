#!/usr/bin/env bash
# Launch Omarchy's Antigravity CLI (agy) inside foot to avoid WezTerm's
# cross-platform TUI redraw/clipping bug with agy.
set -euo pipefail

if command -v foot >/dev/null 2>&1; then
  exec setsid uwsm-app -p OOMPolicy=continue -- \
    foot --app-id=org.omarchy.agy -T "◆ Antigravity" \
    omarchy-agent --inline --agent agy "$@"
fi

exec omarchy-agent --agent agy --app-id=org.omarchy.agy "$@"

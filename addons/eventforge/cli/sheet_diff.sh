#!/bin/sh
# git textconv wrapper (so a diff of a sheet shows its events).
# Requires the Godot binary on PATH or in $GODOT.
DIR="$(cd "$(dirname "$0")/../../.." && pwd)"
exec "${GODOT:-godot}" --headless --no-header --path "$DIR" --script res://addons/eventforge/cli/sheet_to_text.gd -- "$1" 2>/dev/null

#!/bin/sh
# This script lives inside the plugin, so that a project made from the plugin zip has it.
exec sh "$(dirname "$0")/../addons/eventforge/cli/sheet_merge.sh" "$@"

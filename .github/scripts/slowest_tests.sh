#!/usr/bin/env bash
# Writes the ten slowest tests of this job into the run's summary, read from the runner's trails
# ("DONE <file> <milliseconds>" lines). Usage: slowest_tests.sh <label>
set -u
{
  echo "### Slowest tests: $1"
  echo '```'
  cat .godot/test_progress/*.log 2>/dev/null | grep '^DONE ' | sort -k3 -n -r | head -n 10 \
    | awk '{ printf "%7.1f s  %s\n", $3 / 1000, $2 }'
  echo '```'
} >> "$GITHUB_STEP_SUMMARY"

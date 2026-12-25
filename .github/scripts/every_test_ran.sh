#!/usr/bin/env bash
# Reads the trails of a whole CI run and exits 0 only when every file in tests/ finished in some suite
# job and every code rows slice finished in its own. Usage: every_test_ran.sh <folder of trails>
#
# The runner writes "DONE <file> <milliseconds>" for every file it takes up, helpers included, into
# <shard>.log, or into rows-<slice>-<slices>.log for a code rows process.
set -u
TRAILS="$1"
MISSING=0
ON_DISK=$(find tests -maxdepth 1 -name '*.gd' ! -name run_tests.gd -printf '%f\n' | sort)
RAN=$(find "$TRAILS" -name '*.log' ! -name 'rows-*' -exec cat {} + | awk '$1 == "DONE" { print $2 }' | sort -u)
NEVER=$(comm -23 <(printf '%s\n' "$ON_DISK") <(printf '%s\n' "$RAN"))
if [ -z "$ON_DISK" ]; then echo "::error::no test files found in tests/"; MISSING=1; fi
if [ -n "$NEVER" ]; then
  echo "::error::$(printf '%s\n' "$NEVER" | grep -c .) test file(s) finished in no job of this run: $(printf '%s\n' "$NEVER" | head -n 12 | tr '\n' ' ')"
  MISSING=1
fi
SLICES=$(find "$TRAILS" -name 'rows-*.log' -exec grep -l '^DONE code_rows_test.gd ' {} + | sed -E 's/.*rows-([0-9]+)-([0-9]+)\.log$/\2 \1/' | sort -u)
TOTAL=$(printf '%s\n' "$SLICES" | awk 'NF { print $1 }' | sort -u)
if ! [[ "$TOTAL" =~ ^[0-9]+$ ]]; then
  echo "::error::the code rows trails do not agree on a number of slices: '$(echo $TOTAL)'"
  exit 1
fi
for (( slice = 0; slice < TOTAL; slice++ )); do
  printf '%s\n' "$SLICES" | grep -qx "$TOTAL $slice" || { echo "::error::code rows slice $slice/$TOTAL finished in no job of this run"; MISSING=1; }
done
echo "every test ran: $(printf '%s\n' "$ON_DISK" | grep -c .) files on disk, $(printf '%s\n' "$NEVER" | grep -c .) unread; $TOTAL code rows slices"
exit $MISSING

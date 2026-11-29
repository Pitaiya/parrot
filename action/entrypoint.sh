#!/bin/sh
# Entrypoint of the GitHub Action: runs the selected scanners and exposes the
# report path. Arguments: directory, report path, scanners (space or comma
# separated; empty means the ones the configuration chooses, or all installed).
set -eu

directory="${1:-.}"
report="${2:-parrot-report.json}"
scanners="${3:-}"

set -- scan "$directory" --output "$report"
if [ -n "$scanners" ]; then
  set -f # the list is split into words below and must never be globbed
  # shellcheck disable=SC2046
  set -- "$@" --only $(printf '%s' "$scanners" | tr ',' ' ')
  set +f
fi

bundle exec parrot "$@"

if [ -n "${GITHUB_OUTPUT:-}" ]; then
  echo "report-path=$report" >> "$GITHUB_OUTPUT"
fi

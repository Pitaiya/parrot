#!/bin/sh
# Entrypoint of the GitHub Action: runs one scanner and exposes the report path.
set -eu

scanner="${1:-debt}"
directory="${2:-.}"
report="${3:-parrot-report.json}"

bundle exec parrot scan "$scanner" "$directory" --output "$report"

if [ -n "${GITHUB_OUTPUT:-}" ]; then
  echo "report-path=$report" >> "$GITHUB_OUTPUT"
fi

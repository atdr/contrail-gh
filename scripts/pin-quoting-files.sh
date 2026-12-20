#!/usr/bin/env bash
# Prints, NUL separated, every tracked file that may quote the contrails pin:
# the Markdown and the issue templates, whose version placeholder drifts the
# same way. Shared by check-template.yml, which fails on a stale quote, and
# pin-bump.yml, which rewrites one, so the two cannot disagree about which
# files count. Run it from the repository root. Read with `read -d ''`, since a
# path with a space would otherwise word-split into names that don't exist.
set -euo pipefail

git ls-files -z '*.md' '.github/ISSUE_TEMPLATE/*.yml'

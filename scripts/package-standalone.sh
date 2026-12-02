#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SKILLS_DIR="$ROOT_DIR/skills"
DIST_DIR="$ROOT_DIR/dist"

mkdir -p "$DIST_DIR"

for skill in notion-put notion-get; do
  if [[ ! -f "$SKILLS_DIR/$skill/SKILL.md" ]]; then
    echo "Error: missing canonical skill file at $SKILLS_DIR/$skill/SKILL.md" >&2
    exit 1
  fi

  out_zip="$DIST_DIR/$skill.zip"
  rm -f "$out_zip"
  (
    cd "$SKILLS_DIR"
    zip -rq -X "$out_zip" "$skill" -x "*/.DS_Store"
  )
  echo "Built $out_zip"
done

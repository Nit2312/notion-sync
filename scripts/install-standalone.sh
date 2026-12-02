#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SKILLS_DIR="$ROOT_DIR/skills"
TARGET_DIR="${CLAUDE_SKILLS_DIR:-$HOME/.claude/skills}"

mkdir -p "$TARGET_DIR"

for skill in notion-put notion-get; do
  if [[ ! -f "$SKILLS_DIR/$skill/SKILL.md" ]]; then
    echo "Error: missing canonical skill file at $SKILLS_DIR/$skill/SKILL.md" >&2
    exit 1
  fi

  rm -rf "$TARGET_DIR/$skill"
  cp -R "$SKILLS_DIR/$skill" "$TARGET_DIR/$skill"
  echo "Installed $skill -> $TARGET_DIR/$skill"
done

echo "Done. Skills are now available in Claude Code as /notion-put and /notion-get."

#!/usr/bin/env bash
# Symlink skills/, agents/, instructions/ into Claude Code and/or GitHub Copilot user dirs.
# Usage: ./install.sh [--claude] [--copilot] [--dry-run]   (default: both)
set -euo pipefail

REPO="$(cd "$(dirname "$0")" && pwd)"
claude=0; copilot=0; dry=0
for a in "$@"; do
  case "$a" in
    --claude) claude=1 ;; --copilot) copilot=1 ;; --dry-run) dry=1 ;;
    *) echo "unknown flag: $a" >&2; exit 1 ;;
  esac
done
[ $claude -eq 0 ] && [ $copilot -eq 0 ] && claude=1 && copilot=1

CLAUDE_DIR="$HOME/.claude"
COPILOT_DIR="$HOME/.copilot"                                   # Copilot CLI + VS Code skills/agents
VSCODE_PROMPTS="$HOME/Library/Application Support/Code/User/prompts"  # VS Code user instructions/agents (macOS)

case "$(uname -s)" in
  MINGW*|MSYS*|CYGWIN*)                                        # Windows (Git Bash)
    VSCODE_PROMPTS="$(cygpath -u "$APPDATA")/Code/User/prompts"
    # Real symlinks or an error; Git Bash's ln -s otherwise silently copies.
    export MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:nativestrict
    if [ $dry -eq 0 ]; then
      probe="$(mktemp -d)"
      if ! ln -s "$REPO/README.md" "$probe/link" 2>/dev/null; then
        rm -rf "$probe"
        echo "Cannot create symlinks. Turn on Windows Developer Mode (start ms-settings:developers), then re-run." >&2
        exit 1
      fi
      rm -rf "$probe"
    fi ;;
esac

link() { # src dest
  if [ $dry -eq 1 ]; then echo "link $2 -> $1"; return; fi
  mkdir -p "$(dirname "$2")"
  ln -sfn "$1" "$2"; echo "linked $2"
}

for s in "$REPO"/skills/*/; do
  [ -f "$s/SKILL.md" ] || continue; n="$(basename "$s")"
  [ $claude -eq 1 ]  && link "${s%/}" "$CLAUDE_DIR/skills/$n"
  [ $copilot -eq 1 ] && link "${s%/}" "$COPILOT_DIR/skills/$n"
done

for f in "$REPO"/agents/*.agent.md; do
  [ -e "$f" ] || continue; n="$(basename "$f" .agent.md)"
  [ $claude -eq 1 ]  && link "$f" "$CLAUDE_DIR/agents/$n.md"
  [ $copilot -eq 1 ] && { link "$f" "$COPILOT_DIR/agents/$n.agent.md"; link "$f" "$VSCODE_PROMPTS/$n.agent.md"; }
done

for f in "$REPO"/instructions/*.instructions.md; do
  [ -e "$f" ] || continue; n="$(basename "$f" .instructions.md)"
  [ $claude -eq 1 ]  && link "$f" "$CLAUDE_DIR/rules/$n.md"
  [ $copilot -eq 1 ] && link "$f" "$VSCODE_PROMPTS/$n.instructions.md"
done

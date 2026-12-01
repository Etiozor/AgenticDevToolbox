#!/usr/bin/env bash
# Zippe chaque skill pour un téléversement sur claude.ai (app web/desktop), qui ne lit pas
# ~/.claude/skills. Source unique : le dépôt. Sortie : dist/claude-ai-skills/<nom>.zip
# Usage : scripts/package-skills.sh [--profile NOM] [--overlay DOSSIER]
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
LAYERS=("$REPO/vault")
while [ $# -gt 0 ]; do
  case "$1" in
    --profile) [ -d "$REPO/profiles/$2" ] && LAYERS+=("$REPO/profiles/$2"); shift 2 ;;
    --overlay) LAYERS+=("$2"); shift 2 ;;
    *) echo "Option inconnue : $1" >&2; exit 1 ;;
  esac
done
rm -rf "$REPO/dist/claude-ai-skills"
python3 "$REPO/scripts/lib/agentic.py" package --out "$REPO/dist/claude-ai-skills" "${LAYERS[@]}"

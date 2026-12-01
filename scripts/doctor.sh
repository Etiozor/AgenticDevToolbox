#!/usr/bin/env bash
# Diagnostic d'un poste installé (Linux / macOS / WSL). Ne modifie rien.
# Usage : scripts/doctor.sh [--no-fetch]
set -uo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
AGENTIC_HOME="${AGENTIC_HOME:-$HOME/.agentic}"
COPILOT_HOME="${COPILOT_HOME:-$HOME/.copilot}"
FETCH=1; [ "${1:-}" = "--no-fetch" ] && FETCH=0
OK=0 WARN=0 ERR=0
ok()   { echo "✅ $*"; OK=$((OK+1)); }
warn() { echo "⚠️  $*"; WARN=$((WARN+1)); }
err()  { echo "❌ $*"; ERR=$((ERR+1)); }
json_ok() { # json_ok <fichier> [jsonc]
  python3 - "$1" "${2:-}" <<'EOF' 2>/dev/null
import json, os, sys
sys.path.insert(0, os.environ["AGENTIC_LIB"])
from agentic import strip_jsonc
t = open(sys.argv[1], encoding="utf-8").read()
json.loads(strip_jsonc(t) if sys.argv[2] else t)
EOF
}
export AGENTIC_LIB="$REPO/scripts/lib"

echo "== Contexte"
if [ -f "$AGENTIC_HOME/local.md" ]; then
  ok "local.md présent ($(grep -m1 'Profil actif' "$AGENTIC_HOME/local.md" | sed 's/^- //'))"
else
  err "$AGENTIC_HOME/local.md absent : poste non initialisé (skill init-nouveau-pc)"
fi
if [ -f "$AGENTIC_HOME/env.sh" ]; then
  # shellcheck disable=SC1091
  want="$(. "$AGENTIC_HOME/env.sh"; echo "$AGENTIC_PROFILE|$OBSIDIAN_VAULT|$COPILOT_CUSTOM_INSTRUCTIONS_DIRS")"
  have="${AGENTIC_PROFILE:-}|${OBSIDIAN_VAULT:-}|${COPILOT_CUSTOM_INSTRUCTIONS_DIRS:-}"
  [ "$want" = "$have" ] && ok "variables chargées dans ce terminal" \
    || warn "variables pas à jour dans ce terminal : ouvre un nouveau terminal (ou . ~/.agentic/env.sh)"
  [ "${OPENCODE_DISABLE_CLAUDE_CODE_PROMPT:-}" = 1 ] || warn "OPENCODE_DISABLE_CLAUDE_CODE_PROMPT absent : OpenCode chargera aussi ~/.claude/CLAUDE.md"
fi

echo "== Instructions et skills"
[ -f "$AGENTIC_HOME/instructions/AGENTS.md" ] && ok "instructions communes liées" || err "$AGENTIC_HOME/instructions/AGENTS.md introuvable"
for k in profile overlay; do
  [ -L "$AGENTIC_HOME/$k" ] || continue
  [ -e "$AGENTIC_HOME/$k" ] && ok "couche $k → $(readlink "$AGENTIC_HOME/$k")" || err "couche $k : lien cassé"
done
n=0 broken=""
for l in "$HOME"/.claude/skills/*; do
  [ -L "$l" ] || continue
  if [ -f "$l/SKILL.md" ]; then n=$((n+1)); else broken="$broken $(basename "$l")"; fi
done
[ -z "$broken" ] && ok "$n skill(s) liés et lisibles" || err "skills cassés :$broken (relance install.sh)"
grep -q "agentic:begin" "$HOME/.claude/CLAUDE.md" 2>/dev/null && ok "bloc géré présent dans ~/.claude/CLAUDE.md" \
  || warn "bloc agentic absent de ~/.claude/CLAUDE.md"
grep -q "agentic:begin" "$COPILOT_HOME/copilot-instructions.md" 2>/dev/null && ok "contexte du poste présent pour Copilot" \
  || warn "contexte du poste absent de $COPILOT_HOME/copilot-instructions.md"

echo "== Configurations rendues"
OC="$HOME/.config/opencode/opencode.jsonc"
if [ ! -f "$OC" ]; then warn "pas de $OC"
elif ! command -v python3 >/dev/null; then warn "python3 absent : validation JSON sautée"
elif json_ok "$OC" jsonc; then ok "opencode.jsonc valide"
else err "opencode.jsonc invalide"; fi
[ -f "$HOME/.config/opencode/opencode.json" ] && warn "opencode.json existe aussi : OpenCode le fusionne avec le .jsonc géré, vérifie qu'il ne le contredit pas"
CP="$COPILOT_HOME/mcp-config.json"
if [ -f "$CP" ] && command -v python3 >/dev/null; then
  json_ok "$CP" && ok "Copilot mcp-config.json valide" || err "$CP invalide"
fi
if command -v python3 >/dev/null && [ -f "$AGENTIC_HOME/state.json" ]; then
  managed="$(python3 -c 'import json,sys; print(" ".join(json.load(open(sys.argv[1])).get("mcp",{}).get("claude",[])))' "$AGENTIC_HOME/state.json")"
  if [ -n "$managed" ] && command -v claude >/dev/null; then
    list="$(timeout 60 claude mcp list 2>/dev/null || true)"
    missing=""; for s in $managed; do grep -q "^$s" <<<"$list" || missing="$missing $s"; done
    [ -z "$missing" ] && ok "Claude Code : MCP gérés présents ($managed)" || err "Claude Code : MCP manquants :$missing"
  fi
fi

echo "== Second cerveau"
V="${OBSIDIAN_VAULT:-}"
if [ -z "$V" ]; then warn "pas de vault configuré sur ce poste"
elif [ ! -d "$V/.obsidian" ]; then err "vault $V introuvable ou sans .obsidian/"
else ok "vault $V"; [ -f "$V/index.md" ] || warn "le vault n'a pas d'index.md (méthode LLM Wiki)"; fi
if [ -n "${MEMPALACE_PALACE_PATH:-}" ]; then
  [ -d "$MEMPALACE_PALACE_PATH" ] && ok "palace $MEMPALACE_PALACE_PATH" || err "palace $MEMPALACE_PALACE_PATH introuvable"
  command -v mempalace >/dev/null || command -v mempalace-mcp >/dev/null || warn "commande mempalace introuvable dans le PATH"
fi

echo "== Harnais"
for c in opencode claude copilot code; do
  command -v "$c" >/dev/null && ok "$c : $("$c" --version 2>/dev/null | head -1)" || echo "·  $c non installé"
done

echo "== Toolbox"
if git -C "$REPO" rev-parse >/dev/null 2>&1; then
  [ "$FETCH" = 1 ] && timeout 15 git -C "$REPO" fetch -q 2>/dev/null
  st="$(git -C "$REPO" status -sb | head -1)"
  case "$st" in *behind*) warn "toolbox en retard : git pull puis relance install.sh ($st)";; *) ok "toolbox à jour ($st)";; esac
  [ -z "$(git -C "$REPO" status --porcelain)" ] || warn "modifications locales non commitées dans la toolbox"
else
  warn "toolbox hors Git (installée depuis un zip) : mise à jour = nouveau zip + install.sh"
fi

echo; echo "Bilan : $OK ok, $WARN avertissement(s), $ERR erreur(s)."
[ "$ERR" = 0 ]

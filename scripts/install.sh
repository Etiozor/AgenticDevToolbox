#!/usr/bin/env bash
# Installe la config agentique commune sur ce poste (Linux / macOS / WSL). Idempotent.
# Normalement appelé par le skill init-nouveau-pc, qui pose les questions avant.
#
# Usage : scripts/install.sh [--vault CHEMIN] [--palace CHEMIN] [--profile NOM]
#                            [--mempalace-cmd "cmd args"] [--dry-run]
#   --vault          vault Obsidian (dossier contenant .obsidian/)
#   --palace         palace MemPalace (omis = MemPalace désactivé)
#   --profile        perso (défaut) ou nom du client
#   --mempalace-cmd  commande du serveur MCP (défaut : auto-détection)
#   --dry-run        affiche ce qui serait fait, n'écrit rien
set -euo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
AGENTIC_HOME="${AGENTIC_HOME:-$HOME/.agentic}"
VAULT="" PALACE="" PROFILE="perso" MP_CMD="" DRY=0

while [ $# -gt 0 ]; do
  case "$1" in
    --vault) VAULT="$2"; shift 2 ;;
    --palace) PALACE="$2"; shift 2 ;;
    --profile) PROFILE="$2"; shift 2 ;;
    --mempalace-cmd) MP_CMD="$2"; shift 2 ;;
    --dry-run) DRY=1; shift ;;
    -h|--help) sed -n '2,12p' "$0"; exit 0 ;;
    *) echo "Option inconnue : $1" >&2; exit 1 ;;
  esac
done

run() { if [ "$DRY" = 1 ]; then echo "[dry-run] $*"; else "$@"; fi; }
write() { # write <fichier> ; contenu sur stdin
  if [ "$DRY" = 1 ]; then echo "[dry-run] écrit $1"; cat >/dev/null; else cat >"$1"; fi; }
warn() { echo "⚠️  $*" >&2; }

# --- Validation ------------------------------------------------------------
if [ -n "$VAULT" ]; then
  VAULT="$(cd "$VAULT" 2>/dev/null && pwd)" || { echo "Vault introuvable" >&2; exit 1; }
  [ -d "$VAULT/.obsidian" ] || warn "$VAULT ne contient pas .obsidian/ : est-ce bien un vault ?"
fi
if [ -n "$PALACE" ]; then
  mkdir -p "$PALACE" 2>/dev/null || true
  PALACE="$(cd "$PALACE" && pwd)"
fi

VAULT_TXT="non configuré"; [ -n "$VAULT" ] && VAULT_TXT="\`$VAULT\`"
PALACE_TXT="non configuré"; [ -n "$PALACE" ] && PALACE_TXT="\`$PALACE\`"

# --- 1. ~/.agentic : instructions (lien vers le dépôt) + contexte machine -------
run mkdir -p "$AGENTIC_HOME"
run ln -sfn "$REPO/vault/instructions" "$AGENTIC_HOME/instructions"

write "$AGENTIC_HOME/local.md" <<EOF
# Contexte de ce poste
<!-- Généré par AgenticDevToolbox/scripts/install.sh — ne pas versionner, ne pas éditer à la main. -->

- Profil actif : \`$PROFILE\`$( [ "$PROFILE" != perso ] && echo " (poste/mandat client : règles de confidentialité client actives)")
- Vault Obsidian : $VAULT_TXT (variable \`OBSIDIAN_VAULT\`)
- Palace MemPalace : $PALACE_TXT (variable \`MEMPALACE_PALACE_PATH\`)
- Toolbox : \`$REPO\` (variable \`AGENTIC_TOOLBOX\`)
- Installé le : $(date +%F) sur \`$(hostname)\`
EOF

# --- 2. Variables d'environnement --------------------------------------------
write "$AGENTIC_HOME/env.sh" <<EOF
# Généré par install.sh
export AGENTIC_TOOLBOX="$REPO"
export AGENTIC_PROFILE="$PROFILE"
export OBSIDIAN_VAULT="$VAULT"
export MEMPALACE_PALACE_PATH="$PALACE"
EOF
for rc in "$HOME/.bashrc" "$HOME/.zshrc"; do
  [ -f "$rc" ] || continue
  grep -qF '.agentic/env.sh' "$rc" || { [ "$DRY" = 1 ] && echo "[dry-run] source dans $rc" \
    || printf '\n[ -f "$HOME/.agentic/env.sh" ] && . "$HOME/.agentic/env.sh"\n' >>"$rc"; }
done

# --- 3. Skills : un lien par skill dans ~/.claude/skills -----------------------
# (lu par Claude Code, OpenCode et Copilot ; on ne touche pas aux skills installés par GSD)
run mkdir -p "$HOME/.claude/skills"
for d in "$REPO"/vault/skills/*/; do
  [ -f "$d/SKILL.md" ] || continue
  name="$(basename "$d")" dst="$HOME/.claude/skills/$(basename "$d")"
  if [ -e "$dst" ] && [ ! -L "$dst" ]; then warn "skill $name : $dst existe déjà (pas un lien), ignoré"; continue; fi
  run ln -sfn "${d%/}" "$dst"
done

# --- 4. Claude Code : bloc géré dans ~/.claude/CLAUDE.md ------------------------
CLAUDE_MD="$HOME/.claude/CLAUDE.md"
if [ "$DRY" = 1 ]; then echo "[dry-run] bloc agentic dans $CLAUDE_MD"; else
  touch "$CLAUDE_MD"
  awk '/<!-- agentic:begin -->/{s=1} !s{print} /<!-- agentic:end -->/{s=0}' "$CLAUDE_MD" >"$CLAUDE_MD.tmp"
  { cat "$CLAUDE_MD.tmp"; echo "<!-- agentic:begin -->"; cat "$REPO/vault/instructions/CLAUDE.md"
    echo "<!-- agentic:end -->"; } >"$CLAUDE_MD"
  rm -f "$CLAUDE_MD.tmp"
fi

# --- 5. MemPalace : commande du serveur MCP ----------------------------------
if [ -z "$MP_CMD" ]; then
  for c in mempalace-mcp mempalace-code-mcp; do command -v "$c" >/dev/null && { MP_CMD="$c"; break; }; done
  [ -n "$MP_CMD" ] || MP_CMD="python -m mempalace.mcp_server"
fi
MP_JSON="[$(printf '"%s",' $MP_CMD | sed 's/,$//')]"
MP_ON=false; [ -n "$PALACE" ] && MP_ON=true

# --- 6. OpenCode : config globale rendue depuis le modèle -----------------------
OC_DIR="$HOME/.config/opencode" OC="$HOME/.config/opencode/opencode.jsonc"
run mkdir -p "$OC_DIR"
[ -f "$OC" ] && [ "$DRY" = 0 ] && cp "$OC" "$OC.bak"
sed -e "s|__AGENTIC_HOME__|$AGENTIC_HOME|g" -e "s|__MEMPALACE_CMD__|$MP_JSON|" \
    -e "s|__MEMPALACE_ENABLED__|$MP_ON|" "$REPO/vault/settings/opencode.template.jsonc" | write "$OC"

# --- 7. Claude Code : serveur MCP MemPalace (portée user) -----------------------
if [ "$MP_ON" = true ] && command -v claude >/dev/null; then
  run claude mcp remove --scope user mempalace >/dev/null 2>&1 || true
  # shellcheck disable=SC2086
  run claude mcp add --scope user mempalace -e MEMPALACE_PALACE_PATH="$PALACE" -- $MP_CMD
elif command -v claude >/dev/null; then
  run claude mcp remove --scope user mempalace >/dev/null 2>&1 || true
fi

echo "✅ Installé (profil $PROFILE). Ouvre un nouveau terminal pour charger les variables."
echo "   Vault : ${VAULT:-—} | Palace : ${PALACE:-—} | MCP : $MP_CMD ($MP_ON)"

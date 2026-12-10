#!/usr/bin/env bash
# Installe la config agentique commune sur ce poste (Linux / macOS / WSL). Idempotent.
# Normalement appelé par le skill init-nouveau-pc, qui pose les questions avant.
#
# Usage : scripts/install.sh [--vault CHEMIN] [--palace CHEMIN] [--profile NOM]
#                            [--overlay DOSSIER] [--mempalace-cmd "cmd args"] [--dry-run]
#   --vault          vault Obsidian (dossier contenant .obsidian/)
#   --palace         palace MemPalace (omis = MemPalace local désactivé)
#   --profile        perso (défaut) ou nom du client ; active profiles/<nom>/ s'il existe
#   --overlay        couche privée hors dépôt (ex. clone d'un repo propre au client)
#   --mempalace-cmd  commande du serveur MCP (défaut : auto-détection)
#   --dry-run        affiche ce qui serait fait, n'écrit rien
#
# Couches, de la plus basse à la plus haute : vault/ (socle) → profiles/<profil>/ → overlay.
# Chaque couche peut contenir instructions/AGENTS.md, skills/<nom>/SKILL.md, mcp/servers.json.
set -euo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
AGENTIC_HOME="${AGENTIC_HOME:-$HOME/.agentic}"
VAULT="" PALACE="" PROFILE="perso" OVERLAY="" MP_CMD="" DRY=0

while [ $# -gt 0 ]; do
  case "$1" in
    --vault) VAULT="$2"; shift 2 ;;
    --palace) PALACE="$2"; shift 2 ;;
    --profile) PROFILE="$2"; shift 2 ;;
    --overlay) OVERLAY="$2"; shift 2 ;;
    --mempalace-cmd) MP_CMD="$2"; shift 2 ;;
    --dry-run) DRY=1; shift ;;
    -h|--help) sed -n '2,17p' "$0"; exit 0 ;;
    *) echo "Option inconnue : $1" >&2; exit 1 ;;
  esac
done

run() { if [ "$DRY" = 1 ]; then echo "[dry-run] $*"; else "$@"; fi; }
write() { # write <fichier> ; contenu sur stdin
  if [ "$DRY" = 1 ]; then echo "[dry-run] écrit $1"; cat >/dev/null; else cat >"$1"; fi; }
warn() { echo "⚠️  $*" >&2; }
link() { # link <lien> <cible> : crée/remplace un lien symbolique, jamais un vrai dossier
  if [ -e "$1" ] && [ ! -L "$1" ]; then warn "$1 existe déjà (pas un lien), ignoré"; return; fi
  run ln -sfn "$2" "$1"
}
unlink_if_link() { [ -L "$1" ] && run rm -f "$1"; return 0; }
# Remplace (ou ajoute) le bloc <!-- agentic:begin/end --> d'un fichier ; contenu sur stdin
managed_block() {
  local f="$1" body; body="$(cat)"
  if [ "$DRY" = 1 ]; then echo "[dry-run] bloc agentic dans $f"; return; fi
  mkdir -p "$(dirname "$f")"; touch "$f"
  awk '/<!-- agentic:begin -->/{s=1} !s{print} /<!-- agentic:end -->/{s=0}' "$f" >"$f.tmp"
  { cat "$f.tmp"; echo "<!-- agentic:begin -->"; printf '%s\n' "$body"; echo "<!-- agentic:end -->"; } >"$f"
  rm -f "$f.tmp"
}

# --- Validation ------------------------------------------------------------
if [ -n "$VAULT" ]; then
  VAULT="$(cd "$VAULT" 2>/dev/null && pwd)" || { echo "Vault introuvable" >&2; exit 1; }
  [ -d "$VAULT/.obsidian" ] || warn "$VAULT ne contient pas .obsidian/ : est-ce bien un vault ?"
fi
if [ -n "$PALACE" ]; then
  [ "$DRY" = 1 ] || mkdir -p "$PALACE"
  PALACE="$(cd "$PALACE" 2>/dev/null && pwd || echo "$PALACE")"
fi
if [ -n "$OVERLAY" ]; then
  OVERLAY="$(cd "$OVERLAY" 2>/dev/null && pwd)" || { echo "Overlay introuvable" >&2; exit 1; }
fi
PROFILE_DIR=""; [ -d "$REPO/profiles/$PROFILE" ] && PROFILE_DIR="$REPO/profiles/$PROFILE"

# --- 1. ~/.agentic : liens vers les couches + contexte machine ------------------
run mkdir -p "$AGENTIC_HOME"
link "$AGENTIC_HOME/instructions" "$REPO/vault/instructions"
if [ -n "$PROFILE_DIR" ]; then link "$AGENTIC_HOME/profile" "$PROFILE_DIR"; else unlink_if_link "$AGENTIC_HOME/profile"; fi
if [ -n "$OVERLAY" ]; then link "$AGENTIC_HOME/overlay" "$OVERLAY"; else unlink_if_link "$AGENTIC_HOME/overlay"; fi

LAYERS="$REPO/vault"
INSTR_FILES=("$AGENTIC_HOME/instructions/AGENTS.md" "$AGENTIC_HOME/local.md")
COPILOT_DIRS="$AGENTIC_HOME/instructions"
CLAUDE_EXTRA=""
for pair in "profile:$PROFILE_DIR" "overlay:$OVERLAY"; do
  key="${pair%%:*}" dir="${pair#*:}"
  [ -n "$dir" ] || continue
  LAYERS="$LAYERS:$dir"
  if [ -f "$dir/instructions/AGENTS.md" ]; then
    INSTR_FILES+=("$AGENTIC_HOME/$key/instructions/AGENTS.md")
    COPILOT_DIRS="$COPILOT_DIRS,$AGENTIC_HOME/$key/instructions"
    CLAUDE_EXTRA="$CLAUDE_EXTRA
@$AGENTIC_HOME/$key/instructions/AGENTS.md"
  fi
done

VAULT_TXT="non configuré"; [ -n "$VAULT" ] && VAULT_TXT="\`$VAULT\`"
PALACE_TXT="non configuré"; [ -n "$PALACE" ] && PALACE_TXT="\`$PALACE\`"
LAYERS_TXT="socle"; [ -n "$PROFILE_DIR" ] && LAYERS_TXT="$LAYERS_TXT + profiles/$PROFILE"
[ -n "$OVERLAY" ] && LAYERS_TXT="$LAYERS_TXT + overlay \`$OVERLAY\`"
LOCAL_MD="# Contexte de ce poste
<!-- Généré par AgenticDevToolbox/scripts/install.sh — ne pas versionner, ne pas éditer à la main. -->

- Profil actif : \`$PROFILE\`$( [ "$PROFILE" != perso ] && echo " (poste/mandat client : règles de confidentialité client actives)")
- Couches actives : $LAYERS_TXT
- Vault Obsidian : $VAULT_TXT (variable \`OBSIDIAN_VAULT\`)
- Palace MemPalace : $PALACE_TXT (variable \`MEMPALACE_PALACE_PATH\`)
- Toolbox : \`$REPO\` (variable \`AGENTIC_TOOLBOX\`)
- Installé le : $(date +%F) sur \`$(hostname)\`"
printf '%s\n' "$LOCAL_MD" | write "$AGENTIC_HOME/local.md"

# --- 2. Variables d'environnement --------------------------------------------
# OPENCODE_DISABLE_CLAUDE_CODE_PROMPT : OpenCode lit sinon aussi ~/.claude/CLAUDE.md, ce qui
# doublonnerait nos instructions (déjà déclarées explicitement dans opencode.jsonc).
write "$AGENTIC_HOME/env.sh" <<EOF
# Généré par install.sh
export AGENTIC_TOOLBOX="$REPO"
export AGENTIC_PROFILE="$PROFILE"
export OBSIDIAN_VAULT="$VAULT"
export MEMPALACE_PALACE_PATH="$PALACE"
export OPENCODE_DISABLE_CLAUDE_CODE_PROMPT=1
export COPILOT_CUSTOM_INSTRUCTIONS_DIRS="$COPILOT_DIRS"
EOF
for rc in "$HOME/.bashrc" "$HOME/.zshrc"; do
  [ -f "$rc" ] || continue
  grep -qF '.agentic/env.sh' "$rc" || { [ "$DRY" = 1 ] && echo "[dry-run] source dans $rc" \
    || printf '\n[ -f "$HOME/.agentic/env.sh" ] && . "$HOME/.agentic/env.sh"\n' >>"$rc"; }
done

# --- 3. Skills : un lien par skill dans ~/.claude/skills -----------------------
# (lu par Claude Code, OpenCode et Copilot ; on ne touche pas aux skills installés par d'autres outils)
SKILLS="$HOME/.claude/skills"
run mkdir -p "$SKILLS"
for l in "$SKILLS"/*; do # nettoie nos anciens liens (changement de profil, skill supprimé)
  [ -L "$l" ] || continue
  t="$(readlink "$l")"
  case "$t" in "$REPO"/*|"$AGENTIC_HOME"/*) run rm -f "$l" ;; esac
  [ -e "$l" ] || [ ! -L "$l" ] || run rm -f "$l"
done
# Les liens passent par ~/.agentic/profile et ~/.agentic/overlay : le nettoyage ci-dessus
# les reconnaît donc au prochain changement de profil. Couche haute en dernier : elle gagne.
for pair in "$REPO/vault:$REPO/vault" "$PROFILE_DIR:$AGENTIC_HOME/profile" "$OVERLAY:$AGENTIC_HOME/overlay"; do
  real="${pair%%:*}" via="${pair#*:}"
  [ -n "$real" ] || continue
  for d in "$real"/skills/*/; do
    [ -f "$d/SKILL.md" ] || continue
    name="$(basename "$d")"
    link "$SKILLS/$name" "$via/skills/$name"
  done
done

# --- 4. Claude Code : bloc géré dans ~/.claude/CLAUDE.md ------------------------
{ cat "$REPO/vault/instructions/CLAUDE.md"; [ -n "$CLAUDE_EXTRA" ] && printf '%s\n' "$CLAUDE_EXTRA"; true; } \
  | managed_block "$HOME/.claude/CLAUDE.md"

# --- 5. Copilot (CLI + harnais Copilot de VS Code) ------------------------------
# Instructions communes : COPILOT_CUSTOM_INSTRUCTIONS_DIRS (liens, toujours à jour).
# Contexte du poste : bloc géré dans ~/.copilot/copilot-instructions.md.
COPILOT_HOME="${COPILOT_HOME:-$HOME/.copilot}"
run mkdir -p "$COPILOT_HOME"
printf '%s\n' "$LOCAL_MD" | managed_block "$COPILOT_HOME/copilot-instructions.md"

# --- 6. MemPalace : commande du serveur MCP ----------------------------------
if [ -z "$MP_CMD" ]; then
  for c in mempalace-mcp mempalace-code-mcp; do command -v "$c" >/dev/null && { MP_CMD="$c"; break; }; done
  [ -n "$MP_CMD" ] || MP_CMD="python -m mempalace.mcp_server"
fi

# --- 7. MCP + OpenCode : rendus depuis le registre (vault/mcp/servers.json + couches)
INSTR_JOINED="$(IFS=:; echo "${INSTR_FILES[*]}")"
OC="$HOME/.config/opencode/opencode.jsonc"
run mkdir -p "$(dirname "$OC")"
if command -v python3 >/dev/null; then
  DRYFLAG=(); [ "$DRY" = 1 ] && DRYFLAG=(--dry-run)
  AGENTIC_HOME="$AGENTIC_HOME" AGENTIC_TOOLBOX="$REPO" AGENTIC_PROFILE="$PROFILE" \
  OBSIDIAN_VAULT="$VAULT" MEMPALACE_PALACE_PATH="$PALACE" MEMPALACE_CMD="$MP_CMD" \
  AGENTIC_LAYERS="$LAYERS" python3 "$REPO/scripts/lib/agentic.py" apply \
    --opencode-template "$REPO/vault/settings/opencode.template.jsonc" --opencode-out "$OC" \
    --instructions "$INSTR_JOINED" --copilot-out "$COPILOT_HOME/mcp-config.json" \
    --claude "${DRYFLAG[@]}"
else
  warn "python3 absent : aucun serveur MCP configuré (instructions et skills OK)."
  INSTR_JSON="[$(printf '"%s",' "${INSTR_FILES[@]}" | sed 's/,$//')]"
  [ -f "$OC" ] && [ "$DRY" = 0 ] && cp "$OC" "$OC.bak"
  sed -e "s|__INSTRUCTIONS__|$INSTR_JSON|" -e "s|__MCP__|{}|" \
    "$REPO/vault/settings/opencode.template.jsonc" | write "$OC"
fi

echo "✅ Installé (profil $PROFILE, couches : $LAYERS_TXT). Ouvre un nouveau terminal."
echo "   Vault : ${VAULT:-—} | Palace : ${PALACE:-—}"
echo "   Vérifier : scripts/doctor.sh"

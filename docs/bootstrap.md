# Bootstrap — reconstituer une machine à zéro

Objectif : un poste (perso ou client) opérationnel en quelques minutes, avec les mêmes
instructions, skills, second cerveau et mémoire, quel que soit le harnais (OpenCode, Claude
Code, Copilot) et quelle que soit la licence utilisée.

## 1. Prérequis

- **Git** et, pour MemPalace, **Python 3.9+** avec `uv` ou `pipx`.
- Au moins un harnais : **OpenCode** (Copilot + jetons clients) et/ou **Claude Code**
  (licence Claude perso — les abonnements Claude ne s'utilisent pas dans OpenCode).
- Optionnel : MemPalace (`uv tool install mempalace`).

## 2. Cloner et lancer l'initialisation

```bash
git clone https://github.com/Etiozor/AgenticDevToolbox.git
cd AgenticDevToolbox
opencode        # ou : claude
```

Puis demande : **« initialise ce pc »**. L'agent suit
[`vault/skills/init-nouveau-pc`](../vault/skills/init-nouveau-pc/SKILL.md) : il détecte ton
vault Obsidian et ton palace MemPalace, te demande le profil (`perso` ou client), lance le
script, puis finit les réglages (accès au vault, indexation MemPalace).

Sans agent, la même chose à la main :

```powershell
# Windows (PowerShell, sans droits admin)
.\scripts\install.ps1 -Vault "C:\...\MonVault" -Palace "C:\Users\moi\.mempalace\perso" -ProfileName perso
```
```bash
# Linux / macOS / WSL
scripts/install.sh --vault ~/MonVault --palace ~/.mempalace/perso --profile perso
```

Les deux acceptent `-DryRun` / `--dry-run`. Réexécutables sans risque (mise à jour, pas
de doublon) : relance-les après un `git pull` qui ajoute un skill.

## 3. Ce qui est installé où

| Élément | Emplacement sur le poste | Source |
|---|---|---|
| Instructions globales | `~/.agentic/instructions/` (jonction/lien) | `vault/instructions/` |
| Contexte du poste | `~/.agentic/local.md` (généré) | paramètres du script |
| Variables | `OBSIDIAN_VAULT`, `MEMPALACE_PALACE_PATH`, `AGENTIC_PROFILE`, `AGENTIC_TOOLBOX` | idem |
| Skills | `~/.claude/skills/<nom>` (un lien par skill) | `vault/skills/` |
| Claude Code | bloc `<!-- agentic:begin/end -->` dans `~/.claude/CLAUDE.md` + MCP `mempalace` (user) | `vault/instructions/CLAUDE.md` |
| OpenCode | `~/.config/opencode/opencode.jsonc` (ancienne version en `.bak`) | `vault/settings/opencode.template.jsonc` |

Les instructions et les skills étant des **liens** vers le dépôt, un `git pull` suffit à
les mettre à jour sur le poste. `~/.claude/skills/` lu aussi par OpenCode et par Copilot
(VS Code), un skill n'est écrit qu'une fois.

Si tu as aussi un `opencode.json` global, OpenCode fusionne les deux : vérifie qu'il ne
contredit pas le `.jsonc` géré.

## 4. Connexions aux modèles (à faire toi-même, par poste)

- OpenCode : `/connect` → **GitHub Copilot** (licence employeur) ; `/connect` → fournisseur
  du client (Azure OpenAI, Bedrock, API…) avec la clé qu'il te fournit.
- Claude Code : connexion avec ta licence Claude.

Les identifiants restent dans le stockage local de chaque outil (OpenCode :
`~/.local/share/opencode/auth.json`). **Rien dans ce dépôt.**

## 5. Frameworks et préférences Claude Code

```bash
npx gsd-core            # skills + agents + hooks GSD dans ~/.claude
```

Le `settings.json` généré par GSD contient le câblage des hooks (chemins absolus). Fusionne
seulement tes préférences portables depuis
[`vault/settings/claude-code.preferences.json`](../vault/settings/claude-code.preferences.json)
(`model`, `effortLevel`, `theme`, `tui`, `permissions`), et ajoute le chemin du vault à
`permissions.additionalDirectories` (le skill d'init le fait pour toi).

Autres serveurs MCP : voir [catalog/mcp-servers.md](../catalog/mcp-servers.md).

## 6. Poste client : règles

- Profil = nom court du client (`-ProfileName client-a`) : active les règles de
  confidentialité dans `AGENTS.md`.
- **Palace dédié au client**, jamais le palace perso. Le vault perso peut être lu ; rien
  de propre au client n'y est écrit.
- Poste verrouillé (pas de Python) : installe sans `-Palace`. Instructions et skills
  fonctionnent seuls ; seule la mémoire sémantique manque.

## 7. Vérification

- Ouvre un **nouveau** terminal (variables chargées), puis dans OpenCode ou Claude Code :
  « où est mon vault et quel est mon profil ? » → l'agent répond depuis `local.md`.
- « qu'est-ce que je sais sur <un sujet du vault> ? » → l'agent lit `index.md` puis les pages.
- `claude mcp get mempalace` → connecté (si palace configuré).
- `/graphify` et `/gsd-*` répondent.

---

> Rappel : **aucun secret** dans ce repo, et il est public : aucun nom de client ni chemin
> machine dans les fichiers versionnés.

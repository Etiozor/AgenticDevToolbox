# Bootstrap — reconstituer une machine à zéro

Objectif : un poste (perso ou client) opérationnel en quelques minutes, avec les mêmes
instructions, skills, serveurs MCP, second cerveau et mémoire, quel que soit le harnais
(OpenCode, Claude Code, Copilot) et quelle que soit la licence utilisée.

## 1. Prérequis

- **Git** (sinon : zip de release, § 7) et, pour MemPalace, **Python 3.9+** avec `uv` ou
  `pipx`. Sous Linux/macOS/WSL, `python3` sert aussi au rendu des serveurs MCP ; sous
  Windows, tout est natif PowerShell (5.1 suffit, sans droits admin).
- Au moins un harnais : **OpenCode** (Copilot + jetons clients) et/ou **Claude Code**
  (licence Claude perso — les abonnements Claude ne s'utilisent pas dans OpenCode) et/ou
  **Copilot CLI / VS Code**.
- Optionnel : MemPalace (`uv tool install mempalace`).

## 2. Cloner et lancer l'initialisation

Le dépôt est **privé** : authentifie-toi d'abord (`gh auth login`, ou Git Credential Manager
sous Windows).

```bash
git clone https://github.com/Etiozor/AgenticDevToolbox.git
cd AgenticDevToolbox
opencode        # ou : claude
```

Puis demande : **« initialise ce pc »**. L'agent suit
[`vault/skills/init-nouveau-pc`](../vault/skills/init-nouveau-pc/SKILL.md) : il détecte ton
vault Obsidian et ton palace MemPalace, te demande le profil et l'éventuel overlay, lance le
script, puis finit les réglages et lance le diagnostic.

Sans agent, la même chose à la main :

```powershell
# Windows (PowerShell, sans droits admin)
.\scripts\install.ps1 -Vault "C:\...\MonVault" -Palace "C:\Users\moi\.mempalace\perso" -ProfileName perso
```
```bash
# Linux / macOS / WSL
scripts/install.sh --vault ~/MonVault --palace ~/.mempalace/perso --profile perso
```

Options communes : `-Overlay` / `--overlay <dossier>` (couche privée client, § 6),
`-MempalaceCmd` / `--mempalace-cmd`, `-DryRun` / `--dry-run`. Les scripts sont réexécutables
sans risque : relance-les après un `git pull` qui ajoute un skill ou un serveur MCP.

## 3. Ce qui est installé où

| Élément | Emplacement sur le poste | Source |
|---|---|---|
| Instructions globales | `~/.agentic/instructions/` (lien) | `vault/instructions/` |
| Couches profil / overlay | `~/.agentic/profile/`, `~/.agentic/overlay/` (liens) | `profiles/<profil>/`, `--overlay` |
| Contexte du poste | `~/.agentic/local.md` (généré) | paramètres du script |
| Variables | `OBSIDIAN_VAULT`, `MEMPALACE_PALACE_PATH`, `AGENTIC_PROFILE`, `AGENTIC_TOOLBOX`, `OPENCODE_DISABLE_CLAUDE_CODE_PROMPT`, `COPILOT_CUSTOM_INSTRUCTIONS_DIRS` | idem |
| Skills | `~/.claude/skills/<nom>` (un lien par skill, toutes couches) | `*/skills/` |
| Serveurs MCP | OpenCode, Claude Code (user), `~/.copilot/mcp-config.json` | [`vault/mcp/servers.json`](../vault/mcp/README.md) + couches |
| Claude Code | bloc `<!-- agentic:begin/end -->` dans `~/.claude/CLAUDE.md` | `vault/instructions/CLAUDE.md` + couches |
| OpenCode | `~/.config/opencode/opencode.jsonc` (ancienne version en `.bak`) | `vault/settings/opencode.template.jsonc` |
| Copilot | `COPILOT_CUSTOM_INSTRUCTIONS_DIRS` → dossiers d'instructions ; bloc géré dans `~/.copilot/copilot-instructions.md` (contexte du poste) | idem |
| État | `~/.agentic/state.json` (serveurs MCP gérés, pour nettoyer au changement de profil) | généré |

Les instructions et les skills étant des **liens** vers le dépôt, un `git pull` suffit à
les mettre à jour. `~/.claude/skills/` est lu par Claude Code, OpenCode et Copilot (CLI et
VS Code) : un skill n'est écrit qu'une fois.

**Pourquoi `OPENCODE_DISABLE_CLAUDE_CODE_PROMPT=1`** : OpenCode lit aussi
`~/.claude/CLAUDE.md` par compatibilité. Nos instructions lui sont déjà données
explicitement ; sans cette variable, il recevrait en plus le bloc Claude Code (imports `@`
qu'il ne résout pas).

**Copilot dans VS Code** : le harnais Copilot (le même moteur que Copilot CLI) lit
`~/.copilot/`. Si tu utilises l'agent local de VS Code et qu'il ne voit pas tes instructions,
ajoute une fois `~/.agentic/instructions` via *Chat: Open Customizations → Instructions →
User*. C'est un réglage de profil VS Code, que *Settings Sync* reporte sur tes autres postes.

## 4. Connexions aux modèles (à faire toi-même, par poste)

- OpenCode : `/connect` → **GitHub Copilot** (licence employeur) ; `/connect` → fournisseur
  du client (Azure OpenAI, Bedrock, API…) avec la clé qu'il te fournit.
- Claude Code : connexion avec ta licence Claude. Si un client fournit Claude via Bedrock,
  Vertex ou Azure Foundry, Claude Code peut aussi l'utiliser (variables du fournisseur).
- Copilot CLI : `copilot` puis `/login`.

Les identifiants restent dans le stockage local de chaque outil (OpenCode :
`~/.local/share/opencode/auth.json`). **Rien dans ce dépôt.** Les secrets des serveurs MCP
sont des variables d'environnement référencées en `${NOM}` dans le registre.

## 5. Frameworks et préférences Claude Code

**ECC pour OpenCode** (optionnel, prérequis : Node.js 18+ et Git). Détail et réglages retenus :
[`catalog/frameworks.md`](../catalog/frameworks.md).

```bash
git clone --depth 1 https://github.com/affaan-m/ECC.git ~/ECC
cd ~/ECC && npm install && npm run build:opencode
node scripts/install-apply.js --target opencode --profile opencode
node scripts/ecc.js doctor --target opencode
```

ECC écrit un `~/.config/opencode/opencode.json` qui se fusionne avec le `opencode.jsonc` géré
par la toolbox (le doctor le signale par un avertissement, c'est attendu). Ensuite, pour
limiter le contexte always-on, retire de sa clé `instructions` les skills `e2e-testing`,
`verification-loop`, `strategic-compact` et `eval-harness` (garde `INSTRUCTIONS.md` et
`tdd-workflow`). Ils restent chargeables à la demande.

**Claude Code** : fusionne seulement tes préférences portables depuis
[`vault/settings/claude-code.preferences.json`](../vault/settings/claude-code.preferences.json)
(`model`, `effortLevel`, `theme`, `tui`, `permissions`), et ajoute le chemin du vault à
`permissions.additionalDirectories` (le skill d'init le fait pour toi).

## 6. Poste client : règles

- Profil = nom court du client (`-ProfileName client-a`) : active les règles de
  confidentialité dans `AGENTS.md`, et la couche `profiles/client-a/` si elle existe.
- Ce qui est **propre au client** (systèmes, conventions, skills métier) va dans un
  **overlay** hors de ce dépôt, cloné seulement sur ses postes : ce dépôt est privé mais
  installé chez tous tes clients. Voir [`profiles/README.md`](../profiles/README.md).
- **Palace dédié au client**, jamais le palace perso (`mempalace-remote` est d'ailleurs
  limité au profil `perso`). Le vault perso peut être lu ; rien de propre au client n'y
  est écrit.
- Vérifie que le contrat ou la politique du client autorise un harnais tiers et tes propres
  comptes sur son poste.

## 7. Poste verrouillé (pas de Git, proxy, GitHub bloqué)

- **Sans Git** : chaque tag `vX.Y.Z` publie un zip de la toolbox dans les *Releases*
  GitHub. Télécharge-le avec le navigateur, dézippe-le dans un dossier **pérenne** (les
  liens pointent dessus), puis lance `install.ps1`. Mise à jour = nouveau zip au même
  endroit + `install.ps1`.
- **Sans Python** : sous Windows rien ne change (tout est natif). Sous Linux, l'installation
  se fait sans serveurs MCP ; seul MemPalace a vraiment besoin de Python.
- **Proxy d'entreprise** : les serveurs MCP distants (`microsoft-learn`, `context7`)
  peuvent être bloqués ; coupe-les dans le profil client avec `{"enabled": false}`.

## 8. Continuité du second cerveau entre postes

- **Vault Obsidian** : versionne-le dans un repo Git **privé** et synchronise-le avec le
  plugin *Obsidian Git* (ou `git pull` / `git push`). Évite OneDrive/Dropbox pour un vault
  écrit par des agents (conflits de fichiers).
- **Mémoire perso (MemPalace)** : le palace est une base locale, il ne suit pas tout seul.
  Deux options : un palace par poste (simple, mémoire morcelée), ou ton palace perso servi
  en **MCP HTTP** depuis ton infra auto-hébergée, derrière TLS et une authentification
  (par exemple via un pont stdio→HTTP comme `supergateway` ou `mcp-proxy`). Définis alors
  `MEMPALACE_REMOTE_URL` et `MEMPALACE_REMOTE_TOKEN` dans tes variables utilisateur : le
  serveur `mempalace-remote` du registre s'active sur tes postes `perso`, jamais chez un
  client.
- **Palaces clients** : restent sur le poste du client, par conception.

## 9. Skills sur claude.ai

L'app Claude (web, desktop) ne lit pas `~/.claude/skills`. Pour garder le dépôt comme source
unique :

```bash
scripts/package-skills.sh            # ou .\scripts\package-skills.ps1
```

produit `dist/claude-ai-skills/<nom>.zip`, à téléverser dans les réglages de claude.ai
(Capacités → Skills), en remplaçant les anciennes versions.

## 10. Vérification

```bash
scripts/doctor.sh       # ou .\scripts\doctor.ps1
```

Il vérifie le contexte, les variables chargées, les liens de skills, la validité des
configurations OpenCode et Copilot, les serveurs MCP de Claude Code, le vault, le palace,
les harnais installés et le retard de la toolbox sur `origin`. Ensuite, dans un harnais :

- « où est mon vault et quel est mon profil ? » → l'agent répond depuis `local.md`.
- « qu'est-ce que je sais sur <un sujet du vault> ? » → l'agent lit `index.md` puis les pages.
- `/graphify` répond (Claude Code) ; `/plan` et `/code-review` répondent (OpenCode avec ECC).

---

> Rappel : **aucun secret** dans ce dépôt (gitleaks en CI et en pre-commit), et rien de
> propre à un client hors des overlays.

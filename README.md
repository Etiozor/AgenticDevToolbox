# Agentic Dev Toolbox

Un **hub personnel (dépôt privé) et agnostique** pour le développement agentique. Il référence et stocke
tout le matériel réutilisable — skills, agents, hooks, commandes, serveurs MCP, règles,
frameworks et outils — indépendamment d'un LLM (Claude, GPT, Gemini…) ou d'un CLI
(Claude Code, Cursor, Aider, Codex CLI, Gemini CLI…) en particulier.

Objectif : **repartir en quelques minutes** sur une nouvelle machine ou un nouveau projet,
sans réinventer sa configuration ni perdre ses outils.

---

## Deux rôles

Ce repo est **hybride** :

- 🗂️ **`catalog/`** — le *catalogue*. Un index curé de ressources **externes** (frameworks,
  projets GitHub, marketplaces, serveurs MCP, outils) avec, pour chaque entrée, ce que c'est,
  à quoi ça sert, sa compatibilité, et **comment l'installer/le réutiliser**.
- 📦 **`vault/`** — le *coffre*. Les artefacts **réellement à toi**, versionnés, que tu peux
  recopier tels quels : instructions (`CLAUDE.md`, `AGENTS.md`…), settings, skills, agents,
  hooks, commandes et templates maison.

> Règle de tri : si une ressource **s'installe** (npm, marketplace, plugin), on la **catalogue**.
> Si c'est un fichier **écrit à la main** et portable, on le met au **coffre**.

---

## Principe d'agnosticité

Le repo s'organise par **concept**, pas par éditeur. La plupart des écosystèmes agentiques
exposent les mêmes briques sous des noms différents. Table d'équivalence :

| Concept (ce repo)        | Claude Code            | OpenCode                         | Copilot (CLI / VS Code)                | Autres / standard            |
|--------------------------|------------------------|----------------------------------|----------------------------------------|------------------------------|
| **Instructions / règles**| `CLAUDE.md`            | `instructions` (opencode.jsonc)  | `COPILOT_CUSTOM_INSTRUCTIONS_DIRS`, `~/.copilot/copilot-instructions.md` | `AGENTS.md`, system prompt   |
| **Skills**               | `~/.claude/skills/`    | `~/.claude/skills/` (lu aussi)   | `~/.claude/skills/` (lu aussi)         | Agent Skills (`SKILL.md`)    |
| **Agents / subagents**   | `~/.claude/agents/`    | `~/.config/opencode/agent/`      | agents personnalisés                   | définitions de rôles         |
| **Hooks (cycle de vie)** | `settings.json` hooks  | plugins                          | hooks                                  | scripts pre/post-événement   |
| **Commandes / prompts**  | slash commands         | `~/.config/opencode/command/`    | prompt files                           | prompts paramétrés           |
| **Outils externes**      | **MCP** (user)         | **MCP** (`mcp`)                  | **MCP** (`~/.copilot/mcp-config.json`) | **MCP** (universel)          |
| **Marketplaces/plugins** | plugins                | plugins npm                      | extensions / plugins                   | registres                    |

Chaque entrée du catalogue indique sa **compatibilité** : `agnostique`, ou l'écosystème ciblé.
Les **serveurs MCP** sont la brique la plus agnostique : privilégie-les quand c'est possible.

---

## Config commune multi-harnais et second cerveau

Une seule source de vérité, lue par OpenCode, Claude Code et Copilot, installée sur chaque
poste par le skill [`init-nouveau-pc`](vault/skills/init-nouveau-pc/SKILL.md) (ou
directement par `scripts/install.ps1` / `scripts/install.sh`), vérifiée par
`scripts/doctor.*` :

- **Instructions** : [`vault/instructions/AGENTS.md`](vault/instructions/AGENTS.md),
  agnostique ; `CLAUDE.md` l'importe pour Claude Code.
- **Contexte du poste** : `~/.agentic/local.md`, généré, jamais versionné (profil, chemins).
- **Second cerveau** : mon vault Obsidian, dont le chemin est une **variable**
  (`OBSIDIAN_VAULT`), jamais codé en dur. Son mode d'emploi pour les agents :
  [`vault/skills/obsidian-vault`](vault/skills/obsidian-vault/SKILL.md).
- **Mémoire verbatim** : MemPalace via MCP, palace en variable (`MEMPALACE_PALACE_PATH`),
  un palace par client sur les postes client.
- **Serveurs MCP** : un registre unique, [`vault/mcp/servers.json`](vault/mcp/README.md),
  rendu pour les trois harnais, filtré par profil, OS et prérequis.
- **Couches** : socle (`vault/`) → profil (`profiles/<profil>/`) → overlay privé du client
  (hors dépôt). Voir [`profiles/README.md`](profiles/README.md).
- **Identifiants** : jamais ici. `/connect` dans OpenCode, connexion Claude Code, par poste ;
  secrets MCP en variables d'environnement (`${NOM}`).
- **claude.ai** : `scripts/package-skills.*` zippe les skills pour l'app web/desktop.

> ⚠️ Vocabulaire : le dossier `vault/` de ce dépôt est le **coffre** d'artefacts. « Le
> vault » tout court désigne le vault **Obsidian**.

---

## Structure

```
.
├── catalog/                 # Index de ressources externes (par concept)
│   ├── frameworks.md        # Frameworks agentiques (ECC, ponytail…)
│   ├── skills.md            # Skills réutilisables
│   ├── agents.md            # Définitions d'agents / subagents
│   ├── hooks.md             # Hooks de cycle de vie
│   ├── commands.md          # Slash commands / prompts
│   ├── mcp-servers.md       # Serveurs MCP (le plus agnostique)
│   ├── clis-and-tools.md    # CLIs & outils agentiques
│   ├── marketplaces.md      # Marketplaces / registres de plugins
│   └── learning.md          # Ressources d'apprentissage & références
├── vault/                   # Artefacts réutilisables réels (à toi)
│   ├── instructions/        # AGENTS.md (canonique), CLAUDE.md, modules…
│   ├── mcp/                 # Registre MCP unique (servers.json)
│   ├── settings/            # Configs portables (préférences, modèle OpenCode)
│   ├── skills/              # Skills maison (dont init-nouveau-pc, obsidian-vault)
│   ├── agents/              # Agents maison
│   ├── hooks/               # Hooks maison
│   ├── commands/            # Commandes maison
│   └── templates/           # Templates / boilerplates
├── profiles/                # Couches par contexte (exemple-client/…)
├── scripts/
│   ├── install.ps1          # Installation d'un poste Windows (sans admin, sans Python)
│   ├── install.sh           # Installation Linux / macOS / WSL
│   ├── doctor.ps1 / .sh     # Diagnostic d'un poste
│   ├── package-skills.*     # Zips des skills pour claude.ai
│   ├── lib/agentic.py       # Moteur : rendu MCP, lint, packaging
│   └── add-instructions.sh  # Ajout d'un module d'instructions
├── .github/workflows/       # CI (lint, install Linux/Windows), gitleaks, release zip
├── AGENTS.md / CLAUDE.md    # Consignes pour l'agent qui travaille DANS ce dépôt
└── docs/
    └── bootstrap.md         # Reconstituer une machine à zéro
```

---

## Démarrage rapide

- **Nouvelle machine ?** → clone, ouvre OpenCode ou Claude Code dans le dépôt et dis
  « initialise ce pc » ; détails dans [`docs/bootstrap.md`](docs/bootstrap.md).
- **Ajouter un serveur MCP ?** → une entrée dans [`vault/mcp/servers.json`](vault/mcp/README.md),
  puis relance `install.*`.
- **Quelque chose cloche ?** → `scripts/doctor.sh` / `.\scripts\doctor.ps1`.
- **Ajouter une ressource externe ?** → dans le bon fichier de [`catalog/`](catalog/).
- **Ajouter un artefact à toi ?** → dans le bon dossier de [`vault/`](vault/).

Voir aussi [`catalog/README.md`](catalog/README.md) et [`vault/README.md`](vault/README.md).

# Agentic Dev Toolbox

Un **hub personnel et agnostique** pour le développement agentique. Il référence et stocke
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

| Concept (ce repo)        | Claude Code            | OpenCode                         | Cursor                 | Autres / standard            |
|--------------------------|------------------------|----------------------------------|------------------------|------------------------------|
| **Instructions / règles**| `CLAUDE.md`            | `instructions` (opencode.jsonc)  | `.cursorrules`, Rules  | `AGENTS.md`, system prompt   |
| **Skills**               | `~/.claude/skills/`    | `~/.claude/skills/` (lu aussi)   | —                      | Agent Skills (`SKILL.md`)    |
| **Agents / subagents**   | `~/.claude/agents/`    | `~/.config/opencode/agent/`      | agents                 | définitions de rôles         |
| **Hooks (cycle de vie)** | `settings.json` hooks  | plugins                          | —                      | scripts pre/post-événement   |
| **Commandes / prompts**  | slash commands         | `~/.config/opencode/command/`    | commands               | prompts paramétrés           |
| **Outils externes**      | **MCP**                | **MCP**                          | **MCP**                | **MCP** (universel)          |
| **Marketplaces/plugins** | plugins                | plugins npm                      | extensions             | registres                    |

Chaque entrée du catalogue indique sa **compatibilité** : `agnostique`, ou l'écosystème ciblé.
Les **serveurs MCP** sont la brique la plus agnostique : privilégie-les quand c'est possible.

---

## Config commune multi-harnais et second cerveau

Une seule source de vérité, lue par OpenCode, Claude Code et Copilot, installée sur chaque
poste par le skill [`init-nouveau-pc`](vault/skills/init-nouveau-pc/SKILL.md) (ou
directement par `scripts/install.ps1` / `scripts/install.sh`) :

- **Instructions** : [`vault/instructions/AGENTS.md`](vault/instructions/AGENTS.md),
  agnostique ; `CLAUDE.md` l'importe pour Claude Code.
- **Contexte du poste** : `~/.agentic/local.md`, généré, jamais versionné (profil, chemins).
- **Second cerveau** : mon vault Obsidian, dont le chemin est une **variable**
  (`OBSIDIAN_VAULT`), jamais codé en dur. Son mode d'emploi pour les agents :
  [`vault/skills/obsidian-vault`](vault/skills/obsidian-vault/SKILL.md).
- **Mémoire verbatim** : MemPalace via MCP, palace en variable (`MEMPALACE_PALACE_PATH`),
  un palace par client sur les postes client.
- **Identifiants** : jamais ici. `/connect` dans OpenCode, connexion Claude Code, par poste.

> ⚠️ Vocabulaire : le dossier `vault/` de ce dépôt est le **coffre** d'artefacts. « Le
> vault » tout court désigne le vault **Obsidian**.

---

## Structure

```
.
├── catalog/                 # Index de ressources externes (par concept)
│   ├── frameworks.md        # Frameworks agentiques (GSD…)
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
│   ├── settings/            # Configs portables (préférences, modèle OpenCode)
│   ├── skills/              # Skills maison (dont init-nouveau-pc, obsidian-vault)
│   ├── agents/              # Agents maison
│   ├── hooks/               # Hooks maison
│   ├── commands/            # Commandes maison
│   └── templates/           # Templates / boilerplates
├── scripts/
│   ├── install.ps1          # Installation d'un poste Windows (sans admin)
│   ├── install.sh           # Installation Linux / macOS / WSL
│   └── add-instructions.sh  # Ajout d'un module d'instructions
├── AGENTS.md / CLAUDE.md    # Consignes pour l'agent qui travaille DANS ce dépôt
└── docs/
    └── bootstrap.md         # Reconstituer une machine à zéro
```

---

## Démarrage rapide

- **Nouvelle machine ?** → clone, ouvre OpenCode ou Claude Code dans le dépôt et dis
  « initialise ce pc » ; détails dans [`docs/bootstrap.md`](docs/bootstrap.md).
- **Ajouter une ressource externe ?** → dans le bon fichier de [`catalog/`](catalog/).
- **Ajouter un artefact à toi ?** → dans le bon dossier de [`vault/`](vault/).

Voir aussi [`catalog/README.md`](catalog/README.md) et [`vault/README.md`](vault/README.md).

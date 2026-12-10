# Frameworks agentiques

Frameworks complets qui apportent tout un workflow (planification, exécution, revue…).

---

### ECC — Everything Claude Code
- **Lien** : `github.com/affaan-m/ECC` · Licence MIT · **version** : 2.2.3
- **Type** : harnais de workflow agentique (agents + skills + commandes + règles + hooks)
- **Compatibilité** : Claude Code (plugin natif `ecc@ecc`) et Codex ; **adaptateur bêta
  pour OpenCode** (sous-ensemble du catalogue, conçu pour OpenCode 2.x).
- **Installation** (OpenCode, profil `opencode` : commandes, skills, agents, **sans hooks**) :
  ```
  git clone --depth 1 https://github.com/affaan-m/ECC.git ~/ECC
  cd ~/ECC && npm install && npm run build:opencode
  node scripts/install-apply.js --target opencode --profile opencode
  node scripts/ecc.js doctor --target opencode
  ```
  Écrit dans `~/.config/opencode/` (`commands/`, `skills/`, `agents/`, `instructions/`,
  `opencode.json`). Mise à jour : `git pull`, puis les mêmes commandes.
- **À quoi ça sert** : cycle plan → TDD → revue → vérification (`/plan`, `/tdd`,
  `/code-review`, `/build-fix`…), ~105 commandes, ~54 skills, ~45 agents.
- **Notes** :
  - **Cohabitation** : `opencode.json` (ECC) se fusionne avec `opencode.jsonc` (rendu par
    la toolbox). Il contient des chemins absolus : **non versionné**, régénéré par l'installeur.
  - **Coût de contexte** : l'installeur déclare 6 fichiers dans `instructions` (~16 800 tok
    always-on). Retenu : `INSTRUCTIONS.md` + `tdd-workflow` seulement (~9 200 tok) ; `e2e-testing`,
    `verification-loop`, `strategic-compact` et `eval-harness` restent chargeables à la demande.
    À refaire après chaque réinstallation d'ECC.
  - `commands/astra-review.md` : ligne `model: opus` retirée (invalide pour OpenCode, la commande
    était ignorée). Elle exige le Codex CLI, non installé ici.
  - Un seul chemin d'installation par harnais : ne pas empiler plugin et installation manuelle.
  - **Installé le** : 2026-12-10.
  - Remplace GSD, retiré le même jour.

---

### ponytail — « lazy senior dev mode »
- **Lien** : `github.com/DietrichGebert/ponytail` · Licence MIT
- **Type** : plugin ruleset (skills + hooks + commandes) — philosophie « le meilleur code
  est celui qu'on n'écrit pas » (YAGNI, stdlib d'abord, pas d'abstraction non demandée)
- **Compatibilité** : **agnostique** — 15+ plateformes (Claude Code, Codex, Cursor,
  Windsurf, Cline, Grok, Kiro, Qoder, opencode…). Version instruction-only pour les autres.
- **Installation** (Claude Code) :
  ```
  claude plugin marketplace add DietrichGebert/ponytail
  claude plugin install ponytail@ponytail
  ```
  Instruction-only (Cursor/Windsurf/…) : copier [`vault/instructions/ponytail-AGENTS.md`](../vault/instructions/ponytail-AGENTS.md).
- **À quoi ça sert** : force la solution la plus simple/courte qui marche via une « échelle de
  décision » (réutiliser > stdlib > natif > dépendance installée > 1 ligne > code minimal).
  Impact annoncé : ~54 % de code en moins, ~20 % moins cher, ~27 % plus rapide.
- **Installé le** : 2026-08-27 · **version** : 4.9.0 · **scope** : user
- **Inventaire** : 6 skills, 3 hooks, 0 agent, 0 MCP · ~983 tok always-on. Détail dans
  [skills.md](skills.md) et [hooks.md](hooks.md). Ruleset agnostique versionné au coffre.

---

<!-- Gabarit :
### Nom
- **Lien** :
- **Type** :
- **Compatibilité** :
- **Installation** :
- **À quoi ça sert** :
- **Notes** :
-->

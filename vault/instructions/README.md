# Instructions / règles

Fichiers d'instructions portables. Une seule source canonique, lue par tous les harnais.

- **`AGENTS.md`** — **source canonique**, agnostique : style de réponse, contexte du poste,
  second cerveau (vault Obsidian + MemPalace), confidentialité client, rigueur
  intellectuelle. Lu par OpenCode via `instructions`, par Claude Code via import, par Copilot via
  `COPILOT_CUSTOM_INSTRUCTIONS_DIRS`.
- **`CLAUDE.md`** — spécifique Claude Code : importe `AGENTS.md` et `~/.agentic/local.md`,
  plus le câblage `/graphify`. Inséré comme bloc géré dans `~/.claude/CLAUDE.md`.
- **`ponytail-AGENTS.md`** — ruleset « lazy senior dev mode » (MIT, DietrichGebert), version
  instruction-only pour plateformes sans plugin. Sur Claude Code, préférer l'installation via
  marketplace (voir [catalog/frameworks.md](../../catalog/frameworks.md)).

Installation : `scripts/install.*` crée `~/.agentic/instructions` comme **lien** vers ce
dossier ; toute modification ici est donc active sur le poste après un `git pull`.

> Les infos propres au poste (profil, chemins du vault et du palace) sont dans
> `~/.agentic/local.md`, généré par le script, **jamais** ici : ce dossier est installé
> chez tous mes clients. Les compléments par contexte vont dans
> `profiles/<profil>/instructions/AGENTS.md` ou dans un overlay.

## Modules (à la carte)

Blocs d'instructions indépendants dans [`modules/`](modules/), à ajouter au fichier de config
de n'importe quel LLM/CLI. Le script est idempotent (il n'ajoute pas un bloc déjà présent) :

```bash
scripts/add-instructions.sh                                   # liste les modules
scripts/add-instructions.sh rigueur-intellectuelle            # -> ~/.claude/CLAUDE.md
scripts/add-instructions.sh rigueur-intellectuelle AGENTS.md  # -> autre cible
```

- **`rigueur-intellectuelle`** — partenaire critique, pas complaisant : vérifie les prémisses,
  corrige les erreurs, indique le niveau de confiance.

Nouveau module = un fichier `modules/<nom>.md` dont la 1re ligne est un titre unique.

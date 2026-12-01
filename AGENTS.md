# AgenticDevToolbox — instructions pour l'agent qui travaille dans ce dépôt

Ce dépôt est ma toolbox agentique (catalogue + coffre d'artefacts). Il est **privé**, mais
cloné sur tous mes postes, **y compris chez mes clients** : aucun secret, aucun chemin
machine, et rien de propre à un client dans `vault/` ni `catalog/`. Ce qui est propre à un
client va dans un overlay hors dépôt (voir `profiles/README.md`).

- **Initialiser un poste** (« initialise ce pc », « nouveau poste ») : lis et suis
  `vault/skills/init-nouveau-pc/SKILL.md`, même si le skill n'est pas encore installé.
- Vocabulaire : `vault/` ici = le **coffre** d'artefacts. « Le vault » tout court = mon
  vault **Obsidian** (`$OBSIDIAN_VAULT`), décrit par `vault/skills/obsidian-vault/SKILL.md`.
- Instructions globales canoniques : `vault/instructions/AGENTS.md`. Les modifier ici les
  modifie sur tous les postes installés (lien), au prochain démarrage du harnais.
- Nouveau skill : `vault/skills/<nom>/SKILL.md` (frontmatter `name` = nom du dossier, en
  minuscules-tirets, + `description`), puis relancer `scripts/install.*` pour créer le lien.
- Nouveau serveur MCP : une entrée dans `vault/mcp/servers.json` (format dans
  `vault/mcp/README.md`) ; secrets uniquement en `${NOM}`.
- `scripts/install.sh` et `scripts/install.ps1` font la même chose : toute évolution de l'un
  se reporte dans l'autre (la logique MCP de `install.ps1` est le miroir de
  `scripts/lib/agentic.py`). La CI teste les deux, PowerShell 5.1 compris.
- Avant de commiter : `python scripts/lib/agentic.py lint .`

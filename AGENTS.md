# AgenticDevToolbox — instructions pour l'agent qui travaille dans ce dépôt

Ce dépôt est ma toolbox agentique (catalogue + coffre d'artefacts). Il est **public** :
aucun secret, aucun nom de client, aucun chemin machine dans les fichiers versionnés.

- **Initialiser un poste** (« initialise ce pc », « nouveau poste ») : lis et suis
  `vault/skills/init-nouveau-pc/SKILL.md`, même si le skill n'est pas encore installé.
- Vocabulaire : `vault/` ici = le **coffre** d'artefacts. « Le vault » tout court = mon
  vault **Obsidian** (`$OBSIDIAN_VAULT`), décrit par `vault/skills/obsidian-vault/SKILL.md`.
- Instructions globales canoniques : `vault/instructions/AGENTS.md`. Les modifier ici les
  modifie sur tous les postes installés (lien), au prochain démarrage du harnais.
- Nouveau skill : `vault/skills/<nom>/SKILL.md` (frontmatter `name` + `description`), puis
  relancer `scripts/install.*` pour créer le lien.

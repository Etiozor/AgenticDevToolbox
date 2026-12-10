# Agents / subagents

Définitions d'agents spécialisés (un rôle + des outils autorisés) délégables par un orchestrateur.

---

### Agents ECC
- **Source** : fournis par le framework [ECC](frameworks.md) dans `~/.config/opencode/agents/`
  et dans la clé `agent` de `opencode.json`
- **Type** : agents / subagents
- **Compatibilité** : OpenCode (adaptateur bêta) ; Claude Code via le plugin ECC
- **Installation** : `node scripts/install-apply.js --target opencode --profile opencode`
- **À quoi ça sert** : ~45 agents spécialisés (planner, architect, tdd-guide, code-reviewer,
  security-reviewer, build-error-resolver, reviewers par langage…).
- **Notes** : ne pas versionner ici (réinstallables). Mettre au [coffre](../vault/agents/)
  uniquement les agents **faits main**.

---

<!-- Gabarit :
### Nom
- **Lien / source** :
- **Type** : agent
- **Compatibilité** :
- **Installation** :
- **À quoi ça sert** :
- **Notes** :
-->

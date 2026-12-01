# Profils

Une couche par contexte de travail, activée par `install.* --profile <nom>` /
`-ProfileName <nom>`. Elle s'ajoute au socle (`vault/`) et peut contenir :

```
profiles/<nom>/
├── instructions/AGENTS.md   # instructions ajoutées à celles du socle (tous les harnais)
├── skills/<skill>/SKILL.md  # skills propres à ce contexte
└── mcp/servers.json         # serveurs ajoutés, remplacés, ou coupés ({"enabled": false})
```

Copie [`exemple-client/`](exemple-client/) pour démarrer. Le profil `perso` n'a pas besoin
de dossier : sans `profiles/perso/`, seul le socle s'applique.

## Profil ou overlay ?

Ce dépôt est privé, mais **il est cloné sur chacun de tes postes, y compris chez les
clients** : tout ce qui est dans `profiles/` se retrouve donc chez *tous* tes clients.

- **`profiles/<client>/`** convient pour ce qui n'est pas confidentiel : préférences de
  livrables, serveurs MCP publics, skills génériques à un type de mandat.
- **Overlay** (`--overlay <dossier>` / `-Overlay`) pour ce qui est **propre au client** :
  noms de systèmes, conventions internes, skills métier, MCP internes. Mets-le dans un repo
  séparé (par exemple hébergé chez le client) et clone-le seulement sur ses postes. Même
  structure qu'un profil.

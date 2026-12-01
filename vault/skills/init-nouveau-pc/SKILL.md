---
name: init-nouveau-pc
description: "Initialise un nouveau poste (perso ou poste client) avec ma config agentique commune : instructions, skills, vault Obsidian, MemPalace, OpenCode et Claude Code. Demande où sont mon vault Obsidian et mon palace MemPalace, puis lance le script d'installation d'AgenticDevToolbox. Déclencheurs : « initialise ce pc », « nouveau poste », « nouveau pc client », « configure ma toolbox », « init-nouveau-pc », ou quand ~/.agentic/local.md est absent."
---

# Initialisation d'un nouveau poste

But : en une conversation, rendre ce poste conforme à ma config commune, sans rien écrire
de secret ni de propre à la machine dans le dépôt. Le travail déterministe est fait par
`scripts/install.ps1` (Windows) ou `scripts/install.sh` (Linux/macOS/WSL) ; toi, tu
collectes les réponses, valides, lances, puis finis ce qui demande du jugement.

## Étape 1 — Situer la toolbox

Trouve le dépôt AgenticDevToolbox : variable `AGENTIC_TOOLBOX`, sinon le répertoire courant
s'il contient `scripts/install.sh` et `vault/instructions/AGENTS.md`, sinon demande le
chemin (ou propose `git clone https://github.com/Etiozor/AgenticDevToolbox`). Fais un
`git pull` si le dépôt est propre.

## Étape 2 — Détecter avant de demander

Prépare des propositions pour éviter de me faire taper des chemins :

- **Vault Obsidian** : cherche des dossiers `.obsidian` (profondeur ≤ 4) sous le profil
  utilisateur, `Documents`, `OneDrive*`, et les lecteurs de données (`D:\`, `E:\`).
  Le vault est le **parent** de `.obsidian`.
  PowerShell : `Get-ChildItem $HOME -Directory -Recurse -Depth 4 -Filter .obsidian -Force -ErrorAction SilentlyContinue`
  Bash : `find ~ -maxdepth 5 -type d -name .obsidian 2>/dev/null`
- **MemPalace** : `~/.mempalace/config.json` (clé `palace_path`), variable
  `MEMPALACE_PALACE_PATH`, et présence de la commande (`mempalace`, `mempalace-mcp`,
  `mempalace-code`).
- **Harnais présents** : `opencode`, `claude`, `code` (VS Code / Copilot).
- **Installation existante** : `~/.agentic/local.md` (si présent, montre la config actuelle
  et demande si on la met à jour).

## Étape 3 — Poser les questions (une seule fois, groupées)

Utilise l'outil de questions à choix si le harnais en a un, sinon un seul message.

1. **Profil de ce poste** : `perso`, ou le nom court du client (ex. `client-a`). C'est ce
   qui active les règles de confidentialité client.
2. **Où est ton vault Obsidian ?** Propose les vaults détectés + « autre chemin » +
   « pas de vault sur ce poste ».
3. **Où est ton palace MemPalace ?** Propose le palace détecté, « créer un nouveau palace
   ici : … », ou « pas de MemPalace sur ce poste ».

Conseils à donner **avant** que je réponde, seulement s'ils s'appliquent :

- Poste client : recommande un **palace dédié au client** (ex. `~/.mempalace/client-a`),
  jamais le palace perso. Le vault perso peut être lu, mais rien du client n'y sera écrit.
- MemPalace absent : propose `uv tool install mempalace` (ou `pipx install mempalace`).
  S'il ne peut pas s'installer (poste verrouillé, pas de Python), on continue sans.

## Étape 4 — Valider

- Vault : le chemin existe et contient `.obsidian/`. Sinon, redemande (une fois).
- Vault : lis son fichier de schéma (`AGENTS.md`, `CLAUDE.md`, `SCHEMA.md` ou `README.md`
  à la racine) et vérifie que `index.md` existe. Signale ce qui manque, sans bloquer.
- Palace : chemin absolu ; le dossier peut être créé. Ne crée jamais un palace dans le
  dépôt toolbox ni dans le vault.

## Étape 5 — Lancer l'installation

Montre la commande exacte, puis exécute-la :

```powershell
# Windows
.\scripts\install.ps1 -Vault "<vault>" -Palace "<palace>" -ProfileName <profil>
```
```bash
# Linux / macOS / WSL
scripts/install.sh --vault "<vault>" --palace "<palace>" --profile <profil>
```

Omets `-Vault`/`--vault` ou `-Palace`/`--palace` si la réponse était « pas sur ce poste ».
En cas de doute, lance d'abord avec `-DryRun` / `--dry-run` et montre-moi le résultat.

Ce que fait le script : jonction `~/.agentic/instructions` → `vault/instructions` du dépôt ;
écriture de `~/.agentic/local.md` (contexte du poste) ; variables `OBSIDIAN_VAULT`,
`MEMPALACE_PALACE_PATH`, `AGENTIC_PROFILE`, `AGENTIC_TOOLBOX` ; un lien par skill dans
`~/.claude/skills/` ; bloc géré dans `~/.claude/CLAUDE.md` ; rendu de
`~/.config/opencode/opencode.jsonc` (ancienne version en `.bak`) ; serveur MCP `mempalace`
pour Claude Code.

## Étape 6 — Finir ce que le script ne fait pas

1. **Accès au vault depuis Claude Code** : ajoute le chemin du vault à
   `permissions.additionalDirectories` dans `~/.claude/settings.json`. Lis le fichier,
   fusionne (ne remplace pas : il contient le câblage GSD), réécris en JSON valide.
2. **Accès au vault depuis OpenCode** : le vault est hors projet ; OpenCode demandera la
   permission au premier accès. Si je veux l'autoriser en permanence, propose d'ajouter la
   règle `external_directory` dans `opencode.jsonc` en vérifiant d'abord la syntaxe dans la
   doc de la version installée (`opencode --version`).
3. **Indexer le vault dans MemPalace** (optionnel, demande) : `mempalace mine "<vault>"`
   avec `MEMPALACE_PALACE_PATH` pointé sur le palace. Sur un poste client avec palace client,
   n'indexe pas le vault perso sans accord explicite.
4. **Fournisseurs de modèles** : rappelle-moi les connexions à faire moi-même, sans jamais
   saisir de clé : `opencode` → `/connect` → GitHub Copilot (et le fournisseur du client si
   besoin) ; `claude` → connexion avec ma licence.

## Étape 7 — Vérifier et résumer

Vérifie : `~/.agentic/local.md` lisible et correct ; `~/.claude/skills/obsidian-vault/SKILL.md`
résolu ; `opencode.jsonc` est du JSON valide une fois les commentaires retirés ;
`claude mcp get mempalace` (si palace). Résume en 4–5 lignes : profil, vault, palace, ce
qui reste à faire de mon côté (ouvrir un nouveau terminal, `/connect`).

## Règles

- Ne saisis, n'affiche et n'écris **jamais** de clé API, jeton ou mot de passe.
- N'écris rien de propre au poste dans le dépôt toolbox (il est public).
- Ne supprime aucun fichier existant : le script sauvegarde en `.bak` ; signale ce qui a été
  remplacé.
- Réexécuter ce skill doit être sans danger : il met à jour, il ne duplique pas.

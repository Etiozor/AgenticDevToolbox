# Registre MCP

Une seule déclaration par serveur, dans [`servers.json`](servers.json). `scripts/install.*`
la traduit pour chaque harnais :

| Harnais | Fichier écrit | Comment |
|---|---|---|
| OpenCode | `~/.config/opencode/opencode.jsonc` (bloc `mcp`) | régénéré entièrement (ancienne version en `.bak`) |
| Claude Code | portée *user* | via `claude mcp add` / `add-json` |
| Copilot CLI + harnais Copilot de VS Code | `~/.copilot/mcp-config.json` (`mcpServers`) | **fusion** : tes serveurs ajoutés à la main sont conservés |

Les serveurs gérés sont notés dans `~/.agentic/state.json` : un serveur retiré du registre
(ou exclu par le profil) est retiré des harnais à l'installation suivante, sans toucher aux
autres.

## Format

```json
{
  "servers": {
    "nom": {
      "description": "À quoi il sert.",
      "command": "mempalace-mcp --stdio",
      "env": { "CLE": "{{VALEUR_INSTALL}}", "TOKEN": "${MON_TOKEN}" },
      "requires": ["palace"],
      "profiles": ["*"],
      "os": ["windows", "linux", "macos"],
      "targets": ["opencode", "claude", "copilot"],
      "enabled": true
    },
    "distant": { "url": "https://exemple/mcp", "headers": { "Authorization": "Bearer ${MON_TOKEN}" } }
  }
}
```

- **`command`** (local, stdio) *ou* **`url`** (distant, HTTP) — exactement l'un des deux.
  `command` : chaîne (découpée sur les espaces) ou tableau (si un argument contient un espace).
- **`env`** (local) / **`headers`** (distant) : valeurs avec jetons.
- **`requires`** : `palace`, `vault`, `env:NOM` (variable non vide), `cmd:NOM` (commande
  présente dans le PATH). Le serveur est ignoré si une condition manque.
- **`profiles`** : `*` (défaut), `perso`, `client` (tout profil sauf perso), un nom de
  profil, ou une exclusion `!nom` / `!client`.
- **`os`**, **`targets`** : restreignent l'OS et les harnais (défaut : tous).
- **`enabled: false`** : coupe le serveur. Dans une couche de profil ou d'overlay,
  `{ "enabled": false }` seul désactive un serveur du socle sans le redéfinir.

## Jetons

| Jeton | Résolu | Usage |
|---|---|---|
| `{{NOM}}` | **à l'installation**, depuis le contexte (`AGENTIC_HOME`, `AGENTIC_TOOLBOX`, `AGENTIC_PROFILE`, `OBSIDIAN_VAULT`, `MEMPALACE_PALACE_PATH`, `MEMPALACE_CMD`) ou l'environnement | chemins, commandes ; jamais de secret |
| `${NOM}` | **au lancement**, par le harnais (OpenCode le reçoit en `{env:NOM}`) | **secrets** : la valeur reste dans ton environnement, jamais dans un fichier |

Pour un secret, définis la variable dans ton profil shell ou tes variables utilisateur
Windows, **hors du dépôt**. Le lint (`python scripts/lib/agentic.py lint .`) refuse ce qui
ressemble à un jeton en clair.

> À vérifier sur ta version : l'expansion `${NOM}` est documentée pour les `.mcp.json` de
> Claude Code ; pour la portée *user*, si un serveur distant authentifié échoue dans Claude
> Code seulement, regarde ce qu'il a reçu avec `claude mcp get <nom>`.

## Couches

Le registre du socle (`vault/mcp/servers.json`) est fusionné avec celui du profil
(`profiles/<profil>/mcp/servers.json`) puis de l'overlay (`<overlay>/mcp/servers.json`) :
une couche plus haute remplace un serveur du même nom.

## Serveurs du socle

- **`mempalace`** — palace local du poste (`requires: palace`).
- **`mempalace-remote`** — ton palace perso servi en HTTP depuis ton infra, pour retrouver
  ta mémoire sur n'importe lequel de tes postes. Actif seulement en profil `perso` et si
  `MEMPALACE_REMOTE_URL` est défini ; jeton dans `MEMPALACE_REMOTE_TOKEN`. Voir
  [bootstrap § 8](../../docs/bootstrap.md#8-continuité-du-second-cerveau-entre-postes).
- **`microsoft-learn`** — documentation Microsoft officielle (Fabric, Power BI, ADF…), sans clé.
- **`context7`** — documentation à jour des bibliothèques de code.

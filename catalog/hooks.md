# Hooks de cycle de vie

Scripts déclenchés automatiquement par le CLI sur des événements (SessionStart, PreToolUse,
PostToolUse, Stop, PreCompact…). Câblés dans `settings.json`.

---

### Hooks ECC (plugin OpenCode)
- **Source** : [ECC](frameworks.md), plugin `plugins/ecc-hooks.ts`
- **Type** : plugin de hooks (TypeScript) — Prettier, vérification de types, rappels avant push…
- **Compatibilité** : OpenCode 2.x
- **Installation** : **non activés** (profil `opencode`, sans `hooks-runtime`). Pour les activer :
  `node scripts/install-apply.js --target opencode --profile opencode --modules hooks-runtime --enable-hooks`
- **Notes** : les profils se règlent avec `ECC_HOOK_PROFILE` (`minimal`, `standard`, `strict`)
  et `ECC_DISABLED_HOOKS`.

---

### Hooks ponytail
- **Source** : plugin [ponytail](frameworks.md)
- **Type** : hooks (harness-only — aucun coût de contexte modèle)
- **Compatibilité** : agnostique (via plugin)
- **Installation** : `claude plugin install ponytail@ponytail`
- **À quoi ça sert** : `SessionStart`, `SubagentStart`, `UserPromptSubmit` — injectent
  automatiquement le ruleset « lazy dev » au bon moment.

---

### Hooks d'auto-save MemPalace
- **Source** : [MemPalace](mcp-servers.md) (`github.com/MemPalace/mempalace`)
- **Type** : hooks de rétention périodique
- **Compatibilité** : agnostique — Claude Code, Codex CLI, Cursor
- **Installation** : fournis avec MemPalace (`uv tool install mempalace`)
- **À quoi ça sert** : sauvegardent périodiquement la conversation dans le palace mémoire.

---

<!-- Gabarit (pour un hook fait main, à mettre au coffre) :
### Nom
- **Événement** : SessionStart | PreToolUse | PostToolUse | …
- **Type** : hook (langage)
- **Compatibilité** :
- **À quoi ça sert** :
- **Notes** :
-->

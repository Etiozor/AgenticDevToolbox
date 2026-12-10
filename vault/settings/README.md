# Settings portables

Configs réutilisables, **débarrassées des chemins machine et des secrets**.

## Contenu

- **`claude-code.preferences.json`** — mes préférences Claude Code (model, effort, thème,
  TUI, permissions). Extrait portable de `~/.claude/settings.json`.
- **`opencode.template.jsonc`** — modèle de config globale OpenCode. Rendu par
  `scripts/install.*` vers `~/.config/opencode/opencode.jsonc` : `__INSTRUCTIONS__` reçoit
  les fichiers d'instructions des couches actives, `__MCP__` les serveurs retenus depuis
  [`../mcp/servers.json`](../mcp/README.md). Aucun fournisseur ni clé : les connexions se
  font par `/connect`.

## Comment réappliquer

Ne **pas** écraser bêtement `~/.claude/settings.json` : il peut contenir des réglages propres
au poste (hooks MemPalace avec chemins absolus, plugins, `additionalDirectories`). À la place,
fusionne les clés de `claude-code.preferences.json` (model, effortLevel, theme, tui,
permissions) dans le `settings.json` existant.

Détails : [`docs/bootstrap.md`](../../docs/bootstrap.md).

# Instructions globales Claude Code
# Installé dans ~/.claude/CLAUDE.md (bloc géré) par scripts/install.*.
# Le contenu réel est dans AGENTS.md (agnostique) ; ce fichier ne garde que ce qui est
# propre à Claude Code.

@~/.agentic/instructions/AGENTS.md
@~/.agentic/local.md

# graphify
- **graphify** (`~/.claude/skills/graphify/SKILL.md`) - any input to knowledge graph. Trigger: `/graphify`
When the user types `/graphify`, invoke the Skill tool with `skill: "graphify"` before doing anything else.

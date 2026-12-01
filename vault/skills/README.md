# skills (coffre)

Skills **écrits à la main**, au format standard Agent Skills (`<nom>/SKILL.md` avec
frontmatter `name` + `description`). `scripts/install.*` crée un lien par skill dans
`~/.claude/skills/`, emplacement lu par Claude Code, OpenCode et Copilot (VS Code).
Ce qui s'installe via un framework/marketplace va au [catalogue](../../catalog/), pas ici.

| Skill | Rôle |
|---|---|
| [init-nouveau-pc](init-nouveau-pc/SKILL.md) | Initialise un poste : demande vault Obsidian, palace MemPalace, profil, puis installe |
| [obsidian-vault](obsidian-vault/SKILL.md) | Mode d'emploi du vault Obsidian (LLM Wiki) : interroger, ingérer, consigner, lint |
| [powerbi-audit](powerbi-audit/SKILL.md) | Audit d'un modèle sémantique Power BI |
| [powerbi-documentation](powerbi-documentation/SKILL.md) | Documentation d'un modèle sémantique |
| [doc-converter](doc-converter/SKILL.md) | Conversion docx/xlsx → Markdown |
| [git-commit](git-commit/SKILL.md) | Commits Conventional Commits |
| [pr-description](pr-description/SKILL.md) | Description de PR |

Après l'ajout d'un skill : relancer `scripts/install.*` pour créer son lien.

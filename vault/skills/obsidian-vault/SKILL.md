---
name: obsidian-vault
description: "Mode d'emploi de mon second cerveau, le vault Obsidian tenu selon la méthode LLM Wiki de Karpathy. À charger avant toute lecture ou écriture dans le vault : répondre à une question sur mes projets, méthodes, conventions ou décisions passées ; ingérer une source ; consigner les décisions d'une session ; faire un lint du wiki. Déclencheurs : vault, Obsidian, second cerveau, wiki, « note ça », « ingère », « qu'est-ce que je sais sur »."
---

# Vault Obsidian — mode d'emploi

## 1. Trouver le vault

Le chemin n'est jamais codé en dur. Dans l'ordre :

1. Variable d'environnement `OBSIDIAN_VAULT`.
2. Ligne `Vault Obsidian` de `~/.agentic/local.md`.
3. Sinon : le poste n'est pas initialisé → propose le skill `init-nouveau-pc` et arrête-toi.

Un vault valide contient un dossier `.obsidian/`. Si le harnais refuse l'accès à ce dossier
(hors du répertoire de travail), dis-le et indique le réglage à faire (Claude Code :
`permissions.additionalDirectories` ; OpenCode : permission `external_directory`).

## 2. Le schéma du vault a le dernier mot

À la racine du vault, cherche un fichier de schéma : `AGENTS.md`, `CLAUDE.md`, `SCHEMA.md`
ou `README.md`. **S'il existe, lis-le d'abord : ses conventions remplacent celles de ce
skill.** Ce skill décrit la structure par défaut de la méthode, pas forcément l'état exact
de ce vault. Si tu constates un écart (dossier absent, autre nommage), suis le vault réel
et signale-le une fois.

## 3. Principe : un wiki compilé (ETL), pas un RAG

Le vault est un **wiki compilé** : les sources brutes sont digérées une fois, à
l'ingestion, en pages Markdown interconnectées. Obsidian est l'IDE, le LLM le programmeur,
le wiki la codebase. Pour répondre, on lit l'index puis les pages ciblées ; pas de
recherche vectorielle. (La recherche verbatim, c'est le rôle de MemPalace.)

Structure par défaut :

```
<vault>/
├── AGENTS.md / CLAUDE.md   # schéma : conventions, types de pages, règles (prioritaire)
├── index.md                # catalogue de toutes les pages wiki, 1 ligne chacune, par thème
├── log.md                  # journal chronologique, en ajout seul
├── raw/                    # sources brutes IMMUABLES (articles, exports, notes de réunion)
│   └── assets/             # images, PDF joints
└── wiki/                   # pages maintenues par le LLM
    ├── concepts/           # notions, patterns (ex. pattern DAX, méthode d'audit)
    ├── projets/            # un fichier par projet / mandat
    ├── decisions/          # décisions d'architecture et leur justification
    └── sources/            # une fiche de synthèse par source ingérée
```

Conventions :

- Liens internes en **wikilinks** `[[Nom de page]]`, jamais en chemin relatif.
- Frontmatter YAML en tête de page : `type`, `tags`, `sources` (liens vers `raw/` ou
  fiches `sources/`), `updated` (AAAA-MM-JJ).
- Une page = un sujet. Titre de fichier = titre de la page, lisible par un humain.
- `raw/` ne se modifie **jamais** : on y ajoute seulement.

## 4. Opérations

### Interroger (« qu'est-ce que je sais sur X ? »)
1. Lis `index.md`, repère les pages pertinentes, puis lis-les (suis les wikilinks utiles).
2. Réponds en citant les pages `[[...]]` sur lesquelles tu t'appuies.
3. Si le vault ne couvre pas la question, dis-le clairement avant de compléter par tes
   connaissances générales (en les distinguant).
4. Si la réponse a de la valeur durable, propose de l'enregistrer comme page.

### Ingérer une source
1. Copie la source dans `raw/` (nom daté `AAAA-MM-JJ-titre.ext`) si elle n'y est pas.
2. Crée la fiche `wiki/sources/<titre>.md` : résumé, points clés, lien vers `raw/`.
3. Mets à jour ou crée les pages concepts/projets touchées. Une source touche souvent
   plusieurs pages : mieux vaut enrichir une page existante qu'en créer une doublon.
4. Signale les **contradictions** avec l'existant dans la page concernée (`> [!warning]`)
   plutôt que d'écraser.
5. Mets à jour `index.md` et ajoute une entrée à `log.md` :
   `## [AAAA-MM-JJ] ingest | <titre>` + 1–3 lignes sur ce qui a changé.

### Consigner une session de travail
Quand je le demande (« note ça », « mets ça dans le vault ») : distille, ne transcris pas.
Décisions prises et leur pourquoi, patterns retenus, pièges rencontrés → page
`decisions/` ou section de la page projet. Puis `index.md` et `log.md`.

### Lint (sur demande)
Pages orphelines (aucun lien entrant), liens cassés, pages absentes de l'index,
contradictions non signalées, pages dont `updated` est ancien sur un sujet mouvant,
doublons. Produis un rapport et propose les corrections ; n'applique qu'après accord.

## 5. Règles d'écriture

- Modifications ciblées : jamais de réécriture massive d'une page ou de l'index sans accord.
- Ne supprime ni ne renomme de page sans accord (les wikilinks casseraient).
- Si le vault est un dépôt Git, ne fais pas de commit sauf si je le demande.
- **Confidentialité** : profil client actif (`AGENTIC_PROFILE` ≠ `perso`) → rien de
  propre au client dans le vault perso. Seul le générique, anonymisé, peut y aller.
  En cas de doute, demande.
- Aucun secret dans le vault (clés, jetons, chaînes de connexion, mots de passe).

## 6. Vault et MemPalace

| | Vault Obsidian | MemPalace |
|---|---|---|
| Rôle | savoir consolidé | journal verbatim |
| Synthèse | à l'ingestion (ETL) | à la requête (ELT) |
| Recherche | index + wikilinks | sémantique (MCP `mempalace`) |
| Lecture humaine | oui | non |

Retrouver ce qui a été dit ou fait → MemPalace. Ce que je sais → vault. Une trouvaille
durable dans MemPalace se distille dans le vault (opération « consigner »), sur demande.
Le palace peut aussi indexer le vault (`mempalace mine "$OBSIDIAN_VAULT"`) : l'index est
alors un cache reconstructible, la vérité reste le Markdown.

---
name: update-deps
description: >-
  Mettre à jour les dépendances d'un ou plusieurs projets (JS/TS, workspaces, wiki, Go,
  sous-modules) en parallèle via sous-agents, vérifier lint/tests/builds, puis faire un bump
  patch, tag annoté et push. À utiliser quand l'utilisateur demande un coup d'update de packages
  sur un ou plusieurs dépôts (notamment dans ~/Developer/Projects).
---

# Mise à jour de packages & Release Patch (multi-projets)

Objectif : mettre à jour proprement toutes les dépendances d'un ou plusieurs projets (y compris workspaces, `wiki/`, backend Go et sous-modules), valider chaque projet par ses checks/tests/builds, puis (si demandé) commiter, bumper en patch, taguer et pousser.

## 0. Cartographier chaque projet (avant de déléguer)

Pour chaque projet ciblé (par défaut dans `~/Developer/PROJECTS` — insensible à la casse sur macOS `~/Developer/Projects` — ou résolu via `t3_project_list`) :

1. **État Git & tags distants** :
   - `git status -sb` et `git rev-parse HEAD` vs `git ls-remote origin refs/heads/main` (vérifier que `main` est synchro).
   - Lister les derniers tags distants (`git ls-remote --tags origin`) pour déterminer la prochaine version patch (`vX.Y.Z` → `vX.Y.(Z+1)`).
   - Repérer les fichiers non suivis locaux (ex. `wiki/AGENTS.md`, `db.sqlite*`, `.env`) afin de ne **jamais** les supprimer ni les stager.
2. **Manifestes, workspaces, wiki & sous-modules** :
   - Vérifier `.gitmodules` et `git submodule status`.
   - Chercher jusqu'à profondeur 3 (hors `node_modules`, `.git`, `.next`, `.output`, `dist`, `build`) tous les manifestes : `package.json`, `bun.lock`, `pnpm-lock.yaml`, `package-lock.json`, `go.mod`, `Cargo.toml`, `pyproject.toml`.
   - Ne **jamais** toucher aux dépôts frères (`trackedFolders` ou dossiers voisins hors repo) sauf demande explicite.
3. **Conventions du dépôt** :
   - Lire `AGENTS.md`, `justfile`, `package.json` (scripts) et `.github/workflows/release.*` (ou exécuter `~/.agents/skills/commit-release/scripts/release-info.py` si présent).
   - Identifier :
     - les commandes exactes de format, lint, typecheck, test et build (avec leurs flags spéciaux, ex. `NODE_ENV=production bun run build`) ;
     - la **source de version** lue par la release (`package.json`, `cmd/<app>/main.go` `const Version`, `Cargo.toml`, etc.) ;
     - le style des commits de bump dans `git log -n 10 --oneline` (`bump version`, `chore: bump X.Y.Z`, `chore(release): vX.Y.Z`).

## 1. Orchestration : parallèle sur plusieurs projets

- **Un seul projet** : exécuter directement la procédure de la section 2.
- **Plusieurs projets** (ou demande explicite de sous-agents) :
  1. Appeler `orchestrator_capabilities` une fois si non fait dans le thread.
  2. Lancer **1 sous-agent par projet en parallèle** via `delegate_task` (`mode: "async"`, `isolation: "shared"`), en déléguant un plan détaillé spécifique à chaque dépôt à un modèle rapide/économique (ex. `providerInstanceId: "opencode"`, `model: "opencode-go/glm-5.3-flash"` avec `options: { variant: "high" }`, ou `opencode-go/deepseek-v4.1-flash`).
  3. **Important pour les tâches locales hors projet courant** : omettre `target.projectId` et indiquer explicitement dans le prompt du sous-agent de travailler dans le chemin absolu du dépôt (`cd /Users/.../PROJECTS/<projet>` + chemins absolus).
  4. **Ne pas poller** les sous-agents (`task_status` / `sleep`) : terminer le tour et attendre les notifications de complétion. Mentionner chaque thread enfant par son `link` verbatim.

## 2. Procédure par projet (plan transmis au sous-agent)

### A. Préparation Git & sous-modules
- Se placer dans le dépôt, vérifier `git status` et faire `git fetch --tags`.
- Si `.gitmodules` existe : mettre à jour/vérifier les sous-modules selon le contexte et inclure leurs manifestes si applicable.

### B. Mise à jour des dépendances par écosystème
- **JS/TS (Bun / pnpm / npm)** :
  - Toujours utiliser le gestionnaire du projet (`bun` si `bun.lock`, jamais npm/pnpm à sa place).
  - Lancer `bun outdated` (ou `bun outdated -r` si workspaces).
  - Mettre à jour **tous** les workspaces (racine, `web/`, `wiki/`, etc.) : `bun update` / `bun update --latest --recursive` selon la politique ci-dessous.
  - **Garde-fous (surtout sur un bump patch)** :
    - Éviter les sauts de versions majeures risqués (ex. framework HTTP/meta-framework majeur) ou les mineures `0.x` destructrices (ex. reformat massif d'un formateur) sauf si trivial et vérifié ; documenter chaque package volontairement écarté et la raison.
    - Préserver les pins intentionnels (ex. `nitro` beta/rc lié à TanStack Start) et la cohérence des familles de packages :
      - `@tanstack/*` alignés entre eux ;
      - `fumadocs-core` et `fumadocs-ui` alignés (y compris les alias `npm:@fumadocs/base-ui@<version>`) ;
      - `typescript` compatible avec les peerDependencies du tooling (ex. `@astrojs/check` requiert TS `^5 || ^6`).
    - Codegen (`orval`, `sqlc`, `openapi-gen`) : régénérer uniquement si nécessaire et si l'entrée est disponible localement ; vérifier le diff.
- **Go (`go.mod` / `go.sum`)** :
  - Exécuter `go get -u ./... && go mod tidy` (ou `just update`).
  - Vérifier `go build ./...`, `go vet ./...`, `go test ./...` et `just lint` (`golangci-lint`).
- **Autres écosystèmes (Cargo, Python, etc.)** : appliquer l'équivalent natif (`cargo update`, `uv lock --upgrade`, etc.) suivi des checks/tests.

### C. Vérifications obligatoires (toutes doivent passer)
Adapter selon `AGENTS.md` / `justfile` / `package.json` du dépôt :
- **Format & Lint / Typecheck** : ex. `bun run check`, `bun run web:format`, `bun run web:lint`, `bun run --filter web typecheck`, `(cd wiki && bun run types:check)`, `just lint`, `go vet ./...`.
- **Tests** : ex. `bun test`, `go test ./...`.
- **Builds de production** : ex. `bun run build` (ou `NODE_ENV=production bun run build`), `bun run web:build`, `bun run wiki:build`, `go build ./...`.
- Corriger proprement tout breaking change mineur (types, lint, API) en respectant `AGENTS.md`, puis relancer les checks jusqu'au vert.
- Supprimer tout binaire ou artefact temporaire non ignoré créé pendant les vérifications.

### D. Commit, Bump Patch, Tag et Push (si demandé)
1. **Staging strict** : ne **jamais** faire `git add -A`. Stager explicitement uniquement les manifestes, lockfiles et fixes source (jamais `db.sqlite*`, `.env`, `.output/`, `dist/`, ni les fichiers non suivis préexistants comme `wiki/AGENTS.md`).
2. **Commit 1 (dépendances)** : `git commit -m "chore(deps): update packages"` (ou préciser les scopes, ex. `chore(deps): update Go, web, and wiki packages`).
3. **Bump patch** :
   - Incrémenter la version patch (`X.Y.Z` → `X.Y.(Z+1)`) uniquement dans la source de version principale du projet (`package.json`, `cmd/<app>/main.go`, etc. — ne pas bumper les sous-packages comme `wiki/package.json` sauf demande).
   - **Commit 2 (bump)** en suivant la convention du repo (`bump version`, `chore: bump X.Y.Z`, ou `chore(release): vX.Y.Z`).
4. **Tag annoté & push** :
   - Vérifier que le tag `vX.Y.Z` n'existe pas déjà (`git tag -l` / `git ls-remote --tags origin`).
   - Créer le tag annoté : `git tag -a vX.Y.Z -m "Version vX.Y.Z"`.
   - Pousser explicitement branche + tag : `git push origin main vX.Y.Z` (jamais `--force`, jamais `git push --tags`).

## 3. Vérification finale & Rapport

Une fois tous les sous-agents terminés :

1. Exécuter une passe de contrôle lecture seule sur chaque dépôt :
   - `git status -sb` (vérifier l'état propre et l'absence d'artefacts) ;
   - `git log -n 3 --oneline --decorate` ;
   - `git ls-remote origin refs/heads/main refs/tags/vX.Y.Z`.
2. Présenter un récapitulatif concis par projet :
   - lien verbatim du sous-agent (si délégué) ;
   - version (`vX.Y.Z` → `vX.Y.(Z+1)`) ;
   - principaux packages mis à jour (par workspace / backend / wiki / sous-module) ;
   - packages volontairement écartés ou contraints + raison ;
   - résultats des checks, tests et builds ;
   - SHAs des commits et confirmation du push branche + tag.

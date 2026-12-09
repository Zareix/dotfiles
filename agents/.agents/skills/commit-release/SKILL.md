---
name: Commit & Release
description: Commiter proprement en Conventional Commits, bumper la version de l'app si nécessaire, puis pousser la branche et le tag seulement quand la release GitHub Actions se déclenche sur tag.
---

# Commit & Release

Objectif : un historique lisible, une version cohérente, un push sans surprise.

## 0. Reconnaître le terrain

- Lancer `scripts/release-info.py` (depuis la racine du repo) — ou `python3 scripts/release-info.py`. Il donne : sources de version, dernier tag, workflows GitHub Actions, la source lue par la release et s'ils partent sur `push` de tag ou de branche (`TAG_PUSH=yes|no`).
- Si `warnings:` signale une source lue par la release mais absente (fichier déplacé), le dire avant de tagger : la release échouera.
- Lire `git log --oneline -20` pour la langue, la casse et les scopes déjà utilisés.
- Si la branche est protégée (push direct refusé), le dire et s'arrêter au lieu de contourner.

## 1. Lire le diff, découper en commits

- `git status --short`, `git diff`, `git diff --cached`.
- Un commit = une intention. Regrouper par intention, pas par fichier.
- Committer tous les changements liés à la demande. Laisser de côté (et signaler) ce qui est sans rapport.
- Jamais de secrets (`.env`, clés), d'artefacts de build ni de fichiers ignorés ajoutés de force. Ajouter les chemins explicitement, pas de `git add -A` aveugle.
- Si le découpage est ambigu, proposer en une ligne puis appliquer le plus lisible.

## 2. Messages

Format : `type(scope): sujet`

- Types : `feat`, `fix`, `perf`, `refactor`, `docs`, `test`, `build`, `ci`, `chore`, `style`, `revert`.
- Sujet impératif, minuscule, sans point final, ≤ 72 caractères au total.
- `scope` seulement s'il est évident et déjà utilisé dans le repo.
- Corps (2 lignes plus bas) uniquement si le *pourquoi* n'est pas visible dans le diff.
- Breaking change : `!` après le type/scope (`feat(api)!: ...`) ou footer `BREAKING CHANGE: ...`.
- Référencer une issue avec `Refs #123` si le contexte le donne.
- Langue des messages = celle de l'historique, sinon français.

Exemples :

```
feat(auth): ajoute la connexion par passkey
fix(cart): évite le double débit au retry
refactor: extrait le calcul de TVA
chore(release): v1.4.0
```

## 3. Bump de version — seulement si nécessaire

Décider d'après les commits produits et le dernier tag :

| Changement | Bump |
| --- | --- |
| `BREAKING CHANGE` / `!` | major (minor si version 0.x) |
| `feat` | minor |
| `fix`, `perf`, `revert` | patch |
| `docs`, `test`, `ci`, `build`, `chore`, `style`, `refactor` sans changement de comportement | aucun |

- Pas de bump si rien ne change pour l'utilisateur. Le dire en une ligne, passer au push.
- L'utilisateur demande explicitement une release : au minimum patch.
- Mettre à jour **la source que la release lit** (`release_version_source`), plus toute autre source qui porte la même version d'app pour rester synchrone. Ignorer les versions des packages voisins d'un monorepo (`wiki/package.json`, libs…).
  - Go : la version est souvent une constante, ex. `const Version = "1.3.1"` dans `cmd/<app>/main.go` — éditer la ligne, pas de lockfile.
  - npm : `npm version <v> --no-git-tag-version --allow-same-version` (met aussi `package-lock.json` à jour). pnpm/yarn : équivalent natif.
  - Cargo : `cargo set-version` si cargo-edit est installé, sinon `Cargo.toml` + `Cargo.lock`. En workspace, la version vit dans `[workspace.package]` (les membres en `version.workspace = true` en héritent) ; un membre à version littérale est une source distincte, que le script liste.
  - Sinon éditer le manifeste ; bumper aussi le lockfile s'il duplique la version.
- Release pilotée par le tag seul (`version_source: tag (github.ref_name)`, aucune version en fichier) : aucun bump, le tag fait foi.
- Ne pas toucher aux build numbers (Expo `buildNumber`/`versionCode`, etc.) sans demande.
- Commit de bump séparé, après les commits fonctionnels, au format de l'historique : `chore(release): vX.Y.Z` ou `chore: bump X` (`git log --grep='bump'`).

## 4. Tag — uniquement si la release part du tag

- Seulement si `TAG_PUSH=yes` : un workflow de release se déclenche sur `push` de **tag**.
- Si la release part d'un `push` de branche (ou qu'aucun workflow de release n'existe) : pas de tag. Le dire en une ligne.
- Format : suivre les tags existants (`git tag --sort=-creatordate | head`), préfixe `tag_prefix` du script. Le tag doit porter la même version que la source bumpée.
- Vérifier que le tag n'existe pas (`git tag -l "vX.Y.Z"`). S'il existe, ne pas l'écraser : bump suivant ou demander.
- `git tag -a vX.Y.Z -m "vX.Y.Z"` sur le commit de bump.

## 5. Push

- `git push` (avec `-u origin HEAD` si pas d'upstream).
- Puis, si tag créé : `git push origin vX.Y.Z`.
- Jamais `git push --tags`, jamais `--force`, jamais `--no-verify`.
- Push refusé (non-fast-forward) : rebase sur le distant, résoudre les conflits ; demander avant toute réécriture.

## 6. Rapport final

En quelques lignes :

- commits créés (hash + sujet) ;
- version : `ancienne → nouvelle`, ou « pas de bump » + raison ;
- tag : poussé, ou non + raison (`TAG_PUSH=no`) ;
- ce qui reste non commité, le cas échéant.

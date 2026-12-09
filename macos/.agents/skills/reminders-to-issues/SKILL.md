---
name: reminders-to-issues
description: >-
  Importer et créer des issues GitHub depuis les rappels Apple Reminders (catégorie Dev/<Projet>).
  À utiliser quand l'utilisateur demande de charger, importer, synchroniser ou transformer ses
  Apple Reminders en issues GitHub pour le dépôt courant ou un projet précis.
---

# Reminders → GitHub Issues

Objectif : transformer les rappels rapides pris dans Apple Reminders (`Dev/<Projet>`) en issues GitHub claires, structurées et fidèles aux conventions du dépôt, en posant des questions dès qu'un rappel manque de précision.

> **Important (macOS)** : toujours utiliser le script helper [`scripts/reminders.sh`](./scripts/reminders.sh) (qui passe par EventKit). Ne pas utiliser AppleScript (`osascript`), car Reminders n'y expose pas les listes rangées dans le groupe `Dev`.

## 0. Identifier le dépôt et la liste Reminders

Script helper : `~/.agents/skills/reminders-to-issues/scripts/reminders.sh`

- **Dépôt GitHub cible** : par défaut le dépôt courant (`gh repo view --json nameWithOwner,name`). Si hors dépôt git ou si l'utilisateur cible un autre projet, identifier ou demander le repo `owner/repo`.
- **Liste Reminders** : les listes projet sont rangées dans la catégorie `Dev` (ex. `Dev/Our Home` pour le repo `our-home`).
  - Lancer `~/.agents/skills/reminders-to-issues/scripts/reminders.sh match "<nom-du-repo>"` (correspondance insensible à la casse, aux accents, espaces, tirets et underscores).
  - Si aucune correspondance exacte (ex. `dashed` ↔ `Dashboard`) ou plusieurs candidats : lancer `~/.agents/skills/reminders-to-issues/scripts/reminders.sh lists` et demander à l'utilisateur quelle liste choisir.
- **Récupérer les rappels ouverts** :
  ```bash
  ~/.agents/skills/reminders-to-issues/scripts/reminders.sh fetch "<nom-ou-id-de-la-liste>"
  ```
- Si la liste ne contient aucun rappel ouvert, le signaler en une ligne et s'arrêter.

## 1. Reconnaître les conventions du dépôt et éviter les doublons

Lancer en parallèle :

- `gh issue list --state all --limit 20 --json number,title,labels,state,body` pour adopter les conventions du dépôt :
  - langue (français par défaut si aucun historique) ;
  - format du titre (ex. préfixes `[Module] ...` si le repo en utilise) ;
  - structure du corps (ex. `## Contexte`, `## Pistes fonctionnelles`, etc.).
- `gh label list --limit 50` pour n'utiliser que des labels existants (ne pas créer de nouveaux labels sans demande).

Repérer les doublons potentiels : si un rappel correspond déjà à une issue ouverte/fermée ou contient déjà une URL d'issue GitHub dans `url`/`notes`, le signaler au lieu de recréer l'issue.

## 2. Analyser les rappels et poser des questions si ce n'est pas assez clair

Pour chaque rappel (`title`, `notes`, `url`, `priority`, `dueDate`) :

1. **Vérifier le codebase** (si on est dans le dépôt du projet) :
   - **Bug** (ex. *« Sur mobile safari : taper sur l'input chat zoom — Je crois c'est du à une taille trop faible à vérifier »*) : vérifier dans le code le composant ou style concerné pour confirmer l'hypothèse et citer les fichiers pertinents dans l'issue, sans rien inventer.
   - **Feature** (ex. *« Sur l'app mobile : ajouter l'assistant formation »*) : inspecter ce qui existe déjà (ex. version web, endpoints API, écrans mobiles) afin de ne pas poser de questions dont la réponse est déjà dans le code.
2. **Poser des questions dès qu'un point est flou ou ambigu** :
   - Ne **jamais deviner** le périmètre fonctionnel, l'emplacement UI, les cas limites ou le comportement attendu quand le rappel est trop court ou vague.
   - Regrouper toutes les questions en une seule passe concise, classées par rappel, avec une option recommandée quand c'est utile.
   - Si un rappel couvre manifestement plusieurs sujets indépendants, proposer de le découper en plusieurs issues.

## 3. Valider avant de créer

Avant d'appeler `gh issue create`, présenter un récapitulatif compact :

- Pour chaque rappel **prêt** : rappel source → titre proposé, labels choisis, résumé du corps (contexte + pistes fonctionnelles/techniques).
- Pour chaque rappel **flou** : les questions précises à trancher.
- Pour chaque rappel **doublon / ignoré** : la raison (ex. déjà couvert par `#12`).

Attendre les réponses et la validation de l'utilisateur avant de créer les issues (on peut toutefois créer directement les issues déjà claires et validées si l'utilisateur le demande).

## 4. Créer les issues et mettre à jour Apple Reminders

Pour chaque issue validée :

1. Créer l'issue via `gh issue create` (avec `--title`, `--body-file -` et `--label` si applicable, plus `-R owner/repo` si hors dépôt courant).
2. Une fois l'issue créée avec succès, marquer le rappel comme terminé et enregistrer l'URL de l'issue dans Reminders pour garder la trace :
   ```bash
   ~/.agents/skills/reminders-to-issues/scripts/reminders.sh complete "<reminder-id>" --url "<issue-url>"
   ```
   - Ne jamais cocher un rappel si la création de l'issue a échoué ou a été annulée.
   - Si l'utilisateur demande de garder les rappels ouverts, ajouter `--keep-open` (enregistre seulement le lien) ou ne pas modifier Reminders.

## 5. Rapport final

En quelques lignes :

- issues créées (`#numéro`, titre, lien, labels) ;
- rappels cochés dans `Dev/<Liste>` (ou laissés ouverts + raison) ;
- rappels ignorés ou en attente de précisions, le cas échéant.

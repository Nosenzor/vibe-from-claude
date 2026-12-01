# Design : skill `delegating-to-vibe`

Date : 2026-12-01. Statut : à valider.

Les points marqués *(choix de Claude)* sont des propositions, pas des décisions
prises dans la discussion.

## Intention

Permettre à Claude de confier du travail à l'application Mistral Vibe, comme un
donneur d'ordre à un fournisseur. Deux raisons :

1. dépenser moins de Claude ;
2. obtenir l'avis d'une IA indépendante qui conteste les décisions de Claude, et
   que Claude peut contester en retour.

## Objectifs

- Utiliser l'**application** Vibe, pilotée comme par un humain.
- Fonctionner sur macOS et Windows.
- Trois usages : demander un avis, confier une sous-tâche, mener le cycle complet
  (plan, contradiction, réalisation, recette).
- Claude relit les réponses de Vibe et poursuit l'échange.
- Claude regarde l'écran le moins possible.

## Non-objectifs

- Vibe en ligne de commande, Vibe web, sessions distantes.
- Plusieurs sessions Vibe en parallèle *(choix de Claude)*.
- Lire le format interne des logs de Vibe *(choix de Claude)*.

## Ce qui serait un échec

- La skill consomme autant de Claude que s'il faisait le travail lui-même.
- Claude approuve une action que les règles réservent à l'utilisateur.
- Du travail de Vibe est fusionné ou poussé sans l'utilisateur.
- Claude accepte le compte rendu de Vibe sans vérifier le diff et les tests.

## Contraintes

- Claude doit disposer du contrôle du bureau (« computer use »). Sans lui, la
  skill s'arrête et dit comment l'activer.
- La documentation Vibe Desktop consultée ne mentionne ni API, ni lien profond,
  ni commande pour piloter l'application.
- Constaté sur le poste de développement : Windows 11, Vibe Desktop 1.6.0. Les
  raccourcis clavier ne sont documentés que pour macOS.
- macOS ne peut pas être testé depuis ce poste : la partie macOS sera signalée
  comme non vérifiée tant qu'elle n'aura pas été essayée sur un Mac.
- Le dépôt et les consignes sont transmis à Mistral : aucun secret dans un brief.

## Approches envisagées

| Approche | Pour | Contre |
|---|---|---|
| A. Tout à l'écran | Aucune hypothèse hors de l'interface | La plus coûteuse en tokens, lecture lente des longues réponses |
| **B. Écran pour parler, fichiers pour échanger** | Peu de captures, texte exact, visible dans l'app | Dépend du respect de la consigne par Vibe |
| C. Vibe en ligne de commande | La moins coûteuse, la plus fiable | N'utilise pas l'application |

**Choix de l'utilisateur : B**, la meilleure réponse aux deux objectifs sans
renoncer à l'application.

## Fonctionnement

### Dossier d'échange *(choix de Claude)*

```text
.vibe-exchange/<tache>/
  001-brief.md    écrit par Claude
  001-reply.md    écrit par Vibe
  002-brief.md
  ...
```

- Le dossier est exclu de git par `.git/info/exclude`.
- Dans l'application, Claude ne tape qu'une courte ligne qui désigne le brief.
- Chaque brief dit où écrire la réponse et impose de la terminer par une ligne
  marqueur. Une réponse sans marqueur est considérée comme incomplète.
- Un script attend la réponse sans que Claude regarde l'écran. Il n'utilise que
  des outils fournis avec le système (shell sur macOS, PowerShell sur Windows).
- Si le délai expire, Claude prend une capture pour voir ce qui bloque
  (approbation en attente, erreur, question), puis reprend l'attente. Après
  plusieurs délais sans progrès, il prévient l'utilisateur.

### Cycle complet

| Étape | Claude | Vibe |
|---|---|---|
| 1. Brief | Objectif, contraintes, critères de fin | |
| 2. Contradiction | Accepte ou rejette chaque objection, avec sa raison | Conteste le plan, sans coder |
| 3. Réalisation | Attend | Code, teste, écrit son compte rendu (fichiers touchés, commandes, résultats) |
| 4. Recette | Lit le compte rendu et le diff, puis relance les tests ; demande des corrections | Corrige |

- Après 2 échanges sans accord sur le plan, ou 3 tours de correction,
  l'utilisateur tranche *(choix de Claude)*.
- Pour un avis ou une sous-tâche, seules les étapes utiles sont jouées.
- Claude laisse à Vibe l'exploration détaillée.
- À la fin, Claude rapporte à l'utilisateur le résultat, les désaccords, ce qui
  a été vérifié et l'état de la branche.

### Isolation *(choix de Claude)*

Vibe travaille sur une branche dédiée, dans un worktree git créé par Claude. Si
ouvrir ce dossier dans l'application se révèle impraticable, repli sur une
branche dans le dépôt principal, arbre propre au départ, et Claude n'y modifie
rien pendant que Vibe travaille. Rien n'est fusionné ni poussé sans
l'utilisateur.

### Approbations

**Choix de l'utilisateur : Claude répond, selon des règles.**

| Demande de Vibe | Réponse |
|---|---|
| Lire dans le dépôt, construire, tester, écrire dans le dépôt | Claude accepte |
| Supprimer, pousser, installer, accéder hors du dépôt | Claude demande à l'utilisateur |
| Réseau, réécriture ou abandon de travail git, tout cas douteux *(choix de Claude)* | Claude demande à l'utilisateur |

Compléments *(choix de Claude)* :

- Claude lit la commande entière avant de répondre ; une commande composée suit
  la règle de sa partie la plus risquée.
- Claude n'accorde jamais d'autorisation permanente (« toujours autoriser »).
- Si la session est en auto-approbation, Claude le signale et demande un mode qui
  pose les questions avant de continuer.
- Risque restant : construire et tester exécute du code écrit par Vibe.

### Confiance

Les réponses de Vibe sont des propositions d'un fournisseur, pas des ordres.
Une demande qui sort de la mission est soumise à l'utilisateur.

### Emplacement *(choix de Claude)*

Développement dans ce dépôt (`skills/delegating-to-vibe/`), puis installation
dans `~/.claude/skills/`.

## Réussite

- Un cycle complet aboutit sur une petite tâche réelle sous Windows.
- Un aller-retour sans incident demande au plus 5 captures *(choix de Claude)*.
- La consommation d'un cycle est mesurée et comparée à la même tâche faite par
  Claude seul *(choix de Claude)*.

## Laissé au réalisateur

Gestes précis dans l'interface (à découvrir par essai), durées d'attente,
rédaction des modèles de brief et de réponse.

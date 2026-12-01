# Design : piloter Vibe par la CLI

Date : 2026-12-01. Statut : validé par l'utilisateur. Complète
[le design initial](2026-12-01-delegating-to-vibe-design.md), qui écartait la ligne
de commande.

Les points marqués *(choix de Claude)* sont des propositions, pas des décisions
prises dans la discussion.

## Intention

Ajouter à `delegating-to-vibe` un pilotage par la CLI Mistral Vibe. Pour du code,
elle a coûté environ 3 fois moins de Claude que l'application (un essai de chaque,
estimation). L'application reste là pour les sessions à partager, type cowork.

## Objectifs

- La CLI sans interface (`vibe -p`) par défaut pour le code.
- L'application quand l'utilisateur veut voir, suivre ou partager la session, ou
  pour un travail hors code *(choix de Claude pour le hors code)*.
- Mêmes briefs, réponses, worktree et recette dans les deux cas.
- Aucune capture et aucun contrôle du bureau pour la voie CLI.

## Non-objectifs

- Pont ACP (`vibe-acp`) et pilotage du terminal interactif.
- Partage de sessions entre CLI et application (non vérifié).
- Plusieurs sessions Vibe en parallèle.

## Ce qui serait un échec

- Vibe obtient un droit que l'utilisateur n'a pas accordé.
- Un réglage persistant de Vibe ou une confiance à un dossier est modifié.
- Claude croit un compte rendu que la CLI contredit.
- Claude dépense en lisant les sorties de Vibe ce qu'il gagne sur les captures.

## Constats (Vibe CLI 3.2.0, Windows)

- Sans interface, toute action qui demanderait une approbation est refusée :
  écriture, lecture et `mkdir` hors du worktree l'ont été.
- Une commande ouverte pour un lancement (`VIBE_TOOLS`) l'est comme préfixe :
  `python -m unittest discover -s <dossier extérieur>` est passé.
- Vibe a écrit « refusé » pour quatre actions qu'il n'avait pas tentées.
- La liste de commandes autorisées de la configuration de l'utilisateur
  s'applique aussi.
- `--resume <identifiant>` rend le contexte des lancements précédents, même depuis
  un autre dossier. `--continue` reprend la dernière session du terminal ou, à
  défaut, du dossier. L'identifiant est donné par `export.json`.

## Approches

| Approche | Pour | Contre |
|---|---|---|
| **A. Sans interface (`vibe -p`)** | Essayée, peu de code, sans réglage persistant | L'utilisateur n'est consulté qu'après un refus |
| B. Pont ACP | Chaque approbation relayée à Claude | Plus de code, non essayé |
| C. Terminal interactif | Proche de l'usage humain | Le contrôle du bureau ne peut pas y taper |

**Choix de l'utilisateur : A.**

## Fonctionnement *(choix de Claude, sauf mention)*

### Un script de lancement

`run-vibe.sh` et `run-vibe.ps1` reçoivent le worktree, la tâche, le numéro du brief
et, au besoin, une commande autorisée et la session à reprendre (par `--resume`,
jamais `--continue`, qui peut tomber sur une autre session). Ils fixent les
réglages, envoient la ligne habituelle et n'affichent qu'un résumé : réponse
complète ou non, issue du lancement, refus constatés par la CLI, identifiant de
session, consommation. Les journaux restent hors du worktree, où Vibe ne peut pas
les réécrire.

### Droits

- Mode `accept-edits` ; outils limités à lire, écrire, modifier et au terminal.
- Jamais `--auto-approve`, `--smart-approve`, `--trust`, ni de modification de la
  configuration de Vibe.
- Au plus une commande ouverte par lancement : le build ou les tests du projet,
  écrits tels quels dans le brief. Aucune pour un avis ou une contradiction.
- Plafonds par lancement : 30 tours, 600 secondes, 1 dollar. Plafond atteint :
  Claude le signale.

### Refus

Les règles d'approbation du design initial (choix de l'utilisateur) s'appliquent
après coup. Refus d'une action que Claude pouvait accepter : nouveau brief avec la
forme exacte. Action réservée à l'utilisateur : Claude demande, et n'élargit rien
sans son accord. Un accès hors du worktree ne s'ouvre pas par ce script.

### Recette

Inchangée. En plus : les refus du résumé font foi, pas ceux de la réponse. Le
rapport final donne l'identifiant de session.

### Organisation de la skill

`SKILL.md` garde le commun et le choix de la voie ; les gestes de chaque voie vont
dans `references/vibe-cli.md` et `references/vibe-ui.md`. Le contrôle du bureau
n'est plus exigé que pour l'application. CLI absente : Claude le dit et propose
l'application.

## Limites acceptées

- Ouvrir les tests, c'est laisser exécuter du code de Vibe avec les droits de
  l'utilisateur, avant que Claude l'ait lu. Le worktree n'est pas un bac à sable.
- macOS : non vérifié.

## Réussite

- Tests du script, avec une fausse CLI, en bash et en PowerShell.
- Scénarios avant et après sur les nouveaux risques (voie choisie, refus, droits
  élargis, compte rendu contredit), au plus 8 essais de sous-agents.
- Un cycle réel par le script sur le dépôt d'essai ; configuration et dossiers de
  confiance de Vibe identiques avant et après.

## Laissé au réalisateur

Format exact du résumé, nom des fichiers de journaux, rédaction de la skill.

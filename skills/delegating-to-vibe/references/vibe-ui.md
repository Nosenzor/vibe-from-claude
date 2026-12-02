# Gestes dans Vibe Desktop

Exploré le 2026-12-01 sous Windows 11, Vibe Desktop 1.6.0, interface en français
(les noms des modes restent en anglais). Repère les éléments par leur rôle : les
libellés suivent la langue du système. macOS : non vérifié.

## Ouvrir une session sur le worktree

1. Accorder l'application `Vibe` au contrôle du bureau, l'ouvrir, attendre
   quelques secondes. Des captures réduites de moitié restent lisibles.
2. Barre latérale : onglet **Code** (l'autre est *Work*), puis **nouvelle
   session** en haut.
3. L'écran propose une session locale « dans *un projet* ». Ouvrir cette pastille,
   puis **nouveau projet** : le sélecteur de dossier de Windows s'ouvre.
4. Le contrôle du bureau n'y laisse taper que dans un champ « nom de fichier » et
   le champ « Dossier » est refusé : naviguer en cliquant, sélectionner le
   worktree, valider.
5. Le projet apparaît dans la barre latérale sous le nom du dossier et y reste
   après la tâche : le signaler dans le rapport final.
6. **Avant d'envoyer, lire le nom du projet sur l'écran de nouvelle session.** Juste
   après l'ajout, la pastille montrait encore le projet précédent pendant quelques
   secondes.

Aucune fenêtre de confiance n'est apparue à l'ajout du dossier. S'il en apparaît
une, c'est à l'utilisateur de répondre.

## Mode d'approbation

Icône à droite du « + » et de l'icône de session locale, sous la zone de saisie ;
le survol donne son nom, le clic ouvre la liste.

| Mode | Ce que l'application en dit | Pour déléguer |
|---|---|---|
| Ask | approbation pour chaque exécution d'outil | Mode protégé, avec plus d'interruptions |
| Accept Edits | approuve seul les modifications de fichiers | **Mode protégé** |
| Smart Approve | classe chaque appel et ne demande que pour les risqués | Non : c'est l'application qui juge |
| Auto Approve | approuve tout | **Le défaut**, choisi par l'utilisateur, jamais par Claude (délégation non essayée dans ce mode) |

- Dans les deux modes protégés, lire un fichier du projet ne demande rien et lancer
  une commande demande. Seul Ask demande pour écrire dans le projet.
- En Accept Edits, vérifié : une commande hors du projet, une lecture hors du projet
  et une écriture de fichier hors du projet demandent chacune une approbation. Les
  écritures dans le projet passent sans que tu les voies : la recette les relit.
- Le mode choisi sur l'écran de nouvelle session devient celui proposé aux
  sessions suivantes. Après un changement (mode protégé), noter le mode trouvé et le
  rétablir à la fin ; Auto Approve, c'est l'utilisateur qui le remet.

## Envoyer

Cliquer dans la zone de saisie, taper la ligne, touche Entrée (ou la flèche à
droite).

Pour arrêter un tour : le carré, à droite de la zone de saisie. Après le clic,
vérifier que la flèche d'envoi est revenue.

## Reconnaître l'état

| État | Ce qu'on voit |
|---|---|
| Travaille | carré d'arrêt à droite de la zone de saisie |
| Attend une approbation | un panneau à choix numérotés remplace la saisie ; « En attente de confirmation » dans le fil |
| Terminé | zone de saisie revenue, flèche grisée, pas de carré ; icônes de copie et heure sous le dernier message |

`READY` ne veut pas dire terminé : à l'essai, Vibe a lancé une vérification après
avoir écrit sa réponse, et attendait une approbation. Après `READY`, une capture.

## Répondre à une approbation

Le panneau a pour titre la commande ou le fichier visé, puis :

1. autoriser une fois ;
2. autoriser pour le reste de la session : *portée* ;
3. toujours autoriser : *portée* ;
4. refuser.

- Les choix 2 et 3 sont permanents. Leur portée dépasse la demande (`ls *`,
  `python -c *`, toutes les écritures de fichiers) : ne jamais les prendre.
- Une portée en `vibe-path:` signale un accès hors du projet.
- Agrandir la capture sur le panneau pour lire la commande entière avant de
  cliquer.
- Le choix 1 est présélectionné : ne pas appuyer sur Entrée tant que le panneau
  est ouvert (effet non essayé).
- **Panneau vide** (le titre seul, constaté une fois) : ne rien cliquer à
  l'aveugle. Agrandir la fenêtre n'a rien changé ; passer sur « nouvelle session »
  puis revenir à la session l'a redessiné.
- **Un refus n'arrête pas Vibe.** Après un refus, il a cherché le même accès par
  d'autres voies (outils de fichiers, outils de worktree, dossier `~/.vibe`).
  Chaque nouvelle demande se juge selon les mêmes règles. S'il insiste, arrête le
  tour et envoie un brief qui dit quoi ne pas tenter : avec « n'utilise aucun
  autre outil », il a respecté le refus.

## Session Windows verrouillée

Les captures sont noires et rien ne peut être cliqué. Prévenir l'utilisateur ; le
script d'attente, lui, continue de fonctionner.

## Coût observé

- Tâche triviale en mode Ask : 4 approbations, 7 captures après l'envoi.
- Cycle complet en Accept Edits : 2 à 4 captures par aller-retour, plus 8 pour
  ouvrir le projet et la session.

## macOS (non vérifié)

Raccourcis indiqués par la documentation Mistral : `Cmd+N` nouvelle session,
`Shift+Cmd+2` mode Code, `Cmd+K` palette de commandes.

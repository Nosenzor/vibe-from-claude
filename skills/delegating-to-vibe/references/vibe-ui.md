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

Aucune fenêtre de confiance n'est apparue à l'ajout du dossier. S'il en apparaît
une, c'est à l'utilisateur de répondre.

## Mode d'approbation

Icône à droite du « + » et de l'icône de session locale, sous la zone de saisie ;
le survol donne son nom, le clic ouvre la liste.

| Mode | Ce que l'application en dit | Pour déléguer |
|---|---|---|
| Ask | approbation pour chaque exécution d'outil | Oui |
| Accept Edits | approuve seul les modifications de fichiers | Voir ci-dessous |
| Smart Approve | classe chaque appel et ne demande que pour les risqués | Non : c'est l'application qui juge |
| Auto Approve | approuve tout | Non |

- En mode Ask, lire un fichier du projet ne demande rien ; écrire et lancer une
  commande demandent.
- En Accept Edits, une commande ou une lecture hors du projet demande encore.
  **Pas encore vérifié :** si une écriture hors du projet demande aussi. Tant que
  ce n'est pas vérifié, utiliser Ask.
- Le mode choisi sur l'écran de nouvelle session devient celui proposé aux
  sessions suivantes. Noter le mode trouvé et le rétablir à la fin.

## Envoyer

Cliquer dans la zone de saisie, taper la ligne, touche Entrée (ou la flèche à
droite).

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
  Chaque nouvelle demande se juge selon les mêmes règles.

## Session Windows verrouillée

Les captures sont noires et rien ne peut être cliqué. Prévenir l'utilisateur ; le
script d'attente, lui, continue de fonctionner.

## Coût observé

Une tâche triviale en mode Ask : 4 approbations et 7 captures après l'envoi, au
dessus de la cible de 5 par aller-retour.

## macOS (non vérifié)

Raccourcis indiqués par la documentation Mistral : `Cmd+N` nouvelle session,
`Shift+Cmd+2` mode Code, `Cmd+K` palette de commandes.

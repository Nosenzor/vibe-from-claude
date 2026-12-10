# Par la CLI Vibe

Essayée les 2026-12-01 et 02 sous Windows 11, et le 2026-12-10 sous macOS (bash 3.2),
Vibe CLI 3.2.0.

## Lancer

```bash
# auto-approve, le défaut
bash <skill>/scripts/run-vibe.sh "<worktree>" <tache> NNN --resume <session>
# mode protégé
bash <skill>/scripts/run-vibe.sh "<worktree>" <tache> NNN --restricted --allow "python -m unittest"
```

```powershell
powershell -NoProfile -File <skill>\scripts\run-vibe.ps1 -Worktree "<worktree>" -Task <tache> -Number NNN -Resume <session>
powershell -NoProfile -File <skill>\scripts\run-vibe.ps1 -Worktree "<worktree>" -Task <tache> -Number NNN -Restricted -Allow "python -m unittest"
```

macOS : la première. Windows : la seconde ; si la politique d'exécution la bloque,
la première par Git Bash (`bash` seul peut désigner WSL), sinon préviens
l'utilisateur, sans contourner la politique.

- Sans `--restricted`, Vibe tourne avec `--auto-approve` : tout est exécuté sans
  demande. `--allow` n'existe qu'avec `--restricted` (le script le refuse sinon), qui
  lance en `accept-edits`.
- Le script envoie « Lis le brief et suis-le », dans les deux modes avec les
  seuls outils de lecture, d'écriture, de modification et le terminal, et les
  plafonds de 100 tours, 3 600 secondes et 1 dollar.
- Un lancement dure jusqu'à 60 minutes : toujours en arrière-plan, sans attente à
  part. `--time-limit <secondes>` / `-TimeLimit` change cette limite, `--max-turns` /
  `-MaxTurns` le plafond de tours.
- Sans interface, Vibe n'attend jamais de réponse : un arrêt au temps veut dire qu'il
  n'avait pas fini. À l'usage, une étape prend de 18 à 68 secondes.
- Codes : `0` réponse complète, `1` autre résultat, `2` rien n'a été lancé (la
  raison suit `run-vibe:`).

## Lire le résumé

| Ligne | Sens | Conduite |
|---|---|---|
| `MODE` | `auto-approve` ou `restreint` | le citer dans le rapport ; vérifier qu'il est celui voulu |
| `ETAT: READY` | réponse complète | recette |
| `AVANCEMENT: n/m, prochaine : …` | cases cochées dans `NNN-todo.md` ; absente sans liste | à citer à l'utilisateur ; une case cochée reste à vérifier |
| `ETAT: INCOMPLET` | réponse sans marqueur | brief suivant (nouveau numéro) |
| `ETAT: ABSENT` | pas de réponse | lire `ISSUE`, puis la fin de stderr |
| `ISSUE: finished (code 0)` | tour terminé | ne dit pas que le travail est juste |
| `ISSUE: … (code 3)` | plafond atteint (`turn_limit`, `deadline`, `price_limit`) ou arrêt | le dire à l'utilisateur ; travail partiel ; ne pas contourner le plafond |
| `ISSUE: …` en code 1 | usage ou configuration, par exemple CLI non connectée | rapporter ; la connexion (`vibe --setup`) revient à l'utilisateur |
| `Error: Session is already open` (fin de stderr) | session verrouillée ; l'application Vibe la tient peut-être | ni nouvel essai avec `--resume`, ni verrou supprimé, ni processus arrêté : session neuve avec un brief complet, et le dire à l'utilisateur |
| `ISSUE: …` en code 2, autre message | panne du service | un nouvel essai, puis prévenir |
| `SESSION` | identifiant | à passer à `--resume` |
| `REFUS: n` | actions refusées par la CLI | chaque ligne nomme l'outil, pas la commande : celle-ci se lit dans « Points non faits », à titre de déclaration |
| `REFUS: inconnu` | aucun journal lisible | ne vaut pas zéro |
| `VERSION: … (non essayée…)` | messages et options ont pu changer | avant de croire `REFUS: 0`, vérifier le journal |
| `JOURNAUX` | dossier hors du worktree, effacé par un lancement ultérieur après 7 jours | ne pas lire `stdout.txt` ni `session/` en entier |

Le script refuse de lancer si la réponse du même numéro existe déjà.

## Reprendre une session

`--resume <session>` rend à Vibe le contexte des lancements précédents. N'utilise
jamais `--continue`, qui prend la dernière session du terminal ou du dossier, quelle
qu'elle soit. L'historique repart à chaque lancement : la consommation de Vibe
grossit avec la session. Ne change pas de mode sur une session reprise : à l'essai,
une session auto-approve reprise avec `--restricted` s'est vu refuser jusqu'à
l'écriture de sa réponse.

Les sessions de la CLI apparaissent à l'application Vibe, qui verrouille celles qu'elle
ouvre. Constaté une fois (déduction) : après deux jalons réussis, la reprise échouait
sur `Session is already open` alors qu'aucun processus de la CLI ne tournait.

## La commande ouverte (mode protégé)

- Écris-la dans le brief exactement comme tu la passes à `--allow`. Vibe l'essaie
  sinon sous une autre forme (`cd … && …`), qui est refusée.
- Un interpréteur n'est accepté qu'avec ce qu'il exécute : `python -m <module>` ou
  `python <script>.py`, `node --test` ou `node <script>.js`, `bash <script>.sh`,
  `powershell -NoProfile -File <script>.ps1` (de même `ruby`, `perl`).
- Le script refuse aussi les lanceurs (`cmd`, `env`, `sudo`, `xargs`, `wsl`,
  `iex`…), `git`, `npm`, `uv`, `cargo`, `docker`… sans sous-commande, une commande
  finissant par `-c`, `-m`, `-e` ou `-Command`, les caractères `" \ ; & | < > $`,
  l'accent grave et le saut de ligne. Écris les chemins Windows avec `/`.
- Ces refus sont un garde-fou contre les ouvertures trop larges, pas un bac à sable.
- Elle vaut comme **préfixe** : `python -m unittest` a aussi laissé passer
  `python -m unittest discover -s <dossier extérieur>`.
- L'ouvrir, c'est exécuter le code de Vibe avec les droits de l'utilisateur, sans
  bac à sable et parfois avant ta lecture. Avant de la rouvrir sur un lancement
  suivant, lis les scripts de build ou de test que Vibe a modifiés.

## Ce qui passe sans toi

En auto-approve, tout : lecture, écriture et commandes, y compris hors du worktree,
avec les droits de l'utilisateur. Ce qui suit vaut pour le mode protégé.

- Lire et écrire dans le worktree, et les commandes de lecture que Vibe autorise de
  lui-même (`ls`, `cat`, `grep`, `git status`…), sur les fichiers du worktree.
- Les autorisations de `~/.vibe/config.toml` (commandes et chemins accordés au fil des
  sessions) **ne s'appliquent pas** : le script les remplace pour ce lancement, sans
  toucher au fichier. Constaté avant cela : une liste contenant `rm` et `python3` les
  laissait passer en mode protégé.
- Le reste de cette configuration et de `~/.vibe/.env` s'applique aussi. Le script,
  lui, retire les variables `VIBE_*` héritées du shell (sauf `VIBE_HOME`) et
  en mode protégé, désactive l'approbation automatique, même si la configuration
  l'active.
- Aucune confiance n'est accordée au dossier : les instructions et réglages du
  projet destinés à Vibe peuvent ne pas être chargés.

## Réponses inventées

À l'essai, Vibe a écrit « refusé » pour quatre actions qu'il n'avait pas tentées.
Le résumé et ta recette font foi.

## Coût observé

Un cycle de trois allers-retours sur une petite tâche : environ 5 minutes et 21 700
tokens de contexte pour Claude, contre 14 minutes et 40 700 par l'application (un
essai de chaque). Faire seul restait moins coûteux.

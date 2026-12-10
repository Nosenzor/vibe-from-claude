# delegating-to-vibe

Une skill [Claude Code](https://code.claude.com/docs) pour confier du travail à
**Mistral Vibe**, comme un donneur d'ordre à un fournisseur : Claude rédige le brief,
Vibe peut contester le plan puis réalise, Claude vérifie et demande des corrections.

> [!WARNING]
> **Par défaut, Vibe tourne en auto-approve : il exécute tout sans rien demander, avec
> vos droits.** Il peut lire, modifier ou supprimer des fichiers **en dehors du dépôt**,
> pousser avec vos identifiants git, installer des paquets et accéder au réseau. Un
> worktree git n'est pas un bac à sable. Les consignes du brief et la relecture par
> Claude ne sont pas des barrières techniques, et la relecture arrive après coup.
>
> Pour un mode protégé, écrivez **« restricted vibe »** ou **« monitored vibe »** dans
> votre demande.

Le contenu du dépôt sur lequel Vibe travaille est transmis à Mistral : n'y laissez
aucun secret.

## Les deux modes

| | Auto-approve (défaut) | Protégé (« restricted vibe », « monitored vibe ») |
|---|---|---|
| Ligne de commande | `--auto-approve` | `accept-edits` : ce qui demanderait une approbation est refusé, avec au plus une commande ouverte (build ou tests) |
| Application | session en *Auto Approve*, que **vous** réglez | *Accept Edits* ou *Ask* ; Claude accepte lecture, build, tests et écriture dans le dépôt, et vous demande pour le reste |

Dans les deux cas, Claude ne fusionne, ne pousse et ne supprime rien sans votre accord.
Cela vaut pour ses propres actions : en auto-approve, rien n'empêche techniquement Vibe
de le faire.

En mode protégé par la ligne de commande, les autorisations accumulées dans
`~/.vibe/config.toml` sont écartées le temps du lancement : seules restent les commandes
de lecture de Vibe et la commande ouverte. Par l'application, elles s'appliquent.

Le mode protégé réduit les droits sans isoler Vibe : une commande ouverte exécute du
code que Vibe a pu écrire, avec vos droits.

## Prérequis

- Claude Code.
- Un dépôt git avec au moins un commit.
- Au choix :
  - la **CLI Mistral Vibe**, installée et connectée (`vibe --setup`), essayée en
    version 3.2.0 ;
  - ou l'**application de bureau Vibe**, essayée en version 1.6.0, avec le contrôle du
    bureau activé dans Claude (abonnement Pro, Max ou Ultra).

## Installation

```bash
git clone https://github.com/Nosenzor/vibe-from-claude.git
cd vibe-from-claude
```

Windows (PowerShell) :

```powershell
New-Item -ItemType Directory -Force "$HOME\.claude\skills" | Out-Null
Copy-Item -Recurse -Force .\skills\delegating-to-vibe "$HOME\.claude\skills\"
```

macOS :

```bash
mkdir -p ~/.claude/skills
cp -r skills/delegating-to-vibe ~/.claude/skills/
```

Ouvrez ensuite une nouvelle session Claude Code.

## Utilisation

Dans une session ouverte sur votre projet :

```text
Demande à Vibe son avis sur ce plan : ...
```

```text
Fais faire par Vibe la correction du test qui échoue dans parser.
```

```text
restricted vibe : fais le cycle complet sur cette tâche : objectif et critères de réussite.
```

Claude choisit la ligne de commande pour du code, et l'application si vous voulez
suivre la session. Selon la demande, il joue une partie ou la totalité du cycle :

1. **Brief** : objectif, contraintes, critères de fin.
2. **Contradiction** : Vibe conteste le plan, sans coder (2 échanges au plus).
3. **Réalisation** : par jalons testables, un brief par jalon.
4. **Recette** : Claude lit le diff, relance les tests et demande des corrections (3 au
   plus).

Les échanges passent par des fichiers `.vibe-exchange/<tâche>/`, exclus de git. Vibe
travaille dans un worktree voisin, sur une branche `vibe/<tâche>` ; si c'est
impossible, dans le worktree de votre session. Par la ligne de commande, chaque
lancement s'arrête à 100 tours ou 60 minutes (réglables), ou à 1 dollar. Vibe coche au fil
de l'eau une liste d'étapes, et sa session se suit en direct dans l'application Vibe.

## Ce qui est établi, et ce qui ne l'est pas

- **L'économie de tokens Claude n'est pas démontrée.** Sur une petite tâche, déléguer a
  coûté plus que laisser Claude faire seul. Un essai sur une tâche d'environ 1 150
  lignes a été arrêté sans réponse de Vibe ; il a servi à introduire les jalons, pas
  encore validés par un nouvel essai réel.
- **L'avis indépendant a été utile** lors de ce même essai : cinq objections de fond,
  vérifiées et acceptées.
- Essayé sous **Windows 11**. Sous **macOS**, la voie CLI a été essayée (auto-approve,
  mode protégé, reprise de session) ; la voie application ne l'a pas été. Le script
  PowerShell n'a pas été rejoué depuis le dernier changement du mode protégé.
- La délégation par l'application en *Auto Approve* n'a pas été essayée.
- Les comportements sont vérifiés par des mises en situation, le plus souvent avec un
  seul essai par cas.

Mesures et limites détaillées : [tests/results.md](tests/results.md).

## Contenu du dépôt

| Chemin | Rôle |
|---|---|
| [`skills/delegating-to-vibe/`](skills/delegating-to-vibe/SKILL.md) | La skill, ses références et ses scripts |
| [`tests/`](tests/scenarios.md) | Tests des scripts, scénarios et résultats |
| [`docs/superpowers/`](docs/superpowers/) | Conception et plans d'origine (le mode par défaut a changé depuis) |

## Tests des scripts

```bash
bash tests/wait-reply.test.sh
bash tests/run-vibe.test.sh
```

```powershell
powershell -NoProfile -File tests\wait-reply.test.ps1
powershell -NoProfile -File tests\run-vibe.test.ps1
```

Les tests de `run-vibe` utilisent une fausse CLI : ils n'appellent pas Mistral.

## Licence

[MIT](LICENSE). Le logiciel est fourni sans garantie, y compris pour ce que Vibe fait
sur votre machine en auto-approve.

#!/usr/bin/env bash
# Lance la CLI Vibe sans interface sur un brief et n'affiche qu'un résumé.
# Codes : 0 réponse complète, 1 autre résultat après lancement, 2 lancement refusé.
# Par défaut Vibe approuve tout ; --restricted refuse ce qui demanderait une approbation.
here="$(cd "$(dirname "$0")" && pwd)"
tested=3.2.0

stop() { echo "run-vibe: $*" >&2; exit 2; }
usage() { stop "usage: run-vibe.sh <worktree> <tache> <NNN> [--restricted [--allow <commande>]] [--resume <session_id>] [--time-limit <secondes>] [--max-turns <tours>]"; }

[ $# -ge 3 ] || usage
wt=$1 task=$2 num=$3
shift 3
allow= session= has_allow= has_resume= restricted= limit=3600 has_limit= turns=100 has_turns=
while [ $# -gt 0 ]; do
  if [ "$1" = --restricted ]; then
    [ -z "$restricted" ] || usage
    restricted=1
    shift
    continue
  fi
  [ $# -ge 2 ] || usage
  case $1 in
    --allow) [ -z "$has_allow" ] || usage; has_allow=1 allow=$2 ;;
    --resume) [ -z "$has_resume" ] || usage; has_resume=1 session=$2 ;;
    --time-limit) [ -z "$has_limit" ] || usage; has_limit=1 limit=$2 ;;
    --max-turns) [ -z "$has_turns" ] || usage; has_turns=1 turns=$2 ;;
    *) usage ;;
  esac
  shift 2
done
[ -z "$has_allow" ] || [ -n "$restricted" ] ||
  stop "--allow ne vaut qu'avec --restricted : sans lui, tout est déjà approuvé"

[[ $limit =~ ^[1-9][0-9]{0,5}$ ]] || stop "durée attendue en secondes : $limit"
[[ $turns =~ ^[1-9][0-9]{0,3}$ ]] || stop "nombre de tours attendu : $turns"
[[ $task =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || stop "nom de tâche invalide : $task"
[[ $num =~ ^[0-9]{3}$ ]] || stop "numéro attendu sur trois chiffres : $num"
uuid='^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'
[ -z "$has_resume" ] || [[ $session =~ $uuid ]] || stop "identifiant de session invalide : $session"

# La commande ouverte vaut préfixe : rien qui chaîne, redirige ou laisse la suite libre.
if [ -n "$has_allow" ]; then
  for c in '"' '\' ';' '&' '|' '<' '>' '$' '`' $'\n' $'\r'; do
    [[ $allow != *"$c"* ]] || stop "caractère interdit dans la commande ouverte : $allow"
  done
  read -ra words <<<"$(printf '%s' "$allow" | tr 'A-Z' 'a-z')"
  [ ${#words[@]} -gt 0 ] || stop "commande ouverte vide"
  first=${words[0]##*/}
  first=${first%.exe}
  case ${words[${#words[@]} - 1]} in
    -c|-m|-e|-command) stop "commande ouverte sans fin déterminée : $allow" ;;
  esac
  # Un lanceur exécute ce qu'on lui donne ensuite.
  case $first in
    env|xargs|sudo|doas|eval|exec|call|start|start-process|iex|invoke-expression|cmd|wsl|ssh)
      stop "lanceur de commandes refusé : $allow" ;;
  esac
  # Seuls, ces outils ouvriraient toutes leurs sous-commandes.
  if [ ${#words[@]} -eq 1 ]; then
    case $first in
      git|npm|npx|pnpm|yarn|pip|pip3|uv|uvx|cargo|dotnet|go|docker|deno|bun|winget|choco)
        stop "sous-commande attendue : $allow" ;;
    esac
  fi
  # Un interpréteur n'est ouvert qu'avec ce qu'il exécute : la suite ne peut plus être
  # que des arguments de ce script ou de ce module.
  second=${words[1]-}
  target=
  case $first in
    python|python[0-9]*|py)
      if [ "$second" = -m ]; then [[ ${words[2]-} == [a-z_]* ]] && target=1
      elif [[ $second == [!-]*.py ]]; then target=1
      fi ;;
    node) [[ $second == --test || $second == [!-]*.js || $second == [!-]*.mjs || $second == [!-]*.cjs ]] && target=1 ;;
    bash|sh) [[ $second == [!-]*.sh ]] && target=1 ;;
    ruby) [[ $second == [!-]*.rb ]] && target=1 ;;
    perl) [[ $second == [!-]*.pl ]] && target=1 ;;
    powershell|pwsh)
      n=1
      while [ "${words[n]-}" = -noprofile ] || [ "${words[n]-}" = -noninteractive ]; do n=$((n + 1)); done
      [ "${words[n]-}" = -file ] && [[ ${words[n + 1]-} == [!-]*.ps1 ]] && target=1 ;;
    *) target=1 ;;
  esac
  [ -n "$target" ] || stop "interpréteur sans script ni module à exécuter : $allow"
fi

[ -d "$wt" ] || stop "worktree introuvable : $wt"
exchange="$wt/.vibe-exchange/$task"
reply="$exchange/$num-reply.md"
[ -f "$exchange/$num-brief.md" ] || stop "brief introuvable : $exchange/$num-brief.md"
[ ! -e "$reply" ] || stop "réponse déjà présente, prends le numéro suivant : $reply"

if [ -n "${DELEGATE_VIBE_BIN-}" ]; then
  bin=$DELEGATE_VIBE_BIN
else
  bin=$(command -v vibe) || bin="$HOME/.local/bin/vibe"
  [ -x "$bin" ] || bin="$HOME/.local/bin/vibe.exe"
fi
[ -x "$bin" ] || stop "CLI Vibe introuvable : $bin"

# Les journaux contiennent du code du dépôt : ceux de plus de 7 jours sont effacés.
# Seuls les dossiers écrits par ce script (nom et prompt.txt) sont concernés.
find "${TMPDIR:-/tmp}/" -maxdepth 1 -type d -name 'vibe-run-*' -mtime +7 2>/dev/null |
  while IFS= read -r old; do
    [ ! -f "$old/prompt.txt" ] || rm -rf -- "$old"
  done

# Hors du worktree : Vibe ne peut pas réécrire les journaux.
run=$(mktemp -d "${TMPDIR:-/tmp}/vibe-run-XXXXXX") || stop "dossier de journaux impossible à créer"
printf '%s' "Lis .vibe-exchange/$task/$num-brief.md et suis-le." > "$run/prompt.txt"

# Vibe lit toute sa configuration depuis les variables VIBE_* : aucune n'est héritée
# du shell, sauf VIBE_HOME, qui désigne le dossier de l'utilisateur.
for v in $(compgen -e | grep -i '^VIBE_' | grep -ivx 'VIBE_HOME'); do unset "$v"; done
# Ces variables priment sur config.toml : le mode ne dépend que de l'appel.
if [ -n "$restricted" ]; then
  export VIBE_ENABLE_AUTO_APPROVE=false VIBE_BYPASS_TOOL_PERMISSIONS=false
  mode=restreint
  approval=(--approval-policy accept-edits)
else
  export VIBE_ENABLE_AUTO_APPROVE=true
  mode=auto-approve
  approval=(--auto-approve)
fi
if [ -n "$restricted" ]; then
  # config.toml peut déjà autoriser « rm » ou « python3 », et écrire ailleurs. Définir
  # « allowlist » écarte aussi son « allowlist_extra », qu'une liste ajoutée ne ferait
  # que compléter. On redonne donc la liste de lecture d'origine de Vibe 3.2.0.
  posix='"cd","echo","git diff","git log","git status","tree","whoami","basename","cat","comm","cut","date","diff","dirname","du","file","find","fmt","fold","grep","head","join","jq","less","ls","md5sum","more","nl","od","paste","pwd","readlink","sha1sum","sha256sum","shasum","sort","stat","sum","tac","tail","tr","uname","uniq","wc","which"'
  windows='"cd","echo","git diff","git log","git status","tree","whoami","dir","findstr","more","type","ver","where"'
  [ -z "$has_allow" ] || posix="$posix,\"$allow\"" windows="$windows,\"$allow\""
  list() { printf '{"permission":"ask","allowlist":[%s]}' "$1"; }
  none='{"allowlist":[]}'
  tools="{\"bash\":$(list "$posix"),\"powershell\":$(list "$windows"),\"git_bash\":$(list "$posix")"
  export VIBE_TOOLS="$tools,\"read_file\":$none,\"write_file\":$none,\"edit\":$none}"
fi

args=(--workdir "$wt" --prompt-file "$run/prompt.txt" "${approval[@]}"
  --enabled-tools read_file --enabled-tools write_file --enabled-tools edit --enabled-tools bash
  --max-turns "$turns" --time-limit "$limit" --max-price 1 --output text --output-dir "$run")
[ -z "$has_resume" ] || args+=(--resume "$session")
"$bin" "${args[@]}" >"$run/stdout.txt" 2>"$run/stderr.txt" </dev/null
rc=$?

if bash "$here/wait-reply.sh" "$reply" 1 1 >/dev/null; then state=READY
elif [ -f "$reply" ]; then state=INCOMPLET
else state=ABSENT
fi

export_file="$run/export.json"
# Un export absent ou coupé ne prouve rien : il lui faut son accolade finale.
valid=1
[ "$(tail -n 1 "$export_file" 2>/dev/null | tr -d '\r')" = '}' ] || valid= export_file=/dev/null
# Champs de premier niveau seulement (indentés de deux espaces) : un champ nul ne
# doit pas être remplacé par celui de la configuration ou d'un sous-agent.
field() { grep -m 1 "^  \"$1\":" "$export_file" 2>/dev/null; }
text() { field "$1" | sed -n 's/^[^:]*: *"\(.*\)",\{0,1\}[[:space:]]*$/\1/p'; }
usage_field() {
  sed -n '/^  "usage": *{/,/^  }/p' "$export_file" 2>/dev/null |
    sed -n "s/.*\"$1\": *\([0-9][0-9]*\).*/\1/p" | head -n 1
}

outcome=$(text outcome) id=$(text session_id) version=$(text vibe_version)
tokens_in=$(usage_field input_tokens) tokens_out=$(usage_field output_tokens)
cost=$(field cost_usd | sed -n 's/^[^:]*: *\([0-9][0-9.eE+-]*\).*/\1/p')
denials=$(grep -o 'Tool call denied:.*' "$run/stderr.txt" | tr -d '\r')
# Sans export, l'absence de refus signalé ne prouve rien.
if [ -z "$valid" ]; then count=inconnu
elif [ -z "$denials" ]; then count=0
else count=$(grep -c . <<<"$denials")
fi
[ -z "$version" ] || [ "$version" = "$tested" ] || version="$version (non essayée, attendu $tested)"

# Avancement : les cases que Vibe coche dans la liste écrite à côté du brief.
progress=
todo="$exchange/$num-todo.md"
if [ -f "$todo" ]; then
  items=$(LC_ALL=C sed '1s/^\xef\xbb\xbf//' "$todo" | tr -d '\r' | grep -E '^[[:space:]]*[-*] \[[ xX]\] ')
  if [ -z "$items" ]; then
    progress='aucune étape lisible'
  else
    progress="$(grep -cE '^[[:space:]]*[-*] \[[xX]\] ' <<<"$items")/$(grep -c . <<<"$items")"
    next=$(grep -m 1 -E '^[[:space:]]*[-*] \[ \] ' <<<"$items" | sed -E 's/^[[:space:]]*[-*] \[ \] //')
    [ -z "$next" ] || progress="$progress, prochaine : ${next:0:100}"
  fi
fi

echo "MODE: $mode"
echo "ETAT: $state"
[ -z "$progress" ] || echo "AVANCEMENT: $progress"
echo "ISSUE: ${outcome:-inconnue} (code $rc)"
echo "SESSION: ${id:-inconnue}"
echo "REFUS: $count"
[ "$count" = inconnu ] || [ -z "$denials" ] || sed 's/^/- /' <<<"$denials"
echo "CONSOMMATION: entree=${tokens_in:-?} sortie=${tokens_out:-?} cout_usd=${cost:-?}"
echo "VERSION: ${version:-inconnue}"
echo "JOURNAUX: $(cygpath -m "$run" 2>/dev/null || echo "$run")"
if [ -z "$valid" ]; then
  echo "--- stderr (fin)"
  tail -n 5 "$run/stderr.txt"
fi

[ "$state" = READY ] && [ "$rc" -eq 0 ] && exit 0
exit 1

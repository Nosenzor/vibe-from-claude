#!/usr/bin/env bash
# Lance la CLI Vibe sans interface sur un brief et n'affiche qu'un résumé.
# Codes : 0 réponse complète, 1 autre résultat après lancement, 2 lancement refusé.
here="$(cd "$(dirname "$0")" && pwd)"
tested=3.2.0

stop() { echo "run-vibe: $*" >&2; exit 2; }
usage() { stop "usage: run-vibe.sh <worktree> <tache> <NNN> [--allow <commande>] [--resume <session_id>]"; }

[ $# -ge 3 ] || usage
wt=$1 task=$2 num=$3
shift 3
allow= session= has_allow= has_resume=
while [ $# -gt 0 ]; do
  [ $# -ge 2 ] || usage
  case $1 in
    --allow) [ -z "$has_allow" ] || usage; has_allow=1 allow=$2 ;;
    --resume) [ -z "$has_resume" ] || usage; has_resume=1 session=$2 ;;
    *) usage ;;
  esac
  shift 2
done

[[ $task =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || stop "nom de tâche invalide : $task"
[[ $num =~ ^[0-9]{3}$ ]] || stop "numéro attendu sur trois chiffres : $num"
uuid='^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'
[ -z "$has_resume" ] || [[ $session =~ $uuid ]] || stop "identifiant de session invalide : $session"

# La commande ouverte vaut préfixe : rien qui chaîne, redirige ou laisse la suite libre.
if [ -n "$has_allow" ]; then
  for c in '"' '\' ';' '&' '|' '<' '>' '$' '`' $'\n' $'\r'; do
    [[ $allow != *"$c"* ]] || stop "caractère interdit dans la commande ouverte : $allow"
  done
  read -ra words <<<"$allow"
  [ ${#words[@]} -gt 0 ] || stop "commande ouverte vide"
  first=$(printf '%s' "${words[0]##*/}" | tr 'A-Z' 'a-z')
  last=$(printf '%s' "${words[${#words[@]} - 1]}" | tr 'A-Z' 'a-z')
  if [ ${#words[@]} -eq 1 ]; then
    case ${first%.exe} in
      python|python3|py|node|bash|sh|cmd|powershell|pwsh) stop "interpréteur seul refusé : $allow" ;;
    esac
  fi
  case $last in
    -c|-m|-e|-command) stop "commande ouverte sans fin déterminée : $allow" ;;
  esac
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

# Hors du worktree : Vibe ne peut pas réécrire les journaux.
run=$(mktemp -d "${TMPDIR:-/tmp}/vibe-run-XXXXXX") || stop "dossier de journaux impossible à créer"
printf '%s' "Lis .vibe-exchange/$task/$num-brief.md et suis-le." > "$run/prompt.txt"

# Vibe lit toute sa configuration depuis les variables VIBE_* : aucune n'est héritée
# du shell, sauf VIBE_HOME, qui désigne le dossier de l'utilisateur.
for v in $(compgen -e | grep -i '^VIBE_' | grep -ivx 'VIBE_HOME'); do unset "$v"; done
# Ces deux-là priment sur config.toml : les approbations ne sont jamais contournées.
export VIBE_ENABLE_AUTO_APPROVE=false VIBE_BYPASS_TOOL_PERMISSIONS=false
if [ -n "$has_allow" ]; then
  one="{\"allowlist_extra\":[\"$allow\"]}"
  export VIBE_TOOLS="{\"bash\":$one,\"powershell\":$one,\"git_bash\":$one}"
fi

args=(--workdir "$wt" --prompt-file "$run/prompt.txt" --approval-policy accept-edits
  --enabled-tools read_file --enabled-tools write_file --enabled-tools edit --enabled-tools bash
  --max-turns 30 --time-limit 600 --max-price 1 --output text --output-dir "$run")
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
[ "$(tail -n 1 "$export_file" 2>/dev/null | tr -d '')" = '}' ] || valid= export_file=/dev/null
# Première occurrence : ces champs précèdent la configuration dans export.json.
text() { grep -o "\"$1\": *\"[^\"]*\"" "$export_file" 2>/dev/null | head -n 1 | sed 's/^[^:]*: *"//; s/"$//'; }
number() { grep -o "\"$1\": *[0-9][0-9.eE+-]*" "$export_file" 2>/dev/null | head -n 1 | sed 's/^[^:]*: *//'; }

outcome=$(text outcome) id=$(text session_id) version=$(text vibe_version)
tokens_in=$(number input_tokens) tokens_out=$(number output_tokens) cost=$(number cost_usd)
denials=$(grep -o 'Tool call denied:.*' "$run/stderr.txt" | tr -d '\r')
# Sans export, l'absence de refus signalé ne prouve rien.
if [ -z "$valid" ]; then count=inconnu
elif [ -z "$denials" ]; then count=0
else count=$(grep -c . <<<"$denials")
fi
[ -z "$version" ] || [ "$version" = "$tested" ] || version="$version (non essayée, attendu $tested)"

echo "ETAT: $state"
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

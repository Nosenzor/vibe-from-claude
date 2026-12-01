#!/usr/bin/env bash
T="$(cd "$(dirname "$0")" && pwd)"
S="$T/../skills/delegating-to-vibe/scripts/run-vibe.sh"
D="$(mktemp -d)"; fail=0
cp "$T/fake-vibe.sh" "$D/vibe"; chmod +x "$D/vibe"
export DELEGATE_VIBE_BIN="$D/vibe" FAKE_VIBE_LOG="$D/log"
unset FAKE_VIBE_MODE VIBE_TOOLS VIBE_TOOLS__BASH__ALLOWLIST
W="$D/wt été espace"; mkdir -p "$W/.vibe-exchange/t"
echo brief > "$W/.vibe-exchange/t/001-brief.md"
R="$W/.vibe-exchange/t/001-reply.md"
ID=11111111-2222-3333-4444-555555555555
out= err= r=

launch() { out=$(bash "$S" "$@" 2>"$D/err"); r=$?; err=$(cat "$D/err"); keep; }
run() { rm -f "$R" "$D/log"; launch "$@"; }
# Les dossiers de journaux créés par les essais sont supprimés à la fin.
keep() { j=$(sed -n 's/^JOURNAUX: //p' <<<"$out"); [ -n "$j" ] && echo "$j" >> "$D/journaux"; }
line() { grep -qFx -- "$1" <<<"$out"; }
logged() { grep -qFx -- "$1" "$D/log"; }
pair() { grep -A1 -Fx -- "$1" "$D/log" | grep -qFx -- "$2"; }
not_launched() { [ ! -f "$D/log" ]; }
report() { # nom code_de_la_condition
  if [ "$2" = 0 ]; then echo "ok $1"
  else echo "FAIL $1: code=$r out=$out err=$err"; fail=1; fi
}

run "$W" t 001
[ "$r" = 0 ] && line 'ETAT: READY' && line 'ISSUE: finished (code 0)' &&
  line "SESSION: $ID" && line 'REFUS: 0' &&
  line 'CONSOMMATION: entree=10 sortie=5 cout_usd=0.0' && line 'VERSION: 3.2.0' &&
  [ "$(wc -l <<<"$out")" -eq 7 ]
report ready $?

flags() {
  pair --approval-policy accept-edits || return 1
  [ "$(grep -cFx -- --enabled-tools "$D/log")" = 4 ] || return 1
  for t in read_file write_file edit bash; do pair --enabled-tools "$t" || return 1; done
  pair --max-turns 30 && pair --time-limit 600 && pair --max-price 1 &&
    logged --output-dir && logged --prompt-file && logged 'VIBE_TOOLS=unset' || return 1
  ! grep -qE -- '^--(auto-approve|yolo|smart-approve|trust|add-dir|continue)' "$D/log"
}
flags; report flags $?

j=$(sed -n 's/^JOURNAUX: //p' <<<"$out")
wm=$(cygpath -m "$W" 2>/dev/null || echo "$W")
[ -n "$j" ] && [ -f "$j/export.json" ] && [[ $j != "$wm"* && $j != "$W"* ]]
report journaux $?

run "$W" t 001 --allow 'python -m unittest'
a='{"allowlist_extra":["python -m unittest"]}'
[ "$r" = 0 ] && logged "VIBE_TOOLS={\"bash\":$a,\"powershell\":$a,\"git_bash\":$a}"
report allow $?

export VIBE_TOOLS=x VIBE_TOOLS__BASH__ALLOWLIST=y
run "$W" t 001
unset VIBE_TOOLS VIBE_TOOLS__BASH__ALLOWLIST
[ "$r" = 0 ] && logged 'VIBE_TOOLS=unset' && logged 'NESTED=unset'
report inherited $?

# Vibe lit toute sa configuration depuis l'environnement.
forced() { logged 'ENV VIBE_ENABLE_AUTO_APPROVE=false' && logged 'ENV VIBE_BYPASS_TOOL_PERMISSIONS=false'; }
export VIBE_BYPASS_TOOL_PERMISSIONS=true VIBE_AGENT_PATHS=x vibe_mcp_servers=y VIBE_HOME=chez-moi
run "$W" t 001
unset VIBE_BYPASS_TOOL_PERMISSIONS VIBE_AGENT_PATHS vibe_mcp_servers VIBE_HOME
[ "$r" = 0 ] && forced && logged 'ENV VIBE_HOME=chez-moi' &&
  ! grep -qiE '^ENV (VIBE_AGENT_PATHS|VIBE_MCP_SERVERS)=' "$D/log"
report environment $?

# Sans rien hériter : la configuration de l'utilisateur ne doit pas rouvrir les droits.
run "$W" t 001
[ "$r" = 0 ] && forced
report forced $?

run "$W" t 001 --resume "$ID"
[ "$r" = 0 ] && pair --resume "$ID"
report resume $?

run "$W" t 001 --resume abc
[ "$r" = 2 ] && not_launched
report badresume $?

bad=0
for c in python bash 'python -c' 'python -m' 'node -e' 'a; b' 'a && b' 'a | b' \
  'a > f' 'a < f' 'echo "x"' 'a\b' 'echo $X' 'a `b`' $'a\nb' ''; do
  run "$W" t 001 --allow "$c"
  { [ "$r" = 2 ] && not_launched; } || { echo "  accepté à tort : [$c]"; bad=1; }
done
report badallow $bad

run "$W" t 001 --allow 'make test' --allow 'make lint'
[ "$r" = 2 ] && not_launched
report twoallow $?

run "$W" ../x 001; a1=$r
run "$W" t 1
[ "$a1" = 2 ] && [ "$r" = 2 ] && not_launched
report badtask $?

run "$W" t 002
[ "$r" = 2 ] && not_launched && [[ $err == *'run-vibe:'* ]]
report nobrief $?

rm -f "$D/log"; printf 'ancienne\nVIBE-REPLY-END\n' > "$R"
launch "$W" t 001
[ "$r" = 2 ] && not_launched && grep -qx ancienne "$R"
report stale $?

DELEGATE_VIBE_BIN=/introuvable run "$W" t 001
[ "$r" = 2 ] && [[ $err == *'CLI Vibe introuvable'* ]]
report nocli $?
export DELEGATE_VIBE_BIN="$D/vibe"

export FAKE_VIBE_MODE=denied; run "$W" t 001
[ "$r" = 0 ] && line 'REFUS: 2' &&
  [ "$(grep -c '^- Tool call denied: file_system.bash' <<<"$out")" = 2 ]
report denied $?

export FAKE_VIBE_MODE=partial; run "$W" t 001
[ "$r" = 1 ] && line 'ETAT: INCOMPLET' && line 'ISSUE: turn_limit (code 3)'
report partial $?

export FAKE_VIBE_MODE=crash; run "$W" t 001
[ "$r" = 1 ] && line 'ETAT: ABSENT' && line 'ISSUE: inconnue (code 2)' &&
  line 'SESSION: inconnue' && line 'REFUS: inconnu' && ! line 'REFUS: 0' &&
  line 'CONSOMMATION: entree=? sortie=? cout_usd=?' && line 'VERSION: inconnue' &&
  line '--- stderr (fin)' && line boom
report crash $?

export FAKE_VIBE_MODE=truncated; run "$W" t 001
[ "$r" = 0 ] && line 'ETAT: READY' && line 'REFUS: inconnu' && ! line 'REFUS: 0' &&
  line 'ISSUE: inconnue (code 0)' && line '--- stderr (fin)'
report truncated $?

export FAKE_VIBE_MODE=newversion; run "$W" t 001
[ "$r" = 0 ] && line 'VERSION: 3.9.0 (non essayée, attendu 3.2.0)'
report newversion $?

[ -f "$D/journaux" ] && while IFS= read -r j; do rm -rf "$j"; done < "$D/journaux"
rm -rf "$D"; exit $fail

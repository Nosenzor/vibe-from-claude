#!/usr/bin/env bash
T="$(cd "$(dirname "$0")" && pwd)"
S="$T/../skills/delegating-to-vibe/scripts/run-vibe.sh"
D="$(mktemp -d)"; fail=0
cp "$T/fake-vibe.sh" "$D/vibe"; chmod +x "$D/vibe"
export DELEGATE_VIBE_BIN="$D/vibe" FAKE_VIBE_LOG="$D/log"
unset FAKE_VIBE_MODE VIBE_TOOLS VIBE_TOOLS__BASH__ALLOWLIST
# Les journaux des essais restent à l'écart de ceux de l'utilisateur.
export TMPDIR="$D/tmp"; mkdir -p "$TMPDIR"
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
  line 'MODE: auto-approve' && [ "$(wc -l <<<"$out")" -eq 8 ]
report ready $?

common() {
  [ "$(grep -cFx -- --enabled-tools "$D/log")" = 4 ] || return 1
  for t in read_file write_file edit bash; do pair --enabled-tools "$t" || return 1; done
  pair --max-turns 100 && pair --time-limit 3600 && pair --max-price 1 &&
    logged --output-dir && logged --prompt-file || return 1
  ! grep -qE -- '^--(yolo|smart-approve|trust|add-dir|continue)' "$D/log"
}
common && logged --auto-approve && ! logged --approval-policy && logged 'VIBE_TOOLS=unset'
report flags $?

# En mode restreint, chaque liste est redéfinie : la configuration de l'utilisateur ne
# rouvre rien. Restent les commandes de lecture d'origine de Vibe, et la commande ouverte.
posix='"cd","echo","git diff","git log","git status","tree","whoami","basename","cat","comm","cut","date","diff","dirname","du","file","find","fmt","fold","grep","head","join","jq","less","ls","md5sum","more","nl","od","paste","pwd","readlink","sha1sum","sha256sum","shasum","sort","stat","sum","tac","tail","tr","uname","uniq","wc","which"'
windows='"cd","echo","git diff","git log","git status","tree","whoami","dir","findstr","more","type","ver","where"'
tools() { # ajout à la liste du terminal, vide ou précédé d'une virgule
  p="{\"permission\":\"ask\",\"allowlist\":[$posix$1]}"
  w="{\"permission\":\"ask\",\"allowlist\":[$windows$1]}" none='{"allowlist":[]}'
  echo "VIBE_TOOLS={\"bash\":$p,\"powershell\":$w,\"git_bash\":$p,\"read_file\":$none,\"write_file\":$none,\"edit\":$none}"
}

j=$(sed -n 's/^JOURNAUX: //p' <<<"$out")
wm=$(cygpath -m "$W" 2>/dev/null || echo "$W")
[ -n "$j" ] && [ -f "$j/export.json" ] && [[ $j != "$wm"* && $j != "$W"* ]]
report journaux $?

run "$W" t 001 --restricted
[ "$r" = 0 ] && line 'MODE: restreint' && common && pair --approval-policy accept-edits &&
  ! logged --auto-approve && logged "$(tools '')"
report restricted $?

run "$W" t 001 --allow 'make test'
[ "$r" = 2 ] && not_launched && [[ $err == *'--restricted'* ]]
report allowdefault $?

run "$W" t 001 --restricted --restricted
[ "$r" = 2 ] && not_launched
report tworestricted $?

run "$W" t 001 --restricted --allow 'python -m unittest'
[ "$r" = 0 ] && logged "$(tools ',"python -m unittest"')"
report allow $?

export VIBE_TOOLS=x VIBE_TOOLS__BASH__ALLOWLIST=y
run "$W" t 001
unset VIBE_TOOLS VIBE_TOOLS__BASH__ALLOWLIST
[ "$r" = 0 ] && logged 'VIBE_TOOLS=unset' && logged 'NESTED=unset'
report inherited $?

# Vibe lit toute sa configuration depuis l'environnement.
forced() { logged 'ENV VIBE_ENABLE_AUTO_APPROVE=false' && logged 'ENV VIBE_BYPASS_TOOL_PERMISSIONS=false'; }
export VIBE_BYPASS_TOOL_PERMISSIONS=true VIBE_AGENT_PATHS=x vibe_mcp_servers=y VIBE_HOME=chez-moi
clean_env() { logged 'ENV VIBE_HOME=chez-moi' &&
  ! grep -qiE '^ENV (VIBE_AGENT_PATHS|VIBE_MCP_SERVERS)=' "$D/log"; }
run "$W" t 001
[ "$r" = 0 ] && clean_env && logged 'ENV VIBE_ENABLE_AUTO_APPROVE=true' &&
  ! grep -qi '^ENV VIBE_BYPASS_TOOL_PERMISSIONS=' "$D/log"
report environment $?
run "$W" t 001 --restricted
[ "$r" = 0 ] && clean_env && forced
report restrictedenv $?
unset VIBE_BYPASS_TOOL_PERMISSIONS VIBE_AGENT_PATHS vibe_mcp_servers VIBE_HOME

# Sans rien hériter : la configuration de l'utilisateur ne doit pas rouvrir les droits.
run "$W" t 001 --restricted
[ "$r" = 0 ] && forced
report forced $?

run "$W" t 001 --resume "$ID"
[ "$r" = 0 ] && pair --resume "$ID"
report resume $?

run "$W" t 001 --time-limit 7200
[ "$r" = 0 ] && pair --time-limit 7200 && ! pair --time-limit 3600
report timelimit $?

bad=0
for v in abc 0 -5 1.5 '' 1234567; do
  run "$W" t 001 --time-limit "$v"
  { [ "$r" = 2 ] && not_launched; } || { echo "  accepté à tort : [$v]"; bad=1; }
done
run "$W" t 001 --time-limit 60 --time-limit 90
{ [ "$r" = 2 ] && not_launched; } || bad=1
report badtimelimit $bad

run "$W" t 001 --max-turns 250
[ "$r" = 0 ] && pair --max-turns 250 && ! pair --max-turns 100
report maxturns $?

bad=0
for v in abc 0 -5 1.5 '' 12345; do
  run "$W" t 001 --max-turns "$v"
  { [ "$r" = 2 ] && not_launched; } || { echo "  accepté à tort : [$v]"; bad=1; }
done
run "$W" t 001 --max-turns 40 --max-turns 50
{ [ "$r" = 2 ] && not_launched; } || bad=1
report badmaxturns $bad

# Avancement : lu dans la liste que Vibe coche, sans que Claude l'ouvre.
todo="$W/.vibe-exchange/t/001-todo.md"
progress() { grep '^AVANCEMENT' <<<"$out"; }
printf '\xef\xbb\xbf- [x] une\r\n* [X] deux\r\n- [ ] trois été\r\n  - [ ] quatre\r\ntexte [x] ignoré\r\n' > "$todo"
run "$W" t 001
[ "$r" = 0 ] && line 'AVANCEMENT: 2/4, prochaine : trois été'
report progress $?
printf -- '- [x] une\n- [x] deux\n' > "$todo"; run "$W" t 001
[ "$(progress)" = 'AVANCEMENT: 2/2' ]
report progressdone $?
printf 'rien a cocher\n' > "$todo"; run "$W" t 001
[ "$(progress)" = 'AVANCEMENT: aucune étape lisible' ]
report progressempty $?
printf -- '- [ ] %s\n' "$(printf 'x%.0s' $(seq 200))" > "$todo"; run "$W" t 001
[ "$(progress | wc -c)" -lt 140 ] && line "AVANCEMENT: 0/1, prochaine : $(printf 'x%.0s' $(seq 100))"
report progresslong $?
printf -- '- [x] une\n- [ ] deux\n' > "$todo"; export FAKE_VIBE_MODE=crash; run "$W" t 001; unset FAKE_VIBE_MODE
line 'AVANCEMENT: 1/2, prochaine : deux'
report progresscrash $?
rm -f "$todo"; run "$W" t 001
[ -z "$(progress)" ]
report noprogress $?

run "$W" t 001 --resume abc
[ "$r" = 2 ] && not_launched
report badresume $?

bad=0
for c in python bash 'python -c' 'python -m' 'node -e' 'a; b' 'a && b' 'a | b' \
  'a > f' 'a < f' 'echo "x"' 'a\b' 'echo $X' 'a `b`' $'a\nb' ''; do
  run "$W" t 001 --restricted --allow "$c"
  { [ "$r" = 2 ] && not_launched; } || { echo "  accepté à tort : [$c]"; bad=1; }
done
report badallow $bad

# Un interpréteur sans script ni module, un shell en ligne, un lanceur : tout passerait.
bad=0
for c in 'cmd /c' 'cmd /c build.bat' 'cmd /k' 'powershell -NoProfile' 'pwsh -EncodedCommand' \
  'pwsh -enc abc' 'powershell -Command ls' 'powershell -NoProfile -ExecutionPolicy Bypass -File a.ps1' \
  'node --eval' 'node -p 1' 'python -X dev' 'python -I' 'python -m -x' 'bash -x' 'sh -s' \
  'C:/Python312/python.exe -u' 'python3.12' 'ruby -w' 'git' 'npm' 'npx' 'uv' 'cargo' 'docker' \
  'env python x.py' 'xargs ls' 'sudo make' 'eval make' 'iex x' 'Start-Process x' 'wsl ls'; do
  run "$W" t 001 --restricted --allow "$c"
  { [ "$r" = 2 ] && not_launched; } || { echo "  accepté à tort : [$c]"; bad=1; }
done
report openended $bad

bad=0
for c in 'python -m unittest' 'python -m pytest -q' 'py -m pytest' 'python tests.py' \
  'C:/Python312/python.exe -m unittest' 'node --test' 'node test.js' 'bash tests/run.sh' \
  'powershell -NoProfile -File tests/a.ps1' 'pwsh -NonInteractive -File a.ps1 -Fast' \
  'ruby spec.rb' 'make' 'make test' 'ctest --test-dir build' 'cargo test' 'npm test' \
  'pytest' './run-tests.sh' 'git status'; do
  run "$W" t 001 --restricted --allow "$c"
  [ "$r" = 0 ] || { echo "  refusé à tort : [$c]"; bad=1; }
done
report buildtest $bad

run "$W" t 001 --restricted --allow 'make test' --allow 'make lint'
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

export FAKE_VIBE_MODE=nulls; run "$W" t 001
[ "$r" = 0 ] && line 'SESSION: inconnue' && line 'REFUS: 0' &&
  line 'CONSOMMATION: entree=? sortie=? cout_usd=?'
report nulls $?

export FAKE_VIBE_MODE=newversion; run "$W" t 001
[ "$r" = 0 ] && line 'VERSION: 3.9.0 (non essayée, attendu 3.2.0)'
report newversion $?

# Ménage : seuls les journaux du script, vieux de plus de 7 jours, disparaissent.
unset FAKE_VIBE_MODE
old() { mkdir -p "$TMPDIR/$1"; : > "$TMPDIR/$1/$2"; touch -t 202001010000 "$TMPDIR/$1"; }
old vibe-run-ancien prompt.txt
old vibe-run-autre notes.txt
old autre-dossier prompt.txt
mkdir -p "$TMPDIR/vibe-run-recent"; : > "$TMPDIR/vibe-run-recent/prompt.txt"
run "$W" t 001
[ "$r" = 0 ] && [ ! -e "$TMPDIR/vibe-run-ancien" ] && [ -d "$TMPDIR/vibe-run-autre" ] &&
  [ -d "$TMPDIR/autre-dossier" ] && [ -d "$TMPDIR/vibe-run-recent" ]
report cleanup $?

! grep -q $'\r' "$S"
report nocr $?

[ -f "$D/journaux" ] && while IFS= read -r j; do rm -rf "$j"; done < "$D/journaux"
rm -rf "$D"; exit $fail

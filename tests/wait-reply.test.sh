#!/usr/bin/env bash
S="$(dirname "$0")/../skills/delegating-to-vibe/scripts/wait-reply.sh"
D="$(mktemp -d)"; fail=0
check() { # nom code_attendu motif args...
  n=$1 c=$2 m=$3; shift 3; out=$(bash "$S" "$@" 2>&1); r=$?
  if [ "$r" = "$c" ] && [[ "$out" == *"$m"* ]]; then echo "ok $n"; else echo "FAIL $n: $r $out"; fail=1; fi
}
printf 'a\r\nVIBE-REPLY-END\r\n' > "$D/crlf.md"
printf 'a\nVIBE-REPLY-END\n\n\n'  > "$D/blank.md"
printf 'VIBE-REPLY-END\nsuite\n'  > "$D/mid.md"
printf 'a\n'                      > "$D/part.md"
printf '  VIBE-REPLY-END  '       > "$D/noeol.md"
mkdir "$D/avec espace"; cp "$D/blank.md" "$D/avec espace/r.md"
printf '\xff\xfe' > "$D/utf16.md"; printf 'VIBE-REPLY-END\r\n' | iconv -f ascii -t utf-16le >> "$D/utf16.md"
check crlf       0 "READY $D/crlf.md 2" "$D/crlf.md" 2 1
check blank      0 READY "$D/blank.md" 2 1
check noeol      0 "READY $D/noeol.md 1" "$D/noeol.md" 2 1
check spaces     0 READY "$D/avec espace/r.md" 2 1
check utf16      0 READY "$D/utf16.md" 2 1
check mid        2 "TIMEOUT incomplete" "$D/mid.md" 1 1
check incomplete 2 "TIMEOUT incomplete" "$D/part.md" 1 1
check missing    2 "TIMEOUT missing" "$D/none.md" 1 1
check noarg      64 "usage"
check badtime    64 "usage" "$D/crlf.md" abc
check badpoll    64 "usage" "$D/crlf.md" 2 0
( sleep 2; printf 'VIBE-REPLY-END\n' > "$D/late.md" ) &
check late       0 READY "$D/late.md" 10 1
rm -rf "$D"; exit $fail

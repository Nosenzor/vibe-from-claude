#!/usr/bin/env bash
# Attend qu'une réponse de Vibe soit complète, sans en afficher le contenu.
# Complète : la dernière ligne non vide vaut VIBE-REPLY-END.
# Codes : 0 prête, 2 délai expiré, 64 mauvais usage.

usage() {
  echo "usage: wait-reply.sh <reply> [timeout_s=300] [poll_s=5]" >&2
  exit 64
}

[ $# -ge 1 ] && [ $# -le 3 ] && [ -n "$1" ] || usage
reply=$1
timeout=${2:-300}
poll=${3:-5}
for n in "$timeout" "$poll"; do
  [[ $n =~ ^[1-9][0-9]*$ ]] || usage
done

# Retire les octets nuls, les CR et le BOM UTF-16 : une réponse UTF-16 reste lisible.
clean() { LC_ALL=C tr -d '\000\r\377\376' < "$reply"; }

complete() {
  [ -f "$reply" ] || return 1
  last=$(clean | LC_ALL=C awk 'NF { l = $0 }
    END { sub(/^\357\273\277/, "", l); gsub(/^[ \t]+|[ \t]+$/, "", l); print l }')
  [ "$last" = "VIBE-REPLY-END" ]
}

deadline=$((SECONDS + timeout))
while :; do
  if complete; then
    echo "READY $reply $(clean | LC_ALL=C awk 'END { print NR }')"
    exit 0
  fi
  left=$((deadline - SECONDS))
  [ "$left" -gt 0 ] || break
  sleep $((poll < left ? poll : left))
done

if [ -f "$reply" ]; then state=incomplete; else state=missing; fi
echo "TIMEOUT $state $reply"
exit 2

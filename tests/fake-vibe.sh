#!/usr/bin/env bash
# Fausse CLI Vibe pour les tests de run-vibe. Pilotée par FAKE_VIBE_MODE.
{
  printf '%s\n' "$@"
  echo "VIBE_TOOLS=${VIBE_TOOLS-unset}"
  echo "NESTED=${VIBE_TOOLS__BASH__ALLOWLIST-unset}"
  env | grep -i '^VIBE_' | sed 's/^/ENV /'
} > "$FAKE_VIBE_LOG"

wd= prompt= out=
while [ $# -gt 0 ]; do
  case $1 in
    --workdir) wd=$2; shift ;;
    --prompt-file) prompt=$2; shift ;;
    --output-dir) out=$2; shift ;;
  esac
  shift
done
brief=$(grep -o '\.vibe-exchange/[^ ]*-brief\.md' "$prompt")
reply="$wd/${brief%-brief.md}-reply.md"

mode=${FAKE_VIBE_MODE:-ready}
outcome=finished version=3.2.0 code=0
case $mode in
  denied)
    for _ in 1 2; do
      echo 'Tool call denied: file_system.bash (needs approval, which a headless run cannot give)' >&2
    done ;;
  partial) outcome=turn_limit code=3 ;;
  crash) echo boom >&2; exit 2 ;;
  newversion) version=3.9.0 ;;
esac

if [ "$mode" = partial ]; then
  printf 'debut\n' > "$reply"
else
  printf 'fait\nVIBE-REPLY-END\n' > "$reply"
fi

mkdir -p "$out"
cat > "$out/export.json" <<EOF
{
  "outcome": "$outcome",
  "stop_reason": null,
  "error": null,
  "session_id": "11111111-2222-3333-4444-555555555555",
  "usage": {
    "input_tokens": 10,
    "output_tokens": 5,
    "cached_input_tokens": 0,
    "total_tokens": 15
  },
  "cost_usd": 0.0,
  "config": {
    "outcome": "leurre",
    "session_id": "leurre"
  },
  "vibe_version": "$version",
  "exit_code": $code
}
EOF
# Run sans appel au modèle : champs nuls, des valeurs ne subsistent que plus bas.
[ "$mode" != nulls ] || cat > "$out/export.json" <<EOF
{
  "outcome": "finished",
  "session_id": null,
  "usage": null,
  "cost_usd": null,
  "config": {
    "session_id": "leurre"
  },
  "subagents": [
    {
      "session_id": "leurre",
      "usage": {
        "input_tokens": 999,
        "output_tokens": 999
      },
      "cost_usd": 9.9
    }
  ],
  "vibe_version": "$version",
  "exit_code": 0
}
EOF
# Export coupé en cours d'écriture.
[ "$mode" != truncated ] || printf '{
  "outcome": "finished",
' > "$out/export.json"
exit $code

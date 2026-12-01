# Fausse CLI Vibe pour les tests de run-vibe.ps1. Pilotee par FAKE_VIBE_MODE.
$tools = 'unset'
if ($null -ne $env:VIBE_TOOLS) { $tools = $env:VIBE_TOOLS }
$nested = 'unset'
if ($null -ne $env:VIBE_TOOLS__BASH__ALLOWLIST) { $nested = $env:VIBE_TOOLS__BASH__ALLOWLIST }
$log = @($args | ForEach-Object { [string]$_ }) + "VIBE_TOOLS=$tools" + "NESTED=$nested"
$log += @(Get-ChildItem Env: | Where-Object { $_.Name -like 'VIBE_*' } | ForEach-Object { "ENV $($_.Name)=$($_.Value)" })
[IO.File]::WriteAllLines($env:FAKE_VIBE_LOG, [string[]]$log)

$wd = $null; $prompt = $null; $out = $null
for ($i = 0; $i -lt $args.Count; $i++) {
    switch ($args[$i]) {
        '--workdir' { $wd = $args[$i + 1] }
        '--prompt-file' { $prompt = $args[$i + 1] }
        '--output-dir' { $out = $args[$i + 1] }
    }
}
$text = [IO.File]::ReadAllText($prompt)
$brief = [regex]::Match($text, '\.vibe-exchange/\S+-brief\.md').Value
$reply = Join-Path $wd ($brief -replace '-brief\.md$', '-reply.md')

$mode = 'ready'
if ($env:FAKE_VIBE_MODE) { $mode = $env:FAKE_VIBE_MODE }
$outcome = 'finished'; $version = '3.2.0'; $code = 0
switch ($mode) {
    'denied' {
        1..2 | ForEach-Object {
            [Console]::Error.WriteLine('Tool call denied: file_system.bash (needs approval, which a headless run cannot give)')
        }
    }
    'partial' { $outcome = 'turn_limit'; $code = 3 }
    'crash' { [Console]::Error.WriteLine('boom'); exit 2 }
    'newversion' { $version = '3.9.0' }
}

if ($mode -eq 'partial') { [IO.File]::WriteAllText($reply, "debut`n") }
else { [IO.File]::WriteAllText($reply, "fait`nVIBE-REPLY-END`n") }

New-Item -ItemType Directory -Force $out | Out-Null
$json = @"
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
"@
# Run sans appel au modele : champs nuls, des valeurs ne subsistent que plus bas.
if ($mode -eq 'nulls') {
    $json = @"
{
  "outcome": "finished",
  "session_id": null,
  "usage": null,
  "cost_usd": null,
  "subagents": [{ "session_id": "leurre", "usage": { "input_tokens": 999, "output_tokens": 999 }, "cost_usd": 9.9 }],
  "vibe_version": "$version",
  "exit_code": 0
}
"@
}
# Export coupe en cours d'ecriture.
if ($mode -eq 'truncated') { $json = "{`n  `"outcome`": `"finished`",`n" }
[IO.File]::WriteAllText((Join-Path $out 'export.json'), $json)
exit $code

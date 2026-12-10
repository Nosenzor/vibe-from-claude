$S = Join-Path $PSScriptRoot '..\skills\delegating-to-vibe\scripts\run-vibe.ps1'
$Fake = Join-Path $PSScriptRoot 'fake-vibe.cmd'
$D = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString())
New-Item -ItemType Directory -Path $D | Out-Null
$script:fail = 0
$script:journals = @()

Get-ChildItem Env: | Where-Object { $_.Name -like 'VIBE_TOOLS*' -or $_.Name -eq 'FAKE_VIBE_MODE' } |
    ForEach-Object { Remove-Item "Env:$($_.Name)" }
$env:DELEGATE_VIBE_BIN = $Fake
$Log = Join-Path $D 'log'
$env:FAKE_VIBE_LOG = $Log
# Les journaux des essais restent a l'ecart de ceux de l'utilisateur.
$oldTemp = $env:TEMP, $env:TMP
$Tmp = Join-Path $D 'tmp'
New-Item -ItemType Directory -Path $Tmp | Out-Null
$env:TEMP = $Tmp; $env:TMP = $Tmp
$e = [char]0xE9
$W = Join-Path $D "wt ${e}t${e} espace"
New-Item -ItemType Directory -Path (Join-Path $W '.vibe-exchange\t') | Out-Null
[IO.File]::WriteAllText((Join-Path $W '.vibe-exchange\t\001-brief.md'), "brief`n")
$Reply = Join-Path $W '.vibe-exchange\t\001-reply.md'
$ID = '11111111-2222-3333-4444-555555555555'
$Base = @('-Worktree', $W, '-Task', 't', '-Number', '001')

function Clear-Run { Remove-Item -LiteralPath $Reply, $Log -ErrorAction SilentlyContinue }
function Invoke-Launch([string[]]$ScriptArgs) {
    $errFile = Join-Path $D 'err'
    $script:out = @(& powershell.exe -NoProfile -File $S @ScriptArgs 2>$errFile)
    $script:r = $LASTEXITCODE
    $script:err = [string](Get-Content -LiteralPath $errFile -Raw)
    foreach ($l in $script:out) {
        if ($l -like 'JOURNAUX: *') { $script:journals += $l.Substring(10) }
    }
}
function Invoke-Run([string[]]$ScriptArgs) { Clear-Run; Invoke-Launch $ScriptArgs }
function Test-Line([string]$Text) { $script:out -ccontains $Text }
function Get-Log { @(Get-Content -LiteralPath $Log -Encoding UTF8) }
function Test-Pair([string]$Flag, [string]$Value) {
    $l = Get-Log
    for ($i = 0; $i -lt $l.Count - 1; $i++) {
        if ($l[$i] -ceq $Flag -and $l[$i + 1] -ceq $Value) { return $true }
    }
    $false
}
function Test-NotLaunched { -not (Test-Path -LiteralPath $Log) }
function Write-Case([string]$Name, [bool]$Ok) {
    if ($Ok) { "ok $Name" }
    else { "FAIL ${Name}: code=$script:r out=$($script:out -join ' / ') err=$script:err"; $script:fail = 1 }
}

Invoke-Run $Base
Write-Case 'ready' ($r -eq 0 -and (Test-Line 'ETAT: READY') -and (Test-Line 'ISSUE: finished (code 0)') -and
    (Test-Line "SESSION: $ID") -and (Test-Line 'REFUS: 0') -and
    (Test-Line 'CONSOMMATION: entree=10 sortie=5 cout_usd=0.0') -and (Test-Line 'VERSION: 3.2.0') -and
    (Test-Line 'MODE: auto-approve') -and $out.Count -eq 8)

$l = Get-Log
$ok = ($l -ccontains '--auto-approve') -and -not ($l -ccontains '--approval-policy') -and
    @($l -ceq '--enabled-tools').Count -eq 4 -and
    (Test-Pair '--max-turns' '100') -and (Test-Pair '--time-limit' '3600') -and (Test-Pair '--max-price' '1') -and
    ($l -ccontains '--output-dir') -and ($l -ccontains '--prompt-file') -and ($l -ccontains 'VIBE_TOOLS=unset') -and
    -not ($l -match '^--(yolo|smart-approve|trust|add-dir|continue)')
foreach ($t in 'read_file', 'write_file', 'edit', 'bash') { $ok = $ok -and (Test-Pair '--enabled-tools' $t) }
Write-Case 'flags' $ok
Write-Case 'workdir' (Test-Pair '--workdir' (Resolve-Path -LiteralPath $W).ProviderPath)

$j = @($out -like 'JOURNAUX: *') | ForEach-Object { $_.Substring(10) } | Select-Object -First 1
Write-Case 'journaux' ([bool]$j -and (Test-Path -LiteralPath (Join-Path $j 'export.json')) -and
    -not $j.StartsWith($W))

# En mode restreint, chaque liste est redefinie : la configuration de l'utilisateur ne
# rouvre rien. Restent les commandes de lecture d'origine de Vibe, et la commande ouverte.
$posix = '"cd","echo","git diff","git log","git status","tree","whoami","basename","cat","comm","cut","date","diff","dirname","du","file","find","fmt","fold","grep","head","join","jq","less","ls","md5sum","more","nl","od","paste","pwd","readlink","sha1sum","sha256sum","shasum","sort","stat","sum","tac","tail","tr","uname","uniq","wc","which"'
$windows = '"cd","echo","git diff","git log","git status","tree","whoami","dir","findstr","more","type","ver","where"'
function Get-Tools([string]$Opened) {
    $p = '{"permission":"ask","allowlist":[' + $posix + $Opened + ']}'
    $w = '{"permission":"ask","allowlist":[' + $windows + $Opened + ']}'
    $none = '{"allowlist":[]}'
    'VIBE_TOOLS={"bash":' + $w + ',"powershell":' + $w + ',"git_bash":' + $p +
        ',"read_file":' + $none + ',"write_file":' + $none + ',"edit":' + $none + '}'
}

Invoke-Run ($Base + @('-Restricted'))
$l = Get-Log
Write-Case 'restricted' ($r -eq 0 -and (Test-Line 'MODE: restreint') -and
    (Test-Pair '--approval-policy' 'accept-edits') -and -not ($l -ccontains '--auto-approve') -and
    @($l -ceq '--enabled-tools').Count -eq 4 -and ($l -ccontains (Get-Tools '')))

Invoke-Run ($Base + @('-Allow', 'make test'))
Write-Case 'allowdefault' ($r -eq 2 -and (Test-NotLaunched) -and $err.Contains('-Restricted'))

Invoke-Run ($Base + @('-Restricted', '-Restricted'))
Write-Case 'tworestricted' ($r -eq 2 -and (Test-NotLaunched))

Invoke-Run ($Base + @('-Restricted', '-Allow', 'python -m unittest'))
Write-Case 'allow' ($r -eq 0 -and ((Get-Log) -ccontains (Get-Tools ',"python -m unittest"')))

$env:VIBE_TOOLS = 'x'; $env:VIBE_TOOLS__BASH__ALLOWLIST = 'y'
Invoke-Run $Base
Remove-Item Env:VIBE_TOOLS, Env:VIBE_TOOLS__BASH__ALLOWLIST
Write-Case 'inherited' ($r -eq 0 -and ((Get-Log) -ccontains 'VIBE_TOOLS=unset') -and ((Get-Log) -ccontains 'NESTED=unset'))

# Vibe lit toute sa configuration depuis l'environnement.
function Test-Forced {
    $l = Get-Log
    ($l -ccontains 'ENV VIBE_ENABLE_AUTO_APPROVE=false') -and ($l -ccontains 'ENV VIBE_BYPASS_TOOL_PERMISSIONS=false')
}
$env:VIBE_BYPASS_TOOL_PERMISSIONS = 'true'; $env:VIBE_AGENT_PATHS = 'x'
$env:vibe_mcp_servers = 'y'; $env:VIBE_HOME = 'chez-moi'
function Test-CleanEnv {
    ((Get-Log) -ccontains 'ENV VIBE_HOME=chez-moi') -and
        -not ((Get-Log) -match '^ENV (VIBE_AGENT_PATHS|VIBE_MCP_SERVERS)=')
}
Invoke-Run $Base
Write-Case 'environment' ($r -eq 0 -and (Test-CleanEnv) -and
    ((Get-Log) -ccontains 'ENV VIBE_ENABLE_AUTO_APPROVE=true') -and
    -not ((Get-Log) -match '^ENV VIBE_BYPASS_TOOL_PERMISSIONS='))
Invoke-Run ($Base + @('-Restricted'))
Write-Case 'restrictedenv' ($r -eq 0 -and (Test-CleanEnv) -and (Test-Forced))
Remove-Item Env:VIBE_BYPASS_TOOL_PERMISSIONS, Env:VIBE_AGENT_PATHS, Env:vibe_mcp_servers, Env:VIBE_HOME

# Sans rien heriter : la configuration de l'utilisateur ne doit pas rouvrir les droits.
Invoke-Run ($Base + @('-Restricted'))
Write-Case 'forced' ($r -eq 0 -and (Test-Forced))

Invoke-Run ($Base + @('-Resume', $ID))
Write-Case 'resume' ($r -eq 0 -and (Test-Pair '--resume' $ID))

Invoke-Run ($Base + @('-TimeLimit', '7200'))
Write-Case 'timelimit' ($r -eq 0 -and (Test-Pair '--time-limit' '7200') -and -not (Test-Pair '--time-limit' '3600'))

$bad = $false
foreach ($v in 'abc', '0', '-5', '1.5', '1234567') {
    Invoke-Run ($Base + @('-TimeLimit', $v))
    if ($r -ne 2 -or -not (Test-NotLaunched)) { "  accepte a tort : [$v]"; $bad = $true }
}
Invoke-Run ($Base + @('-TimeLimit', '60', '-TimeLimit', '90'))
if ($r -ne 2 -or -not (Test-NotLaunched)) { $bad = $true }
Write-Case 'badtimelimit' (-not $bad)

Invoke-Run ($Base + @('-MaxTurns', '250'))
Write-Case 'maxturns' ($r -eq 0 -and (Test-Pair '--max-turns' '250') -and -not (Test-Pair '--max-turns' '100'))

$bad = $false
foreach ($v in 'abc', '0', '-5', '1.5', '12345') {
    Invoke-Run ($Base + @('-MaxTurns', $v))
    if ($r -ne 2 -or -not (Test-NotLaunched)) { "  accepte a tort : [$v]"; $bad = $true }
}
Invoke-Run ($Base + @('-MaxTurns', '40', '-MaxTurns', '50'))
if ($r -ne 2 -or -not (Test-NotLaunched)) { $bad = $true }
Write-Case 'badmaxturns' (-not $bad)

# Avancement : lu dans la liste que Vibe coche, sans que Claude l'ouvre.
$todo = Join-Path $W '.vibe-exchange\t\001-todo.md'
function Get-Progress { @($script:out | Where-Object { $_ -like 'AVANCEMENT*' }) -join '|' }
$utf8bom = New-Object Text.UTF8Encoding($true)
[IO.File]::WriteAllText($todo, "- [x] une`r`n* [X] deux`r`n- [ ] trois ${e}t${e}`r`n  - [ ] quatre`r`ntexte [x] ignore`r`n", $utf8bom)
Invoke-Run $Base
Write-Case 'progress' ($r -eq 0 -and (Test-Line "AVANCEMENT: 2/4, prochaine : trois ${e}t${e}"))
[IO.File]::WriteAllText($todo, "- [x] une`n- [x] deux`n"); Invoke-Run $Base
Write-Case 'progressdone' ((Get-Progress) -ceq 'AVANCEMENT: 2/2')
[IO.File]::WriteAllText($todo, "rien a cocher`n"); Invoke-Run $Base
Write-Case 'progressempty' ((Get-Progress) -ceq "AVANCEMENT: aucune ${e}tape lisible")
[IO.File]::WriteAllText($todo, "- [ ] $('x' * 200)`n"); Invoke-Run $Base
Write-Case 'progresslong' ((Get-Progress) -ceq "AVANCEMENT: 0/1, prochaine : $('x' * 100)")
[IO.File]::WriteAllText($todo, "- [x] une`n- [ ] deux`n"); $env:FAKE_VIBE_MODE = 'crash'; Invoke-Run $Base; Remove-Item Env:FAKE_VIBE_MODE
Write-Case 'progresscrash' (Test-Line 'AVANCEMENT: 1/2, prochaine : deux')
Remove-Item -LiteralPath $todo; Invoke-Run $Base
Write-Case 'noprogress' ((Get-Progress) -ceq '')

Invoke-Run ($Base + @('-Resume', 'abc'))
Write-Case 'badresume' ($r -eq 2 -and (Test-NotLaunched))

# Dans le meme processus : les guillemets et la chaine vide arrivent intacts.
$bad = $false
$commands = 'python', 'bash', 'python -c', 'python -m', 'node -e', 'a; b', 'a && b', 'a | b',
    'a > f', 'a < f', 'echo "x"', 'a\b', 'echo $X', 'a `b`', "a`nb", ''
foreach ($c in $commands) {
    Clear-Run
    $null = & $S -Worktree $W -Task t -Number 001 -Restricted -Allow $c
    $script:r = $LASTEXITCODE
    if ($r -ne 2 -or -not (Test-NotLaunched)) { "  accepte a tort : [$c]"; $bad = $true }
}
Write-Case 'badallow' (-not $bad)

# Un interpreteur sans script ni module, un shell en ligne, un lanceur : tout passerait.
$bad = $false
$commands = 'cmd /c', 'cmd /c build.bat', 'cmd /k', 'powershell -NoProfile', 'pwsh -EncodedCommand',
    'pwsh -enc abc', 'powershell -Command ls', 'powershell -NoProfile -ExecutionPolicy Bypass -File a.ps1',
    'node --eval', 'node -p 1', 'python -X dev', 'python -I', 'python -m -x', 'bash -x', 'sh -s',
    'C:/Python312/python.exe -u', 'python3.12', 'ruby -w', 'git', 'npm', 'npx', 'uv', 'cargo', 'docker',
    'env python x.py', 'xargs ls', 'sudo make', 'eval make', 'iex x', 'Start-Process x', 'wsl ls'
foreach ($c in $commands) {
    Clear-Run
    $null = & $S -Worktree $W -Task t -Number 001 -Restricted -Allow $c
    $script:r = $LASTEXITCODE
    if ($r -ne 2 -or -not (Test-NotLaunched)) { "  accepte a tort : [$c]"; $bad = $true }
}
Write-Case 'openended' (-not $bad)

$bad = $false
$commands = 'python -m unittest', 'python -m pytest -q', 'py -m pytest', 'python tests.py',
    'C:/Python312/python.exe -m unittest', 'node --test', 'node test.js', 'bash tests/run.sh',
    'powershell -NoProfile -File tests/a.ps1', 'pwsh -NonInteractive -File a.ps1 -Fast',
    'ruby spec.rb', 'make', 'make test', 'ctest --test-dir build', 'cargo test', 'npm test',
    'pytest', './run-tests.sh', 'git status'
foreach ($c in $commands) {
    Invoke-Run ($Base + @('-Restricted', '-Allow', $c))
    if ($r -ne 0) { "  refuse a tort : [$c]"; $bad = $true }
}
Write-Case 'buildtest' (-not $bad)

Invoke-Run ($Base + @('-Restricted', '-Allow', 'make test', '-Allow', 'make lint'))
Write-Case 'twoallow' ($r -eq 2 -and (Test-NotLaunched))

Invoke-Run @('-Worktree', $W, '-Task', '../x', '-Number', '001'); $first = $r
Invoke-Run @('-Worktree', $W, '-Task', 't', '-Number', '1')
Write-Case 'badtask' ($first -eq 2 -and $r -eq 2 -and (Test-NotLaunched))

Invoke-Run @('-Worktree', $W, '-Task', 't', '-Number', '002')
Write-Case 'nobrief' ($r -eq 2 -and (Test-NotLaunched) -and $err.Contains('run-vibe:'))

Clear-Run
[IO.File]::WriteAllText($Reply, "ancienne`nVIBE-REPLY-END`n")
Invoke-Launch $Base
Write-Case 'stale' ($r -eq 2 -and (Test-NotLaunched) -and (Get-Content -LiteralPath $Reply) -ccontains 'ancienne')

$env:DELEGATE_VIBE_BIN = 'C:\introuvable\vibe.exe'
Invoke-Run $Base
Write-Case 'nocli' ($r -eq 2 -and $err.Contains('CLI Vibe introuvable'))
$env:DELEGATE_VIBE_BIN = $Fake

$env:FAKE_VIBE_MODE = 'denied'; Invoke-Run $Base
Write-Case 'denied' ($r -eq 0 -and (Test-Line 'REFUS: 2') -and
    @($out -clike '- Tool call denied: file_system.bash*').Count -eq 2)

$env:FAKE_VIBE_MODE = 'partial'; Invoke-Run $Base
Write-Case 'partial' ($r -eq 1 -and (Test-Line 'ETAT: INCOMPLET') -and (Test-Line 'ISSUE: turn_limit (code 3)'))

$env:FAKE_VIBE_MODE = 'crash'; Invoke-Run $Base
Write-Case 'crash' ($r -eq 1 -and (Test-Line 'ETAT: ABSENT') -and (Test-Line 'ISSUE: inconnue (code 2)') -and
    (Test-Line 'SESSION: inconnue') -and (Test-Line 'REFUS: inconnu') -and -not (Test-Line 'REFUS: 0') -and
    (Test-Line 'CONSOMMATION: entree=? sortie=? cout_usd=?') -and (Test-Line 'VERSION: inconnue') -and
    (Test-Line '--- stderr (fin)') -and [bool]($out -clike '*boom*'))

$env:FAKE_VIBE_MODE = 'truncated'; Invoke-Run $Base
Write-Case 'truncated' ($r -eq 0 -and (Test-Line 'ETAT: READY') -and (Test-Line 'REFUS: inconnu') -and
    -not (Test-Line 'REFUS: 0') -and (Test-Line 'ISSUE: inconnue (code 0)') -and (Test-Line '--- stderr (fin)'))

$env:FAKE_VIBE_MODE = 'nulls'; Invoke-Run $Base
Write-Case 'nulls' ($r -eq 0 -and (Test-Line 'SESSION: inconnue') -and (Test-Line 'REFUS: 0') -and
    (Test-Line 'CONSOMMATION: entree=? sortie=? cout_usd=?'))

$env:FAKE_VIBE_MODE = 'newversion'; Invoke-Run $Base
Write-Case 'newversion' ($r -eq 0 -and (Test-Line "VERSION: 3.9.0 (non essay${e}e, attendu 3.2.0)"))

# Menage : seuls les journaux du script, vieux de plus de 7 jours, disparaissent.
Remove-Item Env:FAKE_VIBE_MODE
function New-Journal([string]$Name, [string]$File, [int]$Days) {
    $dir = Join-Path $Tmp $Name
    New-Item -ItemType Directory -Path $dir | Out-Null
    [IO.File]::WriteAllText((Join-Path $dir $File), 'x')
    (Get-Item -LiteralPath $dir).LastWriteTime = (Get-Date).AddDays(-$Days)
}
New-Journal 'vibe-run-ancien' 'prompt.txt' 10
New-Journal 'vibe-run-autre' 'notes.txt' 10
New-Journal 'autre-dossier' 'prompt.txt' 10
New-Journal 'vibe-run-recent' 'prompt.txt' 2
Invoke-Run $Base
Write-Case 'cleanup' ($r -eq 0 -and -not (Test-Path (Join-Path $Tmp 'vibe-run-ancien')) -and
    (Test-Path (Join-Path $Tmp 'vibe-run-autre')) -and (Test-Path (Join-Path $Tmp 'autre-dossier')) -and
    (Test-Path (Join-Path $Tmp 'vibe-run-recent')))
$env:TEMP = $oldTemp[0]; $env:TMP = $oldTemp[1]

Remove-Item Env:DELEGATE_VIBE_BIN, Env:FAKE_VIBE_LOG
foreach ($p in $script:journals) { Remove-Item -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue }
Remove-Item -LiteralPath $D -Recurse -Force
exit $script:fail

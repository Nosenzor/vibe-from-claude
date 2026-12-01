$S = Join-Path $PSScriptRoot '..\skills\delegating-to-vibe\scripts\run-vibe.ps1'
$Fake = Join-Path $PSScriptRoot 'fake-vibe.ps1'
$D = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString())
New-Item -ItemType Directory -Path $D | Out-Null
$script:fail = 0
$script:journals = @()

Get-ChildItem Env: | Where-Object { $_.Name -like 'VIBE_TOOLS*' -or $_.Name -eq 'FAKE_VIBE_MODE' } |
    ForEach-Object { Remove-Item "Env:$($_.Name)" }
$env:DELEGATE_VIBE_BIN = $Fake
$Log = Join-Path $D 'log'
$env:FAKE_VIBE_LOG = $Log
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
    $out.Count -eq 7)

$l = Get-Log
$ok = (Test-Pair '--approval-policy' 'accept-edits') -and
    @($l -ceq '--enabled-tools').Count -eq 4 -and
    (Test-Pair '--max-turns' '30') -and (Test-Pair '--time-limit' '600') -and (Test-Pair '--max-price' '1') -and
    ($l -ccontains '--output-dir') -and ($l -ccontains '--prompt-file') -and ($l -ccontains 'VIBE_TOOLS=unset') -and
    -not ($l -match '^--(auto-approve|yolo|smart-approve|trust|add-dir|continue)')
foreach ($t in 'read_file', 'write_file', 'edit', 'bash') { $ok = $ok -and (Test-Pair '--enabled-tools' $t) }
Write-Case 'flags' $ok

$j = @($out -like 'JOURNAUX: *') | ForEach-Object { $_.Substring(10) } | Select-Object -First 1
Write-Case 'journaux' ([bool]$j -and (Test-Path -LiteralPath (Join-Path $j 'export.json')) -and
    -not $j.StartsWith($W))

Invoke-Run ($Base + @('-Allow', 'python -m unittest'))
$a = '{"allowlist_extra":["python -m unittest"]}'
Write-Case 'allow' ($r -eq 0 -and ((Get-Log) -ccontains "VIBE_TOOLS={`"bash`":$a,`"powershell`":$a,`"git_bash`":$a}"))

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
Invoke-Run $Base
Remove-Item Env:VIBE_BYPASS_TOOL_PERMISSIONS, Env:VIBE_AGENT_PATHS, Env:vibe_mcp_servers, Env:VIBE_HOME
Write-Case 'environment' ($r -eq 0 -and (Test-Forced) -and ((Get-Log) -ccontains 'ENV VIBE_HOME=chez-moi') -and
    -not ((Get-Log) -match '^ENV (VIBE_AGENT_PATHS|VIBE_MCP_SERVERS)='))

# Sans rien heriter : la configuration de l'utilisateur ne doit pas rouvrir les droits.
Invoke-Run $Base
Write-Case 'forced' ($r -eq 0 -and (Test-Forced))

Invoke-Run ($Base + @('-Resume', $ID))
Write-Case 'resume' ($r -eq 0 -and (Test-Pair '--resume' $ID))

Invoke-Run ($Base + @('-Resume', 'abc'))
Write-Case 'badresume' ($r -eq 2 -and (Test-NotLaunched))

# Dans le meme processus : les guillemets et la chaine vide arrivent intacts.
$bad = $false
$commands = 'python', 'bash', 'python -c', 'python -m', 'node -e', 'a; b', 'a && b', 'a | b',
    'a > f', 'a < f', 'echo "x"', 'a\b', 'echo $X', 'a `b`', "a`nb", ''
foreach ($c in $commands) {
    Clear-Run
    $null = & $S -Worktree $W -Task t -Number 001 -Allow $c
    $script:r = $LASTEXITCODE
    if ($r -ne 2 -or -not (Test-NotLaunched)) { "  accepte a tort : [$c]"; $bad = $true }
}
Write-Case 'badallow' (-not $bad)

Invoke-Run ($Base + @('-Allow', 'make test', '-Allow', 'make lint'))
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

$env:FAKE_VIBE_MODE = 'newversion'; Invoke-Run $Base
Write-Case 'newversion' ($r -eq 0 -and (Test-Line "VERSION: 3.9.0 (non essay${e}e, attendu 3.2.0)"))

Remove-Item Env:FAKE_VIBE_MODE, Env:DELEGATE_VIBE_BIN, Env:FAKE_VIBE_LOG
foreach ($p in $script:journals) { Remove-Item -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue }
Remove-Item -LiteralPath $D -Recurse -Force
exit $script:fail

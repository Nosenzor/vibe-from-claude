# Lance la CLI Vibe sans interface sur un brief et n'affiche qu'un résumé.
# Codes : 0 réponse complète, 1 autre résultat après lancement, 2 lancement refusé.
# Par défaut Vibe approuve tout ; -Restricted refuse ce qui demanderait une approbation.
# Les arguments sont lus à la main : aucune invite, et le code 2 pour tout mauvais usage.
$ErrorActionPreference = 'Continue'
$tested = '3.2.0'
$usage = 'usage: run-vibe.ps1 -Worktree <chemin> -Task <tache> -Number <NNN> [-Restricted [-Allow <commande>]] [-Resume <session_id>] [-TimeLimit <secondes>] [-MaxTurns <tours>]'

function Stop-Run([string]$Reason) {
    [Console]::Error.WriteLine("run-vibe: $Reason")
    exit 2
}

$names = '-worktree', '-task', '-number', '-allow', '-resume', '-timelimit', '-maxturns'
$p = @{}
$restricted = $false
for ($i = 0; $i -lt $args.Count; $i += 2) {
    $key = ([string]$args[$i]).ToLowerInvariant()
    if ($key -eq '-restricted') {
        if ($restricted) { Stop-Run $usage }
        $restricted = $true
        # Option sans valeur : l'argument suivant est une option.
        $i--
        continue
    }
    if ($names -notcontains $key -or $p.ContainsKey($key) -or $i + 1 -ge $args.Count) { Stop-Run $usage }
    $p[$key] = [string]$args[$i + 1]
}
foreach ($key in '-worktree', '-task', '-number') {
    if (-not $p[$key]) { Stop-Run $usage }
}
if ($p.ContainsKey('-allow') -and -not $restricted) {
    Stop-Run "-Allow ne vaut qu'avec -Restricted : sans lui, tout est déjà approuvé"
}
$timeLimit = '3600'
if ($p.ContainsKey('-timelimit')) { $timeLimit = $p['-timelimit'] }
if ($timeLimit -notmatch '^[1-9][0-9]{0,5}\z') { Stop-Run "durée attendue en secondes : $timeLimit" }
$maxTurns = '100'
if ($p.ContainsKey('-maxturns')) { $maxTurns = $p['-maxturns'] }
if ($maxTurns -notmatch '^[1-9][0-9]{0,3}\z') { Stop-Run "nombre de tours attendu : $maxTurns" }
$task = $p['-task']
$number = $p['-number']

if ($task -notmatch '^[A-Za-z0-9][A-Za-z0-9._-]*\z') { Stop-Run "nom de tâche invalide : $task" }
if ($number -notmatch '^[0-9]{3}\z') { Stop-Run "numéro attendu sur trois chiffres : $number" }
$uuid = '^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}\z'
if ($p.ContainsKey('-resume') -and $p['-resume'] -notmatch $uuid) {
    Stop-Run "identifiant de session invalide : $($p['-resume'])"
}

# La commande ouverte vaut préfixe : rien qui chaîne, redirige ou laisse la suite libre.
$allow = $null
if ($p.ContainsKey('-allow')) {
    $allow = $p['-allow']
    foreach ($c in '"', '\', ';', '&', '|', '<', '>', '$', '`', "`n", "`r") {
        if ($allow.Contains($c)) { Stop-Run "caractère interdit dans la commande ouverte : $allow" }
    }
    $words = @($allow.ToLowerInvariant() -split '\s+' | Where-Object { $_ })
    if ($words.Count -eq 0) { Stop-Run 'commande ouverte vide' }
    $first = ($words[0] -split '/')[-1] -replace '\.exe$', ''
    if ('-c', '-m', '-e', '-command' -contains $words[-1]) {
        Stop-Run "commande ouverte sans fin déterminée : $allow"
    }
    # Un lanceur exécute ce qu'on lui donne ensuite.
    $launchers = 'env', 'xargs', 'sudo', 'doas', 'eval', 'exec', 'call', 'start', 'start-process',
        'iex', 'invoke-expression', 'cmd', 'wsl', 'ssh'
    if ($launchers -contains $first) { Stop-Run "lanceur de commandes refusé : $allow" }
    # Seuls, ces outils ouvriraient toutes leurs sous-commandes.
    $tools = 'git', 'npm', 'npx', 'pnpm', 'yarn', 'pip', 'pip3', 'uv', 'uvx', 'cargo', 'dotnet', 'go',
        'docker', 'deno', 'bun', 'winget', 'choco'
    if ($words.Count -eq 1 -and $tools -contains $first) { Stop-Run "sous-commande attendue : $allow" }
    # Un interpréteur n'est ouvert qu'avec ce qu'il exécute : la suite ne peut plus être
    # que des arguments de ce script ou de ce module.
    $second = [string]$words[1]
    switch -regex ($first) {
        '^(python[0-9.]*|py)$' {
            if ($second -eq '-m') { $target = [string]$words[2] -match '^[a-z_]' }
            else { $target = $second -match '^[^-].*\.py$' }
            break
        }
        '^node$' { $target = $second -eq '--test' -or $second -match '^[^-].*\.[cm]?js$'; break }
        '^(bash|sh)$' { $target = $second -match '^[^-].*\.sh$'; break }
        '^ruby$' { $target = $second -match '^[^-].*\.rb$'; break }
        '^perl$' { $target = $second -match '^[^-].*\.pl$'; break }
        '^(powershell|pwsh)$' {
            $n = 1
            while ('-noprofile', '-noninteractive' -contains $words[$n]) { $n++ }
            $target = $words[$n] -eq '-file' -and [string]$words[$n + 1] -match '^[^-].*\.ps1$'
            break
        }
        default { $target = $true }
    }
    if (-not $target) { Stop-Run "interpréteur sans script ni module à exécuter : $allow" }
}

if (-not (Test-Path -LiteralPath $p['-worktree'] -PathType Container)) {
    Stop-Run "worktree introuvable : $($p['-worktree'])"
}
$worktree = (Resolve-Path -LiteralPath $p['-worktree']).ProviderPath.TrimEnd('\', '/')
$exchange = Join-Path $worktree ".vibe-exchange\$task"
$brief = Join-Path $exchange "$number-brief.md"
$reply = Join-Path $exchange "$number-reply.md"
if (-not (Test-Path -LiteralPath $brief -PathType Leaf)) { Stop-Run "brief introuvable : $brief" }
if (Test-Path -LiteralPath $reply) { Stop-Run "réponse déjà présente, prends le numéro suivant : $reply" }

if ($env:DELEGATE_VIBE_BIN) {
    $bin = $env:DELEGATE_VIBE_BIN
} else {
    $found = Get-Command vibe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($found) { $bin = $found.Source } else { $bin = Join-Path $HOME '.local\bin\vibe.exe' }
}
if (-not (Test-Path -LiteralPath $bin -PathType Leaf)) { Stop-Run "CLI Vibe introuvable : $bin" }

# Les journaux contiennent du code du dépôt : ceux de plus de 7 jours sont effacés.
# Seuls les dossiers écrits par ce script (nom et prompt.txt) sont concernés.
$limit = (Get-Date).AddDays(-7)
Get-ChildItem -LiteralPath ([IO.Path]::GetTempPath()) -Directory -Filter 'vibe-run-*' -ErrorAction SilentlyContinue |
    Where-Object {
        $_.LastWriteTime -lt $limit -and
        -not ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) -and
        (Test-Path -LiteralPath (Join-Path $_.FullName 'prompt.txt') -PathType Leaf)
    } |
    Remove-Item -Recurse -Force -ErrorAction SilentlyContinue

# Hors du worktree : Vibe ne peut pas réécrire les journaux.
$run =Join-Path ([IO.Path]::GetTempPath()) ('vibe-run-' + [guid]::NewGuid().ToString('N').Substring(0, 12))
New-Item -ItemType Directory -Path $run -ErrorAction Stop | Out-Null
$prompt = Join-Path $run 'prompt.txt'
[IO.File]::WriteAllText($prompt, "Lis .vibe-exchange/$task/$number-brief.md et suis-le.")

if ($restricted) { $mode = 'restreint'; $approval = '--approval-policy', 'accept-edits' }
else { $mode = 'auto-approve'; $approval = @('--auto-approve') }
$cli = @('--workdir', $worktree, '--prompt-file', $prompt) + $approval + @(
    '--enabled-tools', 'read_file', '--enabled-tools', 'write_file',
    '--enabled-tools', 'edit', '--enabled-tools', 'bash',
    '--max-turns', $maxTurns, '--time-limit', $timeLimit, '--max-price', '1',
    '--output', 'text', '--output-dir', $run)
if ($p.ContainsKey('-resume')) { $cli += '--resume', $p['-resume'] }

# Vibe lit toute sa configuration depuis les variables VIBE_* : aucune n'est héritée
# du shell, sauf VIBE_HOME, qui désigne le dossier de l'utilisateur.
$saved = @{}
Get-ChildItem Env: | Where-Object { $_.Name -like 'VIBE_*' -and $_.Name -ne 'VIBE_HOME' } | ForEach-Object {
    $saved[$_.Name] = $_.Value
    Remove-Item "Env:$($_.Name)"
}
$encoding = $null
try { $encoding = [Console]::OutputEncoding; [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
$stdout = New-Object System.Collections.Generic.List[string]
$stderr = New-Object System.Collections.Generic.List[string]
try {
    # Ces variables priment sur config.toml : le mode ne dépend que de l'appel.
    if ($restricted) {
        $env:VIBE_ENABLE_AUTO_APPROVE = 'false'
        $env:VIBE_BYPASS_TOOL_PERMISSIONS = 'false'
    } else {
        $env:VIBE_ENABLE_AUTO_APPROVE = 'true'
    }
    if ($restricted) {
        # config.toml peut déjà autoriser « rm » ou « python3 », et écrire ailleurs. Définir
        # « allowlist » écarte aussi son « allowlist_extra », qu'une liste ajoutée ne ferait
        # que compléter. On redonne donc la liste de lecture d'origine de Vibe 3.2.0.
        $posix = '"cd","echo","git diff","git log","git status","tree","whoami","basename","cat","comm","cut","date","diff","dirname","du","file","find","fmt","fold","grep","head","join","jq","less","ls","md5sum","more","nl","od","paste","pwd","readlink","sha1sum","sha256sum","shasum","sort","stat","sum","tac","tail","tr","uname","uniq","wc","which"'
        $windows = '"cd","echo","git diff","git log","git status","tree","whoami","dir","findstr","more","type","ver","where"'
        if ($null -ne $allow) { $posix += ',"' + $allow + '"'; $windows += ',"' + $allow + '"' }
        $open = '{"permission":"ask","allowlist":['
        $none = '{"allowlist":[]}'
        $env:VIBE_TOOLS = '{"bash":' + $open + $windows + ']},"powershell":' + $open + $windows +
            ']},"git_bash":' + $open + $posix + ']},"read_file":' + $none + ',"write_file":' + $none +
            ',"edit":' + $none + '}'
    }
    # 2>&1 rend chaque ligne de stderr intacte, sans le préfixe d'une redirection 2>.
    & $bin @cli 2>&1 | ForEach-Object {
        if ($_ -is [System.Management.Automation.ErrorRecord]) { $stderr.Add($_.Exception.Message) }
        else { $stdout.Add([string]$_) }
    }
    $code = $LASTEXITCODE
} finally {
    Remove-Item Env:VIBE_TOOLS, Env:VIBE_ENABLE_AUTO_APPROVE, Env:VIBE_BYPASS_TOOL_PERMISSIONS -ErrorAction SilentlyContinue
    foreach ($name in $saved.Keys) { Set-Item "Env:$name" $saved[$name] }
    if ($encoding) { try { [Console]::OutputEncoding = $encoding } catch {} }
}
[IO.File]::WriteAllLines((Join-Path $run 'stdout.txt'), [string[]]$stdout)
[IO.File]::WriteAllLines((Join-Path $run 'stderr.txt'), [string[]]$stderr)

$null = & (Join-Path $PSScriptRoot 'wait-reply.ps1') -Path $reply -TimeoutSeconds 1 -PollSeconds 1
if ($LASTEXITCODE -eq 0) { $state = 'READY' }
elseif (Test-Path -LiteralPath $reply -PathType Leaf) { $state = 'INCOMPLET' }
else { $state = 'ABSENT' }

# Un export absent ou coupé ne prouve rien.
$export = $null
try {
    $export = Get-Content -LiteralPath (Join-Path $run 'export.json') -Raw -Encoding UTF8 -ErrorAction Stop |
        ConvertFrom-Json -ErrorAction Stop
} catch { $export = $null }

$outcome = 'inconnue'; $session = 'inconnue'; $version = 'inconnue'
$tokensIn = '?'; $tokensOut = '?'; $cost = '?'
if ($export) {
    if ($export.outcome) { $outcome = $export.outcome }
    if ($export.session_id) { $session = $export.session_id }
    if ($export.vibe_version) {
        $version = $export.vibe_version
        if ($version -ne $tested) { $version = "$version (non essayée, attendu $tested)" }
    }
    if ($null -ne $export.usage.input_tokens) { $tokensIn = $export.usage.input_tokens }
    if ($null -ne $export.usage.output_tokens) { $tokensOut = $export.usage.output_tokens }
    if ($null -ne $export.cost_usd) {
        $cost = ([double]$export.cost_usd).ToString('0.0###', [Globalization.CultureInfo]::InvariantCulture)
    }
}
$denials = @($stderr | ForEach-Object { if ($_ -match 'Tool call denied:.*') { $Matches[0].TrimEnd() } })
# Sans export, l'absence de refus signalé ne prouve rien.
if ($export) { $count = $denials.Count } else { $count = 'inconnu' }

# Avancement : les cases que Vibe coche dans la liste écrite à côté du brief.
$progress = $null
$todo = Join-Path $exchange "$number-todo.md"
if (Test-Path -LiteralPath $todo -PathType Leaf) {
    $items = @(Get-Content -LiteralPath $todo -Encoding UTF8 | Where-Object { $_ -match '^\s*[-*] \[[ xX]\] ' })
    if ($items.Count -eq 0) {
        $progress = 'aucune étape lisible'
    } else {
        $ticked = @($items | Where-Object { $_ -match '^\s*[-*] \[[xX]\] ' }).Count
        $progress = "$ticked/$($items.Count)"
        $next = $items | Where-Object { $_ -match '^\s*[-*] \[ \] ' } | Select-Object -First 1
        if ($next) {
            $next = $next -replace '^\s*[-*] \[ \] ', ''
            $progress += ", prochaine : $($next.Substring(0, [Math]::Min(100, $next.Length)))"
        }
    }
}

"MODE: $mode"
"ETAT: $state"
if ($progress) { "AVANCEMENT: $progress" }
"ISSUE: $outcome (code $code)"
"SESSION: $session"
"REFUS: $count"
if ($export) { $denials | ForEach-Object { "- $_" } }
"CONSOMMATION: entree=$tokensIn sortie=$tokensOut cout_usd=$cost"
"VERSION: $version"
"JOURNAUX: $run"
if (-not $export) {
    '--- stderr (fin)'
    $stderr | Select-Object -Last 5
}

if ($state -eq 'READY' -and $code -eq 0) { exit 0 }
exit 1

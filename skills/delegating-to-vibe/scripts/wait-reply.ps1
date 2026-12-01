# Attend qu'une réponse de Vibe soit complète, sans en afficher le contenu.
# Complète : la dernière ligne non vide vaut VIBE-REPLY-END.
# Codes : 0 prête, 2 délai expiré, 64 mauvais usage.
param(
    [string]$Path,
    [string]$TimeoutSeconds = '300',
    [string]$PollSeconds = '5'
)

$positive = '^[1-9]\d*$'
if (-not $Path -or $TimeoutSeconds -notmatch $positive -or $PollSeconds -notmatch $positive) {
    [Console]::Error.WriteLine('usage: wait-reply.ps1 -Path <reply> [-TimeoutSeconds 300] [-PollSeconds 5]')
    exit 64
}

$deadline = (Get-Date).AddSeconds([int]$TimeoutSeconds)
while ($true) {
    if (Test-Path -LiteralPath $Path -PathType Leaf) {
        try {
            # Un BOM UTF-16 est reconnu malgré -Encoding UTF8.
            $lines = @(Get-Content -LiteralPath $Path -Encoding UTF8 -ErrorAction Stop)
        } catch {
            # Fichier en cours d'écriture : on réessaie au tour suivant.
            $lines = @()
        }
        $last = $lines | Where-Object { $_.Trim() } | Select-Object -Last 1
        if ($last -and $last.Trim() -ceq 'VIBE-REPLY-END') {
            Write-Output "READY $Path $($lines.Count)"
            exit 0
        }
    }
    $left = ($deadline - (Get-Date)).TotalSeconds
    if ($left -le 0) { break }
    Start-Sleep -Milliseconds ([int](1000 * [Math]::Min([double]$PollSeconds, $left)))
}

$state = 'missing'
if (Test-Path -LiteralPath $Path -PathType Leaf) { $state = 'incomplete' }
Write-Output "TIMEOUT $state $Path"
exit 2

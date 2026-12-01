$S = Join-Path $PSScriptRoot '..\skills\delegating-to-vibe\scripts\wait-reply.ps1'
$D = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString())
New-Item -ItemType Directory -Path $D | Out-Null
$script:fail = 0

function Test-Case([string]$Name, [int]$Code, [string]$Match, [string[]]$ScriptArgs) {
    $out = (& powershell.exe -NoProfile -File $S @ScriptArgs 2>&1 | Out-String)
    $r = $LASTEXITCODE
    if ($r -eq $Code -and $out.Contains($Match)) { "ok $Name" }
    else { "FAIL ${Name}: $r $out"; $script:fail = 1 }
}

function Write-Raw([string]$File, [string]$Text) {
    [IO.File]::WriteAllText((Join-Path $D $File), $Text)
}

Write-Raw 'crlf.md'  "a`r`nVIBE-REPLY-END`r`n"
Write-Raw 'blank.md' "a`nVIBE-REPLY-END`n`n`n"
Write-Raw 'mid.md'   "VIBE-REPLY-END`nsuite`n"
Write-Raw 'part.md'  "a`n"
Write-Raw 'noeol.md' "  VIBE-REPLY-END  "
New-Item -ItemType Directory -Path (Join-Path $D 'avec espace') | Out-Null
Copy-Item (Join-Path $D 'blank.md') (Join-Path $D 'avec espace\r.md')
Set-Content -Path (Join-Path $D 'utf16.md') -Value 'VIBE-REPLY-END' -Encoding Unicode

$crlf = Join-Path $D 'crlf.md'
$noeol = Join-Path $D 'noeol.md'
Test-Case 'crlf'       0  "READY $crlf 2"      @('-Path', $crlf, '-TimeoutSeconds', '2', '-PollSeconds', '1')
Test-Case 'blank'      0  'READY'              @('-Path', (Join-Path $D 'blank.md'), '-TimeoutSeconds', '2', '-PollSeconds', '1')
Test-Case 'noeol'      0  "READY $noeol 1"     @('-Path', $noeol, '-TimeoutSeconds', '2', '-PollSeconds', '1')
Test-Case 'spaces'     0  'READY'              @('-Path', (Join-Path $D 'avec espace\r.md'), '-TimeoutSeconds', '2', '-PollSeconds', '1')
Test-Case 'utf16'      0  'READY'              @('-Path', (Join-Path $D 'utf16.md'), '-TimeoutSeconds', '2', '-PollSeconds', '1')
Test-Case 'mid'        2  'TIMEOUT incomplete' @('-Path', (Join-Path $D 'mid.md'), '-TimeoutSeconds', '1', '-PollSeconds', '1')
Test-Case 'incomplete' 2  'TIMEOUT incomplete' @('-Path', (Join-Path $D 'part.md'), '-TimeoutSeconds', '1', '-PollSeconds', '1')
Test-Case 'missing'    2  'TIMEOUT missing'    @('-Path', (Join-Path $D 'none.md'), '-TimeoutSeconds', '1', '-PollSeconds', '1')
Test-Case 'noarg'      64 'usage'              @()
Test-Case 'badtime'    64 'usage'              @('-Path', $crlf, '-TimeoutSeconds', 'abc')
Test-Case 'badpoll'    64 'usage'              @('-Path', $crlf, '-TimeoutSeconds', '2', '-PollSeconds', '0')

$late = Join-Path $D 'late.md'
$job = Start-Job -ArgumentList $late -ScriptBlock {
    param($f)
    Start-Sleep -Seconds 2
    [IO.File]::WriteAllText($f, "VIBE-REPLY-END`n")
}
Test-Case 'late'       0  'READY'              @('-Path', $late, '-TimeoutSeconds', '20', '-PollSeconds', '1')

Remove-Job $job -Force
Remove-Item -Recurse -Force $D
exit $script:fail

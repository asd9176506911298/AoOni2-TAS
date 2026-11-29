# Compare [state] lines of two movie runs in a BepInEx log.
# Usage (from the game folder):
#   .\tools\compare.ps1                          # last two runs
#   .\tools\compare.ps1 -A 0 -B 1 -IgnorePlay    # first vs second, ignore play time
param(
    [string]$Log = ".\BepInEx\LogOutput.log",
    [int]$A = -2,
    [int]$B = -1,
    [switch]$IgnorePlay
)

# the game may keep the log locked, so read a copy
$tmp = Join-Path $env:TEMP "aooni2tas_compare.log"
try { Copy-Item $Log $tmp -Force } catch { $tmp = $Log }

$runs = @(); $cur = $null
foreach ($line in Get-Content $tmp) {
    if ($line -match '\[movie\] started') {
        $cur = [ordered]@{}
        $runs += ,$cur
    }
    elseif ($null -ne $cur -and $line -match '\[state\] (\S+) \| (.*)$') {
        $v = $Matches[2]
        if ($IgnorePlay) { $v = $v -replace '\s*play=\d+', '' }
        $cur[$Matches[1]] = $v
    }
}
Write-Host "runs found: $($runs.Count)"
if ($runs.Count -lt 2) { return }

$a = $runs[$A]; $b = $runs[$B]
$diff = 0
foreach ($k in $a.Keys) {
    if (-not $b.Contains($k)) { Write-Host "MISSING in run ${B}: $k"; $diff++; continue }
    if ($a[$k] -ne $b[$k]) {
        Write-Host "DIFF $k"
        Write-Host "  run ${A}: $($a[$k])"
        Write-Host "  run ${B}: $($b[$k])"
        $diff++
    }
}
Write-Host "compared $($a.Count) labels, $diff differences"
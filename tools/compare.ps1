# Compare two movie runs of the Aooni2 TAS plugin.
#   - [state] lines (same label in both runs)
#   - [exec]  lines (killer decisions: start cell, facing, move; target/cost are NOT compared,
#                    because they depend on which frame the player had reached)
#
# Usage:
#   .\compare.ps1 -Log .\t1.log -Ignore play,steps,fc,ft                 # last two runs in one log
#   .\compare.ps1 -Log .\a.log -LogB .\b.log -Ignore play,steps,fc,ft    # last run of each file
#   .\compare.ps1 -Log .\a.log -LogB .\b.log -A 0 -B 0 -Ignore ...       # pick runs (0 first, -1 last)
param(
    [string]$Log  = ".\BepInEx\LogOutput.log",
    [string]$LogB = "",
    [int]$A = -2,
    [int]$B = -1,
    [switch]$IgnorePlay,
    [string[]]$Ignore = @()
)

$Ignore = @($Ignore | ForEach-Object { $_ -split ',' } | Where-Object { $_ })
if ($IgnorePlay) { $Ignore += 'play' }

# with two files and no explicit index, compare the last run of each
if ($LogB -ne "") {
    if (-not $PSBoundParameters.ContainsKey('A')) { $A = -1 }
    if (-not $PSBoundParameters.ContainsKey('B')) { $B = -1 }
}

function Read-Runs([string]$path) {
    # the game may keep the log locked, so read a copy
    $tmp = Join-Path $env:TEMP ("aooni2tas_" + [guid]::NewGuid().ToString('N') + ".log")
    $copied = $true
    try { Copy-Item $path $tmp -Force -ErrorAction Stop } catch { $tmp = $path; $copied = $false }

    $runs = @()
    $cur = $null
    foreach ($line in Get-Content $tmp) {
        if ($line -match '\[movie\] started') {
            $cur = [pscustomobject]@{
                States = [ordered]@{}
                Exec   = (New-Object System.Collections.Generic.List[string])
            }
            $runs += $cur
        }
        elseif ($null -ne $cur) {
            if ($line -match '\[state\] (\S+) \| (.*)$') {
                $cur.States[$Matches[1]] = $Matches[2]
            }
            elseif ($line -match '\[exec\] frame \d+: start=\((\S+)\) dir=(\w+) .*move=(\w+)') {
                $cur.Exec.Add("$($Matches[1]) $($Matches[2]) $($Matches[3])")
            }
        }
    }
    if ($copied) { Remove-Item $tmp -ErrorAction SilentlyContinue }
    return ,$runs
}

function Strip([string]$v) {
    foreach ($f in $Ignore) {
        $v = $v -replace ("\s*(?<!\w)" + [regex]::Escape($f) + "=\S+"), ''
    }
    return $v
}

$runsA = Read-Runs $Log
$runsB = if ($LogB -ne "") { Read-Runs $LogB } else { $runsA }

Write-Host "runs found: A=$($runsA.Count)  B=$($runsB.Count)"
if ($runsA.Count -eq 0 -or $runsB.Count -eq 0) { Write-Host "no run found"; return }
if ($LogB -eq "" -and $runsA.Count -lt 2) { Write-Host "need at least 2 runs in one log"; return }

# NOTE: PowerShell variables are case-insensitive, so do not name these $a / $b (they would overwrite $A / $B)
$ra = $runsA[$A]
$rb = $runsB[$B]
if ($null -eq $ra -or $null -eq $rb) { Write-Host "run index out of range (A=$A, B=$B)"; return }

$diff = 0

# ---- [state] lines ----
Write-Host ""
Write-Host "== [state] =="
foreach ($k in $ra.States.Keys) {
    if (-not $rb.States.Contains($k)) { Write-Host "MISSING in B: $k"; $diff++; continue }
    $va = Strip $ra.States[$k]
    $vb = Strip $rb.States[$k]
    if ($va -ne $vb) {
        Write-Host "DIFF $k"
        Write-Host "  A: $va"
        Write-Host "  B: $vb"
        $diff++
    }
}
foreach ($k in $rb.States.Keys) {
    if (-not $ra.States.Contains($k)) { Write-Host "MISSING in A: $k"; $diff++ }
}
Write-Host "compared $($ra.States.Count) labels"

# ---- [exec] lines ----
Write-Host ""
Write-Host "== [exec] (start dir move) =="
$n = [Math]::Max($ra.Exec.Count, $rb.Exec.Count)
$execDiff = 0
for ($i = 0; $i -lt $n; $i++) {
    $ea = if ($i -lt $ra.Exec.Count) { $ra.Exec[$i] } else { "(none)" }
    $eb = if ($i -lt $rb.Exec.Count) { $rb.Exec[$i] } else { "(none)" }
    if ($ea -ne $eb) {
        Write-Host "DIFF exec #$i"
        Write-Host "  A: $ea"
        Write-Host "  B: $eb"
        $execDiff++
    }
}
Write-Host "exec calls: A=$($ra.Exec.Count) B=$($rb.Exec.Count), $execDiff differences"
$diff += $execDiff

Write-Host ""
if ($ra.States.Count -eq 0) { Write-Host "RESULT: nothing compared"; return }
if ($diff -eq 0) { Write-Host "RESULT: IDENTICAL" } else { Write-Host "RESULT: $diff differences" }
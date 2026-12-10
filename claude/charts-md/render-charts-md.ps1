# All charts for claude/charts.md, grouped: long winners, short winners, no trade, failed longs, failed shorts.
# Every outcome (checks, fill, exit, R) is COMPUTED from the bars by Evaluate-Day,
# then compared against what the scenario is meant to show. A mismatch throws.
# Prices are fictional NQ-style 5-minute bars. All times are PST (UTC-8).
# Requires Microsoft Edge for the headless screenshot.

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Web

$OutDir  = $PSScriptRoot
$HtmlDir = Join-Path $env:TEMP 'xl2w-own'
New-Item -ItemType Directory -Force -Path $HtmlDir | Out-Null

# ---------------- Rulebook (Claude's interpretation) ----------------
$EXPANSION_MIN = 60    # points from the 6:30 open to the 6:40 bar close (i.e. by 6:45)
$STOP_BUFFER   = 10    # points beyond the far edge of the gap
$R_TARGET      = 2     # target in multiples of risk
$FILL_BARS     = @('6:45','6:50','6:55')   # limit is live 6:45-7:00, then cancelled
$TIME_STOP     = '7:30'                    # flatten at the 7:30 open if still in

function Enc([string]$v) { [System.Web.HttpUtility]::HtmlEncode($v) }
function N([double]$v) { '{0:N0}' -f [math]::Round($v, 0) }

function Parse-Bars([string[]]$rows) {
    $out = @()
    foreach ($r in $rows) {
        $p = $r.Split(',')
        $out += [pscustomobject]@{ T = $p[0]; O = [double]$p[1]; H = [double]$p[2]; L = [double]$p[3]; C = [double]$p[4] }
    }
    return ,$out
}

function Index-Of($bars, [string]$t) {
    for ($i = 0; $i -lt $bars.Count; $i++) { if ($bars[$i].T -eq $t) { return $i } }
    throw "Missing bar $t"
}

function Evaluate-Day($S) {
    $b = $S.Bars
    foreach ($bar in $b) {
        if ($bar.H -lt [math]::Max($bar.O, $bar.C) -or $bar.L -gt [math]::Min($bar.O, $bar.C)) { throw "$($S.Id): bad OHLC at $($bar.T)" }
    }
    $i30 = Index-Of $b '6:30'
    for ($i = 0; $i -lt $i30; $i++) {
        if ($b[$i].H -ge $S.ONH -or $b[$i].L -le $S.ONL) { throw "$($S.Id): pre-open bar $($b[$i].T) is outside the overnight range" }
    }
    $c1 = $b[$i30]; $c2 = $b[$i30 + 1]; $c3 = $b[$i30 + 2]
    $open = $c1.O
    $move = $c3.C - $open
    $hi = [math]::Max([math]::Max($c1.H, $c2.H), $c3.H)
    $lo = [math]::Min([math]::Min($c1.L, $c2.L), $c3.L)

    $r = [ordered]@{
        Open = $open; Move = $move; Dir = $null
        SweptHigh = ($hi -gt $S.ONH); SweptLow = ($lo -lt $S.ONL)
        AcceptHigh = ($c3.C -gt $S.ONH); AcceptLow = ($c3.C -lt $S.ONL)
        BullGap = ($c3.L -gt $c1.H); BearGap = ($c3.H -lt $c1.L)
        GapLo = $null; GapHi = $null; Valid = $false
        Entry = $null; Stop = $null; Target = $null
        FillTime = $null; ExitTime = $null; ExitPrice = $null; ExitKind = $null; R = $null
        Outcome = 'notrade'
    }
    if ($move -ge $EXPANSION_MIN) { $r.Dir = 'long' }
    elseif (-$move -ge $EXPANSION_MIN) { $r.Dir = 'short' }

    if ($r.BullGap -and $r.Dir -ne 'short') { $r.GapLo = $c1.H; $r.GapHi = $c3.L }
    elseif ($r.BearGap -and $r.Dir -ne 'long') { $r.GapLo = $c3.H; $r.GapHi = $c1.L }

    if ($r.Dir -eq 'long')  { $r.Valid = $r.SweptHigh -and $r.AcceptHigh -and $r.BullGap }
    if ($r.Dir -eq 'short') { $r.Valid = $r.SweptLow  -and $r.AcceptLow  -and $r.BearGap }
    if (-not $r.Valid) { return $r }

    $r.Entry = ($r.GapLo + $r.GapHi) / 2
    if ($r.Dir -eq 'long') { $r.Stop = $r.GapLo - $STOP_BUFFER } else { $r.Stop = $r.GapHi + $STOP_BUFFER }
    $risk = [math]::Abs($r.Entry - $r.Stop)
    if ($r.Dir -eq 'long') { $r.Target = $r.Entry + $R_TARGET * $risk } else { $r.Target = $r.Entry - $R_TARGET * $risk }

    $fillIdx = -1
    foreach ($t in $FILL_BARS) {
        $k = Index-Of $b $t
        if ($b[$k].L -le $r.Entry -and $b[$k].H -ge $r.Entry) { $fillIdx = $k; break }
    }
    if ($fillIdx -lt 0) { $r.Outcome = 'nofill'; return $r }
    $r.FillTime = $b[$fillIdx].T

    for ($k = $fillIdx; $k -lt $b.Count; $k++) {
        $bar = $b[$k]
        if ($bar.T -eq $TIME_STOP) { $r.ExitKind = 'time'; $r.ExitTime = $bar.T; $r.ExitPrice = $bar.O; break }
        if ($r.Dir -eq 'long') { $stopped = $bar.L -le $r.Stop; $hit = $bar.H -ge $r.Target }
        else { $stopped = $bar.H -ge $r.Stop; $hit = $bar.L -le $r.Target }
        if ($k -eq $fillIdx) { $hit = $false }          # no same-bar target after a limit fill
        if ($stopped) { $r.ExitKind = 'stop'; $r.ExitTime = $bar.T; $r.ExitPrice = $r.Stop; break }   # stop wins ties
        if ($hit) { $r.ExitKind = 'target'; $r.ExitTime = $bar.T; $r.ExitPrice = $r.Target; break }
    }
    if (-not $r.ExitKind) { throw "$($S.Id): trade never closed; add bars through $TIME_STOP" }
    $pnl = if ($r.Dir -eq 'long') { $r.ExitPrice - $r.Entry } else { $r.Entry - $r.ExitPrice }
    $r.R = [math]::Round($pnl / $risk, 2)
    $r.Outcome = $r.ExitKind
    return $r
}

function Get-Checks($S, $r) {
    $m = $r.Move
    $mText = ('{0:+0;-0} pts' -f $m)
    $checks = @()
    if ($r.Dir) {
        $checks += @{ Pass = $true; Text = "Expansion $(if ($r.Dir -eq 'long') {'up'} else {'down'}) ($mText)" }
    } else {
        $checks += @{ Pass = $false; Text = "Expansion only $mText (need 60)" }
    }
    if ($r.Dir -eq 'long' -or (-not $r.Dir -and $r.SweptHigh)) {
        if (-not $r.SweptHigh) { $checks += @{ Pass = $false; Text = 'ONH not reached' } }
        elseif (-not $r.AcceptHigh) { $checks += @{ Pass = $false; Text = 'ONH swept, no close above' } }
        else { $checks += @{ Pass = $true; Text = 'ONH swept + closed above' } }
    } elseif ($r.Dir -eq 'short' -or (-not $r.Dir -and $r.SweptLow)) {
        if (-not $r.SweptLow) { $checks += @{ Pass = $false; Text = 'ONL not reached' } }
        elseif (-not $r.AcceptLow) { $checks += @{ Pass = $false; Text = 'ONL swept, no close below' } }
        else { $checks += @{ Pass = $true; Text = 'ONL swept + closed below' } }
    } else {
        $checks += @{ Pass = $false; Text = 'No overnight level swept' }
    }
    if ($null -ne $r.GapLo) { $checks += @{ Pass = $true; Text = "Gap $(N $r.GapLo)-$(N $r.GapHi)" } }
    else { $checks += @{ Pass = $false; Text = 'No fair value gap' } }
    return $checks
}

function New-Html($S, $r) {
    $W = 1440; $Ht = 900
    $pL = 408; $pR = 1300; $pT = 196; $pB = 792
    $b = $S.Bars; $n = $b.Count
    $slot = ($pR - $pL) / $n

    $ps = @($S.ONH, $S.ONL)
    foreach ($bar in $b) { $ps += $bar.H; $ps += $bar.L }
    foreach ($v in @($r.Stop, $r.Target, $r.GapLo, $r.GapHi)) { if ($null -ne $v) { $ps += $v } }
    $pMin = ($ps | Measure-Object -Minimum).Minimum - 30
    $pMax = ($ps | Measure-Object -Maximum).Maximum + 30
    $toY  = { param($p) [math]::Round($pB - (($p - $pMin) / ($pMax - $pMin)) * ($pB - $pT), 2) }
    $toX  = { param($i) [math]::Round($pL + ($i + 0.5) * $slot, 2) }
    $toXL = { param($t) [math]::Round($pL + (Index-Of $b $t) * $slot, 2) }

    $sb = New-Object System.Text.StringBuilder
    function Add-Line([string]$s) { [void]$sb.AppendLine($s) }
    $font = 'font-family="Segoe UI, sans-serif"'
    $mono = 'font-family="Consolas, Segoe UI, sans-serif"'

    Add-Line '<!DOCTYPE html><html><head><meta charset="utf-8"><style>html,body{margin:0;background:#0a0e14;width:1440px;height:900px;overflow:hidden}</style></head><body>'
    Add-Line "<svg xmlns=`"http://www.w3.org/2000/svg`" width=`"$W`" height=`"$Ht`" viewBox=`"0 0 $W $Ht`"><rect width=`"$W`" height=`"$Ht`" fill=`"#0a0e14`"/>"
    Add-Line "<text x=`"32`" y=`"42`" fill=`"#8ea0b5`" $font font-size=`"13`" letter-spacing=`"1.6`">$(Enc $S.Num)  |  ONE RULEBOOK FOR ALL CHARTS  |  FICTIONAL BARS</text>"
    Add-Line "<text x=`"32`" y=`"82`" fill=`"#f2f6fb`" $font font-size=`"30`" font-weight=`"650`">$(Enc $S.Title)</text>"

    switch ($r.Outcome) {
        'notrade' { $pill = 'NO TRADE'; $pf = '#243041'; $pi = '#d5deea' }
        'nofill'  { $pill = 'NO FILL';  $pf = '#243041'; $pi = '#d5deea' }
        default   { $pill = ('{0:+0.00;-0.00}R' -f $r.R); if ($r.R -ge 0) { $pf = '#143528'; $pi = '#7dffa8' } else { $pf = '#3a1c22'; $pi = '#ff8b98' } }
    }
    Add-Line "<rect x=`"1260`" y=`"48`" width=`"148`" height=`"40`" rx=`"20`" fill=`"$pf`"/><text x=`"1334`" y=`"74`" text-anchor=`"middle`" fill=`"$pi`" $mono font-size=`"18`" font-weight=`"700`">$pill</text>"

    # Panels
    Add-Line '<rect x="24" y="124" width="348" height="748" rx="18" fill="#121820"/><rect x="388" y="124" width="1028" height="748" rx="18" fill="#121820"/>'

    # Left panel: ticket
    Add-Line "<text x=`"48`" y=`"162`" fill=`"#8ea0b5`" $font font-size=`"13`" letter-spacing=`"1.4`">TRADE TICKET</text>"
    Add-Line "<text x=`"48`" y=`"194`" fill=`"#f2f6fb`" $font font-size=`"21`" font-weight=`"650`">$(Enc $S.Head)</text>"
    $rows = @(@{ L = 'Chart'; V = '5-min NQ | PST' }, @{ L = 'Open 6:30'; V = (N $r.Open) })
    if ($r.Valid) {
        $rows += @{ L = 'Limit (gap mid)'; V = "$(if ($r.Dir -eq 'long') {'Buy'} else {'Sell'}) $(N $r.Entry)" }
        $rows += @{ L = 'Stop'; V = (N $r.Stop) }
        $rows += @{ L = "Target ($($R_TARGET)R)"; V = (N $r.Target) }
        if ($r.Outcome -eq 'nofill') { $rows += @{ L = 'Fill'; V = 'None, cancelled 7:00' } }
        else {
            $rows += @{ L = 'Filled'; V = "at $($r.FillTime)" }
            $rows += @{ L = 'Exit'; V = "$(N $r.ExitPrice) at $($r.ExitTime) ($($r.ExitKind))" }
        }
    } else {
        $rows += @{ L = 'Order'; V = 'None' }
        $rows += @{ L = 'Done'; V = 'Flat, laptop closed' }
    }
    $y = 232
    foreach ($row in $rows) {
        Add-Line "<text x=`"48`" y=`"$y`" fill=`"#8ea0b5`" $font font-size=`"14`">$(Enc $row.L)</text><text x=`"348`" y=`"$y`" text-anchor=`"end`" fill=`"#f2f6fb`" $mono font-size=`"14`">$(Enc $row.V)</text>"
        $y += 30
    }
    $y += 14
    Add-Line "<text x=`"48`" y=`"$y`" fill=`"#8ea0b5`" $font font-size=`"13`" letter-spacing=`"1.4`">CHECKS AT 6:45 A.M. PST</text>"
    $y += 30
    foreach ($c in $S.Checks) {
        $mk = if ($c.Pass) { 'YES' } else { 'NO' }
        $f = if ($c.Pass) { '#143528' } else { '#3a1c22' }
        $k = if ($c.Pass) { '#7dffa8' } else { '#ff8b98' }
        Add-Line "<rect x=`"48`" y=`"$($y-16)`" width=`"42`" height=`"22`" rx=`"6`" fill=`"$f`"/><text x=`"69`" y=`"$y`" text-anchor=`"middle`" fill=`"$k`" $font font-size=`"11`" font-weight=`"700`">$mk</text><text x=`"100`" y=`"$y`" fill=`"#d5deea`" $font font-size=`"14`">$(Enc $c.Text)</text>"
        $y += 30
    }
    $y += 18
    Add-Line "<rect x=`"40`" y=`"$($y-22)`" width=`"316`" height=`"$(30 + 21 * $S.Lesson.Count)`" rx=`"10`" fill=`"#1a2230`"/>"
    Add-Line "<text x=`"56`" y=`"$y`" fill=`"#e8b15a`" $font font-size=`"12`" letter-spacing=`"1.4`">WHAT THIS SHOWS</text>"
    $y += 24
    foreach ($line in $S.Lesson) { Add-Line "<text x=`"56`" y=`"$y`" fill=`"#d5deea`" $font font-size=`"13.5`">$(Enc $line)</text>"; $y += 21 }
    Add-Line "<text x=`"48`" y=`"848`" fill=`"#6e7d8e`" $font font-size=`"12`">Fictional bars. All times PST. Not trading advice.</text>"

    # Chart: judged window 6:30-6:45 and the live-order window 6:45-7:00
    $x630 = & $toXL '6:30'; $x645 = & $toXL '6:45'; $x700 = & $toXL '7:00'; $x730 = & $toXL '7:30'
    Add-Line "<rect x=`"$x630`" y=`"$pT`" width=`"$($x645-$x630)`" height=`"$($pB-$pT)`" fill=`"#e8b15a`" fill-opacity=`"0.14`"/>"
    Add-Line "<rect x=`"$x645`" y=`"$pT`" width=`"$($x700-$x645)`" height=`"$($pB-$pT)`" fill=`"#3d8bfd`" fill-opacity=`"0.07`"/>"
    Add-Line "<text x=`"408`" y=`"152`" fill=`"#e8b15a`" $font font-size=`"13`">Gold = 6:30-6:45 judged window</text><text x=`"620`" y=`"152`" fill=`"#9ec1ff`" $font font-size=`"13`">Blue = 6:45-7:00 limit order live</text><text x=`"1300`" y=`"152`" text-anchor=`"end`" fill=`"#8ea0b5`" $font font-size=`"13`">Dot = fill  |  Square = exit</text>"
    foreach ($v in @(@{ X = $x645; T = 'DECIDE 6:45' }, @{ X = $x700; T = 'LIMIT EXPIRES 7:00' }, @{ X = $x730; T = 'TIME STOP 7:30' })) {
        Add-Line "<line x1=`"$($v.X)`" y1=`"$($pT-14)`" x2=`"$($v.X)`" y2=`"$pB`" stroke=`"#5b6b80`" stroke-width=`"1`" stroke-dasharray=`"3 4`"/><text x=`"$($v.X + 4)`" y=`"$($pT-4)`" fill=`"#8ea0b5`" $mono font-size=`"10.5`">$($v.T)</text>"
    }

    # Grid
    $span = $pMax - $pMin; $step = 20; if ($span -gt 260) { $step = 40 }; if ($span -gt 500) { $step = 50 }
    $t = [math]::Ceiling($pMin / $step) * $step
    # Trade levels are labelled in the price-axis column; grid numbers that would collide are skipped.
    $axisYs = @()
    if ($r.Valid) { $axisYs = @((& $toY $r.Entry), (& $toY $r.Stop), (& $toY $r.Target)) }
    while ($t -lt $pMax) {
        $yy = & $toY $t
        Add-Line "<line x1=`"$pL`" y1=`"$yy`" x2=`"$pR`" y2=`"$yy`" stroke=`"#1f2937`"/>"
        $clash = $false; foreach ($ay in $axisYs) { if ([math]::Abs($ay - $yy) -lt 14) { $clash = $true } }
        if (-not $clash) { Add-Line "<text x=`"$($pR+14)`" y=`"$($yy+4)`" fill=`"#8ea0b5`" $mono font-size=`"12`">$(N $t)</text>" }
        $t += $step
    }

    # Gap box
    if ($null -ne $r.GapLo) {
        $gx = & $toXL '6:30'
        $gy1 = & $toY $r.GapHi; $gy2 = & $toY $r.GapLo
        Add-Line "<rect x=`"$gx`" y=`"$gy1`" width=`"$($pR-$gx)`" height=`"$($gy2-$gy1)`" fill=`"#3d8bfd`" fill-opacity=`"0.15`" stroke=`"#6aa7ff`" stroke-opacity=`"0.6`"/>"
    }

    # Levels
    $tags = @()
    function Lvl($p, $label, $color, $dash, $x1, $x2) {
        $yy = & $toY $p
        Add-Line "<line x1=`"$x1`" y1=`"$yy`" x2=`"$x2`" y2=`"$yy`" stroke=`"$color`" stroke-width=`"1.4`" stroke-dasharray=`"$dash`"/>"
        return [pscustomobject]@{ Y = $yy; X = $x1 + 6; Text = $label; Color = $color; W = 10 + 7.1 * $label.Length }
    }
    $tags += Lvl $S.ONH "ONH $(N $S.ONH)" '#e8b15a' '6 4' $pL $pR
    $tags += Lvl $S.ONL "ONL $(N $S.ONL)" '#e8b15a' '6 4' $pL $pR
    if ($null -ne $r.GapLo) { $tags += [pscustomobject]@{ Y = (& $toY (($r.GapLo + $r.GapHi) / 2)); X = (& $toXL '6:30') + 6; Text = "FVG $(N $r.GapLo)-$(N $r.GapHi)"; Color = '#9ec1ff'; W = 10 + 7.1 * 15 } }
    $axisTags = @()
    if ($r.Valid) {
        $lx1 = & $toX (Index-Of $b '6:45')
        $axisTags += Lvl $r.Entry "LIMIT $(N $r.Entry)" '#f2f6fb' '2 3' $lx1 $pR
        $axisTags += Lvl $r.Stop "STOP $(N $r.Stop)" '#ff5c6a' '2 4' $lx1 $pR
        $axisTags += Lvl $r.Target "TARGET $(N $r.Target)" '#3dd6c6' '6 4' $lx1 $pR
    }

    # Candles
    $bw = [math]::Round($slot * 0.56, 2)
    for ($i = 0; $i -lt $n; $i++) {
        $bar = $b[$i]; $cx = & $toX $i
        $col = if ($bar.C -ge $bar.O) { '#2fce8b' } else { '#ff5c6a' }
        $yo = & $toY $bar.O; $yc = & $toY $bar.C
        Add-Line "<line x1=`"$cx`" y1=`"$(& $toY $bar.H)`" x2=`"$cx`" y2=`"$(& $toY $bar.L)`" stroke=`"$col`" stroke-width=`"1.6`"/><rect x=`"$($cx-$bw/2)`" y=`"$([math]::Min($yo,$yc))`" width=`"$bw`" height=`"$([math]::Max(1.5,[math]::Abs($yc-$yo)))`" fill=`"$col`" rx=`"1`"/>"
        Add-Line "<text x=`"$cx`" y=`"816`" text-anchor=`"middle`" fill=`"#8ea0b5`" $mono font-size=`"11`">$($bar.T)</text>"
    }

    # Level tags (de-overlapped)
    $placed = @()
    foreach ($tg in ($tags | Sort-Object Y)) {
        $x = $tg.X; $ty = $tg.Y
        # Only labels that truly overlap (both in x and y) are moved, and they move down, never sideways.
        foreach ($p in $placed) {
            $xOverlap = ($x -lt $p.X + $p.W + 4) -and ($x + $tg.W + 4 -gt $p.X)
            if ($xOverlap -and [math]::Abs($ty - $p.Y) -lt 17) { $ty = $p.Y + 17 }
        }
        $placed += [pscustomobject]@{ X = $x; Y = $ty; W = $tg.W }
        Add-Line "<rect x=`"$x`" y=`"$($ty-11)`" width=`"$($tg.W)`" height=`"16`" rx=`"4`" fill=`"#0f141b`" fill-opacity=`"0.94`"/><text x=`"$($x+5)`" y=`"$($ty+1)`" fill=`"$($tg.Color)`" $mono font-size=`"11`">$(Enc $tg.Text)</text>"
    }

    # Axis tags for limit / stop / target, nudged apart vertically if they crowd
    $prevY = -1000
    foreach ($tg in ($axisTags | Sort-Object Y)) {
        $yy = [math]::Max($tg.Y, $prevY + 18); $prevY = $yy
        Add-Line "<rect x=`"$($pR+4)`" y=`"$($yy-10)`" width=`"108`" height=`"18`" rx=`"4`" fill=`"#0f141b`" stroke=`"$($tg.Color)`" stroke-width=`"1.2`"/><text x=`"$($pR+10)`" y=`"$($yy+3)`" fill=`"$($tg.Color)`" $mono font-size=`"11`">$(Enc $tg.Text)</text>"
    }

    # Fill and exit markers go above the tags so a label can never hide them
    if ($r.FillTime) {
        Add-Line "<circle cx=`"$(& $toX (Index-Of $b $r.FillTime))`" cy=`"$(& $toY $r.Entry)`" r=`"7`" fill=`"#f2f6fb`" stroke=`"#0a0e14`" stroke-width=`"2.5`"/>"
        $ex = & $toX (Index-Of $b $r.ExitTime); $ey = & $toY $r.ExitPrice
        Add-Line "<rect x=`"$($ex-6)`" y=`"$($ey-6)`" width=`"12`" height=`"12`" fill=`"#f2f6fb`" stroke=`"#0a0e14`" stroke-width=`"2`"/>"
    }

    # Callouts
    foreach ($a in $S.Notes) {
        $ax = & $toX (Index-Of $b $a.T); $ay = & $toY $a.P
        $tx = $ax + $a.DX; $ty = $ay + $a.DY
        $lines = $a.Text -split '\|'
        $tw = 14 + 7.0 * (($lines | Measure-Object -Property Length -Maximum).Maximum)
        $th = 8 + 17 * $lines.Count
        $bx = if ($a.DX -lt 0) { $tx - $tw } else { $tx }
        Add-Line "<line x1=`"$ax`" y1=`"$ay`" x2=`"$tx`" y2=`"$ty`" stroke=`"#e8b15a`" stroke-width=`"1.2`"/><circle cx=`"$ax`" cy=`"$ay`" r=`"3`" fill=`"#e8b15a`"/>"
        Add-Line "<rect x=`"$bx`" y=`"$($ty - $th/2)`" width=`"$tw`" height=`"$th`" rx=`"6`" fill=`"#2a2214`" stroke=`"#e8b15a`" stroke-opacity=`"0.6`"/>"
        $ly = $ty - $th / 2 + 18
        foreach ($l in $lines) { Add-Line "<text x=`"$($bx+7)`" y=`"$ly`" fill=`"#f5d9a8`" $font font-size=`"12.5`">$(Enc $l)</text>"; $ly += 17 }
    }

    Add-Line "<text x=`"$(($pL+$pR)/2)`" y=`"852`" text-anchor=`"middle`" fill=`"#6e7d8e`" $font font-size=`"13`">Time axis is Pacific Standard Time (PST, UTC-8). 9:30 a.m. ET = 6:30 a.m. PST. Candles are 5 minutes.</text>"
    Add-Line '</svg></body></html>'
    return $sb.ToString()
}

# ---------------- Scenarios (grouped for charts.md) ----------------
$specs = @(
    # ===== LONG WINNERS =====
    @{
        Id = 'L1-long-win-pullback'; Num = 'LONG WINNER L1'; Title = 'Long winner: fills on the pullback'
        Head = 'Long | target filled'; Expect = 'target'; ONH = 21540; ONL = 21440
        Bars = Parse-Bars @(
            '6:15,21490,21502,21482,21495','6:20,21495,21505,21486,21490','6:25,21490,21500,21480,21496',
            '6:30,21496,21528,21490,21524','6:35,21524,21585,21520,21578','6:40,21578,21600,21560,21594',
            '6:45,21594,21600,21562,21570','6:50,21570,21576,21540,21552','6:55,21552,21580,21548,21575',
            '7:00,21575,21592,21566,21588','7:05,21588,21604,21580,21600','7:10,21600,21612,21590,21606',
            '7:15,21606,21610,21585,21592','7:20,21592,21600,21578,21584','7:25,21584,21596,21574,21590',
            '7:30,21590,21598,21580,21586','7:35,21586,21594,21576,21582')
        Notes = @(
            @{ T = '6:35'; P = 21585; DX = -30; DY = -60; Text = 'Takes ONH, 6:40 closes above it' }
            @{ T = '6:50'; P = 21540; DX = 40; DY = 70; Text = 'Buy limit fills on the 6:50 dip' })
        Lesson = @('All checks pass at 6:45. Price dips', 'into the gap at 6:50, fills the buy,', 'then runs to the 2R target at 7:05.')
    }
    @{
        Id = 'L2-long-win-quick'; Num = 'LONG WINNER L2'; Title = 'Long winner: fills at 6:45, target by 6:55'
        Head = 'Long | target filled'; Expect = 'target'; ONH = 21600; ONL = 21500
        Bars = Parse-Bars @(
            '6:15,21540,21552,21532,21546','6:20,21546,21556,21538,21550','6:25,21550,21560,21542,21556',
            '6:30,21556,21590,21552,21586','6:35,21586,21640,21584,21632','6:40,21632,21650,21618,21644',
            '6:45,21644,21648,21602,21612','6:50,21612,21636,21606,21630','6:55,21630,21658,21624,21650',
            '7:00,21650,21668,21640,21660','7:05,21660,21672,21648,21654','7:10,21654,21666,21640,21646',
            '7:15,21646,21660,21636,21652','7:20,21652,21664,21640,21658','7:25,21658,21670,21646,21650',
            '7:30,21650,21662,21640,21656','7:35,21656,21666,21644,21648')
        Notes = @(
            @{ T = '6:55'; P = 21658; DX = 40; DY = -50; Text = 'Target hit at 6:55. Flat, done.' })
        Lesson = @('The fastest kind of winner. The 6:45', 'bar dips straight into the gap, the', 'buy fills, and 2R prints ten minutes', 'later. Nothing left to manage.')
    }
    # ===== SHORT WINNERS =====
    @{
        Id = 'S1-short-win-clean'; Num = 'SHORT WINNER S1'; Title = 'Short winner: clean drive down'
        Head = 'Short | target filled'; Expect = 'target'; ONH = 21600; ONL = 21500
        Bars = Parse-Bars @(
            '6:15,21560,21568,21548,21552','6:20,21552,21562,21542,21546','6:25,21546,21556,21538,21544',
            '6:30,21544,21548,21512,21516','6:35,21516,21520,21462,21470','6:40,21470,21486,21450,21456',
            '6:45,21456,21502,21452,21494','6:50,21494,21498,21470,21474','6:55,21474,21480,21446,21452',
            '7:00,21452,21460,21436,21442','7:05,21442,21454,21432,21450','7:10,21450,21458,21438,21444',
            '7:15,21444,21452,21430,21436','7:20,21436,21448,21428,21444','7:25,21444,21452,21434,21440',
            '7:30,21440,21450,21430,21446','7:35,21446,21454,21436,21442')
        Notes = @(
            @{ T = '6:35'; P = 21462; DX = -30; DY = 80; Text = 'Takes ONL, 6:40 closes below it' }
            @{ T = '6:45'; P = 21502; DX = 60; DY = -70; Text = 'Bounce into the gap fills the sell' })
        Lesson = @('Mirror of a long winner. Drive down,', 'ONL swept and closed below, bearish', 'gap. The 6:45 bounce fills the sell;', 'target prints at 6:55.')
    }
    @{
        Id = 'S2-short-win-judas'; Num = 'SHORT WINNER S2'; Title = 'Short winner: fake push up first, then the real move'
        Head = 'Short | target filled'; Expect = 'target'; ONH = 21530; ONL = 21470
        Bars = Parse-Bars @(
            '6:15,21500,21510,21492,21504','6:20,21504,21512,21496,21500','6:25,21500,21508,21494,21502',
            '6:30,21502,21540,21498,21508','6:35,21508,21510,21440,21448','6:40,21448,21466,21420,21428',
            '6:45,21428,21462,21424,21455','6:50,21455,21486,21450,21478','6:55,21478,21482,21440,21446',
            '7:00,21446,21452,21420,21426','7:05,21426,21436,21398,21404','7:10,21404,21418,21392,21410',
            '7:15,21410,21424,21402,21416','7:20,21416,21428,21404,21408','7:25,21408,21420,21396,21414',
            '7:30,21414,21422,21400,21406','7:35,21406,21418,21398,21412')
        Notes = @(
            @{ T = '6:30'; P = 21540; DX = 40; DY = -45; Text = 'Fake push above ONH (Judas swing)' }
            @{ T = '6:40'; P = 21420; DX = -30; DY = 60; Text = 'Real move: ONL swept, closed below' })
        Lesson = @('The first push up is a stop run that', 'closes back inside, so no long. The', 'drive down then passes every check,', 'and the short wins.')
    }
    # ===== NO TRADE =====
    @{
        Id = 'N1-no-trade-chop'; Num = 'NO TRADE N1'; Title = 'No trade: chop around the open'
        Head = 'Flat | nothing to do'; Expect = 'notrade'; ONH = 21580; ONL = 21460
        Bars = Parse-Bars @(
            '6:15,21510,21522,21502,21516','6:20,21516,21526,21508,21512','6:25,21512,21520,21504,21518',
            '6:30,21518,21534,21510,21528','6:35,21528,21536,21512,21516','6:40,21516,21528,21506,21522',
            '6:45,21522,21538,21514,21530','6:50,21530,21540,21518,21520','6:55,21520,21530,21508,21526',
            '7:00,21526,21542,21520,21534','7:05,21534,21544,21522,21528','7:10,21528,21536,21512,21518',
            '7:15,21518,21532,21510,21526','7:20,21526,21540,21518,21536','7:25,21536,21544,21524,21530',
            '7:30,21530,21538,21516,21522','7:35,21522,21534,21512,21528')
        Notes = @(
            @{ T = '6:40'; P = 21506; DX = 40; DY = 90; Text = 'Only +4 pts by 6:45. No drive.' })
        Lesson = @('The most common no-trade day: no', 'drive, no sweep, no gap. The post''s', 'rule is to close the laptop.')
    }
    @{
        Id = 'N2-no-trade-fake-breakout'; Num = 'NO TRADE N2'; Title = 'No trade: fake breakout above ONH'
        Head = 'Flat | filtered out'; Expect = 'notrade'; ONH = 21540; ONL = 21420
        Bars = Parse-Bars @(
            '6:15,21500,21512,21492,21505','6:20,21505,21516,21498,21510','6:25,21510,21520,21502,21516',
            '6:30,21516,21558,21512,21548','6:35,21548,21552,21505,21510','6:40,21510,21518,21480,21486',
            '6:45,21486,21494,21462,21470','6:50,21470,21476,21440,21448','6:55,21448,21455,21410,21418',
            '7:00,21418,21426,21385,21392','7:05,21392,21405,21370,21380','7:10,21380,21398,21372,21394',
            '7:15,21394,21402,21378,21385','7:20,21385,21396,21368,21374','7:25,21374,21388,21362,21380',
            '7:30,21380,21392,21370,21386','7:35,21386,21396,21374,21380')
        Notes = @(
            @{ T = '6:30'; P = 21558; DX = 40; DY = -40; Text = 'Wick above ONH, closes back below' }
            @{ T = '6:55'; P = 21410; DX = -20; DY = 115; Text = 'ONL breaks after 6:45: too late' })
        Lesson = @('Pokes above ONH but closes back', 'inside, so no long. The sell-off', 'starts after the 6:45 decision, so', 'no short either.')
    }
    @{
        Id = 'N3-no-trade-no-sweep'; Num = 'NO TRADE N3'; Title = 'No trade: strong move, but ONH never reached'
        Head = 'Flat | filtered out'; Expect = 'notrade'; ONH = 21600; ONL = 21420
        Bars = Parse-Bars @(
            '6:15,21470,21480,21462,21474','6:20,21474,21484,21466,21470','6:25,21470,21478,21460,21472',
            '6:30,21472,21500,21468,21496','6:35,21496,21545,21494,21540','6:40,21540,21572,21520,21566',
            '6:45,21566,21590,21560,21584','6:50,21584,21596,21550,21556','6:55,21556,21562,21506,21514',
            '7:00,21514,21526,21486,21494','7:05,21494,21502,21470,21478','7:10,21478,21490,21462,21486',
            '7:15,21486,21494,21470,21474','7:20,21474,21486,21460,21480','7:25,21480,21490,21468,21472',
            '7:30,21472,21484,21462,21478','7:35,21478,21488,21466,21470')
        Notes = @(
            @{ T = '6:50'; P = 21596; DX = 40; DY = -30; Text = 'Stalls just under ONH 21,600' }
            @{ T = '7:00'; P = 21486; DX = 50; DY = 120; Text = 'A long here would have been|stopped at 7:00' })
        Lesson = @('Drive and gap are there, but no', 'sweep. Price stalls under ONH and', 'falls. Skipping it avoided a loss.')
    }
    @{
        Id = 'N4-no-trade-no-fill'; Num = 'NO TRADE N4'; Title = 'No trade: valid setup, order never filled'
        Head = 'Long | not filled'; Expect = 'nofill'; ONH = 21520; ONL = 21430
        Bars = Parse-Bars @(
            '6:15,21470,21482,21462,21476','6:20,21476,21488,21468,21480','6:25,21480,21490,21472,21486',
            '6:30,21486,21512,21482,21508','6:35,21508,21570,21505,21562','6:40,21562,21590,21540,21584',
            '6:45,21584,21610,21570,21604','6:50,21604,21632,21596,21626','6:55,21626,21650,21612,21640',
            '7:00,21640,21662,21630,21655','7:05,21655,21668,21640,21660','7:10,21660,21672,21648,21652',
            '7:15,21652,21664,21636,21644','7:20,21644,21658,21630,21650','7:25,21650,21662,21640,21646',
            '7:30,21646,21656,21632,21640','7:35,21640,21650,21628,21636')
        Notes = @(
            @{ T = '6:55'; P = 21612; DX = 30; DY = 80; Text = 'Never dips to 21,526.|Order cancelled at 7:00.' })
        Lesson = @('Every check passes, but price never', 'comes back to the buy limit. Order', 'cancelled at 7:00. A missed winner:', 'the cost of waiting for a pullback.')
    }
    # ===== FAILED LONGS =====
    @{
        Id = 'FL1-long-stopped'; Num = 'FAILED LONG FL1'; Title = 'Failed long: stopped out'
        Head = 'Long | stopped out'; Expect = 'stop'; ONH = 21540; ONL = 21440
        Bars = Parse-Bars @(
            '6:15,21490,21500,21482,21494','6:20,21494,21504,21486,21490','6:25,21490,21498,21480,21494',
            '6:30,21494,21526,21490,21522','6:35,21522,21572,21518,21566','6:40,21566,21584,21550,21576',
            '6:45,21576,21580,21542,21548','6:50,21548,21552,21530,21534','6:55,21534,21540,21508,21512',
            '7:00,21512,21518,21480,21486','7:05,21486,21496,21470,21474','7:10,21474,21488,21462,21480',
            '7:15,21480,21490,21468,21472','7:20,21472,21484,21460,21478','7:25,21478,21488,21466,21470',
            '7:30,21470,21482,21458,21476','7:35,21476,21486,21464,21468')
        Notes = @(
            @{ T = '6:55'; P = 21508; DX = 60; DY = 245; Text = 'Falls back through the gap.|Stop hit at 6:55: -1R' })
        Lesson = @('At 6:45 this looks just like a long', 'winner. Five minutes after the fill,', 'price falls through the gap and the', 'stop. A full -1R loss.')
    }
    @{
        Id = 'FL2-long-time-stop'; Num = 'FAILED LONG FL2'; Title = 'Failed long: goes nowhere, closed at 7:30'
        Head = 'Long | time stop'; Expect = 'time'; ONH = 21540; ONL = 21440
        Bars = Parse-Bars @(
            '6:15,21490,21500,21482,21494','6:20,21494,21504,21486,21490','6:25,21490,21498,21480,21494',
            '6:30,21494,21526,21490,21522','6:35,21522,21572,21518,21566','6:40,21566,21584,21550,21576',
            '6:45,21576,21580,21542,21548','6:50,21548,21556,21532,21540','6:55,21540,21560,21528,21552',
            '7:00,21552,21566,21534,21540','7:05,21540,21556,21524,21530','7:10,21530,21548,21520,21544',
            '7:15,21544,21562,21530,21536','7:20,21536,21550,21522,21528','7:25,21528,21544,21520,21532',
            '7:30,21532,21546,21522,21538','7:35,21538,21550,21526,21534')
        Notes = @(
            @{ T = '7:30'; P = 21522; DX = -40; DY = 100; Text = 'Neither stop nor target.|Closed at 7:30 open: small loss' })
        Lesson = @('Same morning as FL1 up to 6:45.', 'After the fill, price drifts sideways.', 'No stop, no target. The 7:30 time', 'stop closes it for a small loss.')
    }
    # ===== FAILED SHORTS =====
    @{
        Id = 'FS1-short-stopped'; Num = 'FAILED SHORT FS1'; Title = 'Failed short: stopped out'
        Head = 'Short | stopped out'; Expect = 'stop'; ONH = 21560; ONL = 21480
        Bars = Parse-Bars @(
            '6:15,21530,21540,21522,21526','6:20,21526,21534,21516,21520','6:25,21520,21528,21510,21524',
            '6:30,21524,21530,21490,21494','6:35,21494,21498,21445,21450','6:40,21450,21468,21430,21440',
            '6:45,21440,21482,21438,21476','6:50,21476,21512,21470,21506','6:55,21506,21540,21500,21534',
            '7:00,21534,21566,21528,21558','7:05,21558,21578,21550,21572','7:10,21572,21584,21560,21576',
            '7:15,21576,21590,21566,21582','7:20,21582,21592,21570,21574','7:25,21574,21586,21562,21580',
            '7:30,21580,21590,21570,21576','7:35,21576,21586,21566,21572')
        Notes = @(
            @{ T = '6:50'; P = 21512; DX = 120; DY = 150; Text = 'Price snaps back above ONL.|Stop hit at 6:50: -1R' })
        Lesson = @('A breakdown that is reclaimed', 'straight away. At 6:45 it looks the', 'same as a short winner. Stop hit', 'at 6:50 for a full -1R.')
    }
    @{
        Id = 'FS2-short-time-stop'; Num = 'FAILED SHORT FS2'; Title = 'Failed short: goes nowhere, closed at 7:30'
        Head = 'Short | time stop'; Expect = 'time'; ONH = 21600; ONL = 21500
        Bars = Parse-Bars @(
            '6:15,21560,21568,21548,21552','6:20,21552,21562,21542,21546','6:25,21546,21556,21538,21544',
            '6:30,21544,21548,21512,21516','6:35,21516,21520,21462,21470','6:40,21470,21486,21450,21456',
            '6:45,21456,21502,21452,21494','6:50,21494,21510,21486,21504','6:55,21504,21514,21490,21496',
            '7:00,21496,21512,21484,21506','7:05,21506,21516,21494,21500','7:10,21500,21512,21488,21508',
            '7:15,21508,21518,21496,21502','7:20,21502,21514,21490,21510','7:25,21510,21518,21498,21504',
            '7:30,21504,21516,21494,21500','7:35,21500,21512,21490,21496')
        Notes = @(
            @{ T = '7:30'; P = 21516; DX = -40; DY = -110; Text = 'Neither stop nor target.|Closed at 7:30 open: small loss' })
        Lesson = @('Same morning as S1 up to 6:45.', 'After the fill, the drop stalls and', 'price chops. The 7:30 time stop', 'closes it for a small loss.')
    }
)

$edge = "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe"
if (-not (Test-Path $edge)) { $edge = "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe" }
if (-not (Test-Path $edge)) { throw 'Microsoft Edge was not found.' }

$summary = @()
foreach ($S in $specs) {
    $r = Evaluate-Day $S
    if ($r.Outcome -ne $S.Expect) { throw "$($S.Id): rules produced '$($r.Outcome)' but the scenario expects '$($S.Expect)'" }
    $S.Checks = Get-Checks $S $r
    $html = New-Html $S $r
    $hp = Join-Path $HtmlDir "$($S.Id).html"
    [System.IO.File]::WriteAllText($hp, $html, (New-Object System.Text.UTF8Encoding $false))
    $png = Join-Path $OutDir "$($S.Id).png"
    if (Test-Path $png) { Remove-Item $png -Force }
    $args2 = @('--headless=new', '--disable-gpu', '--hide-scrollbars', '--force-device-scale-factor=1', '--window-size=1440,900', "--screenshot=$png", ([System.Uri]$hp).AbsoluteUri)
    $p = Start-Process -FilePath $edge -ArgumentList $args2 -PassThru -WindowStyle Hidden
    if (-not $p.WaitForExit(25000)) { Stop-Process -Id $p.Id -Force; throw "Edge timed out on $($S.Id)" }
    Start-Sleep -Milliseconds 300
    if (-not (Test-Path $png)) { throw "Screenshot missing for $($S.Id)" }
    $summary += [pscustomobject]@{ Id = $S.Id; Outcome = $r.Outcome; Dir = $r.Dir; Gap = "$($r.GapLo)-$($r.GapHi)"; Entry = $r.Entry; Stop = $r.Stop; Target = $r.Target; Fill = $r.FillTime; Exit = "$($r.ExitPrice) @ $($r.ExitTime)"; R = $r.R }
}
$summary | Format-Table -AutoSize | Out-String -Width 220 | Write-Output

# Builds the example PNGs for the opening-drive README.
# Prices are fictional. Times are Pacific Standard Time (UTC-8).
# Requires Microsoft Edge (headless screenshot).

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Web

$Root = Split-Path -Parent $PSScriptRoot
if (-not $Root) { $Root = Split-Path -Parent $MyInvocation.MyCommand.Path }
$ChartsDir = $PSScriptRoot
$HtmlDir = Join-Path $env:TEMP 'xl2w-charts'
New-Item -ItemType Directory -Force -Path $HtmlDir | Out-Null

function U([string]$Value) {
    return [System.Web.HttpUtility]::HtmlEncode($Value)
}

function Money([double]$Value) {
    return ('{0:N0}' -f [math]::Round($Value, 0))
}

function Parse-Bars([string[]]$Rows) {
    $bars = @()
    foreach ($row in $Rows) {
        $p = $row.Split(',')
        $bars += [pscustomobject]@{
            T = $p[0]
            O = [double]$p[1]
            H = [double]$p[2]
            L = [double]$p[3]
            C = [double]$p[4]
        }
    }
    return $bars
}

function Bar-At($Bars, [string]$Time) {
    return $Bars | Where-Object { $_.T -eq $Time } | Select-Object -First 1
}

function Test-Setup($Spec) {
    $byTime = @{}
    foreach ($bar in $Spec.Bars) { $byTime[$bar.T] = $bar }

    $c1 = $byTime['6:30']
    $c3 = $byTime['6:40']
    if (-not $c1 -or -not $c3) { throw "$($Spec.Id): missing 6:30 or 6:40 bar" }

    if ($Spec.Side -eq 'long') {
        if ($c3.L -le $c1.H) { throw "$($Spec.Id): no bullish fair value gap" }
        $fvgLo = $c1.H
        $fvgHi = $c3.L
        $sweepHigh = ($Spec.Bars | Where-Object { $_.T -in @('6:30','6:35','6:40') } | Measure-Object H -Maximum).Maximum
        if ($sweepHigh -le $Spec.OvernightHigh) { throw "$($Spec.Id): overnight high was not swept" }
        if ($c1.O -ge $Spec.OvernightHigh) { throw "$($Spec.Id): open was not below the overnight high" }
    }
    elseif ($Spec.Side -eq 'short') {
        if ($c3.H -ge $c1.L) { throw "$($Spec.Id): no bearish fair value gap" }
        $fvgLo = $c3.H
        $fvgHi = $c1.L
        $sweepLow = ($Spec.Bars | Where-Object { $_.T -in @('6:30','6:35','6:40') } | Measure-Object L -Minimum).Minimum
        if ($sweepLow -ge $Spec.OvernightLow) { throw "$($Spec.Id): overnight low was not swept" }
        if ($c1.O -le $Spec.OvernightLow) { throw "$($Spec.Id): open was not above the overnight low" }
    }
    elseif ($Spec.Side -eq 'flat') {
        $fvgLo = $null
        $fvgHi = $null
        for ($i = 0; $i -le $Spec.Bars.Count - 3; $i++) {
            $a = $Spec.Bars[$i]
            $c = $Spec.Bars[$i + 2]
            if ($c.L -gt $a.H) { throw "$($Spec.Id): unexpected bullish gap at $($a.T)" }
            if ($c.H -lt $a.L) { throw "$($Spec.Id): unexpected bearish gap at $($a.T)" }
        }
        $hi = ($Spec.Bars | Measure-Object H -Maximum).Maximum
        $lo = ($Spec.Bars | Measure-Object L -Minimum).Minimum
        if ($hi -ge $Spec.OvernightHigh) { throw "$($Spec.Id): chop swept the overnight high" }
        if ($lo -le $Spec.OvernightLow) { throw "$($Spec.Id): chop swept the overnight low" }
    }
    else {
        throw "Unknown side $($Spec.Side)"
    }

    $result = [ordered]@{
        FvgLo = $fvgLo
        FvgHi = $fvgHi
        ExitR = $null
    }

    if ($Spec.Side -eq 'flat') { return $result }

    $entryBar = $byTime[$Spec.EntryTime]
    if ($Spec.Entry -lt $fvgLo -or $Spec.Entry -gt $fvgHi) {
        throw "$($Spec.Id): entry $($Spec.Entry) is outside the gap $fvgLo-$fvgHi"
    }
    if ($Spec.Entry -lt $entryBar.L -or $Spec.Entry -gt $entryBar.H) {
        throw "$($Spec.Id): entry is not traded on the $($Spec.EntryTime) bar"
    }

    $risk = [math]::Abs($Spec.Entry - $Spec.Stop)
    if ($risk -le 0) { throw "$($Spec.Id): risk is zero" }
    if ($Spec.Side -eq 'long' -and $Spec.Stop -ge $fvgLo) { throw "$($Spec.Id): long stop is not below the gap" }
    if ($Spec.Side -eq 'short' -and $Spec.Stop -le $fvgHi) { throw "$($Spec.Id): short stop is not above the gap" }

    $entryIndex = 0
    for ($i = 0; $i -lt $Spec.Bars.Count; $i++) {
        if ($Spec.Bars[$i].T -eq $Spec.EntryTime) { $entryIndex = $i }
    }

    $exitIndex = -1
    for ($i = 0; $i -lt $Spec.Bars.Count; $i++) {
        if ($Spec.Bars[$i].T -eq $Spec.ExitTime) { $exitIndex = $i }
    }
    if ($exitIndex -lt $entryIndex) { throw "$($Spec.Id): exit is before entry" }

    for ($i = $entryIndex; $i -le $exitIndex; $i++) {
        $bar = $Spec.Bars[$i]
        $isExit = ($i -eq $exitIndex)
        if ($Spec.Side -eq 'long') {
            $stopped = $bar.L -le $Spec.Stop
            $targeted = $bar.H -ge $Spec.Target
        }
        else {
            $stopped = $bar.H -ge $Spec.Stop
            $targeted = $bar.L -le $Spec.Target
        }
        if ($Spec.ExitKind -eq 'stop') {
            if (-not $isExit -and $stopped) { throw "$($Spec.Id): stop hit early on $($bar.T)" }
            if (-not $isExit -and $targeted) { throw "$($Spec.Id): target hit before the stop" }
            if ($isExit -and -not $stopped) { throw "$($Spec.Id): exit bar does not trade the stop" }
        }
        elseif ($Spec.ExitKind -eq 'target') {
            if (-not $isExit -and $targeted) { throw "$($Spec.Id): target hit early on $($bar.T)" }
            if (-not $isExit -and $stopped) { throw "$($Spec.Id): stopped before the target" }
            if ($isExit -and -not $targeted) { throw "$($Spec.Id): exit bar does not trade the target" }
            if ($isExit -and $stopped) { throw "$($Spec.Id): exit bar also trades the stop" }
        }
        elseif ($Spec.ExitKind -eq 'time') {
            if ($stopped) { throw "$($Spec.Id): time-stop example traded the stop" }
            if ($targeted) { throw "$($Spec.Id): time-stop example traded the target" }
        }
    }

    if ($Spec.Side -eq 'long') { $pnl = $Spec.ExitPrice - $Spec.Entry }
    else { $pnl = $Spec.Entry - $Spec.ExitPrice }
    $result.ExitR = [math]::Round($pnl / $risk, 2)
    return $result
}

function New-ChartHtml($Spec, $Checked) {
    $W = 1440
    $H = 900
    $plotL = 408
    $plotR = 1316
    $plotT = 176
    $plotB = 792
    $n = $Spec.Bars.Count
    $slot = ($plotR - $plotL) / $n

    $prices = @()
    foreach ($bar in $Spec.Bars) { $prices += $bar.H; $prices += $bar.L }
    $prices += $Spec.OvernightHigh
    $prices += $Spec.OvernightLow
    if ($Spec.Side -ne 'flat') {
        $prices += $Spec.Entry
        $prices += $Spec.Stop
        $prices += $Spec.Target
        $prices += $Spec.ExitPrice
        $prices += $Checked.FvgLo
        $prices += $Checked.FvgHi
    }
    $pad = 36
    $pMin = ($prices | Measure-Object -Minimum).Minimum - $pad
    $pMax = ($prices | Measure-Object -Maximum).Maximum + $pad

    function TY([double]$Price) {
        $t = ($Price - $pMin) / ($pMax - $pMin)
        return [math]::Round($plotB - ($t * ($plotB - $plotT)), 2)
    }
    function TX([int]$Index) {
        return [math]::Round($plotL + (($Index + 0.5) * $slot), 2)
    }
    function TIndex([string]$Time) {
        for ($i = 0; $i -lt $Spec.Bars.Count; $i++) {
            if ($Spec.Bars[$i].T -eq $Time) { return $i }
        }
        throw "Missing time $Time"
    }

    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine('<!DOCTYPE html>')
    [void]$sb.AppendLine('<html><head><meta charset="utf-8">')
    [void]$sb.AppendLine('<style>html,body{margin:0;padding:0;background:#0a0e14;width:1440px;height:900px;overflow:hidden}</style>')
    [void]$sb.AppendLine('</head><body>')
    [void]$sb.AppendLine("<svg xmlns=`"http://www.w3.org/2000/svg`" width=`"$W`" height=`"$H`" viewBox=`"0 0 $W $H`">")
    [void]$sb.AppendLine('<rect width="1440" height="900" fill="#0a0e14"/>')

    [void]$sb.AppendLine('<text x="32" y="42" fill="#8ea0b5" font-family="Segoe UI, sans-serif" font-size="13" letter-spacing="1.6">X-L2WTRADES-01  |  ILLUSTRATED EXAMPLE  |  NOT A LIVE CHART</text>')
    [void]$sb.AppendLine("<text x=`"32`" y=`"82`" fill=`"#f2f6fb`" font-family=`"Segoe UI, sans-serif`" font-size=`"30`" font-weight=`"650`">$(U $Spec.Title)</text>")

    $pill = if ($Spec.Side -eq 'flat') { 'NO TRADE' } else { ('{0:+0.00;-0.00}R' -f $Checked.ExitR) }
    $pillFill = if ($Spec.Side -eq 'flat') { '#243041' } elseif ($Checked.ExitR -ge 0) { '#143528' } else { '#3a1c22' }
    $pillInk = if ($Spec.Side -eq 'flat') { '#d5deea' } elseif ($Checked.ExitR -ge 0) { '#7dffa8' } else { '#ff8b98' }
    $pillW = 148
    $pillX = 1440 - 32 - $pillW
    [void]$sb.AppendLine("<rect x=`"$pillX`" y=`"48`" width=`"$pillW`" height=`"40`" rx=`"20`" fill=`"$pillFill`"/>")
    [void]$sb.AppendLine("<text x=`"$($pillX + $pillW/2)`" y=`"74`" text-anchor=`"middle`" fill=`"$pillInk`" font-family=`"Consolas, Segoe UI, sans-serif`" font-size=`"18`" font-weight=`"700`">$(U $pill)</text>")

    [void]$sb.AppendLine('<rect x="24" y="124" width="348" height="748" rx="18" fill="#121820"/>')
    [void]$sb.AppendLine('<rect x="388" y="124" width="1028" height="748" rx="18" fill="#121820"/>')

    [void]$sb.AppendLine('<text x="48" y="164" fill="#8ea0b5" font-family="Segoe UI, sans-serif" font-size="13" letter-spacing="1.4">TRADE TICKET</text>')
    [void]$sb.AppendLine("<text x=`"48`" y=`"198`" fill=`"#f2f6fb`" font-family=`"Segoe UI, sans-serif`" font-size=`"22`" font-weight=`"650`">$(U $Spec.TicketHead)</text>")

    $rowY = 236
    foreach ($row in $Spec.Rows) {
        [void]$sb.AppendLine("<text x=`"48`" y=`"$rowY`" fill=`"#8ea0b5`" font-family=`"Segoe UI, sans-serif`" font-size=`"14`">$(U $row.Label)</text>")
        [void]$sb.AppendLine("<text x=`"348`" y=`"$rowY`" text-anchor=`"end`" fill=`"#f2f6fb`" font-family=`"Consolas, Segoe UI, sans-serif`" font-size=`"15`">$(U $row.Value)</text>")
        $rowY += 32
    }

    $rowY += 8
    [void]$sb.AppendLine("<text x=`"48`" y=`"$rowY`" fill=`"#8ea0b5`" font-family=`"Segoe UI, sans-serif`" font-size=`"13`" letter-spacing=`"1.4`">6:45 A.M. PST CHECKS</text>")
    $rowY += 32
    foreach ($check in $Spec.Checks) {
        $mark = if ($check.Pass) { 'YES' } else { 'NO' }
        $markFill = if ($check.Pass) { '#143528' } else { '#3a1c22' }
        $markInk = if ($check.Pass) { '#7dffa8' } else { '#ff8b98' }
        [void]$sb.AppendLine("<rect x=`"48`" y=`"$($rowY - 16)`" width=`"42`" height=`"22`" rx=`"6`" fill=`"$markFill`"/>")
        [void]$sb.AppendLine("<text x=`"69`" y=`"$rowY`" text-anchor=`"middle`" fill=`"$markInk`" font-family=`"Segoe UI, sans-serif`" font-size=`"11`" font-weight=`"700`">$mark</text>")
        [void]$sb.AppendLine("<text x=`"100`" y=`"$rowY`" fill=`"#d5deea`" font-family=`"Segoe UI, sans-serif`" font-size=`"14`">$(U $check.Text)</text>")
        $rowY += 30
    }

    [void]$sb.AppendLine('<text x="48" y="828" fill="#6e7d8e" font-family="Segoe UI, sans-serif" font-size="12">Fictional 5-minute bars. All times PST.</text>')
    [void]$sb.AppendLine('<text x="48" y="848" fill="#6e7d8e" font-family="Segoe UI, sans-serif" font-size="12">Not a recorded session. Not trading advice.</text>')

    # Decision window 6:30 through the bar that opens at 6:55 (window ends 7:00).
    $iOpen = TIndex '6:30'
    $iEnd = TIndex '7:00'
    $bandX = [math]::Round($plotL + ($iOpen * $slot), 2)
    $bandW = [math]::Round(($iEnd - $iOpen) * $slot, 2)
    [void]$sb.AppendLine("<rect x=`"$bandX`" y=`"$plotT`" width=`"$bandW`" height=`"$($plotB - $plotT)`" fill=`"#e8b15a`" fill-opacity=`"0.13`"/>")
    [void]$sb.AppendLine("<text x=`"$plotL`" y=`"158`" fill=`"#e8b15a`" font-family=`"Segoe UI, sans-serif`" font-size=`"13`">Gold band = 6:30-7:00 a.m. PST opening drive</text>")
    if ($Spec.Side -ne 'flat') {
        [void]$sb.AppendLine("<text x=`"$plotR`" y=`"158`" text-anchor=`"end`" fill=`"#8ea0b5`" font-family=`"Segoe UI, sans-serif`" font-size=`"13`">White dot = entry fill. White square = exit fill.</text>")
    }

    $span = $pMax - $pMin
    $step = 20
    if ($span -gt 280) { $step = 40 }
    if ($span -gt 520) { $step = 50 }
    $tick = [math]::Ceiling($pMin / $step) * $step
    while ($tick -lt $pMax) {
        $y = TY $tick
        [void]$sb.AppendLine("<line x1=`"$plotL`" y1=`"$y`" x2=`"$plotR`" y2=`"$y`" stroke=`"#243041`" stroke-width=`"1`"/>")
        [void]$sb.AppendLine("<text x=`"$($plotR + 12)`" y=`"$($y + 4)`" fill=`"#8ea0b5`" font-family=`"Consolas, Segoe UI, sans-serif`" font-size=`"12`">$(Money $tick)</text>")
        $tick += $step
    }

    if ($null -ne $Checked.FvgLo) {
        $yTop = TY $Checked.FvgHi
        $yBot = TY $Checked.FvgLo
        $fvgX = [math]::Round($plotL + ((TIndex '6:40') * $slot), 2)
        [void]$sb.AppendLine("<rect x=`"$fvgX`" y=`"$yTop`" width=`"$([math]::Round($plotR - $fvgX, 2))`" height=`"$([math]::Round($yBot - $yTop, 2))`" fill=`"#3d8bfd`" fill-opacity=`"0.16`" stroke=`"#6aa7ff`" stroke-opacity=`"0.7`"/>")
    }

    function Draw-Level([double]$Price, [string]$Label, [string]$Color, [string]$Dash, [string]$FromTime, [string]$LabelAt) {
        $y = TY $Price
        $x1 = $plotL
        if ($FromTime) {
            $x1 = [math]::Round($plotL + ((TIndex $FromTime) * $slot), 2)
        }
        if ($Dash -ne 'none') {
            [void]$sb.AppendLine("<line x1=`"$x1`" y1=`"$y`" x2=`"$plotR`" y2=`"$y`" stroke=`"$Color`" stroke-width=`"1.4`" stroke-dasharray=`"$Dash`"/>")
        }
        if (-not $Label) { return $null }
        $text = U $Label
        $w = 10 + ($Label.Length * 7.2)
        $labelX = if ($LabelAt -eq 'end') { $plotR - $w - 8 } else { $x1 + 8 }
        return [pscustomobject]@{ Y = $y; W = $w; Text = $text; Color = $Color; X1 = $labelX }
    }

    $tags = @()
    $tags += Draw-Level $Spec.OvernightHigh ("ONH " + (Money $Spec.OvernightHigh)) '#e8b15a' '5 4' '' 'start'
    $tags += Draw-Level $Spec.OvernightLow ("ONL " + (Money $Spec.OvernightLow)) '#e8b15a' '5 4' '' 'start'
    if ($Spec.Side -ne 'flat') {
        $from = $Spec.EntryTime
        $tags += Draw-Level $Spec.Stop ("STOP " + (Money $Spec.Stop)) '#ff5c6a' '2 4' $from 'end'
        $tags += Draw-Level $Spec.Target ("TARGET " + (Money $Spec.Target)) '#3dd6c6' '6 4' $from 'end'
        Draw-Level $Spec.Entry '' '#d5deea' '2 3' $from 'end' | Out-Null
        if ($null -ne $Checked.FvgLo) {
            $mid = ($Checked.FvgLo + $Checked.FvgHi) / 2
            $tags += Draw-Level $mid 'FVG' '#9ec1ff' 'none' '6:40' 'start'
        }
    }

    $levelTags = @($tags | Where-Object { $_ })

    for ($i = 0; $i -lt $n; $i++) {
        $bar = $Spec.Bars[$i]
        $x = TX $i
        $yO = TY $bar.O
        $yC = TY $bar.C
        $yH = TY $bar.H
        $yL = TY $bar.L
        $up = $bar.C -ge $bar.O
        $color = if ($up) { '#2fce8b' } else { '#ff5c6a' }
        $bodyTop = [math]::Min($yO, $yC)
        $bodyH = [math]::Max(1.5, [math]::Abs($yC - $yO))
        $bodyW = [math]::Round($slot * 0.58, 2)
        [void]$sb.AppendLine("<line x1=`"$x`" y1=`"$yH`" x2=`"$x`" y2=`"$yL`" stroke=`"$color`" stroke-width=`"1.6`"/>")
        [void]$sb.AppendLine("<rect x=`"$($x - $bodyW/2)`" y=`"$bodyTop`" width=`"$bodyW`" height=`"$([math]::Round($bodyH,2))`" fill=`"$color`" rx=`"1`"/>")
        if ($i % 1 -eq 0) {
            [void]$sb.AppendLine("<text x=`"$x`" y=`"822`" text-anchor=`"middle`" fill=`"#8ea0b5`" font-family=`"Consolas, Segoe UI, sans-serif`" font-size=`"11`">$($bar.T)</text>")
        }
    }

    if ($Spec.Side -ne 'flat') {
        $ex = TX (TIndex $Spec.EntryTime)
        $ey = TY $Spec.Entry
        [void]$sb.AppendLine("<circle cx=`"$ex`" cy=`"$ey`" r=`"6`" fill=`"#f2f6fb`" stroke=`"#0a0e14`" stroke-width=`"2`"/>")
        $xx = TX (TIndex $Spec.ExitTime)
        $xy = TY $Spec.ExitPrice
        [void]$sb.AppendLine("<rect x=`"$($xx - 5)`" y=`"$($xy - 5)`" width=`"10`" height=`"10`" fill=`"#f2f6fb`" stroke=`"#0a0e14`" stroke-width=`"1.5`"/>")
    }

    # Level tags go last so candles and markers never cover them.
    $placed = @()
    foreach ($tag in ($levelTags | Sort-Object Y)) {
        $x = $tag.X1
        foreach ($prev in $placed) {
            if ([math]::Abs($tag.Y - $prev.Y) -lt 18 -and $x -lt ($prev.X + $prev.W + 6)) {
                $x = $prev.X + $prev.W + 6
            }
        }
        $placed += [pscustomobject]@{ X = $x; Y = $tag.Y; W = $tag.W }
        [void]$sb.AppendLine("<rect x=`"$x`" y=`"$($tag.Y - 11)`" width=`"$([math]::Round($tag.W,1))`" height=`"16`" rx=`"4`" fill=`"#121820`" fill-opacity=`"0.92`"/>")
        [void]$sb.AppendLine("<text x=`"$($x + 4)`" y=`"$($tag.Y + 1)`" fill=`"$($tag.Color)`" font-family=`"Consolas, Segoe UI, sans-serif`" font-size=`"11`">$($tag.Text)</text>")
    }

    [void]$sb.AppendLine("<text x=`"$((($plotL+$plotR)/2))`" y=`"852`" text-anchor=`"middle`" fill=`"#6e7d8e`" font-family=`"Segoe UI, sans-serif`" font-size=`"13`">Time axis is Pacific Standard Time (PST, UTC-8). Candles are 5 minutes.</text>")
    [void]$sb.AppendLine('</svg></body></html>')
    return $sb.ToString()
}

$longBars = Parse-Bars @(
    '6:15,21450,21468,21438,21460'
    '6:20,21460,21478,21448,21455'
    '6:25,21455,21482,21450,21478'
    '6:30,21478,21535,21468,21528'
    '6:35,21528,21605,21522,21592'
    '6:40,21592,21628,21570,21618'
    '6:45,21618,21624,21548,21588'
    '6:50,21588,21645,21580,21638'
    '6:55,21638,21688,21630,21675'
    '7:00,21675,21695,21640,21648'
    '7:05,21648,21655,21598,21610'
    '7:10,21610,21620,21572,21584'
    '7:15,21584,21598,21555,21570'
    '7:20,21570,21582,21542,21574'
    '7:25,21574,21588,21552,21562'
)

$shortBars = Parse-Bars @(
    '6:15,21540,21555,21525,21532'
    '6:20,21532,21545,21518,21522'
    '6:25,21522,21530,21500,21508'
    '6:30,21508,21515,21455,21462'
    '6:35,21462,21470,21385,21398'
    '6:40,21398,21415,21355,21362'
    '6:45,21362,21440,21355,21390'
    '6:50,21390,21400,21340,21348'
    '6:55,21348,21355,21270,21295'
    '7:00,21295,21322,21288,21318'
    '7:05,21318,21358,21308,21350'
    '7:10,21350,21382,21342,21374'
    '7:15,21374,21398,21358,21366'
    '7:20,21366,21380,21344,21358'
    '7:25,21358,21372,21346,21364'
)

$stopBars = Parse-Bars @(
    '6:15,21455,21472,21440,21462'
    '6:20,21462,21480,21448,21458'
    '6:25,21458,21485,21450,21475'
    '6:30,21475,21538,21465,21525'
    '6:35,21525,21595,21518,21585'
    '6:40,21585,21615,21570,21602'
    '6:45,21602,21612,21545,21560'
    '6:50,21560,21562,21470,21505'
    '6:55,21505,21515,21440,21455'
    '7:00,21455,21465,21395,21410'
    '7:05,21410,21425,21370,21385'
    '7:10,21385,21405,21360,21395'
    '7:15,21395,21420,21380,21400'
    '7:20,21400,21415,21375,21388'
    '7:25,21388,21400,21370,21392'
)

$timeBars = Parse-Bars @(
    '6:15,21450,21468,21438,21460'
    '6:20,21460,21478,21448,21455'
    '6:25,21455,21482,21450,21478'
    '6:30,21478,21535,21468,21528'
    '6:35,21528,21605,21522,21592'
    '6:40,21592,21628,21570,21618'
    '6:45,21618,21624,21548,21590'
    '6:50,21590,21625,21578,21608'
    '6:55,21608,21638,21596,21612'
    '7:00,21612,21642,21592,21602'
    '7:05,21602,21628,21582,21598'
    '7:10,21598,21618,21578,21610'
    '7:15,21610,21632,21590,21615'
    '7:20,21615,21630,21594,21602'
    '7:25,21602,21620,21588,21608'
    '7:30,21608,21622,21592,21600'
)

$chopBars = Parse-Bars @(
    '6:30,21480,21495,21468,21488'
    '6:35,21488,21502,21478,21476'
    '6:40,21476,21484,21458,21466'
    '6:45,21466,21490,21460,21485'
    '6:50,21485,21505,21475,21470'
    '6:55,21470,21480,21452,21474'
    '7:00,21474,21492,21465,21482'
    '7:05,21482,21498,21472,21468'
    '7:10,21468,21478,21450,21472'
    '7:15,21472,21496,21464,21490'
    '7:20,21490,21508,21470,21478'
    '7:25,21478,21486,21455,21462'
    '7:30,21462,21488,21458,21484'
    '7:35,21484,21500,21470,21475'
    '7:40,21475,21482,21448,21470'
    '7:45,21470,21498,21462,21492'
    '7:50,21492,21506,21476,21480'
    '7:55,21480,21490,21460,21468'
    '8:00,21468,21485,21458,21476'
)

$specs = @(
    @{
        Id = '01-long-target-exit'
        File = '01-long-target-exit.png'
        Title = 'Long entry, target exit'
        TicketHead = 'Long | target filled'
        Side = 'long'
        Bars = $longBars
        OvernightHigh = 21520
        OvernightLow = 21420
        Entry = 21560
        EntryTime = '6:45'
        Stop = 21500
        Target = 21680
        ExitTime = '6:55'
        ExitPrice = 21680
        ExitKind = 'target'
        Rows = @(
            @{ Label = 'Chart'; Value = '5-min | PST' }
            @{ Label = 'Entry'; Value = '21,560 at 6:45' }
            @{ Label = 'Stop'; Value = '21,500' }
            @{ Label = 'Target (2R)'; Value = '21,680' }
            @{ Label = 'Exit'; Value = '21,680 at 6:55' }
            @{ Label = 'After the exit'; Value = 'Flat by 8:00' }
        )
    }
    @{
        Id = '02-short-target-exit'
        File = '02-short-target-exit.png'
        Title = 'Short entry, target exit'
        TicketHead = 'Short | target filled'
        Side = 'short'
        Bars = $shortBars
        OvernightHigh = 21570
        OvernightLow = 21480
        Entry = 21430
        EntryTime = '6:45'
        Stop = 21505
        Target = 21280
        ExitTime = '6:55'
        ExitPrice = 21280
        ExitKind = 'target'
        Rows = @(
            @{ Label = 'Chart'; Value = '5-min | PST' }
            @{ Label = 'Entry'; Value = '21,430 at 6:45' }
            @{ Label = 'Stop'; Value = '21,505' }
            @{ Label = 'Target (2R)'; Value = '21,280' }
            @{ Label = 'Exit'; Value = '21,280 at 6:55' }
            @{ Label = 'After the exit'; Value = 'Flat by 8:00' }
        )
    }
    @{
        Id = '03-stop-exit'
        File = '03-stop-exit.png'
        Title = 'Valid long, then stop exit'
        TicketHead = 'Long | stopped out'
        Side = 'long'
        Bars = $stopBars
        OvernightHigh = 21520
        OvernightLow = 21400
        Entry = 21555
        EntryTime = '6:45'
        Stop = 21485
        Target = 21695
        ExitTime = '6:50'
        ExitPrice = 21485
        ExitKind = 'stop'
        Rows = @(
            @{ Label = 'Chart'; Value = '5-min | PST' }
            @{ Label = 'Entry'; Value = '21,555 at 6:45' }
            @{ Label = 'Stop'; Value = '21,485' }
            @{ Label = 'Target (2R)'; Value = '21,695' }
            @{ Label = 'Exit'; Value = '21,485 at 6:50' }
            @{ Label = 'Later selloff'; Value = 'Not a new trade' }
        )
    }
    @{
        Id = '04-time-stop-exit'
        File = '04-time-stop-exit.png'
        Title = 'Time stop at 7:30 a.m. PST'
        TicketHead = 'Long | flattened on time'
        Side = 'long'
        Bars = $timeBars
        OvernightHigh = 21520
        OvernightLow = 21420
        Entry = 21560
        EntryTime = '6:45'
        Stop = 21500
        Target = 21680
        ExitTime = '7:30'
        ExitPrice = 21608
        ExitKind = 'time'
        Rows = @(
            @{ Label = 'Chart'; Value = '5-min | PST' }
            @{ Label = 'Entry'; Value = '21,560 at 6:45' }
            @{ Label = 'Stop'; Value = '21,500' }
            @{ Label = 'Target (2R)'; Value = '21,680' }
            @{ Label = 'Exit'; Value = '21,608 at 7:30' }
            @{ Label = 'Why flat'; Value = 'Neither side hit' }
        )
    }
    @{
        Id = '05-no-trade'
        File = '05-no-trade.png'
        Title = 'No expansion, no trade'
        TicketHead = 'Flat | day skipped'
        Side = 'flat'
        Bars = $chopBars
        OvernightHigh = 21540
        OvernightLow = 21420
        Rows = @(
            @{ Label = 'Chart'; Value = '5-min | PST' }
            @{ Label = 'Open'; Value = '21,480 at 6:30' }
            @{ Label = 'Entry'; Value = 'None' }
            @{ Label = 'Stop'; Value = 'None' }
            @{ Label = 'Exit'; Value = 'Flat at 8:00' }
            @{ Label = 'Rest of day'; Value = 'Left alone' }
        )
    }
)

$edge = "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe"
if (-not (Test-Path $edge)) {
    $edge = "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe"
}
if (-not (Test-Path $edge)) { throw 'Microsoft Edge was not found.' }

$summary = @()
foreach ($spec in $specs) {
    if ($spec.Side -eq 'long') {
        $passExpand = $true
        $passSweep = $true
        $passGap = $true
    }
    elseif ($spec.Side -eq 'short') {
        $passExpand = $true
        $passSweep = $true
        $passGap = $true
    }
    else {
        $passExpand = $false
        $passSweep = $false
        $passGap = $false
    }

    $checked = Test-Setup $spec
    $gapText = 'Fair value gap'
    if ($spec.Side -eq 'flat') {
        $checks = @(
            @{ Pass = $false; Text = 'Aggressive expansion' }
            @{ Pass = $false; Text = 'Overnight high or low swept' }
            @{ Pass = $false; Text = 'Fair value gap' }
        )
    }
    else {
        $dir = if ($spec.Side -eq 'long') { 'up' } else { 'down' }
        $level = if ($spec.Side -eq 'long') { 'Overnight high swept' } else { 'Overnight low swept' }
        $checks = @(
            @{ Pass = $true; Text = "Expansion $dir" }
            @{ Pass = $true; Text = $level }
            @{ Pass = $true; Text = ("Gap " + (Money $checked.FvgLo) + "-" + (Money $checked.FvgHi)) }
        )
    }
    $spec.Checks = $checks

    $html = New-ChartHtml $spec $checked
    $htmlPath = Join-Path $HtmlDir ($spec.Id + '.html')
    [System.IO.File]::WriteAllText($htmlPath, $html, (New-Object System.Text.UTF8Encoding $false))

    $pngPath = Join-Path $ChartsDir $spec.File
    if (Test-Path $pngPath) { Remove-Item $pngPath -Force }
    $uri = ([System.Uri]$htmlPath).AbsoluteUri
    $argList = @(
        '--headless=new'
        '--disable-gpu'
        '--hide-scrollbars'
        '--force-device-scale-factor=1'
        '--window-size=1440,900'
        "--screenshot=$pngPath"
        $uri
    )
    $proc = Start-Process -FilePath $edge -ArgumentList $argList -PassThru -WindowStyle Hidden
    $finished = $proc.WaitForExit(25000)
    if (-not $finished) {
        Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue
        throw "Edge timed out on $($spec.Id)"
    }
    Start-Sleep -Milliseconds 300
    if (-not (Test-Path $pngPath)) { throw "Screenshot missing for $($spec.Id)" }
    $summary += [pscustomobject]@{
        Id = $spec.Id
        R = $checked.ExitR
        FvgLo = $checked.FvgLo
        FvgHi = $checked.FvgHi
        Png = $pngPath
        Bytes = (Get-Item $pngPath).Length
    }
}

$summary | Format-List | Out-String | Write-Output

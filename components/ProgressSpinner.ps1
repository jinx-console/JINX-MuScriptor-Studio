function global:New-StudioSpinner {
    param(
        [string]$Section = "Page3.Spin" # Читает Size, Speed, Thickness из ui.ini
    )
    $t = $global:CurrentTheme
    $cfg = if ($script:UI.ContainsKey($Section)) { $script:UI[$Section] } else { @{} }
    $sz    = if ($cfg.Size)      { [int]$cfg.Size }      else { 36 }
    $speed = if ($cfg.Speed)     { [int]$cfg.Speed }     else { 14 }
    $thick = if ($cfg.Thickness) { [float]$cfg.Thickness } else { 3.5 }

    $panel = New-Object DoubleBufferedPanel
    $panel.Size = New-Object System.Drawing.Size($sz, $sz)
    $state = @{ Angle = 0; Active = $true; Speed = $speed; Thick = $thick }
    $panel.Tag = $state

    $panel.Add_Paint({
        param($s, $e)
        $st = $s.Tag
        if (-not $st.Active) { return }
        $g = $e.Graphics
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $pad = [int][Math]::Ceiling($st.Thick)
        $rect = New-Object System.Drawing.Rectangle($pad, $pad, ($s.Width - $pad * 2), ($s.Height - $pad * 2))
        if ($rect.Width -le 4 -or $rect.Height -le 4) { return }

        $penBg = New-Object System.Drawing.Pen($global:CurrentTheme.Border, $st.Thick)
        $penFg = New-Object System.Drawing.Pen($global:CurrentTheme.AccentRed, $st.Thick)
        $penFg.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
        $penFg.EndCap   = [System.Drawing.Drawing2D.LineCap]::Round

        $g.DrawEllipse($penBg, $rect)
        $g.DrawArc($penFg, $rect, $st.Angle, 110)

        $penBg.Dispose(); $penFg.Dispose()
    })

    $timer = New-Object System.Windows.Forms.Timer
    $timer.Interval = 30
    $timer.Tag = $panel
    $timer.Add_Tick({
        param($s, $e)
        $p = $s.Tag
        if ($p -and -not $p.IsDisposed -and $p.Tag.Active) {
            $p.Tag.Angle = ($p.Tag.Angle + $p.Tag.Speed) % 360
            $p.Invalidate()
        }
    })
    $timer.Start()

    return @{
        Control = $panel
        Timer   = $timer
        Start   = { $panel.Tag.Active = $true; $timer.Start() }.GetNewClosure()
        Stop    = { $panel.Tag.Active = $false; $timer.Stop(); $panel.Invalidate() }.GetNewClosure()
    }
}

function global:New-StudioProgressBar {
    param(
        [string]$Section = "Page3.Progress" # Читает Height из ui.ini
    )
    $t = $global:CurrentTheme
    $cfg = if ($script:UI.ContainsKey($Section)) { $script:UI[$Section] } else {@{}}
    $h = if ($cfg.Height) { [int]$cfg.Height } else { 14 }

    $bar = New-Object DoubleBufferedPanel
    $bar.Height = $h
    $bar.Dock = "Top"
    $bar.Tag = @{ Percent = 0 }

    $bar.Add_Paint({
        param($s, $e)
        $pct = [Math]::Max(0, [Math]::Min(100, [int]$s.Tag.Percent))
        $g = $e.Graphics
        $brBg = New-Object System.Drawing.SolidBrush($global:CurrentTheme.SurfaceAlt)
        $brFg = New-Object System.Drawing.SolidBrush($global:CurrentTheme.AccentRed)
        $g.FillRectangle($brBg, 0, 0, $s.Width, $s.Height)
        if ($pct -gt 0) {
            $w = [int](($s.Width * $pct) / 100.0)
            $g.FillRectangle($brFg, 0, 0, $w, $s.Height)
        }
        $brBg.Dispose(); $brFg.Dispose()
    })

    return @{
        Control    = $bar
        SetPercent = { param([int]$Val) $bar.Tag.Percent = $Val; $bar.Invalidate() }.GetNewClosure()
    }
}

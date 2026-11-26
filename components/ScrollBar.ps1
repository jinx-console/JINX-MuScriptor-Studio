function global:New-StudioScrollBar {
    param(
        [ValidateSet("Vertical", "Horizontal")]
        [string]$Orientation = "Vertical",
        [int]$Thickness = 12
    )

    $bar = New-Object DoubleBufferedPanel
    if ($Orientation -eq "Vertical") {
        $bar.Dock = "Right"
        $bar.Width = $Thickness
    } else {
        $bar.Dock = "Bottom"
        $bar.Height = $Thickness
    }

    $st = @{
        Orientation = $Orientation
        Minimum     = 0
        Maximum     = 100
        Value       = 0
        SmallChange = 2
        LargeChange = 12
        Hovered     = $false
        Dragging    = $false
        DragOffset  = 0
        OnScroll    = $null
    }
    $bar.Tag = $st

    $getThumbRect = {
        $w = $bar.ClientSize.Width
        $h = $bar.ClientSize.Height
        $range = [Math]::Max(1, ($st.Maximum - $st.Minimum))
        $total = $range + $st.LargeChange
        $ratio = [Math]::Max(0.0, [Math]::Min(1.0, (($st.Value - $st.Minimum) / [double]$range)))

        if ($st.Orientation -eq "Vertical") {
            $thumbH = [Math]::Max(24, [int](($st.LargeChange / [double]$total) * $h))
            $travel = [Math]::Max(1, ($h - $thumbH - 4))
            $y = 2 + [int][Math]::Round($ratio * $travel)
            return [System.Drawing.Rectangle]::new(2, $y, ($w - 4), $thumbH)
        } else {
            $thumbW = [Math]::Max(28, [int](($st.LargeChange / [double]$total) * $w))
            $travel = [Math]::Max(1, ($w - $thumbW - 4))
            $x = 2 + [int][Math]::Round($ratio * $travel)
            return [System.Drawing.Rectangle]::new($x, 2, $thumbW, ($h - 4))
        }
    }.GetNewClosure()

    $setValueFromPos = {
        param([int]$Pos)
        $w = $bar.ClientSize.Width
        $h = $bar.ClientSize.Height
        $range = [Math]::Max(1, ($st.Maximum - $st.Minimum))
        $total = $range + $st.LargeChange

        if ($st.Orientation -eq "Vertical") {
            $thumbH = [Math]::Max(24, [int](($st.LargeChange / [double]$total) * $h))
            $travel = [Math]::Max(1, ($h - $thumbH - 4))
            $ratio  = [Math]::Max(0.0, [Math]::Min(1.0, (($Pos - 2 - $st.DragOffset) / [double]$travel)))
        } else {
            $thumbW = [Math]::Max(28, [int](($st.LargeChange / [double]$total) * $w))
            $travel = [Math]::Max(1, ($w - $thumbW - 4))
            $ratio  = [Math]::Max(0.0, [Math]::Min(1.0, (($Pos - 2 - $st.DragOffset) / [double]$travel)))
        }

        $newVal = $st.Minimum + [int][Math]::Round($ratio * $range)
        if ($newVal -ne $st.Value) {
            $st.Value = $newVal
            $bar.Invalidate()
            if ($null -ne $st.OnScroll) {
                & $st.OnScroll $bar @{ NewValue = $newVal }
            }
        }
    }.GetNewClosure()



    $bar.Add_Paint({
        param($s, $e)
        $th = $global:CurrentTheme
        $g  = $e.Graphics
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::None

        $brTrack = New-Object System.Drawing.SolidBrush($th.ScrollTrack)
        $g.FillRectangle($brTrack, 0, 0, $s.Width, $s.Height)
        $brTrack.Dispose()

        $rect = & $getThumbRect
        $thumbCol = if ($st.Dragging -or $st.Hovered) { $th.TextMuted } else { $th.ScrollThumb }
        $brThumb = New-Object System.Drawing.SolidBrush($thumbCol)
        $g.FillRectangle($brThumb, $rect)
        $brThumb.Dispose()
    }.GetNewClosure())





    $bar.Add_MouseEnter({ $st.Hovered = $true; $bar.Invalidate() }.GetNewClosure())
    $bar.Add_MouseLeave({ $st.Hovered = $false; if (-not $st.Dragging) { $bar.Invalidate() } }.GetNewClosure())

    $bar.Add_MouseDown({
        param($s, $e)
        if ($e.Button -ne "Left") { return }
        $rect = & $getThumbRect
        $st.Dragging = $true
        if ($rect.Contains($e.Location)) {
            $st.DragOffset = if ($st.Orientation -eq "Vertical") { $e.Y - $rect.Y } else { $e.X - $rect.X }
        } else {
            $st.DragOffset = if ($st.Orientation -eq "Vertical") { [int]($rect.Height / 2) } else { [int]($rect.Width / 2) }
            $pos = if ($st.Orientation -eq "Vertical") { $e.Y } else { $e.X }
            & $setValueFromPos $pos
        }
        $bar.Invalidate()
    }.GetNewClosure())

    $bar.Add_MouseMove({
        param($s, $e)
        if (-not $st.Dragging) { return }
        $pos = if ($st.Orientation -eq "Vertical") { $e.Y } else { $e.X }
        & $setValueFromPos $pos
    }.GetNewClosure())

    $bar.Add_MouseUp({
        $st.Dragging = $false
        $bar.Invalidate()
    }.GetNewClosure())

    return @{
        Control  = $bar
        State    = $st
        SetRange = {
            param([int]$Max, [int]$Val)
            $st.Maximum = [Math]::Max(1, $Max)
            $st.Value   = [Math]::Max($st.Minimum, [Math]::Min($st.Maximum, $Val))
            $bar.Invalidate()
        }.GetNewClosure()
    }
}

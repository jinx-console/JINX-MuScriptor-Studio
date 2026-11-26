function global:Draw-StudioSheetCanvas {
    param(
        [System.Drawing.Graphics]$Graphics,
        [int]$Width,
        [int]$Height,
        [hashtable]$State
    )
    $t  = $global:CurrentTheme
    $tr = $State.Tracks[$State.SheetTrack]
    if (-not $tr) { return }

    $penLine = New-Object System.Drawing.Pen($t.TextMuted, 1.1)
    $brInk   = New-Object System.Drawing.SolidBrush($t.TextPrimary)
    $fontHdr = New-Object System.Drawing.Font("Segoe UI Emoji", 12, [System.Drawing.FontStyle]::Bold)

    $Graphics.DrawString("Партитура: $($tr.Name)  |  Темп: $($State.Bpm) BPM", $fontHdr, $brInk, 24, 14)

    $perRow = [Math]::Max(12, [int](($Width - 80) / 28))
    $rows   = [Math]::Min(6, [Math]::Ceiling($tr.Notes.Count / [double]$perRow))
    for ($r = 0; $r -lt $rows; $r++) {
        $baseY = 60 + $r * 105
        for ($ln = 0; $ln -lt 5; $ln++) {
            $Graphics.DrawLine($penLine, 24, ($baseY + $ln * 10), ($Width - 24), ($baseY + $ln * 10))
        }
        $slice = $tr.Notes | Select-Object -Skip ($r * $perRow) -First $perRow
        $ni = 0
        foreach ($n in $slice) {
            $nx = 45 + $ni * 28
            $step = [Math]::Round(($n.Pitch - 64) * 0.58)
            $ny = $baseY + 40 - $step * 5
            $Graphics.FillEllipse($brInk, ($nx - 5), ($ny - 4), 10, 8)
            $Graphics.DrawLine($penLine, ($nx + 4), $ny, ($nx + 4), ($ny - 24))
            $ni++
        }
    }
    $penLine.Dispose(); $brInk.Dispose(); $fontHdr.Dispose()
}

function global:Print-StudioSheet {
    param([hashtable]$State)
    if ($State.Tracks.Count -eq 0) { return }
    $pd = New-Object System.Drawing.Printing.PrintDocument
    $pd.Add_PrintPage({
        param($sender, $ev)
        $tr = $State.Tracks[$State.SheetTrack]
        $g = $ev.Graphics
        $pen = New-Object System.Drawing.Pen([System.Drawing.Color]::Black, 1.2)
        $br  = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::Black)
        $g.DrawString("MuScriptor Studio — $($tr.Name) ($($State.Bpm) BPM)", (New-Object System.Drawing.Font("Segoe UI Emoji", 14, [System.Drawing.FontStyle]::Bold)), $br, 40, 40)
        $perRow = 26
        $rows = [Math]::Min(8, [Math]::Ceiling($tr.Notes.Count / [double]$perRow))
        for ($r = 0; $r -lt $rows; $r++) {
            $by = 100 + $r * 110
            for ($l = 0; $l -lt 5; $l++) { $g.DrawLine($pen, 40, ($by + $l * 10), 760, ($by + $l * 10)) }
            $slice = $tr.Notes | Select-Object -Skip ($r * $perRow) -First $perRow
            $ni = 0
            foreach ($n in $slice) {
                $nx = 60 + $ni * 26
                $ny = $by + 40 - [Math]::Round(($n.Pitch - 64) * 0.58) * 5
                $g.FillEllipse($br, ($nx - 5), ($ny - 4), 10, 8)
                $ni++
            }
        }
        $pen.Dispose(); $br.Dispose()
    }.GetNewClosure())
    $dlg = New-Object System.Windows.Forms.PrintDialog
    $dlg.Document = $pd
    if ($dlg.ShowDialog() -eq "OK") { $pd.Print() }
}

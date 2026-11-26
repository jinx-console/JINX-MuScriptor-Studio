function global:New-StudioSlider {
    param(
        [string]$Caption,
        [int]$Min = 0,
        [int]$Max = 100,
        [int]$Val = 50,
        [int]$Width = 220,
        [System.Drawing.Color]$ColL,
        [System.Drawing.Color]$ColC,
        [System.Drawing.Color]$ColR
    )
    $t = $global:CurrentTheme
    $box = New-Object System.Windows.Forms.Panel
    $box.Size = New-Object System.Drawing.Size(($Width + 56), 32)
    $box.Margin = New-Object System.Windows.Forms.Padding(0, 2, 22, 2)

    $lbl = New-Object System.Windows.Forms.Label
    $lbl.Text = $Caption
    $lbl.AutoSize = $true
    $lbl.Location = New-Object System.Drawing.Point(0, 7)
    $lbl.ForeColor = $t.TextPrimary

    $lbl.Font = New-Object System.Drawing.Font("Segoe UI", 8.5, [System.Drawing.FontStyle]::Regular)

    $tb = New-Object StudioGradientSlider
    $tb.Minimum = $Min
    $tb.Maximum = $Max
    $tb.Value   = $Val
    $tb.LeftColor   = $ColL
    $tb.CenterColor = $ColC
    $tb.RightColor  = $ColR
    $tb.BorderColor = $t.Border
    $tb.Size = New-Object System.Drawing.Size($Width, 26)
    $tb.Location = New-Object System.Drawing.Point(52, 3)

    $box.Controls.Add($lbl)
    $box.Controls.Add($tb)
    return @{ Box = $box; Bar = $tb }
}

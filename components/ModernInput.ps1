function global:New-StudioModernInput {
    param(
        [int]$X = 0,
        [int]$Y = 0,
        [int]$Width = 300,
        [int]$Height = 32,
        [string]$Text = "",
        [bool]$ReadOnly = $false
    )

    $th = $global:CurrentTheme

    $box = New-Object DoubleBufferedPanel
    $box.Location = New-Object System.Drawing.Point($X, $Y)
    $box.Size = New-Object System.Drawing.Size($Width, $Height)
    $box.BackColor = $th.InputBg
    $box.Tag = $false

    $box.Add_Paint({
        param($s, $e)
        $cTh = $global:CurrentTheme
        $penCol = if ([bool]$s.Tag) { $cTh.AccentRed } else { $cTh.InputBorder }
        $pen = New-Object System.Drawing.Pen($penCol, 1)
        $e.Graphics.DrawRectangle($pen, 0, 0, ($s.Width - 1), ($s.Height - 1))
        $pen.Dispose()
    })

    $tb = New-Object System.Windows.Forms.TextBox
    $tb.BorderStyle = [System.Windows.Forms.BorderStyle]::None
    $tb.BackColor = $th.InputBg
    $tb.ForeColor = $th.InputText
    $tb.Font = New-Object System.Drawing.Font("Segoe UI", 9.5)
    $tb.ReadOnly = $ReadOnly
    $tb.Text = $Text
    $tb.Location = New-Object System.Drawing.Point(10, [int](($Height - 16) / 2))
    $tb.Width = $Width - 20

    $tb.Add_GotFocus({  $box.Tag = $true;  $box.Invalidate() }.GetNewClosure())
    $tb.Add_LostFocus({ $box.Tag = $false; $box.Invalidate() }.GetNewClosure())
    $box.Add_Click({ $tb.Focus() | Out-Null }.GetNewClosure())

    $box.Controls.Add($tb)
    return @{ Box = $box; TextBox = $tb }
}

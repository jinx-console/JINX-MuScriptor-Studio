function global:New-StudioConsole {
    $t = $global:CurrentTheme
    $box = New-Object System.Windows.Forms.RichTextBox
    $box.Dock = "Fill"
    $box.ReadOnly = $true
    $box.BorderStyle = "None"
    $box.BackColor = $t.Surface
    $box.ForeColor = $t.TextPrimary
    $box.Font = New-Object System.Drawing.Font("Consolas", 9.5)

    return @{
        Control = $box
        Append  = {
            param([string]$Line)
            if (-not $box.IsDisposed) {
                $box.AppendText("$Line`r`n")
                $box.ScrollToCaret()
            }
        }.GetNewClosure()
        Clear   = {
            if (-not $box.IsDisposed) { $box.Clear() }
        }.GetNewClosure()
    }
}

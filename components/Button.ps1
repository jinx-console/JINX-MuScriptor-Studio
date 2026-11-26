function global:New-StudioButton {
    param(
        [string]$Text,
        [switch]$Primary,
        [int]$Width = 90,
        [int]$Height = 32,
        [ValidateSet("SharpTile", "Chamfer", "Capsule", "Ghost", "Button3D")]
        [string]$Variant = "SharpTile"
    )
    $t = $global:CurrentTheme

    if ($null -ne ([System.Management.Automation.PSTypeName]'StudioModernButton').Type) {
        $b = New-Object StudioModernButton
        $b.Text = $Text
        $b.Variant = $Variant
        $b.Size = New-Object System.Drawing.Size($Width, $Height)
        $b.Margin = New-Object System.Windows.Forms.Padding(0, 0, 6, 0)

        if ($Primary) {
            $b.FillColor      = $t.BtnPrimaryBg
            $b.HoverColor     = $t.BtnPrimaryHover
            $b.ForeColor      = $t.BtnPrimaryText
            $b.BorderSize     = 0
            $b.AccentBarColor = [System.Drawing.Color]::Empty
            $b.Font = New-Object System.Drawing.Font("Segoe UI Emoji", 8.5, [System.Drawing.FontStyle]::Bold)
        } else {
            $b.FillColor   = $t.BtnBg
            $b.HoverColor  = $t.BtnHover
            $b.ForeColor   = $t.BtnText
            $b.BorderColor = $t.BtnBorder
            $b.BorderSize  = 1
            $b.Font = New-Object System.Drawing.Font("Segoe UI Emoji", 8.5)
        }
        return $b
    }

    # итаемый fallback, если кастомный контрол StudioModernButton не загружен
    $fb = New-Object System.Windows.Forms.Button
    $fb.Text = $Text
    $fb.Size = New-Object System.Drawing.Size($Width, $Height)
    $fb.Margin = New-Object System.Windows.Forms.Padding(0, 0, 6, 0)
    $fb.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
    $fb.Cursor = [System.Windows.Forms.Cursors]::Hand
    if ($Primary) {
        $fb.BackColor = $t.BtnPrimaryBg
        $fb.ForeColor = $t.BtnPrimaryText
        $fb.FlatAppearance.BorderSize = 0
        $fb.Font = New-Object System.Drawing.Font("Segoe UI Emoji", 8.5, [System.Drawing.FontStyle]::Bold)
    } else {
        $fb.BackColor = $t.BtnBg
        $fb.ForeColor = $t.BtnText
        $fb.FlatAppearance.BorderColor = $t.BtnBorder
        $fb.FlatAppearance.BorderSize = 1
        $fb.Font = New-Object System.Drawing.Font("Segoe UI Emoji", 8.5)
    }
    return $fb
}
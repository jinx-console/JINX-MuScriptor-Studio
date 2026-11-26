function global:New-StudioHeaderBar {
    param(
        [System.Collections.IDictionary]$Themes,
        [System.Collections.IDictionary]$Langs,
        [scriptblock]$OnThemeChanged,
        [scriptblock]$OnLangChanged
    )

    $bar = New-Object System.Windows.Forms.Panel
    $bar.Dock = "Top"
    $bar.Height = 46

    $mark = New-Object System.Windows.Forms.Panel
    $mark.Size = New-Object System.Drawing.Size(11, 11)
    $mark.Location = New-Object System.Drawing.Point(18, 18)

    $title = New-Object System.Windows.Forms.Label
    $title.Text = "MuScriptor Studio"
    $title.Font = New-Object System.Drawing.Font("Segoe UI Emoji", 11, [System.Drawing.FontStyle]::Bold)
    $title.AutoSize = $true
    $title.Location = New-Object System.Drawing.Point(36, 13)

    [string[]]$themeIds = @($Themes.Keys)
    $combo = New-Object StudioModernCombo
    $combo.Name = "ThemeCombo"
    $combo.Font = New-Object System.Drawing.Font("Segoe UI", 9)
    $combo.Size = New-Object System.Drawing.Size(155, 25)
    $combo.Location = New-Object System.Drawing.Point(650, 10)
    $combo.Anchor = "Top, Right"
    foreach ($k in $themeIds) {
        [void]$combo.Items.Add([string]$Themes[$k])
    }
    if ($combo.Items.Count -gt 0) { $tIdx = [Array]::IndexOf($themeIds, [string]$global:CurrentTheme.Id); $combo.SelectedIndex = if ($tIdx -ge 0) { $tIdx } else { 0 } }

    [string[]]$langIds = if ($Langs) { @($Langs.Keys) } else { @("ru") }
    $langCombo = New-Object StudioModernCombo
    $langCombo.Name = "LangCombo"
    $langCombo.Font = New-Object System.Drawing.Font("Segoe UI", 9)
    $langCombo.Size = New-Object System.Drawing.Size(58, 25)
    $langCombo.Location = New-Object System.Drawing.Point(584, 10)
    $langCombo.Anchor = "Top, Right"
    foreach ($lk in $langIds) {
        [void]$langCombo.Items.Add([string]$Langs[$lk])
    }
    if ($langCombo.Items.Count -gt 0) { $lIdx = [Array]::IndexOf($langIds, [string]$global:CurrentLang); $langCombo.SelectedIndex = if ($lIdx -ge 0) { $lIdx } else { 0 } }

    $btnHelp = New-StudioButton -Text "?" -Width 28 -Height 25
    $btnHelp.Font = New-Object System.Drawing.Font("Segoe UI", 9.5, [System.Drawing.FontStyle]::Bold)
    $btnHelp.Location = New-Object System.Drawing.Point(548, 10)
    $btnHelp.Anchor = "Top, Right"
    $btnHelp.Add_Click({
        Show-StudioHelpHtml -Anchor $global:StudioActivePageId
    })

    $bar.Controls.Add($mark)
    $bar.Controls.Add($title)
    $bar.Controls.Add($btnHelp)
    $bar.Controls.Add($langCombo)
    $bar.Controls.Add($combo)
    $combo.BringToFront()
    $langCombo.BringToFront()
    $btnHelp.BringToFront()

    $bar.Add_Resize({
        param($s, $e)
        $cb = $null; $lcb = $null; $hb = $null
        foreach ($ctrl in $s.Controls) {
            if ($ctrl.Name -eq "ThemeCombo")           { $cb  = $ctrl }
            elseif ($ctrl.Name -eq "LangCombo")        { $lcb = $ctrl }
            elseif ($ctrl -is [StudioModernButton])    { $hb  = $ctrl }
        }
        if ($null -ne $cb) {
            $cb.Location = New-Object System.Drawing.Point([Math]::Max(340, ($s.ClientSize.Width - $cb.Width - 16)), 10)
            if ($null -ne $lcb) {
                $lcb.Location = New-Object System.Drawing.Point(($cb.Left - $lcb.Width - 8), 10)
                if ($null -ne $hb) {
                    $hb.Location = New-Object System.Drawing.Point(($lcb.Left - $hb.Width - 8), 10)
                }
            }
        }
    })

    $combo.Add_SelectedIndexChanged({
        $idx = $combo.SelectedIndex
        if ($idx -ge 0 -and $idx -lt $themeIds.Length) {
            $chosenThemeId = $themeIds.GetValue($idx)
            if ($null -ne $OnThemeChanged) { & $OnThemeChanged $chosenThemeId }
        }
    }.GetNewClosure())

    $langCombo.Add_SelectedIndexChanged({
        $idx = $langCombo.SelectedIndex
        if ($idx -ge 0 -and $idx -lt $langIds.Length) {
            $chosenLangId = $langIds.GetValue($idx)
            if ($null -ne $OnLangChanged) { & $OnLangChanged $chosenLangId }
        }
    }.GetNewClosure())

    return @{
        Control    = $bar
        ApplyTheme = {
            param($t)
            $bar.BackColor          = $t.Surface
            $mark.BackColor         = $t.AccentRed
            $title.ForeColor        = $t.TextPrimary
            foreach ($box in @($combo, $langCombo)) {
                $box.SurfaceColor   = $t.InputBg
                $box.BorderColor    = $t.InputBorder
                $box.AccentColor    = $t.AccentRed
                $box.BackColor      = $t.InputBg
                $box.ForeColor      = $t.InputText
                $box.Invalidate()
            }
            $btnHelp.FillColor      = $t.BtnBg
            $btnHelp.HoverColor     = $t.BtnHover
            $btnHelp.ForeColor      = $t.BtnText
            $btnHelp.BorderColor    = $t.BtnBorder
            $btnHelp.Invalidate()
        }.GetNewClosure()
    }
}

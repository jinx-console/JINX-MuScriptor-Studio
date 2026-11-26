function global:New-StudioTrackList {
    param([scriptblock]$OnChanged)

    $t = $global:CurrentTheme

    $expandedW  = 276
    $collapsedW = 28

    $side = New-Object System.Windows.Forms.Panel
    $side.Dock = "Left"
    $side.Width = $collapsedW
    $side.BackColor = $t.Surface

    # 1. Шапка в развёрнутом виде
    $headerPanel = New-Object System.Windows.Forms.Panel
    $headerPanel.Dock = "Top"
    $headerPanel.Height = 36
    $headerPanel.BackColor = $t.SurfaceAlt
    $headerPanel.Visible = $false
    $headerPanel.Add_Paint({
        param($s, $e)
        $pen = New-Object System.Drawing.Pen($global:CurrentTheme.Border, 1)
        $e.Graphics.DrawLine($pen, 0, ($s.Height - 1), $s.Width, ($s.Height - 1))
        $pen.Dispose()
    })

    $lblTitle = New-Object System.Windows.Forms.Label
    $lblTitle.Text = (T "TracksTitle")
    $lblTitle.AutoSize = $true
    $lblTitle.Location = New-Object System.Drawing.Point(10, 11)
    $lblTitle.ForeColor = $t.TextMuted
    $lblTitle.Font = New-Object System.Drawing.Font("Segoe UI", 8, [System.Drawing.FontStyle]::Bold)

    $btnCollapse = New-StudioButton -Text "◀ Скрыть" -Width 72 -Height 24
    $btnCollapse.Location = New-Object System.Drawing.Point(($expandedW - 80), 6)
    $headerPanel.Controls.AddRange(@($lblTitle, $btnCollapse))

    # 2. Нижняя студийная карточка настроек выбранного стебля (All Tracks или инструмент)
    $fxPanel = New-Object System.Windows.Forms.Panel
    $fxPanel.Dock = "Bottom"
    $fxPanel.Height = 240
    $fxPanel.BackColor = $t.SurfaceAlt
    $fxPanel.Visible = $false; if ($null -ne $global:StudioFxPanelHeight -and [int]$global:StudioFxPanelHeight -ge 28) { $fxPanel.Height = [int]$global:StudioFxPanelHeight }
    # Верхняя ручка-складка для сворачивания панели вниз мышью (↕ от 26 px до 240 px)
    $fxGrip = New-Object DoubleBufferedPanel
    $fxGrip.Dock = "Top"
    $fxGrip.Height = 8
    $fxGrip.BackColor = $t.SurfaceAlt
    $fxGrip.Cursor = [System.Windows.Forms.Cursors]::SizeNS
    $fxGrip.Tag = $false
    $fxGrip.Add_MouseEnter({ $fxGrip.Tag = $true;  $fxGrip.Invalidate() }.GetNewClosure())
    $fxGrip.Add_MouseLeave({ $fxGrip.Tag = $false; $fxGrip.Invalidate() }.GetNewClosure())
    $fxGrip.Add_Paint({
        param($s, $e)
        $cTh = $global:CurrentTheme
        $g = $e.Graphics
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $penTop = New-Object System.Drawing.Pen($cTh.Border, 1)
        $g.DrawLine($penTop, 0, 0, $s.Width, 0)
        $penTop.Dispose()
        $pillCol = if ([bool]$s.Tag) { $cTh.TextPrimary } else { $cTh.TextMuted }
        $brPill  = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(165, $pillCol))
        $pw = 34; $ph = 3
        $px = [int](($s.Width - $pw) / 2)
        $g.FillRectangle($brPill, $px, 3, $pw, $ph)
        $brPill.Dispose()
    }.GetNewClosure())
    $fxStripe = New-Object System.Windows.Forms.Panel
    $fxStripe.Bounds = New-Object System.Drawing.Rectangle(10, 11, 4, 15)
    $fxStripe.BackColor = $t.TextMuted
    $lblFxFoldIcon = New-Object System.Windows.Forms.Label
    $lblFxFoldIcon.Text = if ($null -ne $global:StudioFxPanelHeight -and [int]$global:StudioFxPanelHeight -le 34) { "▲" } else { "▼" }
    $lblFxFoldIcon.Font = New-Object System.Drawing.Font("Segoe UI", 7.0, [System.Drawing.FontStyle]::Bold)
    $lblFxFoldIcon.ForeColor = $t.TextMuted
    $lblFxFoldIcon.TextAlign = "MiddleCenter"
    $lblFxFoldIcon.Bounds = New-Object System.Drawing.Rectangle(17, 10, 14, 16)
    $lblFxFoldIcon.Cursor = [System.Windows.Forms.Cursors]::SizeNS
    $lblFxTrack = New-Object System.Windows.Forms.Label
    $lblFxTrack.Text = "All Tracks"
    $lblFxTrack.Font = New-Object System.Drawing.Font("Segoe UI", 8.5, [System.Drawing.FontStyle]::Bold)
    $lblFxTrack.ForeColor = $t.TextPrimary
    $lblFxTrack.Bounds = New-Object System.Drawing.Rectangle(32, 10, ($expandedW - 104), 17)
    $lblFxTrack.Cursor = [System.Windows.Forms.Cursors]::SizeNS
    $btnResetFx = New-StudioButton -Text "↺ Reset" -Width 62 -Height 19
    $btnResetFx.Font = New-Object System.Drawing.Font("Segoe UI", 7.8, [System.Drawing.FontStyle]::Bold)
    $btnResetFx.Location = New-Object System.Drawing.Point(($expandedW - 70), 9)
    $fxDrag = @{ Active = $false; StartY = 0; StartH = 240 }
    $startFxDrag = {
        param($s, $e)
        if ($e.Button -ne "Left") { return }
        $fxDrag.Active = $true
        $fxDrag.StartY = [System.Windows.Forms.Control]::MousePosition.Y
        $fxDrag.StartH = $fxPanel.Height
    }.GetNewClosure()
    $moveFxDrag = {
        param($s, $e)
        if (-not $fxDrag.Active) { return }
        $dy = [System.Windows.Forms.Control]::MousePosition.Y - $fxDrag.StartY
        $newH = [Math]::Max(28, [Math]::Min(240, ($fxDrag.StartH - $dy)))
        if ($fxPanel.Height -ne $newH) {
            $fxPanel.Height = $newH
            $lblFxFoldIcon.Text = if ($newH -le 34) { "▲" } else { "▼" }; $global:StudioFxPanelHeight = $newH
        }
    }.GetNewClosure()
    $endFxDrag = {
        $fxDrag.Active = $false
    }.GetNewClosure()
    $toggleFxFold = {
        $newH = if ($fxPanel.Height -le 34) { 240 } else { 28 }
        $fxPanel.Height = $newH
        $lblFxFoldIcon.Text = if ($newH -le 34) { "▲" } else { "▼" }; $global:StudioFxPanelHeight = $newH
    }.GetNewClosure()
    foreach ($gripCtrl in @($fxGrip, $lblFxFoldIcon, $lblFxTrack)) {
        $gripCtrl.Add_MouseDown($startFxDrag)
        $gripCtrl.Add_MouseMove($moveFxDrag)
        $gripCtrl.Add_MouseUp($endFxDrag)
        $gripCtrl.Add_DoubleClick($toggleFxFold)
    }
    $fxPanel.Controls.AddRange(@($fxGrip, $fxStripe, $lblFxFoldIcon, $lblFxTrack, $btnResetFx))

    $fxControls = @{}

    function global:Get-StudioTrackSections {
        param([int]$TargetTrIdx, $TracksList, [double]$BpmVal)
        $bVal = if ($BpmVal -gt 0) { $BpmVal } else { 120.0 }
        $gapThreshold = [Math]::Max(1.25, (120.0 / $bVal))

        $sections = [System.Collections.Generic.List[object]]::new()
        $anchor = [double]::PositiveInfinity
        $maxEndSoFar = -1.0
        $minP = 127; $maxP = 0

        foreach ($tr in $TracksList) {
            if ($TargetTrIdx -ge 0 -and [int]$tr.Index -ne $TargetTrIdx) { continue }
            foreach ($n in $tr.Notes) {
                $s = [double]$n.StartSec
                $e = $s + [double]$n.DurSec
                $pitch = [int]$n.Pitch
                if ($s -lt $anchor) { $anchor = $s }
                if ($pitch -lt $minP) { $minP = $pitch }
                if ($pitch -gt $maxP) { $maxP = $pitch }

                if ($sections.Count -eq 0) {
                    $sections.Add(@{ RawSec = $s })
                    $maxEndSoFar = $e
                } else {
                    if (($s - $maxEndSoFar) -ge $gapThreshold) {
                        $sections.Add(@{ RawSec = $s })
                    }
                    if ($e -gt $maxEndSoFar) { $maxEndSoFar = $e }
                }
            }
        }
        if ([double]::IsInfinity($anchor)) { $anchor = 0.0 }
        $centerPitch = if ($maxP -ge $minP) { (($minP + $maxP) / 2.0) + 6.0 } else { 72.0 }
        return @{ Anchor = $anchor; CenterPitch = $centerPitch; Sections = $sections }
    }

    $allTrackCards = [System.Collections.Generic.List[object]]::new()

    $newFlatNumInput = {
        param([int]$X, [int]$Y, [int]$W, [int]$H)
        $th = $global:CurrentTheme
        $box = New-Object System.Windows.Forms.Panel
        $box.Bounds = New-Object System.Drawing.Rectangle($X, $Y, $W, $H)
        $box.BackColor = $th.Border

        $inner = New-Object System.Windows.Forms.Panel
        $inner.Bounds = New-Object System.Drawing.Rectangle(1, 1, ($W - 2), ($H - 2))
        $inner.BackColor = $th.Surface

        $tb = New-Object System.Windows.Forms.TextBox
        $tb.BorderStyle = "None"
        $tb.TextAlign = "Center"
        $tb.Font = New-Object System.Drawing.Font("Consolas", 8)
        $tb.BackColor = $th.Surface
        $tb.ForeColor = $th.TextPrimary
        $tb.Text = "0"
        $tb.Bounds = New-Object System.Drawing.Rectangle(1, 2, ($W - 4), ($H - 4))

        $inner.Controls.Add($tb)
        $box.Controls.Add($inner)
        return @{ Box = $box; TextBox = $tb }
    }








    $bindFaderAndInput = {
        param([string]$ParamKey, $Fader, $TextBox, [double]$MinV, [double]$MaxV, [double]$DefV, [scriptblock]$ChangedCb)
        $syncState = @{ Lock = $false }





        $detentState = @{ Snapped = ($Fader.Value -eq $DefV) }

        $commitVal = {
            param([double]$NewVal, [bool]$UpdateText = $true, [bool]$FromFader = $false)
            if ($syncState.Lock) { return }
            $syncState.Lock = $true
            $curMin = [double]$Fader.Minimum
            $curMax = [double]$Fader.Maximum
            $valToSet = if (-not $FromFader) { $Fader.ApplyStepDetent([double]$Fader.Value, $NewVal) } else { $NewVal }
            $digits = if ($ParamKey -eq "Shift") { 3 } else { 2 }
            $clamped = [Math]::Max($curMin, [Math]::Min($curMax, [Math]::Round($valToSet, $digits)))



            
            
            $Fader.Value = $clamped
            $Fader.Invalidate()
            if ($UpdateText) {
                $fmt = if ($ParamKey -eq "Shift") { "0.###" } else { "0.##" }
                $TextBox.Text = $clamped.ToString($fmt, [System.Globalization.CultureInfo]::InvariantCulture)
                $TextBox.SelectionStart = $TextBox.Text.Length
            }
            [WinMidiSequencer]::SetTrackParam([WinMidiSequencer]::ActiveTrackIndex, $ParamKey, $clamped)
            $p4Ref = if ($global:StudioP4) { $global:StudioP4 } else { $script:P4 }; if ($p4Ref -and ($ParamKey -eq "Shift" -or $ParamKey -eq "Speed")) { $p4Ref.HideGhostOrig = $false }; if ($ParamKey -eq "Shift" -and [WinMidiSequencer]::ActiveTrackIndex -lt 0) { [WinMidiSequencer]::SyncOffsetSec = $clamped; if ($p4Ref) { $p4Ref.SyncOffsetSec = $clamped } }; if ($false) {
                $script:P4.SyncOffsetSec = $clamped
            }
            if ($p4Ref -and $p4Ref.RedrawCanvas) {
                & $p4Ref.RedrawCanvas
            } elseif ($null -ne $ChangedCb) {
                & $ChangedCb
            }
            $syncState.Lock = $false
        }.GetNewClosure()



        $Fader.Add_ValueChanged({
            if (-not $syncState.Lock) { & $commitVal $Fader.Value $true $true }
        }.GetNewClosure())











        $TextBox.Add_TextChanged({
            if ($syncState.Lock) { return }
            $raw = $TextBox.Text.Trim().Replace(',', '.')
            if ($raw -eq "" -or $raw -eq "-" -or $raw -eq "." -or $raw -eq "-.") { return }
            $parsed = 0.0
            if ([double]::TryParse($raw, [System.Globalization.NumberStyles]::Float, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$parsed)) {
                & $commitVal $parsed $false
            }
        }.GetNewClosure())

        $parseAndFormatOnFinish = {
            $raw = $TextBox.Text.Trim().Replace(',', '.')
            $parsed = 0.0
            $fmt = if ($ParamKey -eq "Shift") { "0.###" } else { "0.##" }
            if ([double]::TryParse($raw, [System.Globalization.NumberStyles]::Float, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$parsed)) {
                & $commitVal $parsed $true
            } else {
                $TextBox.Text = $Fader.Value.ToString($fmt, [System.Globalization.CultureInfo]::InvariantCulture)
            }
        }.GetNewClosure()

        $TextBox.Add_PreviewKeyDown({
            param($s, $e)
            if ($e.KeyCode -eq "Up" -or $e.KeyCode -eq "Down") {
                $e.IsInputKey = $true
            }
        }.GetNewClosure())

        $TextBox.Add_KeyDown({
            param($s, $e)
            $step = if ($ParamKey -eq "Shift") {
                if ($e.Control) { 0.001 } elseif ($e.Shift) { 0.25 } else { 0.01 }
            } else {
                if ($e.Control) { 0.01 } elseif ($e.Shift) { 5.0 } elseif ($ParamKey -eq "Speed") { 0.1 } else { 0.5 }
            }
            if ($e.KeyCode -eq "Enter") {
                $e.SuppressKeyPress = $true
                & $parseAndFormatOnFinish
            } elseif ($e.KeyCode -eq "Up") {
                $e.SuppressKeyPress = $true
                & $commitVal ($Fader.Value + $step) $true
            } elseif ($e.KeyCode -eq "Down") {
                $e.SuppressKeyPress = $true
                & $commitVal ($Fader.Value - $step) $true
            }
        }.GetNewClosure())

        $TextBox.Add_Leave($parseAndFormatOnFinish)
        $TextBox.Add_MouseWheel({
            param($s, $e)
            $step = if ($ParamKey -eq "Shift") {
                if (([System.Windows.Forms.Control]::ModifierKeys -band [System.Windows.Forms.Keys]::Shift) -eq [System.Windows.Forms.Keys]::Shift) { 0.25 } else { 0.01 }
            } else {
                if (([System.Windows.Forms.Control]::ModifierKeys -band [System.Windows.Forms.Keys]::Shift) -eq [System.Windows.Forms.Keys]::Shift) { 5.0 } else { 0.5 }
            }
            & $commitVal ($Fader.Value + $(if ($e.Delta -gt 0) { $step } else { -$step })) $true
        }.GetNewClosure())

        $fxControls[$ParamKey] = @{ Fader = $Fader; TextBox = $TextBox; Default = $DefV }
    }


 
 
        



 
 
 
   







    # --- Верхний ряд: укороченный Volume слева и точный Speed % справа ---
    # --- Строка 1: укороченный Volume слева и точный Speed % справа ---
    $halfW = 122

    $lblVol = New-Object System.Windows.Forms.Label
    $lblVol.Text = "Volume"
    $lblVol.Font = New-Object System.Drawing.Font("Segoe UI", 8, [System.Drawing.FontStyle]::Bold)
    $lblVol.ForeColor = $t.TextMuted
    $lblVol.Bounds = New-Object System.Drawing.Rectangle(10, 32, 66, 16)

    $volInp = & $newFlatNumInput 88 30 44 18

    $fdrVol = New-Object StudioTriangleFader
    $fdrVol.IsVertical = $false
    $fdrVol.Minimum = -50.0; $fdrVol.Maximum = 50.0; $fdrVol.DefaultValue = 0.0; $fdrVol.Value = 0.0
    $fdrVol.TrackColor = $t.Border; $fdrVol.FillColor = $t.TextMuted; $fdrVol.FlagColor = $t.TextMuted; $fdrVol.BorderColor = $t.TextMuted
    $fdrVol.Bounds = New-Object System.Drawing.Rectangle(10, 50, $halfW, 20)

    $lblSpd = New-Object System.Windows.Forms.Label
    $lblSpd.Text = "Speed %"
    $lblSpd.Font = New-Object System.Drawing.Font("Segoe UI", 8, [System.Drawing.FontStyle]::Bold)
    $lblSpd.ForeColor = $t.TextMuted
    $lblSpd.Bounds = New-Object System.Drawing.Rectangle(144, 32, 66, 16)

    $spdInp = & $newFlatNumInput 216 30 50 18
    $spdInp.TextBox.Text = "100"

    $fdrSpd = New-Object StudioTriangleFader
    $fdrSpd.IsVertical = $false
    $fdrSpd.Minimum = 25.0; $fdrSpd.Maximum = 200.0; $fdrSpd.DefaultValue = 100.0; $fdrSpd.Value = 100.0
    $fdrSpd.TrackColor = $t.Border; $fdrSpd.FillColor = $t.TextMuted; $fdrSpd.FlagColor = $t.TextMuted; $fdrSpd.BorderColor = $t.TextMuted
    $fdrSpd.Bounds = New-Object System.Drawing.Rectangle(144, 50, $halfW, 20)

    $fxPanel.Controls.AddRange(@($lblVol, $volInp.Box, $fdrVol, $lblSpd, $spdInp.Box, $fdrSpd))
    & $bindFaderAndInput "Vol"   $fdrVol $volInp.TextBox -50.0 50.0   0.0 $OnChanged
    & $bindFaderAndInput "Speed" $fdrSpd $spdInp.TextBox  25.0 200.0 100.0 $OnChanged

    # --- Строка 2: широкий горизонтальный бегунок Shift (s) на всю ширину ---
    $lblShift = New-Object System.Windows.Forms.Label
    $lblShift.Text = "Shift (s)"
    $lblShift.Font = New-Object System.Drawing.Font("Segoe UI", 8, [System.Drawing.FontStyle]::Bold)
    $lblShift.ForeColor = $t.TextMuted
    $lblShift.Bounds = New-Object System.Drawing.Rectangle(10, 72, 90, 16)

    $shiftInp = & $newFlatNumInput ($expandedW - 60) 70 50 18

    $fdrShift = New-Object StudioTriangleFader
    $fdrShift.IsVertical = $false
    $fdrShift.Minimum = -15.0; $fdrShift.Maximum = 15.0; $fdrShift.DefaultValue = 0.0; $fdrShift.Value = 0.0
    $fdrShift.TrackColor = $t.Border; $fdrShift.FillColor = $t.TextMuted; $fdrShift.FlagColor = $t.TextMuted; $fdrShift.BorderColor = $t.TextMuted
    $fdrShift.Bounds = New-Object System.Drawing.Rectangle(10, 89, ($expandedW - 20), 20)

    $fxPanel.Controls.AddRange(@($lblShift, $shiftInp.Box, $fdrShift))
    & $bindFaderAndInput "Shift" $fdrShift $shiftInp.TextBox -15.0 15.0 0.0 $OnChanged









    # --- Строка 3: 6 вертикальных фейдеров (укороченных до 74 px, чтобы высота карточки не росла) ---
    $vertSpecs = @(
        @{ Key = "Pan";        Title = "Pan";     Min = -50.0; Max = 50.0;  Def = 0.0 },
        @{ Key = "Sustain";    Title = "Sustain"; Min = -50.0; Max = 50.0;  Def = 0.0 },
        @{ Key = "Brightness"; Title = "Cutoff";  Min = -50.0; Max = 50.0;  Def = 0.0 },
        @{ Key = "Attack";     Title = "Attack";  Min = -50.0; Max = 50.0;  Def = 0.0 },
        @{ Key = "Chorus";     Title = "Chorus";  Min = 0.0;   Max = 100.0; Def = 0.0 },
        @{ Key = "Vibrato";    Title = "Vibrato"; Min = 0.0;   Max = 100.0; Def = 0.0 }
    )

    $colW = 42
    $startX = 11
    for ($i = 0; $i -lt $vertSpecs.Count; $i++) {
        $sp = $vertSpecs[$i]
        $cx = $startX + ($i * $colW)

        $inp = & $newFlatNumInput ($cx + 2) 114 ($colW - 4) 18

        $fdr = New-Object StudioTriangleFader
        $fdr.IsVertical = $true
        $fdr.Minimum = $sp.Min; $fdr.Maximum = $sp.Max; $fdr.DefaultValue = $sp.Def; $fdr.Value = $sp.Def
        $fdr.TrackColor = $t.Border; $fdr.FillColor = $t.TextMuted; $fdr.FlagColor = $t.TextMuted; $fdr.BorderColor = $t.TextMuted
        $fdr.Bounds = New-Object System.Drawing.Rectangle($cx, 135, $colW, 74)

        $lbl = New-Object System.Windows.Forms.Label
        $lbl.Text = $sp.Title
        $lbl.TextAlign = "MiddleCenter"
        $lbl.Font = New-Object System.Drawing.Font("Segoe UI", 7.3, [System.Drawing.FontStyle]::Bold)
        $lbl.ForeColor = $t.TextMuted
        $lbl.Bounds = New-Object System.Drawing.Rectangle($cx, 213, $colW, 16)

        $fxPanel.Controls.AddRange(@($inp.Box, $fdr, $lbl))
        & $bindFaderAndInput $sp.Key $fdr $inp.TextBox $sp.Min $sp.Max $sp.Def $OnChanged
    }


    
    
    
    
    
    
    
    
    
    
    

    $applySelectedTrack = {
        param($tr)
        if ($null -eq $tr) { return }
        $trIdx = [int]$tr.Index
        $trCol = $tr.Color

        [WinMidiSequencer]::ActiveTrackIndex = $trIdx; $global:StudioActiveTrackIndex = $trIdx
        $fxStripe.BackColor   = $trCol
        $lblFxTrack.Text      = $tr.Name
        $lblFxTrack.ForeColor = if ($trIdx -lt 0) { $global:CurrentTheme.TextPrimary } else { $trCol }

        foreach ($k in @($fxControls.Keys)) {
            $ctrl = $fxControls[$k]
            $v = [WinMidiSequencer]::GetTrackParam($trIdx, $k)
            $ctrl.Fader.FillColor = $trCol
            $ctrl.Fader.FlagColor = $trCol
            $ctrl.Fader.Value     = $v
            $ctrl.Fader.Invalidate()
            $ctrl.TextBox.Text    = $v.ToString("0.##", [System.Globalization.CultureInfo]::InvariantCulture)
        }

        foreach ($cObj in $allTrackCards) {
            $isCur = ($cObj.Track.Index -eq $trIdx)
            $cObj.Card.BackColor = if ($isCur) { $global:CurrentTheme.SurfaceAlt } else { $global:CurrentTheme.BgMain }
            $cObj.Card.Tag.IsSelected = $isCur
            $cObj.Card.Invalidate()
        }
        
        
        
        
            if ($fxControls.ContainsKey("Shift")) {
            $shFdr = $fxControls["Shift"].Fader
            $songDur = 15.0
            foreach ($cObj in $allTrackCards) {
                foreach ($nItem in $cObj.Track.Notes) {
                    $eSec = [double]$nItem.StartSec + [double]$nItem.DurSec
                    if ($eSec -gt $songDur) { $songDur = $eSec }
                }
            }
            $trMinS = [double]::PositiveInfinity; $trMaxE = 0.0
            if ($trIdx -lt 0) {
                foreach ($cObj in $allTrackCards) {
                    if ($cObj.Track.Index -lt 0) { continue }
                    foreach ($nItem in $cObj.Track.Notes) {
                        if ($nItem.StartSec -lt $trMinS) { $trMinS = [double]$nItem.StartSec }
                        $eSec = [double]$nItem.StartSec + [double]$nItem.DurSec
                        if ($eSec -gt $trMaxE) { $trMaxE = $eSec }
                    }
                }
            } else {
                foreach ($nItem in $tr.Notes) {
                    if ($nItem.StartSec -lt $trMinS) { $trMinS = [double]$nItem.StartSec }
                    $eSec = [double]$nItem.StartSec + [double]$nItem.DurSec
                    if ($eSec -gt $trMaxE) { $trMaxE = $eSec }
                }
            }
            if ([double]::IsInfinity($trMinS)) { $trMinS = 0.0 }
            if ($trMaxE -le 0.0) { $trMaxE = $songDur }

            $minSideFloor = [Math]::Max(2.0, [Math]::Round(($songDur * 0.15), 2)); $shFdr.Minimum = -[Math]::Max($minSideFloor, [Math]::Round($trMaxE, 2))
            $shFdr.Maximum = [Math]::Max($minSideFloor, [Math]::Round(($songDur - $trMinS), 2))
            $shFdr.DefaultValue = 0.0
        }


    }.GetNewClosure()






    # Простой LIFO-стек вступлений инструментов без сортировки (последний зашёл - первый вышел, лимит 6)
    $sectionStack = @{
        Items   = [System.Collections.Generic.List[object]]::new()
        MaxSize = 6
        MidiRef = $null
    }
    $focusTrackStart = {
        param([int]$TargetTrIdx)
        $p4 = $global:StudioP4
        if ($null -eq $p4 -or $p4.Tracks.Count -eq 0) { return }
        $curMidi = if ($p4.SessionRef) { $p4.SessionRef.MidiPath } else { $null }
        if ($sectionStack.MidiRef -ne $curMidi) {
            $sectionStack.Items.Clear()
            $sectionStack.MidiRef = $curMidi
        }
        $cacheKey = "tr_$TargetTrIdx"
        $found = $null
        for ($idx = $sectionStack.Items.Count - 1; $idx -ge 0; $idx--) {
            if ($sectionStack.Items[$idx].Key -eq $cacheKey) {
                $found = $sectionStack.Items[$idx]
                break
            }
        }
        if ($null -eq $found) {
            $bpmVal = if ($p4.Bpm -gt 0) { [double]$p4.Bpm } else { 120.0 }
            $gapThreshold = [Math]::Max(1.25, (120.0 / $bpmVal))
            $sections = [System.Collections.Generic.List[object]]::new()
            $anchor = [double]::PositiveInfinity
            $maxEndSoFar = -1.0
            foreach ($tr in $p4.Tracks) {
                if ($TargetTrIdx -ge 0 -and [int]$tr.Index -ne $TargetTrIdx) { continue }
                foreach ($n in $tr.Notes) {
                    $s = [double]$n.StartSec
                    $e = $s + [double]$n.DurSec
                    $pitch = [int]$n.Pitch
                    if ($s -lt $anchor) { $anchor = $s }
                    if ($sections.Count -eq 0) {
                        $sections.Add(@{ RawSec = $s; TopPitch = $pitch })
                        $maxEndSoFar = $e
                    } else {
                        if (($s - $maxEndSoFar) -ge $gapThreshold) {
                            $sections.Add(@{ RawSec = $s; TopPitch = $pitch })
                        } else {
                            $lastSec = $sections[$sections.Count - 1]
                            if (($s - $lastSec.RawSec) -le 4.0 -and $pitch -gt $lastSec.TopPitch) {
                                $lastSec.TopPitch = $pitch
                            }
                        }
                        if ($e -gt $maxEndSoFar) { $maxEndSoFar = $e }
                    }
                }
            }
            if ($sections.Count -eq 0) { return }
            if ([double]::IsInfinity($anchor)) { $anchor = 0.0 }
            # LIFO: если стек заполнен, выталкиваем последний вошедший элемент с вершины
            if ($sectionStack.Items.Count -ge $sectionStack.MaxSize) {
                $sectionStack.Items.RemoveAt($sectionStack.Items.Count - 1)
            }
            $found = @{ Key = $cacheKey; Anchor = $anchor; Sections = $sections }
            $sectionStack.Items.Add($found)
        }
        $sectionsList = $found.Sections
        $masterSpd = [WinMidiSequencer]::GetTrackParam(-1, "Speed")
        if ($masterSpd -le 0) { $masterSpd = 100.0 }
        $masterShift = [double]$p4.SyncOffsetSec
        $trSpd = if ($TargetTrIdx -ge 0) { [WinMidiSequencer]::GetTrackParam($TargetTrIdx, "Speed") } else { 100.0 }
        if ($trSpd -le 0) { $trSpd = 100.0 }
        $rate = ($trSpd / 100.0) * ($masterSpd / 100.0)
        $trShift = if ($TargetTrIdx -ge 0) { [WinMidiSequencer]::GetTrackParam($TargetTrIdx, "Shift") } else { 0.0 }
        $curSec = [double]$p4.CurrentSec
        $chosenEntry = $null
        $firstEntry  = $null
        $totalSecs   = $sectionsList.Count
        for ($sIdx = 0; $sIdx -lt $totalSecs; $sIdx++) {
            $secItem = $sectionsList[$sIdx]
            $effSec = $found.Anchor + (($secItem.RawSec - $found.Anchor) / $rate) + $trShift + $masterShift
            $usePitch = if ($null -ne $found.CenterPitch) { $found.CenterPitch } else { $secItem.TopPitch }
            $entryObj = @{ Sec = $effSec; Pitch = $usePitch; Num = ($sIdx + 1) }
            if ($null -eq $firstEntry) { $firstEntry = $entryObj }
            if ($null -eq $chosenEntry -and $effSec -gt ($curSec + 0.15)) {
                $chosenEntry = $entryObj
            }
        }
        if ($null -eq $chosenEntry) { $chosenEntry = $firstEntry }
        if ($null -eq $chosenEntry) { return }
        $targetSec = [Math]::Max(0.0, $chosenEntry.Sec)
        $p4.ScrollSec = [Math]::Max(0.0, ($targetSec - 0.5))
        if ($chosenEntry.Pitch -ge 0) {
            $p4.ScrollPitch = [Math]::Min(108.0, ($chosenEntry.Pitch + 3.0))
        }
        if ($p4.SeekCallback) {
            & $p4.SeekCallback $targetSec
        } else {
            $p4.CurrentSec = $targetSec
            $p4.PlayOffset = $targetSec
        }
        if ($p4.UpdateTransportUi) {
            $m  = [int][Math]::Floor($targetSec / 60); $sec = [int]($targetSec % 60)
            $tm = [int][Math]::Floor($p4.DurationSec / 60); $ts = [int]($p4.DurationSec % 60)
            & $p4.UpdateTransportUi $p4.IsPlaying ("{0}:{1:D2} / {2}:{3:D2}" -f $m, $sec, $tm, $ts)
        }
        foreach ($cObj in $allTrackCards) {
            if ([int]$cObj.Track.Index -eq $TargetTrIdx -and $null -ne $cObj.InfoLabel) {
                if ($null -ne $cObj.CueLabel) { $cObj.CueLabel.Text = "[$($chosenEntry.Num)/$totalSecs CUES]" }
                break
            }
        }
        if ($p4.RedrawCanvas) { & $p4.RedrawCanvas }
    }.GetNewClosure()
    $global:StudioFocusTrackStart = $focusTrackStart








        $btnResetFx.Add_Click({
        $curIdx = [WinMidiSequencer]::ActiveTrackIndex
        [WinMidiSequencer]::ResetTrackParams($curIdx)
        $p4Ref = if ($global:StudioP4) { $global:StudioP4 } else { $script:P4 }
        $baseCurtain = if ($p4Ref -and $p4Ref.ContainsKey("CurtainSyncOffset")) { [double]$p4Ref.CurtainSyncOffset } else { 0.0 }

        if ($curIdx -lt 0) {
            [WinMidiSequencer]::SetTrackParam(-1, "Shift", $baseCurtain)
            [WinMidiSequencer]::SyncOffsetSec = $baseCurtain
            if ($p4Ref) { $p4Ref.SyncOffsetSec = $baseCurtain; $p4Ref.HideGhostOrig = $true }
        }

        foreach ($k in @($fxControls.Keys)) {
            $ctrl = $fxControls[$k]
            $defVal = if ($curIdx -lt 0 -and $k -eq "Shift") { $baseCurtain } else { [double]$ctrl.Default }
            $ctrl.Fader.Value  = $defVal
            $ctrl.Fader.Invalidate()
            $fmt = if ($k -eq "Shift") { "0.###" } else { "0.##" }
            $ctrl.TextBox.Text = $defVal.ToString($fmt, [System.Globalization.CultureInfo]::InvariantCulture)
        }
        if ($p4Ref -and $p4Ref.RedrawCanvas) { & $p4Ref.RedrawCanvas }
        if ($OnChanged) { & $OnChanged }
    }.GetNewClosure())








# 3. Список стеблей
    # 3. Список стеблей с тематическим скроллбаром
    $scrollHost = New-Object System.Windows.Forms.Panel
    $scrollHost.Dock = "Fill"
    $scrollHost.BackColor = $t.Surface
    $scrollHost.Visible = $false

    $scroll = New-Object DoubleBufferedPanel
    $scroll.Dock = "Fill"
    $scroll.BackColor = $t.Surface

    $trSbObj = New-StudioScrollBar -Orientation "Vertical" -Thickness 10
    $trScrollBar = $trSbObj.Control
    $trScrollBar.Dock = "Right"
    $trScrollBar.Visible = $false

    $trackScrollMeta = @{ TotalH = 0; OffsetY = 0 }

    $applyTrackScrollOffset = {
        $maxOff = [Math]::Max(0, ($trackScrollMeta.TotalH - $scroll.ClientSize.Height))
        $trackScrollMeta.OffsetY = [Math]::Max(0, [Math]::Min($maxOff, $trackScrollMeta.OffsetY))
        $yPos = 8 - $trackScrollMeta.OffsetY
        foreach ($cObj in $allTrackCards) {
            $cObj.Card.Top = $yPos
            $yPos += 50
        }
    }.GetNewClosure()

    $syncTrackScrollBar = {
        $visH = [Math]::Max(10, $scroll.ClientSize.Height)
        $maxOff = [Math]::Max(0, ($trackScrollMeta.TotalH - $visH))
        $trScrollBar.Visible = ($maxOff -gt 0)
        if ($maxOff -gt 0) {
            $trSbObj.State.LargeChange = $visH
            & $trSbObj.SetRange $maxOff $trackScrollMeta.OffsetY
        } else {
            $trackScrollMeta.OffsetY = if ($null -ne $global:StudioTrackScrollY) { [int]$global:StudioTrackScrollY } else { 0 }
        }
        & $applyTrackScrollOffset
    }.GetNewClosure()

    $trSbObj.State.OnScroll = {
        param($s, $e)
        $trackScrollMeta.OffsetY = $e.NewValue; $global:StudioTrackScrollY = $e.NewValue
        & $applyTrackScrollOffset
    }.GetNewClosure()

    $scroll.Add_Resize($syncTrackScrollBar)
    $scroll.Add_MouseWheel({
        param($s, $e)
        $maxOff = [Math]::Max(0, ($trackScrollMeta.TotalH - $scroll.ClientSize.Height))
        if ($maxOff -le 0) { return }
        $step = if ($e.Delta -gt 0) { -36 } else { 36 }
        $trackScrollMeta.OffsetY = [Math]::Max(0, [Math]::Min($maxOff, ($trackScrollMeta.OffsetY + $step))); $global:StudioTrackScrollY = $trackScrollMeta.OffsetY
        & $trSbObj.SetRange $maxOff $trackScrollMeta.OffsetY
        & $applyTrackScrollOffset
    }.GetNewClosure())

    $scrollHost.Controls.Add($scroll)
    $scrollHost.Controls.Add($trScrollBar)




# 4. Корешок в свёрнутом виде
$btnExpand = New-Object DoubleBufferedPanel
$btnExpand.Dock = "Fill"
$btnExpand.Cursor = [System.Windows.Forms.Cursors]::Hand
$btnExpand.Visible = $true
$btnExpand.Tag = $false
$btnExpand.Add_MouseEnter({ $btnExpand.Tag = $true;  $btnExpand.Invalidate() }.GetNewClosure())
$btnExpand.Add_MouseLeave({ $btnExpand.Tag = $false; $btnExpand.Invalidate() }.GetNewClosure())
$btnExpand.Add_Paint({
param($s, $e)
$th = $global:CurrentTheme
$g  = $e.Graphics
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit
$hover = [bool]$s.Tag
$bgCol = if ($hover) { $th.Surface } else { $th.SurfaceAlt }
$fgCol = if ($hover) { $th.AccentRed } else { $th.TextPrimary }
$brBg = New-Object System.Drawing.SolidBrush($bgCol)
$g.FillRectangle($brBg, 0, 0, $s.Width, $s.Height)
$brBg.Dispose()
$penB = New-Object System.Drawing.Pen($th.Border, 1)
$g.DrawLine($penB, ($s.Width - 1), 0, ($s.Width - 1), $s.Height)
$penB.Dispose()
$fIcon = New-Object System.Drawing.Font("Segoe UI", 9.5, [System.Drawing.FontStyle]::Bold)
$fVert = New-Object System.Drawing.Font("Segoe UI", 8.5, [System.Drawing.FontStyle]::Bold)
$brFg  = New-Object System.Drawing.SolidBrush($fgCol)
$sfC   = New-Object System.Drawing.StringFormat
$sfC.Alignment = "Center"; $sfC.LineAlignment = "Center"
$g.DrawString("▶", $fIcon, $brFg, [System.Drawing.RectangleF]::new(0, 6, $s.Width, 24), $sfC)
$titleTxt = (T "TracksTitle")
if ([string]::IsNullOrWhiteSpace($titleTxt) -or $titleTxt -eq "TracksTitle") { $titleTxt = "ИНСТРУМЕНТЫ" }
$state = $g.Save()
$g.TranslateTransform([float]($s.Width / 2.0), [float]($s.Height / 2.0 + 10))
$g.RotateTransform(-90)
$g.DrawString($titleTxt, $fVert, $brFg, 0, 0, $sfC)
$g.Restore($state)
$fIcon.Dispose(); $fVert.Dispose(); $brFg.Dispose()
}.GetNewClosure())










    $btnCollapse.Add_Click({
        $headerPanel.Visible = $false
        $fxPanel.Visible     = $false
        $scrollHost.Visible  = $false
        $btnExpand.Visible   = $true
        $btnExpand.BringToFront()
        $side.Width          = $collapsedW; $global:StudioTrackListExpanded = $false
        if ($OnChanged) { & $OnChanged }
    }.GetNewClosure())

    $btnExpand.Add_Click({
        $btnExpand.Visible   = $false
        $headerPanel.Visible = $true
        $fxPanel.Visible     = $true
        $scrollHost.Visible  = $true
        $scrollHost.BringToFront()
        $side.Width          = $expandedW; $global:StudioTrackListExpanded = $true
        if ($OnChanged) { & $OnChanged }
    }.GetNewClosure())

    $side.Controls.Add($scrollHost)
    $side.Controls.Add($fxPanel)
    $side.Controls.Add($headerPanel)
    $side.Controls.Add($btnExpand)
    $scrollHost.BringToFront()
    $btnExpand.BringToFront(); if ($global:StudioTrackListExpanded) { $btnExpand.Visible = $false; $headerPanel.Visible = $true; $fxPanel.Visible = $true; $scrollHost.Visible = $true; $scrollHost.BringToFront(); $side.Width = $expandedW }


$refreshFn = {
param($Tracks, [ref]$SheetTrackRef)
$th = $global:CurrentTheme
$scroll.Controls.Clear()
$allTrackCards.Clear()
$y = 8

$cardW = $expandedW - 30
# Виртуальный верхний стебель «All Tracks» (Index = -1)
$totalNotes = 0
foreach ($tItem in $Tracks) { $totalNotes += $tItem.Notes.Count }
$masterObj = [PSCustomObject]@{
Index   = -1
Name    = "All Tracks"
Color   = $th.TextMuted
Enabled = $true
Notes   = New-Object object[] $totalNotes
}
$displayItems = @($masterObj) + @($Tracks)
$allToggles = [System.Collections.Generic.List[object]]::new()
foreach ($tr in $displayItems) {
            $isMaster = ($tr.Index -eq -1)
            $tileW = $cardW - 10
            $tileX = 13
            $card = New-Object DoubleBufferedPanel
            $card.Bounds = New-Object System.Drawing.Rectangle($tileX, $y, $tileW, 46)
            $card.BackColor = $th.Surface
            $card.Cursor = [System.Windows.Forms.Cursors]::Hand
            $tagInfo = @{
                Track      = $tr
                IsSelected = $false
                ApplyFn    = $applySelectedTrack
                JumpFn     = $focusTrackStart
                SheetRef   = $SheetTrackRef
                ChangedCb  = $OnChanged
            }
            $card.Tag = $tagInfo
            $card.Add_Paint({
                param($s, $e)
                $g = $e.Graphics
                $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
                $cTh = $global:CurrentTheme
                $trObj = $s.Tag.Track
                $isSel = [bool]$s.Tag.IsSelected
                $isMst = ([int]$trObj.Index -eq -1)
                $pillH = $s.Height - 4
                $pillW = $s.Width - 2
                $diam  = $pillH
                if ($diam -gt $pillW) { $diam = $pillW }
                $makeCapsule = {
                    param([float]$ox, [float]$oy, [float]$ow, [float]$oh, [float]$d)
                    $gp = New-Object System.Drawing.Drawing2D.GraphicsPath
                    $gp.AddArc($ox, $oy, $d, $d, 90, 180)
                    $gp.AddArc(($ox + $ow - $d), $oy, $d, $d, 270, 180)
                    $gp.CloseFigure()
                    return $gp
                }
                # Плоская современная капсула без теней
                $pillPath = & $makeCapsule 1 2 $pillW $pillH $diam
                $baseBg = $cTh.BgMain
                $brBase = New-Object System.Drawing.SolidBrush($baseBg)
                $g.FillPath($brBase, $pillPath)
                $brBase.Dispose()
                $tintAlpha = if ($isMst) { if ($isSel) { 28 } else { 14 } } else { if ($isSel) { 58 } else { 34 } }
                $tintCol   = if ($isMst) { $cTh.TextPrimary } else { $trObj.Color }
                $brTint    = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb($tintAlpha, $tintCol))
                $g.FillPath($brTint, $pillPath)
                $brTint.Dispose()
                # 3. Аккуратный контур капсулы
                if ($isSel) {
                    $bCol = if ($isMst) { $cTh.TextPrimary } else { $trObj.Color }
                    $penSel = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(220, $bCol), 1.6)
                    $g.DrawPath($penSel, $pillPath)
                    $penSel.Dispose()
                } else {
                    $bCol = if ($isMst) { $cTh.Border } else { $trObj.Color }
                    $bAlpha = if ($isMst) { 120 } else { 85 }
                    $penNorm = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb($bAlpha, $bCol), 1.0)
                    $g.DrawPath($penNorm, $pillPath)
                    $penNorm.Dispose()
                }
                # Светодиодный индикатор слева внутри полукруга (горит при кл, гаснет при ыкл)
                if (-not $isMst) {
                    $dotCol = if ([bool]$trObj.Enabled) { $trObj.Color } else { [System.Drawing.Color]::FromArgb(115, $cTh.TextMuted) }
                    $brDot = New-Object System.Drawing.SolidBrush($dotCol)
                    $g.FillEllipse($brDot, 10, (2 + (($pillH - 10) / 2)), 10, 10)
                    $brDot.Dispose()
                }
                $pillPath.Dispose()
            })
            $curBpmVal = if ($global:StudioP4 -and $global:StudioP4.Bpm -gt 0) { [double]$global:StudioP4.Bpm } else { 120.0 }
            $initScan  = Get-StudioTrackSections ([int]$tr.Index) $Tracks $curBpmVal
            $cueTotal  = $initScan.Sections.Count

            $lblTag = New-Object System.Windows.Forms.Label
            $lblTag.Text = if ($isMaster) { "[ALL]" } else { ("[{0:D2}]" -f ([int]$tr.Index + 1)) }
            $lblTag.BackColor = [System.Drawing.Color]::Transparent
            $lblTag.Font = New-Object System.Drawing.Font("Consolas", 8.0, [System.Drawing.FontStyle]::Bold)
            $lblTag.ForeColor = if ($isMaster) { $th.TextPrimary } else { $tr.Color }
            $lblTag.Bounds = New-Object System.Drawing.Rectangle($(if ($isMaster) { 14 } else { 22 }), 5, 36, 16)
            $lblTag.Tag = $tagInfo

            $lblName = New-Object System.Windows.Forms.Label
            $lblName.Text = $tr.Name
            $lblName.BackColor = [System.Drawing.Color]::Transparent
            $lblName.Font = New-Object System.Drawing.Font("Segoe UI", 8.5, [System.Drawing.FontStyle]::Bold)
            $lblName.ForeColor = $th.TextPrimary
            $lblName.Bounds = New-Object System.Drawing.Rectangle($(if ($isMaster) { 50 } else { 56 }), 4, ($tileW - 108), 17)
            $lblName.Tag = $tagInfo

            $baseNotesTxt = if ($isMaster) { "Master • $totalNotes n •" } else { "$($tr.Notes.Count) notes •" }
            $lblInfo = New-Object System.Windows.Forms.Label
            $lblInfo.Text = $baseNotesTxt
            $lblInfo.BackColor = [System.Drawing.Color]::Transparent
            $lblInfo.Font = New-Object System.Drawing.Font("Consolas", 7.4)
            $lblInfo.ForeColor = $th.TextMuted
            $lblInfo.AutoSize = $true
            $lblInfo.Location = New-Object System.Drawing.Point($(if ($isMaster) { 15 } else { 23 }), 23)
            $lblInfo.Tag = $tagInfo

            $lblCueBadge = New-Object System.Windows.Forms.Label
            $lblCueBadge.Text = "[$cueTotal CUES]"
            $lblCueBadge.BackColor = [System.Drawing.Color]::Transparent
            $lblCueBadge.Font = New-Object System.Drawing.Font("Consolas", 7.4, [System.Drawing.FontStyle]::Bold)
            $lblCueBadge.ForeColor = if ($isMaster) { $th.TextPrimary } else { $tr.Color }
            $lblCueBadge.AutoSize = $true
            $lblCueBadge.Location = New-Object System.Drawing.Point($(if ($isMaster) { 112 } else { 96 }), 23)
            $lblCueBadge.Tag = $tagInfo
            # Строгий угловатый тумблер чистого цвета инструмента
            $chk = New-Object DoubleBufferedPanel
            $chk.Size = New-Object System.Drawing.Size(36, 20)
            $chk.Location = New-Object System.Drawing.Point(($tileW - 50), 13)
            $chk.BackColor = [System.Drawing.Color]::Transparent
            $chk.Cursor = [System.Windows.Forms.Cursors]::Hand
            $chk.Tag = @{ Track = $tr; Card = $card; AllCards = $allTrackCards; Callback = $OnChanged; AllTracks = $Tracks; AllToggles = $allToggles }
            if (-not $isMaster) { $allToggles.Add($chk) }
            $chk.Add_Paint({
                param($s, $e)
                $trObj = $s.Tag.Track
                $cTh = $global:CurrentTheme
                $g = $e.Graphics
                $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::None
                $isOn = [bool]$trObj.Enabled
                $isDark = ($cTh.BgMain.GetBrightness() -lt 0.5)
                if ($isOn) {
                    $bg = $trObj.Color
                    $kn = [System.Drawing.Color]::White
                } else {
                    $bg = if ($isDark) { [System.Drawing.Color]::FromArgb(34, 38, 46) } else { [System.Drawing.Color]::FromArgb(186, 192, 204) }
                    $kn = if ($isDark) { [System.Drawing.Color]::FromArgb(112, 120, 134) } else { [System.Drawing.Color]::FromArgb(240, 242, 246) }
                }
                $brBg = New-Object System.Drawing.SolidBrush($bg)
                $brKnob = New-Object System.Drawing.SolidBrush($kn)
                $g.FillRectangle($brBg, 0, 2, 34, 16)
                if (-not $isOn) {
                    $penB = New-Object System.Drawing.Pen($cTh.Border, 1)
                    $g.DrawRectangle($penB, 0, 2, 33, 15)
                    $penB.Dispose()
                }
                $kx = if ($isOn) { 18 } else { 2 }
                $g.FillRectangle($brKnob, $kx, 4, 14, 12)
                $brBg.Dispose(); $brKnob.Dispose()
            })
            $chk.Add_MouseDown({
                param($s, $e)
                if ($e.Button -ne "Left") { return }
                $trObj = $s.Tag.Track
                $newState = (-not [bool]$trObj.Enabled)
                $trObj.Enabled = $newState
                if ($trObj.Index -eq -1) {
                    foreach ($subTr in $s.Tag.AllTracks) {
                        $subTr.Enabled = $newState
                        [WinMidiSequencer]::SetTrackEnabled([int]$subTr.Index, $newState)
                    }
                    foreach ($tg in $s.Tag.AllToggles) { $tg.Refresh() }
                    foreach ($cObj in $s.Tag.AllCards) { if ($cObj.Card) { $cObj.Card.Invalidate() } }
                } else {
                    [WinMidiSequencer]::SetTrackEnabled([int]$trObj.Index, $newState)
                    if ($s.Tag.Card) { $s.Tag.Card.Invalidate() }
                }
                $s.Refresh()
                if ($null -ne $s.Tag.Callback) { & $s.Tag.Callback }
            })
            $selectTrack = {
                param($s, $e)
                $info = $s.Tag
                if ($info.Track.Index -ge 0 -and $null -ne $info.SheetRef) {
                    $info.SheetRef.Value = $info.Track.Index
                }
                & $info.ApplyFn $info.Track
                if ($null -ne $info.ChangedCb) { & $info.ChangedCb }
            }
            $lblTag.Add_Click($selectTrack)
            $lblCueBadge.Add_Click($selectTrack)
            $card.Add_Click($selectTrack)
            $lblName.Add_Click($selectTrack)
            $lblInfo.Add_Click($selectTrack)
            $jumpTrack = {
                param($s, $e)
                if ($null -ne $s.Tag.JumpFn) { & $s.Tag.JumpFn ([int]$s.Tag.Track.Index) }
            }
            $lblTag.Add_DoubleClick($jumpTrack)
            $lblCueBadge.Add_DoubleClick($jumpTrack)
            $card.Add_DoubleClick($jumpTrack)
            $lblName.Add_DoubleClick($jumpTrack)
            $lblInfo.Add_DoubleClick($jumpTrack)
            $card.Controls.AddRange(@($lblTag, $lblName, $lblInfo, $lblCueBadge, $chk))
            $scroll.Controls.Add($card)
            $allTrackCards.Add(@{ Card = $card; Track = $tr; InfoLabel = $lblInfo; CueLabel = $lblCueBadge; BaseInfo = $baseNotesTxt })
            $y += 51
        }$savedIdx = if ($null -ne $global:StudioActiveTrackIndex) { [int]$global:StudioActiveTrackIndex } else { [WinMidiSequencer]::ActiveTrackIndex }; $targetSel = $masterObj; foreach ($dItem in $displayItems) { if ([int]$dItem.Index -eq $savedIdx) { $targetSel = $dItem; break } }; if ([int]$targetSel.Index -ge 0 -and $null -ne $SheetTrackRef) { $SheetTrackRef.Value = [int]$targetSel.Index }; & $applySelectedTrack $targetSel

        $trackScrollMeta.TotalH = $y + 6
        $trackScrollMeta.OffsetY = if ($null -ne $global:StudioTrackScrollY) { [int]$global:StudioTrackScrollY } else { 0 }
        & $syncTrackScrollBar


}.GetNewClosure()



    if ($global:StudioP4) {
        $global:StudioP4.SyncShiftUiCallback = {
            param([double]$Val)
            if ([WinMidiSequencer]::ActiveTrackIndex -lt 0 -and $fxControls.ContainsKey("Shift")) {
                $ctrl = $fxControls["Shift"]
                $clamped = [Math]::Max([double]$ctrl.Fader.Minimum, [Math]::Min([double]$ctrl.Fader.Maximum, $Val))
                $ctrl.Fader.Value = $clamped
                $ctrl.Fader.Invalidate()
                $ctrl.TextBox.Text = $Val.ToString("0.###", [System.Globalization.CultureInfo]::InvariantCulture)
            }
        }.GetNewClosure()
    }





return @{
Control = $side
Refresh = $refreshFn
}
}


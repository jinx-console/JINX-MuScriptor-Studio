function global:New-StudioPianoRoll {
    param(
        [hashtable]$State,
        [scriptblock]$OnSeek
    )
    if (-not $State.ContainsKey("ZoomPxPerSec")) { $State.ZoomPxPerSec = 95.0 }
    if (-not $State.ContainsKey("ScrollSec"))    { $State.ScrollSec = 0.0 }
    if (-not $State.ContainsKey("RowHeight"))    { $State.RowHeight = 10.0 }
    if (-not $State.ContainsKey("ScrollPitch"))  { $State.ScrollPitch = 78.0 }

    $wrap = New-Object System.Windows.Forms.Panel
    $wrap.Dock = "Fill"
    $wrap.BackColor = $global:CurrentTheme.RollBg




$vSbLeftObj  = New-StudioScrollBar -Orientation "Vertical"   -Thickness 10
$vScrollLeft = $vSbLeftObj.Control
$vScrollLeft.Dock = "Left"
$vSbLeftObj.State.Maximum = 60
$vSbLeftObj.State.Value   = 18



$hSbObj  = New-StudioScrollBar -Orientation "Horizontal" -Thickness 10
$hScroll = $hSbObj.Control
$hScroll.Dock = "Bottom"
$hSbObj.State.Maximum = 1000
$hSbObj.State.Value   = 0











    $canvas = New-Object DoubleBufferedPanel
    $canvas.Dock = "Fill"
    $canvas.BackColor = $global:CurrentTheme.RollBg






    $transportBar = New-Object System.Windows.Forms.Panel
    $transportBar.Dock = "Top"
    $transportBar.Height = 38
    $transportBar.BackColor = $global:CurrentTheme.Surface

    $btnFont = New-Object System.Drawing.Font("Segoe UI", 9.5, [System.Drawing.FontStyle]::Bold)

    $btnStart = New-StudioButton -Text "⏮" -Width 28 -Height 32 -Variant "Button3D"
    $btnStart.Font = New-Object System.Drawing.Font("Segoe UI Symbol", 8.5, [System.Drawing.FontStyle]::Bold)
    $btnStart.Location = New-Object System.Drawing.Point(8, 2)

    $btnPlay = New-StudioButton -Text "▶" -Width 30 -Height 33 -Primary -Variant "Button3D"
    $btnPlay.Font = New-Object System.Drawing.Font("Segoe UI Symbol", 9.0, [System.Drawing.FontStyle]::Bold)
    $btnPlay.Location = New-Object System.Drawing.Point(42, 1)

    $btnEnd = New-StudioButton -Text "⏭" -Width 28 -Height 32 -Variant "Button3D"
    $btnEnd.Font = New-Object System.Drawing.Font("Segoe UI Symbol", 8.5, [System.Drawing.FontStyle]::Bold)
    $btnEnd.Location = New-Object System.Drawing.Point(78, 2)






    $lblTime = New-Object System.Windows.Forms.Label
    $lblTime.Text = "0:00 / 0:00"
    $lblTime.AutoSize = $true
    $lblTime.Location = New-Object System.Drawing.Point(120, 9)
    $lblTime.ForeColor = $global:CurrentTheme.TextPrimary
    $lblTime.Font = New-Object System.Drawing.Font("Segoe UI", 8.5, [System.Drawing.FontStyle]::Regular)
    $lblTime.Cursor = [System.Windows.Forms.Cursors]::Hand

    $btnFollow = New-StudioButton -Text "🎯" -Width 28 -Height 28
    $btnFollow.Location = New-Object System.Drawing.Point(190, 3)

    $updateSync = {
        param([double]$NewSec)
        $State.SyncOffsetSec = [Math]::Round($NewSec, 3)
        [WinMidiSequencer]::SyncOffsetSec = $State.SyncOffsetSec
        [WinMidiSequencer]::SetTrackParam(-1, "Shift", $State.SyncOffsetSec)
        if ($State.SyncShiftUiCallback) { $wasHide = [bool]$State.HideGhostOrig; & $State.SyncShiftUiCallback $State.SyncOffsetSec; $State.HideGhostOrig = $wasHide }
        if ($State.SyncShiftUiCallback) { $wasHide = [bool]$State.HideGhostOrig; & $State.SyncShiftUiCallback $State.SyncOffsetSec; $State.HideGhostOrig = $wasHide }
        $ms = [int][Math]::Round($State.SyncOffsetSec * 1000)
        $canvas.Invalidate()
    }.GetNewClosure()





    if (-not $State.ContainsKey("AutoSyncAudio")) { $State.AutoSyncAudio = $false }

    $btnAutoSync = New-StudioButton -Text (T "AutoSync") -Width 56 -Height 30
    $btnAutoSync.BorderSize = 1
    $btnAutoSync.Location = New-Object System.Drawing.Point(222, 4)
    $btnAutoSync.Add_Click({
        $th = $global:CurrentTheme
        if (-not $State.AutoSyncAudio) {
            $ok = $true
            if ($State.AutoAlignCallback) {
                $ok = (& $State.AutoAlignCallback)
            }
            if ($ok) {
                $State.AutoSyncAudio = $true
                $btnAutoSync.FillColor  = $th.BtnPrimaryBg
                $btnAutoSync.HoverColor = $th.BtnPrimaryHover
                $btnAutoSync.ForeColor  = $th.BtnPrimaryText
            }
        } else {
            $State.AutoSyncAudio = $false
            $btnAutoSync.FillColor  = $th.BtnBg
            $btnAutoSync.HoverColor = $th.BtnHover
            $btnAutoSync.ForeColor  = $th.BtnText
            if ($State.SetSyncCallback) { & $State.SetSyncCallback 0.0 }
        }
        $btnAutoSync.Invalidate()
    }.GetNewClosure())











    

    $btnResetView = New-StudioButton -Text (T "BtnResetView") -Width 94 -Height 30
    $btnResetView.Font = New-Object System.Drawing.Font("Segoe UI", 8.5, [System.Drawing.FontStyle]::Bold)
    $btnResetView.Location = New-Object System.Drawing.Point(284, 4)
    $btnExport = New-StudioButton -Text (T "BtnExport") -Width 102 -Height 30 -Primary -Variant "Chamfer"
    $btnExport.Font = New-Object System.Drawing.Font("Segoe UI Emoji", 8.5, [System.Drawing.FontStyle]::Bold)
    $btnExport.Anchor = "Top, Right"
    $btnExport.Location = New-Object System.Drawing.Point(($transportBar.Width - 110), 4)
    $transportBar.Add_Resize({ $btnExport.Left = [Math]::Max(402, ($transportBar.ClientSize.Width - $btnExport.Width - 8)) }.GetNewClosure())
    $btnExport.Add_Click({
        $st = if ($global:StudioP4) { $global:StudioP4 } else { $State }
        if ($null -ne $st) {
            $trSnap = @()
            foreach ($tr in $st.Tracks) {
                $idx = [int]$tr.Index
                $trSnap += @{
                    Index=$idx; Name=$tr.Name; Channel=$tr.Channel; Program=$tr.Program; Enabled=[bool]$tr.Enabled; NoteCount=$tr.Notes.Count
                    Vol=[WinMidiSequencer]::GetTrackParam($idx,"Vol"); Speed=[WinMidiSequencer]::GetTrackParam($idx,"Speed"); Shift=[WinMidiSequencer]::GetTrackParam($idx,"Shift")
                    Pan=[WinMidiSequencer]::GetTrackParam($idx,"Pan"); Sustain=[WinMidiSequencer]::GetTrackParam($idx,"Sustain"); Brightness=[WinMidiSequencer]::GetTrackParam($idx,"Brightness")
                    Attack=[WinMidiSequencer]::GetTrackParam($idx,"Attack"); Chorus=[WinMidiSequencer]::GetTrackParam($idx,"Chorus"); Vibrato=[WinMidiSequencer]::GetTrackParam($idx,"Vibrato")
                }
            }
            $snapObj = @{
                MidiPath=$(if ($st.SessionRef) { $st.SessionRef.MidiPath } else { "" }); Bpm=$st.Bpm; DurationSec=$st.DurationSec; MidiDurationSec=$st.MidiDurationSec; AudioDurationSec=$st.AudioDurationSec
                SyncOffsetSec=$st.SyncOffsetSec; FirstNoteRawSec=$st.FirstNoteRawSec; CurtainSyncOffset=$(if ($st.ContainsKey("CurtainSyncOffset")) { [double]$st.CurtainSyncOffset } else { 0.0 }); MixValue=$st.MixValue; PanBalance=$st.PanBalance
                SplitEars=$st.SplitEars; AudioVolPct=$st.AudioVolPct; MidiVolPct=$st.MidiVolPct; HasAudio=$st.HasAudio
                ActiveTrackIndex=[WinMidiSequencer]::ActiveTrackIndex; MasterVol=[WinMidiSequencer]::GetTrackParam(-1,"Vol"); MasterSpeed=[WinMidiSequencer]::GetTrackParam(-1,"Speed"); MasterShift=[WinMidiSequencer]::GetTrackParam(-1,"Shift"); MasterPan=[WinMidiSequencer]::GetTrackParam(-1,"Pan"); MasterSustain=[WinMidiSequencer]::GetTrackParam(-1,"Sustain"); MasterBrightness=[WinMidiSequencer]::GetTrackParam(-1,"Brightness"); MasterAttack=[WinMidiSequencer]::GetTrackParam(-1,"Attack"); MasterChorus=[WinMidiSequencer]::GetTrackParam(-1,"Chorus"); MasterVibrato=[WinMidiSequencer]::GetTrackParam(-1,"Vibrato")
                Tracks=$trSnap
            }
            $global:StudioMixSnapshot = $snapObj
            if ($st.SessionRef) { $st.SessionRef.MixSnapshot = $snapObj }
        }
        if (Get-Command Navigate-StudioPage -ErrorAction SilentlyContinue) { Navigate-StudioPage -TargetId "page5" }
    }.GetNewClosure())






    # Правый бейдж тональности для гитарного режима (свободный центр панели оставляем под будущие гитарные опции)
    $lblSongKey = New-Object System.Windows.Forms.Label
    $lblSongKey.Text = "🎵 Тональность: —"
    $lblSongKey.TextAlign = "MiddleCenter"
    $lblSongKey.Size = New-Object System.Drawing.Size(148, 24)
    $lblSongKey.BackColor = $global:CurrentTheme.BgMain
    $lblSongKey.ForeColor = $global:CurrentTheme.TextPrimary
    $lblSongKey.Font = New-Object System.Drawing.Font("Segoe UI", 8.5, [System.Drawing.FontStyle]::Bold)
    $lblSongKey.Visible = $false
    $lblSongKey.Add_Paint({
        param($s, $e)
        $pen = New-Object System.Drawing.Pen($global:CurrentTheme.Border, 1)
        $e.Graphics.DrawRectangle($pen, 0, 0, ($s.Width - 1), ($s.Height - 1))
        $pen.Dispose()
    })

    $transportBar.Controls.Add($lblSongKey)

    $updateTransportLayout = {
        $isGuitar = ($State.ViewMode -eq "guitar")

        # В режиме гитары скрываем кнопки пиано-ролла (слежение, сдвиг, сброс масштаба), оставляя только плеер + место под гитарные опции
        $btnFollow.Visible    = (-not $isGuitar)
        $btnAutoSync.Visible = (-not $isGuitar)
        $btnResetView.Visible = (-not $isGuitar); $btnExport.Visible = (-not $isGuitar)
        $lblSongKey.Visible   = $isGuitar

        if ($isGuitar) {
            $kVal = if (-not [string]::IsNullOrWhiteSpace($State.DetectedKey)) { $State.DetectedKey } else { "—" }
            $lblSongKey.Text = "🎵 Тональность: $kVal"
            $lblSongKey.Location = New-Object System.Drawing.Point(($transportBar.ClientSize.Width - $lblSongKey.Width - 12), 5)
        }
    }.GetNewClosure()

    $transportBar.Add_Resize($updateTransportLayout)






    $transportBar.Controls.AddRange(@($btnStart, $btnPlay, $btnEnd, $lblTime, $btnFollow, $btnAutoSync, $btnResetView, $btnExport))





    $wrap.Controls.Add($transportBar)
    $wrap.Controls.Add($vScrollLeft)

    $wrap.Controls.Add($hScroll)
    $wrap.Controls.Add($canvas)
    $canvas.BringToFront()


    if (-not $State.ContainsKey("FirstNoteRawSec")) { $State.FirstNoteRawSec = 0.0 }; if (-not $State.ContainsKey("CurtainSyncOffset")) { $State.CurtainSyncOffset = 0.0 }; if (-not $State.ContainsKey("HideGhostOrig")) { $State.HideGhostOrig = $false }
    $uiMeta = @{
        DraggingCursor       = $false
        DraggingTrim         = $false
        DraggingRange        = $false
        WasPlayingBeforeTrim = $false
        TrimCursorDelta      = 0.0
        PanningRoll          = $false
        WasPlayingBeforePan  = $false
        PanStartX            = 0
        PanStartY            = 0
        PanStartScrollSec    = 0.0
        PanStartCurrentSec   = 0.0
        PanStartPitch        = 78.0
        ManualScroll         = $false
        LastSbTick           = 0
        UserScrolled         = $false
        LastMouseX           = 0
        GuitarScrubbing      = $false
        GuitarScrubStartX    = 0
        GuitarScrubStartSec  = 0.0
    }







    $updateScrollBars = {
        if ($uiMeta.ManualScroll) { return }
        $st = $State
        $h = [Math]::Max(40, $canvas.ClientSize.Height - 26)
        $visRows = [Math]::Max(4, [int][Math]::Floor($h / $st.RowHeight))
        $minP = 0; $maxP = 108

        $maxTop = [Math]::Max($minP + $visRows, $maxP)
        $st.ScrollPitch = [Math]::Max(($minP + $visRows), [Math]::Min($maxTop, $st.ScrollPitch))

        $vMax = [Math]::Max(1, ($maxTop - ($minP + $visRows)))
        $vVal = [Math]::Max(0, [Math]::Min($vMax, [int][Math]::Round($maxTop - $st.ScrollPitch)))
        $vSbLeftObj.State.LargeChange = $visRows
        & $vSbLeftObj.SetRange $vMax $vVal

        $maxSec = [Math]::Max(1.0, $st.DurationSec)
        $st.ScrollSec = [Math]::Max(0.0, [Math]::Min($maxSec, $st.ScrollSec))
        $hMax = [Math]::Max(1, [int][Math]::Ceiling($maxSec * 10))
        $hVal = [Math]::Max(0, [Math]::Min($hMax, [int][Math]::Round($st.ScrollSec * 10)))
        $hSbObj.State.LargeChange = [Math]::Max(5, [int][Math]::Round(($canvas.ClientSize.Width / [Math]::Max(10.0, $st.ZoomPxPerSec)) * 10))
        & $hSbObj.SetRange $hMax $hVal
    }.GetNewClosure()

    $vSbLeftObj.State.OnScroll = {
        param($s, $e)
        if ($uiMeta.ManualScroll) { return }
        $uiMeta.ManualScroll = $true
        $h = [Math]::Max(40, $canvas.ClientSize.Height - 26)
        $visRows = [Math]::Max(4, [int][Math]::Floor($h / $State.RowHeight))
        $maxTop = [Math]::Max($visRows, 108)

        $State.ScrollPitch = $maxTop - $e.NewValue
        $canvas.Refresh()
        $uiMeta.ManualScroll = $false
    }.GetNewClosure()


    $hSbObj.State.OnScroll = {
        param($s, $e)
        if ($uiMeta.ManualScroll) { return }
        $uiMeta.ManualScroll = $true
        $uiMeta.UserScrolled = $true
        $State.ScrollSec = $e.NewValue / 10.0
        $canvas.Refresh()
        $uiMeta.ManualScroll = $false
    }.GetNewClosure()

    $canvas.Add_Resize($updateScrollBars)












$hSbObj.State.OnScroll = {
    param($s, $e)
    $uiMeta.ManualScroll = $true
    $uiMeta.UserScrolled = $true
    $State.ScrollSec = $e.NewValue / 10.0
    $canvas.Invalidate()
    $uiMeta.ManualScroll = $false
}.GetNewClosure()


    $canvas.Add_Paint({
        param($s, $e)
        $t  = $global:CurrentTheme
        $st = $State
        $g  = $e.Graphics
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::None
        $w = $s.ClientSize.Width
        $h = $s.ClientSize.Height

        if ($st.Tracks.Count -eq 0) {
            $sf = New-Object System.Drawing.StringFormat
            $sf.Alignment = "Center"; $sf.LineAlignment = "Center"
            $br = New-Object System.Drawing.SolidBrush($t.TextMuted)
            $g.DrawString((T "EmptyMidiHint"), $s.Font, $br, [System.Drawing.RectangleF]::new(0, 0, $w, $h), $sf)
            $br.Dispose()
            return
        }






        & $updateTransportLayout

        if ($st.ViewMode -eq "guitar") {
            Draw-StudioGuitarCanvas -Graphics $g -Width $w -Height $h -State $st
            return
        }





        if ($st.ViewMode -eq "sheet") {
            Draw-StudioSheetCanvas -Graphics $g -Width $w -Height $h -State $st
            return
        }

        $rulerH   = 26
        $rollH    = [Math]::Max(40, ($h - $rulerH))
        $pxPerSec = [double]$st.ZoomPxPerSec
        $rowH     = [double]$st.RowHeight
        $visSecs  = $w / $pxPerSec

                if ($st.IsPlaying -and -not $uiMeta.DraggingCursor -and -not $uiMeta.ManualScroll) {
            if (-not $uiMeta.UserScrolled) {
                if ($st.CurrentSec -gt ($st.ScrollSec + $visSecs * 0.82) -or $st.CurrentSec -lt $st.ScrollSec) {
                    $st.ScrollSec = [Math]::Max(0.0, ($st.CurrentSec - $visSecs * 0.18))
                }
                $nowTick = [Environment]::TickCount
                if ([Math]::Abs($nowTick - [int]$uiMeta.LastSbTick) -ge 140) {
                    $uiMeta.LastSbTick = $nowTick
                    $maxSec = [Math]::Max(1.0, [double]$st.DurationSec)
                    $hMax   = [Math]::Max(1, [int][Math]::Ceiling($maxSec * 10))
                    $hVal   = [Math]::Max(0, [Math]::Min($hMax, [int][Math]::Round([double]$st.CurrentSec * 10)))
                    $hSbObj.State.LargeChange = [Math]::Max(5, [int][Math]::Round($visSecs * 10))
                    if ($hSbObj.State.Value -ne $hVal -or $hSbObj.State.Maximum -ne $hMax) {
                        & $hSbObj.SetRange $hMax $hVal
                    }
                }
            } elseif ($st.CurrentSec -ge $st.ScrollSec -and $st.CurrentSec -le ($st.ScrollSec + $visSecs * 0.82)) {
                $uiMeta.UserScrolled = $false
            }
        }




        $startVis = [double]$st.ScrollSec
        $endVis   = $startVis + $visSecs
        $topPitch = [double]$st.ScrollPitch
        $botPitch = $topPitch - ($rollH / $rowH)
        
        $brAlt = New-Object System.Drawing.SolidBrush($t.RollBlackKey) 
        $brRuler  = New-Object System.Drawing.SolidBrush($t.Surface)
        $brText   = New-Object System.Drawing.SolidBrush($t.TextMuted)
        $penGrid = New-Object System.Drawing.Pen($t.RollGrid, 1)
        $fontTime = New-Object System.Drawing.Font("Segoe UI", 8)

        $pStart = [int][Math]::Floor($botPitch)
        $pEnd   = [int][Math]::Ceiling($topPitch)
        for ($p = $pStart; $p -le $pEnd; $p++) {
            $yTop = $rulerH + ($topPitch - ($p + 1)) * $rowH
            if (@(1, 3, 6, 8, 10) -contains (($p % 12 + 12) % 12)) {
                $g.FillRectangle($brAlt, 0, [float]$yTop, $w, [float]$rowH)
            }
            if ((($p % 12 + 12) % 12) -eq 0) {
                $g.DrawLine($penGrid, 0, [float]($yTop + $rowH), $w, [float]($yTop + $rowH))
            }
        }



        $masterSpd = [WinMidiSequencer]::GetTrackParam(-1, "Speed")
        if ($masterSpd -le 0) { $masterSpd = 100.0 }





        $activeTrIdx = [WinMidiSequencer]::ActiveTrackIndex
        $orderedTracks = [System.Collections.Generic.List[object]]::new()
        $drumTracks    = [System.Collections.Generic.List[object]]::new()
        $selTrackObj   = $null

        foreach ($tItem in $st.Tracks) {
            if ($tItem.Notes.Count -eq 0) { continue }
            if ($activeTrIdx -ge 0 -and [int]$tItem.Index -eq $activeTrIdx) {
                $selTrackObj = $tItem
            } elseif ([int]$tItem.Channel -eq 9) {
                $drumTracks.Add($tItem)
            } else {
                $orderedTracks.Add($tItem)
            }
        }
        foreach ($dTr in $drumTracks) { $orderedTracks.Add($dTr) }
        if ($null -ne $selTrackObj)  { $orderedTracks.Add($selTrackObj) }

        foreach ($tr in $orderedTracks) {
            $isOn     = [bool]$tr.Enabled
            $isSelTr  = ($activeTrIdx -ge 0 -and [int]$tr.Index -eq $activeTrIdx)
            $hasFocus = ($activeTrIdx -ge 0)

            if (-not $isOn) {
                $fillCol  = [System.Drawing.Color]::FromArgb(24, $tr.Color)
                $penGhost = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(80, $tr.Color), 1)
            } elseif ($hasFocus -and -not $isSelTr) {
                # Невыбранные дорожки приглушаем до полупрозрачного фона, чтобы не накрывали активную
                $fillCol  = [System.Drawing.Color]::FromArgb(72, $tr.Color)
                $penGhost = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(115, $tr.Color), 1)
            } elseif ($isSelTr) {
                # Выбранная дорожка — поверх всех с максимальной яркостью и чёткой рамкой
                $fillCol  = [System.Drawing.Color]::FromArgb(242, $tr.Color)
                $penGhost = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(255, 255, 255), 1)
            } else {
                # Режим All Tracks: полупрозрачная заливка (~75%) + чёткий контур, чтобы нижние ноты просвечивали
                $fillCol  = [System.Drawing.Color]::FromArgb(190, $tr.Color)
                $penGhost = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(245, $tr.Color), 1)
            }
            $brNote = New-Object System.Drawing.SolidBrush($fillCol)








            $trSpd = [WinMidiSequencer]::GetTrackParam([int]$tr.Index, "Speed")
            if ($trSpd -le 0) { $trSpd = 100.0 }
            $rate = ($trSpd / 100.0) * ($masterSpd / 100.0)

            $trShift = [WinMidiSequencer]::GetTrackParam([int]$tr.Index, "Shift")
            $curtainOff = if ($st.ContainsKey("CurtainSyncOffset")) { [double]$st.CurtainSyncOffset } else { 0.0 }; $isSpeedChanged = ([Math]::Abs($rate - 1.0) -gt 0.0005 -or [Math]::Abs($trShift) -gt 0.0005 -or [Math]::Abs($st.SyncOffsetSec - $curtainOff) -gt 0.0005)

            $trAnchor = [double]::PositiveInfinity
            foreach ($n0 in $tr.Notes) { if ($n0.StartSec -lt $trAnchor) { $trAnchor = [double]$n0.StartSec } }
            if ([double]::IsInfinity($trAnchor)) { $trAnchor = 0.0 }

            # Полупрозрачный пунктирный «след оригинала», если скорость или сдвиг дорожки изменены

           $cOff = if ($st.ContainsKey("CurtainSyncOffset")) { [double]$st.CurtainSyncOffset } else { 0.0 }; $hideGhost = ($st.ContainsKey("HideGhostOrig") -and [bool]$st.HideGhostOrig); if ($isSpeedChanged -and $isOn -and -not $hideGhost) {
                $brOrig  = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(48, $tr.Color))
                $penOrig = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(155, $tr.Color), 1)
                $penOrig.DashStyle = [System.Drawing.Drawing2D.DashStyle]::Dot

                foreach ($n in $tr.Notes) {
                    if ($n.Pitch -lt ($pStart - 1) -or $n.Pitch -gt ($pEnd + 1)) { continue }
                    $oStart = $n.StartSec + $cOff
                    $oEnd   = $oStart + $n.DurSec














                    $ox = [float](($oStart - $startVis) * $pxPerSec)
                    $ow = [float]([Math]::Max(4.0, ($n.DurSec * $pxPerSec) - 1.5))
                    $oy = [float]($rulerH + ($topPitch - ($n.Pitch + 1)) * $rowH + 0.5)
                    $oh = [float]([Math]::Max(4.0, $rowH - 1.0))

                    $g.FillRectangle($brOrig, $ox, $oy, $ow, $oh)
                    $g.DrawRectangle($penOrig, $ox, $oy, $ow, $oh)
                }
                $brOrig.Dispose(); $penOrig.Dispose()
            }



            foreach ($n in $tr.Notes) {
                if ($n.Pitch -lt ($pStart - 1) -or $n.Pitch -gt ($pEnd + 1)) { continue }
                $scaledStart = $trAnchor + (($n.StartSec - $trAnchor) / $rate) + $trShift
                $scaledDur   = $n.DurSec / $rate
                $nStart = $scaledStart + $st.SyncOffsetSec
                $nEnd   = $nStart + $scaledDur
                if ($nEnd -lt $startVis -or $nStart -gt $endVis) { continue }

                $nx = [float](($nStart - $startVis) * $pxPerSec)
                $nw = [float]([Math]::Max(4.0, ($scaledDur * $pxPerSec) - 1.5))
                $ny = [float]($rulerH + ($topPitch - ($n.Pitch + 1)) * $rowH + 0.5)
                $nh = [float]([Math]::Max(4.0, $rowH - 1.0))

                $g.FillRectangle($brNote, $nx, $ny, $nw, $nh)
                if ($null -ne $penGhost) {
                    $g.DrawRectangle($penGhost, $nx, $ny, $nw, $nh)
                }
            }
            $brNote.Dispose()
            if ($null -ne $penGhost) { $penGhost.Dispose() }
        }















        $g.FillRectangle($brRuler, 0, 0, $w, $rulerH)
        $g.DrawLine($penGrid, 0, $rulerH, $w, $rulerH)

if ($st.MidiDurationSec -gt 0) {
    $midX1 = [float](((0.0 + $st.SyncOffsetSec) - $startVis) * $pxPerSec)
    $midW  = [float]($st.MidiDurationSec * $pxPerSec)
    $brMid = New-Object System.Drawing.SolidBrush($t.BarMidi)
    $g.FillRectangle($brMid, $midX1, 0, $midW, 3)
    $brMid.Dispose()
}

        
        
        
        if ($st.AudioDurationSec -gt 0) {
            $audX1 = [float]((0.0 - $startVis) * $pxPerSec)
            $audW  = [float]($st.AudioDurationSec * $pxPerSec)
            $brAud = New-Object System.Drawing.SolidBrush($t.BarAudio)
            $g.FillRectangle($brAud, $audX1, 4, $audW, 3)
            $brAud.Dispose()
        }

        $firstSec = [int][Math]::Floor($startVis)
        $lastSec  = [int][Math]::Ceiling($endVis)
        for ($sec = $firstSec; $sec -le $lastSec; $sec++) {
            $tx = [float](($sec - $startVis) * $pxPerSec)
            $g.DrawLine($penGrid, $tx, 3, $tx, $rulerH)
            $g.DrawLine($penGrid, $tx, $rulerH, $tx, $h)


$mm = [int][Math]::Floor($sec / 60); $ss = [int]($sec % 60)
$g.DrawString(("{0}:{1:D2}" -f $mm, $ss), $fontTime, $brText, ($tx + 3), 8)
if ($pxPerSec -ge 70) {
$halfX = [float]($tx + ($pxPerSec * 0.5))
$g.DrawLine($penGrid, $halfX, ($rulerH - 7), $halfX, $rulerH)
}
}





        # Подсветка вступительной тишины и перетаскиваемая шторка (IntroTrimSec)
        $trimSec = [Math]::Max(0.0, ([double]$st.FirstNoteRawSec + [double]$st.SyncOffsetSec))
        $trimX   = [float](($trimSec - $startVis) * $pxPerSec)
        if ($trimX -gt 0) {
            $shadeW = [float][Math]::Min($w, $trimX)
            $shadeRect = New-Object System.Drawing.RectangleF(0, $rulerH, $shadeW, ($h - $rulerH))
            $brShade = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(14, $t.BarMidi))
            $g.FillRectangle($brShade, $shadeRect)
            $brShade.Dispose()
            # Вертикальная надпись INTRO SILENCE слева от жёлтой линии, выезжающая вместе со шторкой
            $trimLabel = "INTRO SILENCE"
            $fTrimLbl  = New-Object System.Drawing.Font("Segoe UI", 8.0, [System.Drawing.FontStyle]::Bold)
            $txtSz     = $g.MeasureString($trimLabel, $fTrimLbl)
            $lblBoxW   = [float]($txtSz.Height + 6)
            $lblBoxH   = [float]($txtSz.Width + 10)
            $lblBoxX   = [float]($trimX - $lblBoxW - 6)
            $lblBoxY   = [float]($rulerH + (($h - $rulerH - $lblBoxH) * 0.5))
            $holeRect  = New-Object System.Drawing.RectangleF($lblBoxX, $lblBoxY, $lblBoxW, $lblBoxH)
            # Исключаем островок под текстом из зоны штриховки, чтобы линии не перечёркивали буквы
            $prevClip = $g.Clip
            if (($lblBoxX + $lblBoxW) -gt 2 -and ($h - $rulerH) -gt ($lblBoxH + 16)) {
                $g.SetClip($holeRect, [System.Drawing.Drawing2D.CombineMode]::Exclude)
            }
            $brHatch = New-Object System.Drawing.Drawing2D.HatchBrush(
                [System.Drawing.Drawing2D.HatchStyle]::BackwardDiagonal,
                [System.Drawing.Color]::FromArgb(26, $t.BarMidi),
                [System.Drawing.Color]::Transparent
            )
            $g.FillRectangle($brHatch, $shadeRect)
            $brHatch.Dispose()
            $g.Clip = $prevClip
            if (($lblBoxX + $lblBoxW) -gt 2 -and ($h - $rulerH) -gt ($lblBoxH + 16)) {
                $brTrimTxt = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(150, $t.BarMidi))
                $stateSave = $g.Save()
                $g.TranslateTransform(($lblBoxX + $lblBoxW * 0.5), ($lblBoxY + $lblBoxH * 0.5))
                $g.RotateTransform(-90)
                $g.DrawString($trimLabel, $fTrimLbl, $brTrimTxt, (-$txtSz.Width * 0.5), (-$txtSz.Height * 0.5))
                $g.Restore($stateSave)
                $brTrimTxt.Dispose()
            }
            $fTrimLbl.Dispose()
        }
        
        
        
        $drawTrimX = if ($trimSec -le 0.005 -and $startVis -le 0.01) { 3.0 } else { $trimX }
        if ($drawTrimX -ge -8 -and $drawTrimX -le ($w + 8)) {
            $penTrim = New-Object System.Drawing.Pen($t.BarMidi, 2)
            $g.DrawLine($penTrim, $drawTrimX, 0, $drawTrimX, $h)
            $penTrim.Dispose()

            $brTab = New-Object System.Drawing.SolidBrush($t.BarMidi)
            $g.FillRectangle($brTab, ($drawTrimX - 2), ($rulerH - 15), 15, 15)
            $fTab = New-Object System.Drawing.Font("Segoe UI", 8, [System.Drawing.FontStyle]::Bold)
            $brTagTxt = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::Black)
            $g.DrawString("✂", $fTab, $brTagTxt, ($drawTrimX - 2), ($rulerH - 15))
            $brTab.Dispose(); $fTab.Dispose(); $brTagTxt.Dispose()
        }




        $curX = [float](($st.CurrentSec - $startVis) * $pxPerSec)
        if ($curX -ge -10 -and $curX -le ($w + 10)) {
            $penCur = New-Object System.Drawing.Pen($t.RollCursor, 2)
            $brCur  = New-Object System.Drawing.SolidBrush($t.RollCursor)
            $g.DrawLine($penCur, $curX, 0, $curX, $h)
            $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
            $flagPts = [System.Drawing.PointF[]]@(
                [System.Drawing.PointF]::new(($curX - 7), 0),
                [System.Drawing.PointF]::new(($curX + 7), 0),
                [System.Drawing.PointF]::new($curX, 12)
            )
            
            $g.FillPolygon($brCur, $flagPts)
            $penCur.Dispose(); $brCur.Dispose()
        }



        
        
        
        # Неподвижная шкала диапазона всего трека (в цветах каждого инструмента)
        $minP = 24.0; $maxP = 108.0; $spanP = $maxP - $minP
        $trkMin = 127; $trkMax = 0
        $trRanges = [System.Collections.Generic.List[object]]::new()

        foreach ($tr in $st.Tracks) {
            $tMin = 127; $tMax = 0
            foreach ($n in $tr.Notes) {
                if ($n.Pitch -lt $tMin) { $tMin = [int]$n.Pitch }
                if ($n.Pitch -gt $tMax) { $tMax = [int]$n.Pitch }
            }
            if ($tMax -ge $tMin) {
                if ($tMin -lt $trkMin) { $trkMin = $tMin }
                if ($tMax -gt $trkMax) { $trkMax = $tMax }
                $trRanges.Add(@{ Min = $tMin; Max = $tMax; Color = $tr.Color })
            }
        }

        $cnt = [Math]::Max(1, $trRanges.Count)
        $minLineW = 1.5
        $rngW = [Math]::Max(24, [int][Math]::Ceiling(($cnt * $minLineW) + 6))
        $rngX = $w - $rngW

        if ($rngX -gt 60 -and $rollH -gt 40) {
            $brRngBg  = New-Object System.Drawing.SolidBrush($t.Surface)
            $penRngLn = New-Object System.Drawing.Pen($t.Border, 1)
            $g.FillRectangle($brRngBg, $rngX, $rulerH, $rngW, $rollH)
            $g.DrawLine($penRngLn, $rngX, $rulerH, $rngX, $h)
            $brRngBg.Dispose(); $penRngLn.Dispose()

            if ($trRanges.Count -gt 0) {
                $innerW = $rngW - 6
                $colW = $innerW / [double]$cnt
                for ($idx = 0; $idx -lt $cnt; $idx++) {
                    $item = $trRanges[$idx]
                    $y1 = $rulerH + [float]((($maxP - ($item.Max + 1)) / $spanP) * $rollH)
                    $y2 = $rulerH + [float]((($maxP - $item.Min) / $spanP) * $rollH)
                    $y1 = [Math]::Max([float]($rulerH + 13), [Math]::Min([float]($h - 16), $y1))

                    $y2 = [Math]::Max([float]($y1 + 3), [Math]::Min([float]($h - 13), $y2))

                    $bx = [float]($rngX + 3 + ($idx * $colW))
                    $barW = if ($colW -gt 2.2) { $colW - 0.5 } else { $colW }
                    $brTr = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(205, $item.Color))
                    $g.FillRectangle($brTr, $bx, $y1, [float]$barW, ($y2 - $y1))
                    $brTr.Dispose()
                }




                $noteNames = @("C","C#","D","D#","E","F","F#","G","G#","A","A#","B")
                $hiName = $noteNames[(($trkMax % 12) + 12) % 12] + ([int][Math]::Floor($trkMax / 12) - 1)
                $loName = $noteNames[(($trkMin % 12) + 12) % 12] + ([int][Math]::Floor($trkMin / 12) - 1)
                $yHiAll = [Math]::Max([float]($rulerH + 13), [Math]::Min([float]($h - 18), ($rulerH + [float]((($maxP - ($trkMax + 1)) / $spanP) * $rollH))))
                $yLoAll = [Math]::Max([float]($yHiAll + 4), [Math]::Min([float]($h - 13), ($rulerH + [float]((($maxP - $trkMin) / $spanP) * $rollH))))

                $brRngTxt = New-Object System.Drawing.SolidBrush($t.TextPrimary)
                $fNote = New-Object System.Drawing.Font("Consolas", 6.8, [System.Drawing.FontStyle]::Bold)
                $sfNote = New-Object System.Drawing.StringFormat
                $sfNote.Alignment = "Center"; $sfNote.LineAlignment = "Center"
                $g.DrawString($hiName, $fNote, $brRngTxt, [System.Drawing.RectangleF]::new($rngX, ($yHiAll - 13), $rngW, 13), $sfNote)
                $g.DrawString($loName, $fNote, $brRngTxt, [System.Drawing.RectangleF]::new($rngX, $yLoAll, $rngW, 13), $sfNote)
                $brRngTxt.Dispose(); $fNote.Dispose(); $sfNote.Dispose()
            }

            $visTop = [Math]::Max($minP, [Math]::Min($maxP, $topPitch))
            $visBot = [Math]::Max($minP, [Math]::Min($maxP, $botPitch))
            $vy1 = $rulerH + [float]((($maxP - $visTop) / $spanP) * $rollH)
            $vy2 = $rulerH + [float]((($maxP - $visBot) / $spanP) * $rollH)
            $penVp = New-Object System.Drawing.Pen($t.TextPrimary, 1.3)
            $g.DrawRectangle($penVp, ($rngX + 1), $vy1, ($rngW - 3), [Math]::Max(6.0, ($vy2 - $vy1)))
            $penVp.Dispose()
        }


        
        
  
 
$brAlt.Dispose(); $brRuler.Dispose(); $brText.Dispose()
$penGrid.Dispose(); $fontTime.Dispose()
}.GetNewClosure())

$seekFromX = {
param([int]$MouseX)
$newSec = $State.ScrollSec + ($MouseX / [double]$State.ZoomPxPerSec)
$newSec = [Math]::Max(0.0, [Math]::Min($State.DurationSec, $newSec))
if ($null -ne $OnSeek) { & $OnSeek $newSec }
}.GetNewClosure()





    $canvas.Add_MouseDown({
        param($s, $e)
        if ($e.Button -ne "Left") { return }

        $curRngW = [Math]::Max(24, [int][Math]::Ceiling(($State.Tracks.Count * 1.5) + 6))
        if ($e.X -ge ($canvas.ClientSize.Width - $curRngW)) {

          $uiMeta.DraggingRange = $true
          $rollH = [Math]::Max(40, ($canvas.ClientSize.Height - 26))
          $visRows = $rollH / [double]$State.RowHeight
          $ratio = [Math]::Max(0.0, [Math]::Min(1.0, (($e.Y - 26) / [double]$rollH)))
          $targetCenter = 108.0 - ($ratio * (108.0 - 24.0))
          $State.ScrollPitch = $targetCenter + ($visRows * 0.5)
          & $updateScrollBars
          $canvas.Refresh()
          return
      }




        if ($State.ViewMode -eq "guitar") {
            if ($null -ne $State.StrumBtnRect -and $State.StrumBtnRect.Contains($e.Location)) {
                $State.GuitarStrumMode = (-not [bool]$State.GuitarStrumMode)
                $canvas.Invalidate()
                return
            }

            $seekFn = if ($null -ne $State.SeekCallback) { $State.SeekCallback } else { $OnSeek }
            if ($null -ne $seekFn -and $State.DurationSec -gt 0) {
                # Прямой расчёт зон табов (без риска получить 0 или NaN)
                $tabLeft = 337
                $playX   = $tabLeft + 54
                $pxSec   = 90.0


                if ($e.Y -le 48) {
                    if ($null -ne $State.ChordStripSlots) {
                        foreach ($slot in $State.ChordStripSlots) {
                            if ($slot.Rect.Contains($e.Location)) {
                                & $seekFn ([double]$slot.StartSec)
                                return
                            }
                        }
                    }
                    return
                }






                if ($e.X -ge $tabLeft) {
                    # Клик по карточке табулатуры — перемотка в точку клика относительно красной линии
                    $uiMeta.GuitarScrubbing     = $true
                    $uiMeta.GuitarScrubStartX   = $e.X
                    $uiMeta.GuitarScrubStartSec = [double]$State.CurrentSec
                    $deltaSec = ($e.X - $playX) / $pxSec
                    $tSec = [Math]::Max(0.0, [Math]::Min([double]$State.DurationSec, ([double]$State.CurrentSec + $deltaSec)))
                    if (-not [double]::IsNaN($tSec)) { & $seekFn $tSec }
                    return
                }
            }
            return
        }




        if ($State.ViewMode -ne "pianoroll" -or $State.Tracks.Count -eq 0 -or $e.Button -ne "Left") { return }

        # 1. Таймлайн (Y <= 26): либо жёлтый квадратик шторки, либо прыжок красного индикатора
        if ($e.Y -le 26) {
            $trimSec = [Math]::Max(0.0, ([double]$State.FirstNoteRawSec + [double]$State.SyncOffsetSec))
            $trimScreenX = if ($trimSec -le 0.005 -and [double]$State.ScrollSec -le 0.01) { 3.0 } else { ($trimSec - [double]$State.ScrollSec) * [double]$State.ZoomPxPerSec }
            if ($e.Y -ge 11 -and $e.X -ge ($trimScreenX - 4) -and $e.X -le ($trimScreenX + 16)) {
                $uiMeta.DraggingTrim = $true
                $uiMeta.TrimCursorDelta = [double]$State.CurrentSec - $trimSec
                $uiMeta.WasPlayingBeforeTrim = [bool]$State.IsPlaying
                if ($State.IsPlaying -and $State.PlayToggleCallback) {
                    & $State.PlayToggleCallback
                }
                return
            }

            $uiMeta.DraggingCursor = $true
            $uiMeta.UserScrolled   = $false
            & $seekFromX $e.X
            return
        }

        # 2. Поле нот (Y > 26): захват всего пиано-ролла «рукой»
        $uiMeta.PanningRoll         = $true
        $uiMeta.UserScrolled        = $true
        $uiMeta.PanStartX           = $e.X
        $uiMeta.PanStartY           = $e.Y
        $uiMeta.PanStartScrollSec   = [double]$State.ScrollSec
        $uiMeta.PanStartCurrentSec  = [double]$State.CurrentSec
        $uiMeta.PanStartPitch       = [double]$State.ScrollPitch
        $uiMeta.WasPlayingBeforePan = [bool]$State.IsPlaying
        if ($State.IsPlaying -and $State.PlayToggleCallback) {
            & $State.PlayToggleCallback
        }
        $s.Cursor = [System.Windows.Forms.Cursors]::SizeAll
    }.GetNewClosure())










$canvas.Add_MouseEnter({
    if (-not $canvas.Focused) { $canvas.Focus() | Out-Null }
}.GetNewClosure())






    $canvas.Add_MouseMove({
        param($s, $e)




        if ($State.ViewMode -eq "guitar") {
            $newHoverSlot = $null
            if ($e.Y -le 48 -and $null -ne $State.ChordStripSlots) {
                foreach ($slot in $State.ChordStripSlots) {
                    if ($slot.Rect.Contains($e.Location)) {
                        $newHoverSlot = $slot.SlotIdx
                        break
                    }
                }
            }
            if ("$($State.HoverChordSlot)" -ne "$newHoverSlot") {
                $State.HoverChordSlot = $newHoverSlot
                $s.Refresh()
            }
            $overTab = ($null -ne $newHoverSlot) -or ($e.X -ge 337) -or ($null -ne $State.StrumBtnRect -and $State.StrumBtnRect.Contains($e.Location))
            $s.Cursor = if ($overTab) { [System.Windows.Forms.Cursors]::Hand } else { [System.Windows.Forms.Cursors]::Default }

 
            if ($uiMeta.GuitarScrubbing -and $e.Button -eq "Left") {
                $seekFn = if ($null -ne $State.SeekCallback) { $State.SeekCallback } else { $OnSeek }
                if ($null -ne $seekFn -and [double]$State.DurationSec -gt 0) {
                    $dragSec = ([double]$uiMeta.GuitarScrubStartX - [double]$e.X) / 90.0
                    $tSec = [Math]::Max(0.0, [Math]::Min([double]$State.DurationSec, ([double]$uiMeta.GuitarScrubStartSec + $dragSec)))
                    if (-not [double]::IsNaN($tSec) -and -not [double]::IsInfinity($tSec)) {
                        & $seekFn $tSec
                    }
                }
            }
            return
        }





        if ($e.Button -ne "Left") {
            $uiMeta.DraggingCursor  = $false
            $uiMeta.DraggingTrim    = $false
            $uiMeta.DraggingRange   = $false
            $uiMeta.PanningRoll     = $false
            $uiMeta.GuitarScrubbing = $false
        }



        if ($State.ViewMode -ne "pianoroll" -or $State.Tracks.Count -eq 0) { return }
        $uiMeta.LastMouseX = $e.X
        $curX = ($State.CurrentSec - $State.ScrollSec) * $State.ZoomPxPerSec
        if ($e.Y -le 26 -or [Math]::Abs($e.X - $curX) -le 8 -or $uiMeta.DraggingCursor) {
            $s.Cursor = [System.Windows.Forms.Cursors]::SizeWE
        } else {
            $s.Cursor = [System.Windows.Forms.Cursors]::Default
        }
        
        
        
        
        
        
      if ($uiMeta.DraggingTrim) {
          $visStart = [Math]::Max(0.0, [double]$State.ScrollSec)
          $visEnd   = [Math]::Min([double]$State.DurationSec, ($visStart + (($canvas.ClientSize.Width - 6) / [double]$State.ZoomPxPerSec)))
          $rawTarget = [double]$State.ScrollSec + ($e.X / [double]$State.ZoomPxPerSec)
          $targetTrim = [Math]::Max($visStart, [Math]::Min($visEnd, $rawTarget))
          $newOffset = $targetTrim - [double]$State.FirstNoteRawSec
          $State.CurtainSyncOffset = [Math]::Round($newOffset, 3)
          $State.HideGhostOrig = $true
          & $updateSync $newOffset

          $newCursor = [Math]::Max(0.0, [Math]::Min([double]$State.DurationSec, ($targetTrim + $uiMeta.TrimCursorDelta)))
          if ($null -ne $OnSeek) { & $OnSeek $newCursor }
          $s.Cursor = [System.Windows.Forms.Cursors]::SizeWE
          return
      }



        if ($uiMeta.PanningRoll) {
            $dx = $e.X - $uiMeta.PanStartX
            $dy = $e.Y - $uiMeta.PanStartY
            $deltaSec = -$dx / [double]$State.ZoomPxPerSec

            $newCur = [Math]::Max(0.0, [Math]::Min([double]$State.DurationSec, ($uiMeta.PanStartCurrentSec + $deltaSec)))
            $actualDeltaSec = $newCur - $uiMeta.PanStartCurrentSec
            $State.ScrollSec   = [Math]::Max(0.0, [Math]::Min([double]$State.DurationSec, ($uiMeta.PanStartScrollSec + $actualDeltaSec)))
            $State.ScrollPitch = $uiMeta.PanStartPitch + ($dy / [double]$State.RowHeight)

            & $updateScrollBars
            if ($null -ne $OnSeek) { & $OnSeek $newCur }
            $s.Cursor = [System.Windows.Forms.Cursors]::SizeAll
            return
        }



      if ($uiMeta.DraggingRange) {
          $rollH = [Math]::Max(40, ($canvas.ClientSize.Height - 26))
          $visRows = $rollH / [double]$State.RowHeight
          $ratio = [Math]::Max(0.0, [Math]::Min(1.0, (($e.Y - 26) / [double]$rollH)))
          $targetCenter = 108.0 - ($ratio * (108.0 - 24.0))
          $State.ScrollPitch = $targetCenter + ($visRows * 0.5)
          & $updateScrollBars
          $canvas.Refresh()
          return
      }







        $trimSec = [Math]::Max(0.0, ([double]$State.FirstNoteRawSec + [double]$State.SyncOffsetSec))
        $trimScreenX = if ($trimSec -le 0.005 -and [double]$State.ScrollSec -le 0.01) { 3.0 } else { ($trimSec - [double]$State.ScrollSec) * [double]$State.ZoomPxPerSec }
        $overTrimTab = ($e.Y -ge 11 -and $e.Y -le 26 -and $e.X -ge ($trimScreenX - 4) -and $e.X -le ($trimScreenX + 16))
        $curX = ($State.CurrentSec - $State.ScrollSec) * $State.ZoomPxPerSec

        if ($overTrimTab -or $e.Y -le 26 -or [Math]::Abs($e.X - $curX) -le 8 -or $uiMeta.DraggingCursor) {
            $s.Cursor = [System.Windows.Forms.Cursors]::SizeWE
        } else {
            $s.Cursor = [System.Windows.Forms.Cursors]::Default
        }



        
        
        if ($uiMeta.DraggingCursor) {
            & $seekFromX $e.X
        }
    }.GetNewClosure())




    $resetAllDrags = {
        $wasTrim = $uiMeta.DraggingTrim
        $wasPan  = $uiMeta.PanningRoll
        $uiMeta.DraggingRange   = $false
        $uiMeta.DraggingCursor  = $false
        $uiMeta.DraggingTrim    = $false
        $uiMeta.PanningRoll     = $false
        $uiMeta.GuitarScrubbing = $false
        $canvas.Cursor = [System.Windows.Forms.Cursors]::Default

        if (($wasTrim -and $uiMeta.WasPlayingBeforeTrim) -or ($wasPan -and $uiMeta.WasPlayingBeforePan)) {
            $uiMeta.WasPlayingBeforeTrim = $false
            $uiMeta.WasPlayingBeforePan  = $false
            if (-not $State.IsPlaying -and $State.PlayToggleCallback) {
                & $State.PlayToggleCallback
            }
        }
    }.GetNewClosure()



    $canvas.Add_MouseUp($resetAllDrags)
    $canvas.Add_MouseLeave($resetAllDrags)












$edgeTimer = New-Object System.Windows.Forms.Timer
$edgeTimer.Interval = 25
$edgeTimer.Add_Tick({
if (-not $uiMeta.DraggingCursor -or $canvas.IsDisposed) { return }
$w = $canvas.ClientSize.Width
$mx = $uiMeta.LastMouseX
$edgeZone = 28
if ($mx -gt ($w - $edgeZone)) {
$speed = [Math]::Max(0.05, (($mx - ($w - $edgeZone)) / 12.0) * 0.15)
$State.ScrollSec = [Math]::Min($State.DurationSec, ($State.ScrollSec + $speed))
& $seekFromX ($w - 10)
} elseif ($mx -lt $edgeZone -and $State.ScrollSec -gt 0) {
$speed = [Math]::Max(0.05, (($edgeZone - $mx) / 12.0) * 0.15)
$State.ScrollSec = [Math]::Max(0.0, ($State.ScrollSec - $speed))
& $seekFromX 10
}
}.GetNewClosure())
$edgeTimer.Start()


$canvas.Add_MouseWheel({
    param($s, $e)
    if ($State.ViewMode -eq "guitar") {
        $seekFn = if ($null -ne $State.SeekCallback) { $State.SeekCallback } else { $OnSeek }
        if ($null -ne $seekFn) {
            $step = if ($e.Delta -gt 0) { -1.5 } else { 1.5 }
            $targetSec = [Math]::Max(0.0, [Math]::Min($State.DurationSec, ($State.CurrentSec + $step)))
            & $seekFn $targetSec
        }
        return
    }

    if ($State.ViewMode -ne "pianoroll" -or $State.Tracks.Count -eq 0) { return }

    $mods = [System.Windows.Forms.Control]::ModifierKeys

    $curRngW = [Math]::Max(24, [int][Math]::Ceiling(($State.Tracks.Count * 1.5) + 6))
    if ($e.X -ge ($canvas.ClientSize.Width - $curRngW)) {
        $deltaP = if ($e.Delta -gt 0) { 3.0 } else { -3.0 }
        $State.ScrollPitch += $deltaP
        & $updateScrollBars
        $s.Invalidate()
        return
    }




    # Точная подгонка шторки и всего трека колёсиком при наведении на линию шторки
    $trimSec = [Math]::Max(0.0, ([double]$State.FirstNoteRawSec + [double]$State.SyncOffsetSec))
    $trimScreenX = ($trimSec - [double]$State.ScrollSec) * [double]$State.ZoomPxPerSec
    if ([Math]::Abs($e.X - [Math]::Max(2.0, $trimScreenX)) -le 10) {
        $fineStep = if (($mods -band [System.Windows.Forms.Keys]::Shift) -eq [System.Windows.Forms.Keys]::Shift) { 0.001 } else { 0.010 }
        $delta = if ($e.Delta -gt 0) { $fineStep } else { -$fineStep }
        $newOff = [Math]::Max((-[double]$State.FirstNoteRawSec), ([double]$State.SyncOffsetSec + $delta)); $State.CurtainSyncOffset = [Math]::Round($newOff, 3); $State.HideGhostOrig = $true
        & $updateSync $newOff
        if (-not $State.IsPlaying -and [Math]::Abs([double]$State.CurrentSec - $trimSec) -le 0.03 -and $null -ne $OnSeek) {
            & $OnSeek ([Math]::Max(0.0, ([double]$State.FirstNoteRawSec + $newOff)))
        }
        return
    }

    if (($mods -band [System.Windows.Forms.Keys]::Control) -eq [System.Windows.Forms.Keys]::Control) {
        $factor = if ($e.Delta -gt 0) { 1.2 } else { 0.82 }
        $State.ZoomPxPerSec = [Math]::Max(25.0, [Math]::Min(320.0, ($State.ZoomPxPerSec * $factor)))
    } elseif (($mods -band [System.Windows.Forms.Keys]::Shift) -eq [System.Windows.Forms.Keys]::Shift) {
        $deltaH = if ($e.Delta -gt 0) { 2.0 } else { -2.0 }
        $State.RowHeight = [Math]::Max(6.0, [Math]::Min(24.0, ($State.RowHeight + $deltaH)))
    } elseif (($mods -band [System.Windows.Forms.Keys]::Alt) -eq [System.Windows.Forms.Keys]::Alt) {
        $deltaP = if ($e.Delta -gt 0) { 3.0 } else { -3.0 }
        $State.ScrollPitch += $deltaP
    } else {
        $uiMeta.UserScrolled = $true
        $stepSec = if ($e.Delta -gt 0) { -1.5 } else { 1.5 }
        $State.ScrollSec = [Math]::Max(0.0, [Math]::Min($State.DurationSec, ($State.ScrollSec + $stepSec)))
    }

    & $updateScrollBars
    $s.Invalidate()
}.GetNewClosure())











$jumpToCursor = {
if ($State.Tracks.Count -eq 0) { return }
$uiMeta.UserScrolled = $false
$visSecs = [Math]::Max(1.0, ($canvas.ClientSize.Width / $State.ZoomPxPerSec))
$State.ScrollSec = [Math]::Max(0.0, ($State.CurrentSec - $visSecs * 0.25)); & $updateScrollBars
$canvas.Invalidate()
}.GetNewClosure()
$btnFollow.Add_Click($jumpToCursor)
$lblTime.Add_Click($jumpToCursor)


$btnStart.Add_Click({
    if ($State.Tracks.Count -eq 0) { return }
    if ($State.IsPlaying -and $State.PlayToggleCallback) {
        & $State.PlayToggleCallback
    }
    $uiMeta.UserScrolled = $false
    $firstNoteNow = [Math]::Max(0.0, ([double]$State.FirstNoteRawSec + [double]$State.SyncOffsetSec))
    $State.ScrollSec = 0.0
    if ($null -ne $OnSeek) { & $OnSeek $firstNoteNow }
    & $updateScrollBars
    $canvas.Invalidate()
}.GetNewClosure())








$btnPlay.Add_Click({
if ($State.PlayToggleCallback) { & $State.PlayToggleCallback }
}.GetNewClosure())
$btnEnd.Add_Click({
if ($State.Tracks.Count -eq 0) { return }
$uiMeta.UserScrolled = $false
$endTarget = [Math]::Max(0.0, ($State.DurationSec - 0.1))
$State.ScrollSec = [Math]::Max(0.0, ($endTarget - ($canvas.ClientSize.Width / $State.ZoomPxPerSec) * 0.5))
if ($null -ne $OnSeek) { & $OnSeek $endTarget }
}.GetNewClosure())
$State.UpdateTransportUi = {
param([bool]$Playing, [string]$TimeStr)
if (-not $btnPlay.IsDisposed) {
$btnPlay.Text = if ($Playing) { "⏸" } else { "▶" }
}
if (-not $lblTime.IsDisposed -and $TimeStr) {
$lblTime.Text = $TimeStr
}
}.GetNewClosure()
$wrap.Add_Invalidated({
if (-not $canvas.IsDisposed) {
$canvas.Invalidate()
}
}.GetNewClosure())





<#
    $updateSync = {
        param([double]$NewSec)
        $State.SyncOffsetSec = [Math]::Round($NewSec, 3)
        [WinMidiSequencer]::SyncOffsetSec = $State.SyncOffsetSec
        $ms = [int][Math]::Round($State.SyncOffsetSec * 1000)
        $canvas.Invalidate()
    }.GetNewClosure()
#>
    $holdMeta = @{ Dir = 0; Ticks = 0 }
    $holdTimer = New-Object System.Windows.Forms.Timer
    $holdTimer.Interval = 65
    $holdTimer.Add_Tick({
        if ($holdMeta.Dir -eq 0) { return }
        $holdMeta.Ticks++
        # Первые 4 тика (~260 мс) ждём, чтобы одиночный клик не сработал дважды, затем плавно двигаем
        if ($holdMeta.Ticks -ge 4) {
            $delta = ($holdMeta.Dir * $stepMs) / 1000.0
            & $updateSync ($State.SyncOffsetSec + $delta)
        }
    }.GetNewClosure())

    $resetSyncAndAuto = {
        & $updateSync 0.0
        if ($State.AutoSyncAudio) {
            $th = $global:CurrentTheme
            $State.AutoSyncAudio = $false
            $btnAutoSync.FillColor  = $th.BtnBg
            $btnAutoSync.HoverColor = $th.BtnHover
            $btnAutoSync.ForeColor  = $th.BtnText
            $btnAutoSync.Invalidate()
        }
    }.GetNewClosure()

    

    $State.ResetSyncCallback = $resetSyncAndAuto










    $btnResetView.Add_Click({
        $State.ZoomPxPerSec = 95.0
        $State.RowHeight    = 10.0
        $State.ScrollSec    = 0.0
        $uiMeta.UserScrolled = $false
        $maxPitch = -1
        foreach ($tr in $State.Tracks) {
            foreach ($n in $tr.Notes) {
                if ([int]$n.Pitch -gt $maxPitch) { $maxPitch = [int]$n.Pitch }
            }
        }
        $State.ScrollPitch = if ($maxPitch -ge 0) { [Math]::Min(108.0, [double]($maxPitch + 2)) } else { 78.0 }
        & $updateScrollBars
        $canvas.Invalidate()
    }.GetNewClosure())



    $tip = New-Object System.Windows.Forms.ToolTip
    $tip.InitialDelay = 300
    $tip.ReshowDelay  = 100
    $tip.AutoPopDelay = 5000
    $tip.SetToolTip($btnStart,     (T "TipStart"))
    $tip.SetToolTip($btnPlay,      (T "TipPlay"))
    $tip.SetToolTip($btnEnd,       (T "TipEnd"))
    $tip.SetToolTip($lblTime,      (T "TipTime"))
    $tip.SetToolTip($btnFollow,    (T "TipFollow"))


    $tip.SetToolTip($btnAutoSync,  (T "TipAutoSync"))
    $tip.SetToolTip($btnResetView, (T "TipResetView"))
    $tip.SetToolTip($btnExport, (T "TipExport"))



$State.SetSyncCallback = $updateSync



    $State.RedrawCanvas = {
        if (-not $canvas.IsDisposed) {
            $canvas.Invalidate()
            $canvas.Update()
        }
    }.GetNewClosure()


return $wrap
}





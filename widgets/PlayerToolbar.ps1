function global:New-StudioPlayerToolbar {
    param(
        [hashtable]$State,
        [hashtable]$Callbacks
    )

    if (-not $State.ContainsKey("PlaybackRate")) { $State.PlaybackRate = 1.0 }
    if (-not $State.ContainsKey("MixValue"))     { $State.MixValue = 50 }
    if (-not $State.ContainsKey("PanBalance"))   { $State.PanBalance = 0 }
    if (-not $State.ContainsKey("SplitEars"))    { $State.SplitEars = $false }

    $t = $global:CurrentTheme

    $root = New-Object System.Windows.Forms.Panel
    $root.Dock = "Top"
    $root.Height = 76
    $root.BackColor = $t.Surface

    # --- 1. ВЕРХНЯЯ ПАНЕЛЬ ДЕЙСТВИЙ И РЕЖИМОВ ---
    $topBar = New-Object System.Windows.Forms.Panel
    $topBar.Dock = "Top"
    $topBar.Height = 42
    $topBar.BackColor = $t.Surface
    $topBar.Add_Paint({
        param($s, $e)
        $pen = New-Object System.Drawing.Pen($global:CurrentTheme.Border, 1)
        $e.Graphics.DrawLine($pen, 0, ($s.Height - 1), $s.Width, ($s.Height - 1))
        $pen.Dispose()
    })

    $btnHome = New-StudioButton -Text (T "BtnHome") -Width 96 -Height 31
    $btnHome.Location = New-Object System.Drawing.Point(10, 5)
    $btnHome.Add_Click({ if ($Callbacks.OnHome) { & $Callbacks.OnHome } }.GetNewClosure())

    $btnOpenMid = New-StudioButton -Text (T "BtnOpenMidi") -Width 92 -Height 31
    $btnOpenMid.Location = New-Object System.Drawing.Point(112, 5)
    $btnOpenMid.Add_Click({ if ($Callbacks.OnOpenMidi) { & $Callbacks.OnOpenMidi } }.GetNewClosure())

    $btnOpenAudio = New-StudioButton -Text (T "BtnAudio") -Width 96 -Height 31
    $btnOpenAudio.Location = New-Object System.Drawing.Point(210, 5)
    $btnOpenAudio.Add_Click({ if ($Callbacks.OnOpenAudio) { & $Callbacks.OnOpenAudio } }.GetNewClosure())

    $sep = New-Object System.Windows.Forms.Panel
    $sep.Size = New-Object System.Drawing.Size(1, 22)
    $sep.Location = New-Object System.Drawing.Point(314, 8)
    $sep.BackColor = $t.Border






    $btnViewRoll = New-StudioButton -Text (T "BtnPianoRoll") -Width 98 -Height 31
    $btnViewRoll.Location = New-Object System.Drawing.Point(324, 5)

    $btnViewGuitar = New-StudioButton -Text (T "BtnGuitar") -Width 80 -Height 31
    $btnViewGuitar.Location = New-Object System.Drawing.Point(436, 5)

    $btnViewSheet = New-StudioButton -Text (T "BtnSheet") -Width 74 -Height 31
    $btnViewSheet.Location = New-Object System.Drawing.Point(530, 5)

    # Кнопка «Печать» — видна ТОЛЬКО в режиме «Ноты»
    $btnPrint = New-StudioButton -Text (T "BtnPrint") -Width 78 -Height 31
    $btnPrint.Location = New-Object System.Drawing.Point(622, 5)
    $btnPrint.Visible = $false
    $btnPrint.Add_Click({ if ($Callbacks.OnPrint) { & $Callbacks.OnPrint } }.GetNewClosure())

    $applyBtnStyle = {
        param($Btn, [bool]$IsActive)
        $th = $global:CurrentTheme
        if ($IsActive) {
            $Btn.FillColor   = $th.BtnPrimaryBg
            $Btn.HoverColor  = if ($th.BtnPrimaryHover) { $th.BtnPrimaryHover } else { $th.BtnPrimaryBg }
            $Btn.ForeColor   = $th.BtnPrimaryText
            $Btn.BorderColor = $th.BtnPrimaryBg
            $Btn.BorderSize  = 1
        } else {
            $Btn.FillColor   = $th.BtnBg
            $Btn.HoverColor  = $th.BtnHover
            $Btn.ForeColor   = $th.BtnText
            $Btn.BorderColor = $th.BtnBorder
            $Btn.BorderSize  = 1
        }
        $Btn.Invalidate()
    }.GetNewClosure()

    $setModeButtons = {
        param([string]$ActiveMode)
        $State.ViewMode = $ActiveMode
        & $applyBtnStyle $btnViewRoll   ($ActiveMode -eq "pianoroll")
        & $applyBtnStyle $btnViewGuitar ($ActiveMode -eq "guitar")
        & $applyBtnStyle $btnViewSheet  ($ActiveMode -eq "sheet")

        # Показываем «Печать» только когда открыты ноты
        $btnPrint.Visible = ($ActiveMode -eq "sheet")

        if ($Callbacks.OnViewChanged) { & $Callbacks.OnViewChanged }
    }.GetNewClosure()

    $btnViewRoll.Add_Click({   & $setModeButtons "pianoroll" }.GetNewClosure())
    $btnViewGuitar.Add_Click({ & $setModeButtons "guitar"    }.GetNewClosure())
    $btnViewSheet.Add_Click({  & $setModeButtons "sheet"     }.GetNewClosure())

    # Начальное оформление кнопок при открытии (без вызова OnViewChanged)
    & $applyBtnStyle $btnViewRoll   $true
    & $applyBtnStyle $btnViewGuitar $false
    & $applyBtnStyle $btnViewSheet  $false




    # Переключатель звукового движка (FluidSynth SF3 <-> Резерв Windows GM)
    $canFluid = [WinMidiSequencer]::IsFluidAvailable()
    $initSynthTxt = if ($canFluid) { "🎹 FluidSynth" } else { "🔊 Резерв GM" }
    $btnSynthMode = New-StudioButton -Text $initSynthTxt -Width 108 -Height 31
    $btnSynthMode.Font = New-Object System.Drawing.Font("Segoe UI", 8.2, [System.Drawing.FontStyle]::Bold)
    $btnSynthMode.Anchor = "Top, Right"
    $btnSynthMode.Location = New-Object System.Drawing.Point(($topBar.Width - 128), 5)
    $btnSynthMode.Enabled = $canFluid










    $updateSynthBtn = {
        $isFs = [WinMidiSequencer]::IsFluidActive()
        $btnSynthMode.Text = if ($isFs) { "🎹 FluidSynth" } else { "🔊 Резерв GM" }
        & $applyBtnStyle $btnSynthMode $isFs
        if (-not $btnSynthMode.Enabled) {
            $btnSynthMode.ForeColor = $global:CurrentTheme.TextMuted
            $btnSynthMode.Invalidate()
        }
    }.GetNewClosure()
    & $updateSynthBtn


    $btnSynthMode.Add_Click({
        $targetFluid = (-not [WinMidiSequencer]::IsFluidActive())
        [WinMidiSequencer]::SwitchEngine($targetFluid)
        & $updateSynthBtn
        if ($Callbacks.OnSynthSwitched) { & $Callbacks.OnSynthSwitched ([WinMidiSequencer]::IsFluidActive()) }
    }.GetNewClosure())






    $topBar.Controls.AddRange(@($btnHome, $btnOpenMid, $btnOpenAudio, $sep, $btnViewRoll, $btnViewSheet, $btnViewGuitar, $btnPrint, $btnSynthMode))


    # --- 2. ПОЛОСА МИКШЕРА, БАЛАНСА (ОДИНАКОВЫЕ ПО 152 PX), ТУМБЛЕРА И ТЕМПА ---
    $mixBar = New-Object System.Windows.Forms.Panel
    $mixBar.Dock = "Top"
    $mixBar.Height = 38
    $mixBar.BackColor = $t.SurfaceAlt
    $mixBar.Add_Paint({
        param($s, $e)
        $pen = New-Object System.Drawing.Pen($global:CurrentTheme.Border, 1)
        $e.Graphics.DrawLine($pen, 0, ($s.Height - 1), $s.Width, ($s.Height - 1))
        $pen.Dispose()
    })

    $lblMix = New-Object System.Windows.Forms.Label
    $lblMix.Text = (T "MixLabel")
    $lblMix.AutoSize = $true
    $lblMix.ForeColor = $t.TextMuted
    $lblMix.Font = New-Object System.Drawing.Font("Segoe UI", 8.5, [System.Drawing.FontStyle]::Bold)
    $lblMix.Location = New-Object System.Drawing.Point(12, 11)

    if ($null -eq $global:StudioMixerState) {
        $global:StudioMixerState = @{ MixValue = [int]$State.MixValue; PanBalance = [int]$State.PanBalance; SplitEars = [bool]$State.SplitEars }
    } else {
        $State.MixValue   = [int]$global:StudioMixerState.MixValue
        $State.PanBalance = [int]$global:StudioMixerState.PanBalance
        $State.SplitEars  = [bool]$global:StudioMixerState.SplitEars
    }
    $sldMix = New-Object StudioGradientSlider
    $sldMix.Size = New-Object System.Drawing.Size(152, 24)
    $sldMix.Location = New-Object System.Drawing.Point(50, 7)
    $sldMix.Minimum = 0; $sldMix.Maximum = 100; $sldMix.Value = [int]$State.MixValue; $sldMix.Invalidate()
    $sldMix.LeftColor = $t.MixLeft; $sldMix.CenterColor = $t.MixCenter; $sldMix.RightColor = $t.MixRight
    $sldMix.Add_ValueChanged({
        $State.MixValue = $sldMix.Value; if ($global:StudioMixerState) { $global:StudioMixerState.MixValue = [int]$sldMix.Value }
        if ($Callbacks.OnMixerChanged) { & $Callbacks.OnMixerChanged }
    }.GetNewClosure())

    $lblPan = New-Object System.Windows.Forms.Label
    $lblPan.Text = (T "PanLabel")
    $lblPan.AutoSize = $true
    $lblPan.ForeColor = $t.TextMuted
    $lblPan.Font = New-Object System.Drawing.Font("Segoe UI", 8.5, [System.Drawing.FontStyle]::Bold)
    $lblPan.Location = New-Object System.Drawing.Point(216, 11)

    $sldPan = New-Object StudioGradientSlider
    $sldPan.Minimum = -100; $sldPan.Maximum = 100
    $sldPan.Size = New-Object System.Drawing.Size(152, 24)
    $sldPan.Location = New-Object System.Drawing.Point(254, 7)
    $sldPan.Value = [int]$State.PanBalance; $sldPan.Invalidate()
    $sldPan.LeftColor = $t.PanLeft; $sldPan.CenterColor = $t.Border; $sldPan.RightColor = $t.PanRight
    $sldPan.Add_ValueChanged({
        $State.PanBalance = $sldPan.Value; if ($global:StudioMixerState) { $global:StudioMixerState.PanBalance = [int]$sldPan.Value }
        if ($Callbacks.OnMixerChanged) { & $Callbacks.OnMixerChanged }
    }.GetNewClosure())

    $tglSplit = New-Object StudioModernToggle
    $tglSplit.Text = (T "SplitEars")
    $tglSplit.Size = New-Object System.Drawing.Size(116, 24)
    $tglSplit.Location = New-Object System.Drawing.Point(426, 7)
    $tglSplit.Checked = [bool]$State.SplitEars; $sldPan.Enabled = (-not [bool]$State.SplitEars); $tglSplit.Invalidate()
    $tglSplit.ActiveColor = $t.ToggleOn
    $tglSplit.OffTrackColor = $t.ToggleOff
    $tglSplit.KnobColor = $t.ToggleKnob
    $tglSplit.ForeColor = $t.TextPrimary
    $tglSplit.Font = New-Object System.Drawing.Font("Segoe UI", 8.5)
    $tglSplit.Add_CheckedChanged({
        $State.SplitEars = $tglSplit.Checked; if ($global:StudioMixerState) { $global:StudioMixerState.SplitEars = [bool]$tglSplit.Checked }
        $sldPan.Enabled = (-not $State.SplitEars)
        if ($Callbacks.OnMixerChanged) { & $Callbacks.OnMixerChanged }
    }.GetNewClosure())

    $mixBar.Controls.AddRange(@($lblMix, $sldMix, $lblPan, $sldPan, $tglSplit))

    $root.Controls.Clear()
    $root.Controls.Add($mixBar)
    $root.Controls.Add($topBar)

    return @{
        Control      = $root
        
        SyncMixerUi  = {
            $sldMix.Value = [int]$State.MixValue; $sldMix.Invalidate()
            $sldPan.Value = [int]$State.PanBalance; $sldPan.Invalidate()
            $tglSplit.Checked = [bool]$State.SplitEars; $sldPan.Enabled = (-not [bool]$State.SplitEars); $tglSplit.Invalidate()
        }.GetNewClosure()
        SetAudioText = { param([string]$Txt) if (-not $btnOpenAudio.IsDisposed) { $btnOpenAudio.Text = $Txt } }.GetNewClosure()
}

}
        
        

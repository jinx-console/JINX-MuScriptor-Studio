Register-StudioPage -PageId "page5" -Builder {
    param($Container, $Theme, $Session)

    $t = $global:CurrentTheme
    $rootDir = if ($global:BaseDir) { $global:BaseDir } else { "C:\MuScriptor_Console" }

    $ffApp = $null
    if (Get-Command Find-StudioInstalledApp -ErrorAction SilentlyContinue) {
        $ffApp = Find-StudioInstalledApp -ProgramName "FFmpeg" -Keywords @("ffmpeg") -ExeFilter "ffmpeg.exe" -ExtraDirs @(
            (Join-Path $rootDir "bin"), (Join-Path $rootDir "runtime\ffmpeg")
        ) | Select-Object -First 1
    }
    $hasFfmpeg = ($null -ne $ffApp -and -not [string]::IsNullOrWhiteSpace($ffApp.ExePath) -and (Test-Path $ffApp.ExePath))

    $snap = if ($null -ne $global:StudioMixSnapshot) { $global:StudioMixSnapshot } else { $Session.MixSnapshot }
    $hasMidi  = ($null -ne $snap -and $snap.Tracks.Count -gt 0)
    $hasAudio = ($null -ne $snap -and [bool]$snap.HasAudio -and -not [string]::IsNullOrWhiteSpace($Session.AudioPath) -and (Test-Path -LiteralPath $Session.AudioPath))

    $rawDur = if ($null -ne $snap -and $snap.DurationSec -gt 0) { [double]$snap.DurationSec } else { 180.0 }
    $introTrim = if ($null -ne $snap) { [Math]::Max(0.0, ([double]$snap.FirstNoteRawSec + [double]$snap.SyncOffsetSec)) } else { 0.0 }

    $topNav = New-Object System.Windows.Forms.Panel
    $topNav.Dock = "Top"; $topNav.Height = 46; $topNav.BackColor = $t.Surface
    $topNav.Add_Paint({
        param($s, $e)
        $pen = New-Object System.Drawing.Pen($global:CurrentTheme.Border, 1)
        $e.Graphics.DrawLine($pen, 0, ($s.Height - 1), $s.Width, ($s.Height - 1)); $pen.Dispose()
    })

    $btnBack = New-StudioButton -Text (T "P5BackStudio") -Width 146 -Height 28 -Variant "SharpTile"
    $btnBack.Location = New-Object System.Drawing.Point(16, 9)
    $btnBack.Add_Click({ Navigate-StudioPage -TargetId "page4" })
    $topNav.Controls.Add($btnBack)

    $scrollHost = New-Object DoubleBufferedPanel
    $scrollHost.Dock = "Fill"; $scrollHost.BackColor = $t.BgMain

    $vScrollObj = New-StudioScrollBar -Orientation "Vertical" -Thickness 10
    $vScrollBar = $vScrollObj.Control
    $vScrollBar.Dock = "Right"
    $vScrollBar.Visible = $false

    $card = New-Object System.Windows.Forms.Panel
    $card.Size = New-Object System.Drawing.Size(748, 472); $card.BackColor = $t.Surface
    $card.Add_Paint({
        param($s, $e)
        $pen = New-Object System.Drawing.Pen($global:CurrentTheme.Border, 1)
        $e.Graphics.DrawRectangle($pen, 0, 0, ($s.Width - 1), ($s.Height - 1)); $pen.Dispose()
    })

    $lblTitle = New-Object System.Windows.Forms.Label
    $lblTitle.Text = (T "P5Title"); $lblTitle.Font = New-Object System.Drawing.Font("Segoe UI", 14.0, [System.Drawing.FontStyle]::Bold)
    $lblTitle.ForeColor = $t.TextPrimary; $lblTitle.AutoSize = $true; $lblTitle.Location = New-Object System.Drawing.Point(24, 16)

    $lblSub = New-Object System.Windows.Forms.Label
    $lblSub.Text = (T "P5Sub"); $lblSub.Font = New-Object System.Drawing.Font("Segoe UI", 8.8)
    $lblSub.ForeColor = $t.TextMuted; $lblSub.AutoSize = $true; $lblSub.Location = New-Object System.Drawing.Point(24, 43)

    $lblMode = New-Object System.Windows.Forms.Label
    $lblMode.Text = (T "P5MixModeLabel"); $lblMode.Font = New-Object System.Drawing.Font("Segoe UI", 8.8, [System.Drawing.FontStyle]::Bold)
    $lblMode.ForeColor = $t.TextPrimary; $lblMode.AutoSize = $true; $lblMode.Location = New-Object System.Drawing.Point(24, 74)

    $btnModeBoth  = New-StudioButton -Text (T "P5ModeBoth")      -Width 210 -Height 30 -Variant "SharpTile"
    $btnModeMidi  = New-StudioButton -Text (T "P5ModeMidiOnly")  -Width 195 -Height 30 -Variant "SharpTile"
    $btnModeAudio = New-StudioButton -Text (T "P5ModeAudioOnly") -Width 195 -Height 30 -Variant "SharpTile"
    $btnModeBoth.Location  = New-Object System.Drawing.Point(24, 96);  $btnModeBoth.Enabled  = ($hasMidi -and $hasAudio)
    $btnModeMidi.Location  = New-Object System.Drawing.Point(240, 96); $btnModeMidi.Enabled  = $hasMidi
    $btnModeAudio.Location = New-Object System.Drawing.Point(441, 96); $btnModeAudio.Enabled = $hasAudio

    $tglTrim = New-Object StudioModernToggle
    $tglTrim.Text = (T "P5TrimIntro") + (" ({0:0.00} s)" -f $introTrim)
    $tglTrim.Font = New-Object System.Drawing.Font("Segoe UI Emoji", 8.8)
    $tglTrim.ForeColor = $t.TextPrimary; $tglTrim.ActiveColor = $t.ToggleOn; $tglTrim.OffTrackColor = $t.ToggleOff; $tglTrim.KnobColor = $t.ToggleKnob
    $tglTrim.Bounds = New-Object System.Drawing.Rectangle(24, 134, 430, 26)
    $tglTrim.Checked = ($introTrim -gt 0.25); $tglTrim.Enabled = ($introTrim -gt 0.05)

    $txtSummary = New-Object System.Windows.Forms.TextBox
    $txtSummary.Multiline = $true; $txtSummary.ReadOnly = $true; $txtSummary.BorderStyle = "FixedSingle"
    $txtSummary.BackColor = $t.SurfaceAlt; $txtSummary.ForeColor = $t.TextPrimary
    $txtSummary.Font = New-Object System.Drawing.Font("Consolas", 8.2)
    $txtSummary.Bounds = New-Object System.Drawing.Rectangle(24, 162, 700, 62)

    if ($null -eq $snap) {
        $txtSummary.Text = (T "P5NoTracksWarn")
    } else {
        $activeCnt = @($snap.Tracks | Where-Object { $_.Enabled }).Count
        $mSpd = if ($snap.MasterSpeed -gt 0) { $snap.MasterSpeed } else { 100 }
        $lines = @(
            ("ENGINE: {0}  |  TRACKS: {1}/{2} ON  |  TEMPO: {3:0.#}%  |  SYNC: {4:+0.000;-0.000;0.000}s" -f [WinMidiSequencer]::ActiveEngineName, $activeCnt, $snap.Tracks.Count, $mSpd, $snap.SyncOffsetSec),
            ("MIX   : Audio {0}% / MIDI {1}% (Slider {2})  |  PAN: {3}  |  SPLIT EARS: {4}" -f $snap.AudioVolPct, $snap.MidiVolPct, $snap.MixValue, $snap.PanBalance, $snap.SplitEars)
        )
        $onNames = @($snap.Tracks | Where-Object { $_.Enabled } | ForEach-Object { "{0}({1:+0;-0;0})" -f $_.Name, $_.Vol })
        if ($onNames.Count -gt 0) { $lines += ("ACTIVE: " + ($onNames -join ", ")) }
        $txtSummary.Text = ($lines -join "`r`n")
    }

    $lblFmt = New-Object System.Windows.Forms.Label
    $lblFmt.Text = (T "P5FormatLabel"); $lblFmt.Font = New-Object System.Drawing.Font("Segoe UI", 8.8, [System.Drawing.FontStyle]::Bold)
    $lblFmt.ForeColor = $t.TextPrimary; $lblFmt.AutoSize = $true; $lblFmt.Location = New-Object System.Drawing.Point(24, 232)

    $btnWav16 = New-StudioButton -Text "WAV 16-bit" -Width 105 -Height 28 -Variant "SharpTile"
    $btnWav24 = New-StudioButton -Text "WAV 24-bit" -Width 105 -Height 28 -Variant "SharpTile"
    $btnMp3   = New-StudioButton -Text "MP3"        -Width 82  -Height 28 -Variant "SharpTile"
    $btnOgg   = New-StudioButton -Text "OGG"        -Width 82  -Height 28 -Variant "SharpTile"
    $btnWav16.Location = New-Object System.Drawing.Point(24, 252)
    $btnWav24.Location = New-Object System.Drawing.Point(135, 252)
    $btnMp3.Location   = New-Object System.Drawing.Point(246, 252); $btnMp3.Enabled = $hasFfmpeg
    $btnOgg.Location   = New-Object System.Drawing.Point(334, 252); $btnOgg.Enabled = $hasFfmpeg

    $cmbPreset = New-Object StudioModernCombo
    $cmbPreset.Font = New-Object System.Drawing.Font("Segoe UI Emoji", 8.8)
    $cmbPreset.SurfaceColor = $t.InputBg; $cmbPreset.BorderColor = $t.InputBorder; $cmbPreset.AccentColor = $t.AccentRed; $cmbPreset.ForeColor = $t.InputText
    $cmbPreset.Bounds = New-Object System.Drawing.Rectangle(426, 253, 298, 26)
    [void]$cmbPreset.Items.Add((T "P5PresetCd"))
    [void]$cmbPreset.Items.Add((T "P5PresetMaster"))
    if ($hasFfmpeg) {
        [void]$cmbPreset.Items.Add((T "P5PresetHigh"))
        [void]$cmbPreset.Items.Add((T "P5PresetStd"))
        [void]$cmbPreset.Items.Add((T "P5PresetCompact"))
    }
    $cmbPreset.SelectedIndex = 0

    $lblBr = New-Object System.Windows.Forms.Label
    $lblBr.Text = (T "P5BitrateLabel"); $lblBr.Font = New-Object System.Drawing.Font("Segoe UI", 8.3)
    $lblBr.ForeColor = $t.TextMuted; $lblBr.AutoSize = $true; $lblBr.Location = New-Object System.Drawing.Point(24, 288)
    $inpBrObj = New-StudioModernInput -X 24 -Y 306 -Width 122 -Height 28 -Text "1411" -ReadOnly $true
    $txtBr = $inpBrObj.TextBox; $txtBr.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold)

    $lblSr = New-Object System.Windows.Forms.Label
    $lblSr.Text = (T "P5SampleRateLabel"); $lblSr.Font = New-Object System.Drawing.Font("Segoe UI", 8.3)
    $lblSr.ForeColor = $t.TextMuted; $lblSr.AutoSize = $true; $lblSr.Location = New-Object System.Drawing.Point(158, 288)
    $cmbSr = New-Object StudioModernCombo
    $cmbSr.Font = New-Object System.Drawing.Font("Consolas", 9.0)
    $cmbSr.SurfaceColor = $t.InputBg; $cmbSr.BorderColor = $t.InputBorder; $cmbSr.AccentColor = $t.AccentRed; $cmbSr.ForeColor = $t.InputText
    $cmbSr.Bounds = New-Object System.Drawing.Rectangle(158, 306, 122, 28)
    [void]$cmbSr.Items.Add("44100 Hz"); [void]$cmbSr.Items.Add("48000 Hz"); $cmbSr.SelectedIndex = 0

    $lblTargetMb = New-Object System.Windows.Forms.Label
    $lblTargetMb.Text = (T "P5TargetSizeLabel"); $lblTargetMb.Font = New-Object System.Drawing.Font("Segoe UI", 8.3)
    $lblTargetMb.ForeColor = $t.TextMuted; $lblTargetMb.AutoSize = $true; $lblTargetMb.Location = New-Object System.Drawing.Point(292, 288)
    $inpMbObj = New-StudioModernInput -X 292 -Y 306 -Width 122 -Height 28 -Text "10.00"
    $txtTargetMb = $inpMbObj.TextBox; $txtTargetMb.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold)

    $estBox = New-Object System.Windows.Forms.Panel
    $estBox.Bounds = New-Object System.Drawing.Rectangle(426, 290, 298, 44); $estBox.BackColor = $t.SurfaceAlt
    $lblEstValue = New-Object System.Windows.Forms.Label
    $lblEstValue.Text = "~ 0.00 MB"; $lblEstValue.Font = New-Object System.Drawing.Font("Consolas", 10.5, [System.Drawing.FontStyle]::Bold)
    $lblEstValue.ForeColor = $t.AccentRed; $lblEstValue.Bounds = New-Object System.Drawing.Rectangle(10, 12, 280, 22)
    $estBox.Controls.Add($lblEstValue)

    $lblOut = New-Object System.Windows.Forms.Label
$lblOut.Text = (T "P5OutFileLabel"); $lblOut.Font = New-Object System.Drawing.Font("Segoe UI", 8.5, [System.Drawing.FontStyle]::Bold)
$lblOut.ForeColor = $t.TextPrimary; $lblOut.AutoSize = $true; $lblOut.Location = New-Object System.Drawing.Point(24, 344)
$baseName = if (-not [string]::IsNullOrWhiteSpace($Session.MidiPath)) { [System.IO.Path]::GetFileNameWithoutExtension($Session.MidiPath) + "_mix" } elseif (-not [string]::IsNullOrWhiteSpace($Session.AudioPath)) { [System.IO.Path]::GetFileNameWithoutExtension($Session.AudioPath) + "_mix" } else { "MuScriptor_Mix" }
$defDir = if (-not [string]::IsNullOrWhiteSpace($Session.MidiPath)) { Split-Path $Session.MidiPath -Parent } else { [Environment]::GetFolderPath("MyMusic") }
$inpOutObj = New-StudioModernInput -X 24 -Y 364 -Width 576 -Height 30 -Text (Join-Path $defDir "$baseName.wav")
$txtOutPath = $inpOutObj.TextBox; $txtOutPath.Font = New-Object System.Drawing.Font("Consolas", 8.8)
$btnBrowse = New-StudioButton -Text (T "P5BtnBrowse") -Width 116 -Height 32 -Variant "SharpTile"
$btnBrowse.Location = New-Object System.Drawing.Point(608, 364)
$lblCodecStatus = New-Object System.Windows.Forms.Label
$lblCodecStatus.Text = if ($hasFfmpeg) { "✓ " + (T "P5FfmpegOk") } else { "ℹ " + (T "P5FfmpegMissing") }
$lblCodecStatus.Font = New-Object System.Drawing.Font("Segoe UI", 8.2)
$lblCodecStatus.ForeColor = if ($hasFfmpeg) { $t.BarAudio } else { $t.TextMuted }
$lblCodecStatus.Bounds = New-Object System.Drawing.Rectangle(24, 400, 700, 18)
$btnRender = New-StudioButton -Text (T "P5BtnRender") -Width 700 -Height 36 -Primary -Variant "Chamfer"
$btnRender.Font = New-Object System.Drawing.Font("Segoe UI Emoji", 9.5, [System.Drawing.FontStyle]::Bold)
$btnRender.Location = New-Object System.Drawing.Point(24, 422)
$lblRenderStatus = New-Object System.Windows.Forms.TextBox
$lblRenderStatus.Multiline = $true; $lblRenderStatus.ReadOnly = $true; $lblRenderStatus.BorderStyle = "None"
$lblRenderStatus.BackColor = $t.Surface; $lblRenderStatus.ForeColor = $t.TextMuted
$lblRenderStatus.Font = New-Object System.Drawing.Font("Consolas", 8.3)
$lblRenderStatus.Text = (T "P5EngineReady")
$lblRenderStatus.Bounds = New-Object System.Drawing.Rectangle(24, 460, 700, 34)
$lblRenderStatus.Bounds = New-Object System.Drawing.Rectangle(24, 476, 700, 18)

$progBg = New-Object DoubleBufferedPanel
$progBg.Bounds = New-Object System.Drawing.Rectangle(24, 464, 700, 8)
$progBg.BackColor = $t.SurfaceAlt
$progBg.Tag = 0
$progBg.Add_Paint({
    param($s, $e)
    $th = $global:CurrentTheme
    $pct = 0
    if ($null -ne $s.Tag) { $pct = [Math]::Max(0, [Math]::Min(100, [System.Convert]::ToInt32($s.Tag))) }
    if ($pct -gt 0) {
        $wFill = [int][Math]::Round(($s.Width * $pct) / 100.0)
        $fillCol = if ($pct -ge 100) {
            if ($th.BarAudio -and $th.BarAudio.A -gt 0) { $th.BarAudio } else { [System.Drawing.Color]::FromArgb(34, 197, 94) }
        } else {
            $th.AccentRed
        }
        $br = New-Object System.Drawing.SolidBrush($fillCol)
        $e.Graphics.FillRectangle($br, 0, 0, $wFill, $s.Height)
        $br.Dispose()
    }
})

$conHost = New-Object DoubleBufferedPanel
$conHost.Bounds = New-Object System.Drawing.Rectangle(24, 498, 700, 116)
$conHost.BackColor = $t.SurfaceAlt
$conHost.Padding = New-Object System.Windows.Forms.Padding(1)
$conHost.Add_Paint({
    param($s, $e)
    $pen = New-Object System.Drawing.Pen($global:CurrentTheme.Border, 1)
    $e.Graphics.DrawRectangle($pen, 0, 0, ($s.Width - 1), ($s.Height - 1))
    $pen.Dispose()
})
$consoleObj = New-StudioConsole
$rtb = $consoleObj.Control
$rtb.ScrollBars = [System.Windows.Forms.RichTextBoxScrollBars]::None
$rtb.DetectUrls = $true
$rtb.Add_LinkClicked({
    param($s, $e)
    try {
        $uriObj = [System.Uri]::new($e.LinkText)
        $localFile = $uriObj.LocalPath
        if (Test-Path $localFile) {
            Start-Process "explorer.exe" -ArgumentList "/select,`"$localFile`""
        }
    } catch {}
})
$rtb.BackColor = $t.SurfaceAlt
$rtb.Font = New-Object System.Drawing.Font("Consolas", 8.2)

$conSbObj = New-StudioScrollBar -Orientation "Vertical" -Thickness 8
$conSb = $conSbObj.Control
$conSb.Dock = "Right"

$conHost.Controls.Add($rtb)
$conHost.Controls.Add($conSb)

$syncConScroll = {
    $totLines = [Math]::Max(1, $rtb.Lines.Count)
    $visLines = [Math]::Max(1, [int]($rtb.ClientSize.Height / 14))
    $maxTop = [Math]::Max(1, ($totLines - $visLines))
    $topChar = $rtb.GetCharIndexFromPosition([System.Drawing.Point]::new(2, 2))
    $curTop = $rtb.GetLineFromCharIndex($topChar)
    $conSbObj.State.LargeChange = $visLines
    & $conSbObj.SetRange $maxTop ([Math]::Min($maxTop, $curTop))
}.GetNewClosure()

$conSbObj.State.OnScroll = {
    param($b, $ev)
    $targetLine = [Math]::Max(0, [Math]::Min([Math]::Max(0, $rtb.Lines.Count - 1), [int]$ev.NewValue))
    $charIdx = $rtb.GetFirstCharIndexFromLine($targetLine)
    if ($charIdx -ge 0) {
        $rtb.SelectionStart = $charIdx
        $rtb.ScrollToCaret()
    }
}.GetNewClosure()

$rtb.Add_TextChanged($syncConScroll)
$rtb.Add_MouseWheel({
    param($s, $e)
    $step = if ($e.Delta -lt 0) { 2 } else { -2 }
    $nv = [Math]::Max(0, [Math]::Min($conSbObj.State.Maximum, ($conSbObj.State.Value + $step)))
    & $conSbObj.SetRange $conSbObj.State.Maximum $nv
    & $conSbObj.State.OnScroll $conSb @{ NewValue = $nv }
}.GetNewClosure())

& $consoleObj.Append ("[READY] " + (T "P5EngineReady"))
$card.Height = 626
$global:P5ProgBar = $progBg
$global:P5Status  = $lblRenderStatus
$global:P5Console = $consoleObj
$ui = @{
Format = "WAV"; BitDepth = 16; SampleRate = 44100; BitrateKbps = 192
MixMode = if ($hasMidi -and $hasAudio) { "Both" } elseif ($hasAudio) { "AudioOnly" } else { "MidiOnly" }
Syncing = $false; RawDur = $rawDur; IntroTrim = $introTrim; HasFfmpeg = $hasFfmpeg
ScrollHost = $scrollHost; Card = $card; TglTrim = $tglTrim; CmbSr = $cmbSr; CmbPreset = $cmbPreset
TxtBr = $txtBr; TxtMb = $txtTargetMb; TxtOut = $txtOutPath; LblEst = $lblEstValue; LblStatus = $lblRenderStatus; ProgBar = $progBg; Console = $consoleObj; BtnRender = $btnRender; FfmpegExe = $ffmpegExe; Snap = $snap; SessionRef = $Session
BtnModeBoth = $btnModeBoth; BtnModeMidi = $btnModeMidi; BtnModeAudio = $btnModeAudio
BtnWav16 = $btnWav16; BtnWav24 = $btnWav24; BtnMp3 = $btnMp3; BtnOgg = $btnOgg
}
$ui.VScroll = $vScrollObj
    $ui.VScrollBar = $vScrollBar

    $ui.LayoutCard = {
        $sh = $ui.ScrollHost; $cd = $ui.Card; $vs = $ui.VScroll; $vsBar = $ui.VScrollBar
        $needScroll = ($cd.Height + 16) -gt $sh.ClientSize.Height
        $vsBar.Visible = $needScroll
        $usableW = $sh.ClientSize.Width - $(if ($needScroll) { $vsBar.Width } else { 0 })
        $cx = [Math]::Max(8, [int](($usableW - $cd.Width) / 2))

        if ($needScroll) {
            $maxOff = [Math]::Max(1, (($cd.Height + 16) - $sh.ClientSize.Height))
            $vs.State.LargeChange = [Math]::Max(20, [int]($sh.ClientSize.Height * 0.25))
            & $vs.SetRange $maxOff $vs.State.Value
            $cy = 8 - $vs.State.Value
        } else {
            $vs.State.Value = 0
            $cy = [Math]::Max(8, [int](($sh.ClientSize.Height - $cd.Height) / 2))
        }
        $cd.Location = New-Object System.Drawing.Point($cx, $cy)
    }.GetNewClosure()
$ui.StylePill = {
param($btn, [bool]$active)
$th = $global:CurrentTheme
if ($active) {
$btn.FillColor = $th.BtnPrimaryBg; $btn.HoverColor = $th.BtnPrimaryHover; $btn.ForeColor = $th.BtnPrimaryText; $btn.BorderSize = 0
} else {
$btn.FillColor = $th.BtnBg; $btn.HoverColor = $th.BtnHover; $btn.ForeColor = $th.BtnText; $btn.BorderColor = $th.BtnBorder; $btn.BorderSize = 1
}
$btn.Invalidate()
}
$ui.SetMixMode = {
param([string]$m)
$ui.MixMode = $m
& $ui.StylePill $ui.BtnModeBoth  ($m -eq "Both")
& $ui.StylePill $ui.BtnModeMidi  ($m -eq "MidiOnly")
& $ui.StylePill $ui.BtnModeAudio ($m -eq "AudioOnly")
}.GetNewClosure()
$ui.GetDur = {
$d = $ui.RawDur
if ($ui.TglTrim.Checked -and $ui.IntroTrim -gt 0.0) { $d = [Math]::Max(1.0, ($ui.RawDur - $ui.IntroTrim)) }
return $d
}.GetNewClosure()
$ui.RecalcFromParams = {
if ($ui.Syncing) { return }
$ui.Syncing = $true
try {
$dur = & $ui.GetDur
$sr  = if ($ui.CmbSr.SelectedIndex -eq 1) { 48000 } else { 44100 }
$ui.SampleRate = $sr
if ($ui.Format -eq "WAV") {
$kbps = [int][Math]::Round(($sr * 2 * $ui.BitDepth) / 1000.0)
$ui.TxtBr.Text = "$kbps"
$bytes = $dur * $sr * 2 * ($ui.BitDepth / 8.0) + 44
} else {
$parsed = 192
[void][int]::TryParse($ui.TxtBr.Text.Trim(), [ref]$parsed)
$kbps = [Math]::Max(64, [Math]::Min(320, $parsed))
$ui.BitrateKbps = $kbps
$bytes = ($kbps * 1000.0 / 8.0) * $dur
}
$mb = [Math]::Max(0.05, [Math]::Round(($bytes / 1048576.0), 2))
$ui.TxtMb.Text = $mb.ToString("0.00", [System.Globalization.CultureInfo]::InvariantCulture)
$mm = [int][Math]::Floor($dur / 60); $ss = [int]($dur % 60)
$ui.LblEst.Text = ("~ {0:0.00} MB ({1} kbps • {2}:{3:D2})" -f $mb, $kbps, $mm, $ss)
} finally {
$ui.Syncing = $false
}
}.GetNewClosure()
$ui.SetFormat = {
param([string]$Fmt, [int]$Depth = 16, [bool]$SkipRecalc = $false)
$ui.Format = $Fmt; $ui.BitDepth = $Depth
& $ui.StylePill $ui.BtnWav16 ($Fmt -eq "WAV" -and $Depth -eq 16)
& $ui.StylePill $ui.BtnWav24 ($Fmt -eq "WAV" -and $Depth -eq 24)
& $ui.StylePill $ui.BtnMp3   ($Fmt -eq "MP3")
& $ui.StylePill $ui.BtnOgg   ($Fmt -eq "OGG")
$ui.TxtBr.ReadOnly = ($Fmt -eq "WAV")
$curBr = 192; [void][int]::TryParse($ui.TxtBr.Text.Trim(), [ref]$curBr)
if ($Fmt -ne "WAV" -and $curBr -gt 320) { $ui.TxtBr.Text = "192" }
$ui.TxtOut.Text = [System.IO.Path]::ChangeExtension($ui.TxtOut.Text, "." + $Fmt.ToLowerInvariant())
if (-not $SkipRecalc) { & $ui.RecalcFromParams }
}.GetNewClosure()
$ui.RecalcFromTargetMb = {
if ($ui.Syncing) { return }
$rawVal = $ui.TxtMb.Text.Trim().Replace(',', '.')
$mbVal = 0.0
if (-not [double]::TryParse($rawVal, [System.Globalization.NumberStyles]::Float, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$mbVal) -or $mbVal -le 0.05) { return }
$ui.Syncing = $true
try {
$dur = & $ui.GetDur
$reqKbps = [int][Math]::Round(($mbVal * 1048576.0 * 8.0) / ($dur * 1000.0))
if ($ui.Format -eq "WAV" -and $ui.HasFfmpeg) { & $ui.SetFormat "MP3" 16 $true }
if ($ui.Format -ne "WAV") {
$clamped = [Math]::Max(64, [Math]::Min(320, $reqKbps))
$ui.TxtBr.Text = "$clamped"
$mm = [int][Math]::Floor($dur / 60); $ss = [int]($dur % 60)
$ui.LblEst.Text = ("~ {0:0.00} MB ({1} kbps • {2}:{3:D2})" -f $mbVal, $clamped, $mm, $ss)
}
} finally {
$ui.Syncing = $false
}
}.GetNewClosure()
$btnModeBoth.Add_Click({  & $ui.SetMixMode "Both" }.GetNewClosure())
$btnModeMidi.Add_Click({  & $ui.SetMixMode "MidiOnly" }.GetNewClosure())
$btnModeAudio.Add_Click({ & $ui.SetMixMode "AudioOnly" }.GetNewClosure())
$btnWav16.Add_Click({ & $ui.SetFormat "WAV" 16 }.GetNewClosure())
$btnWav24.Add_Click({ & $ui.SetFormat "WAV" 24 }.GetNewClosure())
$btnMp3.Add_Click({   & $ui.SetFormat "MP3" 16 }.GetNewClosure())
$btnOgg.Add_Click({   & $ui.SetFormat "OGG" 16 }.GetNewClosure())
$cmbPreset.Add_SelectedIndexChanged({
switch ($ui.CmbPreset.SelectedIndex) {
0 { $ui.CmbSr.SelectedIndex = 0; & $ui.SetFormat "WAV" 16 }
1 { $ui.CmbSr.SelectedIndex = 1; & $ui.SetFormat "WAV" 24 }
2 { $ui.TxtBr.Text = "320"; & $ui.SetFormat "MP3" 16 }
3 { $ui.TxtBr.Text = "192"; & $ui.SetFormat "MP3" 16 }
4 { $ui.TxtBr.Text = "128"; & $ui.SetFormat "MP3" 16 }
}
}.GetNewClosure())
$btnBrowse.Add_Click({
$sfd = New-Object System.Windows.Forms.SaveFileDialog
$ext = $ui.Format.ToLowerInvariant()
$sfd.Filter = "$($ui.Format) Audio (.$ext)|.$ext"
$sfd.FileName = [System.IO.Path]::GetFileName($ui.TxtOut.Text)
if ($sfd.ShowDialog() -eq "OK") { $ui.TxtOut.Text = $sfd.FileName }
}.GetNewClosure())
$txtBr.Add_Leave($ui.RecalcFromParams)
$txtTargetMb.Add_Leave($ui.RecalcFromTargetMb)
$cmbSr.Add_SelectedIndexChanged($ui.RecalcFromParams)
$tglTrim.add_CheckedChanged($ui.RecalcFromParams)
$scrollHost.Add_Resize($ui.LayoutCard)
    $vScrollObj.State.OnScroll = {
        param($b, $ev)
        $sh = $ui.ScrollHost; $cd = $ui.Card
        $usableW = $sh.ClientSize.Width - $(if ($ui.VScrollBar.Visible) { $ui.VScrollBar.Width } else { 0 })
        $cx = [Math]::Max(8, [int](($usableW - $cd.Width) / 2))
        $cd.Location = New-Object System.Drawing.Point($cx, (8 - [int]$ev.NewValue))
    }.GetNewClosure()

    $onWheelScroll = {
        param($s, $e)
        if (-not $ui.VScrollBar.Visible) { return }
        $step = if ($e.Delta -lt 0) { 36 } else { -36 }
        $newV = [Math]::Max(0, [Math]::Min($ui.VScroll.State.Maximum, ($ui.VScroll.State.Value + $step)))
        & $ui.VScroll.SetRange $ui.VScroll.State.Maximum $newV
        & $ui.VScroll.State.OnScroll $ui.VScrollBar @{ NewValue = $newV }
    }.GetNewClosure()
    $scrollHost.Add_MouseWheel($onWheelScroll)
    $card.Add_MouseWheel($onWheelScroll)
$btnRender.Add_Click({
        $sn = $ui.Snap
        if ($null -eq $sn) {
            $global:P5Status.ForeColor = $global:CurrentTheme.AccentRed
            $global:P5Status.Text = (T "P5NoTracksWarn")
            return
        }
        $outPath = $ui.TxtOut.Text.Trim()
        if ([string]::IsNullOrWhiteSpace($outPath)) { return }

        $fmt = $ui.Format
        if (($fmt -eq "MP3" -or $fmt -eq "OGG") -and -not $ui.HasFfmpeg) {
            $fmt = "WAV"
            $outPath = [System.IO.Path]::ChangeExtension($outPath, ".wav")
            $ui.TxtOut.Text = $outPath
        }

        $ui.BtnRender.Enabled = $false
        $global:P5Status.ForeColor = $global:CurrentTheme.TextPrimary
        $global:P5Status.Text = (T "P5StatusRendering")
        [System.Windows.Forms.Application]::DoEvents()

        try {
            $trimSec = if ($ui.TglTrim.Checked -and $ui.IntroTrim -gt 0.0) { [double]$ui.IntroTrim } else { 0.0 }
            $sr      = [int]$ui.SampleRate
            $depth   = if ($fmt -eq "WAV") { [int]$ui.BitDepth } else { 16 }
            $wavTarget = if ($fmt -eq "WAV") { $outPath } else { [System.IO.Path]::Combine([System.IO.Path]::GetTempPath(), ("muscriptor_mix_{0}.wav" -f [Guid]::NewGuid().ToString("N"))) }

            $env5 = Find-StudioEnvironment; [WinMfAudioDecoder]::PythonPath = [string]$env5.PythonExe; [WinMfAudioDecoder]::FfmpegPath = [string]$ui.FfmpegExe; $res = [WinMidiSequencer]::RenderMixToFile(
                $wavTarget,
                [string]$ui.SessionRef.AudioPath,
                [string]$ui.MixMode,
                $sr,
                $depth,
                $trimSec,
                [double]$sn.DurationSec,
                [double]$sn.SyncOffsetSec,
                [int]$sn.AudioVolPct,
                [int]$sn.MidiVolPct,
                [int]$sn.PanBalance,
                [bool]$sn.SplitEars,
                ([System.Action[int, string]]{
                    param([int]$pct, [string]$line)
                    $global:P5ProgBar.Tag = $pct
                    $global:P5ProgBar.Invalidate()
                    $global:P5ProgBar.Update()
                    $global:P5Status.Text = $line
                    $global:P5Status.Update()
                    & $global:P5Console.Append $line
                    $global:P5Console.Control.Update()
                }.GetNewClosure())
            )

            if ($res -ne "OK") {
                $global:P5Status.ForeColor = $global:CurrentTheme.AccentRed
                $global:P5Status.Text = (T "P5StatusErr") + " " + $res
                return
            }

            if ($fmt -ne "WAV" -and $ui.HasFfmpeg) {
                $global:P5Status.Text = (T "P5StatusEncoding")
                [System.Windows.Forms.Application]::DoEvents()

                $kbps = 192
                [void][int]::TryParse($ui.TxtBr.Text.Trim(), [ref]$kbps)
                $kbps = [Math]::Max(64, [Math]::Min(320, $kbps))

                $outDir = Split-Path $outPath -Parent
                if ($outDir -and -not (Test-Path $outDir)) { New-Item -ItemType Directory -Path $outDir -Force | Out-Null }

                $codecArgs = if ($fmt -eq "OGG") { "-c:a libvorbis -b:a ${kbps}k" } else { "-c:a libmp3lame -b:a ${kbps}k" }
                $psi = New-Object System.Diagnostics.ProcessStartInfo
                $psi.FileName = $ui.FfmpegExe
                $psi.Arguments = "-y -i `"$wavTarget`" $codecArgs `"$outPath`""
                $psi.UseShellExecute = $false
                $psi.CreateNoWindow = $true
                $proc = [System.Diagnostics.Process]::Start($psi)
                $proc.WaitForExit()
                if (Test-Path $wavTarget) { Remove-Item $wavTarget -Force -ErrorAction SilentlyContinue }

                if ($proc.ExitCode -ne 0 -or -not (Test-Path $outPath)) {
                    $global:P5Status.ForeColor = $global:CurrentTheme.AccentRed
                    $global:P5Status.Text = (T "P5StatusErr") + " FFmpeg exit code $($proc.ExitCode)"
                    return
                }
            }

                        if (Test-Path $outPath) {
                $fi = Get-Item $outPath
                $realMb = [Math]::Round(($fi.Length / 1048576.0), 2)
                $global:P5ProgBar.Tag = 100
                $global:P5ProgBar.Invalidate()
                $global:P5ProgBar.Update()
                $global:P5Status.ForeColor = $global:CurrentTheme.BarAudio
                $global:P5Status.Text = ("{0} {1} ({2:0.00} MB)" -f (T "P5StatusDone"), $fi.Name, $realMb)
                $fileUri = ([System.Uri]::new($fi.FullName)).AbsoluteUri
                & $global:P5Console.Append ("[DONE]   " + $global:P5Status.Text)
                & $global:P5Console.Append ("         -> " + $fileUri)
            } else {
                $global:P5Status.ForeColor = $global:CurrentTheme.AccentRed
                $global:P5Status.Text = (T "P5StatusErr") + " Файл не создан: $outPath"
            }
        } catch {
            $errMsg = $_.Exception.Message
            $global:P5Status.ForeColor = $global:CurrentTheme.AccentRed
            $global:P5Status.Text = (T "P5StatusErr") + " " + $errMsg
        } finally {
            $ui.BtnRender.Enabled = $true
        }
    }.GetNewClosure())

    $card.Controls.AddRange(@(
        $lblTitle, $lblSub, $lblMode, $btnModeBoth, $btnModeMidi, $btnModeAudio, $tglTrim, $txtSummary,
        $lblFmt, $btnWav16, $btnWav24, $btnMp3, $btnOgg, $cmbPreset,
        $lblBr, $inpBrObj.Box, $lblSr, $cmbSr, $lblTargetMb, $inpMbObj.Box, $estBox,
        $lblOut, $inpOutObj.Box, $btnBrowse, $lblCodecStatus, $btnRender, $progBg, $lblRenderStatus, $conHost
    ))
    $scrollHost.Controls.Add($card)
    $scrollHost.Controls.Add($vScrollBar)
    $Container.Controls.Add($scrollHost)
    $Container.Controls.Add($topNav)
    $topNav.SendToBack()

    & $ui.SetMixMode $ui.MixMode
    & $ui.SetFormat "WAV" 16 $true
    & $ui.LayoutCard
    & $ui.RecalcFromParams
}
Register-StudioPage -PageId "page2" -Builder {
    param($HostPanel, $Theme, $Session)

    $t = $global:CurrentTheme

    if (-not $Session.ContainsKey("EnvChecked") -or -not $Session.EnvChecked) {
        $Session.EnvInfo    = Find-StudioEnvironment
        $Session.EnvChecked = $true
    }

    if (-not $Session.ContainsKey("AudioPath"))   { $Session.AudioPath = "" }
    if (-not $Session.ContainsKey("MidiOutPath")) { $Session.MidiOutPath = "" }
    if (-not $Session.ContainsKey("Preset"))      { $Session.Preset = "balanced" }
    if (-not $Session.ContainsKey("Instruments")) { $Session.Instruments = @() }

    $infIniPath = Join-Path $script:CfgDir "deps.ini"
    $infSec = Read-SingleIniSection -FilePath $infIniPath -TargetSection "Inference"
    if (-not $Session.ContainsKey("DeviceMode")) {
        $Session.DeviceMode = if ($infSec.Device -and $infSec.Device -match '^(auto|cpu|cuda)$') { $infSec.Device.ToLower() } else { "auto" }
    }
    if (-not $Session.ContainsKey("DtypeMode")) {
        $Session.DtypeMode = if ($infSec.Dtype -and $infSec.Dtype -match '^(float32|float16)$') { $infSec.Dtype.ToLower() } else { "float32" }
    }
    if (-not $Session.ContainsKey("CfgCoef")) {
        $Session.CfgCoef = if ($infSec.CfgCoef -and $infSec.CfgCoef -match '^(1\.0|2\.0)$') { $infSec.CfgCoef } else { "1.0" }
    }
    if (-not $Session.ContainsKey("QuantizeNotes")) {
        $Session.QuantizeNotes = if ($infSec.Quantize -and $infSec.Quantize -match '^(true|1|false|0)$') { ($infSec.Quantize -match '^(true|1)$') } else { $false }
    }

    $saveInferenceCfg = {
        try {
            $rawIni = [System.IO.File]::ReadAllText($infIniPath, [System.Text.Encoding]::UTF8)
            $secBlock = "[Inference]`r`nDevice=$($Session.DeviceMode)`r`nDtype=$($Session.DtypeMode)`r`nCfgCoef=$($Session.CfgCoef)`r`nQuantize=$(if ($Session.QuantizeNotes) { 'true' } else { 'false' })"
            if ($rawIni -match '(?ms)^\[Inference\].*?(?=^\[|\z)') {
                $rawIni = [System.Text.RegularExpressions.Regex]::Replace($rawIni, '(?ms)^\[Inference\].*?(?=^\[|\z)', ($secBlock + "`r`n`r`n"))
            } else {
                $rawIni = $rawIni.TrimEnd() + "`r`n`r`n" + $secBlock + "`r`n"
            }
            [System.IO.File]::WriteAllText($infIniPath, $rawIni, [System.Text.UTF8Encoding]::new($true))
        } catch {}
    }.GetNewClosure()

    $root = New-Object System.Windows.Forms.Panel
    $root.Dock = "Fill"
    $root.BackColor = $t.BgMain

    $topNav = New-Object System.Windows.Forms.Panel
    $topNav.Dock = "Top"
    $topNav.Height = 46
    $topNav.BackColor = $t.Surface
    $topNav.Add_Paint({
        param($s, $e)
        $pen = New-Object System.Drawing.Pen($global:CurrentTheme.Border, 1)
        $e.Graphics.DrawLine($pen, 0, ($s.Height - 1), $s.Width, ($s.Height - 1))
        $pen.Dispose()
    })

    $btnBack = New-StudioButton -Text (T "BtnHome") -Width 100 -Height 28
    $btnBack.Location = New-Object System.Drawing.Point(16, 9)
    $btnBack.Add_Click({ Navigate-StudioPage -TargetId "page1" })
    $topNav.Controls.Add($btnBack)

    $scrollHost = New-Object System.Windows.Forms.Panel
    $scrollHost.Dock = "Fill"
    $scrollHost.BackColor = $t.BgMain

    $vSbObj = New-StudioScrollBar -Orientation "Vertical" -Thickness 10
    $vScrollBar = $vSbObj.Control
    $vScrollBar.Dock = "Right"
    $vScrollBar.Visible = $false
    $scrollHost.Controls.Add($vScrollBar)

    $cardW = 660
    $card = New-Object System.Windows.Forms.Panel
    $card.Size = New-Object System.Drawing.Size($cardW, 368)
    $card.BackColor = $t.Surface
    $card.Add_Paint({
        param($s, $e)
        $pen = New-Object System.Drawing.Pen($global:CurrentTheme.Border, 1)
        $e.Graphics.DrawRectangle($pen, 0, 0, ($s.Width - 1), ($s.Height - 1))
        $pen.Dispose()
    })

    $layoutCard = {
        $usableW = $scrollHost.ClientSize.Width - $(if ($vScrollBar.Visible) { $vScrollBar.Width } else { 0 })
        $cx = [Math]::Max(16, [int](($usableW - $cardW) / 2))
        $visH = $scrollHost.ClientSize.Height
        $totalH = $card.Height + 32
        $maxOff = [Math]::Max(0, ($totalH - $visH))
        $vScrollBar.Visible = ($maxOff -gt 0)
        if ($maxOff -gt 0) {
            $vSbObj.State.LargeChange = [Math]::Max(20, $visH)
            $curOff = [Math]::Min($maxOff, [int]$vSbObj.State.Value)
            & $vSbObj.SetRange $maxOff $curOff
            $card.Location = New-Object System.Drawing.Point($cx, (16 - $curOff))
        } else {
            & $vSbObj.SetRange 0 0
            $cy = [Math]::Max(16, [int](($visH - $card.Height) / 2))
            $card.Location = New-Object System.Drawing.Point($cx, $cy)
        }
    }.GetNewClosure()

    $vSbObj.State.OnScroll = {
        param($s, $e)
        $usableW = $scrollHost.ClientSize.Width - $(if ($vScrollBar.Visible) { $vScrollBar.Width } else { 0 })
        $cx = [Math]::Max(16, [int](($usableW - $cardW) / 2))
        $card.Location = New-Object System.Drawing.Point($cx, (16 - [int]$e.NewValue))
    }.GetNewClosure()

    $onP2Wheel = {
        param($s, $e)
        if (-not $vScrollBar.Visible) { return }
        $step = if ($e.Delta -lt 0) { 42 } else { -42 }
        $newV = [Math]::Max(0, [Math]::Min([int]$vSbObj.State.Maximum, ([int]$vSbObj.State.Value + $step)))
        & $vSbObj.SetRange ([int]$vSbObj.State.Maximum) $newV
        & $vSbObj.State.OnScroll $vScrollBar @{ NewValue = $newV }
    }.GetNewClosure()

    $scrollHost.Add_Resize($layoutCard)
    $scrollHost.Add_MouseWheel($onP2Wheel)
    $card.Add_MouseWheel($onP2Wheel)

    $lblTitle = New-Object System.Windows.Forms.Label
    $lblTitle.Text = (T "P2Title")
    $lblTitle.Font = New-Object System.Drawing.Font("Segoe UI", 14.5, [System.Drawing.FontStyle]::Bold)
    $lblTitle.ForeColor = $t.TextPrimary
    $lblTitle.AutoSize = $true
    $lblTitle.Location = New-Object System.Drawing.Point(26, 20)

    $lblSub = New-Object System.Windows.Forms.Label
    $lblSub.Text = (T "P2Sub")
    $lblSub.Font = New-Object System.Drawing.Font("Segoe UI", 9)
    $lblSub.ForeColor = $t.TextMuted
    $lblSub.AutoSize = $true
    $lblSub.Location = New-Object System.Drawing.Point(26, 48)

    # 1. Выбор аудиофайла
    $lblAudio = New-Object System.Windows.Forms.Label
    $lblAudio.Text = (T "P2AudioLabel")
    $lblAudio.Font = New-Object System.Drawing.Font("Segoe UI", 9, [System.Drawing.FontStyle]::Bold)
    $lblAudio.ForeColor = $t.TextPrimary
    $lblAudio.AutoSize = $true
    $lblAudio.Location = New-Object System.Drawing.Point(26, 82)

    $initAud = if ($Session.AudioPath) { $Session.AudioPath } else { (T "P2NoFile") }
    $inpAudioObj = New-StudioModernInput -X 26 -Y 104 -Width 484 -Height 32 -Text $initAud -ReadOnly $true
    $txtAudio    = $inpAudioObj.TextBox

    $btnBrowseAudio = New-StudioButton -Text (T "P2BtnBrowse") -Width 116 -Height 32
    $btnBrowseAudio.Location = New-Object System.Drawing.Point(518, 104)

    # 2. Путь сохранения MIDI
    $lblOut = New-Object System.Windows.Forms.Label
    $lblOut.Text = (T "P2OutLabel")
    $lblOut.Font = New-Object System.Drawing.Font("Segoe UI", 9, [System.Drawing.FontStyle]::Bold)
    $lblOut.ForeColor = $t.TextPrimary
    $lblOut.AutoSize = $true
    $lblOut.Location = New-Object System.Drawing.Point(26, 150)

    $inpOutObj = New-StudioModernInput -X 26 -Y 172 -Width 484 -Height 32 -Text $Session.MidiOutPath -ReadOnly $false
    $txtOut    = $inpOutObj.TextBox

    $btnBrowseOut = New-StudioButton -Text (T "P2BtnBrowse") -Width 116 -Height 32
    $btnBrowseOut.Location = New-Object System.Drawing.Point(518, 172)

    # 3. Выбор точности / весов нейросети
    $lblPreset = New-Object System.Windows.Forms.Label
    $lblPreset.Text = (T "P2PresetLabel")
    $lblPreset.Font = New-Object System.Drawing.Font("Segoe UI", 9, [System.Drawing.FontStyle]::Bold)
    $lblPreset.ForeColor = $t.TextPrimary
    $lblPreset.AutoSize = $true
    $lblPreset.Location = New-Object System.Drawing.Point(26, 218)

    $btnPreFast = New-StudioButton -Text (T "P2PresetFast")     -Width 196 -Height 34
    $btnPreBal  = New-StudioButton -Text (T "P2PresetBalanced") -Width 204 -Height 34
    $btnPreHigh = New-StudioButton -Text (T "P2PresetHigh")     -Width 196 -Height 34

    $btnPreFast.Location = New-Object System.Drawing.Point(26, 240)
    $btnPreBal.Location  = New-Object System.Drawing.Point(228, 240)
    $btnPreHigh.Location = New-Object System.Drawing.Point(438, 240)

    $attachWeightBadge = {
        param($Btn)
        $Btn.Add_Paint({
            param($s, $e)
            $st = $s.Tag
            if ($null -eq $st) { return }
            $g = $e.Graphics
            $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit
            $fBadge = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold)
            if ($st.Exists) {
                $brOk = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(34, 197, 94))
                $g.DrawString("✓", $fBadge, $brOk, ($s.Width - 22), 7)
                $brOk.Dispose()
            } else {
                $brDl = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(245, 158, 11))
                $g.DrawString("⬇", $fBadge, $brDl, ($s.Width - 22), 7)
                $brDl.Dispose()
            }
            $fBadge.Dispose()
        }.GetNewClosure())
    }
    & $attachWeightBadge $btnPreFast
    & $attachWeightBadge $btnPreBal
    & $attachWeightBadge $btnPreHigh

    # Живая консоль проверки соединения и загрузки моделей (220 px высотой)
    $dlConsole = New-StudioDownloadConsole -Height 220
    $dlConsole.Control.SetBounds(26, 276, 608, 220)
    $dlConsole.Control.Visible = $false

    # Неброская ссылка-переключатель «Расширенные настройки»
    $lnkAdv = New-Object System.Windows.Forms.LinkLabel
    $lnkAdv.Text = (T "P2AdvToggleClosed")
    $lnkAdv.Font = New-Object System.Drawing.Font("Segoe UI", 8.5, [System.Drawing.FontStyle]::Regular)
    $lnkAdv.LinkColor = $t.TextMuted
    $lnkAdv.ActiveLinkColor = $t.BtnPrimaryBg
    $lnkAdv.VisitedLinkColor = $t.TextMuted
    $lnkAdv.LinkBehavior = [System.Windows.Forms.LinkBehavior]::HoverUnderline
    $lnkAdv.AutoSize = $true
    $lnkAdv.Location = New-Object System.Drawing.Point(26, 280)
    $advSlot = New-Object System.Windows.Forms.Panel
    $advSlot.Size = New-Object System.Drawing.Size(608, 128)
    $advSlot.BackColor = $t.SurfaceAlt
    $advSlot.Visible = $false
    $advSlot.Add_Paint({
        param($s, $e)
        $pen = New-Object System.Drawing.Pen($global:CurrentTheme.Border, 1)
        $e.Graphics.DrawRectangle($pen, 0, 0, ($s.Width - 1), ($s.Height - 1))
        $pen.Dispose()
    })

    # Компактная панель тумблеров (скрыта по умолчанию, отображает реальные текущие настройки)
    $advPanel = New-Object System.Windows.Forms.Panel
    $advPanel.Size = New-Object System.Drawing.Size(608, 128)
    $advPanel.BackColor = $t.SurfaceAlt
    $advPanel.Visible = $false
    $advPanel.Add_Paint({
        param($s, $e)
        $pen = New-Object System.Drawing.Pen($global:CurrentTheme.Border, 1)
        $e.Graphics.DrawRectangle($pen, 0, 0, ($s.Width - 1), ($s.Height - 1))
        $pen.Dispose()
    })

    $newToggleRow = {
        param([int]$RowY, [string]$TitleText, [array]$Options, [scriptblock]$GetVal, [scriptblock]$SetVal, [scriptblock]$OnSave, [string]$AutoHintVal = "")
        $lbl = New-Object System.Windows.Forms.Label
        $lbl.Text = $TitleText
        $lbl.Font = New-Object System.Drawing.Font("Segoe UI", 8.5, [System.Drawing.FontStyle]::Bold)
        $lbl.ForeColor = $t.TextPrimary
        $lbl.AutoSize = $true
        $lbl.Location = New-Object System.Drawing.Point(12, ($RowY + 4))
        $advPanel.Controls.Add($lbl)

        $btns = @()
        $bx = 248
        $bw = [int][Math]::Floor((348 - (($Options.Count - 1) * 6)) / $Options.Count)
        foreach ($opt in $Options) {
            $b = New-StudioButton -Text $opt.Label -Width $bw -Height 24
            $b.Font = New-Object System.Drawing.Font("Segoe UI", 7.8, [System.Drawing.FontStyle]::Bold); $b.Padding = New-Object System.Windows.Forms.Padding(0)
            $b.Location = New-Object System.Drawing.Point($bx, $RowY)
            $b.Tag = $opt.Value
            $advPanel.Controls.Add($b)
            $btns += $b
            $bx += ($bw + 6)
        }

        $syncVisual = {
            $th = $global:CurrentTheme
            $cur = & $GetVal
            foreach ($itemB in $btns) {
                if ([string]$itemB.Tag -eq [string]$cur) {
                    $itemB.FillColor = $th.BtnPrimaryBg; $itemB.ForeColor = $th.BtnPrimaryText; $itemB.BorderSize = 0
                } elseif ([string]$cur -eq "auto" -and $Session.AutoResolvedDevice -and [string]$itemB.Tag -eq $Session.AutoResolvedDevice) {
                    $itemB.FillColor = [System.Drawing.Color]::FromArgb(38, $th.BtnPrimaryBg.R, $th.BtnPrimaryBg.G, $th.BtnPrimaryBg.B)
                    $itemB.ForeColor = $th.TextPrimary
                    $itemB.BorderColor = $th.BtnPrimaryBg
                    $itemB.BorderSize = 1
                } else {
                    $itemB.FillColor = $th.BtnBg; $itemB.ForeColor = $th.TextMuted; $itemB.BorderColor = $th.Border; $itemB.BorderSize = 1
                }
                $itemB.Invalidate()
            }
        }.GetNewClosure()

        foreach ($itemB in $btns) {
            $capturedVal = $itemB.Tag
            $itemB.Add_Click({
                & $SetVal $capturedVal
                & $syncVisual
                if ($OnSave) { & $OnSave }
            }.GetNewClosure())
        }
        & $syncVisual
        return $syncVisual
    }.GetNewClosure()

        $autoResolvedLabel = "Авто"
    try {
        $rtPy2 = Join-Path (Split-Path $PSScriptRoot -Parent) "runtime\python\python.exe"
        if (Test-Path -LiteralPath $rtPy2) {
            $psiDev = New-Object System.Diagnostics.ProcessStartInfo
            $psiDev.FileName = $rtPy2
            $psiDev.Arguments = '-c "import torch; print(''GPU:'' + torch.cuda.get_device_name(0) if torch.cuda.is_available() else ''CPU'')"'
            $psiDev.UseShellExecute = $false; $psiDev.CreateNoWindow = $true; $psiDev.RedirectStandardOutput = $true
            $pDev = [System.Diagnostics.Process]::Start($psiDev)
            if ($pDev.WaitForExit(2500)) {
                $devAns = ($pDev.StandardOutput.ReadToEnd()).Trim()
                if ($devAns -match '^GPU:(.+)$') {
                    $gShort = ($Matches.Get_Item(1) -replace 'NVIDIA\s+|GeForce\s+', '').Trim()
                    $autoResolvedLabel = "Авто ($gShort)"
                } elseif ($devAns -eq 'CPU') {
                    $autoResolvedLabel = "Авто (CPU)"
                }
            } else { try { $pDev.Kill() } catch {} }
            $pDev.Dispose()
        }
    } catch {}
    $syncDevRow = & $newToggleRow 10 (T "P2AdvDeviceLbl") @(
        @{ Label = "вто"; Value = "auto" },
        @{ Label = (T "P2AdvDevCpu"); Value = "cpu" },
        @{ Label = (T "P2AdvDevGpu"); Value = "cuda" }
    ) { return $Session.DeviceMode } { param($v) $Session.DeviceMode = $v } $saveInferenceCfg ""

    $syncDtypeRow = & $newToggleRow 39 (T "P2AdvDtypeLbl") @(
        @{ Label = (T "P2AdvDtype32"); Value = "float32" },
        @{ Label = (T "P2AdvDtype16"); Value = "float16" }
    ) { return $Session.DtypeMode } { param($v) $Session.DtypeMode = $v } $saveInferenceCfg

    $syncCfgRow = & $newToggleRow 68 (T "P2AdvCfgLbl") @(
        @{ Label = (T "P2AdvCfgNorm"); Value = "1.0" },
        @{ Label = (T "P2AdvCfgHigh"); Value = "2.0" }
    ) { return $Session.CfgCoef } { param($v) $Session.CfgCoef = $v } $saveInferenceCfg

    $syncQuantRow = & $newToggleRow 97 (T "P2AdvQuantLbl") @(
        @{ Label = (T "P2AdvQuantOff"); Value = "false" },
        @{ Label = (T "P2AdvQuantOn"); Value = "true" }
    ) { return $(if ($Session.QuantizeNotes) { "true" } else { "false" }) } { param($v) $Session.QuantizeNotes = ($v -eq "true") } $saveInferenceCfg



    # 4. Фильтр инструментов (7 цветовых групп)
    $lblInst = New-Object System.Windows.Forms.Label
    $lblInst.Text = "Фильтр инструментов (отметьте нужные или оставьте пустым для автоопределения):"
    $lblInst.Font = New-Object System.Drawing.Font("Segoe UI", 9, [System.Drawing.FontStyle]::Bold)
    $lblInst.ForeColor = $t.TextPrimary
    $lblInst.AutoSize = $true
    $lblInst.Location = New-Object System.Drawing.Point(26, 286)

    $btnClearInst = New-StudioButton -Text "✖ Сбросить (Авто)" -Width 138 -Height 22
    $btnClearInst.Font = New-Object System.Drawing.Font("Segoe UI", 8)
    $btnClearInst.Location = New-Object System.Drawing.Point(496, 283)

    $thSec = Read-SingleIniSection -FilePath (Join-Path $script:CfgDir "themes.ini") -TargetSection $t.Id
    $grpColors = @{
        drums      = Parse-IniRgb $thSec.InstGroupDrums      ([System.Drawing.Color]::FromArgb(215, 158, 0))
        guitars    = Parse-IniRgb $thSec.InstGroupGuitars    ([System.Drawing.Color]::FromArgb(37, 99, 235))
        keys       = Parse-IniRgb $thSec.InstGroupKeys       ([System.Drawing.Color]::FromArgb(147, 51, 234))
        strings    = Parse-IniRgb $thSec.InstGroupStrings    ([System.Drawing.Color]::FromArgb(219, 39, 119))
        brass      = Parse-IniRgb $thSec.InstGroupBrass      ([System.Drawing.Color]::FromArgb(234, 88, 12))
        woodwind   = Parse-IniRgb $thSec.InstGroupWoodwind   ([System.Drawing.Color]::FromArgb(8, 145, 178))
        synthvocal = Parse-IniRgb $thSec.InstGroupSynthVocal ([System.Drawing.Color]::FromArgb(22, 163, 74))
    }

    $instGroups = @(
        @{ Key = "drums"; Title = "Ударные и перкуссия"; Items = @(
            @{ Id = "drums"; Name = "🥁 Ударные" }, @{ Id = "chromatic_percussion"; Name = "🎶 Хром. перкуссия" }, @{ Id = "timpani"; Name = "🪘 Литавры" }
        )},
        @{ Key = "guitars"; Title = "Гитары и бас"; Items = @(



@{ Id = "acoustic_guitar"; Name = "🪕 Акуст. гитара" }, @{ Id = "clean_electric_guitar"; Name = "🎸 Чистая гитара" },
@{ Id = "distorted_electric_guitar"; Name = "⚡ Дисторшн гитара" }, @{ Id = "acoustic_bass"; Name = "🎻 Акуст. бас" }, @{ Id = "electric_bass"; Name = "🎸 Электробас" }
)},
@{ Key = "keys"; Title = "Клавишные и орган"; Items = @(
@{ Id = "acoustic_piano"; Name = "🎹 Пианино" }, @{ Id = "electric_piano"; Name = "🎹 Электропиано" }, @{ Id = "organ"; Name = "⛪ Орган" }
)},
@{ Key = "strings"; Title = "Струнные и арфа"; Items = @(
@{ Id = "violin"; Name = "🎻 Скрипка" }, @{ Id = "viola"; Name = "🎻 Альт" }, @{ Id = "cello"; Name = "🎻 Виолончель" },
@{ Id = "contrabass"; Name = "🎻 Контрабас" }, @{ Id = "orchestral_harp"; Name = "🎼 Арфа" }, @{ Id = "string_ensemble"; Name = "🎻 Струнные (анс.)" }
)},
@{ Key = "brass"; Title = "Медные духовые"; Items = @(
@{ Id = "trumpet"; Name = "🎺 Труба" }, @{ Id = "trombone"; Name = "📯 Тромбон" }, @{ Id = "tuba"; Name = "📯 Туба" },
@{ Id = "french_horn"; Name = "📯 Валторна" }, @{ Id = "brass_section"; Name = "🎺 Медная секция" }
)},
@{ Key = "woodwind"; Title = "Деревянные духовые"; Items = @(
@{ Id = "flutes"; Name = "🎶 Флейты" }, @{ Id = "clarinet"; Name = "🎶 Кларнет" }, @{ Id = "oboe"; Name = "🎶 Гобой" },
@{ Id = "english_horn"; Name = "🎶 Англ. рожок" }, @{ Id = "bassoon"; Name = "🎶 Фагот" }, @{ Id = "soprano_and_alto_sax"; Name = "🎷 Сопр./Альт-сакс" },
@{ Id = "tenor_sax"; Name = "🎷 Тенор-сакс" }, @{ Id = "baritone_sax"; Name = "🎷 Баритон-сакс" }
)},
@{ Key = "synthvocal"; Title = "Вокал и синтезаторы"; Items = @(
@{ Id = "voice"; Name = "🎤 Вокал" }, @{ Id = "synth_lead"; Name = "🎛 Синт-лид" }, @{ Id = "synth_pad"; Name = "☁ Синт-пэд" },
@{ Id = "synth_strings"; Name = "🎹 Синт-струнные" }, @{ Id = "orchestra_hit"; Name = "💥 Оркестр. акцент" }
)}
)
$getShade = {
param([System.Drawing.Color]$c, [int]$i, [int]$n)
if ($n -le 1) { return $c }
$tNorm = ($i / [double]($n - 1)) - 0.5
$d = [int][Math]::Round($tNorm * 144)
$r = [Math]::Max(18, [Math]::Min(245, ($c.R + $d)))
$g = [Math]::Max(18, [Math]::Min(245, ($c.G + [int]($d * 0.55))))
$b = [Math]::Max(18, [Math]::Min(245, ($c.B - [int]($d * 0.85))))
return [System.Drawing.Color]::FromArgb(255, $r, $g, $b)
}
$instPanel = New-Object System.Windows.Forms.Panel
$instPanel.Location = New-Object System.Drawing.Point(26, 310)
$instPanel.Width = 608
$instPanel.BackColor = $t.SurfaceAlt
$instPanel.Add_Paint({ param($s, $e) $pen = New-Object System.Drawing.Pen($global:CurrentTheme.Border, 1); $e.Graphics.DrawRectangle($pen, 0, 0, ($s.Width - 1), ($s.Height - 1)); $pen.Dispose() })
$instButtons = New-Object System.Collections.Generic.List[object]
$cols = 4; $chipW = 144; $chipH = 25; $gapX = 6; $gapY = 4; $curY = 6
$applyChipStyle = {
param($b)
$th = $global:CurrentTheme; $sc = $b.Tag.ShadeColor; $dk = ($th.Surface.GetBrightness() -lt 0.5)
if ($b.Tag.Selected) {
$b.FillColor = [System.Drawing.Color]::FromArgb($(if($dk){95}else{72}), $sc); $b.HoverColor = [System.Drawing.Color]::FromArgb($(if($dk){120}else{95}), $sc); $b.BorderColor = $sc
} else {
$b.FillColor = [System.Drawing.Color]::FromArgb($(if($dk){26}else{18}), $sc); $b.HoverColor = [System.Drawing.Color]::FromArgb($(if($dk){48}else{36}), $sc); $b.BorderColor = [System.Drawing.Color]::FromArgb(135, $sc)
}
$b.BorderSize = 1; $b.ForeColor = $th.TextPrimary; $b.Invalidate()
}
foreach ($grp in $instGroups) {
$bc = $grpColors[$grp.Key]
$lg = New-Object System.Windows.Forms.Label; $lg.Text = $grp.Title; $lg.Font = New-Object System.Drawing.Font("Segoe UI", 7.8, [System.Drawing.FontStyle]::Bold); $lg.ForeColor = $bc; $lg.AutoSize = $true; $lg.Location = New-Object System.Drawing.Point(8, $curY)
$instPanel.Controls.Add($lg); $curY += 16
$cnt = $grp.Items.Count
for ($idx = 0; $idx -lt $cnt; $idx++) {
$it = $grp.Items[$idx]; $r = [int][Math]::Floor($idx / $cols); $c = $idx % $cols; $sc = & $getShade $bc $idx $cnt
$btn = New-StudioButton -Text $it.Name -Width $chipW -Height $chipH; $btn.Font = New-Object System.Drawing.Font("Segoe UI", 8.0, [System.Drawing.FontStyle]::Bold)
$btn.Location = New-Object System.Drawing.Point((8 + $c * ($chipW + $gapX)), ($curY + $r * ($chipH + $gapY)))
$btn.Tag = @{ Id = $it.Id; Selected = ($Session.Instruments -contains $it.Id); ShadeColor = $sc }; & $applyChipStyle $btn
$btn.Add_Paint({
param($s, $e)
if ($s.Tag -and $s.Tag.Selected) {
$g = $e.Graphics
$g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit
$fChk = New-Object System.Drawing.Font("Segoe UI", 9.5, [System.Drawing.FontStyle]::Bold)
$brChk = New-Object System.Drawing.SolidBrush($s.Tag.ShadeColor)
$g.DrawString("✓", $fChk, $brChk, ($s.Width - 16), 3)
$brChk.Dispose(); $fChk.Dispose()
}
})
$cap = $btn
$btn.Add_Click({ $cap.Tag.Selected = (-not $cap.Tag.Selected); & $applyChipStyle $cap; $Session.Instruments = @($instButtons | Where-Object { $PSItem.Tag.Selected } | ForEach-Object { $PSItem.Tag.Id }) }.GetNewClosure())
$instPanel.Controls.Add($btn); $instButtons.Add($btn)
}
$curY += ([int][Math]::Ceiling($cnt / [double]$cols) * ($chipH + $gapY)) + 4
}
$instPanel.Height = $curY + 4
$btnClearInst.Add_Click({ $Session.Instruments = @(); foreach ($b in $instButtons) { $b.Tag.Selected = $false; & $applyChipStyle $b } }.GetNewClosure())
# 5. Нижняя панель действий
$btnCheckHw = New-StudioButton -Text "🔍 Проверить ПК и модели" -Width 210 -Height 38
$btnNext    = New-StudioButton -Text (T "P2BtnNext") -Width 260 -Height 38 -Primary
$btnNext.Enabled = $true
$hwReportObj = New-StudioHardwareReportCard -Width 608 -OnResize { param([int]$NewH) if ($hwBox.Visible) { $oldH = $hwBox.Height; $hwBox.Height = $NewH; & $rearrangeCard; if ($NewH -gt $oldH) { $mOff = [Math]::Max(0, ($card.Height + 32 - $scrollHost.ClientSize.Height)); & $vSbObj.SetRange $mOff $mOff; & $layoutCard } } } -OnApplyRecommendation {
param([string]$Rec)
& $updatePresetButtons $Rec $true
}
$hwBox = $hwReportObj.Control
$hwBox.Visible = $false
$rearrangeCard = {
        $topY = 280
        if ($dlConsole.Control.Visible) {
            $dlConsole.Control.Location = New-Object System.Drawing.Point(26, 276)
            $topY = $dlConsole.Control.Bottom + 10
        }
        $lnkAdv.Location = New-Object System.Drawing.Point(26, $topY)
        $topY = $lnkAdv.Bottom + 6
        if ($advSlot.Visible) {
            $advSlot.Location = New-Object System.Drawing.Point(26, $topY)
            $topY = $advSlot.Bottom + 10
        }
        $lblInst.Location      = New-Object System.Drawing.Point(26, ($topY + 3))
        $btnClearInst.Location = New-Object System.Drawing.Point(496, $topY)
        $instPanel.Location    = New-Object System.Drawing.Point(26, ($topY + 27))
        $curY = $instPanel.Bottom + 14
        $btnCheckHw.Location = New-Object System.Drawing.Point(26, $curY)
        $btnNext.Location    = New-Object System.Drawing.Point(374, $curY)
        $curY += 54
        if ($hwBox.Visible) {
            $hwBox.Location = New-Object System.Drawing.Point(26, $curY)
            $curY += $hwBox.Height + 24
        }
        $card.Height = $curY
        & $layoutCard
    }.GetNewClosure()
$lnkAdv.Add_LinkClicked({
        if ($advSlot.Controls.Count -eq 0) {
            $lnkAdv.Text = "⏳ ..."
            [System.Windows.Forms.Application]::DoEvents()

            $musDefaults = @{ Device = "cpu"; Dtype = "float32"; Cfg = "1.0"; Quantize = $false }
            try {
                $rtPyDef = Join-Path (Split-Path $PSScriptRoot -Parent) "runtime\python\python.exe"
                if (Test-Path -LiteralPath $rtPyDef) {
                    $pyProbe = 'import inspect, torch; from muscriptor.main import transcribe; sig = inspect.signature(transcribe).parameters; dev = "cuda" if torch.cuda.is_available() else "cpu"; dt = "float16" if torch.backends.mps.is_available() else "float32"; cfg = str(sig["cfg_coef"].default) if "cfg_coef" in sig else "1.0"; q = "true" if ("quantize" in sig and sig["quantize"].default is True) else "false"; print(f"{dev}|{dt}|{cfg}|{q}")'
                    $psiP = New-Object System.Diagnostics.ProcessStartInfo
                    $psiP.FileName = $rtPyDef
                    $psiP.Arguments = "-c `"$pyProbe`""
                    $psiP.UseShellExecute = $false; $psiP.CreateNoWindow = $true; $psiP.RedirectStandardOutput = $true
                    $pP = [System.Diagnostics.Process]::Start($psiP)
                    if ($pP.WaitForExit(3000)) {
                        $partsP = ($pP.StandardOutput.ReadToEnd()).Trim() -split '\|'
                        if ($partsP.Count -ge 4) {
                            if ($partsP -match '^(cpu|cuda)$') { $musDefaults.Device = $partsP }
                            if ($partsP -match '^(float32|float16)$') { $musDefaults.Dtype = $partsP }
                            if ($partsP -match '^[0-9.]+$') { $musDefaults.Cfg = $partsP }
                            $musDefaults.Quantize = ($partsP -eq "true")
                        }
                    } else { try { $pP.Kill() } catch {} }
                    $pP.Dispose()
                }
            } catch {}

            if (-not $infSec.Dtype)    { $Session.DtypeMode     = $musDefaults.Dtype }
            if (-not $infSec.CfgCoef)  { $Session.CfgCoef       = $musDefaults.Cfg }
            if (-not $infSec.Quantize) { $Session.QuantizeNotes = $musDefaults.Quantize }
            $Session.AutoResolvedDevice = $musDefaults.Device

            $mkRow = {
                param($TargetPanel, [int]$RowY, [string]$TitleText, [array]$Options, [scriptblock]$GetVal, [scriptblock]$SetVal, [scriptblock]$OnSave)
                $lbl = New-Object System.Windows.Forms.Label
                $lbl.Text = $TitleText
                $lbl.Font = New-Object System.Drawing.Font("Segoe UI", 8.5, [System.Drawing.FontStyle]::Bold)
                $lbl.ForeColor = $global:CurrentTheme.TextPrimary
                $lbl.AutoSize = $true
                $lbl.Location = New-Object System.Drawing.Point(12, ($RowY + 4))
                $TargetPanel.Controls.Add($lbl)

                $btns = @()
                $bx = 248
                $bw = [int][Math]::Floor((348 - (($Options.Count - 1) * 6)) / $Options.Count)
                foreach ($opt in $Options) {
                    $b = New-StudioButton -Text $opt.Label -Width $bw -Height 24
                    $b.Font = New-Object System.Drawing.Font("Segoe UI", 7.8, [System.Drawing.FontStyle]::Bold)
                    $b.Padding = New-Object System.Windows.Forms.Padding(0)
                    $b.Location = New-Object System.Drawing.Point($bx, $RowY)
                    $b.Tag = $opt.Value
                    $TargetPanel.Controls.Add($b)
                    $btns += $b
                    $bx += ($bw + 6)
                }

                $syncV = {
                    $th = $global:CurrentTheme
                    $cur = & $GetVal
                    foreach ($itemB in $btns) {
                        if ([string]$itemB.Tag -eq [string]$cur) {
                            $itemB.FillColor = $th.BtnPrimaryBg; $itemB.ForeColor = $th.BtnPrimaryText; $itemB.BorderSize = 0
                        } elseif ([string]$cur -eq "auto" -and $Session.AutoResolvedDevice -and [string]$itemB.Tag -eq $Session.AutoResolvedDevice) {
                            $itemB.FillColor = [System.Drawing.Color]::FromArgb(38, $th.BtnPrimaryBg.R, $th.BtnPrimaryBg.G, $th.BtnPrimaryBg.B)
                            $itemB.ForeColor = $th.TextPrimary
                            $itemB.BorderColor = $th.BtnPrimaryBg
                            $itemB.BorderSize = 1
                        } else {
                            $itemB.FillColor = $th.BtnBg; $itemB.ForeColor = $th.TextMuted; $itemB.BorderColor = $th.Border; $itemB.BorderSize = 1
                        }
                        $itemB.Invalidate()
                    }
                }.GetNewClosure()

                foreach ($itemB in $btns) {
                    $cVal = $itemB.Tag
                    $itemB.Add_Click({
                        & $SetVal $cVal
                        & $syncV
                        if ($OnSave) { & $OnSave }
                    }.GetNewClosure())
                }
                & $syncV
            }.GetNewClosure()

            & $mkRow $advSlot 10 (T "P2AdvDeviceLbl") @(
                @{ Label = (T "P2AdvDevAuto"); Value = "auto" },
                @{ Label = (T "P2AdvDevCpu");  Value = "cpu" },
                @{ Label = (T "P2AdvDevGpu");  Value = "cuda" }
            ) { return $Session.DeviceMode } { param($v) $Session.DeviceMode = $v } $saveInferenceCfg

            & $mkRow $advSlot 39 (T "P2AdvDtypeLbl") @(
                @{ Label = (T "P2AdvDtype32"); Value = "float32" },
                @{ Label = (T "P2AdvDtype16"); Value = "float16" }
            ) { return $Session.DtypeMode } { param($v) $Session.DtypeMode = $v } $saveInferenceCfg

            & $mkRow $advSlot 68 (T "P2AdvCfgLbl") @(
                @{ Label = (T "P2AdvCfgNorm"); Value = "1.0" },
                @{ Label = (T "P2AdvCfgHigh"); Value = "2.0" }
            ) { return $Session.CfgCoef } { param($v) $Session.CfgCoef = $v } $saveInferenceCfg

            & $mkRow $advSlot 97 (T "P2AdvQuantLbl") @(
                @{ Label = (T "P2AdvQuantOff"); Value = "false" },
                @{ Label = (T "P2AdvQuantOn");  Value = "true" }
            ) { return $(if ($Session.QuantizeNotes) { "true" } else { "false" }) } { param($v) $Session.QuantizeNotes = ($v -eq "true") } $saveInferenceCfg
        }

        $advSlot.Visible = -not $advSlot.Visible
        $lnkAdv.Text = if ($advSlot.Visible) { (T "P2AdvToggleOpen") } else { (T "P2AdvToggleClosed") }
        & $rearrangeCard
    }.GetNewClosure())
    $hwBox.Tag = { param([int]$NewH) if ($hwBox -and $hwBox.Visible) { $oldH = $hwBox.Height; $hwBox.Height = $NewH; & $rearrangeCard; if ($NewH -gt $oldH) { $mOff = [Math]::Max(0, ($card.Height + 32 - $scrollHost.ClientSize.Height)); & $vSbObj.SetRange $mOff $mOff; & $layoutCard } } }.GetNewClosure()
$refreshWeightBadges = {
$map = @{ "fast" = $btnPreFast; "balanced" = $btnPreBal; "high" = $btnPreHigh }
foreach ($k in $map.Keys) {
$wSt = Get-StudioModelWeightStatus -PresetKey $k
$map[$k].Tag = $wSt
$map[$k].Invalidate()
}
}.GetNewClosure()
$startModelDownloadFlow = {
param([string]$ClickedKey)
$map = @{ "fast" = $btnPreFast; "balanced" = $btnPreBal; "high" = $btnPreHigh }
$wInfo = $map[$ClickedKey].Tag
if ($null -eq $wInfo) { return }
$dlConsole.Control.Visible = $true
& $rearrangeCard
& $dlConsole.Clear
& $dlConsole.WriteLine (T "DlNetCheck") "info"
[System.Windows.Forms.Application]::DoEvents()
$netOk = $false
try {
$nc = New-Object StudioNetCheck
$nc.StartAsync("https://huggingface.co", 4500)
while (-not $nc.Done) { [System.Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 15 }
$netOk = $nc.Ok
} catch { $netOk = $false }
if (-not $netOk) {
& $dlConsole.WriteLine (T "DlNetError") "err"
return
}
& $dlConsole.WriteLine (T "DlFetchingSizes") "info"
[System.Windows.Forms.Application]::DoEvents()
$allPresets = @(
@{ Key = "fast";     Model = "small";  Title = (T "P2PresetFast") },
@{ Key = "balanced"; Model = "medium"; Title = (T "P2PresetBalanced") },
@{ Key = "high";     Model = "large";  Title = (T "P2PresetHigh") }
)
$missing = @()
foreach ($pr in $allPresets) {
$st = Get-StudioModelWeightStatus -PresetKey $pr.Key
if (-not $st.Exists) {
$missing += @{ Key = $pr.Key; Model = $pr.Model; Title = $pr.Title; SizeMB = [double]$st.SizeMB }
}
}
if ($missing.Count -eq 0) {
$dlConsole.Control.Visible = $false
& $rearrangeCard
return
}
$appRoot = if ($global:BaseDir) { $global:BaseDir } else { "C:\MuScriptor_Console" }
$envNow  = Find-StudioEnvironment
$rtPy    = Join-Path $appRoot "runtime\python\python.exe"
$pyExe   = if (Test-Path $rtPy) { $rtPy } elseif ($envNow -and $envNow.PythonExe -and (Test-Path $envNow.PythonExe)) { $envNow.PythonExe } else { (Get-Command python -ErrorAction SilentlyContinue).Source }
try {
$mNames = ($missing | ForEach-Object { $_.Model }) -join ","
$szScript = "import sys; from huggingface_hub import HfApi; api=HfApi(); [print(m + '=' + str(round(sum(s.size or 0 for s in api.model_info('MuScriptor/muscriptor-' + m, files_metadata=True).siblings)/(1024*1024), 1))) for m in sys.argv[1].split(',')]"
$psiSz = New-Object System.Diagnostics.ProcessStartInfo
$psiSz.FileName = $pyExe
$psiSz.Arguments = "-c `"$szScript`" $mNames"
$psiSz.UseShellExecute = $false
$psiSz.CreateNoWindow = $true
$psiSz.RedirectStandardOutput = $true
$psiSz.RedirectStandardError = $true
$pSz = [System.Diagnostics.Process]::Start($psiSz)
$swSz = [System.Diagnostics.Stopwatch]::StartNew()
while (-not $pSz.HasExited -and $swSz.ElapsedMilliseconds -lt 8000) {
    [System.Windows.Forms.Application]::DoEvents()
    Start-Sleep -Milliseconds 15
}
if (-not $pSz.HasExited) { try { $pSz.Kill() } catch {} }
$rawText = try { $pSz.StandardOutput.ReadToEnd() } catch { "" }
$pSz.Dispose()
$rawOut = $rawText -split "\r?\n"
foreach ($line in $rawOut) {
if ($line -match '^([a-z]+)=([0-9.]+)$') {
$mId = $matches[1]; $realMb = [double]$matches[2]
foreach ($item in $missing) { if ($item.Model -eq $mId -and $realMb -gt 1) { $item.SizeMB = $realMb } }
}
}
} catch {}
$formatSize = {
param([double]$mb)
if ($mb -ge 1024.0) { return ("{0:0.00} GB" -f ($mb / 1024.0)) }
return ("{0:0} MB" -f $mb)
}
foreach ($mIt in $missing) {
& $dlConsole.WriteLine ("• $($mIt.Title) [$($mIt.Model)] — $(& $formatSize $mIt.SizeMB)") "info"
}
[System.Windows.Forms.Application]::DoEvents()
$th = $global:CurrentTheme
while ($true) {
$dlgW = 540
$dlg = New-Object System.Windows.Forms.Form
$dlg.Text = (T "DlDialogTitle")
$dlg.StartPosition = "CenterParent"
$dlg.FormBorderStyle = "FixedDialog"
$dlg.MaximizeBox = $false; $dlg.MinimizeBox = $false
$dlg.BackColor = $th.BgMain; $dlg.ForeColor = $th.TextPrimary
$lblSubDlg = New-Object System.Windows.Forms.Label
$lblSubDlg.Text = (T "DlDialogSub")
$lblSubDlg.Font = New-Object System.Drawing.Font("Segoe UI", 10.0, [System.Drawing.FontStyle]::Bold)
$lblSubDlg.ForeColor = $th.TextPrimary
$lblSubDlg.Bounds = New-Object System.Drawing.Rectangle(24, 20, ($dlgW - 48), 24)
$dlg.Controls.Add($lblSubDlg)
$chkBoxes = @()
$yPos = 54
foreach ($item in $missing) {
$cb = New-Object System.Windows.Forms.CheckBox
$cb.Text = "  $($item.Title)  [$($item.Model)]  —  $(& $formatSize $item.SizeMB)"
$cb.Font = New-Object System.Drawing.Font("Segoe UI", 9.5)
$cb.ForeColor = $th.TextPrimary; $cb.BackColor = $th.Surface
$cb.Bounds = New-Object System.Drawing.Rectangle(24, $yPos, ($dlgW - 48), 34)
$cb.Padding = New-Object System.Windows.Forms.Padding(10, 0, 0, 0)
$cb.Checked = ($item.Key -eq $ClickedKey)
$cb.Tag = $item
$dlg.Controls.Add($cb)
$chkBoxes += $cb
$yPos += 42
}
$lblTot = New-Object System.Windows.Forms.Label
$lblTot.Font = New-Object System.Drawing.Font("Segoe UI", 9.5, [System.Drawing.FontStyle]::Bold)
$lblTot.ForeColor = $th.BtnPrimaryBg
$lblTot.Bounds = New-Object System.Drawing.Rectangle(24, ($yPos + 8), 300, 24)
$dlg.Controls.Add($lblTot)
$btnSelAll = New-StudioButton -Text (T "DlSelectAll") -Width 150 -Height 30
$btnSelAll.Location = New-Object System.Drawing.Point(($dlgW - 174), ($yPos + 4))
$dlg.Controls.Add($btnSelAll)
$yPos += 50
$btnHowToken = New-StudioButton -Text (T "DlBtnGuide") -Width ($dlgW - 48) -Height 34
$btnHowToken.Location = New-Object System.Drawing.Point(24, $yPos)
$btnHowToken.Add_Click({
$gTh = $global:CurrentTheme
            $gName = T "DlGuideHtml"; if ($gName -eq "DlGuideHtml") { $gName = "hf_token_guide.html" }; $htmlFile = Join-Path $appRoot ("config\" + $gName)
$gDlg = New-Object System.Windows.Forms.Form
$gDlg.Text = (T "DlGuideWinTitle")
$gDlg.StartPosition = "CenterParent"
$gDlg.Size = New-Object System.Drawing.Size(740, 640)
$gDlg.MinimumSize = New-Object System.Drawing.Size(560, 460)
$gDlg.BackColor = $gTh.BgMain; $gDlg.ForeColor = $gTh.TextPrimary
$botBar = New-Object System.Windows.Forms.Panel
$botBar.Dock = "Bottom"; $botBar.Height = 50; $botBar.BackColor = $gTh.Surface
$btnCloseG = New-StudioButton -Text (T "DlBtnOkGotIt") -Width 140 -Height 32 -Primary
$btnCloseG.Location = New-Object System.Drawing.Point(572, 9)
$botBar.Add_Resize({ $btnCloseG.Left = $botBar.ClientSize.Width - $btnCloseG.Width - 16 }.GetNewClosure())
$btnCloseG.Add_Click({ $gDlg.Close() }.GetNewClosure())
$botBar.Controls.Add($btnCloseG)
$gDlg.Controls.Add($botBar)
if (Test-Path -LiteralPath $htmlFile) {
$wb = New-Object System.Windows.Forms.WebBrowser
$wb.Dock = "Fill"
$wb.ScriptErrorsSuppressed = $true; $wb.AllowWebBrowserDrop = $false
$wb.IsWebBrowserContextMenuEnabled = $false
$wb.Url = [Uri]$htmlFile
$gDlg.Controls.Add($wb)
$wb.BringToFront()
} else {
$lblFallback = New-Object System.Windows.Forms.Label
$nl2 = [Environment]::NewLine
$lblFallback.Text = "Пошаговая инструкция (файл config\hf_token_guide.html не найден):" + $nl2 +
"1. Зарегистрируйтесь или войдите на сайте https://huggingface.co" + $nl2 +
"2. Откройте страницу модели https://huggingface.co/MuScriptor/muscriptor-small (или https://huggingface.co/MuScriptor/muscriptor-large) и нажмите кнопку «Agree and access repository»." + $nl2 +
"3. Перейдите в Settings -> Access Tokens (https://huggingface.co/settings/tokens), создайте токен типа Read и скопируйте ключ (hf_...)." + $nl2 +
"4. Вставьте скопированный ключ в поле HF_TOKEN в окне скачивания."
$lblFallback.Font = New-Object System.Drawing.Font("Segoe UI", 9.5)
$lblFallback.ForeColor = $gTh.TextPrimary
$lblFallback.Dock = "Fill"
$lblFallback.Padding = New-Object System.Windows.Forms.Padding(24)
$gDlg.Controls.Add($lblFallback)
$lblFallback.BringToFront()
}
[void]$gDlg.ShowDialog()
$gDlg.Dispose()
}.GetNewClosure())
$dlg.Controls.Add($btnHowToken)
$yPos += 46
$lblTok = New-Object System.Windows.Forms.Label
$lblTok.Text = (T "DlTokLabel")
$lblTok.Font = New-Object System.Drawing.Font("Segoe UI", 9.0, [System.Drawing.FontStyle]::Bold)
$lblTok.ForeColor = $th.TextPrimary
$lblTok.Bounds = New-Object System.Drawing.Rectangle(24, $yPos, ($dlgW - 48), 20)
$dlg.Controls.Add($lblTok)
$savedTok = ""
$depsSec = Read-SingleIniSection -FilePath (Join-Path $appRoot "config\deps.ini") -TargetSection "Models"
if ($depsSec.HfToken) { $savedTok = $depsSec.HfToken.Trim() }
elseif ($env:HF_TOKEN) { $savedTok = $env:HF_TOKEN.Trim() }
elseif (Test-Path (Join-Path $env:USERPROFILE ".cache\huggingface\token")) {
$savedTok = (Get-Content (Join-Path $env:USERPROFILE ".cache\huggingface\token") -Raw).Trim()
}
$inpTok = New-StudioModernInput -X 24 -Y ($yPos + 24) -Width ($dlgW - 48) -Height 32 -Text $savedTok -ReadOnly $false
$dlg.Controls.Add($inpTok.Box)
$yPos += 76
$btnOkDl = New-StudioButton -Text (T "DlBtnStart") -Width 220 -Height 36 -Primary
$btnOkDl.Location = New-Object System.Drawing.Point(24, $yPos)
$btnCancelDl = New-StudioButton -Text (T "DlBtnCancel") -Width 130 -Height 36
$btnCancelDl.Location = New-Object System.Drawing.Point(($dlgW - 154), $yPos)
$dlg.Controls.AddRange(@($btnOkDl, $btnCancelDl))
$dlg.ClientSize = New-Object System.Drawing.Size($dlgW, ($yPos + 58))
$recalcTotal = {
$sumMb = 0.0
foreach ($c in $chkBoxes) { if ($c.Checked) { $sumMb += [double]$c.Tag.SizeMB } }
$lblTot.Text = "$(T 'DlTotalSize') $(& $formatSize $sumMb)"
$btnOkDl.Enabled = ($sumMb -gt 0)
}.GetNewClosure()
foreach ($c in $chkBoxes) { $c.Add_CheckedChanged($recalcTotal) }
$btnSelAll.Add_Click({ foreach ($c in $chkBoxes) { $c.Checked = $true }; & $recalcTotal }.GetNewClosure())
$dlgResult = @{ Confirmed = $false; Selected = @(); Token = "" }
$btnOkDl.Add_Click({
$dlgResult.Confirmed = $true
$dlgResult.Selected = @($chkBoxes | Where-Object { $PSItem.Checked } | ForEach-Object { $PSItem.Tag })
$dlgResult.Token = $inpTok.TextBox.Text.Trim()
$dlg.Close()
}.GetNewClosure())
$btnCancelDl.Add_Click({ $dlg.Close() }.GetNewClosure())
& $recalcTotal
[void]$dlg.ShowDialog()
$dlg.Dispose()
if (-not $dlgResult.Confirmed -or $dlgResult.Selected.Count -eq 0) { break }
$tokVal = $dlgResult.Token
$nlMsg  = [Environment]::NewLine
if ($tokVal) {
$env:HF_TOKEN = $tokVal
$pDp = Join-Path $appRoot "config\deps.ini"
$tDp = [System.IO.File]::ReadAllText($pDp, [System.Text.Encoding]::UTF8)
if ($tDp -match "(?m)^HfToken=.$") { $tDp = [regex]::Replace($tDp, "(?m)^HfToken=.$", "HfToken=$tokVal") }
else { $tDp = $tDp.Replace("[Models]", ("[Models]" + $nlMsg + "HfToken=$tokVal")) }
[System.IO.File]::WriteAllText($pDp, $tDp, [System.Text.UTF8Encoding]::new($true))
}
$modelsDir = Join-Path $appRoot "models"
New-Item -ItemType Directory -Path $modelsDir -Force | Out-Null
$allOk = $true
foreach ($sel in $dlgResult.Selected) {
$mName = $sel.Model
& $dlConsole.WriteLine "$(T 'DlModelProgress') $mName ($(& $formatSize $sel.SizeMB))..." "info"
$pyCmd = "import os; os.environ['HF_HUB_CACHE']=r'$modelsDir'; from muscriptor.transcription_model import TranscriptionModel; TranscriptionModel.load_model('$mName'); print('OK: $mName')"
$ok = & $dlConsole.RunProcess $pyExe @("-u", "-c", ('"' + $pyCmd + '"')) $appRoot "$($sel.Title) ($mName)"
if ($ok) {
Find-StudioEnvironment -ForceRefresh | Out-Null
& $refreshWeightBadges
} else {
$allOk = $false
$errReason = if ([string]::IsNullOrWhiteSpace($tokVal)) {
(T "DlErrNoToken")
} else {
((T "DlErrAccess") + " [" + $mName + "]")
}
& $dlConsole.WriteLine ("✕ " + ($errReason -replace "\r?\n", " ")) "err"
[System.Windows.Forms.MessageBox]::Show($errReason, (T "DlDialogTitle"), [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Warning) | Out-Null
}
}
if ($allOk) { & $dlConsole.WriteLine (T "DlAllDone") "ok"; break }
}
}.GetNewClosure()
$updatePresetButtons = {
param([string]$ActiveKey, [bool]$TriggerDl = $false)
$th = $global:CurrentTheme
$Session.Preset = $ActiveKey
& $refreshWeightBadges
$map = @{ "fast" = $btnPreFast; "balanced" = $btnPreBal; "high" = $btnPreHigh }
foreach ($k in $map.Keys) {
$b = $map[$k]
if ($k -eq $ActiveKey) {
$b.FillColor = $th.BtnPrimaryBg; $b.ForeColor = $th.BtnPrimaryText; $b.BorderSize = 0
} else {
$b.FillColor = $th.BtnBg;        $b.ForeColor = $th.BtnText;        $b.BorderSize = 1
}
$b.Invalidate()
}
$activeWeight = $map[$ActiveKey].Tag
if ($TriggerDl -and $activeWeight -and -not $activeWeight.Exists) {
& $startModelDownloadFlow $ActiveKey
} elseif ($activeWeight -and $activeWeight.Exists) {
$dlConsole.Control.Visible = $false
}
if ($hwBox.Visible) { & $hwReportObj.Refresh $Session.Preset }
& $rearrangeCard
}.GetNewClosure()
$btnPreFast.Add_Click({ & $updatePresetButtons "fast" $true }.GetNewClosure())
$btnPreBal.Add_Click({  & $updatePresetButtons "balanced" $true }.GetNewClosure())
$btnPreHigh.Add_Click({ & $updatePresetButtons "high" $true }.GetNewClosure())
& $updatePresetButtons $Session.Preset $false
$btnCheckHw.Add_Click({
if ($hwBox.Visible) {
$hwBox.Visible = $false; $btnCheckHw.Text = "🔍 Проверить ПК и модели"; & $rearrangeCard; return
}
$btnCheckHw.Text = "⏳ Сканирую систему..."; $btnCheckHw.Enabled = $false
[System.Windows.Forms.Application]::DoEvents()
$resArr = @(& $hwReportObj.Refresh $Session.Preset $btnCheckHw)
$repH   = [int]($resArr | Select-Object -Last 1)
if ($repH -lt 320) { $repH = $hwBox.Height }
$hwBox.Visible = $true; $hwBox.Height = $repH; $btnCheckHw.Text = "🔼 Скрыть проверку ПК"; $btnCheckHw.Enabled = $true
& $rearrangeCard
}.GetNewClosure())
$btnBrowseAudio.Add_Click({
$dlg = New-Object System.Windows.Forms.OpenFileDialog
$dlg.Filter = "Аудиофайлы (*.mp3;*.wav;*.flac;*.ogg;*.m4a;*.aac;*.opus;*.wma)|*.mp3;*.wav;*.flac;*.ogg;*.m4a;*.aac;*.opus;*.wma|Все файлы (*.*)|*.*"
if ($dlg.ShowDialog() -eq "OK") {
$Session.AudioPath = $dlg.FileName; $txtAudio.Text = $dlg.FileName
$autoMid = [System.IO.Path]::ChangeExtension($dlg.FileName, ".mid")
$Session.MidiOutPath = $autoMid; $txtOut.Text = $autoMid; $btnNext.Enabled = $true
}
}.GetNewClosure())
$btnBrowseOut.Add_Click({
$dlg = New-Object System.Windows.Forms.SaveFileDialog
$dlg.Filter = "MIDI файл (*.mid)|*.mid|Все файлы (*.*)|*.*"; $dlg.DefaultExt = "mid"
if ($Session.MidiOutPath) { $dlg.FileName = [System.IO.Path]::GetFileName($Session.MidiOutPath) }
if ($dlg.ShowDialog() -eq "OK") { $Session.MidiOutPath = $dlg.FileName; $txtOut.Text = $dlg.FileName }
}.GetNewClosure())
$btnNext.Add_Click({
$af = if ($Session -and $Session.AudioPath) { $Session.AudioPath } elseif ($txtAudio -and $txtAudio.Text) { $txtAudio.Text.Trim() } else { "" }
if (-not $af -or -not (Test-Path -LiteralPath $af)) {
$d = New-Object System.Windows.Forms.OpenFileDialog
$d.Filter = "Аудиофайлы (.mp3;.wav;.flac;.ogg;.m4a)|.mp3;.wav;.flac;.ogg;.m4a|Все файлы (.)|."
if ($d.ShowDialog() -ne "OK") { return }
$af = $d.FileName; $txtAudio.Text = $af
}
$Session.AudioPath = $af
$outP = if ($txtOut -and $txtOut.Text -and $txtOut.Text.Trim()) { $txtOut.Text.Trim() } else { [System.IO.Path]::ChangeExtension($af, ".mid") }
$Session.MidiOutPath = $outP; $Session.MidiPath = $outP
$wCheck = Get-StudioModelWeightStatus -PresetKey $Session.Preset
if (-not $wCheck -or -not $wCheck.Exists) {
    $mTitle = if ($wCheck -and $wCheck.FileName) { $wCheck.FileName } else { $Session.Preset }
    [System.Windows.Forms.MessageBox]::Show("Выбранная модель ($mTitle) не найдена на диске.`r`n`r`nСначала скачайте её веса или выберите уже скачанную модель.", "Модель не скачана", [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Warning) | Out-Null
    & $promptDownloadWeights $Session.Preset
    return
}
Navigate-StudioPage -TargetId "page3"
}.GetNewClosure())
$card.Controls.AddRange(@(
$lblTitle, $lblSub,
$lblAudio, $inpAudioObj.Box, $btnBrowseAudio,
$lblOut,   $inpOutObj.Box,   $btnBrowseOut,
$lblPreset, $btnPreFast, $btnPreBal, $btnPreHigh,
$dlConsole.Control, $lnkAdv, $advSlot,
$lblInst, $btnClearInst, $instPanel,
$btnCheckHw, $btnNext,
$hwBox
))
$scrollHost.Controls.Add($card)
$root.Controls.Add($scrollHost)
$root.Controls.Add($topNav)
$HostPanel.Controls.Add($root)
& $rearrangeCard
$btnNext.BringToFront()
}
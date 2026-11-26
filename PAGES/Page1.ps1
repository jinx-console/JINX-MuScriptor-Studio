Register-StudioPage -PageId "page1" -Builder {
    param($Container, $Theme, $Session)
    $t = $global:CurrentTheme; $global:StudioMixSnapshot = $null; $global:StudioMixerState = $null; $global:StudioTrackScrollY = 0; $global:StudioActiveTrackIndex = -1
    $root = New-Object System.Windows.Forms.Panel; $root.Dock = "Fill"; $root.BackColor = $t.BgMain
    $center = New-Object System.Windows.Forms.Panel; $center.Size = New-Object System.Drawing.Size(700, 446); $center.BackColor = [System.Drawing.Color]::Transparent

    $logoSt = @{ Phase = 0.0 }
    $logoBox = New-Object DoubleBufferedPanel
    $logoBox.Bounds = New-Object System.Drawing.Rectangle(90, 6, 520, 168)
    $logoBox.BackColor = [System.Drawing.Color]::Transparent; $logoBox.Visible = $false
    $logoBox.Add_Paint({
        param($s, $e)
        $th = $global:CurrentTheme; $g = $e.Graphics
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit
        $ph = [double]$logoSt.Phase

        # 1. Слева: 5 плавно дышащих столбиков звуковой волны
        $barSpecs = @(
            @{ H = 36.0; Off = 0.0; Col = $th.AccentRed },
            @{ H = 58.0; Off = 1.1; Col = $th.TextPrimary },
            @{ H = 72.0; Off = 2.2; Col = $th.AccentRed },
            @{ H = 52.0; Off = 3.3; Col = $th.TextMuted },
            @{ H = 34.0; Off = 4.4; Col = $th.AccentRed }
        )
        for ($i = 0; $i -lt 5; $i++) {
            $sp = $barSpecs.Get($i)
            $mul = 0.62 + 0.38 * ((1.0 + [Math]::Sin($ph + $sp.Off)) * 0.5)
            $bh = [float]($sp.H * $mul)
            $bx = [float](34 + $i * 12)
            $by = [float](84.0 - ($bh * 0.5))
            $brB = New-Object System.Drawing.SolidBrush($sp.Col)
            $g.FillRectangle($brB, $bx, $by, 6.5, $bh)
            $brB.Dispose()
        }
        $fTitle = New-Object System.Drawing.Font("Segoe UI", 42, [System.Drawing.FontStyle]::Bold)
        $fSub   = New-Object System.Drawing.Font("Segoe UI", 11.5, [System.Drawing.FontStyle]::Bold)
        $brAcc  = New-Object System.Drawing.SolidBrush($th.AccentRed)
        $brTxt  = New-Object System.Drawing.SolidBrush($th.TextPrimary)
        $brMut  = New-Object System.Drawing.SolidBrush($th.TextMuted)
        $g.DrawString("J I N X", $fTitle, $brAcc, 114, 18)
        $penStaff = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(130, $th.TextMuted), 1.2)
        for ($ln = 0; $ln -lt 5; $ln++) {
            $ly = [float](96 + $ln * 5.5)
            $g.DrawLine($penStaff, 120.0, $ly, 476.0, $ly)
        }
        $penStem = New-Object System.Drawing.Pen($th.TextPrimary, 1.8)
        $notes = @(
            @{ X = 332.0; Y = 107.0; Off = 0.0 },
            @{ X = 378.0; Y = 99.0;  Off = 1.6 },
            @{ X = 426.0; Y = 112.0; Off = 3.2 }
        )
        foreach ($nt in $notes) {
            $ny = [float]($nt.Y + [Math]::Sin($ph * 1.2 + $nt.Off) * 2.0)
            $nx = [float]$nt.X
            $g.FillEllipse($brAcc, ($nx - 5.5), ($ny - 4.0), 11.0, 8.0)
            $g.DrawLine($penStem, ($nx + 4.5), $ny, ($nx + 4.5), ($ny - 22.0))
        }
        $g.DrawString("M U S C R I P T O R   S T U D I O", $fSub, $brTxt, 120, 130)
        $fTitle.Dispose(); $fSub.Dispose(); $brAcc.Dispose(); $brTxt.Dispose(); $brMut.Dispose(); $penStaff.Dispose(); $penStem.Dispose()
    }.GetNewClosure())

    $lblSub = New-Object System.Windows.Forms.Label; $lblSub.Text = (T "P1HeroSub"); $lblSub.Font = New-Object System.Drawing.Font("Segoe UI", 10.5)
    $lblSub.ForeColor = $t.TextMuted; $lblSub.BackColor = [System.Drawing.Color]::Transparent; $lblSub.TextAlign = "MiddleCenter"; $lblSub.Bounds = New-Object System.Drawing.Rectangle(0, 180, 700, 24)

    function script:Lerp-StudioColor { param([System.Drawing.Color]$C1, [System.Drawing.Color]$C2, [double]$Ratio) return [System.Drawing.Color]::FromArgb(255, [int]([Math]::Round($C1.R + ($C2.R - $C1.R) * $Ratio)), [int]([Math]::Round($C1.G + ($C2.G - $C1.G) * $Ratio)), [int]([Math]::Round($C1.B + ($C2.B - $C1.B) * $Ratio))) }

    $cardY = 218
    $makeSmoothCard = {
        param([int]$X, [string]$Icon, [string]$TitleKey, [string]$DescKey, [scriptblock]$OnAction)
        $card = New-Object DoubleBufferedPanel; $card.Bounds = New-Object System.Drawing.Rectangle($X, $cardY, 315, 212); $card.Cursor = [System.Windows.Forms.Cursors]::Hand
        $card.Tag = @{ Hovered = $false; Progress = 0.0; Icon = $Icon; Title = (T $TitleKey); Desc = (T $DescKey) }
        $card.Add_Paint({
            param($s, $e); $m = $s.Tag; $th = $global:CurrentTheme; $g = $e.Graphics; $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit
            $brBg = New-Object System.Drawing.SolidBrush((Lerp-StudioColor $th.Surface $th.SurfaceAlt $m.Progress)); $g.FillRectangle($brBg, 0, 0, $s.Width, $s.Height); $brBg.Dispose()
            $pen = New-Object System.Drawing.Pen((Lerp-StudioColor $th.Border $th.TextMuted $m.Progress), 1); $g.DrawRectangle($pen, 0, 0, ($s.Width - 1), ($s.Height - 1)); $pen.Dispose()
            $fIco = New-Object System.Drawing.Font("Segoe UI Emoji", 28); $fTit = New-Object System.Drawing.Font("Segoe UI", 12.5, [System.Drawing.FontStyle]::Bold); $fDesc = New-Object System.Drawing.Font("Segoe UI", 9.5)
            $brAcc = New-Object System.Drawing.SolidBrush($th.AccentRed); $brTit = New-Object System.Drawing.SolidBrush($th.TextPrimary); $brDesc = New-Object System.Drawing.SolidBrush($th.TextMuted)
            $g.DrawString($m.Icon, $fIco, $brAcc, 20, 20); $g.DrawString($m.Title, $fTit, $brTit, [System.Drawing.RectangleF]::new(24, 80, 265, 32)); $g.DrawString($m.Desc, $fDesc, $brDesc, [System.Drawing.RectangleF]::new(24, 116, 265, 75))
            $fIco.Dispose(); $fTit.Dispose(); $fDesc.Dispose(); $brAcc.Dispose(); $brTit.Dispose(); $brDesc.Dispose()
        }.GetNewClosure())
        $card.Add_MouseEnter({ param($s, $e) $s.Tag.Hovered = $true })
        $card.Add_MouseLeave({ param($s, $e) $s.Tag.Hovered = $false })
        $card.Add_Click($OnAction); return $card
    }

    $cardAudio = & $makeSmoothCard 20 "🎙" "P1CardAudioTitle" "P1CardAudioDesc" { Navigate-StudioPage -TargetId "page2" }
    $cardMidi  = & $makeSmoothCard 365 "🎹" "P1CardMidiTitle" "P1CardMidiDesc" { $dlg = New-Object System.Windows.Forms.OpenFileDialog; $dlg.Filter = "MIDI файлы (*.mid;*.midi;*.kar;*.rmi)|*.mid;*.midi;*.kar;*.rmi|Все файлы (*.*)|*.*"; if ($dlg.ShowDialog() -eq "OK") { $Session.MidiPath = $dlg.FileName; $Session.AudioPath = ""; Navigate-StudioPage -TargetId "page4" } }

    $animTimer = New-Object System.Windows.Forms.Timer; $animTimer.Interval = 28
    $animTimer.Add_Tick({
        $logoSt.Phase += 0.07; if (-not $logoBox.IsDisposed) { $logoBox.Invalidate() }
        foreach ($c in $center.Controls) { if ($c -is [DoubleBufferedPanel] -and -not $c.IsDisposed -and $null -ne $c.Tag) { $m = $c.Tag; $target = if ($m.Hovered) { 1.0 } else { 0.0 }; if ([Math]::Abs($m.Progress - $target) -gt 0.01) { $step = if ($m.Hovered) { 0.14 } else { -0.10 }; $m.Progress = [Math]::Max(0.0, [Math]::Min(1.0, ($m.Progress + $step))); $c.Invalidate() } } }
    }.GetNewClosure())
    $animTimer.Start()
    $logoShowTimer = New-Object System.Windows.Forms.Timer
    $logoShowTimer.Interval = 120
    $logoShowTimer.Add_Tick({
        $logoShowTimer.Enabled = $false
        $logoShowTimer.Stop()
        $logoShowTimer.Dispose()
        if (-not $logoBox.IsDisposed) { $logoBox.Visible = $true; $logoBox.Invalidate() }
    }.GetNewClosure())
    $logoShowTimer.Start()
    $script:PageCleanup = { if ($animTimer) { $animTimer.Stop(); $animTimer.Dispose() } }

    $center.Controls.AddRange(@($logoBox, $lblSub, $cardAudio, $cardMidi)); $root.Controls.Add($center)
    $envBanner = New-StudioEnvBanner -Session $Session -OnOpenManager { [System.Windows.Forms.MessageBox]::Show("Открытие менеджера зависимостей...", "Jinx MuScriptor Studio") }; $root.Controls.Add($envBanner.Control)
    $root.Add_Resize({ $cx = [Math]::Max(10, [int](($root.ClientSize.Width - $center.Width) / 2)); $availH = $root.ClientSize.Height - $(if ($envBanner.Control.Visible) { $envBanner.Control.Height } else { 0 }); $cy = [Math]::Max(8, [int](($availH - $center.Height) / 2)); $center.Location = New-Object System.Drawing.Point($cx, $cy) }.GetNewClosure())
    $Container.Controls.Add($root)

    if (-not $Session.ContainsKey("EnvChecked") -or -not $Session.EnvChecked) {
        $global:StudioDeferPageReady = $true; Set-StudioSpinnerText "Проверка окружения из config\deps.ini..."
        $envInitTimer = New-Object System.Windows.Forms.Timer; $envInitTimer.Interval = 35
        $envInitTimer.Add_Tick({ $envInitTimer.Enabled = $false; $envInitTimer.Stop(); $envInitTimer.Dispose(); try { $Session.EnvInfo = Find-StudioEnvironment -OnProgress { param([string]$StepMsg) Set-StudioSpinnerText $StepMsg } } catch {}; $Session.EnvChecked = $true; & $envBanner.Refresh; $root.PerformLayout(); Set-StudioPageReady }.GetNewClosure())
        $envInitTimer.Start()
    } else { & $envBanner.Refresh; $root.PerformLayout() }
}

$global:StudioBgCache = @{}

function global:Draw-StudioCoverBackground {
    param(
        [System.Drawing.Graphics]$Graphics,
        [System.Drawing.Rectangle]$Bounds,
        [string]$IniKeyImage,
        [string]$IniKeyOpacity,
        [System.Drawing.Color]$BaseColor
    )
    if ($Bounds.Width -le 0 -or $Bounds.Height -le 0) { return }
    $brBase = New-Object System.Drawing.SolidBrush($BaseColor)
    $Graphics.FillRectangle($brBase, $Bounds)
    $brBase.Dispose()

    $appRoot = if ($global:BaseDir) { $global:BaseDir } else { "C:\MuScriptor_Console" }
    $uiPath  = Join-Path $appRoot "config\ui.ini"
    if (-not (Test-Path -LiteralPath $uiPath)) { return }

    $bgCfg = Read-SingleIniSection -FilePath $uiPath -TargetSection "Backgrounds"
    $relImg = $bgCfg[$IniKeyImage]
    if ([string]::IsNullOrWhiteSpace($relImg)) { return }

    $fullImg = if ([System.IO.Path]::IsPathRooted($relImg)) { $relImg.Trim() } else { Join-Path $appRoot $relImg.Trim() }
    if (-not (Test-Path -LiteralPath $fullImg)) { return }

    $img = $null
    if ($global:StudioBgCache.ContainsKey($fullImg)) {
        $img = $global:StudioBgCache[$fullImg]
    } else {
        try {
            $bytes = [System.IO.File]::ReadAllBytes($fullImg)
            $ms = New-Object System.IO.MemoryStream(,$bytes)
            $img = [System.Drawing.Image]::FromStream($ms)
            $global:StudioBgCache[$fullImg] = $img
        } catch { $img = $null }
    }
    if ($null -eq $img -or $img.Width -le 0 -or $img.Height -le 0) { return }

    $op = 0.20
    if ($bgCfg[$IniKeyOpacity]) {
        $parsed = 0.0
        if ([double]::TryParse(($bgCfg[$IniKeyOpacity].Trim() -replace ',', '.'), [System.Globalization.NumberStyles]::Float, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$parsed)) {
            $op = [Math]::Max(0.02, [Math]::Min(0.95, $parsed))
        }
    }

    $scale = [Math]::Max(($Bounds.Width / [double]$img.Width), ($Bounds.Height / [double]$img.Height))
    $dw = [int][Math]::Ceiling($img.Width * $scale)
    $dh = [int][Math]::Ceiling($img.Height * $scale)
    $dx = $Bounds.X + [int](($Bounds.Width - $dw) / 2)
    $dy = $Bounds.Y + [int](($Bounds.Height - $dh) / 2)

    $Graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $Graphics.DrawImage($img, $dx, $dy, $dw, $dh)

    $veilAlpha = [int][Math]::Round((1.0 - $op) * 255.0)
    $brVeil = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb($veilAlpha, $BaseColor))
    $Graphics.FillRectangle($brVeil, $Bounds)
    $brVeil.Dispose()
}

function global:Draw-StudioJinxConsoleWatermark {
    param(
        [System.Drawing.Graphics]$Graphics,
        [System.Drawing.Rectangle]$Bounds
    )
    if ($Bounds.Width -lt 160 -or $Bounds.Height -lt 70) { return }
    $appRoot = if ($global:BaseDir) { $global:BaseDir } else { "C:\MuScriptor_Console" }
    $uiPath  = Join-Path $appRoot "config\ui.ini"
    $op = 0.16
    if (Test-Path -LiteralPath $uiPath) {
        $bgCfg = Read-SingleIniSection -FilePath $uiPath -TargetSection "Backgrounds"
        if ($bgCfg["ConsoleLogoOpacity"]) {
            $parsed = 0.0
            if ([double]::TryParse(($bgCfg["ConsoleLogoOpacity"].Trim() -replace ',', '.'), [System.Globalization.NumberStyles]::Float, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$parsed)) {
                $op = [Math]::Max(0.0, [Math]::Min(0.85, $parsed))
            }
        }
    }
    if ($op -le 0.01) { return }
    $a = [int][Math]::Round($op * 255.0)
    $aLine = [Math]::Min(255, [int][Math]::Round($a * 1.15))
    $th = $global:CurrentTheme
    $cAcc = if ($th) { [System.Drawing.Color]::FromArgb($a, $th.AccentRed) }   else { [System.Drawing.Color]::FromArgb($a, 220, 38, 38) }
    $cTxt = if ($th) { [System.Drawing.Color]::FromArgb($a, $th.TextPrimary) } else { [System.Drawing.Color]::FromArgb($a, 226, 232, 240) }
    $cMut = if ($th) { [System.Drawing.Color]::FromArgb($aLine, $th.TextMuted) } else { [System.Drawing.Color]::FromArgb($aLine, 148, 163, 184) }
    $stAll = $Graphics.Save()
    $Graphics.SmoothingMode     = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $Graphics.PixelOffsetMode   = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $Graphics.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
    # Строго пропорциональный масштаб 1:1 по высоте консоли (84% от верха до низа)
    $nativeW = 450.0
    $nativeH = 136.0
    $scaleH  = ($Bounds.Height * 0.84) / $nativeH
    $scaleW  = ($Bounds.Width  * 0.90) / $nativeW
    $scale   = [Math]::Min($scaleH, $scaleW)
    $cx = [float]($Bounds.X + $Bounds.Width * 0.5 - ($nativeW * 0.5 * $scale))
    $cy = [float]($Bounds.Y + $Bounds.Height * 0.5 - ($nativeH * 0.5 * $scale))
    $Graphics.TranslateTransform($cx, $cy)
    $Graphics.ScaleTransform([float]$scale, [float]$scale)
    $brAcc = New-Object System.Drawing.SolidBrush($cAcc)
    $brTxt = New-Object System.Drawing.SolidBrush($cTxt)
    $brMut = New-Object System.Drawing.SolidBrush($cMut)
    # 1. Слева: 5 строгих вертикальных столбиков звуковой волны (как на Page 1)
    $bars = @(
        @{ H = 34.0; Br = $brAcc },
        @{ H = 56.0; Br = $brTxt },
        @{ H = 72.0; Br = $brAcc },
        @{ H = 50.0; Br = $brMut },
        @{ H = 32.0; Br = $brAcc }
    )
    for ($i = 0; $i -lt 5; $i++) {
        $bItem = $bars.Get($i)
        $bh = [float]$bItem.H
        $bx = [float](14.0 + $i * 12.0)
        $by = [float](68.0 - ($bh * 0.5))
        $Graphics.FillRectangle($bItem.Br, $bx, $by, 6.5, $bh)
    }
    # 2. Справа: J I N X + 5-линейный нотный стан с тремя нотами + MUSCRIPTOR STUDIO
    $fTitle = New-Object System.Drawing.Font("Segoe UI", 40, [System.Drawing.FontStyle]::Bold)
    $fSub   = New-Object System.Drawing.Font("Segoe UI", 11.0, [System.Drawing.FontStyle]::Bold)
    $Graphics.DrawString("J I N X", $fTitle, $brAcc, 94.0, 4.0)
    $penStaff = New-Object System.Drawing.Pen($cMut, 1.2)
    for ($ln = 0; $ln -lt 5; $ln++) {
        $ly = [float](80.0 + $ln * 5.2)
        $Graphics.DrawLine($penStaff, 100.0, $ly, 436.0, $ly)
    }
    $penStem = New-Object System.Drawing.Pen($cTxt, 1.8)
    $notes = @(
        @{ X = 304.0; Y = 90.0 },
        @{ X = 348.0; Y = 82.0 },
        @{ X = 394.0; Y = 95.0 }
    )
    foreach ($nt in $notes) {
        $nx = [float]$nt.X; $ny = [float]$nt.Y
        $Graphics.FillEllipse($brAcc, ($nx - 5.2), ($ny - 3.8), 10.4, 7.6)
        $Graphics.DrawLine($penStem, ($nx + 4.2), $ny, ($nx + 4.2), ($ny - 20.0))
    }
    $Graphics.DrawString("M U S C R I P T O R   S T U D I O", $fSub, $brTxt, 100.0, 112.0)
    $fTitle.Dispose(); $fSub.Dispose(); $penStaff.Dispose(); $penStem.Dispose()
    $brAcc.Dispose(); $brTxt.Dispose(); $brMut.Dispose()
    $Graphics.Restore($stAll)
}function global:New-StudioBgConsoleCanvas {
    param(
        [System.Drawing.Color]$BaseBgColor,
        [System.Drawing.Color]$DefaultTextColor,
        [float]$FontSize = 8.5
    )

    $wrap = New-Object DoubleBufferedPanel
    $wrap.BackColor = $BaseBgColor

    $vSbObj = New-StudioScrollBar -Orientation "Vertical" -Thickness 9
    $vSb = $vSbObj.Control
    $vSb.Dock = "Right"
    $vSb.Visible = $false
    $wrap.Controls.Add($vSb)

    $view = New-Object DoubleBufferedPanel
    $view.Dock = "Fill"
    $view.BackColor = $BaseBgColor
    $wrap.Controls.Add($view)
    $view.BringToFront()

    $font = New-Object System.Drawing.Font("Consolas", $FontSize)
    $state = @{
        Items     = (New-Object System.Collections.Generic.List[object])
        ScrollRow = 0
        MaxLines  = 500
    }

    $ctx = New-Object System.Windows.Forms.ContextMenuStrip
    $miCopyAll = $ctx.Items.Add("Копировать весь лог")
    $miCopyAll.Add_Click({
        if ($state.Items.Count -gt 0) {
            $allTxt = ($state.Items | ForEach-Object { $_.Text }) -join [Environment]::NewLine
            [System.Windows.Forms.Clipboard]::SetText($allTxt)
        }
    }.GetNewClosure())
    $miCopyLast = $ctx.Items.Add("Копировать последнюю строку")
    $miCopyLast.Add_Click({
        if ($state.Items.Count -gt 0) {
            [System.Windows.Forms.Clipboard]::SetText($state.Items[$state.Items.Count - 1].Text)
        }
    }.GetNewClosure())
    $view.TabStop = $true; $view.Add_Click({ $view.Focus() }.GetNewClosure()); $view.Add_KeyDown({ param($s,$e); if ($e.Control -and $e.KeyCode -eq "C" -and $state.Items.Count -gt 0) { [System.Windows.Forms.Clipboard]::SetText((($state.Items | ForEach-Object { $_.Text }) -join [Environment]::NewLine)) } }.GetNewClosure()); $view.ContextMenuStrip = $ctx

    $syncScroll = {
        param([bool]$StickBottom = $false)
        $lineH = [Math]::Max(15, [int]($font.Height + 2))
        $visRows = [Math]::Max(1, [int][Math]::Floor(($view.ClientSize.Height - 10) / $lineH))
        $maxOff = [Math]::Max(0, ($state.Items.Count - $visRows))
        $vSb.Visible = ($maxOff -gt 0)
        if ($StickBottom -or $state.ScrollRow -gt $maxOff) { $state.ScrollRow = $maxOff }
        if ($state.ScrollRow -lt 0) { $state.ScrollRow = 0 }
        if ($maxOff -gt 0) {
            $vSbObj.State.LargeChange = $visRows
            & $vSbObj.SetRange $maxOff $state.ScrollRow
        } else {
            & $vSbObj.SetRange 0 0
        }
        $view.Invalidate()
    }.GetNewClosure()

    $vSbObj.State.OnScroll = {
        param($s, $e)
        $state.ScrollRow = [int]$e.NewValue
        $view.Invalidate()
    }.GetNewClosure()

    $view.Add_MouseWheel({
        param($s, $e)
        if (-not $vSb.Visible) { return }
        $delta = if ($e.Delta -lt 0) { 3 } else { -3 }
        $state.ScrollRow = [Math]::Max(0, [Math]::Min([int]$vSbObj.State.Maximum, ($state.ScrollRow + $delta)))
        & $vSbObj.SetRange ([int]$vSbObj.State.Maximum) $state.ScrollRow
        $view.Invalidate()
    }.GetNewClosure())

    $view.Add_Resize({ & $syncScroll $false }.GetNewClosure())

    $view.Add_Paint({
        param($s, $e)
        $g = $e.Graphics
        $rect = New-Object System.Drawing.Rectangle(0, 0, $s.ClientSize.Width, $s.ClientSize.Height)
        Draw-StudioCoverBackground -Graphics $g -Bounds $rect -IniKeyImage "ConsoleBgImage" -IniKeyOpacity "ConsoleBgOpacity" -BaseColor $BaseBgColor; Draw-StudioJinxConsoleWatermark -Graphics $g -Bounds $rect

        $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit
        $lineH = [Math]::Max(15, [int]($font.Height + 2))
        $y = 6
        $maxW = [Math]::Max(40, ($s.ClientSize.Width - 14))
        $sf = New-Object System.Drawing.StringFormat([System.Drawing.StringFormatFlags]::NoWrap)
        $sf.Trimming = [System.Drawing.StringTrimming]::EllipsisCharacter

        for ($i = $state.ScrollRow; $i -lt $state.Items.Count; $i++) {
            if ($y -gt $s.ClientSize.Height) { break }
            $it = $state.Items[$i]
            $br = New-Object System.Drawing.SolidBrush($it.Color)
            $rLine = New-Object System.Drawing.RectangleF(8, $y, $maxW, $lineH)
            $g.DrawString($it.Text, $font, $br, $rLine, $sf)
            $br.Dispose()
            $y += $lineH
        }
        $sf.Dispose()
    }.GetNewClosure())

    $appendFn = {
        param([string]$Text, [System.Drawing.Color]$Color)
        if ($view.IsDisposed) { return }
        $subLines = $Text -split "\r?\n"
        foreach ($sl in $subLines) {
            if ($state.Items.Count -ge $state.MaxLines) { $state.Items.RemoveAt(0) }
            $state.Items.Add(@{ Text = $sl; Color = $Color })
        }
        & $syncScroll $true
    }.GetNewClosure()

    $clearFn = {
        $state.Items.Clear()
        $state.ScrollRow = 0
        & $syncScroll $false
    }.GetNewClosure()

    return @{
        Control = $wrap
        Append  = $appendFn
        Clear   = $clearFn; GetText = { (($state.Items | ForEach-Object { $_.Text }) -join [Environment]::NewLine) }.GetNewClosure()
    }
}

function global:New-StudioDownloadConsole {
    param([int]$Height = 160)

    $t = $global:CurrentTheme



$cBg   = [System.Drawing.Color]::FromArgb(18, 20, 26)
$cHdr  = [System.Drawing.Color]::FromArgb(26, 29, 38)
$cTxt  = [System.Drawing.Color]::FromArgb(215, 224, 235)
$cOk   = [System.Drawing.Color]::FromArgb(34, 197, 94)
$cWarn = [System.Drawing.Color]::FromArgb(245, 158, 11)
$cErr  = [System.Drawing.Color]::FromArgb(239, 68, 68)
$cAcc  = if ($t) { $t.AccentRed } else { [System.Drawing.Color]::FromArgb(220, 38, 38) }
$root = New-Object System.Windows.Forms.Panel
$root.Height = $Height
$root.BackColor = $cBg
$root.Add_Paint({
param($s, $e)
$bCol = if ($global:CurrentTheme) { $global:CurrentTheme.Border } else { [System.Drawing.Color]::FromArgb(60, 65, 80) }
$pen = New-Object System.Drawing.Pen($bCol, 1)
$e.Graphics.DrawRectangle($pen, 0, 0, ($s.ClientSize.Width - 1), ($s.ClientSize.Height - 1))
$pen.Dispose()
})
$statBar = New-Object System.Windows.Forms.Panel
$statBar.Dock = "Top"
$statBar.Height = 32
$statBar.BackColor = $cHdr
$statState = @{ Percent = 0.0; Indeterminate = $false }
$lblStatLeft = New-Object System.Windows.Forms.Label
$lblStatLeft.Text = "Ожидание задачи..."
$lblStatLeft.Font = New-Object System.Drawing.Font("Segoe UI", 8.5, [System.Drawing.FontStyle]::Bold)
$lblStatLeft.ForeColor = $cTxt
$lblStatLeft.Location = New-Object System.Drawing.Point(10, 7)
$lblStatLeft.Size = New-Object System.Drawing.Size(270, 18)
$lblStatLeft.AutoEllipsis = $true
$lblStatRight = New-Object System.Windows.Forms.Label
$lblStatRight.Text = "0.0 / 0.0 МБ  •  0.0 МБ/с  •  00:00"
$lblStatRight.Font = New-Object System.Drawing.Font("Consolas", 8.5)
$lblStatRight.ForeColor = $cWarn
$lblStatRight.TextAlign = "MiddleRight"
$lblStatRight.Anchor = "Top, Right"
$lblStatRight.Size = New-Object System.Drawing.Size(320, 20)
$lblStatRight.Location = New-Object System.Drawing.Point(($statBar.Width - 330), 6)
$statBar.Add_Resize({ $lblStatRight.Location = New-Object System.Drawing.Point(($statBar.ClientSize.Width - 330), 6) }.GetNewClosure())
$statBar.Controls.AddRange(@($lblStatLeft, $lblStatRight))
$pBar = New-Object DoubleBufferedPanel
$pBar.Dock = "Top"
$pBar.Height = 4
$pBar.BackColor = [System.Drawing.Color]::FromArgb(38, 42, 54)
$pBar.Add_Paint({
param($s, $e)
$w = $s.ClientSize.Width; $h = $s.ClientSize.Height
if ($w -le 0) { return }
$br = New-Object System.Drawing.SolidBrush($cAcc)
if ($statState.Indeterminate) {
$segW = [int]($w * 0.28)
$posX = [int](($statState.Percent % 1.0) * ($w + $segW)) - $segW
$e.Graphics.FillRectangle($br, $posX, 0, $segW, $h)
} else {
$fillW = [int]([Math]::Max(0, [Math]::Min($w, ($w * ($statState.Percent / 100.0)))))
if ($fillW -gt 0) { $e.Graphics.FillRectangle($br, 0, 0, $fillW, $h) }
}
$br.Dispose()
}.GetNewClosure())
$bgCon = New-StudioBgConsoleCanvas -BaseBgColor $cBg -DefaultTextColor $cTxt -FontSize 8.5
$bgCon.Control.Dock = "Fill"
$root.Controls.Add($bgCon.Control)
$root.Controls.Add($pBar)
$root.Controls.Add($statBar)
$writeLine = {
param([string]$Msg, [string]$Level = "info")
$col = switch ($Level) {
"ok"   { $cOk }
"warn" { $cWarn }
"err"  { $cErr }
default { $cTxt }
}
& $bgCon.Append $Msg $col
}.GetNewClosure()
$clearFn = {
& $bgCon.Clear
$lblStatLeft.Text  = "Ожидание задачи..."
$lblStatRight.Text = "0.0 / 0.0 МБ  •  0.0 МБ/с  •  00:00"
$statState.Percent = 0.0
$statState.Indeterminate = $false
$pBar.Invalidate()
}.GetNewClosure()
$downloadFileFn = {
        param([string]$Url, [string]$DestPath, [string]$Title = "")
        $dispTitle = if ($Title) { $Title } else { [System.IO.Path]::GetFileName($DestPath) }
        $lblStatLeft.Text = "Подключение: $dispTitle..."
        $statState.Indeterminate = $true
        $statState.Percent = 0.0
        $pBar.Invalidate()
        & $writeLine "⬇ Загрузка: $dispTitle" "info"
        & $writeLine "   URL: $Url" "info"
        $destDir = [System.IO.Path]::GetDirectoryName($DestPath)
        if (-not (Test-Path -LiteralPath $destDir)) { New-Item -ItemType Directory -Path $destDir -Force | Out-Null }
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $wc = New-Object System.Net.WebClient
        $wc.Headers.Add("User-Agent", "MuScriptorStudio/1.0")
        $dlState = @{ Done = $false; ErrMsg = $null; Recv = 0L; Total = 0L; Pct = 0 }
        $evProg = Register-ObjectEvent -InputObject $wc -EventName DownloadProgressChanged -Action {
            $dlState.Recv  = $EventArgs.BytesReceived
            $dlState.Total = $EventArgs.TotalBytesToReceive
            $dlState.Pct   = $EventArgs.ProgressPercentage
        }
        $evDone = Register-ObjectEvent -InputObject $wc -EventName DownloadFileCompleted -Action {
            if ($EventArgs.Error) {
                $msg = $EventArgs.Error.Message
                if ($EventArgs.Error.InnerException) { $msg += " (" + $EventArgs.Error.InnerException.Message + ")" }
                $dlState.ErrMsg = $msg
            } elseif ($EventArgs.Cancelled) {
                $dlState.ErrMsg = "Загрузка отменена"
            }
            $dlState.Done = $true
        }
        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        try {
            $wc.DownloadFileAsync([Uri]$Url, $DestPath)
            while (-not $dlState.Done) {
                $sec = [Math]::Max(0.1, $sw.Elapsed.TotalSeconds)
                $timeStr = "{0:00}:{1:00}" -f [int]$sw.Elapsed.TotalMinutes, $sw.Elapsed.Seconds
                if ($dlState.Recv -gt 0) {
                    $dlMB = $dlState.Recv / 1MB
                    $speedMB = $dlMB / $sec
                    if ($dlState.Total -gt 0) {
                        $statState.Indeterminate = $false
                        $totMB = $dlState.Total / 1MB
                        $pct = [Math]::Min(100.0, ($dlState.Recv * 100.0 / $dlState.Total))
                        $statState.Percent = $pct
                        $lblStatLeft.Text = ("Загрузка: {0} ({1:0}%)" -f $dispTitle, $pct)
                        $lblStatRight.Text = ("{0:0.0} / {1:0.0} МБ  •  {2:0.0} МБ/с  •  {3}" -f $dlMB, $totMB, $speedMB, $timeStr)
                    } else {
                        $statState.Indeterminate = $true
                        $statState.Percent += 0.04
                        $lblStatLeft.Text = "Загрузка: $dispTitle"
                        $lblStatRight.Text = ("{0:0.0} МБ  •  {1:0.0} МБ/с  •  {2}" -f $dlMB, $speedMB, $timeStr)
                    }
                } else {
                    $statState.Indeterminate = $true
                    $statState.Percent += 0.04
                    $lblStatRight.Text = "Ожидание ответа...  •  $timeStr"
                }
                $pBar.Invalidate()
                [System.Windows.Forms.Application]::DoEvents()
                Start-Sleep -Milliseconds 20
            }
        } finally {
            try { Unregister-Event -SourceIdentifier $evProg.Name -ErrorAction SilentlyContinue } catch {}
            try { Unregister-Event -SourceIdentifier $evDone.Name -ErrorAction SilentlyContinue } catch {}
            try { $wc.Dispose() } catch {}
            $sw.Stop()
        }
        $statState.Indeterminate = $false
        if ($null -eq $dlState.ErrMsg -and (Test-Path -LiteralPath $DestPath)) {
            $statState.Percent = 100.0
            $pBar.Invalidate()
            $lblStatLeft.Text = "✓ Загружено: $dispTitle"
            & $writeLine "✓ Файл сохранён: $DestPath" "ok"
            return $true
        } else {
            $statState.Percent = 0.0
            $pBar.Invalidate()
            $errText = if ($dlState.ErrMsg) { $dlState.ErrMsg } else { "Неизвестная ошибка загрузки" }
            $lblStatLeft.Text = "✕ Ошибка загрузки"
            & $writeLine "✕ Ошибка скачивания ($dispTitle): $errText" "err"
            return $false
        }
    }.GetNewClosure()
    $runProcessFn = {
        param([string]$ExePath, [string[]]$ArgsList, [string]$WorkDir = "", [string]$Title = "Выполнение задачи...")
        $lblStatLeft.Text = $Title
        $statState.Indeterminate = $true
        $statState.Percent = 0.0
        $pBar.Invalidate()
        & $writeLine "> $Title" "info"
        $qLines = [System.Collections.Concurrent.ConcurrentQueue[string]]::new()
        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        $proc = $null; $evOut = $null; $evErr = $null
        try {
            $psi = New-Object System.Diagnostics.ProcessStartInfo
            $psi.FileName = $ExePath
            $psi.Arguments = ($ArgsList -join " ")
            if ($WorkDir -and (Test-Path -LiteralPath $WorkDir)) { $psi.WorkingDirectory = $WorkDir }
            $psi.UseShellExecute = $false
            $psi.CreateNoWindow  = $true
            $psi.RedirectStandardOutput = $true
            $psi.RedirectStandardError  = $true
            $psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
            $psi.StandardErrorEncoding  = [System.Text.Encoding]::UTF8
            $proc = New-Object System.Diagnostics.Process
            $proc.StartInfo = $psi
            $proc.EnableRaisingEvents = $true
            $evOut = Register-ObjectEvent -InputObject $proc -EventName OutputDataReceived -MessageData $qLines -Action {
                if ($null -ne $EventArgs.Data) { $Event.MessageData.Enqueue("O|" + $EventArgs.Data) }
            }
            $evErr = Register-ObjectEvent -InputObject $proc -EventName ErrorDataReceived -MessageData $qLines -Action {
                if ($null -ne $EventArgs.Data) { $Event.MessageData.Enqueue("E|" + $EventArgs.Data) }
            }
            [void]$proc.Start()
            $proc.BeginOutputReadLine()
            $proc.BeginErrorReadLine()
            while (-not $proc.HasExited) {
                $item = $null
                $burst = 0
                while ($burst -lt 40 -and $qLines.TryDequeue([ref]$item)) {
                    $burst++
                    if ($item.StartsWith("E|")) {
                        $msg = $item.Substring(2)
                        if ($msg) { & $writeLine $msg "warn" }
                    } else {
                        $msg = $item.Substring(2)
                        if ($msg) { & $writeLine $msg "info" }
                    }
                }
                $statState.Percent += 0.04
                $timeStr = "{0:00}:{1:00}" -f [int]$sw.Elapsed.TotalMinutes, $sw.Elapsed.Seconds
                $lblStatRight.Text = "Выполняется...  •  $timeStr"
                $pBar.Invalidate()
                [System.Windows.Forms.Application]::DoEvents()
                Start-Sleep -Milliseconds 20
            }
            Start-Sleep -Milliseconds 60
            $item = $null
            while ($qLines.TryDequeue([ref]$item)) {
                if ($item.StartsWith("E|")) {
                    $msg = $item.Substring(2); if ($msg) { & $writeLine $msg "warn" }
                } else {
                    $msg = $item.Substring(2); if ($msg) { & $writeLine $msg "info" }
                }
            }
            $sw.Stop()
$timeStr = "{0:00}:{1:00}" -f [int]$sw.Elapsed.TotalMinutes, $sw.Elapsed.Seconds
$statState.Indeterminate = $false
$statState.Percent = 100.0
$pBar.Invalidate()
if ($proc.ExitCode -eq 0) {
$lblStatLeft.Text  = "✓ Готово: $Title"
$lblStatRight.Text = "Завершено успешно  •  $timeStr"
& $writeLine "✓ Успешно завершено за $timeStr" "ok"
return $true
} else {
$lblStatLeft.Text  = "✕ Ошибка (код $($proc.ExitCode))"
$lblStatRight.Text = "Код: $($proc.ExitCode)  •  $timeStr"
& $writeLine "✕ Процесс завершился с кодом $($proc.ExitCode)" "err"
return $false
}
} catch {
$sw.Stop()
$statState.Indeterminate = $false
$pBar.Invalidate()
& $writeLine "✕ Ошибка запуска: $($_.Exception.Message)" "err"
return $false
} finally {
if ($evOut) { try { Unregister-Event -SourceIdentifier $evOut.Name -ErrorAction SilentlyContinue } catch {} }
if ($evErr) { try { Unregister-Event -SourceIdentifier $evErr.Name -ErrorAction SilentlyContinue } catch {} }
if ($proc)  { try { $proc.Dispose() } catch {} }
}
}.GetNewClosure()
    return @{
Control      = $root
WriteLine    = $writeLine
Clear        = $clearFn
DownloadFile = $downloadFileFn
RunProcess   = $runProcessFn
}
}
Register-StudioPage -PageId "page3" -Builder {
    param($HostPanel, $Theme, $Session)

    if (-not $Session.ContainsKey("EnvChecked") -or -not $Session.EnvChecked) {
        $Session.EnvInfo    = Find-StudioEnvironment
        $Session.EnvChecked = $true
    }

    $appRoot = $localRoot = Split-Path $PSScriptRoot -Parent
    if ([string]::IsNullOrWhiteSpace($appRoot) -or -not (Test-Path $appRoot)) {
        throw "КРИТИЧЕСКАЯ ОШИБКА: Не удалось определить корневую папку проекта!"
    }

    $t = $global:CurrentTheme

    $secColors = Read-SingleIniSection -FilePath (Join-Path $script:CfgDir "themes.ini") -TargetSection $t.Id
    $cBg     = Parse-IniRgb $secColors.ConsoleBg     ([System.Drawing.Color]::FromArgb(20, 22, 28))
    $cTxt    = Parse-IniRgb $secColors.ConsoleText   ([System.Drawing.Color]::FromArgb(215, 222, 232))
    $cOk     = Parse-IniRgb $secColors.ConsoleAccent ([System.Drawing.Color]::FromArgb(74, 222, 128))
    $cErr    = Parse-IniRgb $secColors.ConsoleError  ([System.Drawing.Color]::FromArgb(248, 113, 113))

    $root = New-Object System.Windows.Forms.Panel
    $root.Dock = "Fill"
    $root.BackColor = $t.BgMain

    # Верхняя панель навигации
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

    $btnBack = New-StudioButton -Text (T "P3BackSettings") -Width 126 -Height 28
    $btnBack.Location = New-Object System.Drawing.Point(16, 9)
    $topNav.Controls.Add($btnBack)

    # Центральная карточка процесса и мини-консоли
    $cardW = 720
    $cardH = 484
    $card = New-Object System.Windows.Forms.Panel
    $card.Size = New-Object System.Drawing.Size($cardW, $cardH)
    $card.BackColor = $t.Surface
    $card.Add_Paint({
        param($s, $e)
        $pen = New-Object System.Drawing.Pen($global:CurrentTheme.Border, 1)
        $e.Graphics.DrawRectangle($pen, 0, 0, ($s.Width - 1), ($s.Height - 1))
        $pen.Dispose()
    })

    $centerCard = {
        $cx = [Math]::Max(16, [int](($root.ClientSize.Width - $cardW) / 2))
        $cy = [Math]::Max(52, [int](($root.ClientSize.Height - $cardH + 30) / 2))
        $card.Location = New-Object System.Drawing.Point($cx, $cy)
    }.GetNewClosure()
    $root.Add_Resize($centerCard)

    # Заголовок и строка информации о файле
    $lblTitle = New-Object System.Windows.Forms.Label
    $lblTitle.Text = (T "P3Title")
    $lblTitle.Font = New-Object System.Drawing.Font("Segoe UI", 14.5, [System.Drawing.FontStyle]::Bold)
    $lblTitle.ForeColor = $t.TextPrimary
    $lblTitle.AutoSize = $true
    $lblTitle.Location = New-Object System.Drawing.Point(24, 18)

    $lblFileInfo = New-Object System.Windows.Forms.Label
    $audName = if ($Session.AudioPath) { [System.IO.Path]::GetFileName($Session.AudioPath) } else { "—" }
    $lblFileInfo.Text = "Файл: $audName   •   Режим: $($Session.Preset)"
    $lblFileInfo.Font = New-Object System.Drawing.Font("Segoe UI", 9)
    $lblFileInfo.ForeColor = $t.TextMuted
    $lblFileInfo.Location = New-Object System.Drawing.Point(24, 48)
    $lblFileInfo.Size = New-Object System.Drawing.Size(($cardW - 48), 20)

    # Полоса прогресса (реальные проценты по сегментам muscriptor + плавная анимация ожидания)
    $progState = @{ Pos = 0.0; Percent = -1; TotalChunks = 0; CurChunk = 0; Done = $false; Success = $false }
    $progBar = New-Object DoubleBufferedPanel
    $progBar.Location = New-Object System.Drawing.Point(24, 76)
    $progBar.Size = New-Object System.Drawing.Size(($cardW - 48), 10)
    $progBar.BackColor = $t.SurfaceAlt
    $progBar.Add_Paint({
        param($s, $e)
        $th = $global:CurrentTheme
        $g  = $e.Graphics
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias

        $penB = New-Object System.Drawing.Pen($th.Border, 1)
        $g.DrawRectangle($penB, 0, 0, ($s.Width - 1), ($s.Height - 1))
        $penB.Dispose()

        if ($progState.Done) {
            $col = if ($progState.Success) { $cOk } else { $cErr }
            $br  = New-Object System.Drawing.SolidBrush($col)
            $g.FillRectangle($br, 1, 1, ($s.Width - 2), ($s.Height - 2))
            $br.Dispose()
        } elseif ($progState.Percent -ge 0) {
            $fillW = [int](($s.Width - 2) * ([Math]::Min(100, $progState.Percent) / 100.0))
            if ($fillW -gt 0) {
                $br = New-Object System.Drawing.SolidBrush($th.AccentRed)
                $g.FillRectangle($br, 1, 1, $fillW, ($s.Height - 2))
                $br.Dispose()
            }
        } else {
            $segW = [int]($s.Width * 0.28)
            $xPos = [int](($s.Width - $segW) * ((1.0 + [Math]::Sin($progState.Pos)) / 2.0))
            $br   = New-Object System.Drawing.SolidBrush($th.AccentRed)
            $g.FillRectangle($br, $xPos, 1, $segW, ($s.Height - 2))
            $br.Dispose()
        }
    }.GetNewClosure())

    $lblStatus = New-Object System.Windows.Forms.Label
    $lblStatus.Text = (T "P3StatusRun")
    $lblStatus.Font = New-Object System.Drawing.Font("Segoe UI", 9, [System.Drawing.FontStyle]::Bold)
    $lblStatus.ForeColor = $t.TextPrimary
    $lblStatus.Location = New-Object System.Drawing.Point(24, 94)
    $lblStatus.Size = New-Object System.Drawing.Size(($cardW - 140), 20)

    $lblTimer = New-Object System.Windows.Forms.Label
    $lblTimer.Text = "00:00"
    $lblTimer.TextAlign = "MiddleRight"
    $lblTimer.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold)
    $lblTimer.ForeColor = $t.TextMuted
    $lblTimer.Location = New-Object System.Drawing.Point(($cardW - 110), 94)
    $lblTimer.Size = New-Object System.Drawing.Size(86, 20)

    # Студийная консоль вывода в реальном времени
    $consoleWrap = New-Object System.Windows.Forms.Panel
    $consoleWrap.Location = New-Object System.Drawing.Point(24, 122)
    $consoleWrap.Size = New-Object System.Drawing.Size(($cardW - 48), 278)
    $consoleWrap.BackColor = $cBg
    $consoleWrap.Padding = New-Object System.Windows.Forms.Padding(8)
    $consoleWrap.Add_Paint({
        param($s, $e)
        $pen = New-Object System.Drawing.Pen($global:CurrentTheme.Border, 1)
        $e.Graphics.DrawRectangle($pen, 0, 0, ($s.Width - 1), ($s.Height - 1))
        $pen.Dispose()
    })

    $p3ConObj = New-StudioBgConsoleCanvas -BaseBgColor $cBg -DefaultTextColor $cTxt -FontSize 9.0; $p3ConObj.Control.Dock = "Fill"; $consoleWrap.Controls.Add($p3ConObj.Control)

    # Нижние кнопки управления
    $btnStop = New-StudioButton -Text (T "P3BtnStop") -Width 140 -Height 36
    $btnStop.Location = New-Object System.Drawing.Point(24, 414)

    $btnRetry = New-StudioButton -Text (T "P3BtnRetry") -Width 210 -Height 36
    $btnRetry.Location = New-Object System.Drawing.Point(174, 414)
    $btnRetry.Visible = $false

    $btnPlayer = New-StudioButton -Text (T "P3BtnOpenPlayer") -Width 230 -Height 36 -Primary
    $btnPlayer.Location = New-Object System.Drawing.Point(($cardW - 254), 414)
    $btnPlayer.Visible = $false
















































    $lineQueue = [System.Collections.Concurrent.ConcurrentQueue[string]]::new()
    $procRef   = @{
        Proc    = $null
        OutEvt  = $null
        ErrEvt  = $null
        StartSw = [System.Diagnostics.Stopwatch]::StartNew()
    }

    $appendConsoleLine = { param([string]$Text, [System.Drawing.Color]$Color) & $p3ConObj.Append $Text $Color }.GetNewClosure()

    $startProcess = {
        & $p3ConObj.Clear
        $progState.Done        = $false
        $progState.Success     = $false
        $progState.Percent     = -1
        $progState.TotalChunks = 0
        $progState.CurChunk    = 0
        $btnStop.Visible   = $true
        $btnStop.Enabled   = $true
        $btnRetry.Visible  = $false
        $btnPlayer.Visible = $false
        $lblStatus.Text    = (T "P3StatusRun")
        $lblStatus.ForeColor = $global:CurrentTheme.TextPrimary
        $procRef.Stopped = $false; $procRef.StartSw.Restart()

        $audioIn = $Session.AudioPath
        $midiOut = $Session.MidiOutPath
        $preset  = $Session.Preset

        $envInfo = if ($Session.EnvInfo) { $Session.EnvInfo } else { Find-StudioEnvironment }
        $cfg     = $envInfo.Config

        if ([string]::IsNullOrWhiteSpace($envInfo.PythonExe) -or -not $envInfo.IsReady) {
            $reason = if ([string]::IsNullOrWhiteSpace($envInfo.PythonExe)) {
                "Не найден исполняемый файл ($($cfg.ProgramName) / $($cfg.ExeFilter))."
            } else {
                $miss = ($envInfo.MissingPackages | ForEach-Object { $_.PipName }) -join ", "
                "Не установлены обязательные модули из deps.ini: $miss."
            }
            & $appendConsoleLine "[ОШИБКА ОКРУЖЕНИЯ] $reason" $cErr
            $progState.Done    = $true
            $progState.Success = $false
            $btnStop.Visible   = $false
            $btnRetry.Text     = "⚙ Настроить окружение"
            $btnRetry.Visible  = $true
            $lblStatus.Text    = (T "P3StatusErr")
            $lblStatus.ForeColor = $cErr
            return
        }

        $btnRetry.Text = (T "P3BtnRetry")

        # Читаем отдельную папку с весами из config\deps.ini
        $modSec = Read-SingleIniSection -FilePath $cfg.IniPath -TargetSection "Models"
        $weightsRoot = if ($modSec.WeightsRoot -and (Test-Path $modSec.WeightsRoot)) {
            $modSec.WeightsRoot
        } else {
            Join-Path $env:USERPROFILE ".cache\huggingface\hub"
        }

        $wSt = Get-StudioModelWeightStatus -PresetKey $preset
        if (-not $wSt -or -not $wSt.Exists) {
            $missName = if ($wSt -and $wSt.FileName) { $wSt.FileName } else { $preset }
            & $appendConsoleLine "[БЛОКИРОВКА] Веса выбранной модели ($missName) не скачаны! Вернитесь назад и скачайте модель или выберите скачанную." $cErr
            $progState.Done    = $true
            $progState.Success = $false
            $btnStop.Visible   = $false
            $btnRetry.Visible  = $false
            $lblStatus.Text    = "Модель не скачана"
            $lblStatus.ForeColor = $cErr
            return
        }
        $modelName = if ($wSt -and $wSt.FileName) { $wSt.FileName } else { "medium" }

        $exeFile = $envInfo.PythonExe
        $exeArgs = $cfg.RunArgs
        if ($cfg.RunScript -and $envInfo.RunScriptPath) {
            $exeArgs = $exeArgs -replace '\{script\}', $envInfo.RunScriptPath
        }
        $exeArgs = $exeArgs -replace '\{audio\}',  $audioIn
        $exeArgs = $exeArgs -replace '\{midi\}',   $midiOut
        $exeArgs = $exeArgs -replace '\{preset\}', $preset
        $exeArgs = $exeArgs -replace '\{root\}',   $appRoot

        if ($modelName -ne "medium" -and $exeArgs -notmatch '--model') {
            $exeArgs += " --model $modelName"
        }
        
        
       if ($Session.Instruments -and $Session.Instruments.Count -gt 0) {
            $joinedInst = $Session.Instruments -join ","
            $exeArgs += " --instruments `"$joinedInst`" --detect-tempo false"
        }

        
 


        # Прозрачный вывод всех путей в консоль перед запуском
        & $appendConsoleLine "Среда Python : $exeFile" $cTxt
        & $appendConsoleLine "Папка весов  : $weightsRoot (модель: $modelName)" $cTxt
        & $appendConsoleLine "> Команда    : $exeFile $exeArgs`r`n" $cOk

        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName               = $exeFile
        $psi.Arguments              = $exeArgs
        $psi.WorkingDirectory       = $localRoot
        $psi.UseShellExecute        = $false
        $psi.CreateNoWindow         = $true
        $psi.RedirectStandardOutput = $true
        $psi.RedirectStandardError  = $true
        $psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
        $psi.StandardErrorEncoding  = [System.Text.Encoding]::UTF8
        $psi.EnvironmentVariables["PYTHONIOENCODING"] = "utf-8"
        $psi.EnvironmentVariables["PYTHONUTF8"]       = "1"
        $psi.EnvironmentVariables["PYTHONUNBUFFERED"] = "1"
        $psi.EnvironmentVariables["HF_HUB_CACHE"]     = $weightsRoot

        $p = New-Object System.Diagnostics.Process
        $p.StartInfo = $psi

        $qAction = {
            if (-not [string]::IsNullOrEmpty($EventArgs.Data)) {
                $Event.MessageData.Enqueue($EventArgs.Data)
            }
        }
        $procRef.OutEvt = Register-ObjectEvent -InputObject $p -EventName OutputDataReceived -Action $qAction -MessageData $lineQueue
        $procRef.ErrEvt = Register-ObjectEvent -InputObject $p -EventName ErrorDataReceived  -Action $qAction -MessageData $lineQueue

        try {
            $null = $p.Start()
            $p.BeginOutputReadLine()
            $p.BeginErrorReadLine()
            $procRef.Proc = $p
        } catch {
            & $appendConsoleLine "[Ш УС] $($_.Exception.Message)" $cErr
            $progState.Done    = $true
            $progState.Success = $false
            $btnStop.Visible   = $false
            $btnRetry.Visible  = $true
            $lblStatus.Text    = (T "P3StatusErr")
            $lblStatus.ForeColor = $cErr
        }
    }.GetNewClosure()

    $uiTimer = New-Object System.Windows.Forms.Timer
    $uiTimer.Interval = 25
    $uiTimer.Add_Tick({
        $txt = $null
        $batch = 0
        while ($batch -lt 25 -and $lineQueue.TryDequeue([ref]$txt)) {
            if ($txt -match '(\d+)\s+chunk\(s\)') {

                $progState.TotalChunks = [int]$Matches.Item(1)

                $progState.CurChunk    = 0
                $progState.Percent     = 2
                $lblStatus.Text = "Сегментов: $($progState.TotalChunks). Начинаем расшифровку..."
                $progBar.Invalidate()
            } elseif ($txt -match 'mel-spec' -and $progState.TotalChunks -gt 0) {
                $progState.CurChunk++
                $pct = [Math]::Min(99, [int][Math]::Round(($progState.CurChunk / $progState.TotalChunks) * 100))
                $progState.Percent = $pct
                $lblStatus.Text    = "Обработано сегментов: $($progState.CurChunk) из $($progState.TotalChunks) ($pct%)"
                $progBar.Invalidate()
            } elseif ($txt -match 'Processing|Transcribing') {
                $lblStatus.Text = "Нейросеть анализирует звуковой спектр..."
            }

            $isRealError = ($txt -match 'Traceback|Exception|Error:|ERROR|RuntimeError|ModuleNotFoundError|FileNotFoundError')
            $col = if ($isRealError) { $cErr } elseif ($txt -match 'Done|Готово|Saved|100%|OK') { $cOk } else { $cTxt }
            & $appendConsoleLine $txt $col
            $batch++
        }

        if (-not $progState.Done) {
            if ($progState.Percent -lt 0) {
                $progState.Pos += 0.14
                $progBar.Invalidate()
            }
            $el = $procRef.StartSw.Elapsed
            $lblTimer.Text = "{0:00}:{1:00}" -f [int]$el.TotalMinutes, $el.Seconds

            $p = $procRef.Proc
            if ($null -ne $p -and $p.HasExited) {
                
                

                $progState.Done = $true
                $ok = ($p.ExitCode -eq 0 -and (Test-Path $Session.MidiOutPath))
                $progState.Success = $ok
                $btnStop.Visible   = $false
                $btnRetry.Visible  = $true
                if ($ok) {
                    $Session.MidiPath = $Session.MidiOutPath
                    $lblStatus.Text = (T "P3StatusDone")
                    $lblStatus.ForeColor = $cOk
                    $btnPlayer.Visible = $true
                    & $appendConsoleLine "`r`n[ГОТОВО] Файл сохранён: $($Session.MidiOutPath)" $cOk
                } else {
                    $lblStatus.Text = (T "P3StatusErr")
                    $lblStatus.ForeColor = $cErr
                    & $appendConsoleLine "`r`n[ЗАВЕРШЕНО] Код выхода: $($p.ExitCode)" $cErr
                }
                $progBar.Invalidate()
            }
        }
    }.GetNewClosure())


















    $stopProcessFn = {
        if ($procRef.Stopped) { return }
        $procRef.Stopped = $true
        $p = $procRef.Proc
        $procRef.Proc = $null
        if ($procRef.OutEvt) { try { Unregister-Event -SourceIdentifier $procRef.OutEvt.Name -ErrorAction SilentlyContinue } catch {}; $procRef.OutEvt = $null }
        if ($procRef.ErrEvt) { try { Unregister-Event -SourceIdentifier $procRef.ErrEvt.Name -ErrorAction SilentlyContinue } catch {}; $procRef.ErrEvt = $null }
        if ($null -ne $p) {
            try {
                if (-not $p.HasExited) {
                    $p.Kill()
                }
            } catch {}
            try { $p.Dispose() } catch {}
            $progState.Done    = $true
            $progState.Success = $false
            if ($btnStop -and -not $btnStop.IsDisposed)   { $btnStop.Visible  = $false }
            if ($btnRetry -and -not $btnRetry.IsDisposed) { $btnRetry.Visible = $true }
            if ($lblStatus -and -not $lblStatus.IsDisposed) {
                $lblStatus.Text = "Прервано пользователем"
                $lblStatus.ForeColor = $cWarn
            }
            & $appendConsoleLine "[ОСТАНОВЛЕНО ПОЛЬЗОВАТЕЛЕМ]" $cErr
        }
    }.GetNewClosure()

    $btnStop.Add_Click($stopProcessFn)

    $btnRetry.Add_Click({
        if ($btnRetry.Text -like "*Настроить*") {
            $mgrPath = Join-Path $appRoot "tools\EnvManager.ps1"
            if (Test-Path $mgrPath) {
                & $mgrPath -Mini -RootDir $appRoot
                $Session.EnvInfo = Find-StudioEnvironment -ForceRefresh
            } else {
                & $appendConsoleLine "[ОШИБКА] Файл $mgrPath не найден!" $cErr
                return
            }
        }
        & $startProcess
    }.GetNewClosure())

    $btnPlayer.Add_Click({ $global:StudioMixSnapshot = $null; $global:StudioMixerState = $null; $global:StudioTrackScrollY = 0; $global:StudioActiveTrackIndex = -1; Navigate-StudioPage -TargetId "page4" })
    $btnBack.Add_Click({
        & $stopProcessFn
        Navigate-StudioPage -TargetId "page2"
    }.GetNewClosure())

    $script:PageCleanup = {
        try { $uiTimer.Stop(); $uiTimer.Dispose() } catch {}
        & $stopProcessFn
    }.GetNewClosure()

    $card.Controls.AddRange(@(
        $lblTitle, $lblFileInfo, $progBar, $lblStatus, $lblTimer,
        $consoleWrap, $btnStop, $btnRetry, $btnPlayer
    ))

    $root.Controls.Add($card)
    $root.Controls.Add($topNav)
    $btnP3Copy = New-StudioButton -Text "📋 Копировать" -Width 108 -Height 28
    $btnP3Copy.Anchor = "Top, Right"
    $btnP3Copy.Location = New-Object System.Drawing.Point(($topNav.Width - 122), 7)
    $btnP3Copy.Add_Click({
        $allLog = & $p3ConObj.GetText
        if ($allLog) {
            [System.Windows.Forms.Clipboard]::SetText($allLog)
            $lblStatus.Text = "✓ Лог транскрибирования скопирован"
        }
    }.GetNewClosure())
    $topNav.Controls.Add($btnP3Copy)
    $HostPanel.Controls.Add($root)
    & $centerCard
    $uiTimer.Start()
$global:StudioDeferPageReady = $true
    Set-StudioSpinnerText "Подготовка консоли транскрибации..."
    $p3InitTimer = New-Object System.Windows.Forms.Timer
    $p3InitTimer.Interval = 35
    $p3InitTimer.Add_Tick({
        $p3InitTimer.Enabled = $false
        $p3InitTimer.Stop()
        $p3InitTimer.Dispose()
        & $startProcess
        $swFirst = [System.Diagnostics.Stopwatch]::StartNew()
        while ($lineQueue.IsEmpty -and $swFirst.ElapsedMilliseconds -lt 2200) {
            [System.Windows.Forms.Application]::DoEvents()
            Start-Sleep -Milliseconds 15
        }
        $firstTxt = $null
        while ($lineQueue.TryDequeue([ref]$firstTxt)) {
            if ($firstTxt) { & $appendConsoleLine $firstTxt $cTxt }
        }
        Set-StudioPageReady
    }.GetNewClosure())
    $p3InitTimer.Start()
}







param(
    [switch]$Mini,
    [string]$RootDir = ""
)

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

if ([string]::IsNullOrWhiteSpace($RootDir)) {
    $RootDir = Split-Path $PSScriptRoot -Parent
}

if (-not (Get-Command "Read-SingleIniSection" -ErrorAction SilentlyContinue)) {
    $script:CfgDir  = Join-Path $RootDir "config"
    $script:BaseDir = $RootDir
    . (Join-Path $RootDir "core\engine.ps1")
}
if (-not (Get-Command "New-StudioButton" -ErrorAction SilentlyContinue)) {
    Get-ChildItem (Join-Path $RootDir "components") -Filter "*.ps1" | Sort-Object Name | ForEach-Object {
        . $_.FullName
    }
}
if (-not (Get-Command "Find-StudioEnvironment" -ErrorAction SilentlyContinue)) {
    . (Join-Path $RootDir "core\env_finder.ps1")
}

function Show-StudioEnvManagerWindow {
    param(
        [switch]$IsMini,
        [string]$ProjectRoot
    )

    $t = $global:CurrentTheme
    $envInfo = Find-StudioEnvironment -ForceRefresh
    $cfg     = $envInfo.Config

    $rtIni     = Read-SingleIniSection -FilePath $cfg.IniPath -TargetSection "Runtime"
    $pyIdxUrl  = if ($rtIni.PythonIndexUrl) { $rtIni.PythonIndexUrl } else { "https://python.org" }
    $pyZipTpl  = if ($rtIni.PythonZipUrl)   { $rtIni.PythonZipUrl }   else { "https://python.org{ver}/python-{ver}-embed-amd64.zip" }
    $getPipUrl = if ($rtIni.GetPipUrl)      { $rtIni.GetPipUrl }      else { "https://pypa.io" }
    $pipIdxUrl = if ($rtIni.PipIndexUrl)    { $rtIni.PipIndexUrl }    else { "https://pypi.org" }

    $hasPython = (-not [string]::IsNullOrWhiteSpace($envInfo.PythonExe))

    $winW = if ($IsMini) { 640 } else { 760 }
    $winH = if ($IsMini) { 490 } else { 580 }

    $form = New-Object System.Windows.Forms.Form
    $form.Text = if ($IsMini) { "MuScriptor — Настройка зависимостей" } else { "MuScriptor — Менеджер окружения" }
    $form.Size = New-Object System.Drawing.Size($winW, $winH)
    $form.StartPosition = "CenterScreen"
    $form.FormBorderStyle = "FixedDialog"
    $form.MaximizeBox = $false
    $form.MinimizeBox = $false
    $form.BackColor = $t.BgMain
    $form.ForeColor = $t.TextPrimary
    $form.Font = New-Object System.Drawing.Font("Segoe UI", 9.5)

    $lblTitle = New-Object System.Windows.Forms.Label
    $lblTitle.Text = if ($hasPython) { "Установка недостающих модулей ($($cfg.ProgramName))" } else { "Выбор или установка $($cfg.ProgramName)" }
    $lblTitle.Font = New-Object System.Drawing.Font("Segoe UI", 13, [System.Drawing.FontStyle]::Bold)
    $lblTitle.Location = New-Object System.Drawing.Point(20, 14)
    $lblTitle.AutoSize = $true

    # --- БЛОК 1: КАРТОЧКА НАЙДЕННОГО PYTHON (Y = 48 .. 122) ---
    # --- БЛОК 1: КАРТОЧКА ПРОГРАММЫ С ИНПУТОМ ПУТИ И КНОПКОЙ «СМЕНИТЬ» (Y = 48 .. 134) ---
    # --- БЛОК 1: КОМПАКТНАЯ КАРТОЧКА ПРОГРАММЫ, ПУТИ И КНОПОК «СМЕНИТЬ» / «СКАЧАТЬ» ---
    $rtCard = New-Object System.Windows.Forms.Panel
    $rtCard.Location = New-Object System.Drawing.Point(20, 48)
    $rtCard.Size = New-Object System.Drawing.Size(($winW - 56), 86)
    $rtCard.BackColor = $t.Surface
    $rtCard.Add_Paint({
        param($s, $e)
        $pen = New-Object System.Drawing.Pen($global:CurrentTheme.Border, 1)
        $e.Graphics.DrawRectangle($pen, 0, 0, ($s.ClientSize.Width - 1), ($s.ClientSize.Height - 1))
        $pen.Dispose()
    })

    $lblPyFound = New-Object System.Windows.Forms.Label
    $lblPyFound.Location = New-Object System.Drawing.Point(12, 8)
    $lblPyFound.Size = New-Object System.Drawing.Size(($rtCard.Width - 24), 34)
    $lblPyFound.Font = New-Object System.Drawing.Font("Segoe UI", 9)

    $lblPathCap = New-Object System.Windows.Forms.Label
    $lblPathCap.Text = "Путь:"
    $lblPathCap.Font = New-Object System.Drawing.Font("Segoe UI", 9, [System.Drawing.FontStyle]::Bold)
    $lblPathCap.ForeColor = $t.TextMuted
    $lblPathCap.Location = New-Object System.Drawing.Point(12, 50)
    $lblPathCap.AutoSize = $true

    # Укороченный инпут пути и две компактные кнопки справа: «Сменить...» и «Скачать»
    $btnBrowseExe = New-StudioButton -Text "📂 Сменить..." -Width 102 -Height 30
    $btnDownload  = New-StudioButton -Text "⬇ Скачать"     -Width 96  -Height 30 -Primary

    $btnDownload.Location  = New-Object System.Drawing.Point(($rtCard.Width - 108), 44)
    $btnBrowseExe.Location = New-Object System.Drawing.Point(($rtCard.Width - 216), 44)

    $inpW = $rtCard.Width - 278
    $inpPyPathObj = New-StudioModernInput -X 54 -Y 44 -Width $inpW -Height 30 -Text "" -ReadOnly $false
    $txtPyPath    = $inpPyPathObj.TextBox

    $rtCard.Controls.AddRange(@($lblPyFound, $lblPathCap, $inpPyPathObj.Box, $btnBrowseExe, $btnDownload))







    # --- СКРЫВАЕМЫЙ БЛОК УСТАНОВКИ PYTHON ---
    $pySetupCard = New-Object System.Windows.Forms.Panel
    $pySetupCard.Size = New-Object System.Drawing.Size(($winW - 56), 88)
    $pySetupCard.BackColor = $t.SurfaceAlt
    $pySetupCard.Visible = (-not $hasPython)
    $pySetupCard.Add_Paint({
        param($s, $e)
        $pen = New-Object System.Drawing.Pen($global:CurrentTheme.Border, 1)
        $e.Graphics.DrawRectangle($pen, 0, 0, ($s.ClientSize.Width - 1), ($s.ClientSize.Height - 1))
        $pen.Dispose()
    })

    $btnPickExe = New-StudioButton -Text "📂 Указать $($cfg.ExeFilter)" -Width 176 -Height 32
    $btnPickExe.Location = New-Object System.Drawing.Point(12, 10)

    $btnPickZip = New-StudioButton -Text "📦 Распаковать .zip" -Width 166 -Height 32
    $btnPickZip.Location = New-Object System.Drawing.Point(196, 10)

    $cmbVer = New-Object System.Windows.Forms.ComboBox
    $cmbVer.DropDownStyle = "DropDownList"
    $cmbVer.Items.AddRange(@("3.10.11", "3.11.9", "3.12.7"))
    $cmbVer.SelectedIndex = 0
    $cmbVer.Location = New-Object System.Drawing.Point(12, 50)
    $cmbVer.Size = New-Object System.Drawing.Size(92, 28)

    $btnGetVers = New-StudioButton -Text "🌐 Версии" -Width 96 -Height 28
    $btnGetVers.Location = New-Object System.Drawing.Point(110, 49)

    $btnDownload = New-StudioButton -Text "⬇ Скачать и развернуть" -Width 240 -Height 28 -Primary
    $btnDownload.Location = New-Object System.Drawing.Point(214, 49)

    $pySetupCard.Controls.AddRange(@($btnPickExe, $btnPickZip, $cmbVer, $btnGetVers, $btnDownload))

    # --- БЛОК 2: ЧИСТЫЙ СПИСОК МОДУЛЕЙ БЕЗ ЛИШНИХ ВЫПАДАЮЩИХ СПИСКОВ ---
    $pkgListPanel = New-Object System.Windows.Forms.Panel
    $pkgListPanel.AutoScroll = $true
    $pkgListPanel.AutoScrollMargin = New-Object System.Drawing.Size(0, 8)

    $pkgListPanel.BackColor = $t.Surface
    $pkgListPanel.Width = ($winW - 56)
    $pkgListPanel.Add_Paint({
        param($s, $e)
        $pen = New-Object System.Drawing.Pen($global:CurrentTheme.Border, 1)
        $e.Graphics.DrawRectangle($pen, 0, 0, ($s.ClientSize.Width - 1), ($s.ClientSize.Height - 1))
        $pen.Dispose()
    })


    $btnInstall = New-StudioButton -Text "⬇ Скачать и установить всё" -Width 236 -Height 32 -Primary


    $btnManualGuide = New-StudioButton -Text "📖 Установить самостоятельно" -Width 216 -Height 32
    $btnInstall     = New-StudioButton -Text "⬇ Скачать и установить всё"  -Width 236 -Height 32 -Primary

    #$btnOfflineInstall = New-StudioButton -Text "📂 Установить из папки..." -Width 196 -Height 34

    $lblOfflineHint = New-Object System.Windows.Forms.Label
    $lblOfflineHint.Font = New-Object System.Drawing.Font("Segoe UI", 8.5)
    $lblOfflineHint.ForeColor = $t.TextMuted
    $lblOfflineHint.AutoEllipsis = $true

    $btnOpenSitePkg = New-StudioButton -Text "📁 Папка модулей" -Width 138 -Height 26


    # --- БЛОК 3: КОНСОЛЬ ЛОГА (С CTRL+C И ПРАВЫМ КЛИКОМ) ---
    $txtLog = New-Object System.Windows.Forms.RichTextBox
    $txtLog.ReadOnly = $true
    $txtLog.ShortcutsEnabled = $true
    $txtLog.BorderStyle = "FixedSingle"
    $txtLog.BackColor = [System.Drawing.Color]::FromArgb(18, 20, 26)
    $txtLog.ForeColor = [System.Drawing.Color]::FromArgb(215, 224, 235)
    $txtLog.Font = New-Object System.Drawing.Font("Consolas", 8.5)

    $ctx = New-Object System.Windows.Forms.ContextMenuStrip
    $miCopy = $ctx.Items.Add("Копировать выделенное (Ctrl+C)")
    $miCopy.Add_Click({ if ($txtLog.SelectedText) { [System.Windows.Forms.Clipboard]::SetText($txtLog.SelectedText) } }.GetNewClosure())
    $miAll = $ctx.Items.Add("Копировать весь лог")
    $miAll.Add_Click({ if ($txtLog.Text) { [System.Windows.Forms.Clipboard]::SetText($txtLog.Text) } }.GetNewClosure())
    $txtLog.ContextMenuStrip = $ctx

    $writeLog = {
        param([string]$Msg)
        $txtLog.AppendText("$Msg`r`n")
        $txtLog.ScrollToCaret()
        [System.Windows.Forms.Application]::DoEvents()
    }.GetNewClosure()

    $pkgRows = New-Object System.Collections.Generic.List[hashtable]




    # Чёткая раскладка без перекрытий ($rtCard заканчивается на Y=122, поэтому старт с Y=130)
    $relayoutForm = {
        $curY = 144
        $listH = if ($IsMini) { 130 } else { 190 }
        $pkgListPanel.SetBounds(20, $curY, ($winW - 56), $listH)
        $curY += $listH + 10

        $btnManualGuide.Location = New-Object System.Drawing.Point(20, $curY)
        $btnInstall.Location     = New-Object System.Drawing.Point(($winW - 36 - $btnInstall.Width), $curY)
        $curY += 40




        $logH = [Math]::Max(80, ($winH - $curY - 46))
        $txtLog.SetBounds(20, $curY, ($winW - 56), $logH)
    }.GetNewClosure()

    $reloadAll = {
        $info = Find-StudioEnvironment -ForceRefresh
        $hasPy = (-not [string]::IsNullOrWhiteSpace($info.PythonExe))

        if ($hasPy) {
            $bp = $info.BestPython
            $pTitle = if ($bp.Name)   { $bp.Name }   else { $cfg.ProgramName }
            $pOwner = if ($bp.Owner)  { $bp.Owner }  else { "Администратор (Все пользователи)" }
            $pSrc   = if ($bp.Source) { $bp.Source } else { "Система" }

            $lblPyFound.Text = "Программа: $pTitle`r`nВладелец: $pOwner  •  Источник: $pSrc"
            $lblPyFound.ForeColor = $t.TextPrimary
            $txtPyPath.Text = $bp.ExePath

            $spTarget = Join-Path $bp.Dir "Lib\site-packages"
            $lblOfflineHint.Text = "Офлайн-ручной способ: распакуйте архив модулей в $spTarget"
            $btnOpenSitePkg.Tag  = $spTarget
            $btnOpenSitePkg.Enabled = $true
        } else {
            $lblPyFound.Text = "⚠ Программа «$($cfg.ProgramName)» ($($cfg.ExeFilter)) не найдена. Укажите путь или скачайте:"
            $lblPyFound.ForeColor = [System.Drawing.Color]::FromArgb(245, 158, 11)
            $txtPyPath.Text = ""
            $lblOfflineHint.Text = "Офлайн-ручной способ: сначала укажите путь к $($cfg.ExeFilter) выше"
            $btnOpenSitePkg.Enabled = $false
        }
        # ... далее цикл заполнения $pkgListPanel без изменений ...
        
        
        
        
        



        $pkgListPanel.Controls.Clear()
        $pkgRows.Clear()
        $ry = 6
        $curPy = $info.BestPython
$sbW  = [System.Windows.Forms.SystemInformation]::VerticalScrollBarWidth
$rowW = $winW - 76 - $sbW




        foreach ($pkg in $info.Config.Packages) {
            $isInst = $false
            if ($curPy) {
                foreach ($ip in $curPy.InstalledPackages) {
                    if ($ip.PipName -eq $pkg.PipName) { $isInst = $true; break }
                }
            }
            if ($IsMini -and $isInst) { continue }

            $rowP = New-Object System.Windows.Forms.Panel
            $rowP.SetBounds(8, $ry, $rowW, 32)
            $rowP.BackColor = $t.SurfaceAlt

            $lblName = New-Object System.Windows.Forms.Label
            $lblName.Text = $pkg.PipName
            $lblName.Font = New-Object System.Drawing.Font("Segoe UI", 8.5, [System.Drawing.FontStyle]::Bold)
            $lblName.ForeColor = $t.TextPrimary
            $lblName.SetBounds(12, 8, 118, 18)

            $lblSt = New-Object System.Windows.Forms.Label
            $lblSt.Text = if ($isInst) { "✓ Установлен" } else { "⚠ Не установлен" }
            $lblSt.Font = New-Object System.Drawing.Font("Segoe UI", 8.5)
            $lblSt.ForeColor = if ($isInst) { [System.Drawing.Color]::FromArgb(34, 197, 94) } else { [System.Drawing.Color]::FromArgb(245, 158, 11) }
            $lblSt.SetBounds(134, 8, 118, 18)

            $btnOne = New-StudioButton -Text "⬇ Скачать" -Width 82 -Height 22
            $btnOne.Font = New-Object System.Drawing.Font("Segoe UI", 8)
            $btnOne.Location = New-Object System.Drawing.Point(($rowW - 88), 5)
            $btnOne.Visible = (-not $isInst)

            $pkgCapture = $pkg
            $btnOne.Add_Click({
                $curEnv = Find-StudioEnvironment
                if ([string]::IsNullOrWhiteSpace($curEnv.PythonExe)) {
                    & $writeLog "[ВНИМАНИЕ] Сначала укажите или скачайте $($cfg.ProgramName) сверху!"
                    return
                }
                $btnOne.Enabled = $false
                $spec = if ($pkgCapture.RecVer -and $pkgCapture.RecVer -ne "latest") { "$($pkgCapture.PipName)==$($pkgCapture.RecVer)" } else { $pkgCapture.PipName }
                & $writeLog "> Установка модуля $spec в $($curEnv.BestPython.Dir)..."
                try {
                    $pipArgs = @("-m", "pip", "install", "--index-url", $pipIdxUrl, "--no-warn-script-location", $spec)
                    & $curEnv.PythonExe @pipArgs 2>&1 | ForEach-Object { & $writeLog "$_" }
                    & $writeLog "[ГОТОВО] Модуль $($pkgCapture.PipName) установлен."
                    & $reloadAll
                } catch {
                    & $writeLog "[ОШИБКА] $($_.Exception.Message)"
                }
                $btnOne.Enabled = $true
            }.GetNewClosure())

            $descRightMargin = if (-not $isInst) { 96 } else { 10 }
            $lblD = New-Object System.Windows.Forms.Label
            $lblD.Text = $pkg.Desc
            $lblD.Font = New-Object System.Drawing.Font("Segoe UI", 8.5)
            $lblD.ForeColor = $t.TextMuted
            $lblD.AutoEllipsis = $true
            $lblD.SetBounds(256, 8, [Math]::Max(60, ($rowW - 256 - $descRightMargin)), 18)

            $rowP.Controls.AddRange(@($lblName, $lblSt, $lblD, $btnOne))
            $pkgListPanel.Controls.Add($rowP)
            $pkgRows.Add(@{ PipName = $pkg.PipName; RecVer = $pkg.RecVer; IsMissing = (-not $isInst) })
            $ry += 36
        }















        if ($pkgRows.Count -eq 0) {
            $lblAllOk = New-Object System.Windows.Forms.Label
            $lblAllOk.Text = "✓ Все обязательные модули из config\deps.ini уже установлены!"
            $lblAllOk.ForeColor = [System.Drawing.Color]::FromArgb(34, 197, 94)
            $lblAllOk.Location = New-Object System.Drawing.Point(14, 14)
            $lblAllOk.AutoSize = $true
            $pkgListPanel.Controls.Add($lblAllOk)
        }
        & $relayoutForm

        
        
        
        
        
        
        
        
        
        
        
        
        
        
    }.GetNewClosure()

    # Кнопка «📂 Сменить...» — универсальный выбор любого исполняемого файла по фильтру из config\deps.ini
    $btnBrowseExe.Add_Click({
        $ofd = New-Object System.Windows.Forms.OpenFileDialog
        $ofd.Title  = "Выберите исполняемый файл ($($cfg.ProgramName))"
        $ofd.Filter = "$($cfg.ProgramName) ($($cfg.ExeFilter))|$($cfg.ExeFilter)|Все файлы (*.*)|*.*"
        if ($ofd.ShowDialog() -eq "OK") {
            Set-Content -Path (Join-Path $ProjectRoot "config\env.ini") -Value "[Environment]`r`nCustomPython=$($ofd.FileName)" -Encoding UTF8
            & $writeLog "Выбран путь для $($cfg.ProgramName): $($ofd.FileName)"
            & $reloadAll
        }
    }.GetNewClosure())

    # Кнопка «⬇ Скачать» — скачивает и разворачивает среду по URL из config\deps.ini
    $btnDownload.Add_Click({
        $ver = if ($rtIni.DefaultVersion) { $rtIni.DefaultVersion } else { "3.10.11" }
        $btnDownload.Enabled = $false
        $targetDir = Join-Path $ProjectRoot "runtime\python"
        New-Item -ItemType Directory -Path $targetDir -Force | Out-Null
        $zipUrl  = $pyZipTpl -replace '\{ver\}', $ver
        $zipFile = Join-Path $env:TEMP "runtime-$ver-amd64.zip"
        try {
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            & $writeLog "Скачивание $($cfg.ProgramName) $ver из $zipUrl..."
            Invoke-WebRequest -Uri $zipUrl -OutFile $zipFile -UseBasicParsing
            Expand-Archive -Path $zipFile -DestinationPath $targetDir -Force
            Remove-Item $zipFile -Force -ErrorAction SilentlyContinue

            $pth = Get-ChildItem -Path $targetDir -Filter "python*._pth" | Select-Object -First 1
            if ($pth) {
                (Get-Content $pth.FullName -Raw) -replace '#import site', 'import site' | Set-Content $pth.FullName -Encoding ASCII
            }

            $pipFile = Join-Path $targetDir "get-pip.py"
            & $writeLog "Инициализация менеджера пакетов из $getPipUrl..."
            Invoke-WebRequest -Uri $getPipUrl -OutFile $pipFile -UseBasicParsing
            $exePath = Join-Path $targetDir $cfg.ExeFilter
            & $exePath $pipFile --no-warn-script-location 2>&1 | ForEach-Object { & $writeLog "$_" }

            Set-Content -Path (Join-Path $ProjectRoot "config\env.ini") -Value "[Environment]`r`nCustomPython=$exePath" -Encoding UTF8
            & $writeLog "Готово! $($cfg.ProgramName) $ver установлен."
            & $reloadAll
        } catch {
            & $writeLog "[ОШИБКА ЗАГРУЗКИ] $($_.Exception.Message)"
        }
        $btnDownload.Enabled = $true
    }.GetNewClosure())


$btnPickExe.Add_Click({
$ofd = New-Object System.Windows.Forms.OpenFileDialog
$ofd.Filter = "Исполняемый файл ($($cfg.ExeFilter))|$($cfg.ExeFilter)|Все файлы (.)|."
if ($ofd.ShowDialog() -eq "OK") {
Set-Content -Path (Join-Path $ProjectRoot "config\env.ini") -Value "[Environment]rnCustomPython=$($ofd.FileName)" -Encoding UTF8
& $writeLog "Выбран путь: $($ofd.FileName)"
& $reloadAll
}
}.GetNewClosure())
$btnPickZip.Add_Click({
$ofd = New-Object System.Windows.Forms.OpenFileDialog
$ofd.Filter = "ZIP архив (.zip)|.zip"
if ($ofd.ShowDialog() -eq "OK") {
$tDir = Join-Path $ProjectRoot "runtime\python"
New-Item -ItemType Directory -Path $tDir -Force | Out-Null
& $writeLog "Распаковка $(Split-Path $ofd.FileName -Leaf)..."
Expand-Archive -Path $ofd.FileName -DestinationPath $tDir -Force
$pyF = Get-ChildItem -Path $tDir -Filter $cfg.ExeFilter -Recurse | Select-Object -First 1
if ($pyF) {
$pth = Get-ChildItem -Path $pyF.DirectoryName -Filter "python*._pth" | Select-Object -First 1
if ($pth) { (Get-Content $pth.FullName -Raw) -replace '#import site', 'import site' | Set-Content $pth.FullName -Encoding ASCII }
Set-Content -Path (Join-Path $ProjectRoot "config\env.ini") -Value "[Environment]rnCustomPython=$($pyF.FullName)" -Encoding UTF8
& $writeLog "Распаковано: $($pyF.FullName)"
& $reloadAll
}
}
}.GetNewClosure())
$btnInstall.Add_Click({
$info = Find-StudioEnvironment
if ([string]::IsNullOrWhiteSpace($info.PythonExe)) {
& $writeLog "[ВНИМАНИЕ] Сначала укажите или установите $($cfg.ProgramName)!"
return
}
$specs = @()
foreach ($r in $pkgRows) {
if ($r.State.Checked) {
$v = $r.RecVer
$specs += $(if ($v -and $v -ne "latest") { "$($r.PipName)==$v" } else { $r.PipName })
}
}
if ($specs.Count -eq 0) { & $writeLog "Выберите хотя бы один модуль галочкой."; return }
$btnInstall.Enabled = $false
& $writeLog "> Установка в $($info.PythonExe): $($specs -join ', ')..."
try {
$pipArgs = @("-m", "pip", "install", "--index-url", $pipIdxUrl, "--no-warn-script-location") + $specs
& $info.PythonExe @pipArgs 2>&1 | ForEach-Object { & $writeLog "$" }
& $writeLog "[ГОТОВО] Установка завершена."
& $reloadAll
} catch {
& $writeLog "[ОШИБКА] $($.Exception.Message)"
}
$btnInstall.Enabled = $true
}.GetNewClosure())
$form.Controls.AddRange(@($lblTitle, $rtCard, $pkgListPanel, $btnManualGuide, $btnInstall, $txtLog))

& $reloadAll




    $btnOpenSitePkg.Add_Click({
        $dir = [string]$btnOpenSitePkg.Tag
        if ($dir -and (Test-Path $dir)) {
            Start-Process "explorer.exe" "`"$dir`""
        } elseif ($dir) {
            $parent = Split-Path $dir -Parent
            if (Test-Path $parent) { Start-Process "explorer.exe" "`"$parent`"" }
        }
    }.GetNewClosure())

    $btnOfflineInstall.Add_Click({
        $info = Find-StudioEnvironment
        if ([string]::IsNullOrWhiteSpace($info.PythonExe)) {
            & $writeLog "[ВНИМАНИЕ] Сначала укажите или установите $($cfg.ProgramName)!"
            return
        }
        $specs = @()
        foreach ($r in $pkgRows) {
            if ($r.State.Checked) { $specs += $r.PipName }
        }
        if ($specs.Count -eq 0) { & $writeLog "Выберите хотя бы один модуль галочкой."; return }

        $fbd = New-Object System.Windows.Forms.FolderBrowserDialog
        $fbd.Description = "Выберите локальную папку со скачанными пакетами (.whl / .tar.gz)"
        if ($fbd.ShowDialog() -eq "OK") {
            $btnOfflineInstall.Enabled = $false
            & $writeLog "> Офлайн-установка из $($fbd.SelectedPath): $($specs -join ', ')..."
            try {
                $pipArgs = @("-m", "pip", "install", "--no-index", "--find-links", $fbd.SelectedPath, "--no-warn-script-location") + $specs
                & $info.PythonExe @pipArgs 2>&1 | ForEach-Object { & $writeLog "$_" }
                & $writeLog "[ГОТОВО] Офлайн-установка завершена."
                & $reloadAll
            } catch {
                & $writeLog "[ОШИБКА] $($_.Exception.Message)"
            }
            $btnOfflineInstall.Enabled = $true
        }
    }.GetNewClosure())



    $applyManualPathInput = {
        $typed = $txtPyPath.Text.Trim().Trim('"')
        if (-not [string]::IsNullOrWhiteSpace($typed) -and (Test-Path $typed -PathType Leaf)) {
            $curSaved = if ($info -and $info.PythonExe) { $info.PythonExe } else { "" }
            if ($typed -ne $curSaved) {
                Set-Content -Path (Join-Path $ProjectRoot "config\env.ini") -Value "[Environment]`r`nCustomPython=$typed" -Encoding UTF8
                & $writeLog "Применён путь из поля ввода: $typed"
                & $reloadAll
            }
        }
    }.GetNewClosure()

    $txtPyPath.Add_KeyDown({
        param($s, $e)
        if ($e.KeyCode -eq "Enter") {
            $e.SuppressKeyPress = $true
            & $applyManualPathInput
        }
    }.GetNewClosure())
    $txtPyPath.Add_Leave($applyManualPathInput)



    $form.Add_Shown({
        $txtPyPath.SelectionLength = 0
        $txtPyPath.SelectionStart  = $txtPyPath.Text.Length
        $form.ActiveControl = $btnInstall
    }.GetNewClosure())




    $btnManualGuide.Add_Click({
        $curEnv = Find-StudioEnvironment -ForceRefresh
        $cCfg   = $curEnv.Config
        $th     = $global:CurrentTheme

        $pyDir   = if ($curEnv.BestPython) { $curEnv.BestPython.Dir } else { Join-Path $ProjectRoot "runtime\python" }
        $siteDir = Join-Path $pyDir "Lib\site-packages"
        $modDir  = if ($cCfg.ModelDirs.Count -gt 1) { $cCfg.ModelDirs } else { Join-Path $ProjectRoot "models" }

        $guideDlg = New-Object System.Windows.Forms.Form
        $guideDlg.Text = "Инструкция по самостоятельной установке ($($cCfg.ProgramName))"
        $guideDlg.Size = New-Object System.Drawing.Size(640, 505)
        $guideDlg.StartPosition = "CenterParent"
        $guideDlg.FormBorderStyle = "FixedDialog"
        $guideDlg.MaximizeBox = $false
        $guideDlg.MinimizeBox = $false
        $guideDlg.BackColor = $th.BgMain
        $guideDlg.ForeColor = $th.TextPrimary
        $guideDlg.Font = New-Object System.Drawing.Font("Segoe UI", 9)

        $lblGHead = New-Object System.Windows.Forms.Label
        $lblGHead.Text = "Куда и какие файлы положить вручную (по настройкам deps.ini)"
        $lblGHead.Font = New-Object System.Drawing.Font("Segoe UI", 11.5, [System.Drawing.FontStyle]::Bold)
        $lblGHead.Location = New-Object System.Drawing.Point(18, 14)
        $lblGHead.AutoSize = $true

        $makeStepCard = {
            param([int]$Y, [string]$StepTitle, [string]$StepDesc, [string]$TargetPath)
            $p = New-Object System.Windows.Forms.Panel
            $p.SetBounds(18, $Y, 588, 96)
            $p.BackColor = $th.Surface
            $p.Add_Paint({
                param($s, $e)
                $pen = New-Object System.Drawing.Pen($th.Border, 1)
                $e.Graphics.DrawRectangle($pen, 0, 0, ($s.ClientSize.Width - 1), ($s.ClientSize.Height - 1))
                $pen.Dispose()
            })

            $lt = New-Object System.Windows.Forms.Label
            $lt.Text = $StepTitle
            $lt.Font = New-Object System.Drawing.Font("Segoe UI", 9.5, [System.Drawing.FontStyle]::Bold)
            $lt.ForeColor = $th.AccentRed
            $lt.SetBounds(12, 8, 560, 20)

            $ld = New-Object System.Windows.Forms.Label
            $ld.Text = $StepDesc
            $ld.ForeColor = $th.TextMuted
            $ld.SetBounds(12, 29, 560, 22)

            $inp = New-StudioModernInput -X 12 -Y 54 -Width 448 -Height 28 -Text $TargetPath -ReadOnly $true
            $btnOpen = New-StudioButton -Text "📁 Открыть папку" -Width 112 -Height 28
            $btnOpen.Location = New-Object System.Drawing.Point(466, 54)
            $pathCopy = $TargetPath
            $btnOpen.Add_Click({
                if (-not (Test-Path $pathCopy)) { New-Item -ItemType Directory -Path $pathCopy -Force | Out-Null }
                Start-Process "explorer.exe" "`"$pathCopy`""
            }.GetNewClosure())

            $p.Controls.AddRange(@($lt, $ld, $inp.Box, $btnOpen))
            return $p
        }

        # Шаг 1: Исполняемый файл
        $card1 = & $makeStepCard 48 `
            "Шаг 1. Исполняемый файл среды ($($cCfg.ProgramName) / $($cCfg.ExeFilter))" `
            "Если среда портативная — распакуйте её так, чтобы файл $($cCfg.ExeFilter) лежал прямо в папке:" `
            $pyDir

        # Шаг 2: Прокручиваемый список всех нужных модулей и их папок из deps.ini
        $card2 = New-Object System.Windows.Forms.Panel
        $card2.SetBounds(18, 154, 588, 134)
        $card2.BackColor = $th.Surface
        $card2.Add_Paint({
            param($s, $e)
            $pen = New-Object System.Drawing.Pen($th.Border, 1)
            $e.Graphics.DrawRectangle($pen, 0, 0, ($s.ClientSize.Width - 1), ($s.ClientSize.Height - 1))
            $pen.Dispose()
        })

        $lt2 = New-Object System.Windows.Forms.Label
        $lt2.Text = "Шаг 2. Распакуйте модули в папку site-packages (имена папок из deps.ini):"
        $lt2.Font = New-Object System.Drawing.Font("Segoe UI", 9.5, [System.Drawing.FontStyle]::Bold)
        $lt2.ForeColor = $th.AccentRed
        $lt2.SetBounds(12, 8, 560, 20)

        $txtPkgsList = New-Object System.Windows.Forms.TextBox
        $txtPkgsList.Multiline = $true
        $txtPkgsList.ReadOnly = $true
        $txtPkgsList.ScrollBars = "Vertical"
        $txtPkgsList.BorderStyle = "FixedSingle"
        $txtPkgsList.BackColor = $th.SurfaceAlt
        $txtPkgsList.ForeColor = $th.TextPrimary
        $txtPkgsList.Font = New-Object System.Drawing.Font("Consolas", 8.5)
        $txtPkgsList.SetBounds(12, 32, 564, 56)

        $linesList = foreach ($p in $cCfg.Packages) {
            "• $($p.PipName)  --->  папка [$($p.ImportDir)]   ($($p.Desc))"
        }
        $txtPkgsList.Text = ($linesList -join "`r`n")

        $inp2 = New-StudioModernInput -X 12 -Y 94 -Width 448 -Height 28 -Text $siteDir -ReadOnly $true
        $btnOpen2 = New-StudioButton -Text "📁 Открыть папку" -Width 112 -Height 28
        $btnOpen2.Location = New-Object System.Drawing.Point(466, 94)
        $siteDirCopy = $siteDir
        $btnOpen2.Add_Click({
            if (-not (Test-Path $siteDirCopy)) { New-Item -ItemType Directory -Path $siteDirCopy -Force | Out-Null }
            Start-Process "explorer.exe" "`"$siteDirCopy`""
        }.GetNewClosure())

        $card2.Controls.AddRange(@($lt2, $txtPkgsList, $inp2.Box, $btnOpen2))

        # Шаг 3: Веса моделей
        $extsStr = ($cCfg.ModelExts -join ", ")
        $card3 = & $makeStepCard 298 `
            "Шаг 3. Файлы весов нейросети ($extsStr)" `
            "Если используете локальные веса модели — скопируйте файл модели в папку:" `
            $modDir

        $btnGClose = New-StudioButton -Text "Понятно, закрыть" -Width 150 -Height 32 -Primary
        $btnGClose.Location = New-Object System.Drawing.Point(456, 412)
        $btnGClose.Add_Click({ $guideDlg.Close() }.GetNewClosure())

        $btnGRefresh = New-StudioButton -Text "🔄 Проверить сейчас" -Width 164 -Height 32
        $btnGRefresh.Location = New-Object System.Drawing.Point(18, 412)
        $btnGRefresh.Add_Click({
            & $reloadAll
            $guideDlg.Close()
        }.GetNewClosure())

        $guideDlg.Controls.AddRange(@($lblGHead, $card1, $card2, $card3, $btnGRefresh, $btnGClose))
        [void]$guideDlg.ShowDialog()
    }.GetNewClosure())









[void]$form.ShowDialog()
}
Show-StudioEnvManagerWindow -IsMini:$Mini -ProjectRoot $RootDir





$script:CachedStudioEnv = $null

function global:Get-StudioDepsConfig {
    param([string]$RootDir)
    $iniPath = Join-Path $RootDir "config\deps.ini"

    $rt  = Read-SingleIniSection -FilePath $iniPath -TargetSection "Runtime"
    $pkg = Read-SingleIniSection -FilePath $iniPath -TargetSection "Packages"
    $mod = Read-SingleIniSection -FilePath $iniPath -TargetSection "Models"

    $progName  = if ($rt.ProgramName)    { $rt.ProgramName.Trim() }    else { "Python" }
    $exeFilter = if ($rt.ExeFilter)      { $rt.ExeFilter.Trim() }      else { "python.exe" }
    $kwRaw     = if ($rt.SearchKeywords) { $rt.SearchKeywords }        else { $progName }
    $keywords  = @($progRaw = ($progName + "|" + $kwRaw); $progRaw -split '\|' | ForEach-Object { $_.Trim() } | Where-Object { $_ } | Select-Object -Unique)

    $locDirs = if ($rt.LocalDirs) {
        @($rt.LocalDirs -split '\|' | ForEach-Object { Join-Path $RootDir $_.Trim() })
    } else {
        @((Join-Path $RootDir "runtime\python"), (Join-Path $RootDir ".venv"), (Join-Path $RootDir "venv"))
    }

    $packages = New-Object System.Collections.Generic.List[object]
    foreach ($k in $pkg.Keys) {
        $parts = @($pkg[$k] -split '\|')
        $importDir = if ($parts.Count -ge 1 -and $parts[0].Trim()) { $parts[0].Trim() } else { ($k -replace '-', '_') }
        $recVer    = if ($parts.Count -ge 2 -and $parts[1].Trim()) { $parts[1].Trim() } else { "latest" }
        $desc      = if ($parts.Count -ge 3) { $parts[2].Trim() } else { "" }
        $packages.Add([PSCustomObject]@{
            PipName   = $k.Trim()
            ImportDir = $importDir
            RecVer    = $recVer
            Desc      = $desc
        })
    }

    $mDirs = if ($mod.SearchDirs) {
        @($mod.SearchDirs -split '\|' | ForEach-Object { $p = $_.Trim(); if ($p -eq ".") { $RootDir } else { Join-Path $RootDir $p } })
    } else {
        @($RootDir, (Join-Path $RootDir "models"))
    }
    $mExts  = if ($mod.Extensions) { @($mod.Extensions -split '\|' | ForEach-Object { $_.Trim() } | Where-Object { $_ }) } else { @("*.onnx", "*.pt") }
    $mMinMB = if ($mod.MinSizeMB)  { [double]$mod.MinSizeMB } else { 2.0 }

    return @{
        IniPath     = $iniPath
        ProgramName = $progName
        ExeFilter   = $exeFilter
        Keywords    = $keywords
        LocalDirs   = $locDirs
        RunScript   = if ($rt.RunScript) { $rt.RunScript } else { "transcribe.py" }
        RunArgs     = if ($rt.RunArgs)   { $rt.RunArgs }   else { '-u "{script}" "{audio}" "{midi}" --preset {preset}' }
        Packages    = $packages.ToArray()
        ModelDirs   = $mDirs
        ModelExts   = $mExts
        ModelMinMB  = $mMinMB
    }
}


function global:Find-StudioInstalledApp {
    param(
        [string]$ProgramName  = "Python",
        [string[]]$Keywords   = @("Python"),
        [string]$ExeFilter    = "python.exe",
        [string[]]$ExtraDirs  = @(),
        [scriptblock]$OnStep  = $null
    )

    # Словарь по нормализованному ExePath: объединяем данные из разных источников и берём лучшее имя
    $candidates = @{}





    $registerCandidate = {
        param([string]$DirPath, [string]$RichName, [string]$Source, [int]$Priority, [string]$OwnerHint = "")
        if ([string]::IsNullOrWhiteSpace($DirPath) -or -not (Test-Path $DirPath -PathType Container)) { return }
        $files = @(Get-ChildItem -Path $DirPath -Filter $ExeFilter -File -ErrorAction SilentlyContinue)
        foreach ($f in $files) {
            if ($f.FullName -match "WindowsApps\\python\.exe$") { continue }
            $key = $f.FullName.ToLowerInvariant()

            # Человекочитаемое определение владельца: приоритет у реального имени папки профиля (например, YURA)

            # 1. Пытаемся вытащить реальное имя профиля из пути (C:\Users\<Имя>\...)
            $owner = ""
            if ($f.FullName -imatch '^[a-zA-Z]:\\Users\\([^\\]+)\\') {
                $owner = $Matches[1]
            } elseif (-not [string]::IsNullOrWhiteSpace($OwnerHint)) {
                $owner = $OwnerHint
            } else {
                $owner = "Администратор (Все пользователи)"
            }










            $cleanName = if (-not [string]::IsNullOrWhiteSpace($RichName)) { $RichName.Trim() } else { Split-Path $DirPath -Leaf }
            if ($cleanName -in @("Scripts", "bin")) { $cleanName = Split-Path (Split-Path $DirPath -Parent) -Leaf }

            if (-not $candidates.ContainsKey($key)) {
                $candidates[$key] = [PSCustomObject]@{
                    Name     = $cleanName
                    ExePath  = $f.FullName
                    Dir      = $DirPath
                    Owner    = $owner
                    Source   = $Source
                    Priority = $Priority
                }
            } else {
                $existing = $candidates[$key]
                # Приоритет отдаём самому длинному и информативному названию
                if ($cleanName.Length -gt $existing.Name.Length) {
                    $existing.Name = $cleanName
                }
                if ($Priority -lt $existing.Priority) {
                    $existing.Priority = $Priority
                    $existing.Source   = $Source
                }
                # Если ранее стоял общий владелец, а новый источник дал конкретное имя пользователя (YURA) — обновляем
                if ($existing.Owner -like "Администратор*" -and $owner -notlike "Администратор*") {
                    $existing.Owner = $owner
                }
            }
        }
    }






    # ШАГ 1: Локальные папки проекта и PATH
    if ($OnStep) { & $OnStep "Поиск $ProgramName ($ExeFilter) в проекте и PATH..." }
    foreach ($d in $ExtraDirs) {
        & $registerCandidate $d "" "Папка проекта" 1 ""
        & $registerCandidate (Join-Path $d "Scripts") "" "Окружение проекта" 1 ""
        & $registerCandidate (Join-Path $d "bin") "" "Окружение проекта" 1 ""
    }

    foreach ($pEntry in ($env:PATH -split ';')) {
        $pe = $pEntry.Trim().Trim('"')
        if ([string]::IsNullOrWhiteSpace($pe) -or $pe.StartsWith("\\") -or ($pe -match "WindowsApps")) { continue }
        & $registerCandidate $pe "" "Системный PATH" 3 ""
    }

    # ШАГ 2: Реестр PythonCore / ContinuumAnalytics (HKCU -> текущий пользователь, HKLM -> система)
    if ($OnStep) { & $OnStep "Поиск $ProgramName в реестре..." }
    $regSpecs = @(
        @{ Path = "HKCU:\Software\Python\PythonCore";            Owner = $env:USERNAME },
        @{ Path = "HKCU:\Software\Python\ContinuumAnalytics";    Owner = $env:USERNAME },
        @{ Path = "HKLM:\SOFTWARE\Python\PythonCore";            Owner = "Система (Общий)" },
        @{ Path = "HKLM:\SOFTWARE\WOW6432Node\Python\PythonCore"; Owner = "Система (Общий)" },
        @{ Path = "HKLM:\SOFTWARE\Python\ContinuumAnalytics";    Owner = "Система (Общий)" }
    )
    foreach ($rs in $regSpecs) {
        if (-not (Test-Path $rs.Path)) { continue }
        foreach ($verKey in (Get-ChildItem $rs.Path -ErrorAction SilentlyContinue)) {
            $meta = Get-ItemProperty $verKey.PSPath -ErrorAction SilentlyContinue
            $dispName = if ($meta.DisplayName) { "$($meta.DisplayName)" } else { "Python $($verKey.PSChildName)" }
            $ipKey = Join-Path $verKey.PSPath "InstallPath"
            if (Test-Path $ipKey) {
                $props = Get-ItemProperty $ipKey -ErrorAction SilentlyContinue
                if ($props.ExecutablePath -and (Test-Path $props.ExecutablePath)) {
                    & $registerCandidate (Split-Path $props.ExecutablePath -Parent) $dispName "Реестр" 2 $rs.Owner
                } elseif ($props.'(default)') {
                    & $registerCandidate $props.'(default)' $dispName "Реестр" 2 $rs.Owner
                }
            }
        }
    }

    # ШАГ 3: Ветка Uninstall (вытягиваем самое полное официальное DisplayName)
    if ($OnStep) { & $OnStep "Уточнение названий и путей в Uninstall..." }
    $uninstSpecs = @(
        @{ Path = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall";             Owner = $env:USERNAME },
        @{ Path = "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall";             Owner = "Система (Общий)" },
        @{ Path = "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall"; Owner = "Система (Общий)" }
    )
    foreach ($us in $uninstSpecs) {
        if (-not (Test-Path $us.Path)) { continue }
        foreach ($item in (Get-ChildItem $us.Path -ErrorAction SilentlyContinue)) {
            $p = Get-ItemProperty $item.PSPath -ErrorAction SilentlyContinue
            $disp = "$($p.DisplayName)"
            if ([string]::IsNullOrWhiteSpace($disp)) { continue }

            $matched = $false
            foreach ($kw in $Keywords) {
                if ($disp -imatch [regex]::Escape($kw)) { $matched = $true; break }
            }
            if (-not $matched) { continue }

            if ($p.InstallLocation) {
                & $registerCandidate $p.InstallLocation $disp "Uninstall" 3 $us.Owner
                & $registerCandidate (Join-Path $p.InstallLocation "bin") $disp "Uninstall" 3 $us.Owner
            } elseif ($p.UninstallString -match '"?([a-zA-Z]:\\[^"]+\.exe)"?') {
                $uDir = Split-Path $Matches[1] -Parent
                & $registerCandidate $uDir $disp "Uninstall" 3 $us.Owner
            }
        }
    }

    return ($candidates.Values | Sort-Object Priority, @{ Expression = { $_.Name.Length }; Descending = $true })
}




function global:Find-StudioEnvironment {
    param(
        [switch]$ForceRefresh,
        [scriptblock]$OnProgress = $null
    )

    if ($null -ne $script:CachedStudioEnv -and -not $ForceRefresh) {
        return $script:CachedStudioEnv
    }

    $root = if ($PSScriptRoot) { Split-Path $PSScriptRoot -Parent } else { $script:BaseDir }
    $cfg  = Get-StudioDepsConfig -RootDir $root

    $localDirs = @($cfg.LocalDirs)
    $envIni = Join-Path $root "config\env.ini"
    if (Test-Path $envIni) {
        $sec = Read-SingleIniSection -FilePath $envIni -TargetSection "Environment"
        if ($sec.CustomPython -and (Test-Path $sec.CustomPython)) {
            $localDirs = @((Split-Path $sec.CustomPython -Parent)) + $localDirs
        }
    }

    $allApps = @(Find-StudioInstalledApp -ProgramName $cfg.ProgramName -Keywords $cfg.Keywords -ExeFilter $cfg.ExeFilter -ExtraDirs $localDirs -OnStep $OnProgress)

    if ($OnProgress) { & $OnProgress "Проверка зависимостей из config\deps.ini..." }

    $bestApp = $null
    $enriched = New-Object System.Collections.Generic.List[object]

    foreach ($app in $allApps) {
        $ver = Split-Path $app.Dir -Leaf
        $installedPkgs = @()
        $missingPkgs   = @()

        foreach ($pkg in $cfg.Packages) {
            $foundPkg = $false
            foreach ($spRel in @(
                "Lib\site-packages\$($pkg.ImportDir)",
                "Lib\site-packages\$($pkg.ImportDir).py",
                "site-packages\$($pkg.ImportDir)",
                "site-packages\$($pkg.ImportDir).py"
            )) {
                if (Test-Path (Join-Path $app.Dir $spRel)) { $foundPkg = $true; break }
            }
            if ($foundPkg) { $installedPkgs += $pkg } else { $missingPkgs += $pkg }
        }


        $obj = [PSCustomObject]@{
            Name              = $app.Name
            ExePath           = $app.ExePath
            Dir               = $app.Dir
            Source            = $app.Source
            Version           = $ver
            InstalledPackages = $installedPkgs
            MissingPackages   = $missingPkgs
            Ready             = ($missingPkgs.Count -eq 0)
            Owner             = $app.Owner
        }
        $enriched.Add($obj)

        if ($null -eq $bestApp -or ($obj.InstalledPackages.Count -gt $bestApp.InstalledPackages.Count)) {
            $bestApp = $obj
        }
    }

    $models = New-Object System.Collections.Generic.List[object]
    $minBytes = $cfg.ModelMinMB * 1MB
  
    foreach ($mDir in ($cfg.ModelDirs | Where-Object { Test-Path $_ })) {
        foreach ($ext in $cfg.ModelExts) {
            foreach ($f in (Get-ChildItem -Path $mDir -Filter $ext -File -ErrorAction SilentlyContinue | Where-Object { $_.Length -ge $minBytes })) {
                $models.Add([PSCustomObject]@{
                    Name   = $f.Name
                    Path   = $f.FullName
                    SizeMB = [Math]::Round($f.Length / 1MB, 1)
                    EstRam = [Math]::Round([Math]::Max(1.2, ($f.Length / 1GB) * 3.2), 1)
                })
            }
        }
    }

    $scriptFullPath = Join-Path $root $cfg.RunScript

    $script:CachedStudioEnv = @{
        RootDir         = $root
        Config          = $cfg
        AllPythons      = $enriched.ToArray()
        BestPython      = $bestApp
        PythonExe       = if ($bestApp) { $bestApp.ExePath } else { "" }
        MissingPackages = if ($bestApp) { $bestApp.MissingPackages } else { $cfg.Packages }
        IsReady         = if ($bestApp) { $bestApp.Ready } else { $false }
        Models          = $models.ToArray()
        RunScriptPath   = if (Test-Path $scriptFullPath) { $scriptFullPath } else { "" }
    }
    return $script:CachedStudioEnv
}



function global:New-StudioEnvBanner {
    param(
        [hashtable]$Session,
        [scriptblock]$OnOpenManager
    )

    $t = $global:CurrentTheme

    $bar = New-Object System.Windows.Forms.Panel
    $bar.Dock = "Bottom"
    $bar.Height = 44
    $bar.Visible = $false
    $bar.BackColor = $t.SurfaceAlt
    $bar.Add_Paint({
        param($s, $e)
        $pen = New-Object System.Drawing.Pen($global:CurrentTheme.Border, 1)
        $e.Graphics.DrawLine($pen, 0, 0, $s.Width, 0)
        $pen.Dispose()
    })

    $lbl = New-Object System.Windows.Forms.Label
    $lbl.Font = New-Object System.Drawing.Font("Segoe UI", 9, [System.Drawing.FontStyle]::Bold)
    $lbl.ForeColor = [System.Drawing.Color]::FromArgb(245, 158, 11)
    $lbl.Location = New-Object System.Drawing.Point(16, 13)
    $lbl.AutoSize = $true

    $btn = New-StudioButton -Text "⚙ Настроить окружение..." -Width 224 -Height 28
    $btn.Add_Click({
        if ($OnOpenManager) { & $OnOpenManager }
    }.GetNewClosure())

    $alignBtn = {
        if ($bar.ClientSize.Width -gt 260) {
            $btn.Location = New-Object System.Drawing.Point(($bar.ClientSize.Width - $btn.Width - 16), 8)
        }
    }.GetNewClosure()

    $bar.Add_Resize($alignBtn)
    $bar.Controls.AddRange(@($lbl, $btn))

    $refreshFn = {
        $res = $Session.EnvInfo
        $pName = if ($res -and $res.Config) { $res.Config.ProgramName } else { "Python" }

         
            if ($null -eq $res -or [string]::IsNullOrWhiteSpace($res.PythonExe)) {
            $lbl.Text = "⚠ Не найдена программа «$pName»: плеер и гитара работают, но для распознавания аудио она потребуется."
            $btn.Text = "⚙ Указать / Установить..."
            $bar.BringToFront()
            $bar.Visible = $true
            if ($bar.Parent) { $bar.Parent.PerformLayout() }
            & $alignBtn
        } elseif (-not $res.IsReady) {
            $missNames = ($res.MissingPackages | ForEach-Object { $_.PipName }) -join ", "
            $lbl.Text = "⚠ Найдено ($($res.BestPython.Name)), но не хватает модулей: $missNames."
            $btn.Text = "📦 Установить модули..."
            $bar.BringToFront()
            $bar.Visible = $true
            if ($bar.Parent) { $bar.Parent.PerformLayout() }
            & $alignBtn
        } else {
            $bar.Visible = $false
        }

        
        
        
function global:Get-StudioModelWeightStatus {
    param([string]$PresetKey = "balanced")

    $root    = if ($PSScriptRoot) { Split-Path $PSScriptRoot -Parent } else { $script:BaseDir }
    $iniPath = Join-Path $root "config\deps.ini"
    $mw      = Read-SingleIniSection -FilePath $iniPath -TargetSection "ModelWeights"

    $defaultSpec = switch ($PresetKey) {
        "fast"  { "small|models|240|" }
        "high"  { "large|models|1550|" }
        default { "medium|models|680|" }
    }
    $raw   = if ($mw[$PresetKey]) { $mw[$PresetKey] } else { $defaultSpec }
    $parts = @($raw -split '\|')

    $modelName = if ($parts.Count -ge 1 -and $parts[0].Trim()) { $parts[0].Trim() } else { "medium" }
    $subDir    = if ($parts.Count -ge 2 -and $parts[1].Trim()) { $parts[1].Trim() } else { "models" }
    $sizeMB    = if ($parts.Count -ge 3 -and $parts[2].Trim()) { $parts[2].Trim() } else { "680" }
    $dlUrl     = if ($parts.Count -ge 4) { $parts[3].Trim() } else { "" }




    $targetPath = Join-Path (Join-Path $root $subDir) $modelName
    $foundPath  = ""

    # 1. Проверяем локальные папки проекта
    foreach ($loc in @($targetPath, (Join-Path $root $modelName))) {
        if (Test-Path $loc) { $foundPath = $loc; break }
    }

    # 2. Проверяем кэш HuggingFace (%USERPROFILE%\.cache\huggingface\hub) на наличие папок с именем модели
    if ([string]::IsNullOrWhiteSpace($foundPath)) {
        $hfHub = if (Test-Path (Join-Path $root "models")) { Join-Path $root "models" } else { Join-Path $env:USERPROFILE ".cache\huggingface\hub" }
        if (Test-Path $hfHub) {
            $hit = Get-ChildItem -Path $hfHub -Directory -Filter "*muscriptor*" -ErrorAction SilentlyContinue | Where-Object { $_.Name -like "*$modelName*" } | Select-Object -First 1
            if ($hit) {
                $subHit = Get-ChildItem -Path $hit.FullName -File -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
                if ($subHit) { $foundPath = $subHit.FullName }
            }
        }
    }

    return @{
        PresetKey  = $PresetKey
        FileName   = $modelName
        TargetPath = $targetPath
        FoundPath  = $foundPath
        Exists     = (-not [string]::IsNullOrWhiteSpace($foundPath))
        SizeMB     = $sizeMB
        Url        = $dlUrl
    }
}

        
        
        
        
        
        
    }.GetNewClosure()

    return @{
        Control = $bar
        Refresh = $refreshFn
    }
}












        

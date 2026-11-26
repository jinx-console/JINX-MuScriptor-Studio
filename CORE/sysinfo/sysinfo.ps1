$script:CachedSysInfo = $null

function global:Resolve-StudioRamType {
    param([int]$SmbiosCode, [int]$SpeedMhz)
    if ($SmbiosCode -gt 0) {
        $byCode = switch ($SmbiosCode) {
            20 { "DDR" }
            21 { "DDR2" }
            24 { "DDR3" }
            26 { "DDR4" }
            34 { "DDR5" }
            default { "" }
        }
        if ($byCode -ne "") { return $byCode }
    }
    if ($SpeedMhz -gt 0) {
        if ($SpeedMhz -le 400)  { return "DDR1" }
        if ($SpeedMhz -le 1066) { return "DDR2" }
        if ($SpeedMhz -lt 2133) { return "DDR3" }
        if ($SpeedMhz -le 4800) { return "DDR4" }
        return "DDR5"
    }
    return ""
}

function global:Get-StudioSystemInfo {
    if ($null -ne $script:CachedSysInfo) {
        try {
            $os = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
            if ($os) {
                $script:CachedSysInfo.FreeRamGB  = [Math]::Round($os.FreePhysicalMemory / 1MB, 2)
                $script:CachedSysInfo.FreeRamMB  = [int][Math]::Round($os.FreePhysicalMemory / 1KB, 0)
                $script:CachedSysInfo.TotalRamGB = [Math]::Round($os.TotalVisibleMemorySize / 1MB, 1)
            }
        } catch {}
        return $script:CachedSysInfo
    }

    # 1. ОС и архитектура
    $osText = "Windows"
    $os = $null
    try {
        $os = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
        if ($os) {
            $cap = ($os.Caption -replace 'Microsoft\s+', '').Trim()
            $osText = "$cap ($($os.OSArchitecture), сборка $($os.BuildNumber))"
        }
    } catch {}

    # 2. Процессор
    $cpuName  = "Неизвестный CPU"
    $cpuCores = "$([Environment]::ProcessorCount) пот."
    try {
        $cpu = Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($cpu) {
            $cpuName  = ($cpu.Name -replace '\s+', ' ').Trim()
            $ghz      = [Math]::Round($cpu.MaxClockSpeed / 1000.0, 2)
            $cpuCores = "$($cpu.NumberOfCores) яд. / $($cpu.NumberOfLogicalProcessors) пот. • $ghz ГГц"
        }
    } catch {}

    # 3. ОЗУ (всего, свободно, тип DDR по SMBIOS/частоте и МГц)
    $totalRam = 8.0; $freeRam = 4.0; $freeRamMB = 4096
    try {
        if ($os) {
            $totalRam  = [Math]::Round($os.TotalVisibleMemorySize / 1MB, 1)
            $freeRam   = [Math]::Round($os.FreePhysicalMemory / 1MB, 2)
            $freeRamMB = [int][Math]::Round($os.FreePhysicalMemory / 1KB, 0)
        }
    } catch {}

    $ramType = ""
    $ramSpeed = ""
    $sticksCount = 0
    try {
        $memSticks = @(Get-CimInstance Win32_PhysicalMemory -ErrorAction SilentlyContinue)
        $sticksCount = $memSticks.Count
        if ($sticksCount -gt 0) {
            $first = $memSticks.GetValue(0)
            $spd = if ($first.ConfiguredClockSpeed -gt 0) { [int]$first.ConfiguredClockSpeed } else { [int]$first.Speed }
            $ramType = Resolve-StudioRamType -SmbiosCode ([int]$first.SMBIOSMemoryType) -SpeedMhz $spd
            if ($spd -gt 0) { $ramSpeed = "$spd МГц" }
        }
    } catch {}

    $ramSpecParts = @()
    if ($ramType -ne "")    { $ramSpecParts += $ramType }
    if ($ramSpeed -ne "")   { $ramSpecParts += $ramSpeed }
    if ($sticksCount -gt 0) { $ramSpecParts += "$sticksCount план." }
    $ramExtra = if ($ramSpecParts.Count -gt 0) { " [" + ($ramSpecParts -join ", ") + "]" } else { "" }

    # 4. Видеокарта и технологии ускорения
    $gpuName    = "Встроенная графика"
    $vramGB     = 0.0
    $gpuTech    = "CPU / DirectML (базовый)"
    $hasCuda    = $false
    $hasGoodGpu = $false

    try {
        $gpus = @(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue)
        $bestGpu = $gpus | Sort-Object AdapterRAM -Descending | Select-Object -First 1
        if ($bestGpu) {
            $gpuName = $bestGpu.Name.Trim()
            if ($bestGpu.AdapterRAM -gt 0) {
                $vramGB = [Math]::Round($bestGpu.AdapterRAM / 1GB, 1)
            }
            if ($gpuName -match "NVIDIA|GeForce|RTX|GTX|Quadro") {
                $hasCuda = $true
                $hasGoodGpu = $true
                $nvidiaSmi = Get-Command "nvidia-smi" -ErrorAction SilentlyContinue
                $cudaTag = if ($nvidiaSmi) { "CUDA Ready ✓" } else { "CUDA (нужен драйвер)" }
                $gpuTech = "$cudaTag • Tensor/FP16 • DirectML"
            } elseif ($gpuName -match "Radeon|AMD|RX ") {
                $hasGoodGpu = $true
                $gpuTech = "DirectML • ROCm/Vulkan • FP16"
            } elseif ($gpuName -match "Arc") {
                $hasGoodGpu = $true
                $gpuTech = "DirectML • OneAPI / XMX"
            } else {
                $gpuTech = "DirectML (iGPU) • Без выделенной VRAM"
            }
        }
    } catch {}











    # 5. Накопители (WMI -> Реестр Windows -> .NET DriveInfo — сработает в 100% случаев)
    $diskLines = New-Object System.Collections.Generic.List[string]
    $hasAnySsd = $false

    # Способ 1: WMI Win32_DiskDrive
    try {
        $drives = @(Get-CimInstance Win32_DiskDrive -ErrorAction Stop)
        foreach ($d in $drives) {
            $rawModel = if ($d.Model) { "$($d.Model)".Trim() } else { "Диск" }
            $cleanModel = ($rawModel -replace '\s+(ATA|SCSI|USB)\s+Device$', '').Trim()
            $sizeGB = if ($d.Size -gt 0) { " — $([Math]::Round([double]$d.Size / 1GB, 0)) ГБ" } else { "" }
            $pnp = "$($d.PNPDeviceID)"
            $isSsd = ($pnp -match "NVME") -or ($cleanModel -match "NVMe|NVM|SSD|Solid State|KINGSTON SA|CT\d+BX|CT\d+MX|WDS\d+|Samsung SSD|ADATA SU|SPCC")
            $mType = if ($pnp -match "NVME" -or $cleanModel -match "NVMe|NVM") { "NVMe SSD" } elseif ($isSsd) { "SSD" } elseif ("$($d.InterfaceType)" -eq "USB") { "USB" } else { "HDD" }
            if ($isSsd) { $hasAnySsd = $true }
            $diskLines.Add("• $cleanModel$sizeGB [$mType]")
        }
    } catch {}

    # Способ 2: Если WMI вернул пустоту — читаем напрямую из реестра Windows (работает без WMI и без прав админа)
    if ($diskLines.Count -eq 0) {
        try {
            $regEnum = Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Services\disk\Enum" -ErrorAction Stop
            $cnt = [int]$regEnum.Count
            for ($k = 0; $k -lt $cnt; $k++) {
                $val = "$($regEnum.$k)"
                if ($val -match '\\([^\\]+)\\[^\\]+$') {
                    $devName = ($Matches[1] -replace '^Disk&Ven_[^&]*&Prod_', '' -replace '_', ' ').Trim()
                    $isSsd = ($val -match "NVME") -or ($devName -match "NVMe|NVM|SSD|Solid State|KINGSTON SA|Samsung SSD|ADATA|SPCC")
                    $mType = if ($val -match "NVME" -or $devName -match "NVMe") { "NVMe SSD" } elseif ($isSsd) { "SSD" } else { "HDD" }
                    if ($isSsd) { $hasAnySsd = $true }
                    $diskLines.Add("• $devName [$mType]")
                }
            }
        } catch {}
    }

    # Способ 3: Резерв через .NET DriveInfo (логические диски)
    if ($diskLines.Count -eq 0) {
        foreach ($di in [System.IO.DriveInfo]::GetDrives()) {
            if ($di.IsReady -and $di.DriveType -eq "Fixed") {
                $totGB = [Math]::Round($di.TotalSize / 1GB, 0)
                $freeGB = [Math]::Round($di.AvailableFreeSpace / 1GB, 0)
                $diskLines.Add("• Диск $($di.Name.TrimEnd('\')) — $totGB ГБ (свободно $freeGB ГБ)")
            }
        }
    }

    if ($diskLines.Count -eq 0) {
        $diskLines.Add("• Накопитель не определён")
    }
























$script:CachedSysInfo = @{
    OsText     = $osText
    CpuName    = $cpuName
    CpuCores   = $cpuCores
    TotalRamGB = $totalRam
    FreeRamGB  = $freeRam
    FreeRamMB  = $freeRamMB
    RamExtra   = $ramExtra
    GpuName    = $gpuName
    VramGB     = $vramGB
    GpuTech    = $gpuTech
    HasCuda    = $hasCuda
    HasGoodGpu = $hasGoodGpu
    DiskLines  = $diskLines.ToArray()
    HasSsd     = $hasAnySsd
}


    return $script:CachedSysInfo
}

function global:Get-StudioInstalledModels {
    $base = $script:BaseDir
    $found = New-Object System.Collections.Generic.List[object]
    $exts = @("*.onnx", "*.pt", "*.pth", "*.tflite", "*.pb", "*.safetensors", "*.bin")

    foreach ($ext in $exts) {
        $files = Get-ChildItem -Path $base -Filter $ext -Recurse -ErrorAction SilentlyContinue | Where-Object { $_.Length -gt 5MB }
        foreach ($f in $files) {
            $sizeMB = [Math]::Round($f.Length / 1MB, 0)
            $estRam = [Math]::Round([Math]::Max(1.2, ($f.Length / 1GB) * 3.2), 1)
            $found.Add([PSCustomObject]@{
                Name   = $f.Name
                SizeMB = $sizeMB
                EstRam = $estRam
            })
        }
    }
    return $found
}

function global:Get-StudioHardwareVerdict {
    param([string]$Preset = "balanced")
    $info = Get-StudioSystemInfo

    $reqRam = switch ($Preset) {
        "fast"     { 1.4 }
        "high"     { 5.5 }
        default    { 3.0 }
    }

    $freeStr = if ($info.FreeRamGB -lt 1.0) { "$($info.FreeRamMB) МБ" } else { "$($info.FreeRamGB) ГБ" }

    if ($Preset -ne "fast" -and $info.FreeRamGB -lt ($reqRam * 0.75)) {
        $canTryFast = ($info.FreeRamGB -ge 0.8)
        $subAdvice = if ($canTryFast) {
            "Попробуйте переключиться на «⚡ Быстрый» — он может пойти, хотя и с трудом."
        } else {
            "Даже для «⚡ Быстрого» режима сейчас тесновато — закройте лишние программы и попробуйте на лёгкой модели."
        }
        return @{
            Level     = "no"
            Badge     = "🟠 НЕ ДЛЯ ЭТОЙ МОДЕЛИ"
            Title     = "Для выбранного режима мало свободной ОЗУ ($freeStr из ~$reqRam ГБ)"
            Details   = $subAdvice
            RecPreset = "fast"
        }
    }

    if ($Preset -eq "fast" -and $info.FreeRamGB -lt 1.2) {
        return @{
            Level     = "doubt"
            Badge     = "🟡 МОЖНО, НО С ТРУДОМ"
            Title     = "Свободно всего $freeStr ОЗУ — запуск возможен на грани"
            Details   = "Система активно задействует файл подкачки. Закройте браузер перед стартом, чтобы помочь модели."
            RecPreset = "fast"
        }
    }

    if ($info.FreeRamGB -lt $reqRam) {
        return @{
            Level     = "doubt"
            Badge     = "🟡 С ТРУДОМ (НА ГРАНИ)"




Title     = "Оперативной памяти впритык ($freeStr при норме ~$reqRam ГБ)"
Details   = "Модель запустится, но возможны задержки из-за подкачки. Для более плавной работы лучше выбрать режим попроще."
RecPreset = "fast"
}
}
if (($info.HasCuda -or ($info.HasGoodGpu -and $info.VramGB -ge 3.0)) -and $info.FreeRamGB -ge ($reqRam + 1.5)) {
return @{
Level     = "great"
Badge     = "🟢 ОТЛИЧНО"
Title     = "Идеальная конфигурация с аппаратным ускорением GPU"
Details   = "Модель свободно помещается в ОЗУ (нужно ~$reqRam ГБ, свободно $freeStr). Видеокарта ускорит расчёт в 4–8 раз."
RecPreset = if ($info.FreeRamGB -ge 6.5) { "high" } else { "balanced" }
}
}
return @{
Level     = "good"
Badge     = "🟢 ХОРОШО"
Title     = "Система уверенно справится с выбранной моделью"
Details   = "Свободно $freeStr ОЗУ (нужно ~$reqRam ГБ). Обработка пройдёт стабильно на процессоре ($($info.CpuCores))."
RecPreset = "balanced"
}
}


function global:New-StudioHardwareReportCard {
    param(
        [int]$Width = 608,
        [scriptblock]$OnApplyRecommendation
    )

    $t = $global:CurrentTheme

    $box = New-Object System.Windows.Forms.Panel
    $box.Size = New-Object System.Drawing.Size($Width, 330)
    $box.BackColor = $t.BgMain
    $box.Add_Paint({
        param($s, $e)
        $pen = New-Object System.Drawing.Pen($global:CurrentTheme.Border, 1)
        $e.Graphics.DrawRectangle($pen, 0, 0, ($s.Width - 1), ($s.Height - 1))
        $pen.Dispose()
    })

    $lblHead = New-Object System.Windows.Forms.Label
    $lblHead.Text = "ДИАГНОСТИКА ОБОРУДОВАНИЯ ПК И МОДЕЛЕЙ"
    $lblHead.Font = New-Object System.Drawing.Font("Segoe UI", 8.5, [System.Drawing.FontStyle]::Bold)
    $lblHead.ForeColor = $t.TextMuted
    $lblHead.Location = New-Object System.Drawing.Point(14, 10)
    $lblHead.AutoSize = $true
    $box.Controls.Add($lblHead)

    $fKey = New-Object System.Drawing.Font("Segoe UI", 9.5, [System.Drawing.FontStyle]::Bold)
    $fVal = New-Object System.Drawing.Font("Segoe UI", 9.5)

    $rowDefs = @(
        @{ Key = "Система (ОС)";  Id = "os" },
        @{ Key = "Процессор";     Id = "cpu" },
        @{ Key = "Память (ОЗУ)";  Id = "ram" },
        @{ Key = "Видеокарта";    Id = "gpu" },
        @{ Key = "Технологии";    Id = "tech" },
        @{ Key = "Модели (веса)"; Id = "models" },
        @{ Key = "Накопители";    Id = "disks" }
    )

    $valLabels = @{}
    $rowPanels = @{}
    $rowY = 34
    $rowH = 26
    for ($i = 0; $i -lt $rowDefs.Count; $i++) {
        $rd = $rowDefs.GetValue($i)
        $rowPanel = New-Object System.Windows.Forms.Panel
        $rowPanel.Location = New-Object System.Drawing.Point(12, $rowY)
        $rowPanel.Size = New-Object System.Drawing.Size(($Width - 24), $rowH)
        $rowPanel.BackColor = if ($i % 2 -eq 0) { $t.Surface } else { $t.SurfaceAlt }

        $lk = New-Object System.Windows.Forms.Label
        $lk.Text = $rd.Key; $lk.Font = $fKey; $lk.ForeColor = $t.TextMuted
        $lk.Location = New-Object System.Drawing.Point(10, 4); $lk.Size = New-Object System.Drawing.Size(130, 18)

        $lv = New-Object System.Windows.Forms.Label
        $lv.Text = "—"; $lv.Font = $fVal; $lv.ForeColor = $t.TextPrimary
        $lv.Location = New-Object System.Drawing.Point(144, 4); $lv.Size = New-Object System.Drawing.Size(($Width - 176), 18)

        $rowPanel.Controls.AddRange(@($lk, $lv))
        $box.Controls.Add($rowPanel)
        $valLabels[$rd.Id] = $lv
        $rowPanels[$rd.Id] = $rowPanel
        $rowY += $rowH
    }

    # Нижняя карточка вердикта
    $verdictBox = New-Object System.Windows.Forms.Panel
    $verdictBox.Location = New-Object System.Drawing.Point(12, ($rowY + 8))
    $verdictBox.Size = New-Object System.Drawing.Size(($Width - 24), 78)
    $verdictBox.BackColor = $t.SurfaceAlt
    $verdictBox.Add_Paint({
        param($s, $e)
        $pen = New-Object System.Drawing.Pen($global:CurrentTheme.Border, 1)
        $e.Graphics.DrawRectangle($pen, 0, 0, ($s.Width - 1), ($s.Height - 1))
        $pen.Dispose()
    })

    $lblBadge = New-Object System.Windows.Forms.Label
    $lblBadge.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold)
    $lblBadge.Location = New-Object System.Drawing.Point(12, 8); $lblBadge.AutoSize = $true

    $lblVTitle = New-Object System.Windows.Forms.Label
    $lblVTitle.Font = New-Object System.Drawing.Font("Segoe UI", 9.5, [System.Drawing.FontStyle]::Bold)
    $lblVTitle.ForeColor = $t.TextPrimary
    $lblVTitle.Location = New-Object System.Drawing.Point(190, 9); $lblVTitle.Size = New-Object System.Drawing.Size(($Width - 374), 20)

    $lblVDesc = New-Object System.Windows.Forms.Label
    $lblVDesc.Font = New-Object System.Drawing.Font("Segoe UI", 9)
    $lblVDesc.ForeColor = $t.TextMuted
    $lblVDesc.Location = New-Object System.Drawing.Point(12, 34); $lblVDesc.Size = New-Object System.Drawing.Size(($Width - 196), 36)

    $btnApply = New-StudioButton -Text "✨ Применить совет" -Width 156 -Height 34
    $btnApply.Location = New-Object System.Drawing.Point(($Width - 188), 22)
    $btnApply.Tag = "balanced"
    $btnApply.Add_Click({
        if ($OnApplyRecommendation) { & $OnApplyRecommendation ([string]$btnApply.Tag) }
    }.GetNewClosure())

    $verdictBox.Controls.AddRange(@($lblBadge, $lblVTitle, $lblVDesc, $btnApply))
    $box.Controls.Add($verdictBox)

    $refreshFn = {
        param([string]$CurrentPreset)
        $th   = $global:CurrentTheme
        $sys  = Get-StudioSystemInfo
        $mods = @(Get-StudioInstalledModels)

        $freeStr = if ($sys.FreeRamGB -lt 1.0) { "$($sys.FreeRamMB) МБ" } else { "$($sys.FreeRamGB) ГБ" }
        $vramStr = if ($sys.VramGB -gt 0) { " ($($sys.VramGB) ГБ VRAM)" } else { "" }

        $valLabels["os"].Text   = $sys.OsText
        $valLabels["cpu"].Text  = "$($sys.CpuName) ($($sys.CpuCores))"
        $valLabels["ram"].Text  = "Всего: $($sys.TotalRamGB) ГБ  •  Свободно: $freeStr$($sys.RamExtra)"
        $valLabels["gpu"].Text  = "$($sys.GpuName)$vramStr"
        $valLabels["tech"].Text = $sys.GpuTech

        if ($mods.Count -gt 0) {
            $mTxt = ($mods | ForEach-Object { "$($_.Name) ($($_.SizeMB) МБ, ~ОЗУ $($_.EstRam) ГБ)" }) -join ", "
            $valLabels["models"].Text = $mTxt
        } else {
            $valLabels["models"].Text = "Встроенная системная модель (дополнительные веса не найдены)"
        }

        $valLabels["ram"].ForeColor = if ($sys.FreeRamGB -lt 1.2) {
            $th.AccentRed
        } elseif ($sys.FreeRamGB -lt 2.8) {
            [System.Drawing.Color]::FromArgb(217, 119, 6)
        } else {
            [System.Drawing.Color]::FromArgb(22, 163, 74)
        }

        # Заполняем строку «Накопители» столбиком с динамической высотой
        $dList = [object[]]@($sys.Disks)
        $diskLines = @($sys.DiskLines | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
if ($diskLines.Count -eq 0) {
    foreach ($di in [System.IO.DriveInfo]::GetDrives()) {
        if ($di.IsReady -and $di.DriveType -eq "Fixed") {
            $diskLines += "• Диск $($di.Name.TrimEnd('\')) — $([Math]::Round($di.TotalSize / 1GB, 0)) ГБ"
        }
    }
}
if ($diskLines.Count -eq 0) { $diskLines = @("• Накопитель не определён") }

        foreach ($dItem in $dList) { $diskLines += $dItem.Text }
        if ($diskLines.Count -eq 0) { $diskLines = @("• Накопители не определены") }

        $lblDisks = $valLabels["disks"]
        $pnlDisks = $rowPanels["disks"]
        $lblDisks.Text = ($diskLines -join "`r`n")
        $lblDisks.ForeColor = if ($sys.HasSsd) { [System.Drawing.Color]::FromArgb(34, 197, 94) } else { $th.TextPrimary }

        $dHeight = [Math]::Max(26, ($diskLines.Count * 20 + 8))
        $lblDisks.Height = $dHeight - 6
        $pnlDisks.Height = $dHeight

        $verdictBox.Location = New-Object System.Drawing.Point(12, ($pnlDisks.Bottom + 8))
        $box.Height = $verdictBox.Bottom + 12

        $v = Get-StudioHardwareVerdict -Preset $CurrentPreset
        $lblBadge.Text  = $v.Badge
        $lblVTitle.Text = $v.Title
        $lblVDesc.Text  = $v.Details
        $btnApply.Tag   = $v.RecPreset

        $lblBadge.ForeColor = switch ($v.Level) {
            "great" { [System.Drawing.Color]::FromArgb(22, 163, 74) }
            "good"  { [System.Drawing.Color]::FromArgb(37, 99, 235) }
            "doubt" { [System.Drawing.Color]::FromArgb(217, 119, 6) }
            default { $th.AccentRed }
        }
    }.GetNewClosure()

    return @{
        Control = $box
        Refresh = $refreshFn
    }
}






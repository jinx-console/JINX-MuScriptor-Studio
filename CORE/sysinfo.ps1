$script:CachedSysInfo = $null
function global:Resolve-StudioRamType {
    param([int]$SmbiosCode, [int]$SpeedMhz)
    if ($SmbiosCode -gt 0) {
        $byCode = switch ($SmbiosCode) { 20 { "DDR" } 21 { "DDR2" } 24 { "DDR3" } 26 { "DDR4" } 34 { "DDR5" } default { "" } }
        if ($byCode -ne "") { return $byCode }
    }
    if ($SpeedMhz -gt 0) {
        if ($SpeedMhz -le 400) { return "DDR1" }; if ($SpeedMhz -le 1066) { return "DDR2" }; if ($SpeedMhz -lt 2133) { return "DDR3" }; if ($SpeedMhz -le 4800) { return "DDR4" }; return "DDR5"
    }
    return ""
}
function global:Get-StudioSystemInfo {
    if ($null -ne $script:CachedSysInfo) { return $script:CachedSysInfo }
    $osText = "Windows"; $os = $null
    try { $os = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue; if ($os) { $cap = "$($os.Caption)".Replace("Microsoft ", "").Trim(); $osText = "$cap ($($os.OSArchitecture), build $($os.BuildNumber))" } } catch {}
    $boardText = "Unknown"; $boardRaw = ""
    try {
        $bb = Get-CimInstance Win32_BaseBoard -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($bb) { $man = "$($bb.Manufacturer)".Replace("ASUSTeK COMPUTER INC.", "ASUS").Replace("Micro-Star International Co., Ltd.", "MSI").Replace("Gigabyte Technology Co., Ltd.", "Gigabyte").Trim(); $boardRaw = "$man $($bb.Product)".Trim(); $boardText = $boardRaw }
        $bios = Get-CimInstance Win32_BIOS -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($bios -and $bios.SMBIOSBIOSVersion) { $boardText += " (BIOS: $($bios.SMBIOSBIOSVersion.Trim()))" }
    } catch {}
    $cpuName = "Unknown CPU"; $coreNum = [int][Math]::Max(1, [Environment]::ProcessorCount); $cpuCores = "$coreNum threads"
    try {
        $cpu = Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($cpu) { $cpuName = ("$($cpu.Name)" -replace "\s+", " ").Trim(); $ghz = [Math]::Round($cpu.MaxClockSpeed / 1000.0, 2); $cReal = if ([int]$cpu.NumberOfCores -gt 0) { [int]$cpu.NumberOfCores } else { $coreNum }; $lReal = if ([int]$cpu.NumberOfLogicalProcessors -gt 0) { [int]$cpu.NumberOfLogicalProcessors } else { $cReal }; $coreNum = $cReal; $cpuCores = "$cReal cores / $lReal threads • $ghz GHz" }
    } catch {}
    $totalRam = 8.0; $usableRam = 8.0; $freeRam = 4.0; $freeRamMB = 4096
    try { if ($os) { $usableRam = [Math]::Round([double]$os.TotalVisibleMemorySize / 1MB, 1); $totalRam = $usableRam; $freeRam = [Math]::Round([double]$os.FreePhysicalMemory / 1MB, 2); $freeRamMB = [int][Math]::Round([double]$os.FreePhysicalMemory / 1KB, 0) } } catch {}
    $ramStickItems = @(); $ramQueryNames = @()
    try {
        $memSticks = @(Get-CimInstance Win32_PhysicalMemory -ErrorAction SilentlyContinue)
        if ($memSticks.Count -gt 0) {
            $physSum = 0.0; $idxSt = 0; $badWords = @("Undefined", "Unknown", "To Be Filled", "0000", "Manufacturer", "PartNum", "None", "To Be Filled By O.E.M.")
            foreach ($ms in $memSticks) {
                $idxSt++; $capB = [double]$ms.Capacity; $physSum += $capB; $capGb = if ($capB -gt 0) { [Math]::Round($capB / 1GB, 1) } else { 0 }
                $sSpd = if ($ms.ConfiguredClockSpeed -gt 0) { [int]$ms.ConfiguredClockSpeed } else { [int]$ms.Speed }; $sType = Resolve-StudioRamType -SmbiosCode ([int]$ms.SMBIOSMemoryType) -SpeedMhz $sSpd
                $man = "$($ms.Manufacturer)".Trim(); $part = "$($ms.PartNumber)".Trim()
                if ($badWords -contains $man) { $man = "" }; if ($badWords -contains $part -or $part.StartsWith("Array1_PartNumber")) { $part = "" }
                $stTitle = "$man $part".Trim(); if ($stTitle -ne "") { $ramQueryNames += $stTitle }; if ($stTitle -eq "") { $stTitle = "RAM Module #$idxSt" }
                $stSpec = @(); if ($sType -ne "") { $stSpec += $sType }; if ($sSpd -gt 0) { $stSpec += "$sSpd MHz" }
                $stTail = if ($stSpec.Count -gt 0) { " [" + ($stSpec -join ", ") + "]" } else { "" }
                $ramStickItems += "• $stTitle - $capGb GB$stTail"
            }
            if ($physSum -gt 0) { $totalRam = [Math]::Round($physSum / 1GB, 1) }
        }
    } catch {}
    $usedRam = [Math]::Round([Math]::Max(0.0, ($usableRam - $freeRam)), 2); $usedRamMB = [int][Math]::Round($usedRam * 1024, 0)
    $gpuName = "Integrated Graphics"; $vramGB = 0.0; $gpuTech = "CPU / DirectML (Basic)"; $hasCuda = $false; $hasGoodGpu = $false
    try {
        $gpus = @(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue); $bestGpu = $gpus | Sort-Object AdapterRAM -Descending | Select-Object -First 1
        if ($bestGpu) {
            $gpuName = "$($bestGpu.Name)".Trim(); if ($bestGpu.AdapterRAM -gt 0) { $vramGB = [Math]::Round([double]$bestGpu.AdapterRAM / 1GB, 1) }
            try {
                $regGpus = Get-ItemProperty "HKLM:\SYSTEM\ControlSet001\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}\00*" -Name "HardwareInformation.qwMemorySize" -ErrorAction SilentlyContinue
                foreach ($rg in $regGpus) { $propQw = $rg.PSObject.Properties["HardwareInformation.qwMemorySize"]; $qw = if ($propQw) { [double]$propQw.Value } else { 0.0 }; if ($qw -gt 0) { $rGb = [Math]::Round($qw / 1GB, 1); if ($rGb -gt $vramGB) { $vramGB = $rGb } } }
            } catch {}
            if ($gpuName -match "NVIDIA|GeForce|RTX|GTX|Quadro") { $hasCuda = $true; $hasGoodGpu = $true; $nvidiaSmi = Get-Command "nvidia-smi" -ErrorAction SilentlyContinue; $cudaTag = if ($nvidiaSmi) { "CUDA Ready ✓" } else { "CUDA (Driver needed)" }; $gpuTech = "$cudaTag • Tensor/FP16 • DirectML" }
            elseif ($gpuName -match "Radeon|AMD|RX ") { $hasGoodGpu = $true; $gpuTech = "DirectML • ROCm/Vulkan • FP16" }
            elseif ($gpuName -match "Arc") { $hasGoodGpu = $true; $gpuTech = "DirectML • OneAPI / XMX" }
            else { $gpuTech = "DirectML (iGPU) • Shared Memory" }
        }
    } catch {}
    $diskItems = @(); $diskRawNames = @()
    try {
        foreach ($d in @(Get-CimInstance Win32_DiskDrive -ErrorAction Stop)) {
            $rawModel = if ($d.Model) { "$($d.Model)".Trim() } else { "Drive" }; $cleanModel = $rawModel.Replace(" ATA Device", "").Replace(" SCSI Device", "").Replace(" USB Device", "").Trim()
            if ($cleanModel -ne "Drive") { $diskRawNames += $cleanModel }; $sizeGB = if ($d.Size -gt 0) { " - $([Math]::Round([double]$d.Size / 1GB, 0)) GB" } else { "" }
            $pnp = "$($d.PNPDeviceID)"; $isSsd = ($pnp -match "NVME") -or ($cleanModel -match "NVMe|NVM|SSD|Solid State|KINGSTON SA|Samsung SSD|ADATA SU|SPCC")
            $mType = if ($pnp -match "NVME" -or $cleanModel -match "NVMe|NVM") { "NVMe SSD" } elseif ($isSsd) { "SSD" } elseif ("$($d.InterfaceType)" -eq "USB") { "USB" } else { "HDD" }
            $diskItems += [PSCustomObject]@{ Text = "• $cleanModel$sizeGB [$mType]"; IsSsd = $isSsd }
        }
    } catch {}
    if ($diskItems.Count -eq 0) { foreach ($di in [System.IO.DriveInfo]::GetDrives()) { if ($di.IsReady -and $di.DriveType -eq "Fixed") { $diskItems += [PSCustomObject]@{ Text = "• Drive $($di.Name.Substring(0,2)) - $([Math]::Round($di.TotalSize/1GB,0)) GB (free $([Math]::Round($di.AvailableFreeSpace/1GB,0)) GB)"; IsSsd = $false } } } }
    if ($diskItems.Count -eq 0) { $diskItems += [PSCustomObject]@{ Text = "• Storage device not detected"; IsSsd = $false } }
    $ramPrimaryQuery = if ($ramQueryNames.Count -gt 0) { ($ramQueryNames | Select-Object -Unique) -join " / " } else { "$totalRam GB RAM" }
    $diskPrimaryQuery = if ($diskRawNames.Count -gt 0) { $diskRawNames } else { "Storage Drive" }
    $script:CachedSysInfo = @{ OsText=$osText; BoardText=$boardText; BoardRaw=$boardRaw; CpuName=$cpuName; CpuCores=$cpuCores; CoreNum=$coreNum; TotalRamGB=$totalRam; UsableRamGB=$usableRam; UsedRamGB=$usedRam; UsedRamMB=$usedRamMB; FreeRamGB=$freeRam; FreeRamMB=$freeRamMB; RamStickItems=$ramStickItems; RamQuery=$ramPrimaryQuery; GpuName=$gpuName; VramGB=$vramGB; GpuTech=$gpuTech; HasCuda=$hasCuda; HasGoodGpu=$hasGoodGpu; DiskItems=$diskItems; DiskQuery=$diskPrimaryQuery }
    return $script:CachedSysInfo
}
function global:Get-StudioHardwareVerdict {
    param([string]$ModelName = "muscriptor-medium", $SysData = $null)
    $info = if ($null -ne $SysData) { $SysData } else { Get-StudioSystemInfo }
    $cores  = if ($info.CoreNum) { [int]$info.CoreNum } else { 2 }
    $ram    = [double]$info.TotalRamGB
    $vram   = [double]$info.VramGB
    $hasSsd = (@($info.DiskItems) | Where-Object { $_.IsSsd }).Count -gt 0
    $sCpu  = if ($cores -le 2) { 8 } elseif ($cores -le 4) { 16 } elseif ($cores -le 8) { 24 } elseif ($cores -le 16) { 28 } else { 32 }
    $sGpu  = if (-not $info.HasGoodGpu -or $vram -lt 1.5) { 4 } elseif ($vram -lt 3.5) { 15 } elseif ($vram -lt 6.5) { 25 } elseif ($vram -lt 12.5) { 33 } else { 40 }
    $sRam  = if ($ram -le 2.5) { 2 } elseif ($ram -le 4.5) { 11 } elseif ($ram -le 8.5) { 17 } elseif ($ram -le 16.5) { 22 } else { 24 }
    $sDisk = if ($hasSsd) { 4 } else { 0 }
    $pcPower = $sCpu + $sGpu + $sRam + $sDisk
    $reqPower = switch ($ModelName) { "muscriptor-small" { 22 } "muscriptor-large" { 62 } default { 42 } }
    $delta = $pcPower - $reqPower
    if ($delta -lt -22) { return @{ Badge = "⚫ NOT COMPATIBLE"; Title = "Far below minimum specs for $ModelName"; Color = [System.Drawing.Color]::FromArgb(71, 85, 105) } }
    elseif ($delta -lt -10) { return @{ Badge = "🪫 BARELY FITS (SLOW)"; Title = "Below minimum specs for $ModelName"; Color = [System.Drawing.Color]::FromArgb(234, 88, 12) } }
    elseif ($delta -lt -2) { return @{ Badge = "🥉 TIGHT FIT"; Title = "Near minimum threshold for $ModelName"; Color = [System.Drawing.Color]::FromArgb(245, 208, 0) } }
    elseif ($delta -le 8) { return @{ Badge = "🎯 EXACT MATCH"; Title = "Matches minimum specs for $ModelName"; Color = [System.Drawing.Color]::FromArgb(13, 148, 136) } }
    elseif ($delta -le 22) { return @{ Badge = "🎮 GOOD FIT"; Title = "Comfortably exceeds specs for $ModelName"; Color = [System.Drawing.Color]::FromArgb(37, 99, 235) } }
    elseif ($delta -le 38) { return @{ Badge = "💪 GREAT FIT (FAST GPU)"; Title = "Strong hardware with plenty of headroom"; Color = [System.Drawing.Color]::FromArgb(22, 163, 74) } }
    else { return @{ Badge = "🚀✨ OVERKILL / FUTURE"; Title = "Extreme workstation power for $ModelName"; Color = [System.Drawing.Color]::FromArgb(124, 58, 237) } }
}
function global:New-StudioHardwareReportCard {
    param([int]$Width = 608, [scriptblock]$OnApplyRecommendation, [scriptblock]$OnResize)
    $t = $global:CurrentTheme
    $box = New-Object System.Windows.Forms.Panel; $box.Size = New-Object System.Drawing.Size($Width, 380); $box.BackColor = $t.BgMain
    $box.Add_Paint({ param($s, $e) $pen = New-Object System.Drawing.Pen($global:CurrentTheme.Border, 1); $e.Graphics.DrawRectangle($pen, 0, 0, ($s.Width - 1), ($s.Height - 1)); $pen.Dispose() })
    $lblHead = New-Object System.Windows.Forms.Label; $lblHead.Text = "PC HARDWARE DIAGNOSTICS"; $lblHead.Font = New-Object System.Drawing.Font("Segoe UI", 8.5, [System.Drawing.FontStyle]::Bold); $lblHead.ForeColor = $t.TextMuted; $lblHead.Location = New-Object System.Drawing.Point(14, 10); $lblHead.AutoSize = $true; $box.Controls.Add($lblHead)
    $fKey = New-Object System.Drawing.Font("Segoe UI", 9.5, [System.Drawing.FontStyle]::Bold); $fVal = New-Object System.Drawing.Font("Segoe UI", 9.5); $fBtn = New-Object System.Drawing.Font("Segoe UI", 8, [System.Drawing.FontStyle]::Bold)
    $fItalicI = New-Object System.Drawing.Font("Georgia", 9.5, [System.Drawing.FontStyle]3)
    $newInfoBtn = {
        param([string]$DevId)
        $b = New-Object System.Windows.Forms.Panel
        $b.Size = New-Object System.Drawing.Size(20, 20)
        $b.Cursor = [System.Windows.Forms.Cursors]::Hand
        $b.Tag = @{ Id = $DevId; Query = ""; Category = ""; Text = "i"; Hover = $false; Enabled = $true; FontI = $fItalicI; FontB = $fBtn }
        $b.Add_MouseEnter({ param($s, $e) $s.Tag.Hover = $true; $s.Invalidate() })
        $b.Add_MouseLeave({ param($s, $e) $s.Tag.Hover = $false; $s.Invalidate() })
        $b.Add_Paint({
            param($s, $e)
            $g = $e.Graphics
            $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
            $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit
            $th = $global:CurrentTheme
            $bgCol = if ($s.Tag.Hover) { $th.AccentRed } else { $th.SurfaceAlt }
            $fgCol = if ($s.Tag.Hover) { [System.Drawing.Color]::White } else { $th.TextPrimary }
            $bdCol = if ($s.Tag.Hover) { $th.AccentRed } else { $th.Border }
            $br = New-Object System.Drawing.SolidBrush($bgCol)
            $pn = New-Object System.Drawing.Pen($bdCol, 1)
            $g.FillEllipse($br, 1, 1, 17, 17)
            $g.DrawEllipse($pn, 1, 1, 17, 17)
            $br.Dispose(); $pn.Dispose()
            $sf = New-Object System.Drawing.StringFormat
            $sf.Alignment = [System.Drawing.StringAlignment]::Center
            $sf.LineAlignment = [System.Drawing.StringAlignment]::Center
            $tBr = New-Object System.Drawing.SolidBrush($fgCol)
            $fUse = if ($s.Tag.Text -eq "i") { $s.Tag.FontI } else { $s.Tag.FontB }; if (-not $fUse) { $fUse = New-Object System.Drawing.Font("Segoe UI", 8.5, [System.Drawing.FontStyle]::Bold) }
            $g.DrawString([string]$s.Tag.Text, $fUse, $tBr, (New-Object System.Drawing.RectangleF(0, 0, 20, 20)), $sf)
            $tBr.Dispose(); $sf.Dispose()
        }.GetNewClosure())
        return $b
    }
    $rowDefs = @(
        @{ Key = "OS / System"; Id = "os"; HasInfo = $false }, @{ Key = "Motherboard"; Id = "board"; HasInfo = $true },
        @{ Key = "Processor"; Id = "cpu"; HasInfo = $true }, @{ Key = "Memory (RAM)"; Id = "ram"; HasInfo = $true },
        @{ Key = "Graphics"; Id = "gpu"; HasInfo = $true }, @{ Key = "Acceleration"; Id = "tech"; HasInfo = $true }
    )
    $valLabels = @{}; $rowPanels = @{}; $infoBtns = @{}; $rowY = 34; $rowH = 26
    for ($i = 0; $i -lt $rowDefs.Count; $i++) {
        $rd = $rowDefs[$i]
        $rowPanel = New-Object System.Windows.Forms.Panel; $rowPanel.Location = New-Object System.Drawing.Point(12, $rowY); $rowPanel.Size = New-Object System.Drawing.Size(($Width - 24), $rowH); $rowPanel.BackColor = if ($i % 2 -eq 0) { $t.Surface } else { $t.SurfaceAlt }
        $lk = New-Object System.Windows.Forms.Label; $lk.Text = $rd.Key; $lk.Font = $fKey; $lk.ForeColor = $t.TextMuted; $lk.Location = New-Object System.Drawing.Point(10, 4); $lk.Size = New-Object System.Drawing.Size(130, 18)
        $valW = if ($rd.HasInfo) { ($Width - 200) } else { ($Width - 176) }
        $lv = New-Object System.Windows.Forms.Label; $lv.Text = "-"; $lv.Font = $fVal; $lv.ForeColor = $t.TextPrimary; $lv.Location = New-Object System.Drawing.Point(144, 4); $lv.Size = New-Object System.Drawing.Size($valW, 18)
        $rowPanel.Controls.AddRange(@($lk, $lv))
        if ($rd.HasInfo) { $ib = & $newInfoBtn $rd.Id; $ib.Location = New-Object System.Drawing.Point(($Width - 48), 3); $rowPanel.Controls.Add($ib); $infoBtns[$rd.Id] = $ib }
        $box.Controls.Add($rowPanel); $valLabels[$rd.Id] = $lv; $rowPanels[$rd.Id] = $rowPanel; $rowY += $rowH
    }
    $ramSticksContainer = New-Object System.Windows.Forms.Panel; $ramSticksContainer.Location = New-Object System.Drawing.Point(12, 138); $ramSticksContainer.Size = New-Object System.Drawing.Size(($Width - 24), 48); $ramSticksContainer.BackColor = $t.SurfaceAlt; $box.Controls.Add($ramSticksContainer)
    $disksContainer = New-Object System.Windows.Forms.Panel; $disksContainer.Location = New-Object System.Drawing.Point(12, 190); $disksContainer.Size = New-Object System.Drawing.Size(($Width - 24), 48); $disksContainer.BackColor = $t.Surface; $box.Controls.Add($disksContainer)
    $btnStorageInfo = & $newInfoBtn "storage"; $btnStorageInfo.Location = New-Object System.Drawing.Point(($Width - 48), 3); $infoBtns["storage"] = $btnStorageInfo
    $reqPanel = New-Object System.Windows.Forms.Panel; $reqPanel.Location = New-Object System.Drawing.Point(12, 242); $reqPanel.Size = New-Object System.Drawing.Size(($Width - 24), 28); $reqPanel.BackColor = $t.SurfaceAlt
    $lkReq = New-Object System.Windows.Forms.Label; $lkReq.Text = "Official min requests for"; $lkReq.Font = $fKey; $lkReq.ForeColor = $t.TextMuted; $lkReq.Location = New-Object System.Drawing.Point(10, 6); $lkReq.Size = New-Object System.Drawing.Size(164, 18)
    $cmbReqModel = New-Object System.Windows.Forms.ComboBox; $cmbReqModel.DropDownStyle = [System.Windows.Forms.ComboBoxStyle]::DropDownList; $cmbReqModel.Font = New-Object System.Drawing.Font("Segoe UI", 8.5, [System.Drawing.FontStyle]::Bold); $cmbReqModel.BackColor = $t.Surface; $cmbReqModel.ForeColor = $t.TextPrimary; $cmbReqModel.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
    [void]$cmbReqModel.Items.AddRange(@("muscriptor-small", "muscriptor-medium", "muscriptor-large")); $cmbReqModel.SelectedIndex = 1; $cmbReqModel.Location = New-Object System.Drawing.Point(175, 3); $cmbReqModel.Size = New-Object System.Drawing.Size(128, 22)
    $lvReq = New-Object System.Windows.Forms.Label; $lvReq.Text = "-"; $lvReq.Font = New-Object System.Drawing.Font("Segoe UI", 8.5); $lvReq.ForeColor = $t.TextPrimary; $lvReq.Location = New-Object System.Drawing.Point(308, 6); $lvReq.Size = New-Object System.Drawing.Size(($Width - 324), 18)
    $cmbReqModel.Tag = @{ Eval = $null; Syncing = $false; Sys = $null }
    $cmbReqModel.Add_SelectionChangeCommitted({ param($s, $e) if ($s.Tag -and -not $s.Tag.Syncing -and $s.Tag.Eval -and $s.SelectedItem) { & $s.Tag.Eval ([string]$s.SelectedItem) $s.Tag.Sys } })
    $cmbReqModel.Add_SelectedIndexChanged({ param($s, $e) if ($s.Tag -and -not $s.Tag.Syncing -and $s.Tag.Eval -and $s.SelectedItem) { & $s.Tag.Eval ([string]$s.SelectedItem) $s.Tag.Sys } })
    $reqPanel.Controls.AddRange(@($lkReq, $cmbReqModel, $lvReq)); $box.Controls.Add($reqPanel)
    $verdictBox = New-Object System.Windows.Forms.Panel; $verdictBox.Location = New-Object System.Drawing.Point(12, 278); $verdictBox.Size = New-Object System.Drawing.Size(($Width - 24), 38); $verdictBox.BackColor = $t.SurfaceAlt
    $verdictBox.Add_Paint({ param($s, $e) $pen = New-Object System.Drawing.Pen($global:CurrentTheme.Border, 1); $e.Graphics.DrawRectangle($pen, 0, 0, ($s.Width - 1), ($s.Height - 1)); $pen.Dispose() })
    $lblBadge = New-Object System.Windows.Forms.Label; $lblBadge.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold); $lblBadge.Location = New-Object System.Drawing.Point(12, 9); $lblBadge.AutoSize = $true
    $lblVTitle = New-Object System.Windows.Forms.Label; $lblVTitle.Font = New-Object System.Drawing.Font("Segoe UI", 9.5, [System.Drawing.FontStyle]::Bold); $lblVTitle.ForeColor = $t.TextPrimary; $lblVTitle.Location = New-Object System.Drawing.Point(224, 10); $lblVTitle.Size = New-Object System.Drawing.Size(($Width - 256), 20)
    $verdictBox.Controls.AddRange(@($lblBadge, $lblVTitle)); $box.Controls.Add($verdictBox)
    $webInfoBox = New-Object System.Windows.Forms.Panel; $webInfoBox.Size = New-Object System.Drawing.Size(($Width - 24), 124); $webInfoBox.BackColor = $t.Surface; $webInfoBox.Visible = $false
    $webInfoBox.Add_Paint({ param($s, $e) $pen = New-Object System.Drawing.Pen($global:CurrentTheme.AccentRed, 1); $e.Graphics.DrawRectangle($pen, 0, 0, ($s.Width - 1), ($s.Height - 1)); $pen.Dispose() })
    $lblWebTitle = New-Object System.Windows.Forms.Label; $lblWebTitle.Font = New-Object System.Drawing.Font("Segoe UI", 9, [System.Drawing.FontStyle]::Bold); $lblWebTitle.ForeColor = $t.AccentRed; $lblWebTitle.Location = New-Object System.Drawing.Point(10, 7); $lblWebTitle.Size = New-Object System.Drawing.Size(($Width - 178), 18)
    $btnWebGoogle = New-Object System.Windows.Forms.Button; $btnWebGoogle.Text = "🌐 Google"; $btnWebGoogle.Font = $fBtn; $btnWebGoogle.Size = New-Object System.Drawing.Size(74, 21); $btnWebGoogle.Location = New-Object System.Drawing.Point(($Width - 134), 5); $btnWebGoogle.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat; $btnWebGoogle.FlatAppearance.BorderSize = 1; $btnWebGoogle.FlatAppearance.BorderColor = $t.Border; $btnWebGoogle.BackColor = $t.SurfaceAlt; $btnWebGoogle.ForeColor = $t.TextPrimary; $btnWebGoogle.Cursor = [System.Windows.Forms.Cursors]::Hand; $btnWebGoogle.Tag = ""
    $btnWebGoogle.Add_Click({ param($s, $e) if ($s.Tag) { Start-Process -FilePath ([string]$s.Tag) } })
    $btnWebClose = New-Object System.Windows.Forms.Button; $btnWebClose.Text = "✕"; $btnWebClose.Font = $fBtn; $btnWebClose.Size = New-Object System.Drawing.Size(26, 21); $btnWebClose.Location = New-Object System.Drawing.Point(($Width - 54), 5); $btnWebClose.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat; $btnWebClose.FlatAppearance.BorderSize = 1; $btnWebClose.FlatAppearance.BorderColor = $t.Border; $btnWebClose.BackColor = $t.SurfaceAlt; $btnWebClose.ForeColor = $t.TextMuted; $btnWebClose.Cursor = [System.Windows.Forms.Cursors]::Hand
    $lblWebBody = New-Object System.Windows.Forms.RichTextBox; $lblWebBody.ReadOnly = $true; $lblWebBody.BorderStyle = [System.Windows.Forms.BorderStyle]::None; $lblWebBody.BackColor = $t.Surface; $lblWebBody.Font = New-Object System.Drawing.Font("Segoe UI", 9); $lblWebBody.ForeColor = $t.TextPrimary; $lblWebBody.TabStop = $false; $lblWebBody.ScrollBars = [System.Windows.Forms.RichTextBoxScrollBars]::None; $lblWebBody.DetectUrls = $false; $lblWebBody.Location = New-Object System.Drawing.Point(12, 31); $lblWebBody.Size = New-Object System.Drawing.Size(($Width - 48), 96)
    $btnWebGoogle.Visible = $false; $btnWebClose.Location = New-Object System.Drawing.Point(($Width - 54), 5); $lblWebTitle.Size = New-Object System.Drawing.Size(($Width - 76), 18); $webInfoBox.Controls.AddRange(@($lblWebTitle, $btnWebClose, $lblWebBody)); $box.Controls.Add($webInfoBox)
    $layoutState = @{ BaseHeight = 380; VerdictY = 328 }
    $recalcBoxHeight = {
        param([bool]$ShowWeb = $false)
        $webInfoBox.Visible = $ShowWeb
        $hNow = $layoutState.BaseHeight
        if ($ShowWeb) {
            $measured = [System.Windows.Forms.TextRenderer]::MeasureText([string]$lblWebBody.Text, $lblWebBody.Font, (New-Object System.Drawing.Size(($Width - 52), 2000)), [System.Windows.Forms.TextFormatFlags]::WordBreak)
            $bodyH = [Math]::Max(76, ($measured.Height + 24))
            $webH  = 40 + $bodyH
            $lblWebBody.Size = New-Object System.Drawing.Size(($Width - 48), $bodyH)
            $webY = $layoutState.VerdictY + 44
            $webInfoBox.SetBounds(12, $webY, ($Width - 24), $webH)
            $hNow = $webY + $webH + 14
        }
        $box.Height = $hNow
        $box.Size = New-Object System.Drawing.Size($Width, $hNow)
        if ($box.Tag) { & $box.Tag $hNow } elseif ($OnResize) { & $OnResize $hNow }
    }.GetNewClosure()
    $btnWebClose.Add_Click({ & $recalcBoxHeight $false }.GetNewClosure())
    $fetchDeviceInfo = {
        param($ClickedBtn)
        if (-not $ClickedBtn -or -not $ClickedBtn.Tag -or -not $ClickedBtn.Tag.Enabled) { return }
        $devTitle = [string]$ClickedBtn.Tag.Query; $devCat = [string]$ClickedBtn.Tag.Category
        if ([string]::IsNullOrWhiteSpace($devTitle)) { return }
        foreach ($kb in $infoBtns.Values) { $kb.Tag.Enabled = $false }
        $ClickedBtn.Tag.Text = "⏳"; $ClickedBtn.Invalidate(); $ClickedBtn.Update()

        $cleanDev = ($devTitle -replace '\(R\)|\(TM\)|\(C\)|CPU\s*@.*$|@\s*\d+(\.\d+)?\s*GHz', '' -replace '\s+', ' ').Trim()
        if ([string]::IsNullOrWhiteSpace($cleanDev)) { $cleanDev = $devTitle }

        $psLookup = [PowerShell]::Create()
        $null = $psLookup.AddScript({
            param([string]$ModelName, [string]$CategoryName)
            Add-Type -AssemblyName System.Net.Http -ErrorAction SilentlyContinue
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

            $okNet = [System.Net.NetworkInformation.NetworkInterface]::GetIsNetworkAvailable()
            if ($okNet) {
                $dnsOk = $false
                foreach ($hostTest in @("en.wikipedia.org", "8.8.8.8", "1.1.1.1")) {
                    try { $null = [System.Net.Dns]::GetHostEntry($hostTest); $dnsOk = $true; break } catch {}
                }
                $okNet = $dnsOk
            }
            if (-not $okNet) {
                return @{ Title = "$ModelName — Offline"; Body = "No internet connection detected. Check network access and try again." }
            }

            $baseApi = ([char]104 + "ttps" + [char]58 + [char]47 + [char]47 + "en" + [char]46 + "wikipedia" + [char]46 + "org" + [char]47 + "w" + [char]47 + "api" + [char]46 + "php")
            $http = New-Object System.Net.Http.HttpClient
            $http.Timeout = [TimeSpan]::FromSeconds(15)
            $null = $http.DefaultRequestHeaders.TryAddWithoutValidation("User-Agent", "MuScriptor/1.0 (https://github.com)")

            $catHint = switch -Regex ($CategoryName) {
                'Motherboard' { 'motherboard chipset socket' }
                'BIOS'        { 'BIOS UEFI firmware motherboard' }
                'Processor'   { 'microprocessor CPU architecture' }
                'Graphics'    { 'graphics processing unit GPU video card' }
                'Memory'      { 'DDR SDRAM computer memory' }
                'Storage'     { 'solid-state drive hard disk NVMe SATA' }
                'Audio'       { 'sound card audio codec' }
                'Network'     { 'Ethernet Wi-Fi network adapter' }
                'Monitor'     { 'computer monitor display panel' }
                default       { 'computer hardware' }
            }

            $queries = New-Object System.Collections.Generic.List[string]
            $noParens = ($ModelName -replace '\([^\)]*\)', ' ' -replace '\s+', ' ').Trim()
            $words = @($noParens -split '[\s\-_/]+' | Where-Object { $_.Length -ge 2 })

            if ($words.Count -ge 2) {
                $modelCore = ($words | Select-Object -First 3) -join ' '
                $queries.Add("`"$modelCore`"")
                $queries.Add($modelCore)
            } elseif ($noParens.Length -ge 3) {
                $queries.Add($noParens)
            }

            $chipCode = ""
            if ($CategoryName -match 'Processor') {
                $cpuCleanModel = ($noParens -replace '\s+with\s+Radeon.*$|\s+Radeon\b.*$|\s+APU\b.*$|\b(Quad|Dual|Six|Eight|Twelve|Sixteen)-Core\b|\bProcessor\b|,.*$', '' -replace '\s+', ' ').Trim()
                $mCpuIdx = [System.Text.RegularExpressions.Regex]::Match($cpuCleanModel, '\b((?:A\d+|FX|Ryzen\s+\d+|Athlon\s+X\d+|Core\s+(?:Ultra\s+\d+|i\d)|Xeon\s+[A-Z0-9]+|Pentium|Celeron)[\s\-]+[A-Z0-9\-]+)\b')
                $queries.Clear()
                if ($mCpuIdx.Success) {
                    $chipCode = $mCpuIdx.Groups.Item(1).Value.Trim()
                    $queries.Add(([char]34 + $chipCode + [char]34))
                    $queries.Add("$chipCode processor")
                    if ($chipCode -match '^A\d+-8\d+') { $queries.Insert(0, '"Steamroller (microarchitecture)"') }
                    elseif ($chipCode -match '^A\d+-') { $queries.Add('"AMD Accelerated Processing Unit"') }
                } else {
                    $queries.Add($cpuCleanModel)
                }
            } elseif ($CategoryName -match 'Graphics') {
                $mGpuIdx = [System.Text.RegularExpressions.Regex]::Match($noParens, '\b((?:Radeon\s+(?:RX|R\d|HD|Vega|Pro)\s*[A-Z0-9]*|GeForce\s+(?:RTX|GTX|GT|MX)\s*\d+[A-Z]*|UHD\s+Graphics\s*\d*|HD\s+Graphics\s*\d*|Iris\s+[A-Za-z0-9\s]+|Arc\s+[A-Z]\d+))\b')
                if ($mGpuIdx.Success) {
                    $chipCode = ($mGpuIdx.Groups.Item(1).Value -replace '\s+', ' ').Trim()
                    $queries.Insert(0, ([char]34 + $chipCode + [char]34))
                    $queries.Insert(1, "$chipCode graphics")
                }
            } elseif ($CategoryName -match 'Acceleration') {
                $accTopic = if ($ModelName -match 'CUDA') { 'CUDA' } elseif ($ModelName -match 'ROCm') { 'ROCm' } elseif ($ModelName -match 'OneAPI') { 'oneAPI' } else { 'DirectX' }
                $chipCode = $accTopic
                $queries.Clear()
                $queries.Add(([char]34 + $accTopic + [char]34))
            } elseif ($CategoryName -match 'Storage|Drive|SSD|HDD') {
                $drvTech = if ($ModelName -match 'NVMe') { 'NVM Express' } elseif ($ModelName -match 'SSD') { 'Solid-state drive' } elseif ($ModelName -match 'USB') { 'USB flash drive' } else { 'Hard disk drive' }
                $chipCode = $drvTech
                $queries.Clear()
                $queries.Add(([char]34 + $drvTech + [char]34))
            } elseif ($CategoryName -match 'Memory|RAM') {
                if ($ModelName -match '\b(DDR)\b') {
                    $ddrDirect = "$($Matches.Get_Item(1)) SDRAM"
                    $queries.Clear()
                    $queries.Add(([char]34 + $ddrDirect + [char]34))
                }
            } else {
                $chipMatch = [System.Text.RegularExpressions.Regex]::Match($noParens, '(?:^|\b|P\d)([ABHXZQ]\d+E?H?)[A-Z]*\b')
                if ($chipMatch.Success) {
                    $chipCode = $chipMatch.Groups.Item(1).Value
                    $queries.Insert(0, ([char]34 + $chipCode + [char]34 + " " + [char]34 + "List of" + [char]34 + " chipsets"))
                    $queries.Insert(1, ([char]34 + $chipCode + [char]34))
                }
            }

            if ($words.Count -ge 2) {
                $firstTwo = ($words | Select-Object -First 2) -join ' '
                $queries.Add("$firstTwo $catHint")
            }
            if ($words.Count -ge 1) {
                $queries.Add("$($words.GetValue(0)) $catHint")
            }

            $hwGuardRx = 'motherboard|chipset|socket|DirectX|DirectML|CUDA|ROCm|oneAPI|processor|microarchitecture|APU|CPU|GPU|graphics|video|memory|RAM|DDR|drive|SSD|HDD|NVMe|SATA|BIOS|UEFI|firmware|audio|codec|network|Ethernet|Wi-Fi|display|monitor|Intel|AMD|NVIDIA|ASUS|MSI|Gigabyte|ASRock|Kingston|Samsung|Western Digital|Seagate|Realtek'
            $foundPageTitle = ""
            $searchSnippets = New-Object System.Collections.Generic.List[string]

            try {
                if ($CategoryName -match 'Acceleration') {
                    $foundPageTitle = if ($ModelName -match 'CUDA') { 'CUDA' } elseif ($ModelName -match 'ROCm') { 'ROCm' } elseif ($ModelName -match 'OneAPI') { 'oneAPI' } else { 'DirectX' }
                } else {
                    foreach ($qTry in $queries) {
                        $uSearch = "$baseApi`?action=query&list=search&format=json&utf8=1&srlimit=5&srsearch=" + [Uri]::EscapeDataString($qTry)
                        $rawJson = $http.GetStringAsync($uSearch).GetAwaiter().GetResult()
                        $jObj = $rawJson | ConvertFrom-Json
                        if ($jObj -and $jObj.query -and $jObj.query.search -and $jObj.query.search.Count -gt 0) {
                            foreach ($it in $jObj.query.search) {
                                $sn = ([System.Net.WebUtility]::HtmlDecode([System.Text.RegularExpressions.Regex]::Replace([string]$it.snippet, '\x3c[^\x3e]+\x3e', '')) -replace '\s+', ' ').Trim()
                                $combo = "$($it.title) $sn"
                                if ($combo -match $hwGuardRx -and $combo -notmatch '\b(smartphone|Android phone|ZenFone|PadFone|iPhone|mobile phone|business desktops|ThinkCentre|OptiPlex|PowerEdge|G-Sync|FreeSync|PhysX|NVLink|CrossFire)\b') {
                                    if ([string]::IsNullOrWhiteSpace($foundPageTitle) -and $it.title -notmatch '^(Chipset|Motherboard|Computer|AMD|Intel|Nvidia)$') { $foundPageTitle = [string]$it.title }
                                    if ($sn.Length -gt 20 -and -not $searchSnippets.Contains("[$($it.title)] $sn")) {
                                        $searchSnippets.Add("[$($it.title)] $sn")
                                    }
                                }
                            }
                            if (-not [string]::IsNullOrWhiteSpace($foundPageTitle)) { break }
                        }
                    }
                }

                $lines = New-Object System.Collections.Generic.List[string]
                $targetKey = if ($chipCode) { $chipCode } else { ($words | Select-Object -First 1) }
                $pHtml = ""

                if (-not [string]::IsNullOrWhiteSpace($foundPageTitle)) {
                    $isListPage = ($foundPageTitle -match '^List of ')
                    if ($isListPage) {
                        $uParse = "$baseApi`?action=parse&prop=text&format=json&utf8=1&page=" + [Uri]::EscapeDataString($foundPageTitle)
                        $rawParse = $http.GetStringAsync($uParse).GetAwaiter().GetResult()
                        $jParse = $rawParse | ConvertFrom-Json
                        $pHtml = if ($jParse -and $jParse.parse -and $jParse.parse.text) { [string]$jParse.parse.text.'*' } else { "" }
                        if (-not [string]::IsNullOrWhiteSpace($pHtml) -and -not [string]::IsNullOrWhiteSpace($targetKey)) {
                            $rxTr = New-Object System.Text.RegularExpressions.Regex('\x3ctr[^\x3e]*\x3e([\s\S]*?)\x3c/tr\x3e')
                            $rxCell = New-Object System.Text.RegularExpressions.Regex('\x3c(th|td)[^\x3e]*\x3e([\s\S]*?)\x3c/\1\x3e')
                            $lastHeaders = @()
                            foreach ($mTr in $rxTr.Matches($pHtml)) {
                                $trHtml = [string]$mTr.Groups.Item(1).Value
                                $cells = @()
                                $hasTh = $false
                                foreach ($mC in $rxCell.Matches($trHtml)) {
                                    if ($mC.Groups.Item(1).Value -eq 'th') { $hasTh = $true }
                                    $cTxt = ([System.Net.WebUtility]::HtmlDecode([System.Text.RegularExpressions.Regex]::Replace([string]$mC.Groups.Item(2).Value, '\x3c[^\x3e]+\x3e', ' ')) -replace '\[[^\]]*\]', '' -replace '\s+', ' ').Trim()
                                    $cells += $cTxt
                                }
                                $rowJoined = $cells -join ' '
                                $isHeaderOnly = ($hasTh -and $trHtml -notmatch '\x3ctd' -and $cells.Count -ge 4)
                                $isTargetRow = ($cells.Count -ge 3 -and $rowJoined -match ('\b' + [regex]::Escape($targetKey) + '\b'))
                                if ($isHeaderOnly) {
                                    $lastHeaders = $cells
                                } elseif ($isTargetRow) {
                                    $pairs = New-Object System.Collections.Generic.List[string]
                                    for ($ci = 0; $ci -lt $cells.Count; $ci++) {
                                        $val = $cells.GetValue($ci)
                                        if ([string]::IsNullOrWhiteSpace($val) -or $val -eq '—' -or $val -eq '-') { continue }
                                        $hdr = if ($lastHeaders.Count -eq $cells.Count -and -not [string]::IsNullOrWhiteSpace($lastHeaders.GetValue($ci))) { $lastHeaders.GetValue($ci) } else { "" }
                                        if (-not $hdr) {
                                            if ($val -match '^\d+\s*\+\s*\d+') { $hdr = "USB" }
                                            elseif ($val -match '^\d{3}-\d{6,}') { $hdr = "Chip ID" }
                                            elseif ($val -match 'Gbit/s|SATA|AHCI') { $hdr = "Storage" }
                                            elseif ($val -match 'xHCI|USB') { $hdr = "USB Ctrl" }
                                            elseif ($val -match 'DMI|PCIe') { $hdr = "Bus" }
                                        }
                                        if ($hdr) { $pairs.Add("${hdr}: $val") } else { $pairs.Add($val) }
                                    }
                                    if ($pairs.Count -gt 0) { $lines.Add("• Specs ($targetKey): " + ($pairs -join ' | ')) }
                                    break
                                }
                            }
                        }
                    } else {
                        $uExtract = "$baseApi`?action=query&prop=extracts&exintro=1&explaintext=1&exsentences=4&format=json&utf8=1&titles=" + [Uri]::EscapeDataString($foundPageTitle)
                        $rawExt = $http.GetStringAsync($uExtract).GetAwaiter().GetResult()
                        $jExt = $rawExt | ConvertFrom-Json
                        if ($jExt -and $jExt.query -and $jExt.query.pages) {
                            foreach ($pProp in $jExt.query.pages.PSObject.Properties) {
                                $extText = ([string]$pProp.Value.extract -replace '\s+', ' ').Trim()
                                if ($extText.Length -gt 30) { $lines.Add("• Overview ($foundPageTitle): $extText"); break }
                            }
                        }
                    }
                }

                if ($CategoryName -match 'Motherboard|Processor|Chipset') {
                    try {
                        $wmiCpuObj = Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1
                        $sockFound = ""
                        if ($wmiCpuObj -and $wmiCpuObj.SocketDesignation) {
                            $rawSock = ([string]$wmiCpuObj.SocketDesignation).Trim()
                            if ($rawSock -and $rawSock -notmatch '^(None|Unknown|CPU\s*\d*|P\d+|N/A)$') {
                                $sockFound = if ($rawSock -notmatch '^(Socket|LGA)') { "Socket $rawSock" } else { $rawSock }
                            }
                        }
                        $sockRx = '(?:^|[^A-Za-z0-9])((?:Socket\s+)?(?:FM2\+|FM2|FM1|AM5|AM4|AM3\+|AM3|AM2\+|TR4|sTRX4|sWRX8|SP3|SP5)|LGA\s*\d{3,4})(?![A-Za-z0-9\+])'
                        if (-not $sockFound -and $pHtml -and $targetKey) {
                            $idxK = $pHtml.IndexOf($targetKey)
                            if ($idxK -gt 0) {
                                $tOpen = $pHtml.LastIndexOf("<table", $idxK); $sWin = if ($tOpen -ge 0) { $tOpen } else { [Math]::Max(0, ($idxK - 12000)) }
                                $tEnd = $pHtml.IndexOf("</table>", $idxK); $lenWin = if ($tEnd -gt $sWin) { ($tEnd - $sWin + 8) } else { [Math]::Min(12000, ($pHtml.Length - $sWin)) }; $nearHtml = $pHtml.Substring($sWin, $lenWin)
                                $mHrefS = [System.Text.RegularExpressions.Regex]::Matches($nearHtml, 'href="/wiki/((?:Socket|LGA)_[A-Za-z0-9_%+\-]+)"', [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
                                if ($mHrefS.Count -gt 0) {
                                    $sockFound = ([Uri]::UnescapeDataString($mHrefS.Item($mHrefS.Count - 1).Groups.Item(1).Value) -replace '_', ' ').Trim()
                                }
                                if (-not $sockFound) {
                                    $nearTxt = [System.Net.WebUtility]::HtmlDecode([System.Text.RegularExpressions.Regex]::Replace($nearHtml, '\x3c[^\x3e]+\x3e', ' '))
                                    $mAllS = [System.Text.RegularExpressions.Regex]::Matches($nearTxt, $sockRx, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
                                    if ($mAllS.Count -gt 0) {
                                        $rawH = $mAllS.Item($mAllS.Count - 1).Groups.Item(1).Value.Trim()
                                        $sockFound = if ($rawH -notmatch '^(Socket|LGA)') { "Socket $rawH" } else { $rawH }
                                    }
                                }
                            }
                        }
                        if (-not $sockFound -and $chipCode) {
                            try {
                                $uSq = "$baseApi`?action=query&list=search&format=json&utf8=1&srlimit=5&srsearch=" + [Uri]::EscapeDataString(([char]34 + $chipCode + [char]34 + " Socket"))
                                $jSq = ($http.GetStringAsync($uSq).GetAwaiter().GetResult()) | ConvertFrom-Json
                                if ($jSq -and $jSq.query -and $jSq.query.search) {
                                    foreach ($sit in $jSq.query.search) {
                                        $sCombo = [System.Text.RegularExpressions.Regex]::Replace("$($sit.title) $($sit.snippet)", '\x3c[^\x3e]+\x3e', '')
                                        $mSq = [System.Text.RegularExpressions.Regex]::Match($sCombo, $sockRx, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
                                        if ($mSq.Success) { $rawSqS = $mSq.Groups.Item(1).Value.Trim(); $sockFound = if ($rawSqS -notmatch "^(Socket|LGA)") { "Socket $rawSqS" } else { $rawSqS }; break }
                                    }
                                }
                            } catch {}
                        }
                        if (-not $sockFound -and ($lines -join ' ') -match '\b(Bolton|Kaveri|Godavari|Carrizo|Steamroller)\b') { $sockFound = "Socket FM2+" }
                        if ($sockFound) {
                            $uSock = "$baseApi`?action=query&prop=extracts&exintro=1&explaintext=1&exsentences=2&format=json&utf8=1&titles=" + [Uri]::EscapeDataString($sockFound)
                            try {
                                $jSock = ($http.GetStringAsync($uSock).GetAwaiter().GetResult()) | ConvertFrom-Json
                                $sockDesc = ""
                                if ($jSock -and $jSock.query -and $jSock.query.pages) {
                                    foreach ($sp in $jSock.query.pages.PSObject.Properties) {
                                        $txtS = ([string]$sp.Value.extract -replace '\s+', ' ').Trim()
                                        if ($txtS.Length -gt 20) { $sockDesc = $txtS; break }
                                    }
                                }
                                if ($sockDesc) {
                                    $lines.Add("• Socket ($sockFound): $sockDesc")
                                } else {
                                    $lines.Add("• Socket: $sockFound")
                                }
                            } catch {
                                $lines.Add("• Socket: $sockFound")
                            }
                        }

                        if ($CategoryName -match 'Processor' -and $wmiCpuObj) {
                            $wSock = ([string]$wmiCpuObj.SocketDesignation).Trim()
                            $l3Str = if ($wmiCpuObj.L3CacheSize -gt 0) { " | L3: $([math]::Round($wmiCpuObj.L3CacheSize/1024,1)) MB" } else { "" }
                            $virtStr = if ($wmiCpuObj.VirtualizationFirmwareEnabled) { " | Virtualization: Enabled" } else { "" }
$sockPart = if ($wSock -and $wSock -notmatch '^(None|Unknown|CPU\s*\d*|P\d+)$') { "Socket: $wSock | " } else { "" }
$lines.Add("• Local CPU Hardware: ${sockPart}$($wmiCpuObj.NumberOfCores) Cores / $($wmiCpuObj.NumberOfLogicalProcessors) Threads @ $($wmiCpuObj.MaxClockSpeed) MHz | L2: $([math]::Round($wmiCpuObj.L2CacheSize/1024,1)) MB$l3Str$virtStr | $($wmiCpuObj.Description)")
} elseif ($CategoryName -notmatch 'Processor') {
$ramSlots = @(Get-CimInstance Win32_PhysicalMemory -ErrorAction SilentlyContinue)
if ($ramSlots.Count -gt 0) {
$totGb = [math]::Round((($ramSlots | Measure-Object -Property Capacity -Sum).Sum / 1GB), 1)
$maxSpd = ($ramSlots | Measure-Object -Property ConfiguredClockSpeed -Maximum).Maximum
if (-not $maxSpd -or $maxSpd -eq 0) { $maxSpd = ($ramSlots | Measure-Object -Property Speed -Maximum).Maximum }
$mTypeCode = [int]($ramSlots | Select-Object -First 1).SMBIOSMemoryType
if ($mTypeCode -eq 0) { $mTypeCode = [int]($ramSlots | Select-Object -First 1).MemoryType }
$ddrLabel = switch ($mTypeCode) { 20 {'DDR'} 21 {'DDR2'} 24 {'DDR3'} 26 {'DDR4'} 34 {'DDR5'} default {''} }
$lblShow = if ($ddrLabel) { $ddrLabel } else { "Memory Type #$mTypeCode" }
$lines.Add("• Memory & Interface: $lblShow ($totGb GB @ $maxSpd MHz, $($ramSlots.Count) slot(s))")
}
}
} catch {}
}if ($CategoryName -match 'Acceleration') {
                    try {
                        $wGpu = Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | Select-Object -First 1
                        $wCpu = Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1
                        $dxVer = "DirectX 12 / WDDM"
                        $backend = if ($ModelName -match 'CUDA') { "NVIDIA CUDA + DirectML (FP16 / Tensor)" }
                                   elseif ($ModelName -match 'ROCm') { "DirectML / Vulkan Compute (AMD GCN/RDNA FP16)" }
                                   elseif ($ModelName -match 'OneAPI') { "DirectML / Intel oneAPI (XMX)" }
                                   else { "DirectML / CPU AVX2 Fallback" }
                        $gpuLabel = if ($wGpu) { "$($wGpu.Name) (Driver $($wGpu.DriverVersion))" } else { "Integrated / CPU" }
                        $cpuLabel = if ($wCpu) { "$($wCpu.Name) ($($wCpu.NumberOfLogicalProcessors) threads)" } else { "CPU" }
                        $lines.Add("• Compute Capabilities: $backend | Target GPU: $gpuLabel | Fallback CPU: $cpuLabel")
                    } catch {}
                }

                if ($CategoryName -match 'Storage|Drive|SSD|HDD') {
                    try {
                        $allDrives = @(Get-CimInstance Win32_DiskDrive -ErrorAction SilentlyContinue)
                        $cleanTarget = ($ModelName -replace '\s*-\s*\d+\s*GB.*$|\s*\[.*$|\s+(ATA|SCSI|USB)\s+Device$', '').Trim()
                        $matchedDd = $allDrives | Where-Object { $_.Model -like "*$cleanTarget*" } | Select-Object -First 1
                        if (-not $matchedDd -and $CategoryName -match '#(\d+)' -and [int]$Matches.Get_Item(1) -lt $allDrives.Count) {
                            $matchedDd = $allDrives[[int]$Matches.Get_Item(1)]
                        }
                        $dMod = if ($matchedDd) { ([string]$matchedDd.Model -replace '\s+(ATA|SCSI|USB)\s+Device$', '').Trim() } else { $cleanTarget }
                        $specInfo = switch -Regex ($dMod) {
                            '^ST3\d+528AS$'         { "Seagate Barracuda 7200.12 | Form Factor: 3.5 in | Interface: SATA 3.0 Gbit/s | Spindle: 7200 RPM | Cache: 32 MB" }
                            '^SAMSUNG\s*HD753LJ$'   { "Samsung Spinpoint F1 Series | Form Factor: 3.5 in | Interface: SATA 3.0 Gbit/s | Spindle: 7200 RPM | Cache: 32 MB" }
                            '^ST\d+DM00'        { "Seagate BarraCuda Desktop | Form Factor: 3.5 in | Interface: SATA 6.0 Gbit/s | Spindle: 7200 RPM | Cache: 64 MB" }
                            '^ST\d+DM004'           { "Seagate BarraCuda Compute | Form Factor: 3.5 in | Interface: SATA 6.0 Gbit/s | Spindle: 5400 RPM | Cache: 256 MB (SMR)" }
                            '^ST\d+VN00'            { "Seagate IronWolf NAS | Form Factor: 3.5 in | Interface: SATA 6.0 Gbit/s | Spindle: 5900-7200 RPM | CMR" }
                            '^WDC?\s*WD\d+EZEX'     { "Western Digital Caviar Blue | Form Factor: 3.5 in | Interface: SATA 6.0 Gbit/s | Spindle: 7200 RPM | Cache: 64 MB (CMR)" }
                            '^WDC?\s*WD\d+EZAZ'     { "Western Digital Blue | Form Factor: 3.5 in | Interface: SATA 6.0 Gbit/s | Spindle: 5400 RPM | Cache: 256 MB (SMR)" }
                            '^WDC?\s*WD\d+FZEX'     { "Western Digital Black Performance | Form Factor: 3.5 in | Interface: SATA 6.0 Gbit/s | Spindle: 7200 RPM | Cache: 64 MB" }
                            'Samsung.*990\s*PRO'    { "Samsung 990 PRO Series | Form Factor: M.2 2280 | Interface: PCIe 4.0 x4 NVMe 2.0 | NAND: 176L V-NAND TLC | Cache: LPDDR4 DRAM | Speed: up to 7450 / 6900 MB/s" }
                            'Samsung.*980\s*PRO'    { "Samsung 980 PRO Series | Form Factor: M.2 2280 | Interface: PCIe 4.0 x4 NVMe 1.3c | NAND: 128L V-NAND TLC | Cache: LPDDR4 DRAM | Speed: up to 7000 / 5100 MB/s" }
                            'Samsung.*870\s*EVO'    { "Samsung 870 EVO | Form Factor: 2.5 in | Interface: SATA 6.0 Gbit/s | NAND: 128L V-NAND TLC | Cache: LPDDR4 DRAM | Speed: up to 560 / 530 MB/s" }
                            'Kingston.*NV2'         { "Kingston NV2 Series | Form Factor: M.2 2280 | Interface: PCIe 4.0 x4 NVMe | Design: DRAM-less (HMB) | Speed: up to 3500 / 2800 MB/s" }
                            'Kingston.*KC3000'      { "Kingston KC3000 | Form Factor: M.2 2280 | Interface: PCIe 4.0 x4 NVMe | Controller: Phison E18 | NAND: 176L 3D TLC + DDR4 DRAM | Speed: up to 7000 / 7000 MB/s" }
                            'Crucial.*T705'         { "Crucial T705 Gen5 | Form Factor: M.2 2280 | Interface: PCIe 5.0 x4 NVMe 2.0 | Controller: Phison E26 | NAND: Micron 232L TLC + DRAM | Speed: up to 14500 / 12700 MB/s" }
                            'Crucial.*MX500'        { "Crucial MX500 Series | Form Factor: 2.5 in | Interface: SATA 6.0 Gbit/s | Controller: SM2258/SM2259 | NAND: 3D TLC + DDR3L DRAM | Speed: up to 560 / 510 MB/s" }
                            default                 {
                                if ($dMod -match 'NVMe|NVM') { "NVMe Solid-State Drive | Form Factor: M.2 2280 | Interface: PCIe x4 NVMe" }
                                elseif ($dMod -match 'SSD|SATA') { "SATA Solid-State Drive | Form Factor: 2.5 in | Interface: SATA 6.0 Gbit/s" }
                                elseif ($dMod -match '^ST\d+') { "Seagate Hard Disk Drive | Magnetic Platter Storage | Interface: SATA" }
                                elseif ($dMod -match '^SAMSUNG\s*HD') { "Samsung Spinpoint Hard Disk Drive | Magnetic Platter Storage | Interface: SATA" }
                                elseif ($dMod -match '^WDC?\s*WD') { "Western Digital Hard Disk Drive | Magnetic Platter Storage | Interface: SATA" }
                                else { "" }
                            }
                        }
                        if ($specInfo) {
                            $lines.Add("• Drive Specs ($dMod): $specInfo")
                        }
                        if ($matchedDd) {
                            $dd = $matchedDd
                            $dSize = if ($dd.Size -gt 0) { "$([math]::Round($dd.Size / 1GB, 1)) GB" } else { "Unknown Size" }
                            $dIfc = ([string]$dd.InterfaceType).Trim()
                            $dFw  = ([string]$dd.FirmwareRevision).Trim()
                            $dSn  = ([string]$dd.SerialNumber).Trim()
                            $dPart = if ($dd.Partitions -gt 0) { "$($dd.Partitions) partition(s)" } else { "" }
                            $volLetters = @()
                            try {
                                $parts = @(Get-CimAssociatedInstance -InputObject $dd -ResultClassName Win32_DiskPartition -ErrorAction SilentlyContinue)
                                foreach ($pt in $parts) {
                                    $logs = @(Get-CimAssociatedInstance -InputObject $pt -ResultClassName Win32_LogicalDisk -ErrorAction SilentlyContinue)
                                    foreach ($lg in $logs) { if ($lg.DeviceID) { $volLetters += [string]$lg.DeviceID } }
                                }
                            } catch {}
                            $volStr = if ($volLetters.Count -gt 0) { "Volumes: " + ($volLetters -join ', ') } else { $dPart }
                            $hlth = ""
                            try {
                                $pd = Get-PhysicalDisk -ErrorAction SilentlyContinue | Where-Object { $_.DeviceId -eq "$($dd.Index)" } | Select-Object -First 1
                                if ($pd -and $pd.HealthStatus) { $hlth = "Health: $($pd.HealthStatus)" }
                            } catch {}
                            $dParts = @(
                                "Model: $dMod ($dSize)",
                                $(if ($dIfc) { "Bus: $dIfc" }),
                                $volStr,
                                $(if ($dFw) { "Firmware: $dFw" }),
                                $(if ($dSn -and $dSn -notmatch '^(0000|None|Undefined)') { "S/N: $dSn" }),
                                $hlth
                            ) | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
                            $lines.Add("• Drive Hardware: " + ($dParts -join ' | '))
                        }
                    } catch {}
                }if ($CategoryName -match 'Memory|RAM') {
                    try {
                        $sticks = @(Get-CimInstance Win32_PhysicalMemory -ErrorAction SilentlyContinue)
                        if ($sticks.Count -gt 0) {
                            $targetSticks = if ($CategoryName -match '#(\d+)' -and [int]$Matches.Get_Item(1) -lt $sticks.Count) {
                                @($sticks[[int]$Matches.Get_Item(1)])
                            } else {
                                $sticks
                            }
                            $stickDesc = foreach ($st in $targetSticks) {
                                $capGb  = [math]::Round(($st.Capacity / 1GB), 1)
                                $mfr    = ([string]$st.Manufacturer).Trim()
                                $pn     = ([string]$st.PartNumber).Trim()
                                $sn     = ([string]$st.SerialNumber).Trim()
                                $slot   = ([string]$st.DeviceLocator).Trim()
                                $cfgSpd = if ($st.ConfiguredClockSpeed -gt 0) { $st.ConfiguredClockSpeed } else { $st.Speed }
                                $spdStr = if ($st.Speed -gt 0 -and $cfgSpd -ne $st.Speed) { "$cfgSpd MHz (Rated: $($st.Speed) MHz)" } else { "$cfgSpd MHz" }
                                $volt   = if ($st.ConfiguredVoltage -gt 0) { " | Voltage: $([math]::Round($st.ConfiguredVoltage / 1000, 2))V" } else { "" }
                                $width  = if ($st.DataWidth -gt 0) { " | Bus: $($st.DataWidth)-bit" } else { "" }
                                $snStr  = if ($sn -and $sn -notmatch '^(0000|Undefined|None|To Be Filled)') { " | S/N: $sn" } else { "" }
                                $idStr  = (@($mfr, $pn) | Where-Object { $_ -and $_ -notmatch '^(Unknown|Undefined|0000|None|To Be Filled)' }) -join ' '
                                if (-not $idStr) { $idStr = "DIMM Module" }
                                "Slot [$slot]: $idStr — ${capGb} GB @ $spdStr$volt$width$snStr"
                            }
                            $lines.Add("• Module Hardware: " + ($stickDesc -join ' ; '))
                        }
                    } catch {}
                }

                if ($CategoryName -match 'Graphics') {
                    try {
                        $wmiGpu = Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | Where-Object { $_.Name -like "*$ModelName*" -or $ModelName -like "*$($_.Name)*" } | Select-Object -First 1
                        if (-not $wmiGpu) { $wmiGpu = Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | Select-Object -First 1 }
                        if ($wmiGpu) {
                            $vramGb = if ($wmiGpu.AdapterRAM -gt 0) { "$([math]::Round($wmiGpu.AdapterRAM / 1MB)) MB" } else { "Shared / Integrated" }
                            $resTxt = if ($wmiGpu.CurrentHorizontalResolution -gt 0) { "$($wmiGpu.CurrentHorizontalResolution)x$($wmiGpu.CurrentVerticalResolution) @ $($wmiGpu.CurrentRefreshRate) Hz" } else { "" }
                            $drvTxt = if ($wmiGpu.DriverVersion) { "Driver: $($wmiGpu.DriverVersion)" } else { "" }
                            $vpTxt  = if ($wmiGpu.VideoProcessor) { "Chip: $($wmiGpu.VideoProcessor)" } else { "" }
                            $gpuParts = @($vpTxt, "VRAM: $vramGb", $resTxt, $drvTxt) | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
                            if ($gpuParts.Count -gt 0) {
                                $lines.Add("• Local GPU Hardware: " + ($gpuParts -join ' | '))
                            }
                        }
                    } catch {}
                }

                if ($lines.Count -eq 0) {
foreach ($sLine in ($searchSnippets | Select-Object -First 2)) {
$lines.Add("• Match: $sLine")
}
}
# втоматическое извлечение года / даты выпуска устройства из полученных данных или таблицы Wikipedia
                $relYear = ""
                $joinedNow = if ($lines.Count -gt 0) { [string]$lines.Item(0) } else { "" }
                $mRelInline = [System.Text.RegularExpressions.Regex]::Match($joinedNow, '\b((?:Jan(?:uary)?|Feb(?:ruary)?|Mar(?:ch)?|Apr(?:il)?|May|Jun(?:e)?|Jul(?:y)?|Aug(?:ust)?|Sep(?:tember)?|Oct(?:ober)?|Nov(?:ember)?|Dec(?:ember)?)\s+\d{1,2},?\s+20\d{2}|(?:Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec|Q[1-4])\s+20\d{2}|20\d{2})\b')
                if ($mRelInline.Success) {
                    $relYear = $mRelInline.Groups.Item(1).Value.Trim()
                } elseif ($pHtml -and $targetKey) {
                    $idxRel = $pHtml.IndexOf($targetKey)
                    if ($idxRel -gt 0) {
                        $sRel = [Math]::Max(0, ($idxRel - 1200))
                        $subRel = [System.Net.WebUtility]::HtmlDecode([System.Text.RegularExpressions.Regex]::Replace($pHtml.Substring($sRel, [Math]::Min(2400, ($pHtml.Length - $sRel))), '\x3c[^\x3e]+\x3e', ' '))
                        $mRelTbl = [System.Text.RegularExpressions.Regex]::Match($subRel, '\b((?:Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec|Q[1-4])\s+20\d{2}|20\d{2})\b')
                        if ($mRelTbl.Success) { $relYear = $mRelTbl.Groups.Item(1).Value.Trim() }
                    }
                }
                if (-not $relYear -and $ModelName -match '\bA\d+-8\d+') { $relYear = "2015 (Godavari)" }; if (-not $relYear -and $joinedNow -match '\bA68H\b') { $relYear = "Feb 2015" }
                if (-not $relYear -and $joinedNow -match 'ST3750528AS') { $relYear = "2009 (Barracuda 7200.12)" }
                if (-not $relYear -and $joinedNow -match 'HD753LJ') { $relYear = "2007 (Spinpoint F1)" }

                if ($relYear -and $lines.Count -gt 0 -and $CategoryName -notmatch 'Acceleration') {
                    $lines.Insert(1, "• Release / Year: $relYear")
                }

                $http.Dispose()
if ($lines.Count -gt 0) {
return @{ Title = "$ModelName — Hardware & Web Summary"; Body = ($lines -join [Environment]::NewLine) }
}
} catch { $lastErrMsg = $_.Exception.Message; try { $http.Dispose() } catch {}; if ($lines -and $lines.Count -gt 0) { return @{ Title = "$ModelName — Hardware Summary"; Body = ($lines -join [Environment]::NewLine) } } }
if ($lines -and $lines.Count -gt 0) { return @{ Title = "$ModelName — Hardware Summary"; Body = ($lines -join [Environment]::NewLine) } }; return @{ Title = "$ModelName — Lookup"; Body = "• Note: $lastErrMsg" }}).AddArgument($cleanDev).AddArgument($devCat)

        $arL = $psLookup.BeginInvoke()
        $swW = [System.Diagnostics.Stopwatch]::StartNew(); $phW = $false
        while (-not $arL.IsCompleted) {
            if ($swW.ElapsedMilliseconds -ge 220) {
                $swW.Restart(); $phW = -not $phW
                $ClickedBtn.Tag.Text = if ($phW) { "⌛" } else { "⏳" }
                $ClickedBtn.Invalidate(); $ClickedBtn.Update()
            }
            [System.Windows.Forms.Application]::DoEvents()
            Start-Sleep -Milliseconds 15
        }
        $lOut = $psLookup.EndInvoke($arL)
        $psLookup.Dispose()

        foreach ($kb in $infoBtns.Values) { $kb.Tag.Text = "i"; $kb.Tag.Enabled = $true; $kb.Invalidate() }

        $res = if ($lOut -and $lOut.Count -gt 0) { $lOut.Item(0) } else { @{ Title = $cleanDev; Body = "• No response." } }
        $lblWebTitle.Text = [string]$res.Title
        $lblWebBody.Clear()
        $fSec = New-Object System.Drawing.Font("Segoe UI", 9, [System.Drawing.FontStyle]::Bold)
        $fKeyR = New-Object System.Drawing.Font("Segoe UI", 8.5, [System.Drawing.FontStyle]::Bold)
        $fValR = New-Object System.Drawing.Font("Segoe UI", 8.5, [System.Drawing.FontStyle]::Regular)
        $cSec  = [System.Drawing.Color]::FromArgb(96, 165, 250)
        $cKeyR = [System.Drawing.Color]::FromArgb(251, 191, 36)
        $cGoodR = [System.Drawing.Color]::FromArgb(74, 222, 128)
        $cBadR  = [System.Drawing.Color]::FromArgb(248, 113, 113)
        $cValR  = $global:CurrentTheme.TextPrimary

        $rawLines = @(([string]$res.Body -split "`r?`n") | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
        for ($li = 0; $li -lt $rawLines.Count; $li++) {
            if ($li -gt 0) { $lblWebBody.AppendText("`r`n") }
            $ln = ([string]$rawLines[$li]).Trim()
            $cIdx = $ln.IndexOf(':')
            if ($cIdx -gt 0 -and $cIdx -lt 42) {
                $secHead = $ln.Substring(0, $cIdx + 1)
                $secBody = $ln.Substring($cIdx + 1).Trim()
                $lblWebBody.SelectionFont = $fSec
                $lblWebBody.SelectionColor = if ($secHead -match 'No hardware|Offline') { $cBadR } else { $cSec }
                $lblWebBody.AppendText($secHead + "`r`n")

                if ($secBody -match '\|') {
                    $segs = $secBody -split '\s*\|\s*'
                    foreach ($sg in $segs) {
                        if ([string]::IsNullOrWhiteSpace($sg)) { continue }
                        $lblWebBody.SelectionFont = $fValR
                        $lblWebBody.SelectionColor = $global:CurrentTheme.TextMuted
                        $lblWebBody.AppendText("    ▪ ")
                        $subC = $sg.IndexOf(':')
                        if ($subC -gt 0 -and $subC -lt 26) {
                            $kPart = $sg.Substring(0, $subC + 1)
                            $vPart = $sg.Substring($subC + 1).Trim()
                            $lblWebBody.SelectionFont = $fKeyR
                            $lblWebBody.SelectionColor = $cKeyR
                            $lblWebBody.AppendText($kPart + " ")
                            $lblWebBody.SelectionFont = $fValR
                            $lblWebBody.SelectionColor = if ($vPart -match '\b(Healthy|Ready|OK|Yes)\b') { $cGoodR } else { $cValR }
                            $lblWebBody.AppendText($vPart + "`r`n")
                        } else {
                            $lblWebBody.SelectionFont = $fValR
                            $lblWebBody.SelectionColor = $cValR
                            $lblWebBody.AppendText($sg + "`r`n")
                        }
                    }
                } else {
                    $lblWebBody.SelectionFont = $fValR
                    $lblWebBody.SelectionColor = $cValR
                    $lblWebBody.AppendText("    " + $secBody + "`r`n")
                }
            } else {
                $lblWebBody.SelectionFont = $fValR
                $lblWebBody.SelectionColor = $cValR
                $lblWebBody.AppendText($ln + "`r`n")
            }
        }
        $lblWebBody.SelectionStart = 0; $lblWebBody.SelectionLength = 0
        & $recalcBoxHeight $true
    }.GetNewClosure()

    $ramSticksContainer.Tag = $fetchDeviceInfo; $disksContainer.Tag = $fetchDeviceInfo; $infoBtns.Remove("storage"); foreach ($kb in $infoBtns.Values) { $kb.Add_Click({ param($s, $e) & $fetchDeviceInfo $s }.GetNewClosure()) }

    $refreshFn = {
param([string]$CurrentPreset, [System.Windows.Forms.Control]$TargetButton = $null)
$th = $global:CurrentTheme
$sysFilePath = if ($script:BaseDir) { Join-Path $script:BaseDir "core\sysinfo.ps1" } else { "C:\MuScriptor_Console\core\sysinfo.ps1" }
$basePathVal = if ($script:BaseDir) { $script:BaseDir } else { "C:\MuScriptor_Console" }
$psBg = [PowerShell]::Create()
$null = $psBg.AddScript({ param($sysPath, $baseDir) $script:BaseDir = $baseDir; $script:CachedSysInfo = $null; . $sysPath; return (Get-StudioSystemInfo) }).AddArgument($sysFilePath).AddArgument($basePathVal)
$asyncHandle = $psBg.BeginInvoke(); $swGlass = [System.Diagnostics.Stopwatch]::StartNew(); $glassPhase = $false
while (-not $asyncHandle.IsCompleted) {
if ($null -ne $TargetButton -and -not $TargetButton.IsDisposed -and $swGlass.ElapsedMilliseconds -ge 220) {
$swGlass.Restart(); $glassPhase = -not $glassPhase; $TargetButton.Text = if ($glassPhase) { "⌛ Scanning PC..." } else { "⏳ Scanning PC..." }; $TargetButton.Refresh()
}
[System.Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 15
}
$bgOut = $psBg.EndInvoke($asyncHandle); $psBg.Dispose()
$sys = if ($bgOut -and $bgOut.Count -gt 0 -and $bgOut[0]) { $bgOut[0] } else { Get-StudioSystemInfo }
$script:CachedSysInfo = $sys
$usedStr = if ([double]$sys.UsedRamGB -lt 1.0) { "$($sys.UsedRamMB) MB" } else { "$($sys.UsedRamGB) GB" }
$freeStr = if ([double]$sys.FreeRamGB -lt 1.0) { "$($sys.FreeRamMB) MB" } else { "$($sys.FreeRamGB) GB" }
$vramStr = if ([double]$sys.VramGB -gt 0) { " ($($sys.VramGB) GB VRAM)" } else { "" }
$valLabels["os"].Text = $sys.OsText; $valLabels["board"].Text = $sys.BoardText; $valLabels["cpu"].Text = "$($sys.CpuName) ($($sys.CpuCores))"
$valLabels["ram"].Text = "Total: $($sys.TotalRamGB) GB  •  Used: $usedStr  •  Free: $freeStr"; $valLabels["gpu"].Text = "$($sys.GpuName)$vramStr"; $valLabels["tech"].Text = $sys.GpuTech
if ($infoBtns["board"])   { $infoBtns["board"].Tag.Query   = if ($sys.BoardRaw) { $sys.BoardRaw } else { $sys.BoardText }; $infoBtns["board"].Tag.Category   = "Motherboard" }
if ($infoBtns["cpu"])     { $infoBtns["cpu"].Tag.Query     = $sys.CpuName;   $infoBtns["cpu"].Tag.Category     = "Processor" }
if ($infoBtns["ram"])     { $infoBtns["ram"].Tag.Query     = $sys.RamQuery;  $infoBtns["ram"].Tag.Category     = "RAM Memory" }
if ($infoBtns["gpu"])     { $infoBtns["gpu"].Tag.Query     = $sys.GpuName;   $infoBtns["gpu"].Tag.Category     = "Graphics Card" }
if ($infoBtns["tech"])    { $infoBtns["tech"].Tag.Query    = $sys.GpuTech;   $infoBtns["tech"].Tag.Category    = "Hardware Acceleration" }
if ($infoBtns["storage"]) { $infoBtns["storage"].Tag.Query = $sys.DiskQuery; $infoBtns["storage"].Tag.Category = "SSD HDD Drive" }
$applyModelEval = {
param([string]$SelModel, $SysData = $null)
$curSys = if ($null -ne $SysData) { $SysData } else { Get-StudioSystemInfo }
$cGood = [System.Drawing.Color]::FromArgb(22, 163, 74); $cWarn = [System.Drawing.Color]::FromArgb(245, 208, 0); $cOrange = [System.Drawing.Color]::FromArgb(234, 88, 12)
$cBad = if ($global:CurrentTheme -and $global:CurrentTheme.AccentRed) { $global:CurrentTheme.AccentRed } else { [System.Drawing.Color]::FromArgb(220, 38, 38) }
$reqSpec = switch ($SelModel) {
"muscriptor-small" { @{ Cpu = 2; Ram = 4.0;  Free = 1.5; Vram = 0.0; Text = "CPU 2c 2.5GHz • RAM 4GB • GPU opt" } }
"muscriptor-large" { @{ Cpu = 6; Ram = 12.0; Free = 5.5; Vram = 8.0; Text = "CPU 6-8c 3.2GHz • RAM 12-16GB • VRAM 8GB" } }
default            { @{ Cpu = 4; Ram = 6.0;  Free = 3.0; Vram = 4.0; Text = "CPU 4c 3.0GHz • RAM 6-8GB • VRAM 4GB" } }
}
$lvReq.Text = $reqSpec.Text
$cNum = if ($curSys.CoreNum) { [int]$curSys.CoreNum } else { 2 }
$valLabels["cpu"].ForeColor = if ($cNum -ge $reqSpec.Cpu) { $cGood } elseif ($cNum -ge ($reqSpec.Cpu - 1)) { $cWarn } else { $cOrange }
$totRam = [double]$curSys.TotalRamGB; $freeRam = [double]$curSys.FreeRamGB; $physOk = ($totRam -ge ($reqSpec.Ram - 0.25))
$valLabels["ram"].ForeColor = if ($physOk) { if ($freeRam -ge $reqSpec.Free) { $cGood } else { $cWarn } } elseif ($totRam -ge ($reqSpec.Ram - 2.2)) { $cOrange } else { $cBad }
$valLabels["gpu"].ForeColor = if ($reqSpec.Vram -eq 0.0) { if ($curSys.HasGoodGpu) { $cGood } else { $cWarn } } elseif ($curSys.HasGoodGpu -and [double]$curSys.VramGB -ge $reqSpec.Vram) { $cGood } elseif ($curSys.HasGoodGpu -and [double]$curSys.VramGB -ge ($reqSpec.Vram * 0.5)) { $cWarn } else { $cBad }
$valLabels["tech"].ForeColor = $valLabels["gpu"].ForeColor
$v = Get-StudioHardwareVerdict -ModelName $SelModel -SysData $curSys
if ($physOk -and $freeRam -lt $reqSpec.Free -and ($v.Badge -match "NOT COMPATIBLE|BARELY FITS|TIGHT FIT")) { $v = @{ Badge = "🥉 TIGHT FIT (FREE RAM)"; Title = "Physical RAM fits $SelModel - close browser to free memory"; Color = $cWarn } }
$lblBadge.Text = $v.Badge; $lblVTitle.Text = $v.Title; $lblBadge.ForeColor = $v.Color
}
$initModel = switch ($CurrentPreset) { "fast" { "muscriptor-small" } "high" { "muscriptor-large" } default { "muscriptor-medium" } }
$cmbReqModel.Tag.Eval = $applyModelEval; $cmbReqModel.Tag.Sys = $sys; $cmbReqModel.Tag.Syncing = $true; $cmbReqModel.SelectedItem = $initModel; $cmbReqModel.Tag.Syncing = $false
foreach ($oldKey in @($infoBtns.Keys | Where-Object { $_ -like 'ram_*' })) { $infoBtns.Remove($oldKey) }
$ramSticksContainer.Controls.Clear(); $rList = @($sys.RamStickItems); $ry = 4
if ($rList.Count -gt 0) {
for ($rIdx = 0; $rIdx -lt $rList.Count; $rIdx++) {
if ($rIdx -eq 0) { $lkR = New-Object System.Windows.Forms.Label; $lkR.Text = "RAM Modules"; $lkR.Font = $fKey; $lkR.ForeColor = $th.TextMuted; $lkR.Location = New-Object System.Drawing.Point(10, ($ry + 2)); $lkR.Size = New-Object System.Drawing.Size(130, 20); $ramSticksContainer.Controls.Add($lkR) }
$lvR = New-Object System.Windows.Forms.Label; $lvR.Text = [string]$rList[$rIdx]; $lvR.Font = $fVal; $lvR.ForeColor = $th.TextPrimary; $lvR.Location = New-Object System.Drawing.Point(144, ($ry + 2)); $lvR.Size = New-Object System.Drawing.Size(($Width - 200), 20); $ramSticksContainer.Controls.Add($lvR)
$ibR = & $newInfoBtn "ram_$rIdx"
$ibR.Location = New-Object System.Drawing.Point(($Width - 48), ($ry + 2))
$ibR.Tag.Query = ([string]$rList[$rIdx] -replace '^•\s*', '').Trim()
$ibR.Tag.Category = "RAM Module #$rIdx"
$ibR.Add_Click({ param($s, $e) if ($s.Parent -and $s.Parent.Tag) { & $s.Parent.Tag $s } })
$ramSticksContainer.Controls.Add($ibR)
$infoBtns["ram_$rIdx"] = $ibR
$ry += 24
}
}
$ramSticksY = 138; $ramSticksH = if ($rList.Count -gt 0) { [Math]::Max(28, ($ry + 4)) } else { 0 }; $ramSticksContainer.Visible = ($ramSticksH -gt 0)
$gpuY = if ($ramSticksH -gt 0) { $ramSticksY + $ramSticksH + 2 } else { 138 }; $techY = $gpuY + 26
if ($rowPanels["gpu"])  { $rowPanels["gpu"].Location  = New-Object System.Drawing.Point(12, $gpuY) }
if ($rowPanels["tech"]) { $rowPanels["tech"].Location = New-Object System.Drawing.Point(12, $techY) }
foreach ($oldDKey in @($infoBtns.Keys | Where-Object { $_ -like 'storage_*' })) { $infoBtns.Remove($oldDKey) }
$disksContainer.Controls.Clear(); $dList = @($sys.DiskItems); if ($dList.Count -eq 0) { $dList = @([PSCustomObject]@{ Text = "• Storage device not detected"; IsSsd = $false }) }; $dy = 4
for ($dIdx = 0; $dIdx -lt $dList.Count; $dIdx++) {
$dItem = $dList[$dIdx]
if ($dIdx -eq 0) { $lkD = New-Object System.Windows.Forms.Label; $lkD.Text = "Storage"; $lkD.Font = $fKey; $lkD.ForeColor = $th.TextMuted; $lkD.Location = New-Object System.Drawing.Point(10, ($dy + 2)); $lkD.Size = New-Object System.Drawing.Size(130, 20); $disksContainer.Controls.Add($lkD) }
$lvD = New-Object System.Windows.Forms.Label; $lvD.Text = $dItem.Text; $lvD.Font = $fVal; $lvD.ForeColor = if ($dItem.IsSsd) { [System.Drawing.Color]::FromArgb(34, 197, 94) } else { $th.TextPrimary }; $lvD.Location = New-Object System.Drawing.Point(144, ($dy + 2)); $lvD.Size = New-Object System.Drawing.Size(($Width - 200), 20); $disksContainer.Controls.Add($lvD)
if ($dItem.Text -notmatch 'not detected') {
$ibD = & $newInfoBtn "storage_$dIdx"
$ibD.Location = New-Object System.Drawing.Point(($Width - 48), ($dy + 2))
$ibD.Tag.Query = ([string]$dItem.Text -replace '^•\s*', '').Trim()
$ibD.Tag.Category = "Storage Drive #$dIdx"
$ibD.Add_Click({ param($s, $e) if ($s.Parent -and $s.Parent.Tag) { & $s.Parent.Tag $s } })
$disksContainer.Controls.Add($ibD)
$infoBtns["storage_$dIdx"] = $ibD
}
$dy += 24
}
$disksY = $techY + 28; $disksH = [Math]::Max(30, ($dy + 4)); $reqY = $disksY + $disksH + 4; $reqH = 28; $verdictY = $reqY + $reqH + 8; $verdictH = 38; $totalBoxH = $verdictY + $verdictH + 14
$layoutState.BaseHeight = $totalBoxH; $layoutState.VerdictY = $verdictY; $webInfoBox.Visible = $false
if ($ramSticksH -gt 0) { $ramSticksContainer.SetBounds(12, $ramSticksY, ($Width - 24), $ramSticksH) }
$disksContainer.SetBounds(12, $disksY, ($Width - 24), $disksH); $reqPanel.SetBounds(12, $reqY, ($Width - 24), $reqH); $verdictBox.SetBounds(12, $verdictY, ($Width - 24), $verdictH); $box.Size = New-Object System.Drawing.Size($Width, $totalBoxH)
& $applyModelEval $initModel $sys
return $totalBoxH
}.GetNewClosure()
$retObj = @{ Control = $box; Refresh = $refreshFn; OnResize = $OnResize }; return $retObj
}

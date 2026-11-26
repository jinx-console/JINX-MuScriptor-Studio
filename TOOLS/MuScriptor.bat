@echo off
chcp 65001 >nul
cd /d "%~dp0"
powershell -ExecutionPolicy Bypass -File "C:\MuScriptor_Console\tools\Hardware_Lookup_Tool.ps1"





exit 1








(Get-Content "C:\MuScriptor_Console\core\sysinfo.ps1")[74..111]; "---"; (Get-CimInstance Win32_PhysicalMemory).Capacity



Add-Type -AssemblyName System.Net.Http
$h = New-Object System.Net.Http.HttpClient
$null = $h.DefaultRequestHeaders.TryAddWithoutValidation("User-Agent", "MuScriptor/1.0 (https://github.com)")
$u = ([char]104 + "ttps" + [char]58 + [char]47 + [char]47 + "en" + [char]46 + "wikipedia" + [char]46 + "org" + [char]47 + "w" + [char]47 + "api" + [char]46 + "php?action=query&list=search&format=json&utf8=1&srlimit=3&srsearch=") + [Uri]::EscapeDataString("ASUS P8H61")
$json = $h.GetStringAsync($u).GetAwaiter().GetResult() | ConvertFrom-Json
foreach ($it in $json.query.search) {
    $clean = ([System.Net.WebUtility]::HtmlDecode([System.Text.RegularExpressions.Regex]::Replace([string]$it.snippet, '\x3c[^\x3e]+\x3e', '')) -replace '\s+', ' ').Trim()
    "• [$($it.title)] $clean"
}















$pSys = "C:\MuScriptor_Console\core\sysinfo.ps1"
$tSys = [System.IO.File]::ReadAllText($pSys, [System.Text.Encoding]::UTF8)

$iStart = $tSys.IndexOf('param([string]$ModelName, [string]$CategoryName)')
$iRet   = $tSys.IndexOf('return @{ Title = "$ModelName — Lookup"', $iStart)
$iEnd   = $tSys.IndexOf('}', $iRet) + 1

$lookupSb = [scriptblock]::Create($tSys.Substring($iStart, $iEnd - $iStart))

$testCases = @(
    @{ Model = "ASUS PRIME Z790-P WIFI";             Cat = "Motherboard" },
    @{ Model = "GIGABYTE B550 AORUS ELITE V2";       Cat = "Motherboard" },
    @{ Model = "Intel(R) Core(TM) i7-13700K";        Cat = "Processor" },
    @{ Model = "AMD Ryzen 7 5800X 8-Core Processor"; Cat = "Processor" },
    @{ Model = "NVIDIA GeForce RTX 4070 Ti";         Cat = "Graphics Card" }
)

foreach ($tc in $testCases) {
    Write-Host "`n================ [$($tc.Cat)] $($tc.Model) ================" -ForegroundColor Cyan
    $res = & $lookupSb $tc.Model $tc.Cat
    Write-Host $res.Title -ForegroundColor Yellow
    Write-Host $res.Body
}
















$pSys = "C:\MuScriptor_Console\core\sysinfo.ps1"
$tSys = [System.IO.File]::ReadAllText($pSys, [System.Text.Encoding]::UTF8)

$iStart = $tSys.IndexOf('param([string]$ModelName, [string]$CategoryName)')
$iRet   = $tSys.IndexOf('return @{ Title = "$ModelName — Lookup"', $iStart)
$iEnd   = $tSys.IndexOf('}', $iRet) + 1

$lookupSb = [scriptblock]::Create($tSys.Substring($iStart, $iEnd - $iStart))

$superTest = @(
    # --- ??????????? ????? (??????, ????????, ???????? 2024-2026) ---
    @{ Model = "ASUS P8Z77-V LX";                                 Cat = "Motherboard" },
    @{ Model = "MSI B450 TOMAHAWK MAX";                           Cat = "Motherboard" },
    @{ Model = "ASRock H610M-HVS/M.2 R2.0";                       Cat = "Motherboard" },
    @{ Model = "ASUS ROG CROSSHAIR X870E HERO";                   Cat = "Motherboard" },
    @{ Model = "MSI MAG Z890 TOMAHAWK WIFI";                      Cat = "Motherboard" },

    # --- ?????????? (??????????? ??????, Xeon/HEDT, ?????? Ryzen 9000 ? Core Ultra) ---
    @{ Model = "Intel(R) Core(TM) i5-2500K CPU @ 3.30GHz";        Cat = "Processor" },
    @{ Model = "Intel(R) Xeon(R) CPU E5-2678 v3 @ 2.50GHz";       Cat = "Processor" },
    @{ Model = "AMD FX-8350 Eight-Core Processor";                Cat = "Processor" },
    @{ Model = "AMD Ryzen 7 9800X3D 8-Core Processor";            Cat = "Processor" },
    @{ Model = "Intel(R) Core(TM) Ultra 9 285K";                  Cat = "Processor" },

    # --- ?????????? (??????, ??????????, Intel Arc, ???????? RTX 50 / RX 9000) ---
    @{ Model = "NVIDIA GeForce GTX 750 Ti";                       Cat = "Graphics Card" },
    @{ Model = "AMD Radeon RX 580 2048SP";                        Cat = "Graphics Card" },
    @{ Model = "Intel(R) Arc(TM) A770 Graphics";                  Cat = "Graphics Card" },
    @{ Model = "NVIDIA GeForce RTX 5080";                         Cat = "Graphics Card" },
    @{ Model = "AMD Radeon RX 9070 XT";                           Cat = "Graphics Card" },

    # --- ??????????? ?????? ? ?????????? (DDR4/DDR5, NVMe Gen4/Gen5, ?????? HDD) ---
    @{ Model = "Kingston FURY Beast 16 GB [DDR5, 6000 MHz]";      Cat = "RAM Memory" },
    @{ Model = "Crucial Ballistix 8 GB [DDR4, 3200 MHz]";         Cat = "RAM Memory" },
    @{ Model = "Samsung SSD 990 PRO 2TB [NVMe SSD]";              Cat = "Storage Drive #0" },
    @{ Model = "Crucial T705 2TB PCIe Gen5 [NVMe SSD]";           Cat = "Storage Drive #0" },
    @{ Model = "WDC WD10EZEX-08WN4A0 - 931 GB [HDD]";             Cat = "Storage Drive #0" }
)

$okCount = 0
for ($idx = 0; $idx -lt $superTest.Count; $idx++) {
    $tc = $superTest[$idx]
    $res = & $lookupSb $tc.Model $tc.Cat
    $isHit = ($res.Body -notmatch 'No hardware entries matched')
    if ($isHit) { $okCount++ }
    $color = if ($isHit) { "Green" } else { "Red" }
    Write-Host "`n[$($idx + 1)/20] [$($tc.Cat)] $($tc.Model)" -ForegroundColor Cyan
    Write-Host "  -> $($res.Title)" -ForegroundColor $color
    Write-Host $res.Body
}
Write-Host "`n================ ???? ??????????: $okCount / 20 ??????? ================" -ForegroundColor Yellow







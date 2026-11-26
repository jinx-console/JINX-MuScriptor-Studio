Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::SetCompatibleTextRenderingDefault($false)

$script:BaseDir  = Split-Path $PSScriptRoot -Parent
$script:CoreDir  = $PSScriptRoot
$script:CompDir  = Join-Path $script:BaseDir "components"
$script:PagesDir = Join-Path $script:BaseDir "pages"
$script:CfgDir   = Join-Path $script:BaseDir "config"
$script:WinCfg   = Join-Path $script:CfgDir "window.cfg"
$script:UiIni    = Join-Path $script:CfgDir "ui.ini"
$script:ThemeIni = Join-Path $script:CfgDir "themes.ini"





$global:StudioPageReady      = $false
$global:StudioDeferPageReady = $false
$global:StudioSpinnerText    = ""
$global:StudioSpinnerOverlay = $null


function global:Set-StudioSpinnerText {
    param([string]$Text)
    $global:StudioSpinnerText = $Text
    if ($null -ne $global:StudioSpinnerOverlay -and -not $global:StudioSpinnerOverlay.IsDisposed) {
        $global:StudioSpinnerOverlay.Invalidate()
    }
}


function global:Set-StudioPageReady {
    $global:StudioPageReady = $true
}








# --- ЛЕНИВАЯ ЗАГРУЗКА ТЕМ И ЯЗЫКОВ (В ПАМЯТИ ТОЛЬКО 1 АКТИВНАЯ ТЕМА И 1 ЯЗЫК) ---
function global:Get-IniSectionList {
    param([string]$FilePath, [string]$NameKey = "Name")
    $list = [ordered]@{}
    if (-not (Test-Path $FilePath)) { return $list }
    $curSec = ""
    foreach ($rawLine in [System.IO.File]::ReadAllLines($FilePath, [System.Text.Encoding]::UTF8)) {
        $line = $rawLine.Trim()
        $mSec = [regex]::Match($line, '^\[([^\]]+)\]$')
        if ($mSec.Success) {
            $curSec = $mSec.Groups.Item(1).Value.Trim()
            $list[$curSec] = $curSec
            continue
        }
        if ($curSec) {
            $mName = [regex]::Match($line, "^$NameKey\s*=\s*(.+)$")
            if ($mName.Success) {
                $list[$curSec] = $mName.Groups.Item(1).Value.Trim()
            }
        }
    }
    return $list
}

function global:Read-SingleIniSection {
    param([string]$FilePath, [string]$TargetSection)
    $dict = @{}
    if (-not (Test-Path $FilePath)) { return $dict }
    $inTarget = $false
    foreach ($rawLine in [System.IO.File]::ReadAllLines($FilePath, [System.Text.Encoding]::UTF8)) {
        $line = $rawLine.Trim()
        if ($line -eq "" -or $line.StartsWith(";") -or $line.StartsWith("#")) { continue }
        $mSec = [regex]::Match($line, '^\[([^\]]+)\]$')
        if ($mSec.Success) {
            if ($inTarget) { break }
            $inTarget = ($mSec.Groups.Item(1).Value.Trim() -eq $TargetSection)
            continue
        }
        if ($inTarget) {
            $mKv = [regex]::Match($line, '^([^=]+)=(.*)$')
            if ($mKv.Success) {
                $dict[$mKv.Groups.Item(1).Value.Trim()] = $mKv.Groups.Item(2).Value.Trim()
            }
        }
    }
    return $dict
}










function global:Parse-IniRgb {
    param([string]$Val, [System.Drawing.Color]$Fallback)
    if ([string]::IsNullOrWhiteSpace($Val)) { return $Fallback }
    $p = $Val -split ','
    try {
        if ($p.Count -eq 3) {
            return [System.Drawing.Color]::FromArgb([int]$p[0].Trim(), [int]$p[1].Trim(), [int]$p[2].Trim())
        } elseif ($p.Count -eq 4) {
            return [System.Drawing.Color]::FromArgb([int]$p[0].Trim(), [int]$p[1].Trim(), [int]$p[2].Trim(), [int]$p[3].Trim())
        }
    } catch {}
    return $Fallback
}







function global:Load-StudioTheme {
    param([string]$ThemeId)
    $d = Read-SingleIniSection -FilePath (Join-Path $script:CfgDir "themes.ini") -TargetSection $ThemeId
    $bgM  = Parse-IniRgb $d.BgMain      ([System.Drawing.Color]::White)
    $surf = Parse-IniRgb $d.Surface     ([System.Drawing.Color]::FromArgb(245, 246, 249))
    $sAlt = Parse-IniRgb $d.SurfaceAlt  ([System.Drawing.Color]::FromArgb(236, 238, 243))
    $bord = Parse-IniRgb $d.Border      ([System.Drawing.Color]::FromArgb(215, 219, 228))
    $txtP = Parse-IniRgb $d.TextPrimary ([System.Drawing.Color]::FromArgb(27, 29, 36))
    $txtM = Parse-IniRgb $d.TextMuted   ([System.Drawing.Color]::FromArgb(110, 116, 130))
    $accR = Parse-IniRgb $d.AccentRed   ([System.Drawing.Color]::FromArgb(200, 30, 50))

    $trCols = @()
    if ($d.TrackColors) {
        foreach ($part in ($d.TrackColors -split '\|')) {
            $trCols += (Parse-IniRgb $part.Trim() $accR)
        }
    }
    if ($trCols.Count -eq 0) { $trCols = @($accR) }

    $global:CurrentTheme = @{
        Id              = $ThemeId
        Name            = if ($d.Name) { $d.Name } else { $ThemeId }
        BgMain          = $bgM;  Surface         = $surf; SurfaceAlt      = $sAlt
        Border          = $bord; TextPrimary     = $txtP; TextMuted       = $txtM; AccentRed = $accR
        BtnBg           = Parse-IniRgb $d.BtnBg           $bgM
        BtnHover        = Parse-IniRgb $d.BtnHover        $sAlt
        BtnText         = Parse-IniRgb $d.BtnText         $txtP
        BtnBorder       = Parse-IniRgb $d.BtnBorder       $bord
        BtnPrimaryBg    = Parse-IniRgb $d.BtnPrimaryBg    $accR
        BtnPrimaryHover = Parse-IniRgb $d.BtnPrimaryHover $accR
        BtnPrimaryText  = Parse-IniRgb $d.BtnPrimaryText  ([System.Drawing.Color]::White)
        InputBg         = Parse-IniRgb $d.InputBg         $bgM
        InputText       = Parse-IniRgb $d.InputText       $txtP
        InputBorder     = Parse-IniRgb $d.InputBorder     $bord
        ToggleOn        = Parse-IniRgb $d.ToggleOn        $accR
        ToggleOff       = Parse-IniRgb $d.ToggleOff       $bord
        ToggleKnob      = Parse-IniRgb $d.ToggleKnob      ([System.Drawing.Color]::White)
        ScrollTrack     = Parse-IniRgb $d.ScrollTrack     $sAlt
        ScrollThumb     = Parse-IniRgb $d.ScrollThumb     $bord
        RollBg          = Parse-IniRgb $d.RollBg          $bgM
        RollBlackKey    = Parse-IniRgb $d.RollBlackKey    $sAlt
        RollGrid        = Parse-IniRgb $d.RollGrid        $bord
        RollCursor      = Parse-IniRgb $d.RollCursor      $accR
        BarMidi         = Parse-IniRgb $d.BarMidi         ([System.Drawing.Color]::FromArgb(234, 179, 8))
        BarAudio        = Parse-IniRgb $d.BarAudio        ([System.Drawing.Color]::FromArgb(22, 138, 72))
        MixLeft         = Parse-IniRgb $d.MixLeft         ([System.Drawing.Color]::FromArgb(37, 99, 235))
        MixCenter       = Parse-IniRgb $d.MixCenter       $accR
        MixRight        = Parse-IniRgb $d.MixRight        ([System.Drawing.Color]::FromArgb(22, 138, 72))
        PanLeft         = Parse-IniRgb $d.PanLeft         ([System.Drawing.Color]::FromArgb(37, 99, 235))
        PanRight        = Parse-IniRgb $d.PanRight        $accR
        TrackColors     = $trCols
    }
}

function global:Load-StudioLang {
    param([string]$LangId)
    $global:CurrentLang     = $LangId
    $global:CurrentLangDict = Read-SingleIniSection -FilePath (Join-Path $script:CfgDir "lang.ini") -TargetSection $LangId; if ($global:StudioPrefsCfg -and $global:CurrentTheme) { [System.IO.File]::WriteAllText($global:StudioPrefsCfg, "Theme=$($global:CurrentTheme.Id)`r`nLang=$($global:CurrentLang)", [System.Text.Encoding]::UTF8) }
}

function global:T {
    param([string]$Key)
    if ($global:CurrentLangDict -and $global:CurrentLangDict.ContainsKey($Key)) {
        return $global:CurrentLangDict[$Key]
    }
    return $Key
}



# ОБРАБОТКА ТЕМ
$script:ThemeIndex = Get-IniSectionList -FilePath (Join-Path $script:CfgDir "themes.ini") -NameKey "Name"
$script:LangIndex  = Get-IniSectionList -FilePath (Join-Path $script:CfgDir "lang.ini")   -NameKey "LangName"
$script:PrefsCfg   = Join-Path $script:CfgDir "prefs.cfg"

$initTheme = @($script:ThemeIndex.Keys).GetValue(0)
$initLang  = @($script:LangIndex.Keys).GetValue(0)

if (Test-Path $script:PrefsCfg) {
    foreach ($rawLine in [System.IO.File]::ReadAllLines($script:PrefsCfg, [System.Text.Encoding]::UTF8)) {
        $pLine = $rawLine.Trim()
        if ($pLine.StartsWith("Theme=")) {
            $val = $pLine.Substring(6).Trim()
            if ($script:ThemeIndex.Contains($val)) { $initTheme = $val }
        } elseif ($pLine.StartsWith("Lang=")) {
            $val = $pLine.Substring(5).Trim()
            if ($script:LangIndex.Contains($val)) { $initLang = $val }
        }
    }
}

Load-StudioTheme -ThemeId $initTheme
Load-StudioLang  -LangId  $initLang
$global:StudioPrefsCfg = $script:PrefsCfg











# 4. Загружаем модули ядра и компоненты
Get-ChildItem $script:CoreDir -Filter "*.ps1" | Where-Object { $_.Name -ne "engine.ps1" } | Sort-Object Name | ForEach-Object {
    . $_.FullName
}
if (Test-Path $script:CompDir) {
    Get-ChildItem $script:CompDir -Filter "*.ps1" | Sort-Object Name | ForEach-Object {
        . $_.FullName
    }
}


$script:WidgetsDir = Join-Path $script:BaseDir "widgets"
if (Test-Path $script:WidgetsDir) {
    Get-ChildItem $script:WidgetsDir -Filter "*.ps1" | Sort-Object Name | ForEach-Object {
        . $_.FullName
    }
}




$script:Pages        = @{}
$script:Session      = @{ MidiPath = ""; AudioPath = "" }
$script:ActivePageId = "page1"
$script:PageReady      = $false
$script:DeferPageReady = $false
$script:SpinnerText    = ""
$script:IsNavigating = $false
$script:PageCleanup  = $null
$script:PageKeyHandler = $null

function global:Register-StudioPage {
    param([string]$PageId, [scriptblock]$Builder)
    $script:Pages[$PageId] = $Builder
}











function global:Set-StudioEmojiFont {
    param([System.Windows.Forms.Control]$Ctrl)
    if ($null -eq $Ctrl) { return }
    if ($Ctrl.Font -and $Ctrl.Font.Name -eq "Segoe UI") {
        $Ctrl.Font = New-Object System.Drawing.Font("Segoe UI Emoji", $Ctrl.Font.Size, $Ctrl.Font.Style)
    }
    foreach ($child in $Ctrl.Controls) {
        Set-StudioEmojiFont -Ctrl $child
    }
}

if (Test-Path $script:PagesDir) {
    Get-ChildItem $script:PagesDir -Filter "Page*.ps1" | Sort-Object Name | ForEach-Object {
        . $_.FullName
    }
}

$screen = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
$winW = [Math]::Min(1180, [int]($screen.Width * 0.85))
$winH = [Math]::Min(780, [int]($screen.Height * 0.85))
$winX = [int](($screen.Width - $winW) / 2)
$winY = [int](($screen.Height - $winH) / 2)

if (Test-Path $script:WinCfg) {
    try {
        $rawCfg = [System.IO.File]::ReadAllText($script:WinCfg).Trim()
        if ($rawCfg -match '^-?\d+,-?\d+,-?\d+,-?\d+$') {
            $nums = $rawCfg.Split(',')
            $winX = [int]$nums.GetValue(0); $winY = [int]$nums.GetValue(1)
            $winW = [int]$nums.GetValue(2); $winH = [int]$nums.GetValue(3)
        }
    } catch {}
}


$script:ActivePageId = ""


function global:Navigate-StudioPage {
    param([string]$TargetId)
    if ($script:IsNavigating) { return }
    
    $script:IsNavigating   = $true
    $script:PageReady      = $false
    $script:DeferPageReady = $false
    $script:SpinnerText    = (T "LoadingPage")

    $global:StudioPageReady      = $false
    $global:StudioDeferPageReady = $false
    $global:StudioSpinnerText    = (T "LoadingPage")

    
    
    
    
    if ($null -ne $script:PageCleanup) {
        try { & $script:PageCleanup } catch {}
        $script:PageCleanup = $null
    }
    $script:PageKeyHandler = $null
    $script:ActivePageId   = $TargetId; $global:StudioActivePageId = $TargetId

    $t = $global:CurrentTheme
    $script:MainForm.Cursor = [System.Windows.Forms.Cursors]::WaitCursor
    $script:PageHost.Controls.Clear()
    $script:PageHost.BackColor = $t.BgMain
    $script:MainForm.BackColor = $t.BgMain
    if ($script:Header) { & $script:Header.ApplyTheme $t }





    # --- ОВЕРЛЕЙ СПИННЕРА ЗАГРУЗКИ ---

    $spCfg = Read-SingleIniSection -FilePath (Join-Path $script:CfgDir "ui.ini") -TargetSection "Spinner"
    $spRadius   = if ($spCfg.Radius)     { [float]$spCfg.Radius }     else { 18.0 }
    $spThick    = if ($spCfg.Thickness)  { [float]$spCfg.Thickness }  else { 3.0 }
    $spSweep    = if ($spCfg.SweepAngle) { [float]$spCfg.SweepAngle } else { 110.0 }
    $spSpeed    = if ($spCfg.SpeedDeg)   { [int]$spCfg.SpeedDeg }     else { 18 }
    $spInterval = if ($spCfg.IntervalMs) { [int]$spCfg.IntervalMs }   else { 25 }
    $spMinMs    = if ($spCfg.MinShowMs)  { [int]$spCfg.MinShowMs }    else { 250 }

    $overlay = New-Object System.Windows.Forms.Panel; $overlay.GetType().GetProperty("DoubleBuffered", [System.Reflection.BindingFlags]"NonPublic,Instance").SetValue($overlay, $true, $null)
    $overlay.Dock = "Fill"
    $overlay.BackColor = $t.BgMain
    $overlay.Tag = 0
$global:StudioSpinnerOverlay = $overlay



    $overlay.Add_Paint({
        param($s, $e)
        $th = $global:CurrentTheme
        $g  = $e.Graphics
        $brCurtain = New-Object System.Drawing.SolidBrush($th.BgMain); $g.FillRectangle($brCurtain, 0, 0, $s.Width, $s.Height); $brCurtain.Dispose(); $brSolid = New-Object System.Drawing.SolidBrush($th.BgMain); $g.FillRectangle($brSolid, 0, 0, $s.Width, $s.Height); $brSolid.Dispose(); $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit

        $cx = [float]($s.Width / 2.0)
        $cy = [float]($s.Height / 2.0 - 14)

        $penBg = New-Object System.Drawing.Pen($th.Border, $spThick)
        $g.DrawEllipse($penBg, ($cx - $spRadius), ($cy - $spRadius), ($spRadius * 2), ($spRadius * 2))
        $penBg.Dispose()


        $penArc = New-Object System.Drawing.Pen($th.AccentRed, $spThick)
        $penArc.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
        $penArc.EndCap   = [System.Drawing.Drawing2D.LineCap]::Round
        $g.DrawArc($penArc, ($cx - $spRadius), ($cy - $spRadius), ($spRadius * 2), ($spRadius * 2), [float]$s.Tag, $spSweep)
        $penArc.Dispose()

        $sf = New-Object System.Drawing.StringFormat
        $sf.Alignment = "Center"
        $brTxt = New-Object System.Drawing.SolidBrush($th.TextMuted)
        $fTxt  = New-Object System.Drawing.Font("Segoe UI", 9.5)
        
        $g.DrawString($global:StudioSpinnerText, $fTxt, $brTxt, (New-Object System.Drawing.RectangleF(0, ($cy + $spRadius + 10), $s.Width, 26)), $sf)

        $brTxt.Dispose(); $fTxt.Dispose()
    }.GetNewClosure())

    $spinTimer = New-Object System.Windows.Forms.Timer
    $spinTimer.Interval = $spInterval
    $spinTimer.Add_Tick({
        if (-not $overlay.IsDisposed) {
            $overlay.BringToFront(); $overlay.Tag = ([int]$overlay.Tag + $spSpeed) % 360
            $overlay.Invalidate()
        }
    }.GetNewClosure())

    $swSpin = [System.Diagnostics.Stopwatch]::StartNew()
    $script:PageHost.Controls.Add($overlay)
    $spinTimer.Start()
    [System.Windows.Forms.Application]::DoEvents()






$script:PageHost.SuspendLayout()
try {
    if ($script:Pages.ContainsKey($TargetId)) {
        & $script:Pages[$TargetId] $script:PageHost $t $script:Session
foreach ($c1 in $script:PageHost.Controls) {
if ($c1 -ne $overlay) { $c1.Visible = $false }; if ($c1 -ne $overlay -and $c1.BackColor -eq $t.BgMain) {
$c1.BackColor = [System.Drawing.Color]::Transparent
foreach ($c2 in $c1.Controls) {
if ($c2.BackColor -eq $t.BgMain) { $c2.BackColor = [System.Drawing.Color]::Transparent }
}
}
}
    }
    $overlay.BringToFront(); if (-not $global:StudioDeferPageReady) {
        $global:StudioPageReady = $true
    }
} finally {
    $script:PageHost.ResumeLayout($true)
}

$maxWaitMs = 15000
while (($swSpin.ElapsedMilliseconds -lt $spMinMs -or -not $global:StudioPageReady) -and ($swSpin.ElapsedMilliseconds -lt $maxWaitMs)) {
    [System.Windows.Forms.Application]::DoEvents()
    Start-Sleep -Milliseconds 15
}

foreach ($cShow in $script:PageHost.Controls) {
    if ($cShow -ne $overlay) {
        $cShow.Visible = $true
        $cShow.PerformLayout()
    }
}
$overlay.BringToFront()
$script:PageHost.PerformLayout()
$script:PageHost.Update()
$spinTimer.Stop()
$spinTimer.Dispose()
$global:StudioSpinnerOverlay = $null
if ($script:PageHost.Controls.Contains($overlay)) {
    $script:PageHost.Controls.Remove($overlay)
}
$overlay.Dispose()
$script:MainForm.Cursor = [System.Windows.Forms.Cursors]::Default
$script:IsNavigating = $false

    if ($script:PageHost.Controls.Contains($overlay)) {
        $script:PageHost.Controls.Remove($overlay)
    }
    $overlay.Dispose()
    $script:PageHost.PerformLayout()
    foreach ($ctrl in $script:PageHost.Controls) { $ctrl.PerformLayout() }




}










# --- ИНИЦИАЛИЗАЦИЯ ГЛАВНОГО ОКНА ---
$script:MainForm = New-Object System.Windows.Forms.Form
$script:MainForm.Text = "Jinx MuScriptor Studio"
$script:MainForm.Size = New-Object System.Drawing.Size(1120, 740)
$script:MainForm.MinimumSize = New-Object System.Drawing.Size(860, 560)

$script:MainForm.Font = New-Object System.Drawing.Font("Segoe UI Emoji", 9.5)
$script:MainForm.KeyPreview = $true


$script:MainForm.StartPosition = "Manual"
$script:MainForm.Location = New-Object System.Drawing.Point($winX, $winY)
$script:MainForm.Size = New-Object System.Drawing.Size($winW, $winH)








$script:MainForm.Add_KeyDown({
    param($s, $e)
    if ($e.KeyCode -eq "F1") {
        Show-StudioHelpHtml -Anchor $script:ActivePageId
        $e.Handled = $true
        return
    }
    if ($null -ne $script:PageKeyHandler) {
        & $script:PageKeyHandler $e
    }
})

$script:PageHost = New-Object System.Windows.Forms.Panel
$script:PageHost.Dock = "Fill"


$script:Header = New-StudioHeaderBar -Themes $script:ThemeIndex -Langs $script:LangIndex -OnThemeChanged {
    param([string]$NewThemeId)
    Load-StudioTheme -ThemeId $NewThemeId; if ($global:StudioPrefsCfg) { [System.IO.File]::WriteAllText($global:StudioPrefsCfg, "Theme=$($global:CurrentTheme.Id)`r`nLang=$($global:CurrentLang)", [System.Text.Encoding]::UTF8) }
    & $script:Header.ApplyTheme $global:CurrentTheme
    Navigate-StudioPage -TargetId $script:ActivePageId
} -OnLangChanged {
    param([string]$NewLangId)
    Load-StudioLang -LangId $NewLangId; if ($global:StudioPrefsCfg) { [System.IO.File]::WriteAllText($global:StudioPrefsCfg, "Theme=$($global:CurrentTheme.Id)`r`nLang=$($global:CurrentLang)", [System.Text.Encoding]::UTF8) }
    Navigate-StudioPage -TargetId $script:ActivePageId
    
  
    
}



$script:MainForm.Controls.Add($script:PageHost)
$script:MainForm.Controls.Add($script:Header.Control)
& $script:Header.ApplyTheme $global:CurrentTheme



$script:MainForm.Add_FormClosing({
    try {
        $b = if ($script:MainForm.WindowState -eq "Normal") { $script:MainForm.Bounds } else { $script:MainForm.RestoreBounds }
        [System.IO.File]::WriteAllText($script:WinCfg, "$($b.X),$($b.Y),$($b.Width),$($b.Height)")
        if ($global:StudioPrefsCfg) { [System.IO.File]::WriteAllText($global:StudioPrefsCfg, "Theme=$($global:CurrentTheme.Id)`r`nLang=$($global:CurrentLang)", [System.Text.Encoding]::UTF8) }
    } catch {}
    if ($script:PageCleanup) { try { & $script:PageCleanup } catch {} }
    try { [WinMidiSequencer]::Stop() } catch {}
    [System.Diagnostics.Process]::GetCurrentProcess().Kill()
})





$script:MainForm.Add_Shown({
    Navigate-StudioPage -TargetId "page1"
})
[void]$script:MainForm.ShowDialog()


$savePrefs = {
    $content = "Theme=$($global:CurrentTheme.Id)`r`nLang=$($global:CurrentLang)"
    [System.IO.File]::WriteAllText($script:PrefsCfg, $content, [System.Text.Encoding]::UTF8)
}

$script:Header = New-StudioHeaderBar -Themes $script:ThemeIndex -Langs $script:LangIndex -OnThemeChanged {
    param([string]$NewThemeId)
    Load-StudioTheme -ThemeId $NewThemeId; if ($global:StudioPrefsCfg) { [System.IO.File]::WriteAllText($global:StudioPrefsCfg, "Theme=$($global:CurrentTheme.Id)`r`nLang=$($global:CurrentLang)", [System.Text.Encoding]::UTF8) }
    & $savePrefs
    & $script:Header.ApplyTheme $global:CurrentTheme
    Navigate-StudioPage -TargetId $script:ActivePageId
} -OnLangChanged {
    param([string]$NewLangId)
    Load-StudioLang -LangId $NewLangId; if ($global:StudioPrefsCfg) { [System.IO.File]::WriteAllText($global:StudioPrefsCfg, "Theme=$($global:CurrentTheme.Id)`r`nLang=$($global:CurrentLang)", [System.Text.Encoding]::UTF8) }
    & $savePrefs
    Navigate-StudioPage -TargetId $script:ActivePageId
}






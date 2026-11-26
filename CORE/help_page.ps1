function global:Show-StudioHelpHtml {
    param([string]$Anchor = "")
    $lang = if ($global:CurrentLang) { $global:CurrentLang.Trim().ToLower() } else { "ru" }
    $cfgDir = if ($script:CfgDir) { $script:CfgDir } elseif ($global:BaseDir) { Join-Path $global:BaseDir "config" } else { (Join-Path (Split-Path $PSScriptRoot -Parent) "config") }
    $file = Join-Path $cfgDir "help_$lang.html"
    if (-not (Test-Path $file)) { $file = Join-Path $cfgDir "help_ru.html" }
    if (-not (Test-Path $file)) { return }
    $sec = if ($Anchor) { $Anchor.Trim().ToLower() } elseif ($global:StudioActivePageId) { $global:StudioActivePageId.Trim().ToLower() } else { "page1" }
    $t = $global:CurrentTheme
    $hex = { param($c, $def) if ($c) { "{0:X2}{1:X2}{2:X2}" -f $c.R, $c.G, $c.B } else { $def } }
    $cBg   = & $hex $t.BgMain      "f5f6f9"
    $cSurf = & $hex $t.Surface     "ffffff"
    $cBrd  = & $hex $t.Border      "d7dbe4"
    $cTxt  = & $hex $t.TextPrimary "1b1d24"
    $cMut  = & $hex $t.TextMuted   "6e7482"
    $cAcc  = & $hex $t.AccentRed   "c81e32"
    $realFile = (Resolve-Path $file).Path
    # Напрямую обновляем палитру текущей темы в HTML-файле справки (работает в любом браузере без потери query-параметров)
    try {
        $html = [System.IO.File]::ReadAllText($realFile, [System.Text.Encoding]::UTF8)
        $rootVars = ":root{--bg:#$cBg;--surf:#$cSurf;--brd:#$cBrd;--txt:#$cTxt;--mut:#$cMut;--acc:#$cAcc;}"
        $html = [regex]::Replace($html, ':root\s*\{[^}]*\}', $rootVars)
        [System.IO.File]::WriteAllText($realFile, $html, [System.Text.UTF8Encoding]::new($true))
    } catch {}
    $q = "bg=$cBg&surf=$cSurf&brd=$cBrd&txt=$cTxt&mut=$cMut&acc=$cAcc"
    $uri = "$(([System.Uri]$realFile).AbsoluteUri)?$q#$sec"
    $edge = @(
        "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe",
        "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe"
    ) | Where-Object { Test-Path $_ } | Select-Object -First 1
    if ($edge) {
        Start-Process -FilePath $edge -ArgumentList "`"$uri`""
    } else {
        Start-Process -FilePath $realFile
    }
}
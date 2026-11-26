$ErrorActionPreference = "SilentlyContinue"
Add-Type -AssemblyName System.IO.Compression.FileSystem

$src = Split-Path $PSScriptRoot -Parent
$outBase = "C:\JINX_Release"
$fullDir = Join-Path $outBase "JINX-MuScriptor-Studio-Full"
$miniDir = Join-Path $outBase "JINX-MuScriptor-CLI-Mini"

Write-Host "========================================================================" -ForegroundColor Cyan
Write-Host "  JINX MuScriptor Studio - Release Builder (Full + CLI Mini -> .ZIP)" -ForegroundColor Cyan
Write-Host "========================================================================" -ForegroundColor Cyan

if (Test-Path $outBase) {
    Write-Host "[1/5] Cleaning previous release folder..." -ForegroundColor Yellow
    Remove-Item $outBase -Recurse -Force
}
New-Item -ItemType Directory -Path $fullDir, $miniDir -Force | Out-Null

Write-Host "[2/5] Copying & slimming runtime\python (16 threads)..." -ForegroundColor Yellow
$rtSrc = Join-Path $src "runtime\python"
$rtDst = Join-Path $fullDir "runtime\python"
robocopy $rtSrc $rtDst /E /MT:16 /NFL /NDL /NJH /NJS /NC /NS /NP | Out-Null

$dropStd = @("tcl", "Lib\test", "Lib\tkinter", "Lib\idlelib", "Lib\pydoc_data", "Lib\ensurepip", "Lib\lib2to3", "Lib\turtledemo")
foreach ($r in $dropStd) {
    $p = Join-Path $rtDst $r
    if (Test-Path $p) { Remove-Item $p -Recurse -Force }
}
$sp = Join-Path $rtDst "Lib\site-packages"
foreach ($r in @("torch\include", "torch\share", "torch\test")) {
    $p = Join-Path $sp $r
    if (Test-Path $p) { Remove-Item $p -Recurse -Force }
}
Get-ChildItem $sp -Recurse -Directory | Where-Object { $_.Name -in @("test", "tests", "testing", "__pycache__") -and $_.FullName -notlike "*\torch\testing*" } | Remove-Item -Recurse -Force
Get-ChildItem (Join-Path $rtDst "Lib") -Recurse -Directory -Filter "__pycache__" | Remove-Item -Recurse -Force

Write-Host "[3/5] Copying Full Portable files by strict whitelist..." -ForegroundColor Yellow
$rootFiles = @("JINX MuScriptor Studio.exe", "jinx-cli.exe", "jinx-cli_help.html", "MuScriptor.bat", "README.md", "LICENSE")
foreach ($f in $rootFiles) {
    $fp = Join-Path $src $f
    if (Test-Path $fp) { Copy-Item $fp $fullDir -Force }
}

$dirRules = @(
    @{ Name = "assets";     Exts = @("*.html", "*.svg", "*.png", "*.jpg") },
    @{ Name = "bin";        Exts = @("*.exe", "*.dll") },
    @{ Name = "components"; Exts = @("*.ps1") },
    @{ Name = "config";     Exts = @("*.ini", "*.cfg", "*.html", "*.txt") },
    @{ Name = "CORE";       Exts = @("*.ps1", "*.ico") },
    @{ Name = "PAGES";      Exts = @("*.ps1") },
    @{ Name = "widgets";    Exts = @("*.ps1") },
    @{ Name = "TOOLS";      Exts = @("*.ps1", "*.bat", "*.txt") },
    @{ Name = "soundfonts"; Exts = @("*.sf3") }
)
foreach ($rule in $dirRules) {
    $sDir = Join-Path $src $rule.Name
    $dDir = Join-Path $fullDir $rule.Name
    if (Test-Path $sDir) {
        robocopy $sDir $dDir $rule.Exts /E /MT:16 /NFL /NDL /NJH /NJS /NC /NS /NP | Out-Null
    }
}
New-Item -ItemType Directory -Path (Join-Path $fullDir "models") -Force | Out-Null

Write-Host "[4/5] Building JINX-MuScriptor-CLI-Mini..." -ForegroundColor Yellow
foreach ($f in @("config\hf_token_guide.html", "config\hf_token_guide_en.html")) {
    $fp = Join-Path $src $f
    if (Test-Path $fp) { Copy-Item $fp $miniDir -Force }
}
foreach ($f in @("jinx-cli.exe", "jinx-cli_help.html", "LICENSE")) {
    $fp = Join-Path $src $f
    if (Test-Path $fp) { Copy-Item $fp $miniDir -Force }
}
robocopy (Join-Path $src "config") (Join-Path $miniDir "config") *.ini *.cfg *.html *.txt /E /MT:16 /NFL /NDL /NJH /NJS /NC /NS /NP | Out-Null
robocopy $rtDst (Join-Path $miniDir "runtime\python") /E /MT:16 /NFL /NDL /NJH /NJS /NC /NS /NP | Out-Null
New-Item -ItemType Directory -Path (Join-Path $miniDir "models") -Force | Out-Null

Write-Host "[5/5] Verifying clean build & packing native .ZIP archives..." -ForegroundColor Yellow
$bad = Get-ChildItem $outBase -Recurse -Include *.7z, *.zip
if ($bad) {
    Write-Host "[WARN] Archive files found inside release folders!" -ForegroundColor Red
} else {
    Write-Host "[OK] Verified clean: zero .7z/.zip files inside release folders." -ForegroundColor Green
}

$fullZip = Join-Path $outBase "JINX-MuScriptor-Studio-Full.zip"
$miniZip = Join-Path $outBase "JINX-MuScriptor-CLI-Mini.zip"

Write-Host "Creating JINX-MuScriptor-Studio-Full.zip..." -ForegroundColor Cyan
[System.IO.Compression.ZipFile]::CreateFromDirectory($fullDir, $fullZip, [System.IO.Compression.CompressionLevel]::Optimal, $false)

Write-Host "Creating JINX-MuScriptor-CLI-Mini.zip..." -ForegroundColor Cyan
[System.IO.Compression.ZipFile]::CreateFromDirectory($miniDir, $miniZip, [System.IO.Compression.CompressionLevel]::Optimal, $false)

Write-Host "[OK] Done! Ready GitHub Release .ZIP files:" -ForegroundColor Green
Write-Host "     - $fullZip ($([Math]::Round((Get-Item $fullZip).Length / 1MB, 1)) MB)" -ForegroundColor White
Write-Host "     - $miniZip ($([Math]::Round((Get-Item $miniZip).Length / 1MB, 1)) MB)" -ForegroundColor White
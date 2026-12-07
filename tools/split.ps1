# ============================================================
# tools/split.ps1 - Pecah SATU blok dari ekor core/90_all.lua
# ------------------------------------------------------------
# Dipakai bertahap, satu blok per langkah, dari ATAS ke BAWAH.
# Blok diambil APA ADANYA (tanpa mengubah satu karakter) lalu
# ditulis sebagai modul baru. main.lua dibangun ulang hanya dari
# baris --@include.
#
# Jaminan:
#   - UTF-8 tanpa BOM, line ending LF, tepat satu newline di akhir.
#   - Bila verifikasi gagal, ekor + main.lua dipulihkan dari snapshot
#     dan tidak ada langkah yang tersisa setengah jadi.
#
# Pakai:
#   .\tools\split.ps1 -Name core/10_conns.lua -Count 69
# ============================================================
param(
    [Parameter(Mandatory = $true)][string]$Name,
    [Parameter(Mandatory = $true)][int]$Count,
    [string]$Source = "E:\Project_Script\SCRIPT_V4.2\the_forge_v1.lua"
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$tailPath = Join-Path $root "core\90_all.lua"
$mainPath = Join-Path $root "main.lua"
$buildPath = Join-Path $root "the_forge_v1.lua"
$backupDir = Join-Path $root "backup"

$enc = New-Object System.Text.UTF8Encoding($false, $true)
$encOut = New-Object System.Text.UTF8Encoding($false)

if (-not (Test-Path -LiteralPath $tailPath)) {
    Write-Host "Ekor tidak ada: $tailPath" -ForegroundColor Red
    exit 1
}

$tail = [System.IO.File]::ReadAllLines($tailPath, $enc)
if ($Count -lt 1 -or $Count -gt $tail.Count) {
    Write-Host ("Count {0} di luar jangkauan ekor ({1} baris)." -f $Count, $tail.Count) -ForegroundColor Red
    exit 1
}

# ---- Snapshot untuk rollback -------------------------------------
if (-not (Test-Path -LiteralPath $backupDir)) { New-Item -ItemType Directory -Path $backupDir | Out-Null }
$snapTail = Join-Path $backupDir "_snap_tail.lua"
$snapMain = Join-Path $backupDir "_snap_main.lua"
Copy-Item -LiteralPath $tailPath -Destination $snapTail -Force
Copy-Item -LiteralPath $mainPath -Destination $snapMain -Force

function Restore-Snapshot {
    Copy-Item -LiteralPath $snapTail -Destination $tailPath -Force
    Copy-Item -LiteralPath $snapMain -Destination $mainPath -Force
    if (Test-Path -LiteralPath $buildPath) {
        & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root "build.ps1") | Out-Null
    }
}

# ---- Ambil blok ---------------------------------------------------
$blockLines = @()
for ($i = 0; $i -lt $Count; $i++) { $blockLines += $tail[$i] }
$restLines = @()
for ($i = $Count; $i -lt $tail.Count; $i++) { $restLines += $tail[$i] }

$blockText = ($blockLines -join "`n") + "`n"
$restText = if ($restLines.Count -gt 0) { ($restLines -join "`n") + "`n" } else { "" }

$outFile = Join-Path $root $Name
$outDir = Split-Path -Parent $outFile
if (-not (Test-Path -LiteralPath $outDir)) { New-Item -ItemType Directory -Path $outDir | Out-Null }

[System.IO.File]::WriteAllText($outFile, $blockText, $encOut)
[System.IO.File]::WriteAllText($tailPath, $restText, $encOut)

# ---- Bangun main.lua: HANYA --@include ----------------------------
$prevMain = [System.IO.File]::ReadAllLines($snapMain, $enc)
$includes = @()
foreach ($l in $prevMain) {
    $m = [regex]::Match($l, '^\s*--@include\s+(\S+)\s*$')
    if ($m.Success) {
        $rel = $m.Groups[1].Value
        # Ekor core/90_all.lua selalu diletakkan paling akhir.
        if ($rel -ne "core/90_all.lua") { $includes += $rel }
    }
}
if ($includes -notcontains $Name) { $includes += $Name }

$mainLines = @($includes | ForEach-Object { "--@include $_" })
if ($restText.Length -gt 0) { $mainLines += "--@include core/90_all.lua" }
[System.IO.File]::WriteAllText($mainPath, (($mainLines -join "`n") + "`n"), $encOut)

# ---- Build + verifikasi -------------------------------------------
Write-Host ("--- {0}: {1} baris ---" -f $Name, $Count) -ForegroundColor Cyan
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root "build.ps1") | Out-Null
if ($LASTEXITCODE -ne 0) {
    Write-Host "BUILD GAGAL. Rollback." -ForegroundColor Red
    Remove-Item -LiteralPath $outFile -Force -ErrorAction SilentlyContinue
    Restore-Snapshot
    exit 1
}

$v = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root "build.ps1") -Verify -Against $Source
$vExit = $LASTEXITCODE
$v | ForEach-Object { Write-Host $_ }

if ($vExit -ne 0) {
    Write-Host "TIDAK IDENTIK. Rollback langkah ini." -ForegroundColor Red
    Remove-Item -LiteralPath $outFile -Force -ErrorAction SilentlyContinue
    Restore-Snapshot
    exit 1
}

$harness = "C:\Users\ardhi\AppData\Local\Temp\kilo\luau-parse"
$syn = & node (Join-Path $harness "check2.js") $buildPath
Write-Host $syn
if ($LASTEXITCODE -ne 0) {
    Write-Host "SYNTAX GAGAL. Rollback langkah ini." -ForegroundColor Red
    Remove-Item -LiteralPath $outFile -Force -ErrorAction SilentlyContinue
    Restore-Snapshot
    exit 1
}

$loc = & node (Join-Path $root "tools\checklocals.js") $buildPath
Write-Host $loc
if ($LASTEXITCODE -ne 0 -or ($loc -join "") -notmatch "LOCALS OK") {
    Write-Host "LOCALS GAGAL. Rollback langkah ini." -ForegroundColor Red
    Remove-Item -LiteralPath $outFile -Force -ErrorAction SilentlyContinue
    Restore-Snapshot
    exit 1
}

if ($restText.Length -eq 0) {
    Remove-Item -LiteralPath $tailPath -Force
    Write-Host "Ekor core/90_all.lua habis dan dihapus." -ForegroundColor Yellow
}

Write-Host ("LANGKAH OK: {0} ({1} baris). Sisa ekor: {2} baris. Modul: {3}." -f $Name, $Count, $restLines.Count, $includes.Count) -ForegroundColor Green
exit 0

# ============================================================
# build.ps1 - Gabungkan modul orvix menjadi SATU file loadstring
# ------------------------------------------------------------
# Cara pakai (dari folder orvix_the_forge_v1):
#   .\build.ps1                     -> tulis the_forge_v1.lua
#   .\build.ps1 -Verify             -> bandingkan hasil build dengan
#                                      the_forge_v1.lua yang ADA, tanpa menulis
#   .\build.ps1 -Verify -Against <file>
#                                   -> bandingkan hasil build dengan file
#                                      lain (mis. sumber asli SCRIPT_V4.2)
#   .\build.ps1 -Backup             -> simpan salinan ke backup/ sebelum menulis
#
# Kenapa digabung, bukan loadstring per file:
#   Skrip ini punya ratusan variabel `local` yang saling dipakai
#   (cfg, gui, win, raid, persist, logForge). Kalau tiap file dimuat
#   terpisah, masing-masing dapat lingkungan sendiri dan variabel local
#   di satu file TIDAK terlihat di file lain. Menggabung teks menghasilkan
#   output yang identik dengan menjalankan main.lua secara utuh.
#
# ENCODING & LINE ENDING (penting):
#   Sumber asli adalah UTF-8 tanpa BOM dengan line ending LF saja.
#   Get-Content di PowerShell 5.1 membaca ANSI dan bisa merusak karakter
#   non-ASCII, jadi berkas dibaca/ditulis lewat .NET dengan UTF-8 eksplisit
#   dan digabung memakai "`n" (LF), bukan CRLF.
# ============================================================
param(
    [switch]$Verify,
    [switch]$Backup,
    [string]$Against
)

$ErrorActionPreference = "Stop"
$root = $PSScriptRoot
$mainPath = Join-Path $root "main.lua"
$outPath = Join-Path $root "the_forge_v1.lua"

# UTF-8 tanpa BOM, tolak byte yang bukan UTF-8 valid.
$enc = New-Object System.Text.UTF8Encoding($false, $true)
# Dipakai saat menulis: selalu UTF-8 tanpa BOM.
$encOut = New-Object System.Text.UTF8Encoding($false)

if (-not (Test-Path -LiteralPath $mainPath)) {
    Write-Host "main.lua tidak ditemukan di $root" -ForegroundColor Red
    exit 1
}

$lines = [System.IO.File]::ReadAllLines($mainPath, $enc)
$out = New-Object System.Collections.Generic.List[string]
$included = New-Object System.Collections.Generic.List[string]
$missing = New-Object System.Collections.Generic.List[string]

foreach ($line in $lines) {
    # Penanda include: --@include path/relatif.lua
    $m = [regex]::Match($line, '^\s*--@include\s+(\S+)\s*$')
    if ($m.Success) {
        $rel = $m.Groups[1].Value
        $full = Join-Path $root $rel
        if (-not (Test-Path -LiteralPath $full)) {
            $missing.Add($rel)
            $out.Add("-- MISSING: $rel")
            continue
        }
        $included.Add($rel)
        foreach ($l in [System.IO.File]::ReadAllLines($full, $enc)) { $out.Add($l) }
    }
    else {
        $out.Add($line)
    }
}

if ($missing.Count -gt 0) {
    Write-Host "`nFile include tidak ditemukan:" -ForegroundColor Red
    foreach ($x in $missing) { Write-Host "  - $x" -ForegroundColor Red }
    exit 1
}

$text = ($out -join "`n") + "`n"

# Normalisasi line ending saja untuk perbandingan.
function Normalize-LineEndings([string]$s) {
    return ($s -replace "`r`n", "`n")
}

if ($Verify) {
    $target = if ($Against) { $Against } else { $outPath }
    if (-not $Against -and -not (Test-Path -LiteralPath $outPath)) {
        Write-Host "Belum ada $outPath untuk dibandingkan." -ForegroundColor Yellow
        Write-Host ("Hasil build: {0} baris, {1} modul." -f $out.Count, $included.Count)
        exit 2
    }
    if (-not (Test-Path -LiteralPath $target)) {
        Write-Host "File pembanding tidak ditemukan: $target" -ForegroundColor Red
        exit 1
    }

    $existing = [System.IO.File]::ReadAllText($target, $enc)
    $a = Normalize-LineEndings $existing
    $b = Normalize-LineEndings $text
    if ($a -ceq $b) {
        Write-Host ("IDENTIK: hasil build sama persis dengan {0} ({1} baris, {2} modul)." -f (Split-Path -Leaf $target), $out.Count, $included.Count) -ForegroundColor Green
        exit 0
    }
    $aLines = $a.Split("`n"); $bLines = $b.Split("`n")
    $max = [Math]::Max($aLines.Count, $bLines.Count)
    $first = -1
    for ($i = 0; $i -lt $max; $i++) {
        $x = if ($i -lt $aLines.Count) { $aLines[$i] } else { "<EOF>" }
        $y = if ($i -lt $bLines.Count) { $bLines[$i] } else { "<EOF>" }
        if ($x -cne $y) { $first = $i + 1; break }
    }
    Write-Host ("BERBEDA dari {0}." -f (Split-Path -Leaf $target)) -ForegroundColor Red
    Write-Host ("  baris pertama berbeda: {0}" -f $first)
    if ($first -gt 0) {
        Write-Host ("  ada : {0}" -f $aLines[$first - 1])
        Write-Host ("  baru: {0}" -f $bLines[$first - 1])
    }
    exit 3
}

if ($Backup) {
    $bak = Join-Path $root "backup"
    if (-not (Test-Path -LiteralPath $bak)) { New-Item -ItemType Directory -Path $bak | Out-Null }
    if (Test-Path -LiteralPath $outPath) {
        $stamp = Get-Date -Format "yyyyMMdd_HHmmss"
        Copy-Item -LiteralPath $outPath -Destination (Join-Path $bak "the_forge_v1_$stamp.lua")
        Write-Host "Backup: backup/the_forge_v1_$stamp.lua" -ForegroundColor Cyan
    }
}

[System.IO.File]::WriteAllText($outPath, $text, $encOut)
Write-Host ("Build selesai: {0} baris dari {1} modul." -f $out.Count, $included.Count) -ForegroundColor Green
Write-Host ("Output: {0}" -f $outPath)

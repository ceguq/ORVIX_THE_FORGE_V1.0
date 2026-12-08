# ============================================================
# tools/diag_build.ps1 - Build BERTANDA untuk mencari modul pem-beku
# ------------------------------------------------------------
# Menghasilkan diag_forge.lua: hasil build yang sama persis dengan
# the_forge_v1.lua, tetapi setiap modul dibungkus penanda:
#
#   _DIAG("14/29 core/51_arena_core.lua")
#   <isi modul apa adanya>
#   _DIAG("14/29 selesai")
#
# Tujuannya: bila Roblox membeku, baris terakhir di orvix_module_diag.txt
# menunjukkan PERSIS modul mana yang menggantung. Tidak ada logika yang
# diubah; hanya penanda tambahan di antara modul.
#
# Pakai: .\tools\diag_build.ps1
# ============================================================
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$mainPath = Join-Path $root "main.lua"
$outPath = Join-Path $root "diag_forge.lua"

$enc = New-Object System.Text.UTF8Encoding($false, $true)
$encOut = New-Object System.Text.UTF8Encoding($false)

if (-not (Test-Path -LiteralPath $mainPath)) {
    Write-Host "main.lua tidak ditemukan" -ForegroundColor Red
    exit 1
}

# Kumpulkan daftar include
$includes = @()
foreach ($line in [System.IO.File]::ReadAllLines($mainPath, $enc)) {
    $m = [regex]::Match($line, '^\s*--@include\s+(\S+)\s*$')
    if ($m.Success) { $includes += $m.Groups[1].Value }
}

$total = $includes.Count
$out = New-Object System.Collections.Generic.List[string]

# Kepala diagnostik
$out.Add("--[[ DIAGNOSTIC BUILD - hanya untuk mencari modul yang membekukan ]]")
$out.Add("local _diagBuf = {}")
$out.Add('local _diagOut = "orvix_module_diag.txt"')
$out.Add("local function _DIAG(s)")
$out.Add("`t_diagBuf[#_diagBuf + 1] = string.format('%s  %s', os.date('%H:%M:%S'), s)")
$out.Add("`tlocal w = writefile or (getgenv and getgenv().writefile)")
$out.Add("`tif type(w) == 'function' then pcall(w, _diagOut, table.concat(_diagBuf, '\n')) end")
$out.Add("`tprint('[MODDIAG] ' .. s)")
$out.Add("end")
$out.Add("_DIAG('BOOT dipakai: ' .. tostring(identifyexecutor and select(2, pcall(identifyexecutor)) or '?'))")
$out.Add("")

$i = 0
foreach ($rel in $includes) {
    $i++
    $full = Join-Path $root $rel
    if (-not (Test-Path -LiteralPath $full)) {
        $out.Add("_DIAG('$i/$total HILANG: $rel')")
        continue
    }
    $out.Add("_DIAG('$i/$total MULAI  $rel')")
    foreach ($l in [System.IO.File]::ReadAllLines($full, $enc)) { $out.Add($l) }
    $out.Add("_DIAG('$i/$total SELESAI $rel')")
    $out.Add("")
}

$out.Add("_DIAG('SEMUA MODUL SELESAI - tidak ada yang membeku')")

$text = ($out -join "`n") + "`n"
[System.IO.File]::WriteAllText($outPath, $text, $encOut)

Write-Host ("Diagnostic build: {0} modul -> {1}" -f $total, $outPath) -ForegroundColor Green
Write-Host ("Baris: {0}" -f $out.Count)

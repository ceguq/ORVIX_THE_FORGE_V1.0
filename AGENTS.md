# AGENTS.md — Orvix The Forge v1

Folder ini adalah **kerangka modular** dari skrip Orvix The Forge.
Sebelum bekerja, baca `docs/SERAH_TERIMA.md` — di sana ada konteks lengkap,
fakta game yang sudah terverifikasi, dan daftar bug yang pernah terjadi.

## Aturan wajib

1. **Tulis RENCANA bernomor sebelum mengedit.** Jangan melompat ke edit.
2. **`main.lua` hanya berisi `--@include`.** Tidak boleh ada logika di sana.
3. **Urutan include menentukan kebenaran.** Skrip memakai ratusan `local`
   yang saling bergantung. Memindahkan modul bisa menimbulkan
   "attempt to index a nil value" saat runtime.
4. **Jangan memecah kode sambil mengubah logika.** Satu langkah, satu tujuan.
5. **Setiap perubahan wajib lolos:**
   ```
   node check2.js <file.lua>     # SYNTAX OK
   node checklocals.js           # LOCALS OK (batas 200)
   .\build.ps1 -Verify           # IDENTIK (saat tahap pemecahan)
   ```
6. **Jangan klaim "terverifikasi"** untuk uji mock. Sebut "diuji di mock"
   atau "belum diuji di game".
7. **Jangan edit `.kilo/agent-manager.json`** atau state UI lain.

## Status pemecahan

Lihat bagian 3 di `docs/SERAH_TERIMA.md`. Tahap 1 dan Tahap 2 selesai: skrip
asli sudah dipecah menjadi **29 modul** (`core/`, `ui/`) dan hasil build tetap
**byte-identik** dengan sumber asli (SHA256 `29B99F01...`, 7127 baris).

## Peta modul

Urutan include di `main.lua` = urutan eksekusi dan **tidak boleh diubah**:

1. `core/00_boot.lua` services + penjaga re-entry
2. `core/10_conns.lua` conns/palet/helper
3. `core/20_config.lua` cfg/persist/logForge
4. `core/30_actions.lua` ACTIONS
5-13. `ui/40_logo` s/d `ui/96_page_fill` (UI)
14-28. `core/51_arena_core` s/d `core/65_asura_farm` (mesin arena/raid/tiket/Asura)
29. `core/99_start.lua` wiring akhir

Detail baris/byte tiap modul ada di `docs/SERAH_TERIMA.md` bagian 3.

## Alat bantu

- `.\build.ps1` / `-Verify [-Against <file>]` / `-Backup`
- `node tools/checklocals.js [file.lua]` cek LOCALS pada hasil build
- `.\tools\split.ps1 -Name <path> -Count <baris>` pecah satu blok + rollback

## Sumber kebenaran

Skrip yang benar-benar berjalan di game:
`E:\Project_Script\SCRIPT_V4.2\the_forge_v1.lua` (7127 baris, SHA256
`29B99F01...`). Hasil build di folder ini **byte-identik** dengannya. Setiap
perubahan pada `core/` atau `ui/` wajib diakhiri `-Verify -Against` file itu
dan tetap harus IDENTIK sampai tahap pemecahan dinyatakan selesai.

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

Lihat bagian 3 di `docs/SERAH_TERIMA.md`. Tahap 1 selesai: seluruh skrip asli
sudah masuk sebagai satu modul `core/90_all.lua` dan `.\build.ps1 -Verify`
terhadap sumber asli mencetak **IDENTIK** (7127 baris, 1 modul). Pemecahan
bertahap per bagian belum dimulai.

## Sumber kebenaran

Skrip yang benar-benar berjalan di game:
`E:\Project_Script\SCRIPT_V4.2\the_forge_v1.lua` (7127 baris, SHA256
`29B99F01...`). Salinan byte-identik ada di `core/90_all.lua`. Jangan
menganggap pemecahan modular selesai sampai tiap langkah pemecahan tetap
IDENTIK dengan file tersebut.

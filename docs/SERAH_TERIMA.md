# SERAH-TERIMA KONTEKS — Orvix The Forge v1

> File ini dibuat agar sesi baru di folder ini **tidak kehilangan riwayat**.
> Baca ini dulu sebelum menyentuh kode.
> Terakhir diperbarui: 2026-12-07

---

## 1. Apa proyek ini

Skrip auto-play Roblox "The Forge" dengan UI sendiri (Orvix), dijalankan lewat
executor **Madium**. Fungsinya: farm Asura untuk tiket, lalu masuk raid, retry
otomatis, dan siklus berulang tanpa pengawasan.

Sumber asli (satu file 6472 baris):
`E:\Project_Script\SCRIPT_V4.2\the_forge_v1.lua`

Repo loadstring yang dipakai di game:
`https://github.com/ceguq/the_forge_v1` (branch `main`)
URL mati/aktif: `raw.githubusercontent.com/ceguq/the_forge_v1/main/the_forge_v1.lua`

---

## 2. Struktur folder ini

```
orvix_the_forge_v1/
  main.lua              daftar --@include (URUTAN SANGAT PENTING)
  build.ps1             gabung modul -> the_forge_v1.lua ; -Verify ; -Backup
  the_forge_v1.lua      HASIL BUILD, ini yang di-push & di-loadstring
  core/ ui/ combat/ raid/ asura/ sell/   modul sumber
  docs/ backup/ tests/ tools/
```

**Kenapa digabung, bukan loadstring per file:** skrip memakai ratusan variabel
`local` yang saling bergantung (cfg, gui, win, raid, persist, logForge).
Kalau tiap file dimuat terpisah, masing-masing dapat lingkungan sendiri dan
`local` di satu file tidak terlihat di file lain. Menggabung teks menghasilkan
output identik dengan menjalankan seluruh skrip.

**Aturan include:** `main.lua` hanya berisi baris `--@include path/file.lua`.
Tidak boleh ada logika di sana.

**Verifikasi wajib:** `.\build.ps1 -Verify` harus mencetak `IDENTIK`.
Kalau tidak identik, jangan push.

---

## 3. Kondisi saat ini (PENTING)

**TAHAP 1 SELESAI (2026-12-07).** Skrip asli sudah disalin utuh sebagai satu
modul: `core/90_all.lua`, dan `main.lua` hanya berisi
`--@include core/90_all.lua`.

Bukti:
- Ukuran asli terukur: **7127 baris / 248.033 byte** (angka "6472 baris" di
  dokumen lama sudah usang).
- Encoding asli: UTF-8 tanpa BOM, line ending **LF saja** (0 CRLF).
- SHA256 asli = hasil build =
  `29B99F013FA9DE48CF39F8B0F61171B9E46636FAEF1EAF42A2D70817E681793D`.
- `.\build.ps1 -Verify -Against "E:\Project_Script\SCRIPT_V4.2\the_forge_v1.lua"`
  mencetak **IDENTIK** (7127 baris, 1 modul).
- `node check2.js` -> SYNTAX OK, `node checklocals.js` -> LOCALS OK,
  `node boot.js ... test204.lua` -> hasil sesuai harapan (diuji di mock).

Catatan: `core/00_guard.lua` lama **bukan** guard asli (ia memakai `os.time`,
8 detik, key `orvix_boot_guard`, tanpa force-boot dan tanpa `__OrvixUnload`).
File itu sudah dipindah ke `backup/legacy_00_guard.lua` agar tidak ikut build.
Guard yang benar ada di dalam `core/90_all.lua` (baris 32-58).

Langkah berikutnya yang benar:

1. Pecah `core/90_all.lua` bertahap per bagian (blok `-- ===== ... =====`),
   setiap langkah harus tetap IDENTIK. Kalau tidak identik, batalkan langkah itu.
2. Jangan mengubah logika saat memecah.

**Jangan memecah sambil mengubah logika.** Dua perubahan sekaligus membuat
penyebab bug tidak bisa dilacak.

---

## 4. Fakta game yang sudah terverifikasi

Jangan menebak ulang:

| Hal | Nilai |
|---|---|
| Place pulau | `74414241680540` |
| Place arena raid | `84980181568016` |
| Arena Asura | **place yang SAMA dengan pulau** (dibedakan dari bos hidup) |
| Remote serangan | `ToolActivated` -> `InvokeServer("Weapon", nil)` |
| Remote retry | `Vote` -> `InvokeServer("Retry")` (nilai balik `true` = sukses) |
| Remote teleport | `WaypointService.RF.RequestTeleport("Raids" / "Asura's Temple")` |
| Raid party | `CreateParty("Tower Of Hell")`, `SetTier(1..15)`, `Activate()` |
| Tombol keluar raid | `GoToIsland` |
| Tombol buka tas | tombol keyboard **T** (toggle) |
| Tab item di Stash | tab **All** (nama node `All`) |
| Stash | `PlayerGui.Menu > Frame > Frame > Menus > Stash` |
| Kapasitas tiket | 7 |
| Drop tiket Asura tier 4 | 3-4 per match |
| Cooldown Asura | reset tiap menit kelipatan 10 |

### Aturan penting dari game
- **Stash tidak ada di arena raid.** Tiket tidak bisa dibaca di sana.
- **Menu tertutup bukan berarti node hilang.** Node Stash tetap ada; harus
  diperiksa `Visible`/`Enabled`.
- **Tiket 0 tidak ditampilkan sama sekali.** Kalau Stash berisi item lain tapi
  tidak ada `RaidTicket`, artinya tiket = 0, bukan "gagal baca".
- **Slot item hanya dirender untuk tab yang dibuka.** Karena itu script
  menelusuri semua tab.
- **`ReplicaWrite` untuk `RaidTicket` adalah DELTA**, bukan total.
  Contoh nyata: `110, 10, "RaidTicket", 1` saat tiket 7 dipakai 1 -> jadi 6.
- **Wave 10 punya DUA bos**: Golem dan Asura's Incarnate. Keduanya musuh sah
  di arena raid, tetapi Asura harus diabaikan di arena Asura.

---

## 5. Bug yang pernah terjadi (jangan diulang)

1. **Klik Retry lewat VIM terbukti tidak sampai** — log menulis `-> true`
   padahal tidak ada `Vote` keluar. Solusi: pakai remote `Vote` langsung.
2. **`RaidRewards` selalu ada di PlayerGui** walau tersembunyi. Cek keberadaan
   saja membuat raid dianggap selesai 0 detik.
3. **`"asura"` ada di `RAID_KEYWORDS`** -> bos Asura dikejar mesin raid.
4. **Deteksi pulau pakai jarak ke portal** -> salah; pulau sendiri lebih jauh
   dari ambang. Sekarang pakai `asuraEntered` + bos hidup.
5. **Dua loop menekan T bersamaan** -> T itu toggle, tas tidak pernah terbuka.
   Solusi: penjaga `raid.stashBusy` + jeda 20 detik.
6. **`if n then` untuk angka** -> 0 dianggap gagal. Harus `n ~= nil`.
7. **`setSellInfo` dideklarasikan dua kali** -> closure menulis ke fungsi kosong.
8. **`REPLICA_QTY_KEYS` dideklarasikan setelah pemakainya** -> nil.
9. **`raid` dipakai UI sebelum dideklarasikan** -> error saat tombol diklik.

---

## 6. Harness uji

Lokasi: `C:\Users\ardhi\AppData\Local\Temp\kilo\luau-parse\`

```
node check2.js <file.lua>          cek sintaks
node checklocals.js                batas 200 local (harus LOCALS OK)
node boot.js <file.lua> <test>.lua jalankan uji dengan mock Roblox
```

`mock_roblox.lua` memalsukan game/workspace/Instance/signal. Catatan:
- `SendKeyEvent` dan `Fire(...)` sudah mendukung argumen.
- `getconnections` TIDAK ada; uji yang butuh sinyal harus di-stub.
- `AutomaticSize` tidak dihitung.
- Uji yang memanggil fungsi ber-`task.wait` harus dibungkus `mock.spawnTask`
  lalu `mock.pump(...)`.

Test yang ada: `test128` s/d `test204` (40+). Yang penting:
`test197` (buka tas), `test198` (menu tertutup), `test199` (wave 10 dua bos),
`test200` (dua pemanggil T), `test203` (tiket 0), `test204` (tab Ore vs All).

---

## 7. Alur kerja

- Push: `.\push.ps1 -Message "..."` (kredensial `ceguq` tersimpan).
- Log runtime: `%LOCALAPPDATA%\Madium\Workspace\forge_debug.log`
- `print()` dari Madium TIDAK masuk log Roblox. Pakai `logForge`.
- State: `forge_state.json` di folder yang sama.

---

## 8. Aturan kerja (dari AGENTS.md)

1. Tulis RENCANA bernomor sebelum mengedit.
2. Jangan ganti nama fungsi massal dengan regex.
3. Jangan potong/tempel berdasarkan nomor baris tanpa memeriksa hasil.
4. Jangan klaim "terverifikasi" untuk uji mock. Sebut apa adanya.
5. Setiap selesai edit: cek sintaks, cek locals, cek titik panggilan, regresi.

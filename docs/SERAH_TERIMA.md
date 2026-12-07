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

**TAHAP 1 + TAHAP 2 SELESAI (2026-12-07).** Skrip asli sudah dipecah menjadi
**29 modul** di `core/` dan `ui/`, dan hasil build tetap **byte-identik**
dengan sumber asli.

Bukti:
- Ukuran asli terukur: **7127 newline / 7128 elemen split-LF / 248.033 byte**
  (angka "6472 baris" di dokumen lama = baris non-kosong, bukan total baris).
- Encoding: UTF-8 tanpa BOM, line ending **LF saja** (0 CRLF).
- SHA256 asli = hasil build =
  `29B99F013FA9DE48CF39F8B0F61171B9E46636FAEF1EAF42A2D70817E681793D`.
- `.\build.ps1 -Verify -Against "E:\Project_Script\SCRIPT_V4.2\the_forge_v1.lua"`
  mencetak **IDENTIK** (7127 baris, 29 modul).
- Jumlah byte 29 modul = 248.033 (tepat sama dengan sumber).
- `check2.js` -> SYNTAX OK, `tools/checklocals.js` -> LOCALS OK,
  `boot.js ... test204.lua` -> sesuai harapan (diuji di mock, bukan di game).

Catatan penting saat memecah:
- Batas `-- ===== LOGIKA UTAMA =====` (dulu baris 1963) **bukan** batas modul
  yang sah: baris 1694 membuka `do` dan 2065 menutupnya. Potongan yang benar
  adalah sampai 2066, sehingga `ui/96_page_fill.lua` berisi 379 baris
  (termasuk `setPage`, monitor, dan `unload`).
- Blok sisa `LOGIKA UTAMA` (5028 baris) dipecah per sub-header `-- ----...----`
  menjadi `core/51` s/d `core/65`.
- `core/90_all.lua` sudah **dihapus** setelah modul terakhir diambil.

### Verifikasi independen (2026-12-07, oleh reviewer terpisah)

Diperiksa ulang tanpa memakai klaim pekerja:

| Cek | Hasil |
|---|---|
| SHA256 build vs sumber vs modul | sama, `29B99F01...793D` |
| Build ulang dari 29 modul | hash tetap sama (bisa direproduksi) |
| `build.ps1 -Verify -Against` | IDENTIK, 7127 baris, 29 modul |
| `check2.js` | SYNTAX OK |
| `tools/checklocals.js` | LOCALS OK, **114 local aktif** (batas 200) |
| Push ke GitHub | `main` = `cdbbdae`, SHA256 raw = `29B99F01...793D` |

Fakta lokal: 901 deklarasi `local` di seluruh file, tetapi hanya **114 yang
hidup bersamaan** di chunk utama. Sisanya register fungsi masing-masing.
Ini sebabnya memecah file 29 bagian **tidak** menurunkan angka 114: hasil
build tetap satu chunk. Yang menurunkan hanya `do..end` di `ui/96_page_fill`.

`tools/checklocals.js` menghitung local AKTIF (peak), bukan deklarasi.
Kalau angka ini mendekati 200 setelah penambahan fitur, itu peringatan
nyata. Cek exit code: 0 OK, 1 sintaks gagal, 2 lewat batas.

### Peta modul (urutan include = urutan eksekusi)

```
core/00_boot.lua          1-  79   services + penjaga re-entry + __OrvixUnload
core/10_conns.lua        80- 148   conns/track, palet, helper Instance
core/20_config.lua      149- 477   cfg, TIERS, persist, logForge, status
core/30_actions.lua     478- 586   setRaidMode, tabel ACTIONS
ui/40_logo.lua          587- 710   LOGO_FILE/base64 + decode
ui/41_logo_tail.lua     711- 746   monogram, brandMark
ui/50_shell.lua         747- 879   window shell (gui, win, viewport)
ui/60_drag.lua          880- 985   drag/resize, setOpen
ui/70_icons.lua         986-1066   ikon menu dari Frame
ui/80_nav.lua          1067-1149   navigasi sidebar
ui/90_page.lua         1150-1261   pages, rowBase, toggleRow
ui/95_components.lua   1262-1687   cardBox, slider, select, runAction
ui/96_page_fill.lua    1688-2066   isi 5 halaman + monitor + setPage + unload
core/51_arena_core.lua 2067-2718   mesin arena (hover, ayunan, tool)
core/52_arena_portal.lua 2719-3306 rute portal + masuk arena
core/53_arena_cycle.lua 3307-3437  fullCycle
core/54_raid_setup.lua 3438-3643   tabel raid, remote, starting
core/55_raid_route.lua 3644-3987   rute masuk raid, deteksi arena
core/56_raid_gui.lua   3988-4233   cari tombol GUI raid, klik terverifikasi
core/57_raid_isle.lua  4234-4269   kembali ke pulau (GoToIsland)
core/58_ticket_stash.lua 4270-4313 baca tiket dari Stash
core/59_ticket_open.lua 4314-5140  buka tas otomatis, scan semua tab
core/60_ticket_replica.lua 5141-5445 ReplicaWrite + parser
core/61_ticket_poll.lua 5446-5503  pengecekan tiket berkala
core/62_retry.lua      5504-5816   penanda sukses retry, hitungan retry
core/63_mob_scan.lua   5817-6073   scan mob raid, hitung mob
core/64_raid_step.lua  6074-6748   raid.step + state machine raid
core/65_asura_farm.lua 6749-6990   farm Asura untuk auto raid
core/99_start.lua      6991-7127   wiring akhir + start
```

### Alat bantu baru

- `tools/split.ps1` - memecah SATU blok dari ekor `90_all.lua` + rollback
  otomatis bila verifikasi gagal (dipakai 29x, semua lolos).
- `tools/checklocals.js` - cek LOCALS pada file HASIL BUILD (versi harness
  `checklocals.js` meng-hardcode path `SCRIPT_V4.2`, sehingga tidak menguji
  hasil build kita).

**Jangan mengubah logika saat memecah.** Dua perubahan sekaligus membuat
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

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
**29 modul** di `core/` dan `ui/`. Saat pemecahan, hasil build terbukti
**byte-identik** dengan sumber asli. Setelah itu ada **satu perbaikan bug yang
disengaja** (lihat bagian 3b), jadi build sekarang berbeda dari sumber hanya
pada hunk perbaikan itu.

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
| SHA256 build vs sumber vs modul | saat Tahap 2 selesai: sama, `29B99F01...793D` |
| Build ulang dari 29 modul | hash tetap sama (bisa direproduksi) |
| `build.ps1 -Verify -Against` | saat Tahap 2 selesai: IDENTIK, 7127 baris, 29 modul |
| `check2.js` | SYNTAX OK |
| `tools/checklocals.js` | LOCALS OK, **192 local aktif** (batas 200) |
| Push ke GitHub | `main` = `cdbbdae`, SHA256 raw = `29B99F01...793D` |

Catatan koreksi: laporan reviewer sebelumnya menulis "114 local aktif". Itu
salah hitung karena `LocalFunctionStatement` (88 buah) tidak dihitung. Peak
sebenarnya **192**, baik untuk file asli maupun build. Sudah diperbaiki di
`tools/checklocals.js`.

Fakta lokal: jumlah deklarasi `local` jauh lebih besar daripada yang hidup
bersamaan. Yang menentukan batas Luau adalah **peak register di chunk utama**
(192). Memecah file 29 bagian **tidak** menurunkan angka itu, karena hasil
build tetap satu chunk. Yang menurunkan hanya `do..end` di `ui/96_page_fill`.

Kalau angka ini mendekati 200 setelah penambahan fitur, itu peringatan nyata.
Cek exit code: 0 OK, 1 sintaks gagal, 2 lewat batas.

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

## 3b. Penyimpangan yang DISENGAJA (2026-12-07, setelah Tahap 2)

Mulai titik ini hasil build **TIDAK lagi** byte-identik dengan
`SCRIPT_V4.2\the_forge_v1.lua`. Verifikasi berubah:

```
node tools/checklocals.js the_forge_v1.lua   # SYNTAX + LOCALS (peak 192/200)
node boot.js the_forge_v1.lua <test>.lua      # uji mock
git diff --no-index SCRIPT_V4.2\... the_forge_v1.lua   # periksa hunk
```

### Bug yang diperbaiki: Auto Raid berhenti di "menunggu tiket terbaca"

Gejala (forge_debug.log 20:56:07): `Diag Stash (Stash tersembunyi)` lalu
`Auto Raid: menunggu tiket terbaca (buka Stash)` berulang tanpa akhir.

Sebab: di working tree `SCRIPT_V4.2` (belum di-commit) pemanggil
`raid.openStashForTicket()` dihapus dari loop pembaca tiket, sementara komentar
mengklaim tas dibuka di dua titik lain. Faktanya **tidak ada** titik yang
membukanya:

- gerbang Auto Raid hanya `if tiket == nil then tiket = raid.tiket end`
- `raid.waitTicketGain` hanya memanggil `raid.refreshTicket()`
- `refreshTicket` di pulau mengembalikan `nil` bila Stash tidak terlihat

Karena tidak ada yang menekan T, `raid.tiket` tetap `nil` selamanya.
Dibuktikan dengan tes: file asli menghasilkan **0 tekanan T** pada
`test207.lua`, build sekarang 2 tekanan dalam 37 dtk virtual.

### Perbaikan (Opsi C: dua titik buka)

1. **Gerbang Auto Raid** (`core/64_raid_step.lua`): bila tiket `nil`, di pulau,
   `not raid.stashBusy`, dan belum mencoba dalam 20 dtk → `openStashForTicket()`.
2. **Sesudah Asura mati** (`core/65_asura_farm.lua` `waitTicketGain`): sekali
   per pemanggilan bila hasil pertama `nil` dan di pulau.
3. Teks log diperbaiki agar tidak lagi menyuruh pemain membuka tas manual.

### Jebakan yang wajib diingat

`os.clock()` di banyak executor (dan di mock) mulai dari **0**. Menandai
"belum pernah" dengan `0` membuat throttle 20 dtk memblokir percobaan
pertama. Penandanya harus `nil`:

```lua
raid.lastGateOpenAt = nil
...
and (raid.lastGateOpenAt == nil or os.clock() - raid.lastGateOpenAt >= 20)
```

Tes regresi baru: `test205.lua` (gerbang membuka tas sendiri) dan
`test207.lua` (throttle: maksimal ~2 tekanan T per 37 dtk, bukan tiap 3 dtk).

### Catatan alat

`tools/checklocals.js` sempat salah hitung: AST Luau memakai tipe
`LocalFunctionStatement`, dan skrip hanya menghitung `LocalStatement`,
sehingga 88 `local function` diabaikan dan dilaporkan "114 local aktif"
padahal peak sebenarnya **192**. Sudah diperbaiki; sekarang melaporkan 192
untuk file asli maupun build.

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

---

## 9. Perubahan logika: Mesin Sell (core/66_sell.lua)

Ditambahkan **setelah** Tahap 2, jadi build **berbeda** dari
`SCRIPT_V4.2/the_forge_v1.lua` (diharapkan).

Ringkas:
- Modul baru `core/66_sell.lua` di-include sebelum `core/99_start.lua`.
- `core/20_config.lua`: `SELL_CATEGORIES = {"Ore","Essence","Quest","Rune"}`,
  deklarasi maju `local sell`, dan field cfg baru
  `sellKatalog/sellPick/sellDBFile/sellCoord`.
- `ui/95_components.lua`: komponen baru `checkListRow` (daftar centang) dan `tabRow` (deret tab horizontal, tanpa dropdown).
- `ui/96_page_fill.lua`: halaman Sell memakai 4 tab kategori horizontal tepat di bawah baris Database + checklist + tombol `JUAL NON-FAVORIT` dan `JUAL PILIHAN`
  PINDAI KATALOG / PILIH SEMUA / KOSONGKAN / JUAL PILIHAN / DIAG.
- Batas local: 197/200 (build lolos `tools/checklocals.js`).

Fakta game yang dipakai (diverifikasi di client):
- Kategori **TAS berbeda** dari **PANEL JUAL**: Essence 9 vs 14,
  Quest 16 vs 1, Consumable 19 vs 0 (tidak bisa dijual). Katalog karena
  itu dipindai dari panel jual, bukan dari Stash.
- Dialog NPC: `PlayerGui.DialogueUI.ResponseBillboard.List.<frame>.Button`,
  buka = `Yes.`, konfirmasi = `Deal.`, batal = `Goodbye.`
- Panel: `PlayerGui.Sell.MiscSell`; item di
  `Frame.LeftMain.Background.TemplateParent`; pilih = `.Main.Select`;
  penanda = `.Main.SellPick.Visible`.
- Teleport CFrame langsung dari pulau lain **ditolak server**. Yang bekerja:
  `WaypointService.RF.RequestTeleport(waypoint terdekat)` -> tunggu tiba ->
  lompat pendek ke koordinat NPC.
- Prompt hanya aktif dalam `MaxActivationDistance` (~10.5), sedangkan
  koordinat NPC bisa menyisakan ~13 studs; pemain digeser ke ~6 studs.

Database: `orvix_sell_db.json` (katalog + pilihan + koordinat), dibaca saat
script dimuat sehingga daftar item bisa dibuka **tanpa ke NPC**.

Dua mode jual (`sell.jualNonFavorit` / `sell.jual`):
1. **JUAL NON-FAVORIT** - membaca tiap kartu, melewati yang dibintangi,
   lalu memilih sisanya. Bukti uji: 131 dipilih, 98 favorit dilewati,
   0 favorit ikut terpilih (jumlah = 229 total).
2. **JUAL PILIHAN** - hanya item yang dicentang/di-DB.

Favorit di panel: bintang `Main.SellFav`, EMAS = favorit
(`ImageColor3` ~ 1, 0.76, 0.28), ABU = bukan. Modul game sendiri juga
mengecualikan favorit dari "Select matching" dan membuangnya dari Basket.
---

## 10. Auto Sell (core/66_sell.lua)

Saklar induk: toggle **Sell**. Auto hanya berjalan bila `cfg.sellEnabled = true`.
Tampilan halaman Sell (urutan baris):
1. Toggle `Sell`
2. Baris `Database`
3. Judul `KATEGORI ITEM` + 4 tab (Ore/Essence/Quest/Rune)
4. Judul `AUTO SELL SAAT` + 4 tab (Off/Habis Raid/Interval/Tas Penuh)
5. Judul `INTERVAL` + 4 tab (5/10/30/60 mnt) - HANYA tampil saat mode Interval
6. Checklist item
7. Tombol aksi

Pemicu dipilih lewat 4 tab di halaman Sell:

| Tab | Arti |
|---|---|
| Off | auto mati |
| Sebelum Raid | tepat sebelum masuk portal raid (jual dulu, baru teleport) |
| Interval | tiap 5/10/30/60 menit |
| Tas Penuh | kapasitas Stash >= 98% atau label FULL |

Semua mode mengeksekusi `sell.jualNonFavorit()` (item berbintang emas dilewati).

Deteksi:
- **Sebelum Raid**: `raid.gotoCheckpoint()` memanggil `sell.praRaid()`
  SEBELUM `RequestTeleport("Raids")`. Dibatasi sekali per 60 detik.
  (Dulu memakai "kembali dari raid" lewat status mode di state file,
  tetapi state itu juga ditulis saat mengubah tier/target tiket sehingga
  auto sell terpicu salah. Deteksi itu sudah dihapus.)
- **Interval**: `os.time() - cfg.sellLastAt >= cfg.sellInterval`.
  Saat interval baru dipilih (`lastAt == 0`), mulai hitung dari sekarang.
- **Tas penuh**: `Menu.Stash.Counter.Count` ("787 / 1,400") + `Counter.Label.Visible`.

Pengaman:
- Tidak pernah jalan di place arena (`cfg.raidPlaceId`).
- Tidak jalan bila panel/dialog sedang terbuka atau proses jual lain aktif
  (`sell._busy`).
- Loop 5 detik, mulai 8 detik setelah script dimuat.
- Pengaturan auto disimpan di `orvix_sell_db.json` bagian `auto`.
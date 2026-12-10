-- ===== KONFIGURASI RUNTIME =====
-- Nilai awal harus sama dengan default kontrol di halaman Combat, karena
-- set() memanggil ACTIONS saat UI dibangun.
local cfg = {
	scanRadius = 200,
	tier = 4,
	-- Dodge: menjauh saat HP karakter rendah.
	dodge = false,
	dodgeHp = 25,      -- persen HP karakter
	dodgeDist = 40,    -- studs menjauh
	-- Anti fall: angkat karakter bila jatuh melewati batas.
	antiFall = true,
	fallLimit = 100,   -- Y di bawah -nilai ini dianggap jatuh
	fallLift = 50,     -- Y tujuan setelah diangkat
	-- Melayang menghampiri bos (bukan teleport instan).
	glide = true,
	glideHeight = 10,
	glideSpeed = 35,
	engageRange = 14,
	faceDown = true,
	-- Senjata & ayunan otomatis.
	autoWeapon = true,
	-- Nyalakan mesin otomatis berdasarkan PLACE, bukan sembarang tempat.
	-- Place 84980181568016 = arena raid. Di pulau utama tidak dinyalakan
	-- apa pun, supaya tidak salah tempat.
	autoResume = true,
	-- Place ID arena raid (dari log Roblox).
	raidPlaceId = "84980181568016",
	-- Antrekan ulang script setiap teleport (queue_on_teleport).
	-- Bila OFF, kamu harus menjalankan script manual setelah pindah place.
	rejoinOnTeleport = true,
	autoSwing = true,
	swingDelay = 0.35,
	-- Raid: hanya UI untuk sekarang, belum ada logika.
	raid = false,
	raidTier = 1,
	raidRetry = false,
	-- Mode raid. false = Raid Biasa (scan/bunuh/retry saja),
	-- true = Auto Raid (siklus tiket + farm Asura + masuk arena).
	-- UI belum memakai ini; mesin menyusul.
	autoRaid = false,
	-- Target tiket untuk Auto Raid.
	targetTiket = 7,
	-- RIWAYAT TIKET LINTAS PLACE
	--
	-- Stash hanya bisa dibaca di pulau utama. Begitu masuk arena raid,
	-- menu inventory tidak tersedia sehingga tiket tidak bisa dipindai.
	--
	-- Karena itu angka terakhir yang terbaca SAH di pulau dibawa masuk:
	--   tiketIsland : jumlah tiket saat terakhir terbaca di pulau
	--   tiketUsed   : berapa kali tiket terpakai sejak pembacaan itu
	--
	-- Nilai "sekarang" di arena = tiketIsland - tiketUsed. Tidak ada
	-- pemindaian Stash di arena; pengurangan dilakukan dari kejadian yang
	-- benar-benar memakai tiket (Activate sukses dan retry diterima).
	--
	-- Disimpan ke state karena teleport memuat ulang script.
	tiketIsland = nil,
	tiketUsed = 0,
	tiketIslandAt = 0,
	-- Umur riwayat (os.time saat terbaca sah). Dipakai untuk mencegah
	-- script memakai angka lama terus-menerus: riwayat yang terlalu tua
	-- dianggap tidak layak, sehingga Auto Raid tidak "stuck" di nilai
	-- tiket dari putaran sebelumnya.
	tiketAt = 0,
	-- Jeda sebelum entry ulang setelah mati atau setelah menang wave 10.
	--
	-- Jeda sebelum menekan retry, dihitung sejak layar hasil MUNCUL.
	--
	-- Di game, layar hasil menampilkan reward satu per satu dengan jeda.
	-- Bila retry ditekan terlalu cepat, layar langsung tertutup dan item
	-- yang belum tampil bisa hilang. Karena itu kita beri waktu agar
	-- animasi reward selesai dulu.
	--
	-- Ini jeda minimum; kalau tombol Retry belum bisa ditekan pada detik
	-- itu, script menunggu sampai tombolnya siap.
	retryDelay = 8,
	-- Batas total waktu mencoba entry setelah layar muncul (detik).
	retryWindow = 25,

	-- ---------- SELL ----------
	-- Mesin penjualan: core/66_sell.lua
	sellEnabled = false,
	-- Indeks kategori aktif (SELL_CATEGORIES).
	sellCategory = 1,
	-- Nama rune lama (tetap ada agar ACTIONS lama tidak error).
	sellRune = "",
	sellRunes = {},
	-- Katalog hasil pindai panel jual: [kategori] = {{id=, name=, qty=}, ...}
	sellKatalog = {},
	-- Pilihan tersimpan: [kategori] = { [idItem] = true }
	sellPick = {},
	-- Berkas database (katalog + pilihan + koordinat + pengaturan auto).
	sellDBFile = "orvix_sell_db.json",
	-- Auto sell. Hanya berjalan bila sellEnabled = true.
	-- off | raid | interval | full
	sellAuto = "off",
	sellInterval = 600,      -- detik (mode interval)
	sellLastAt = 0,          -- cap waktu terakhir (interval)
	sellLastReturn = "",     -- penanda balik raid terakhir
	sellLastPlace = "",      -- PlaceId terakhir (deteksi balik dari arena)
	sellFullPct = 98,        -- persen kapasitas tas (mode full)
	sellFullCooldown = 120,  -- detik jeda antar percobaan (mode full)
	sellFullAt = 0,
	-- Koordinat NPC penjual (Greedy Cey).
	sellCoord = Vector3.new(-65.41, 21.59, -447.23),
}

-- Pilihan tier Asura di gate. UI menampilkan nomor, engine memakai angkanya.
local TIERS = {"Tier 1", "Tier 2", "Tier 3", "Tier 4"}

-- Pilihan tier Raid 1..15. Belum ada logika: isinya hanya UI.
local RAID_TIERS = {}
for i = 1, 15 do RAID_TIERS[i] = "Tier " .. i end

-- Deklarasi maju: ACTIONS dibuat sebelum mesin arena didefinisikan.
local arenaStart, arenaStop
local raidStart, raidStop
local setStatusText = function() end
local setStateText = function() end
local setKillText = function() end
local setLogText = function() end
local setModeText = function() end
local setTiketText = function() end
-- Sell: kategori & penerap visibilitas baris rune. Dideklarasikan maju
-- karena ACTIONS (dibuat sebelum UI) memanggilnya.
-- Kategori mengikuti tab panel jual game (bukan tab Stash: klasifikasinya
-- BERBEDA -- sudah dibuktikan; Consumable tidak bisa dijual).
local SELL_CATEGORIES = {"Ore", "Essence", "Quest", "Rune"}
local applySellCategory = function() end
-- Deklarasi maju mesin penjualan (core/66_sell.lua). UI Sell dibuat lebih
-- dulu, tetapi hanya memanggil fungsi ini saat tombol diklik.
local sell = nil
-- Tabel `raid` didefinisikan jauh di bawah (mesin raid), sedangkan tombol
-- Sell di halaman Combat sudah membutuhkannya saat diklik. Tanpa
-- deklarasi maju ini, callback melihat `raid` sebagai nil:
--   attempt to index a nil value (global 'raid')
local raid = nil
local asuraToggleRef
local raidToggleRef
local setStatus = function() end
local logForge = function() end
local setPage = function() end

-- ------------------------------------------------------------
-- REJOIN & STATE PERSISTEN
-- ------------------------------------------------------------
-- The Forge memakai beberapa place: pulau utama, arena raid, pulau guild.
-- Setiap pindah place, SEMUA script di executor mati. Agar UI dan mesin
-- muncul lagi sendiri, state disimpan ke file lalu script diantrekan
-- untuk dijalankan ulang lewat queue_on_teleport.
--
-- Velocity mendukung writefile, readfile, isfile, delfile,
-- queue_on_teleport, queueonteleport, request (sudah diverifikasi).
--
-- SYARAT: isi `url` dengan URL tempat script ini di-host.
-- Tanpa URL, rejoin tidak bisa jalan karena sesi baru tidak punya
-- sumber kode untuk dijalankan.
local persist = {
	-- URL ini dipakai queue_on_teleport untuk memuat ulang skrip di place
	-- berikutnya (pulau -> arena raid -> pulau). WAJIB menunjuk repo yang
	-- berisi versi skrip yang sedang dipakai.
	--
	-- BUG yang pernah terjadi: URL menunjuk repo LAMA
	-- (ceguq/the_forge_v1) yang isinya masih versi sebelum perbaikan.
	-- Akibatnya di arena raid yang termuat versi lama: tas dibuka di
	-- tengah tarung, dan Auto Raid berhenti di "menunggu tiket terbaca".
	-- Tampak seperti "skrip tidak mau load otomatis" padahal sebenarnya
	-- yang dimuat versi yang salah.
	url = "https://raw.githubusercontent.com/ceguq/ORVIX_THE_FORGE_V1.0/main/the_forge_v1.lua",
	file = "forge_state.json",
	-- Penanda sesi: satu nilai unik per kali script dimuat. Dipakai agar
	-- auto-resume tidak menyalakan ulang mode yang baru saja dinyalakan
	-- oleh sesi INI (penyebab Raid menyala sendiri setelah OFF).
	session = tostring(os.time()) .. "-" .. tostring(math.random(100000, 999999)),
}

function persist.available()
	local w = genv.writefile or _G.writefile
	local r = genv.readfile or _G.readfile
	return type(w) == "function" and type(r) == "function"
end

-- Simpan mode aktif + pengaturan penting. Format sederhana key=value
-- agar tidak butuh parser JSON.
function persist.save(mode)
	if not persist.available() then return false end
	local w = genv.writefile or _G.writefile

	local body = table.concat({
		"mode=" .. tostring(mode or "off"),
		"session=" .. tostring(persist.session),
		"tier=" .. tostring(cfg.tier or 4),
		"raidTier=" .. tostring(cfg.raidTier or 1),
		"autoRaid=" .. tostring(cfg.autoRaid and "true" or "false"),
		"targetTiket=" .. tostring(cfg.targetTiket or 7),
		"tiketIsland=" .. tostring(cfg.tiketIsland or ""),
		"tiketUsed=" .. tostring(cfg.tiketUsed or 0),
		"tiketAt=" .. tostring(cfg.tiketAt or 0),
		"raidRetry=" .. tostring(cfg.raidRetry and "true" or "false"),
		"retryDelay=" .. tostring(cfg.retryDelay or 10),
		"rejoinOnTeleport=" .. tostring(cfg.rejoinOnTeleport and "true" or "false"),
		"height=" .. tostring(cfg.glideHeight or 10),
		"speed=" .. tostring(cfg.glideSpeed or 35),
		"scan=" .. tostring(cfg.scanRadius or 200),
		"place=" .. tostring(game.PlaceId),
		"time=" .. tostring(os.time()),
	}, "\n")

	local ok = pcall(w, persist.file, body)
	return ok
end

function persist.read()
	if not persist.available() then return nil end
	local r = genv.readfile or _G.readfile
	local ok, data = pcall(r, persist.file)
	if not ok or type(data) ~= "string" then return nil end

	local out = {}
	for key, value in string.gmatch(data, "([%w_]+)=([^\n]*)") do
		out[key] = value
	end
	return out
end

function persist.clear()
	local d = genv.delfile or _G.delfile
	if type(d) == "function" then pcall(d, persist.file) end
end

-- Pulihkan pengaturan dari file state.
--
-- HARUS didefinisikan lebih awal (sebelum UI dibangun), karena kontrol
-- panel memakai nilai cfg sebagai nilai awal. Dulu fungsi ini baru
-- didefinisikan di akhir file sehingga pemulihan terjadi SETELAH panel
-- jadi lereng curam perlu ditangani khusus (lihat penanganan di bawah).
-- seolah hilang setelah teleport.
function persist.restoreSettings(st)
	if not st then return end
	if tonumber(st.tier) then cfg.tier = tonumber(st.tier) end
	if tonumber(st.raidTier) then cfg.raidTier = tonumber(st.raidTier) end
	if st.autoRaid == "true" then cfg.autoRaid = true end
	if st.autoRaid == "false" then cfg.autoRaid = false end
	if tonumber(st.targetTiket) then cfg.targetTiket = tonumber(st.targetTiket) end
	if tonumber(st.tiketIsland) then cfg.tiketIsland = tonumber(st.tiketIsland) end
	if tonumber(st.tiketUsed) then cfg.tiketUsed = tonumber(st.tiketUsed) end
	if tonumber(st.tiketAt) then cfg.tiketAt = tonumber(st.tiketAt) end
	if tonumber(st.height) then cfg.glideHeight = tonumber(st.height) end
	if tonumber(st.speed) then cfg.glideSpeed = tonumber(st.speed) end
	if tonumber(st.scan) then cfg.scanRadius = tonumber(st.scan) end
	if st.raidRetry == "true" then cfg.raidRetry = true end
	if tonumber(st.retryDelay) then cfg.retryDelay = tonumber(st.retryDelay) end
	if st.rejoinOnTeleport == "false" then cfg.rejoinOnTeleport = false end
end

-- Pulihkan pengaturan SEKARANG, sebelum UI dibangun.
-- Kalau ditunda sampai akhir file, panel sudah terlanjur memakai default.
pcall(function()
	local saved = persist.read()
	if saved then persist.restoreSettings(saved) end
end)

-- Antrekan pemanggilan ulang script. Hanya berlaku bila url diisi.
--
-- PENTING: setiap place hanya boleh memasang antrean SEKALI.
-- Tanpa penjagaan ini, executor menjalankan antrean, script dimuat ulang,
-- memasang antrean lagi -> rekursi tak terbatas -> server memutus
-- koneksi (Error Code 256).
function persist.queueRejoin(force)
	-- Tombol ON/OFF di Setting. Bila dimatikan, script TIDAK diantrekan
	-- untuk dijalankan ulang setelah teleport.
	if not cfg.rejoinOnTeleport then
		return false
	end

	if persist.url == "" then
		return false
	end

	local placeId = tostring(game.PlaceId)
	genv.__forgeQueued = genv.__forgeQueued or {}
	if genv.__forgeQueued[placeId] and not force then
		return false
	end

	local fn = genv.queue_on_teleport or _G.queue_on_teleport
		or genv.queueonteleport or _G.queueonteleport
	if type(fn) ~= "function" then
		return false
	end

	local payload = string.format(
		"pcall(function() loadstring(game:HttpGet(%q))() end)", persist.url)

	local ok = pcall(fn, payload)
	if ok then
		genv.__forgeQueued[placeId] = os.clock()
	end
	return ok
end

-- Catatan boot lintas place: ditulis setiap kali script dimuat, apa pun
-- modenya. Berguna untuk membuktikan apakah queue_on_teleport benar-benar
-- menjalankan script di place baru, dan untuk melihat place mana yang
-- dikunjungi.
function persist.logBoot()
	if not persist.available() then return end
	local w = genv.writefile or _G.writefile
	local r = genv.readfile or _G.readfile
	local f = genv.isfile or _G.isfile

	local body = ""
	if type(f) == "function" then
		local ok, exists = pcall(f, "forge_boot.log")
		if ok and exists then
			local okr, prev = pcall(r, "forge_boot.log")
			if okr and type(prev) == "string" then body = prev end
		end
	end

	-- Simpan maksimal 40 baris terakhir agar file tidak membengkak.
	local lines = {}
	for line in string.gmatch(body, "[^\n]+") do lines[#lines + 1] = line end
	while #lines >= 40 do table.remove(lines, 1) end

	lines[#lines + 1] = string.format("%s  boot  place=%s  mode=%s",
		os.date("%Y-%m-%d %H:%M:%S"), tostring(game.PlaceId),
		tostring((persist.read() or {}).mode))

	pcall(w, "forge_boot.log", table.concat(lines, "\n"))
end

-- Tulis satu baris ke forge_debug.log.
--
-- Kenapa perlu: print() dari Madium tidak masuk ke file log Roblox,
-- sehingga kejadian di dalam game sulit diperiksa. File ini bisa dibaca
-- langsung dari folder Workspace executor.
--
-- PENTING - kenapa di-buffer:
-- Versi sebelumnya membaca seluruh file + menulis ulang SETIAP panggilan.
-- `writefile` di executor bersifat sinkron dan menahan thread Roblox.
--
-- Bukti nyata dari forge_debug.log pemain: 26 baris per menit, termasuk
-- 64 baris "Raid target" dalam satu sesi raid. Itu 26 kali baca+tulis
-- file penuh per menit SELAMA bertarung, tepat saat CPU paling dibutuhkan.
--
-- Sekarang baris dikumpulkan di memori dan baru ditulis bila:
--   * sudah lewat DEBUG_FLUSH_INTERVAL detik, atau
--   * ada kejadian penting (kejadian penting tetap memaksa tulis segera
--     supaya log tidak hilang saat Roblox menutup mendadak).
--
-- Isi log TIDAK berubah, hanya kapan ia menyentuh disk.
--
-- CATATAN REGISTER: seluruh state buffer disimpan sebagai medan tabel
-- `persist`, BUKAN local baru. Chunk utama sudah memakai 192 local aktif
-- dari batas 200; menambah 5 local di sini pernah mendorongnya ke 200
-- (mentok) dan berisiko "too many local variables" pada perubahan
-- berikutnya. Medan tabel tidak menempati register chunk.
persist.debugFile = "forge_debug.log"
persist.debugMaxLines = 120
persist.debugFlushInterval = 5 -- detik
persist.debugBuf = nil         -- daftar baris yang belum ditulis
persist.debugLastFlush = 0     -- os.clock() saat terakhir menulis
persist.debugDirty = false

local function debugLoad()
	if persist.debugBuf then return persist.debugBuf end
	local r = genv.readfile or _G.readfile
	local f = genv.isfile or _G.isfile

	local body = ""
	if type(r) == "function" and type(f) == "function" then
		local ok, exists = pcall(f, persist.debugFile)
		if ok and exists then
			local okr, prev = pcall(r, persist.debugFile)
			if okr and type(prev) == "string" then body = prev end
		end
	end

	local lines = {}
	for line in string.gmatch(body, "[^\n]+") do lines[#lines + 1] = line end
	persist.debugBuf = lines
	return persist.debugBuf
end

local function debugFlush(force)
	local w = genv.writefile or _G.writefile
	if type(w) ~= "function" then return end

	local now = os.clock()
	if not force and now - persist.debugLastFlush < persist.debugFlushInterval then return end
	if not persist.debugDirty and not force then return end
	if not persist.debugBuf then return end

	-- Potong dari depan sebelum menulis, bukan satu-satu dengan
	-- table.remove (yang menggeser seluruh isi tabel tiap baris).
	local n = #persist.debugBuf
	if n > persist.debugMaxLines then
		local kept = {}
		for i = n - persist.debugMaxLines + 1, n do kept[#kept + 1] = persist.debugBuf[i] end
		persist.debugBuf = kept
	end

	local payload = table.concat(persist.debugBuf, "\n")
	if pcall(w, persist.debugFile, payload) then
		persist.debugLastFlush = now
		persist.debugDirty = false
	end
end

-- Dipanggil saat unload / sebelum Roblox menutup, supaya baris terakhir
-- yang masih di memori tidak hilang.
function persist.debugFlush()
	pcall(debugFlush, true)
end

function persist.debug(msg)
	if not persist.available() then return end

	local buf = debugLoad()
	buf[#buf + 1] = string.format("%s  %s", os.date("%H:%M:%S"), tostring(msg))
	persist.debugDirty = true

	-- Kejadian penting langsung ditulis: kalau Roblox menutup mendadak,
	-- baris terakhir tetap ada di file.
	if persist.isImportant(msg) then
		pcall(debugFlush, true)
	else
		pcall(debugFlush, false)
	end
end

-- Baris yang menandai perubahan keadaan besar. Ini yang paling sering
-- dibutuhkan saat memeriksa crash, jadi tidak boleh tertinggal di memori.
function persist.isImportant(msg)
	if type(msg) ~= "string" then return false end
	for _, key in ipairs({
		"STOP", "error", "Error", "GAGAL", "gagal",
		"Boss defeated", "Boss terdeteksi", "Cooldown",
		"Raid dimulai", "Raid dihentikan", "Raid selesai",
		"Tiket berubah", "TIDAK TERBACA", "Tas:",
		"Boot ganda", "listener terpasang", "tidak ditemukan",
	}) do
		if string.find(msg, key, 1, true) then return true end
	end
	return false
end


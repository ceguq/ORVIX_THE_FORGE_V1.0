-- ============================================================
-- RAID ENGINE
-- ------------------------------------------------------------
-- Alur yang diminta:
--   1. Di arena raid, pindai mob terdekat.
--   2. Terbang menghampiri, lalu serang saat sudah dekat.
--   3. Mob habis -> berhenti menyerang, turun dan BERDIRI DI TANAH.
--   4. Standby 3 detik, lalu pindai lagi.
--   5. Ulangi sampai wave 10.
--   6. Karakter mati -> berhenti menyerang, berhenti melayang,
--      kembali ke mode standby (tidak memaksa serang).
--
-- Berbeda dari v2: di sini wave dihitung dari SIKLUS MOB HABIS,
-- bukan dibaca dari UI/atribut game. Satu siklus "mob habis -> jeda 3 dtk"
-- menaikkan wave satu langkah.
-- ============================================================

local RAID_KEYWORDS = {
	"zombie", "delver", "bomber", "skeleton", "deathaxe", "rogue", "elite",
	"blight", "reaper", "slime", "blazing", "crystal", "diamond", "prismarine",
	"orc", "yeti", "cthulhu", "chuthlu", "golem", "demonic", "mountain",
	"ape", "panda", "oni", "hellbringer", "abyssal", "watcher",
}

-- "asura" SENGAJA TIDAK ADA di daftar di atas.
--
-- Bukti bug nyata (forge_debug.log):
--   00:20:59  Transisi fase 2: MaxHealth 200000 -> 400000
--   00:21:10  Auto Raid: tiket 7 >= 7, berangkat
--   00:21:10  Raid: mob terlihat, lewati rute masuk
--   00:21:13  Raid target: Asura's Incarnate54
--
-- Karakter masih di arena Asura; karena "asura" ada di daftar kata kunci,
-- BOS ASURA dianggap mob raid. Rute masuk raid dilewati, farm Asura
-- dimatikan di tengah fase 2, dan mesin raid malah menyerang bos Asura.
-- Akibatnya Asura tidak pernah mati dan tiket tidak bertambah.
--
-- Nama mob raid yang benar-benar terlihat di log pemain: Zombie, Brute,
-- EliteZombie, Delver, Blazing Slime, Axe Skeleton, Blight Pyromancer,
-- Reaper, Diamond Spider, Crystal Golem, Elite Orc, Skeleton Pirate, Yeti,
-- Prismarine Spider, Demonic Queen Spider, Spirit Golem, Brute/Pale Oni,
-- Hellbringer, Samurai Ape, Monk Panda. Tidak ada "asura".

-- `raid` sudah dideklarasikan maju di atas (dekat ACTIONS) agar tombol UI
-- bisa memakainya. Di sini hanya mengisi tabel itu.
raid = {
	scanInterval = 0.4,
	tolerance = 15,
	maxHeightDiff = 2000,
	landDist = 6,
	tick = 1 / 30,

	-- Auto retry. Dipicu oleh LAYAR HASIL (RaidRewards), bukan wave.
	retryTryAt = 0,      -- kapan Retry dicoba
	retryDeadline = 0,   -- batas menunggu respons Retry
	retryPending = false,
	retryPhase = "idle", -- idle | voting | done
	retryCooldownAt = 0,
	retryWindowEnd = 0,
	retryClicked = false,
	retrySentAt = 0,
	running = false,
	token = 0,
	target = nil,
	attacking = false,
	lastSearchAt = 0,
	alignPos = nil,
	alignOri = nil,
	attach = nil,
	noclipConn = nil,
	charsCache = nil,

	-- ---------- RUTE MASUK RAID ----------
	-- Dari raid/ALUR_MASUK_RAID.md (sudah diuji dan berhasil).
	--
	-- Karakter dipindahkan ke checkpoint dulu, baru ke portal, baru
	-- CreateParty/SetTier/Activate. Dipakai saat kamu menyalakan Raid
	-- dari pulau utama, bukan saat sudah berada di arena.
	checkpointName = "Raids",
	activity = "Tower Of Hell",
	-- Place pulau utama. Dipakai Auto Raid untuk kembali setelah tiket
	-- habis, supaya Stash bisa dibaca lagi dan siklus berulang.
	islandPlaceId = 74414241680540,
	portalPos = Vector3.new(214.06, 84.13, -680.58),
	checkpointPos = Vector3.new(200.87, 82.39, -622.09),
	-- Toleransi DIPISAH. Checkpoint dan portal hanya 60 studs terpisah;
	-- bila toleransi "sudah di portal" 50, karakter di checkpoint sudah
	-- dianggap sampai portal sehingga CFrame tidak pernah dijalankan.
	portalTolerance = 12,
	teleportTolerance = 50,
	checkpointTimeout = 10,
	entryPhase = "idle",   -- idle | checkpoint | portal | masuk | selesai | gagal
	entryToken = 0,
	-- Gerbang: pertarungan belum dimulai sampai rute masuk selesai DAN
	-- jeda lewat. Tanpa ini, raid.step berjalan saat karakter masih di
	-- portal dan PivotTo mendarat bertabrakan dengan rute masuk.
	entryDone = false,
	battleAt = 0,
	entryDelay = 3,        -- detik jeda setelah masuk arena
}

local function raidClearHover()
	if raid.alignPos then pcall(function() raid.alignPos:Destroy() end) end
	if raid.alignOri then pcall(function() raid.alignOri:Destroy() end) end
	if raid.attach then pcall(function() raid.attach:Destroy() end) end
	raid.alignPos, raid.alignOri, raid.attach = nil, nil, nil
end

-- ---------- AUTO RETRY RAID ----------
-- Alur yang diminta:
--   1. Karakter mati ATAU raid menang sampai wave terakhir.
--   2. Tunggu 10 detik (tombol Retry biasanya muncul setelah jeda ini).
--   3. Panggil RaidService.RF.Vote("Retry").
--   4. Bila tidak ada respons / masih di layar mati, Retry dianggap gagal
--      (kemungkinan tiket habis) -> keluar lewat GoToIsland().
--
-- Remote dicari berdasarkan nama, bukan path tetap, karena Knit membuat
-- ulang folder Service.
-- Cari remote berdasarkan nama.
--
-- Bukti dari game: Vote('Retry') mengembalikan true tetapi raid tidak
-- restart, dan tidak ada RaidRestarted. Artinya remote "Vote" yang kita
-- panggil BUKAN remote yang dipakai tombol Retry. Bisa jadi ada beberapa
-- objek bernama Vote, atau letaknya bukan di RaidService.RF.
--
-- Sekarang pencarian menyeluruh: cari di semua RemoteFunction/RemoteEvent
-- bernama sama, urutkan berdasarkan yang paling "raid", lalu kembalikan
-- yang pertama ditemukan. Path dicatat agar bisa diperiksa di log.
local raidRemoteCache = {}

local function raidRemoteFindAll(name)
	local found = {}
	local seen = {}

	local function consider(obj, why)
		if not obj or seen[obj] then return end
		seen[obj] = true
		found[#found + 1] = { obj = obj, why = why }
	end

	local shared = RS and RS:FindFirstChild("Shared")
	local packages = shared and shared:FindFirstChild("Packages")
	local knit = packages and packages:FindFirstChild("Knit")
	local services = knit and knit:FindFirstChild("Services")

	-- 1. Lokasi yang paling mungkin: RaidService.RF
	local raidService = services and services:FindFirstChild("RaidService")
	local rf = raidService and raidService:FindFirstChild("RF")
	if rf then consider(rf:FindFirstChild(name), "RaidService.RF") end

	-- 2. Semua folder RF di dalam Services
	if services then
		pcall(function()
			for _, svc in ipairs(services:GetChildren()) do
				local f = svc:FindFirstChild("RF")
				if f then
					consider(f:FindFirstChild(name), svc.Name .. ".RF")
				end
			end
		end)
	end

	-- 3. Upaya terakhir: seluruh ReplicatedStorage
	if RS then
		pcall(function()
			for _, obj in ipairs(RS:GetDescendants()) do
				if obj.Name == name
					and (obj:IsA("RemoteFunction") or obj:IsA("RemoteEvent")) then
					consider(obj, "RS")
				end
			end
		end)
	end

	return found
end

local function raidRemote(name)
	if raidRemoteCache[name] then
		local cached = raidRemoteCache[name]
		if cached.Parent then return cached end
		raidRemoteCache[name] = nil
	end

	local list = raidRemoteFindAll(name)
	if #list == 0 then return nil end

	-- Catat semua kandidat sekali, supaya kelihatan bila ada duplikat.
	if #list > 1 and not raidRemoteCache["logged_" .. name] then
		raidRemoteCache["logged_" .. name] = true
		local parts = {}
		for _, item in ipairs(list) do
			pcall(function()
				parts[#parts + 1] = item.why .. "=" .. item.obj:GetFullName()
			end)
		end
		logForge(string.format("Remote '%s': %d kandidat -> %s",
			name, #list, table.concat(parts, " | ")))
	end

	local chosen = list[1].obj
	raidRemoteCache[name] = chosen
	return chosen
end

-- ------------------------------------------------------------

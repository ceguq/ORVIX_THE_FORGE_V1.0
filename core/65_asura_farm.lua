-- FARM ASURA UNTUK AUTO RAID
-- ------------------------------------------------------------
-- Auto Raid butuh tiket. Kalau tiket < target, jalankan mesin Asura
-- yang SUDAH ADA (fullCycle) alih-alih menulis ulang.
--
-- Beda penting dengan tombol "Asura's":
--   * TIDAK memanggil persist.save("asura"), karena mode yang disimpan
--     harus tetap "raid" agar rejoin melanjutkan Auto Raid.
--   * Tidak melalui raid.ensureAsuraLoop, karena fungsi itu menolak
--     berjalan selama raid.running (dan saat farm, raid.running = true).
--   * Bisa dihentikan kapan saja oleh raid.stopFarmAsura.
function raid.startFarmAsura()
	if raid.farming then return end
	if RUNNING then
		logForge("Farm Asura: mesin Asura sudah berjalan, pakai yang ada")
		raid.farming = true
		raid.farmToken = engineToken
		return
	end

	RUNNING = true
	engineToken = engineToken + 1
	raid.farming = true
	raid.farmToken = engineToken
	local myToken = engineToken

	-- Reset state tarung, sama seperti start Asura biasa.
	spawnWaitStart = os.clock()
	respawnStart = 0
	phase1Max = nil
	trackedBoss = nil
	lastTeleportPos = nil
	arenaPos = nil
	lastSwingAt = 0
	attacking = false
	stopGlide()
	setPhase("MENUNGGU")

	logForge("Farm Asura: tiket kurang, mulai farm tiket")
	setStatus("Auto Raid: farm Asura mengejar tiket")

	task.spawn(function()
		while RUNNING and engineToken == myToken and raid.farming do
			local ok, err = pcall(fullCycle, myToken)
			if ok then
				break
			end
			logForge("Farm Asura error: " .. tostring(err))
			pcall(clearHover)
			attacking = false
			if engineToken ~= myToken or not RUNNING or not raid.farming then break end
			task.wait(3)
		end
		if engineToken == myToken then
			RUNNING = false
			pcall(clearHover)
			attacking = false
			if raid.farming then
				raid.farming = false
				logForge("Farm Asura: siklus berhenti sendiri")
			end
		end
	end)
end

-- Apakah sasaran tiket untuk Auto Raid sudah tercapai?
--
-- Dipakai untuk MEMBERHENTIKAN siklus Asura lebih awal. Tanpa ini, setelah
-- Asura mati script tetap menunggu cooldown lalu menyerang Asura lagi,
-- padahal tiket sudah cukup: kejadian nyata di forge_debug.log
--   02:49:42  Boss defeated, kembali ke pulau
--   02:50:01  Portal: RequestTeleport      <- masuk Asura LAGI
--
-- Nilainya diambil lewat raid.refreshTicket(), sehingga memakai sumber
-- TERBAIK yang tersedia: ReplicaWrite bila ada, lalu Stash, lalu riwayat.
-- Versi sebelumnya hanya membaca Stash, sehingga di arena (atau saat
-- Stash tidak terbuka) fungsi ini buta padahal server sudah memberi angka.
function raid.farmGoalReached()
	if not cfg.autoRaid then return false end
	local target = tonumber(cfg.targetTiket) or 7

	local n = raid.refreshTicket()
	-- Urutan cadangan PENTING: riwayat (tiketIsland - pemakaian) lebih
	-- dapat dipercaya daripada raid.tiket, yang bisa tertinggal dari
	-- putaran sebelumnya. Di arena Asura tanpa replica, refreshTicket
	-- mengembalikan nil; memakai raid.tiket di situ bisa menjawab
	-- "belum cukup" padahal riwayat bilang cukup.
	if n == nil then n = raid.tiketNow() end
	if n == nil then n = raid.tiket end
	if n == nil then return false end

	raid.tiket = n
	return n >= target
end

-- Tunggu sampai tiket BENAR-BENAR bertambah setelah Asura mati.
--
-- Data lapangan: tier 4 menjatuhkan 3-4 tiket per match, dan hadiah itu
-- tidak selalu masuk seketika bos hilang. Bukti log pemain:
--   02:49:36  Boss hilang
--   02:49:39  Tiket: 6/7        <- masih angka SEBELUM hadiah
--   02:49:42  Boss defeated
-- Membaca sekali tepat setelah kill karena itu hampir selalu mendapat
-- angka lama, sehingga script menyimpulkan "belum cukup" lalu menyerang
-- Asura lagi padahal tiket sudah bertambah.
--
-- Fungsi ini memantau Stash tiap 1 detik sampai nilainya NAIK, atau
-- sampai batas waktu. Mengembalikan nilai terakhir dan apakah naik.
function raid.waitTicketGain(before, timeout)
	before = tonumber(before)
	local limit = tonumber(timeout) or 20
	local t0 = os.clock()
	local last = before

	-- TITIK BUKA TAS #2: sesudah Asura dikalahkan.
	--
	-- Hadiah Asura masuk sebagai delta ReplicaWrite, dan delta itu TIDAK
	-- dipakai sebagai nilai total. Supaya angkanya benar, Stash harus
	-- dibaca sekali di sini. Fungsi ini dipanggil dari fullCycle
	-- (task.spawn), jadi boleh yield.
	--
	-- Dibatasi `opened` supaya maksimal satu kali per pemanggilan: bila
	-- tas gagal terbuka, jangan menekan T berulang (T = toggle).
	local opened = false

	while raid.running and os.clock() - t0 < limit do
		-- refreshTicket memakai ReplicaWrite bila tersedia, lalu Stash,
		-- lalu riwayat. Versi sebelumnya hanya mau membaca Stash saat
		-- berada di pulau, sehingga hadiah yang datang lewat ReplicaWrite
		-- (atau saat karakter masih di arena) tidak pernah terlihat.
		local n = raid.refreshTicket()

		if n == nil and not opened and raid.onIsland()
			and not raid.stashBusy then
			opened = true
			local v = raid.openStashForTicket()
			if v ~= nil then n = v end
		end

		if n then
			last = n
			if not before or n > before then
				raid.tiket = n
				logForge(string.format(
					"Farm Asura: tiket %s -> %d/%d",
					before and tostring(before) or "?", n,
					tonumber(cfg.targetTiket) or 7))
				return n, true
			end
		end
		task.wait(1)
	end

	if last then
		raid.tiket = last
		logForge(string.format(
			"Farm Asura: tiket tidak bertambah dalam %.0fs (tetap %d)",
			limit, last))
	end
	return last, false
end

function raid.stopFarmAsura()
	if not raid.farming then return end
	raid.farming = false
	raid.farmToken = nil

	if RUNNING then
		RUNNING = false
		engineToken = engineToken + 1
		attacking = false
		pcall(stopGlide)
		pcall(clearHover)
	end
	logForge("Farm Asura: dihentikan (tiket cukup atau Raid dimatikan)")
end

function raid.ensureAsuraLoop()
	if RUNNING then return end

	-- Sama seperti Raid: satu mesin hover pada satu karakter.
	if raid.running then
		setStatus("Matikan Raid dulu sebelum Asura")
		logForge("Asura ditolak: Raid masih berjalan")
		if asuraToggleRef then asuraToggleRef.Set(false) end
		return
	end

	RUNNING = true
	engineToken = engineToken + 1
	local myToken = engineToken

	-- Reset SEMUA state tarung. Tanpa ini, start ulang (OFF lalu ON) bisa
	-- mewarisi phaseName/trackedBoss dari pertarungan sebelumnya sehingga
	-- bos baru dideteksi tetapi tidak pernah diserang.
	spawnWaitStart = os.clock()
	respawnStart = 0
	phase1Max = nil
	trackedBoss = nil
	lastTeleportPos = nil
	arenaPos = nil
	lastSwingAt = 0
	attacking = false
	stopGlide()
	setPhase("MENUNGGU")

	-- Simpan mode + antrekan script agar setelah pindah place
	-- (arena/guild/pulau) UI dan mesin muncul lagi sendiri.
	pcall(persist.save, "asura")
	pcall(persist.queueRejoin)

	task.spawn(function()
		while RUNNING and engineToken == myToken do
			local ok, err = pcall(fullCycle, myToken)
			if ok then
				break
			end
			logForge("Error: " .. tostring(err))
			pcall(clearHover)
			attacking = false
			if engineToken ~= myToken or not RUNNING then break end
			task.wait(3)
		end

		-- Engine berhenti. JANGAN mematikan toggle sendiri: itu membuat
		-- tombol "Asura's" berubah OFF tanpa disentuh pengguna.
		-- Toggle hanya boleh berubah karena aksi pengguna (klik OFF atau
		-- STOP DARURAT), atau saat engine benar-benar keluar dari siklus.
		-- Di sini kita hanya merapikan state internal dan menjelaskan
		-- alasannya di log supaya perilakunya tidak membingungkan.
		if engineToken == myToken then
			RUNNING = false
			clearHover()
			setPhase("BERHENTI")
			setStatus("Engine berhenti")
			logForge("Engine berhenti; tombol Asura's tidak diubah otomatis")
		end
	end)
end

function raid.stopAsuraLoop()
	-- STOP darurat harus mematikan KEDUA mesin (Asura dan Raid),
	-- karena keduanya bisa berjalan bersamaan tanpa disadari.
	if raidStop then pcall(raidStop) end

	if not RUNNING then return end
	RUNNING = false
	engineToken = engineToken + 1
	attacking = false
	clearHover()
	setPhase("BERHENTI")
	setStatus("Dihentikan")
	logForge("STOP darurat ditekan")

	-- Mode dimatikan: hapus state agar tidak dilanjutkan otomatis.
	pcall(persist.clear)
end

arenaStart = raid.ensureAsuraLoop
arenaStop = raid.stopAsuraLoop


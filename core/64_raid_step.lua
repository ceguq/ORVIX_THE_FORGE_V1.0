-- Satu langkah raid. Mengembalikan nama keadaan untuk log/status.
function raid.step(token)
	local char = LocalPlayer and LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")

	-- Karakter HILANG (mati di raid menghancurkan Character) harus
	-- diperlakukan sebagai MATI, bukan "nochar".
	--
	-- BUG yang pernah terjadi: baris `if not (hum and root) then return
	-- "nochar" end` berada SEBELUM pengecekan kematian. Saat karakter mati
	-- di raid, Character dihapus, fungsi langsung kembali "nochar" dan
	-- retry tidak pernah terpicu. Itulah sebabnya Auto Retry menyala tapi
	-- tidak melakukan apa pun.
	if not char or not hum or not root then
		raid.stopAttack()
		raidClearHover()
		raid.disableNoclip()
		raid.target = nil
		if raid.retryPhase == "idle" and os.clock() >= (raid.retryCooldownAt or 0) then
			raid.beginRetry("karakter hilang/mati")
		end
		return "dead"
	end

	-- Karakter mati: berhenti menyerang & melayang, kembali standby.
	if hum.Health <= 0 then
		raid.stopAttack()
		raidClearHover()
		raid.disableNoclip()
		raid.target = nil
		-- Mulai hitungan retry sekali saja (bukan tiap tick).
		--
		-- Masa tenggang: setelah retry berhasil, karakter kadang belum
		-- hidup seketika. Tanpa jeda ini, raidStep melihat "mati" lagi dan
		-- langsung memicu retry kedua pada detik yang sama.
		if raid.retryPhase == "idle" and os.clock() >= (raid.retryCooldownAt or 0) then
			raid.beginRetry("karakter mati")
		end
		return "dead"
	end

	-- ---------- RAID BERAKHIR? LAYAR HASIL ADALAH PENANDA ----------
	-- Layar RaidRewards muncul saat raid selesai, baik karena karakter mati
	-- maupun karena semua wave habis. Itu kebenaran dari game, bukan tebakan.
	--
	-- Karena itu wave TIDAK dihitung sama sekali. Selama ada mob, bunuh.
	-- Begitu layar ini muncul, raid dianggap selesai dan retry dijalankan.
	if raid.rewardsVisible() then
		raid.stopAttack()
		raidClearHover()
		raid.disableNoclip()
		raid.target = nil
		-- Sedang pulang ke pulau: jangan memicu retry lagi. Tanpa
		-- penjagaan ini, "done" berulang memicu siklus retry baru
		-- selagi karakter sedang menunggu dikeluarkan dari arena.
		if raid.leaving then
			return "leaving"
		end
		if raid.retryPhase == "idle"
			and os.clock() >= (raid.retryCooldownAt or 0) then
			raid.beginRetry("layar hasil muncul")
		end
		return "done"
	end

	-- Buang target tidak valid.
	if raid.target then
		local mh = raid.target:FindFirstChildOfClass("Humanoid")
		if not raid.target.Parent or not mh or mh.Health <= 0 then
			raid.stopAttack()
			raid.target = nil
		end
	end

	-- Cari mob.
	local now = os.clock()
	if not raid.target and now - raid.lastSearchAt >= raid.scanInterval then
		raid.lastSearchAt = now
		local found = raid.findMob(root.Position, cfg.scanRadius)
		if found then
			raid.target = found
			-- Log hanya saat JENIS mob berubah, bukan setiap mob baru.
			--
			-- Versi sebelumnya mencatat tiap mob sehingga satu sesi raid
			-- menghasilkan 64 baris "Raid target" (bukti: forge_debug.log
			-- 02:36-03:44). Nama mob selalu berakhiran angka unik, jadi
			-- membandingkan nama utuh tidak berguna; yang diambil hanya
			-- bagian hurufnya.
			local kind = tostring(found.Name):gsub("%d+$", "")
			if raid.lastTargetKind ~= kind then
				raid.lastTargetKind = kind
				logForge("Raid target: " .. kind)
			end
		end
	end

	if raid.target then
		raid.enableNoclip()
		pcall(function() weapon.equip() end)

		local mh = raid.target:FindFirstChildOfClass("Humanoid")
		local part = raid.target:FindFirstChild("HumanoidRootPart")
			or raid.target:FindFirstChild("Head")
		if not mh or not part or mh.Health <= 0 then
			raid.stopAttack()
			raid.target = nil
			return "retarget"
		end

		local mobPos = part.Position
		local height = math.clamp(cfg.glideHeight, 0, 40)
		local goal = mobPos + Vector3.new(0, height, 1.5)

		raid.setupHover(root)
		hum.PlatformStand = true
		hum.AutoRotate = false
		raid.alignPos.MaxVelocity = math.clamp(cfg.glideSpeed, 5, 400)
		raid.alignPos.Position = goal
		-- Hadap ke mob, tanpa roll (basis eksplisit seperti glide Asura).
		local flat = Vector3.new(mobPos.X - root.Position.X, 0, mobPos.Z - root.Position.Z)
		local yaw = (flat.Magnitude > 0.01) and (math.atan2 or math.atan)(-flat.X, -flat.Z) or 0
		local c, s = math.cos(yaw), math.sin(yaw)
		pcall(function()
			raid.alignOri.CFrame = CFrame.fromMatrix(
				goal, Vector3.new(c, 0, -s), Vector3.new(-s, 0, -c), Vector3.new(0, 1, 0))
		end)

		local dist = (root.Position - mobPos).Magnitude
		local tolerance = math.abs(height) + raid.tolerance
		if dist <= tolerance then
			setStatus("Raid serang " .. raid.target.Name)
			raid.startAttack()
			return "attack"
		end

		setStatus(string.format("Raid kejar %s (%.0f studs)",
			raid.target.Name, dist))
		return "chase"
	end

	-- Tidak ada mob sama sekali.
	-- Wave dihitung di awal raidStep. Di sini cukup standby di tanah dan
	-- tunggu jeda selesai; wave akan naik saat jeda habis.
	raid.stopAttack()
	raid.target = nil
	raid.standby = true
	raid.standbyUnit(root, hum)

	-- Mendarat rapi bila masih melayang.
	local hit = nil
	pcall(function()
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { char }
		params.IgnoreWater = true
		hit = workspace:Raycast(root.Position, Vector3.new(0, -500, 0), params)
	end)
	if hit and (root.Position.Y - hit.Position.Y) > raid.landDist then
		pcall(function()
			char:PivotTo(CFrame.new(Vector3.new(root.Position.X, hit.Position.Y + 3.5, root.Position.Z)))
		end)
	end

	setStatus("Raid standby, menunggu mob")
	return "waitmob"
end

function raidStart()
	if raid.running then return end

	-- Jangan jalankan dua mesin hover sekaligus pada satu karakter.
	if RUNNING then
		setStatus("Matikan Asura dulu sebelum Raid")
		logForge("Raid ditolak: Asura masih berjalan")
		return
	end

	raid.running = true
	raid.token = raid.token + 1
	local myToken = raid.token

	raid.target = nil
	raid.attacking = false
	raid.lastSearchAt = 0
	raid.retryPhase = "idle"
	raid.retryTryAt = 0
	raid.retryDeadline = 0
	raid.retryCooldownAt = 0
	raid.entryPhase = "idle"
	raid.entryDone = false
	raid.battleAt = 0
	-- Putaran baru: izinkan kembali memanggil returnToIsland bila tiket
	-- habis lagi nanti.
	raid.leaving = false

	setPhase("RAID_MULAI")
	logForge("Raid dimulai")

	-- Diagnostik: apakah remote serangan ditemukan? Kalau baris ini
	-- "TIDAK ADA", karakter akan melayang menghampiri mob tetapi tidak
	-- pernah melukainya.
	task.spawn(function()
		task.wait(2)
		local has = weapon.hasToolActivated and weapon.hasToolActivated()
		logForge(has and "Diagnosa: remote ToolActivated DITEMUKAN"
			or "Diagnosa: remote ToolActivated TIDAK ADA")
	end)

	-- Pembaca tiket HANYA untuk Auto Raid.
	--
	-- Raid Biasa tidak boleh membaca tiket sama sekali (desain: scan,
	-- bunuh, retry saja).
	--
	-- Pengecekan BERKALA tiap 3 detik lewat raid.refreshTicket(), yang
	-- memusatkan aturan:
	--   * DI PULAU  -> pindai Stash (satu-satunya tempat yang dipindai).
	--   * DI ARENA  -> jangan pindai; pakai riwayat pulau - pemakaian.
	--   * DI LAIN   -> nilai tidak diketahui (nil), jangan pakai angka lama.
	-- Dengan begitu nilai tiket tidak pernah "nyangkut" di angka lama.
	raid.tiket = nil
	-- `nil` = belum pernah mencoba. JANGAN 0: os.clock() di executor
	-- mulai dari 0, jadi 0 berarti "baru dibuka pada detik 0" dan
	-- throttle 20 detik akan memblokir percobaan pertama.
	raid.lastGateOpenAt = nil
	if cfg.autoRaid then
		-- Pasang feed server dulu. Kalau ReplicaWrite berhasil ditangkap,
		-- tiket terbaca tanpa membuka Stash dan berlaku di semua place.
		pcall(raid.hookTicketFeed)

		task.spawn(function()
			local warned = false
			local lastSource = nil
			local lastValue
			while raid.running and raid.token == myToken do
				local n, source = raid.refreshTicket()

				-- JANGAN membuka tas dari loop ini lagi.
				--
				-- Keluhan pemain: menu Stash berkedip dan terasa "bug"
				-- karena dibuka terus-menerus. Membuka tas kini HANYA
				-- dilakukan di dua titik yang memang perlu:
				--   1. sebelum berangkat raid (gerbang Auto Raid), dan
				--   2. sesudah Asura dikalahkan (raid.waitTicketGain).
				--
				-- Loop ini cukup memakai nilai yang sudah ada. Bila belum
				-- pernah terbaca, nilai nil berarti "belum tahu" dan itu
				-- jujur -- bukan alasan memaksa membuka menu.
				raid.tiket = n
				raid.tiketAt = os.clock()

				-- Catat perubahan sumber/nilai saja, agar log tidak banjir.
				if source ~= lastSource then
					lastSource = source
					if source == "pulau" then
						logForge("Tiket: memindai Stash di pulau")
					elseif source == "riwayat" then
						logForge(string.format(
							"Tiket: di arena, pakai riwayat pulau (sisa %s)",
							n and tostring(n) or "tidak ada"))
					else
						logForge("Tiket: di luar pulau/arena, nilai tidak diketahui")
					end
				end

				if n then
					if setTiketText then
						if source == "riwayat" then
							setTiketText(string.format("~%d / %d", n,
								tonumber(cfg.targetTiket) or 7))
						else
							setTiketText(string.format("%d / %d", n,
								tonumber(cfg.targetTiket) or 7))
						end
					end
					if lastValue ~= n or lastSource ~= source then
						logForge(string.format("Tiket: %d / %d", n,
							tonumber(cfg.targetTiket) or 7))
					end
					warned = false
				else
					if setTiketText then
						setTiketText(source == "pulau" and "BUKA STASH" or "-")
					end
					if source == "pulau" and not warned then
						warned = true
						logForge("Tiket: TIDAK TERBACA. Tas dibuka otomatis "
							.. "lewat gerbang Auto Raid (maks. sekali per 20 dtk). "
							.. "Bila masih gagal, buka menu inventory (Stash) manual.")
						setStatus("Menunggu tiket terbaca (tas dibuka otomatis)")
					elseif source ~= "pulau" and not warned then
						-- Di checkpoint/portal/arena Asura: Stash memang TIDAK
						-- tersedia, jadi nil adalah kondisi normal. Jangan
						-- membanjiri log dengan peringatan tiap 3 detik.
						warned = true
						logForge("Tiket: belum terbaca di lokasi ini (" ..
							tostring(source) .. ") - normal, pakai riwayat")
					end
				end

				lastValue = n
				task.wait(3)
			end
		end)
	end

	-- Simpan mode + antrekan script agar setelah pindah place
	-- (raid/guild/pulau) UI dan mesin muncul lagi sendiri.
	pcall(persist.save, "raid")
	pcall(persist.queueRejoin)

	if not cfg.autoRaid then
		-- Raid Biasa: murni pindai + serang + retry. TIDAK ada teleport,
		-- portal, CreateParty, cek place, atau baca tiket. Rute masuk
		-- DILEWATI TOTAL; gerbang langsung dibuka.
		--
		-- Konsekuensinya karakter harus SUDAH di arena. Kalau dinyalakan
		-- di pulau, ia hanya standby memindai -- bukan teleport. Itu memang
		-- perilaku yang diminta.
		raid.entryPhase = "selesai"
		raid.entryDone = true
		raid.battleAt = 0
		logForge("Raid Biasa: rute masuk dilewati, langsung pindai & serang")
		setPhase("RAID_MULAI")
	else
		-- Auto Raid: berangkat HANYA bila tiket >= target, KECUALI
		-- karakter sudah berada di place arena (tiket sudah terpakai
		-- untuk masuk, jadi tinggal bertarung).
		--
		-- Kelayakan dicek ULANG tiap 3 detik, bukan sekali. Bila tiket
		-- masih kurang, script TIDAK teleport: pemain membuka Stash,
		-- menunggu tiket bertambah, dan begitu cukup raid berangkat
		-- sendiri tanpa start ulang.
		task.spawn(function()
			local lastLog = nil
			while raid.running and raid.token == myToken do
				if raid.inRaidPlace() then
					logForge("Auto Raid: sudah di place arena, langsung bertarung")
					pcall(raid.stopFarmAsura)
					raid.entryPhase = "selesai"
					return
				end

				-- Nilai tiket diambil SEGAR tiap putaran loop.
				--
				-- Gerbang ini TIDAK membuka tas sendiri lagi.
				--
				-- Keluhan pemain (forge_debug.log 15:56:14 & 15:56:30):
				-- tas dibuka dua kali, dan sekali di arena Asura. Penyebabnya
				-- dua loop (pembaca tiket + gerbang ini) sama-sama membuka
				-- tas. Sekarang hanya loop pembaca yang membukanya, dengan
				-- jeda 20 detik, dan hanya di pulau.
				--
				-- Bila belum terbaca, gerbang cukup menunggu: nilainya akan
				-- datang dari loop pembaca lewat raid.tiket.
				local tiket, sumber = raid.refreshTicket()

				-- TITIK BUKA TAS #1: gerbang Auto Raid.
				--
				-- Ini satu-satunya tempat di loop ini yang boleh membuka
				-- tas, dan hanya bila benar-benar perlu:
				--   * nilainya belum diketahui,
				--   * sedang di pulau (Stash tidak ada di arena),
				--   * mesin Asura TIDAK sedang berjalan (kalau berjalan,
				--     karakter bisa sedang tarung walau onIsland() keliru),
				--   * tidak ada pemanggil lain yang sedang membuka
				--     (raid.stashBusy - T adalah toggle),
				--   * sudah lewat 20 detik sejak percobaan terakhir.
				--
				-- Tanpa ini tidak ada satu pun jalur yang menekan T, karena
				-- refreshTicket sengaja dibuat bebas-yield dan tidak
				-- membuka apa pun. Akibatnya Auto Raid berhenti selamanya
				-- di "menunggu tiket terbaca".
				if tiket == nil
					and raid.onIsland()
					and not raid.stashBusy
					and not RUNNING
					and (raid.lastGateOpenAt == nil
						or os.clock() - raid.lastGateOpenAt >= 20) then
					raid.lastGateOpenAt = os.clock()
					local v = raid.openStashForTicket()
					-- `~= nil`: 0 adalah hasil SAH (tiket habis).
					if v ~= nil then
						tiket = v
						sumber = "pulau"
					end
				end

				if tiket == nil then tiket = raid.tiket end

				raid.tiket = tiket
				local target = tonumber(cfg.targetTiket) or 7

				-- TIKET CUKUP: berangkat HANYA DARI PULAU.
				--
				-- Bukti bug nyata (forge_debug.log 00:21:10):
				--   Tiket: riwayat pulau disimpan 7/7
				--   Auto Raid: tiket 7 >= 7, berangkat
				--   Raid: mob terlihat, lewati rute masuk
				-- Padahal karakter masih di ARENA ASURA (fase 2 baru saja
				-- mulai). Farm Asura dihentikan di tengah tarung, lalu
				-- mesin raid menyerang bos Asura.
				--
				-- Karena itu saat tiket cukup:
				--   * di pulau          -> hentikan farm, berangkat.
				--   * di arena Asura    -> JANGAN cabut farm di tengah
				--     tarung; tunggu sampai karakter pulang sendiri.
				if tiket ~= nil and tiket >= target then
					-- Bila angka datang dari ReplicaWrite, itu kebenaran
					-- server dan berlaku di place mana pun. Kita tetap
					-- hanya berangkat dari pulau, karena rute masuk raid
					-- dimulai dari sana. Di arena Asura, angka itu
					-- berguna untuk memastikan tidak perlu farm lagi.
					if raid.onIsland() then
						logForge(string.format(
							"Auto Raid: tiket %d >= %d, berangkat dari pulau",
							tiket, target))
						pcall(raid.stopFarmAsura)
						-- Tutup tas sebelum bergerak: menu terbuka bisa
						-- menghalangi klik dan membuat rute tersendat.
						pcall(raid.closeStashIfOpen)
						break
					end
					-- Bukan di pulau (mis. arena Asura): tiket sudah cukup,
					-- tapi belum boleh berangkat.
					--
					-- JANGAN mematikan farm di sini. Bukti log 00:21:10:
					-- "Farm Asura: dihentikan" terjadi saat bos fase 2
					-- masih hidup, sehingga Asura tidak pernah mati dan
					-- karakter tidak pernah pulang. Biarkan siklus Asura
					-- selesai sendiri (bos mati -> karakter kembali ke
					-- pulau), baru kita berangkat.
					if lastLog ~= "pulang" then
						lastLog = "pulang"
						logForge("Auto Raid: tiket cukup, menunggu pulang ke pulau sebelum berangkat")
					end
					setStatus("Auto Raid: menunggu pulang ke pulau")
					task.wait(3)
				elseif tiket == nil then
					-- Nilai tidak diketahui.
					--
					-- Di arena Asura / place lain: JANGAN memulai farm dan
					-- JANGAN berangkat. Farm baru sah dijalankan dari pulau,
					-- setelah Stash benar-benar terbaca.
					if sumber == "luar" then
						if lastLog ~= "luar" then
							lastLog = "luar"
							logForge("Auto Raid: di luar pulau, tiket belum diketahui; menunggu pulang")
						end
						setStatus("Auto Raid: menunggu pulang ke pulau")
					else
						if lastLog ~= "tunggu" then
							lastLog = "tunggu"
							logForge("Auto Raid: menunggu tiket terbaca (tas dibuka otomatis tiap 20 dtk)")
						end
						setStatus("Auto Raid: menunggu tiket terbaca")
					end
					task.wait(3)
				else
					if lastLog ~= tiket then
						lastLog = tiket
						logForge(string.format(
							"Auto Raid: tiket %d < %d, farm Asura dulu",
							tiket, target))
					end
					setStatus(string.format(
						"Auto Raid: tiket %d/%d, farm Asura", tiket, target))
					-- Tiket kurang: JANGAN cuma diam. Jalankan mesin
					-- Asura untuk mengejar tiket, lalu cek lagi tiap 3 dtk.
					pcall(raid.startFarmAsura)
					task.wait(3)
				end
			end
			-- Keluar dari loop (berangkat / dihentikan): farm tidak boleh
			-- tertinggal berjalan.
			pcall(raid.stopFarmAsura)
			if not raid.running or raid.token ~= myToken then return end

			-- ------------------------------------------------------------
			-- RUTE MASUK ARENA
			-- ------------------------------------------------------------
			-- Checkpoint -> portal -> CreateParty/SetTier/Activate, lalu
			-- tunggu server memindahkan karakter ke arena.
			local root = getRoot()
			local bossHere = root and raid.findMob(root.Position, cfg.scanRadius)

			-- Lompati rute HANYA bila mob raid benar-benar terlihat DAN
			-- kita sedang di place arena raid. Tanpa syarat place, bos
			-- Asura yang kebetulan terdeteksi membuat rute dilewati.
			if bossHere and raid.inRaidPlace() then
				logForge("Raid: mob terlihat di place arena, lewati rute masuk")
				raid.entryPhase = "selesai"
				return
			end

			raid.entryToken = raid.entryToken + 1
			local entryTok = raid.entryToken

			local res = raid.entryFlow(entryTok)
			if not raid.running or raid.token ~= myToken then return end

			if res == "ok" then
				-- Server akan memindahkan karakter ke arena. Beri waktu.
				-- Penanda tiba: place berubah ATAU mob terlihat.
				logForge("Raid: menunggu teleport ke arena...")
				local waited = 0
				while waited < 25 and raid.running and raid.token == myToken do
					if raid.inRaidPlace() then
						logForge("Raid: tiba di place arena, mulai bertarung")
						return
					end
					local r2 = getRoot()
					if r2 and raid.findMob(r2.Position, cfg.scanRadius) then
						logForge("Raid: mob terlihat, mulai bertarung")
						return
					end
					task.wait(0.5)
					waited = waited + 0.5
				end
				if waited >= 25 then
					logForge("Raid: arena tidak terdeteksi setelah 25 detik")
					setStatus("Raid: arena tidak terdeteksi")
				end
			elseif res == "cooldown" then
				logForge("Raid: Activate ditolak (cooldown/tiket habis)")
				setStatus("Raid: cooldown atau tiket habis")
				raid.running = false
			elseif res == "config" then
				logForge("Raid: remote party tidak lengkap, berhenti")
				setStatus("Raid: PartyService tidak siap")
				raid.running = false
			end
		end)
	end

	task.spawn(function()
		local lastLogged = nil
		while raid.running and raid.token == myToken and gui.Parent do
			-- RETRY diperiksa LEBIH DULU. Kalau gerbang didahulukan,
			-- retry yang sudah aktif tidak akan diproses saat gerbang
			-- masih tertutup (mis. rute masuk gagal).
			if raid.retryPhase == "voting" then
				local okR, res = pcall(raid.stepRetry)
				if not okR then
					logForge("Raid retry error: " .. tostring(res))
				elseif res == "retried" then
					-- Vote diterima. Server memindahkan pemain ke arena baru.
					raid.target = nil
					raid.attacking = false
					raid.lastSearchAt = 0
					raid.retryPhase = "idle"
					raid.voteAccepted = false
					raid.retryGoneAt = nil
					raid.retryHits = 0
					-- Karakter butuh waktu hidup lagi setelah teleport.
					raid.retryCooldownAt = os.clock() + 10
					raid.battleAt = raid.retryCooldownAt
					-- Tutup gerbang lagi selama tenggang, KECUALI Raid Biasa.
					-- Raid Biasa tidak punya rute masuk untuk membuka gerbang;
					-- menutupnya membuat raid berhenti permanen setelah retry
					-- bila mob belum spawn.
					if not cfg.autoRaid then
						raid.entryDone = true
						raid.entryPhase = "selesai"
					else
						raid.entryDone = false
					end
					setPhase("RAID_MULAI")
					-- Satu retry yang DITERIMA memakai satu tiket.
					-- Dicatat di sini, di luar stepRetry, supaya hanya
					-- dihitung sekali walau stepRetry mengembalikan
					-- "retried" lewat cabang mana pun.
					pcall(raid.consumeTiket, "retry diterima")
					logForge("Raid: siklus baru setelah retry diterima")
				elseif res == "exhausted" then
					-- Retry tidak diterima. Untuk Auto Raid ini berarti
					-- tiket habis, jadi putaran selesai: kembali ke pulau
					-- dan siklus dimulai lagi di sana.
					if cfg.autoRaid then
						logForge("Raid: retry tidak diterima, Auto Raid pulang")
						raid.retryPhase = "idle"
						raid.target = nil
						raid.attacking = false
						raidClearHover()
						raid.disableNoclip()
						-- Layar hasil mungkin sudah tertutup; tunggu
						-- sebentar agar tombol GoToIsland bisa ditemukan.
						task.spawn(function()
							for _ = 1, 10 do
								if not raid.running then return end
								if raid.findRewardsButton("GoToIsland") then break end
								task.wait(1)
							end
							raid.returnToIsland("tiket habis / retry ditolak")
						end)
						-- Mesin tetap hidup menunggu teleport ke pulau.
						raid.retryCooldownAt = os.clock() + 15
						task.wait(raid.tick)
					else
						raid.running = false
						logForge("Raid: berhenti, retry gagal")
						setStatus("Raid berhenti: retry tidak diterima")
						break
					end
				end
				task.wait(raid.tick)

			-- GERPANG ENTRY: selama rute masuk belum selesai, raid.step
			-- tidak dijalankan. raid.step akan menyangka tidak ada mob lalu
			-- PivotTo mendarat, bertabrakan dengan rute checkpoint/portal.
			elseif not raid.entryDone then
				if raid.entryPhase == "gagal" then
					-- Rute gagal: ulangi, jangan diam selamanya.
					raid.entryPhase = "idle"
					raid.entryDone = false
					task.spawn(function()
						task.wait(3)
						if not raid.running or raid.token ~= myToken then return end
						if raid.inRaidPlace() then
							raid.entryPhase = "selesai"
							return
						end
						raid.entryToken = raid.entryToken + 1
						raid.entryFlow(raid.entryToken)
					end)
					logForge("Raid: rute masuk gagal, ulangi dalam 3 detik")
					task.wait(raid.tick)

				elseif raid.entryPhase == "selesai" then
					-- Pemicu jeda: PLACE arena, BUKAN mob terlihat.
					--
					-- Memakai "mob terlihat" berbahaya: bos Asura ikut
					-- terhitung mob (bug log 00:21:10), sehingga gerbang
					-- terbuka di tempat yang salah. Place adalah bukti
					-- yang tidak bisa salah.
					local inArena = raid.inRaidPlace()

					if inArena and raid.battleAt == 0 then
						raid.battleAt = os.clock() + raid.entryDelay
						logForge(string.format(
							"Raid: arena terdeteksi, jeda %.0fs sebelum bertarung",
							raid.entryDelay))
						setStatus("Raid: bersiap...")
					end

					if raid.battleAt > 0 and os.clock() >= raid.battleAt then
						raid.entryDone = true
						raid.battleAt = 0
						setPhase("RAID_MULAI")
						logForge("Raid: mulai bertarung")
						setStatus("Raid: memindai mob...")
					end
				end
				task.wait(raid.tick)

			else
				local ok, state = pcall(raid.step, myToken)
				if not ok then
					logForge("Raid error: " .. tostring(state))
				elseif state == "dead" then
					setStatus("Raid: karakter mati, standby")
					if lastLogged ~= "dead" then
						logForge("Raid: karakter mati, kembali standby")
					end
				elseif state == "done" then
					setStatus("Raid selesai, menunggu layar hasil")
					if lastLogged ~= "done" then
						logForge("Raid selesai, menunggu layar hasil")
					end
				end
				lastLogged = state

				-- Retry dimatikan pengguna: berhenti seperti biasa.
				if (state == "done" or state == "dead") and not cfg.raidRetry then
					raid.running = false
					break
				end

				task.wait(raid.tick)
			end
		end

		raidClearHover()
		raid.disableNoclip()
		raid.target = nil
		raid.attacking = false
		raid.retryPhase = "idle"
	end)
end

function raidStop()
	if not raid.running then return end
	raid.running = false
	raid.token = raid.token + 1
	raid.target = nil
	raid.attacking = false

	-- Farm Asura yang dijalankan Auto Raid juga harus ikut berhenti.
	-- Tanpa ini, mematikan Raid meninggalkan mesin Asura berjalan
	-- sendirian dan karakter terus terbang ke arena Asura.
	if raid.farming and raid.stopFarmAsura then
		pcall(raid.stopFarmAsura)
	end

	-- Mode dimatikan: hapus state agar tidak dilanjutkan otomatis
	-- setelah pindah place.
	pcall(persist.clear)

	local char = LocalPlayer and LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	raidClearHover()
	raid.disableNoclip()
	if hum then
		hum.PlatformStand = false
		hum.AutoRotate = true
		pcall(function() hum:ChangeState(Enum.HumanoidStateType.GettingUp) end)
	end
	setPhase("BERHENTI")
	logForge("Raid dihentikan")
end

-- ------------------------------------------------------------

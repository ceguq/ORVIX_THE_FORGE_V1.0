-- ============================================================
-- RUTE PORTAL + MASUK ARENA
-- Path remote mengikuti yang sudah terverifikasi di orvix.lua:
--   WaypointService.RF.RequestTeleport("Asura's Temple")
--   PartyService.RF.CreateParty("Asura's Incarnate") -> true/false
--   PartyService.RF.SetTier(n)
--   PartyService.RF.Activate()
--   BossSpawnService.RE.ArenaReady(uuid)
-- ============================================================

local RS = game:GetService("ReplicatedStorage")
local PORTAL_TOLERANCE = 50

-- Cari remote berdasarkan nama, tanpa menebak path persis. Knit membuat
-- ulang folder Service saat respawn, jadi path di-cache tetapi divalidasi.
local cachedTeleportRemote = nil
local function findTeleportRemote()
	if cachedTeleportRemote and cachedTeleportRemote.Parent then
		return cachedTeleportRemote
	end
	cachedTeleportRemote = nil

	local candidates = {}
	for _, obj in ipairs(RS:GetDescendants()) do
		if obj.Name == "RequestTeleport"
			and (obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction")) then
			candidates[#candidates + 1] = obj
		end
	end
	if #candidates == 0 then return nil end

	for _, c in ipairs(candidates) do
		local par = c.Parent
		while par and par ~= RS do
			if par.Name == "Services" or par.Name == "Service" then
				cachedTeleportRemote = c
				return c
			end
			par = par.Parent
		end
	end

	cachedTeleportRemote = candidates[1]
	return candidates[1]
end

local function generateUUID()
	local template = "xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx"
	return (string.gsub(template, "[xy]", function(c)
		local v = (c == "x") and math.random(0, 0xF) or math.random(8, 0xB)
		return string.format("%x", v)
	end))
end

local function unequipWeapon()
	local char = LocalPlayer and LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		pcall(function() hum:UnequipTools() end)
	end
end

local function isLikelyInCombat()
	local char = LocalPlayer and LocalPlayer.Character
	if not char then return false end
	if char:FindFirstChildOfClass("Tool") then return true end
	local root = getRoot()
	if root then
		local b = findBoss(root.Position, 120)
		if b then
			local h = bossHum(b)
			if h and h.Health > 0 then return true end
		end
	end
	return false
end

-- Rute ke depan portal. true bila karakter berada di dekat portal.
local function gotoPortal(token)
	local root = getRoot()
	if not root then return false end

	if distanceToPortal(root) <= PORTAL_TOLERANCE then
		return true
	end

	local startPos = root.Position
	local tpRemote = findTeleportRemote()
	local arrived = false

	if tpRemote then
		setStatus("Minta teleport ke Tugu...")
		logForge("Portal: remote " .. tpRemote:GetFullName())
		pcall(function()
			if tpRemote:IsA("RemoteFunction") then
				tpRemote:InvokeServer("Asura's Temple")
			else
				tpRemote:FireServer("Asura's Temple")
			end
		end)

		local deadline = os.clock() + 10
		while os.clock() < deadline do
			if not RUNNING or engineToken ~= token then return false end
			local cur = getRoot()
			if cur and (cur.Position - startPos).Magnitude > 50 then
				arrived = true
				break
			end
			task.wait(0.1)
		end

		if not arrived then
			if isLikelyInCombat() then
				-- Senjata masih terhunus membuat server menolak teleport
				-- selamanya. Turunkan dulu, tunggu jeda combat, lalu coba lagi
				-- pada pemanggilan berikutnya.
				unequipWeapon()
				setStatus("Teleport ditolak (combat), menurunkan senjata...")
				logForge("Portal: teleport ditolak, senjata diturunkan")
				task.wait(3)
				return false
			end
			logForge("Portal: teleport tidak terdeteksi, fallback CFrame Tugu")
			teleportTo(Vector3.new(144.4, 126.7, 145.7))
		end
	else
		logForge("Portal: RequestTeleport tidak ditemukan, CFrame langsung")
	end

	task.wait(0.3)
	if not RUNNING or engineToken ~= token then return false end

	setStatus("Menuju portal...")
	teleportTo(PORTAL_POS)
	task.wait(0.4)

	local final = getRoot()
	if final and distanceToPortal(final) > PORTAL_TOLERANCE then
		local dist = distanceToPortal(final)
		logForge(string.format("Portal: terlempar ke spawn, %.0f studs", dist))
		setStatus(string.format("Terlempar ke spawn (%.0f), ulang rute...", dist))
		return false
	end
	return true
end

-- Masuk arena. Nilai balik:
--   "ok"       berhasil masuk
--   "cooldown" ditolak server
--   "retry"    perlu ulang rute
--   "config"   remote tidak ditemukan (bukan cooldown)
--   "aborted"  dihentikan pengguna
local function enterArena(token)
	setStatus("Sinkronisasi 1.5s...")
	task.wait(1.5)
	if not RUNNING or engineToken ~= token then return "aborted" end

	local root = getRoot()
	if root and distanceToPortal(root) > PORTAL_TOLERANCE then
		return "retry"
	end

	local shared = RS:FindFirstChild("Shared")
	local packages = shared and shared:FindFirstChild("Packages")
	local knit = packages and packages:FindFirstChild("Knit")
	local services = knit and knit:FindFirstChild("Services")
	local partyService = services and services:FindFirstChild("PartyService")
	local RF = partyService and partyService:FindFirstChild("RF")

	if not RF then
		logForge("Arena: PartyService.RF tidak ditemukan")
		return "config"
	end

	local createRemote = RF:FindFirstChild("CreateParty")
	if not createRemote then
		logForge("Arena: CreateParty tidak ditemukan")
		return "config"
	end

	setStatus("Mengetuk pintu arena...")
	local success, done, response = false, false, nil
	task.spawn(function()
		local ok, resp = pcall(function()
			return createRemote:InvokeServer("Asura's Incarnate")
		end)
		if ok then
			response = resp
			if resp == true then success = true end
		else
			logForge("Arena: CreateParty error " .. tostring(resp))
		end
		done = true
	end)

	local deadline = os.clock() + 5
	while not done and os.clock() < deadline do
		if not RUNNING or engineToken ~= token then return "aborted" end
		task.wait(0.1)
	end

	if not success then
		logForge("Arena: CreateParty ditolak (" .. tostring(response) .. ")")
		return "cooldown"
	end

	local check = getRoot()
	if check and distanceToPortal(check) > PORTAL_TOLERANCE then
		logForge("Arena: terlempar setelah CreateParty")
		return "retry"
	end

	local tier = math.clamp(math.floor(cfg.tier or 4), 1, 4)
	logForge("Arena: pilih tier " .. tier)
	local setTierRemote = RF:FindFirstChild("SetTier")
	if setTierRemote then
		for t = 1, tier do
			pcall(function() setTierRemote:InvokeServer(t) end)
			task.wait(0.2)
		end
	end

	local activateRemote = RF:FindFirstChild("Activate")
	if activateRemote then
		pcall(function() activateRemote:InvokeServer() end)
	end
	task.wait(1)

	setStatus("Masuk arena...")
	local bossService = services and services:FindFirstChild("BossSpawnService")
	local bossRE = bossService and bossService:FindFirstChild("RE")
	local arenaReady = bossRE and bossRE:FindFirstChild("ArenaReady")
	if arenaReady then
		pcall(function() arenaReady:FireServer(generateUUID()) end)
	end

	return "ok"
end

-- Cooldown: reset tiap menit kelipatan 10 mengikuti jam dunia.
local function cooldownRemaining()
	local now = os.time()
	local m = tonumber(os.date("%M", now)) or 0
	local s = tonumber(os.date("%S", now)) or 0
	return (600 - ((m % 10) * 60 + s)) % 600
end

local function waitCooldown(token)
	local loggedAt = nil

	while RUNNING and engineToken == token do
		local remain = cooldownRemaining()
		if remain <= 0 then
			-- Beri jeda kecil setelah cooldown habis.
			--
			-- Tanpa ini ada risiko mahal: bila kita memanggil CreateParty
			-- tepat pada detik pergantian dan server masih menolak, siklus
			-- akan menunggu 10 MENIT LAGI. Dua detik jeda jauh lebih murah.
			logForge("Cooldown selesai, mencoba masuk lagi")
			task.wait(2)
			return
		end

		-- Bos bisa muncul lebih awal (mis. arena baru dibuka atau setelah
		-- OFF/ON). Jangan tidur membuta: bila bos sudah terlihat, langsung
		-- lanjut tarung daripada menunggu cooldown yang tidak relevan.
		local root = getRoot()
		if root and findBoss(root.Position, cfg.scanRadius) then
			logForge("Cooldown dibatalkan: bos sudah terlihat")
			return
		end

		-- Auto Raid: begitu tiket cukup, TIDAK ada alasan menunggu
		-- cooldown Asura. Bukti log pemain 02:49:42: setelah Asura mati
		-- dan tiket bertambah, script tetap "menunggu cooldown" lalu
		-- menyerang Asura lagi, padahal seharusnya langsung berangkat
		-- raid. Cooldown hanya relevan bila tiket masih kurang.
		if raid and raid.farmGoalReached and raid.farmGoalReached() then
			logForge("Cooldown dibatalkan: tiket sudah cukup untuk raid")
			return
		end

		-- Catat sekali saat mulai, lalu tiap menit. Sebelumnya penantian
		-- 6 menit ini tidak menghasilkan log sama sekali, sehingga dari
		-- luar terlihat seolah script berhenti.
		if loggedAt == nil or math.floor(remain / 60) ~= loggedAt then
			loggedAt = math.floor(remain / 60)
			local resume = os.date("%H:%M", os.time() + remain)
			logForge(string.format(
				"Cooldown Asura: sisa %d:%02d (coba lagi ~%s)",
				math.floor(remain / 60), remain % 60, resume))
		end

		setStatus(string.format("Cooldown bos %d:%02d",
			math.floor(remain / 60), remain % 60))
		task.wait(1)
	end
end


-- ---------- UTIL ----------
local function antiFall(root)
	if not cfg.antiFall or not root then return end
	local limit = math.max(1, tonumber(cfg.fallLimit) or 100)
	if root.Position.Y < -limit then
		local lift = math.max(0, tonumber(cfg.fallLift) or 50)
		logForge(string.format(
			"Anti fall: Y=%.0f < -%d, diangkat ke Y=%d",
			root.Position.Y, limit, lift))
		teleportTo(Vector3.new(root.Position.X, lift, root.Position.Z))
	end
end

local function dodgeFrom(root, targetPos)
	local dir = root.Position - targetPos
	dir = Vector3.new(dir.X, 0, dir.Z)
	if dir.Magnitude < 0.01 then dir = Vector3.new(0, 0, 1) end
	local dist = math.max(1, tonumber(cfg.dodgeDist) or 40)
	teleportTo(root.Position + dir.Unit * dist + Vector3.new(0, 10, 0))
end

-- ---------- LOOP PERTARUNGAN ----------
-- Mengembalikan "kill" bila bos terbukti mati (karakter kembali ke pulau),
-- atau "fail" bila harus mengulang rute.
local function fightLoop(token)
	spawnWaitStart = os.clock()
	phase1Max = nil
	trackedBoss = nil
	lastTeleportPos = nil
	arenaPos = nil
	setPhase("TUNGGU_SPAWN")
	logForge("Pertarungan dimulai, menunggu bos di arena")

	while RUNNING and engineToken == token and gui.Parent do
		local root = getRoot()
		local hum = getHumanoid()

		if not root or not hum then
			setStatus("Menunggu karakter...")
			task.wait(1)
		elseif hum.Health <= 0 then
			-- clearHover HANYA saat pertama kali masuk state mati, bukan
			-- setiap dtk. Memanggilnya berulang menolkan kecepatan terus
			-- dan membuat karakter tersentak setelah respawn.
			if phaseName ~= "KARAKTER_MATI" then
				setPhase("KARAKTER_MATI")
				setStatus("Karakter mati, menunggu respawn...")
				logForge("Karakter mati, menunggu respawn")
				clearHover()
			end
			attacking = false
			task.wait(1)
		else
			antiFall(root)

			-- Setelah respawn dari state mati, mulai ulang dari scan awal
			-- tetapi PERTAHANKAN phase1Max supaya transisi fase 2 yang
			-- sudah terjadi tidak salah dibaca sebagai fase 1 lagi.
			if phaseName == "KARAKTER_MATI" then
				trackedBoss = nil
				lastTeleportPos = nil
				spawnWaitStart = os.clock()
				setPhase("TUNGGU_SPAWN")
				logForge("Karakter hidup lagi, memindai bos dari awal")
			end

			-- Dodge: menjauh saat HP karakter rendah.
			-- Ambang HP diatur slider "Dodge di HP".
			local dodgePct = math.clamp(tonumber(cfg.dodgeHp) or 25, 1, 99) / 100
			if cfg.dodge and hum.Health / math.max(hum.MaxHealth, 1) < dodgePct then
				local bossNow = findBoss(root.Position, cfg.scanRadius)
				local bp = bossPart(bossNow)
				if bp then
					dodgeFrom(root, bp.Position)
					setStatus(string.format("Dodge aktif (HP karakter %.0f%%)",
						(hum.Health / math.max(hum.MaxHealth, 1)) * 100))
					task.wait(0.5)
				else
					task.wait(0.2)
				end
			else
				local boss, _ = resolveBoss(root.Position)

				if phaseName == "TUNGGU_SPAWN" then
					if boss then
						local bh = bossHum(boss)
						trackedBoss = boss
						-- Simpan titik arena saat bos pertama terlihat. Dipakai
						-- untuk mengenali "karakter sudah dipindah ke pulau".
						if not arenaPos then
							arenaPos = root.Position
						end
						if phase1Max and bh and bh.MaxHealth > phase1Max * 1.5 then
							-- Boss muncul lagi dalam fase 2 (transisinya tidak
							-- sempat tertangkap sebelum model dihapus).
							setPhase("FIGHT_FASE_2")
							logForge(string.format(
								"Boss muncul lagi di fase 2: %s (MaxHealth %s)",
								boss.Name, fmtHealth(bh.MaxHealth)))
						else
							phase1Max = bh and bh.MaxHealth or nil
							setPhase("FIGHT_FASE_1")
							logForge(string.format("Boss terdeteksi: %s (MaxHealth %s)",
								boss.Name, fmtHealth(phase1Max or 0)))
						end
					elseif os.clock() - spawnWaitStart > SPAWN_TIMEOUT then
						setStatus("Boss tidak muncul, ulangi rute...")
						logForge("Boss tidak muncul dalam " .. SPAWN_TIMEOUT .. " detik")
						return "fail"
					else
						setStatus("Menunggu boss spawn...")
						task.wait(1)
					end

				elseif phaseName == "FIGHT_FASE_1" or phaseName == "FIGHT_FASE_2" then
					if not boss then
						-- Bos tidak terlihat dalam radius. Periksa referensi
						-- terakhir: kalau masih hidup, berarti hanya menjauh
						-- (terkena knockback / lari) -> kejar, JANGAN anggap mati.
						local stillAlive = trackedBoss ~= nil
							and trackedBoss.Parent ~= nil
							and (function()
								local h = bossHum(trackedBoss)
								return h and h.Health > 0
							end)()

						if stillAlive then
							-- Boss masih hidup tapi di luar radius scan.
							-- Jangan teleport: karakter dibiarkan di tempat,
							-- pengguna yang mengatur posisi sendiri.
							setStatus("Boss di luar radius, mendekat manual...")
							task.wait(0.5)
						else
							-- Model benar-benar dihapus. Bisa berarti transisi
							-- fase (model baru dibuat) atau bos mati (server
							-- akan memindahkan karakter ke pulau utama).
							-- PRD: pembeda andal = TELEPORT PULANG, jadi jangan
							-- putuskan kill di sini.
							clearHover()
							attacking = false
							trackedBoss = nil
							lastTeleportPos = nil
							respawnStart = os.clock()
							setPhase("TUNGGU_RESPAWN")
							logForge("Boss hilang, menunggu model baru atau teleport pulang")
						end
					else
						trackedBoss = boss
						local bh = bossHum(boss)
						local bp = bossPart(boss)
						if bh then
						end

						-- Deteksi transisi: MaxHealth naik jadi 2x fase 1.
						if bh and phase1Max and bh.MaxHealth > phase1Max * 1.5
							and phaseName == "FIGHT_FASE_1" then
							setPhase("FIGHT_FASE_2")
							logForge(string.format(
								"Transisi fase 2: MaxHealth %s -> %s",
								fmtHealth(phase1Max), fmtHealth(bh.MaxHealth)))
						end

						-- Fase 1 juga bisa selesai bila HP <= 25% (tanpa MaxHealth berubah).
						if phaseName == "FIGHT_FASE_1" and bh and phase1Max
							and bh.Health <= phase1Max * 0.25 then
							setPhase("FIGHT_FASE_2")
							logForge(string.format("HP boss %.0f%% -> fase 2",
								(bh.Health / phase1Max) * 100))
						end

						-- Melayang menghampiri bos bila di luar jangkauan.
						if bp then
							local dx, dz = root.Position.X - bp.Position.X, root.Position.Z - bp.Position.Z
							local horizontal = math.sqrt(dx * dx + dz * dz)
							local engaged = false

							if cfg.glide then
								engaged = glideToBoss(root, hum, bp.Position)
							end

							-- Pegang senjata begitu mendekat, supaya siap ayun.
							local tool = nil
							if cfg.autoWeapon then
								tool = weapon.equip()
							end

							if engaged then
								-- Sudah di atas bos: ayun bila diizinkan.
								if cfg.autoSwing then
									if not tool then
										setStatus(phaseName .. ": senjata tidak ditemukan di Backpack")
									else
										if os.clock() - lastSwingAt >= cfg.swingDelay then
											lastSwingAt = os.clock()
											weapon.swing()
										end
										setStatus(string.format("%s: menyerang %s (%s)",
											phaseName, boss.Name, tool.Name))
									end
								else
									setStatus(string.format("%s: %s (HP %s/%s, siap serang)",
										phaseName, boss.Name,
										fmtHealth(bh and bh.Health or 0),
										fmtHealth(bh and bh.MaxHealth or 0)))
								end
								task.wait(0.05)
							else
								setStatus(string.format("%s: %s (HP %s/%s, jarak %d)",
									phaseName, boss.Name,
									fmtHealth(bh and bh.Health or 0),
									fmtHealth(bh and bh.MaxHealth or 0),
									math.floor(horizontal)))
								task.wait(0.08)
							end
						else
							setStatus(phaseName .. ": " .. boss.Name .. " (posisi tidak terbaca)")
							task.wait(0.3)
						end
					end

				elseif phaseName == "TUNGGU_RESPAWN" then
					-- Bos bisa muncul lagi (fase 2 / model dibuat ulang) atau
					-- karakter sudah dipindah server ke pulau utama (kill).
					-- clearHover cukup sekali saat masuk state; memanggilnya
					-- tiap 0,5 detik menolkan kecepatan terus-menerus dan
					-- membuat karakter tersentak/berjalan.
					attacking = false
					local elapsed = os.clock() - respawnStart
					local homeDistance = distanceToPortal(root)
					-- Utamakan acuan titik arena (pasti benar). Koordinat portal
					-- hanya dipakai bila titik arena belum tercatat.
					local wentHome
					if arenaPos then
						wentHome = movedAwayFromArena(root)
					else
						wentHome = homeDistance < RETURN_MAX_DISTANCE
					end

					if boss then
						-- Bos hidup mengalahkan sinyal lain: jangan pernah
						-- menghitung kill saat masih ada bos.
						local bh = bossHum(boss)
						local isPhase2 = bh and phase1Max and bh.MaxHealth > phase1Max * 1.5
						trackedBoss = boss
						if isPhase2 then
							setPhase("FIGHT_FASE_2")
							logForge("Boss muncul lagi di fase 2, lanjut serang")
						else
							setPhase("FIGHT_FASE_1")
							logForge("Boss muncul lagi (fase 1), lanjut serang")
						end
					elseif wentHome then
						kills = kills + 1
						setPhase("SELESAI")
						-- Sudah pulang: hapus penanda arena Asura supaya
						-- Auto Raid boleh membaca tas lagi di pulau.
						if raid then raid.asuraEntered = false end
						if setKillText then setKillText(kills) end
						logForge(string.format(
							"Boss defeated (total %d), kembali ke pulau (jarak portal %.0f)",
							kills, homeDistance))
						return "kill"
					elseif elapsed > RETURN_TIMEOUT then
						-- Tidak ada bos baru dan karakter tidak pindah. Kill
						-- TIDAK dihitung: satu-satunya bukti sah adalah
						-- teleport pulang (PRD).
						setPhase("SELESAI")
						setStatus("Timeout: bos hilang, teleport pulang tidak terdeteksi")
						logForge(string.format(
							"Timeout %.0fs: bos hilang tanpa teleport pulang (kill tidak dihitung)",
							elapsed))
						return "fail"
					else
						setStatus(string.format(
							"Menunggu bos/teleport pulang (%.0fs)...", elapsed))
						task.wait(0.5)
					end
				end
			end
		end
	end

	attacking = false
	clearHover()
	return "fail"
end


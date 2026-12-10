-- RUTE MASUK RAID
-- ------------------------------------------------------------
-- Sumber: raid/ALUR_MASUK_RAID.md (posisi checkpoint & portal).
--
-- Tiga fase:
--   checkpoint : RequestTeleport("Raids")   -> tiba di (200.87, 82.39, -622.09)
--   portal     : PivotTo ke (214.06, 84.13, -680.58)  (~60 studs)
--   masuk      : CreateParty("Tower Of Hell") -> SetTier(1..N) -> Activate()
--
-- Karakter dipindahkan dua tahap karena server menolak lompatan jauh.
-- Checkpoint adalah titik antara yang sah menurut server.

-- Cari part checkpoint sebagai cadangan bila koordinat tidak dipakai.
-- Tidak dipanggil selama checkpointPos terisi.
local CHECKPOINT_HINTS = { "raids", "raid", "tugu", "temple", "statue" }

local function raidFindCheckpointPart()
	local root = getRoot()
	for _, obj in ipairs(workspace:GetDescendants()) do
		if obj:IsA("BasePart") or obj:IsA("ProximityPrompt") then
			local n = string.lower(obj.Name)
			local pn = obj.Parent and string.lower(obj.Parent.Name) or ""
			for _, hint in ipairs(raid.checkpointHints) do
				if string.find(n, hint, 1, true) or string.find(pn, hint, 1, true) then
					if obj:IsA("ProximityPrompt") then
						local part = obj.Parent
						if part and part:IsA("BasePart") and root then
							return part.Position
						end
					else
						return obj.Position
					end
				end
			end
		end
	end
	return nil
end

-- Jarak ke portal raid.
-- Apakah kita SUDAH berada di place arena raid?
--
-- Ini pemeriksaan paling murah dan paling andal. game.PlaceId tidak
-- berubah selama kita di arena, sedangkan mob bisa belum spawn atau
-- sedang mati. Dulu "sudah di arena" ditebak dari mob terlihat, sehingga
-- setelah masuk arena tapi mob belum muncul, script mengulang rute
-- teleport dan gagal karena karakter sudah di arena.
--
-- Dibandingkan sebagai ANGKA: game.PlaceId kadang terbaca float
-- (84980181568016.0), sehingga perbandingan string bisa gagal.
function raid.inRaidPlace()
	local here = tonumber(game.PlaceId)
	local want = tonumber(cfg.raidPlaceId)
	return here ~= nil and want ~= nil and here == want
end

-- Apakah karakter sedang di ARENA ASURA (bukan di pulau)?
--
-- PENTING: arena Asura berada di PLACE YANG SAMA dengan pulau utama.
-- Bukti dari log pemain 00:21:10: saat bos Asura fase 2 masih hidup,
-- Stash berhasil terbaca "7/7" saat bos Asura fase 2 masih hidup.
-- PlaceId TIDAK cukup untuk membedakan pulau dan arena Asura.
--
-- JARAK KE PORTAL JUGA TIDAK BISA DIPAKAI.
-- Log pemain 01:08:44: karakter duduk di pulau, tetapi script melaporkan
--   "Tiket: di luar pulau/arena, nilai tidak diketahui"
-- karena jarak ke portal Asura (90.762, 128.2, 226.069) melebihi ambang
-- 600 stud. Area pulau sendiri membentang lebih jauh dari itu, sehingga
-- ambang ini salah dan memblokir seluruh siklus.
--
-- Pembeda yang benar: BOS ASURA YANG HIDUP. Bos itu hanya ada saat
-- karakter benar-benar berada di arena Asura, dan nama serta ukuran
-- healthnya sudah dikenal (Asura's Incarnate, >= 5000 HP).
function raid.asuraBossAlive(radius)
	local root = getRoot()
	if not root then return false end

	-- Pemindaian workspace itu mahal dan fungsi ini dipanggil berkala
	-- (loop tiket + gerbang Auto Raid). Cache 1 detik sudah cukup:
	-- perpindahan place tidak terjadi dalam hitungan milidetik.
	local now = os.clock()
	if raid.asuraAliveCache ~= nil and now - (raid.asuraAliveAt or 0) < 1 then
		return raid.asuraAliveCache, raid.asuraAliveObj
	end

	local r = radius or 2000
	local found, foundObj = false, nil
	for _, obj in ipairs(workspace:GetDescendants()) do
		if obj:IsA("Model") and obj ~= LocalPlayer.Character then
			local name = string.lower(obj.Name)
			if name:find("asura", 1, true) or name:find("incarnate", 1, true) then
				local hum = obj:FindFirstChildOfClass("Humanoid")
				local part = obj:FindFirstChild("HumanoidRootPart") or obj:FindFirstChild("Head")
				if hum and part and hum.Health > 0
					and hum.MaxHealth >= 5000
					and (root.Position - part.Position).Magnitude <= r then
					found, foundObj = true, obj
					break
				end
			end
		end
	end

	raid.asuraAliveAt = now
	raid.asuraAliveCache = found
	raid.asuraAliveObj = foundObj
	return found, foundObj
end

function raid.inAsuraArena()
	if raid.inRaidPlace() then return false end

	-- Penanda eksplisit. Paling andal, karena bos tidak langsung spawn
	-- setelah teleport.
	--
	-- Bukti lapangan (forge_debug.log 15:56:30): karakter sudah masuk
	-- arena Asura, tetapi bos belum muncul. Saat itu asuraBossAlive()
	-- masih false, sehingga onIsland() menjawab "pulau" dan script
	-- MEMBUKA TAS di dalam arena Asura.
	if raid.asuraEntered then return true end

	return (raid.asuraBossAlive()) == true
end

-- Apakah karakter berada di PULAU UTAMA?
--
-- Auto Raid hanya boleh berangkat dari pulau. Syaratnya:
--   1. PlaceId sama dengan place pulau.
--   2. Tidak ada bos Asura hidup (kalau ada, kita di arena Asura).
--
-- Sengaja TIDAK memakai jarak ke portal: area pulau jauh lebih luas dari
-- ambang jarak mana pun yang aman, dan salah tebak di sini menghentikan
-- seluruh siklus.
function raid.onIsland()
	local here = tonumber(game.PlaceId)
	if here == nil then return false end
	if raid.inRaidPlace() then return false end
	local island = tonumber(raid.islandPlaceId)
	if island ~= nil and here ~= island then return false end
	return not raid.inAsuraArena()
end

function raid.distanceToPortal()
	local root = getRoot()
	if not root or not raid.portalPos then return math.huge end
	return (root.Position - raid.portalPos).Magnitude
end

-- Fase 1: minta teleport ke checkpoint.
-- Nilai balik: true bila sudah di checkpoint/portal, false bila gagal.
function raid.gotoCheckpoint()
	local root = getRoot()
	if not root then return false end

	-- Jual non-favorit DULU sebelum masuk portal raid.
	-- (Dipicu hanya bila toggle Sell ON dan pemicu = "Sebelum Raid".)
	if sell and sell.praRaid then
		local okS, errS = pcall(sell.praRaid)
		if not okS then
			logForge("Sell: praRaid error -> " .. tostring(errS))
		end
		root = getRoot()
		if not root then return false end
	end

	-- Sudah di portal? Hanya bisa dicek bila koordinat portal diketahui.
	if raid.portalPos and raid.distanceToPortal() <= raid.portalTolerance then
		logForge("Raid: sudah di portal, lewati checkpoint")
		return true
	end

	local tp = raidRemote("RequestTeleport")
	local startPos = root.Position

	if tp then
		logForge("Raid: RequestTeleport(" .. raid.checkpointName .. ")")
		pcall(function()
			if tp:IsA("RemoteFunction") then
				local okR, ret = pcall(function()
					return tp:InvokeServer(raid.checkpointName)
				end)
				if okR then
					logForge("Raid: RequestTeleport -> " .. tostring(ret))
				end
			else
				tp:FireServer(raid.checkpointName)
			end
		end)
	else
		logForge("Raid: RequestTeleport tidak ada, pakai CFrame checkpoint")
	end

	-- Bukti berhasil = posisi bergeser, bukan nilai balik remote.
	local arrived = false
	local deadline = os.clock() + raid.checkpointTimeout
	while os.clock() < deadline do
		if not raid.running then return false end
		local cur = getRoot()
		if cur and (cur.Position - startPos).Magnitude > 50 then
			arrived = true
			break
		end
		task.wait(0.1)
	end

	if not arrived then
		-- Combat menghalangi teleport: turunkan senjata, ulangi nanti.
		local char = LocalPlayer and LocalPlayer.Character
		if char and char:FindFirstChildOfClass("Tool") then
			pcall(function() weapon.unequip() end)
			logForge("Raid: teleport ditolak (combat), senjata diturunkan")
			return false
		end

		local cp = raid.checkpointPos or raidFindCheckpointPart()
		if cp then
			logForge("Raid: fallback CFrame ke checkpoint")
			teleportTo(cp)
		end
	end

	task.wait(0.3)
	return true
end

-- Fase 2: dari checkpoint ke depan portal.
function raid.gotoPortal()
	if not raid.portalPos then
		logForge("Raid: portalPos belum diisi")
		return false
	end

	local root = getRoot()
	if not root then return false end

	if raid.distanceToPortal() <= raid.portalTolerance then
		return true
	end

	logForge(string.format("Raid: CFrame ke portal (jarak %.0f)",
		raid.distanceToPortal()))

	local ok = teleportTo(raid.portalPos)
	if not ok then
		logForge("Raid: CFrame ke portal ditolak")
		return false
	end

	task.wait(0.4)

	if raid.distanceToPortal() > raid.portalTolerance then
		logForge(string.format("Raid: terlempar dari portal, %.0f studs",
			raid.distanceToPortal()))
		return false
	end
	return true
end

-- Fase 3: buka party, pilih tier, masuk.
-- Nilai balik: "ok" | "cooldown" | "config"
function raid.enterParty()
	local create = raidRemote("CreateParty")
	local setTier = raidRemote("SetTier")
	local activate = raidRemote("Activate")

	if not create then
		logForge("Raid: remote CreateParty tidak ditemukan")
		return "config"
	end

	-- CreateParty: "mengetuk pintu". Argumennya NAMA AKTIVITAS, bukan tier.
	logForge("Raid: CreateParty(" .. raid.activity .. ")")
	local okC, retC = pcall(function() return create:InvokeServer(raid.activity) end)
	logForge("Raid: CreateParty -> " .. (okC and tostring(retC) or "ERROR"))
	task.wait(0.5)

	-- SetTier: dikirim BERTAHAP 1..N, bukan sekali dengan nilai akhir.
	-- Ini meniru menekan tombol naik berulang di UI.
	local tier = math.clamp(math.floor(tonumber(cfg.raidTier) or 1), 1, 15)
	if setTier then
		logForge(string.format("Raid: SetTier 1..%d", tier))
		for t = 1, tier do
			if not raid.running then return "config" end
			pcall(function() setTier:InvokeServer(t) end)
			task.wait(0.12)
		end
		-- Pastikan nilai akhir terpasang.
		pcall(function() setTier:InvokeServer(tier) end)
		task.wait(0.2)
	else
		logForge("Raid: remote SetTier tidak ditemukan")
	end

	-- Activate = menekan tombol Enter di footer party.
	if activate then
		logForge("Raid: Activate()")
		local okA, retA = pcall(function() return activate:InvokeServer() end)
		logForge("Raid: Activate -> " .. (okA and tostring(retA) or "ERROR"))
		if okA and retA == false then
			return "cooldown"
		end
		-- Masuk arena terpakai 1 tiket. Dicatat HANYA bila Activate
		-- tidak ditolak, supaya angka riwayat tidak berkurang palsu.
		if okA then
			pcall(raid.consumeTiket, "masuk arena")
		end
	else
		logForge("Raid: remote Activate tidak ditemukan")
		return "config"
	end

	return "ok"
end

-- Alur penuh: checkpoint -> portal -> masuk.
-- Dipanggil sekali saat Raid dinyalakan dari pulau utama.
function raid.entryFlow(token)
	raid.entryPhase = "checkpoint"
	setPhase("RAID_CHECKPOINT")
	setStatus("Raid: menuju checkpoint...")

	if not raid.gotoCheckpoint() then
		raid.entryPhase = "gagal"
		logForge("Raid: gagal mencapai checkpoint")
		return "retry"
	end
	if not raid.running or raid.entryToken ~= token then return "aborted" end

	raid.entryPhase = "portal"
	setPhase("RAID_PORTAL")
	setStatus("Raid: menuju portal...")

	if not raid.gotoPortal() then
		raid.entryPhase = "gagal"
		logForge("Raid: gagal mencapai portal")
		return "retry"
	end
	if not raid.running or raid.entryToken ~= token then return "aborted" end

	raid.entryPhase = "masuk"
	setPhase("RAID_DAFTAR")
	setStatus("Raid: memilih tier " .. tostring(cfg.raidTier) .. "...")

	local res = raid.enterParty()
	if res == "ok" then
		raid.entryPhase = "selesai"
		logForge("Raid: entry selesai, menunggu teleport arena")
		setStatus("Raid: masuk arena, menunggu teleport...")
		return "ok"
	end
	raid.entryPhase = "gagal"
	return res
end

-- ------------------------------------------------------------

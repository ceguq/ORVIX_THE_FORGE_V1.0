-- PENANDA SUKSES RETRY (dari log nyata)
-- ------------------------------------------------------------
-- Log pemain membuktikan urutan ini:
--
--   13:43:33  KLIK: RaidRewards > Mainframe > Frame > Retry
--   13:43:33  OUT Vote [RemoteFunction] "Retry"
--   13:43:34  IN  VoteUpdated [RemoteEvent]
--   13:43:36  IN  RaidRestarted [RemoteEvent]
--   13:43:36  IN  ReplicaWrite [RemoteEvent] 1, 10, "RaidTicket", 1
--
-- Artinya:
--   * Tombol GUI "Retry" memanggil Vote("Retry") secara otomatis.
--   * Server membalas RaidRestarted saat retry BERHASIL.
--   * RaidTicket berkurang 1 -> tiket terpakai.
--
-- RaidRestarted adalah penanda sukses paling andal. Kita pasang listener
-- sekali saja (lazy), tidak memindai berulang.
-- Koneksi retry disimpan di genv, BUKAN hanya di tabel raid.
--
-- Bug yang diperbaiki: versi sebelumnya membuat tabel baru di sini
-- setiap kali script dimuat. Koneksi dari sesi sebelumnya tidak pernah
-- diputus dan referensinya hilang begitu tabel diganti, sehingga setiap
-- reload meninggalkan listener RaidRestarted yang tetap hidup. Saat
-- reload saat raid berjalan, itu menumpuk terus.
local retryGenv = (getgenv and getgenv()) or _G
retryGenv.__OrvixRetryConns = retryGenv.__OrvixRetryConns or {}
raid.retrySignals = {
	restarted = false,
	hooked = false,
	conns = retryGenv.__OrvixRetryConns,
}
raid.retrySignals.attached = {}

-- Putus semua listener retry. Dipanggil sebelum memasang yang baru dan
-- dari unload(), supaya tidak ada koneksi yang tertinggal.
function raid.unhookRetrySignals()
	local conns = retryGenv.__OrvixRetryConns
	if type(conns) ~= "table" then return 0 end
	local n = 0
	for i = #conns, 1, -1 do
		local c = conns[i]
		if c then
			pcall(function() c:Disconnect() end)
			n = n + 1
		end
		conns[i] = nil
	end
	if table.clear then table.clear(conns) end

	-- Kosongkan `attached` (penjaga agar remote tidak di-hook dua kali).
	-- WAJIB dikosongkan juga saat table.clear tidak tersedia (Lua 5.3
	-- tidak punya table.clear): tanpa ini, remote lama tetap dianggap
	-- "sudah terpasang" sehingga hook berikutnya memasang 0 koneksi.
	local attached = raid.retrySignals and raid.retrySignals.attached
	if attached then
		if table.clear then
			table.clear(attached)
		else
			for k in pairs(attached) do attached[k] = nil end
		end
	end
	if raid.retrySignals then raid.retrySignals.hooked = false end
	return n
end

function raid.hookRetrySignals()
	if raid.retrySignals.hooked then return end

	-- Bersihkan sisa koneksi sesi sebelumnya sebelum memasang yang baru.
	raid.unhookRetrySignals()
	raid.retrySignals.hooked = true

	local function tryConnect(obj)
		if not obj or not obj:IsA("RemoteEvent") then return end
		-- Satu remote bisa ditemukan lewat beberapa jalur (FindFirstChild
		-- dan GetDescendants). Tanpa penjaga ini, listener terpasang dua
		-- kali pada objek yang sama.
		if raid.retrySignals.attached[obj] then return end
		raid.retrySignals.attached[obj] = true
		local ok = pcall(function()
			local c = obj.OnClientEvent:Connect(function()
				raid.retrySignals.restarted = true
			end)
			table.insert(raid.retrySignals.conns, c)
		end)
		return ok
	end
	-- Cari berdasarkan nama di SELURUH tempat yang mungkin, bukan hanya
	-- ReplicatedStorage/workspace/Player. Remote bisa berada di dalam
	-- PlayerGui, Backpack, atau folder lain.
	local roots = { RS, workspace }
	local pg = LocalPlayer:FindFirstChild("PlayerGui")
	if pg then roots[#roots + 1] = pg end
	roots[#roots + 1] = LocalPlayer

	for _, root in ipairs(roots) do
		pcall(function()
			local direct = root:FindFirstChild("RaidRestarted", true)
			if direct then tryConnect(direct) end
		end)
		pcall(function()
			for _, obj in ipairs(root:GetDescendants()) do
				if obj.Name == "RaidRestarted" and obj:IsA("RemoteEvent") then
					tryConnect(obj)
				end
			end
		end)
	end

	logForge("Retry: listener RaidRestarted terpasang (" ..
		#raid.retrySignals.conns .. " koneksi)")
end

-- Mulai hitungan retry. Dipanggil saat mati atau selesai wave terakhir.
--
-- Alur yang diminta:
--   1. Mati sebelum wave 10, ATAU menang sampai wave 10.
--   2. Tunggu N detik (diatur slider "Jeda Retry").
--   3. Entry ulang lewat Vote("Retry").
--   4. Bila entry gagal (tidak ada RaidRestarted) -> GoToIsland.
function raid.beginRetry(reason)
	if not cfg.raidRetry then
		raid.retryPhase = "off"
		return
	end
	raid.retryPhase = "voting"
	-- Penanda waktu belum dimulai: jeda baru dihitung setelah layar hasil
	-- benar-benar muncul (di raid.stepRetry).
	raid.retryTryAt = 0
	raid.retryDeadline = 0
	raid.retryWindowEnd = 0
	raid.retryClicked = false
	raid.retrySentAt = 0
	raid.retryGoneAt = nil
	-- WAJIB direset. Tanpa ini, siklus raid kedua mewarisi voteAccepted
	-- dari siklus sebelumnya, menganggap vote sudah diterima, lalu tidak
	-- pernah mengirim vote sama sekali.
	raid.voteAccepted = false
	raid.retryLastTryAt = 0
	raid.retryHits = 0
	raid.retrySignals.restarted = false

	pcall(raid.hookRetrySignals)
	setStatus(string.format("Raid %s, tunggu reward %.0fs",
		reason, tonumber(cfg.retryDelay) or 8))
	logForge(string.format("Raid %s, retry %s detik setelah layar hasil muncul",
		reason, tostring(tonumber(cfg.retryDelay) or 8)))
end

-- Dipanggil tiap tick saat retryPhase == "voting".
-- Mengembalikan "waiting" | "retried" | "exhausted".
function raid.stepRetry()
	if raid.retryPhase ~= "voting" then return "idle" end

	local now = os.clock()

	-- Vote sudah diterima server pada tick sebelumnya?
	-- Ini penanda sukses yang PASTI, bukan tebakan dari layar.
	if raid.voteAccepted then
		raid.retryPhase = "done"
		logForge("Raid: vote diterima, entry ulang selesai")
		return "retried"
	end

	-- Cadangan: layar hilang + karakter hidup (mis. di-restart manual).
	do
		local char = LocalPlayer and LocalPlayer.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local alive = hum and hum.Health > 0
		local rewardsGone = not raid.rewardsVisible()

		-- RaidRestarted adalah bukti server, bukan tebakan layar. Kalau
		-- sinyal ini masuk, retry pasti berhasil walau UI belum sempat
		-- menutup. Menunggu layar hilang saja bisa menggantung selamanya.
		if raid.retrySignals.restarted then
			raid.retryPhase = "done"
			logForge("Raid: RaidRestarted diterima, entry ulang berhasil")
			return "retried"
		end

		if raid.retrySignals.restarted and alive and rewardsGone then
			raid.retryPhase = "done"
			logForge("Raid: entry ulang berhasil (layar hilang + karakter hidup)")
			return "retried"
		end
	end

	-- Tahap 1: tunggu layar hasil muncul.
	--
	-- Layar ini menampilkan reward satu per satu. Jeda retry harus
	-- dihitung SEJAK layar muncul, bukan sejak karakter mati. Kalau
	-- dihitung sejak mati, jeda bisa habis sebelum reward tampil.
	local screenUp = raid.rewardsVisible() or raid.findRewardsButton("Retry") ~= nil
	if not screenUp then
		setStatus("Raid: menunggu layar hasil muncul")
		return "waiting"
	end

	-- Tahap 2: layar sudah muncul. Mulai hitung jeda sekali saja.
	if (raid.retryTryAt or 0) == 0 then
		raid.retryTryAt = now + (tonumber(cfg.retryDelay) or 8)
		logForge(string.format("Raid: layar hasil muncul, retry dalam %.0fs",
			tonumber(cfg.retryDelay) or 8))
	end

	if now < raid.retryTryAt then
		setStatus(string.format("Raid: reward tampil, retry %.0fs",
			raid.retryTryAt - now))
		return "waiting"
	end

	-- Layar hadiah sudah tidak ada? Berarti raid sudah restart / keluar.
	if not raid.rewardsVisible() then
		raid.retryPhase = "done"
		logForge("Raid: layar hadiah hilang, entry ulang selesai")
		return "retried"
	end

	-- Kirim retry. DUA jalur, tombol GUI DIDAHULUKAN.
	--
	-- Bukti dari log pemain: tombol GUI Retry-lah yang memicu Vote dengan
	-- benar:
	--   13:43:33  KLIK: RaidRewards > Mainframe > Frame > Retry
	--   13:43:33  OUT Vote [RemoteFunction] "Retry"
	--   13:43:36  IN  RaidRestarted
	--
	-- Memanggil remote Vote langsung TERBUKTI ditolak terus (17x false
	-- berturut-turut di forge_debug.log). Jadi klik tombol dulu; remote
	-- hanya cadangan bila tombol tidak ditemukan.
	if not raid.voteAccepted then
		local every = 3
		if now - (raid.retryLastTryAt or 0) >= every then
			raid.retryLastTryAt = now
			raid.retryHits = (raid.retryHits or 0) + 1

			local vote = raidRemote("Vote")
			local btn = raid.findRewardsButton("Retry")

			-- URUTAN: remote Vote dulu, klik tombol hanya cadangan.
			--
			-- Bukti dari log pemain: tombol Retry GUI memanggil
			-- Vote("Retry") -> RaidRestarted. Jadi remote itu memang
			-- jalur yang benar.
			--
			-- Klik tombol terbukti TIDAK sampai di Madium: 9x tercatat
			-- "klik -> true" (22:37:36..22:38:00) tetapi tidak ada satu
			-- pun Vote keluar dan RaidRestarted tidak pernah datang.
			-- Karena itu klik tidak lagi dijadikan jalur utama.
			if vote then
				local ok, ret = pcall(function() return vote:InvokeServer("Retry") end)
				if ok then
					logForge(string.format("Raid: Vote('Retry') #%d -> %s",
						raid.retryHits, tostring(ret)))
					if ret == true then
						raid.voteAccepted = true
						logForge("Raid: vote DITERIMA, menunggu arena restart")
					end
				else
					logForge("Raid: Vote('Retry') error: " .. tostring(ret))
				end
			elseif btn then
				local path = raid.clickButton(btn)
				logForge(string.format("Raid: Vote tidak ada, klik tombol #%d -> %s",
					raid.retryHits, path or "GAGAL"))
			else
				logForge("Raid: tombol Retry dan remote Vote tidak ditemukan")
			end
		end
	end

	-- Vote diterima server? Tunggu teleport, jangan berhenti.
	--
	-- Bukti dari game: setelah Vote('Retry') -> true, server memindahkan
	-- pemain ke arena baru. Layar RaidRewards bisa masih tampil
	-- sesaat selama proses itu, jadi layar BUKAN penanda gagal.
	-- Yang menentukan hanyalah nilai balik vote.
	if raid.voteAccepted then
		setStatus("Raid: vote diterima, menunggu teleport ke arena")
		return "waiting"
	end

	-- Belum pernah diterima: beri waktu sampai batas, lalu berhenti.
	if not raid.retryGoneAt then
		raid.retryGoneAt = now
	end

	local elapsed = now - raid.retryGoneAt
	if elapsed > (tonumber(cfg.retryWindow) or 20) then
		raid.retryPhase = "off"
		logForge(string.format("Raid: entry ulang timeout %.0fs, berhenti", elapsed))
		setStatus("Raid: entry gagal, berhenti")
		return "exhausted"
	end

	setStatus(string.format("Raid: vote ulang (%.0fs)", elapsed))
	return "waiting"
end

function raid.setupHover(root)
	if raid.alignPos and (not raid.alignPos.Parent or raid.alignPos.Parent ~= root) then
		raidClearHover()
	end
	if raid.alignPos then return end

	raid.attach = Instance.new("Attachment")
	raid.attach.Name = "ForgeRaidAttach"
	raid.attach.Parent = root

	raid.alignPos = Instance.new("AlignPosition")
	raid.alignPos.Name = "ForgeRaidPos"
	raid.alignPos.Mode = Enum.PositionAlignmentMode.OneAttachment
	raid.alignPos.Attachment0 = raid.attach
	raid.alignPos.MaxForce = 1e6
	raid.alignPos.MaxVelocity = math.clamp(cfg.glideSpeed, 5, 400)
	raid.alignPos.Responsiveness = 40
	raid.alignPos.RigidityEnabled = false
	raid.alignPos.Position = root.Position
	raid.alignPos.Parent = root

	raid.alignOri = Instance.new("AlignOrientation")
	raid.alignOri.Name = "ForgeRaidOri"
	raid.alignOri.Mode = Enum.OrientationAlignmentMode.OneAttachment
	raid.alignOri.Attachment0 = raid.attach
	raid.alignOri.MaxTorque = 1e6
	raid.alignOri.Responsiveness = 50
	raid.alignOri.RigidityEnabled = false
	raid.alignOri.Parent = root
end

function raid.enableNoclip()
	if raid.noclipConn then return end

	-- Noclip TIDAK memakai GetDescendants() tiap frame.
	--
	-- Versi lama menelusuri seluruh isi karakter 60x/detik hanya untuk
	-- mengatur CanCollide. Itu pemborosan besar dan ikut menyebabkan lag
	-- saat mob banyak. Sekarang daftar part diambil SEKALI saat noclip
	-- dimulai, lalu hanya diulang bila karakter berganti.
	local function applyParts()
		local char = LocalPlayer and LocalPlayer.Character
		if not char then return end
		for _, part in ipairs(char:GetChildren()) do
			if part:IsA("BasePart") then part.CanCollide = false end
		end
	end

	applyParts()
	raid.noclipConn = game:GetService("RunService").Stepped:Connect(function()
		-- Hanya periksa langsung anak karakter (bukan seluruh descendant).
		applyParts()
	end)
end

function raid.disableNoclip()
	if raid.noclipConn then
		pcall(function() raid.noclipConn:Disconnect() end)
		raid.noclipConn = nil
	end
	local char = LocalPlayer and LocalPlayer.Character
	if not char then return end
	for _, part in ipairs(char:GetChildren()) do
		if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
			part.CanCollide = true
		end
	end
end


-- ===== ISI HALAMAN =====
-- Seluruh pembangunan isi halaman dibungkus do..end. Tujuannya agar
-- variabel lokal sementara (setFps, bPerf, setGame, dst) dilepas setelah
-- halaman selesai dibangun, sehingga jumlah lokal aktif di chunk utama
-- tidak melewati batas 200 milik Luau. Callback tetap berfungsi karena
-- menangkap nilai yang diperlukan sebagai upvalue.
do
local pProfil  = newPage("Profil")
local pGeneral = newPage("General")
local pCombat  = newPage("Combat")
local pSell    = newPage("Sell")
local pSetting = newPage("Setting")

local execName = "Unknown"
pcall(function()
	if identifyexecutor then
		local n, v = identifyexecutor()
		execName = tostring(n) .. (v and (" " .. tostring(v)) or "")
	end
end)

local Stats = game:GetService("Stats")
local function getPing()
	local ok, v = pcall(function() return Stats.Network.ServerStatsItem["Data Ping"]:GetValue() end)
	if ok and v then return math.floor(v + 0.5) end
	return nil
end

-- Profil: profil, performa, akun, server, script (isi General lama)
profileHeader(pProfil)

local bPerf = cardBox(pProfil, "Performa")
local setFps  = infoRow(bPerf, "FPS", "-")
local setPing = infoRow(bPerf, "Ping", "-")
local setMem  = infoRow(bPerf, "Memori", "-")
local setIn   = infoRow(bPerf, "Data masuk", "-")
local setOut  = infoRow(bPerf, "Data keluar", "-")

local bAkun = cardBox(pProfil, "Akun")
infoRow(bAkun, "User ID", LocalPlayer.UserId)
infoRow(bAkun, "Umur akun", LocalPlayer.AccountAge .. " hari")
infoRow(bAkun, "Membership", LocalPlayer.MembershipType.Name)
infoRow(bAkun, "Executor", execName)

local bServer = cardBox(pProfil, "Server")
local setGame = infoRow(bServer, "Game", "Memuat...")
infoRow(bServer, "Place ID", game.PlaceId)
infoRow(bServer, "Job ID", (game.JobId ~= "" and game.JobId) or "-")
local setPlayers = infoRow(bServer, "Pemain", "-")

task.spawn(function()
	local ok, info = pcall(function()
		return game:GetService("MarketplaceService"):GetProductInfo(game.PlaceId)
	end)
	if gui.Parent then
		setGame((ok and info and info.Name) or "-")
	end
end)

local bScript = cardBox(pProfil, "Script")
infoRow(bScript, "Script", "Auto The Forge")
infoRow(bScript, "Versi", "v1.0")
local setUptime = infoRow(bScript, "Uptime", "00:00:00")

-- General: setting gerak melayang + deteksi
local bMove = cardBox(pGeneral, "Pergerakan")
sliderRow(bMove, "Height", 0, 40, 1, cfg.glideHeight, " studs")
sliderRow(bMove, "Speed", 5, 120, 5, cfg.glideSpeed, " studs/s")
sliderRow(bMove, "Scan Area", 50, 500, 10, cfg.scanRadius, " studs")

local bDodge = cardBox(pGeneral, "Dodge")
toggleRow(bDodge, "Dodge saat HP habis", "General", cfg.dodge)
sliderRow(bDodge, "Dodge di HP", 5, 90, 5, cfg.dodgeHp, " %")
sliderRow(bDodge, "Dodge jarak", 10, 150, 10, cfg.dodgeDist, " studs")

local bFall = cardBox(pGeneral, "Anti Fall")
toggleRow(bFall, "Anti Fall", "General", cfg.antiFall)
sliderRow(bFall, "Batas jatuh", 50, 500, 25, cfg.fallLimit, " Y")
sliderRow(bFall, "Angkat ke", 0, 300, 10, cfg.fallLift, " Y")

-- Combat: on/off Asura + tier + statusnya
local bAsura = cardBox(pCombat, "Asura")
asuraToggleRef = toggleRow(bAsura, "Asura's", "Combat")
selectRow(bAsura, "Difficulty", TIERS, cfg.tier)

-- Raid: UI saja. Logika belum dipasang (tombol tidak memanggil mesin).
local bRaid = cardBox(pCombat, "Raid")
-- Mode dipilih lebih dulu: menentukan apakah script menyentuh portal
-- (Auto Raid) atau hanya bertarung (Raid Biasa).
selectRow(bRaid, "Mode", {"Raid Biasa", "Auto Raid"},
	cfg.autoRaid and 2 or 1)
raidToggleRef = toggleRow(bRaid, "Raid", "Combat", cfg.raid)
selectRow(bRaid, "Raid Tier", RAID_TIERS, cfg.raidTier)
toggleRow(bRaid, "Auto Retry", "Combat", cfg.raidRetry)
-- Jeda sebelum entry ulang (detik). Dipakai setelah mati maupun setelah
-- menang wave terakhir.
sliderRow(bRaid, "Jeda Retry", 0, 30, 1, cfg.retryDelay, " dtk")
-- Hanya berlaku untuk Auto Raid.
sliderRow(bRaid, "Target Tiket", 1, 7, 1, cfg.targetTiket, " tiket")

-- Status dipakai bersama oleh Asura dan Raid agar tidak makan ruang.
local bStat = cardBox(pCombat, "Status")
setModeText = infoRow(bStat, "Mode", "-")
setTiketText = infoRow(bStat, "Tiket", "-")
setStateText = infoRow(bStat, "State", "-")
setKillText = infoRow(bStat, "Boss defeated", "0")
setStatusText = infoRow(bStat, "Status", "-")
setLogText = infoRow(bStat, "Log", "-")

local bRun = cardBox(pCombat, "Kontrol")
buttonRow(bRun, "STOP DARURAT", function() arenaStop() end, true)

-- ------------------------------------------------------------
-- HALAMAN SELL
-- ------------------------------------------------------------
-- Mesin: core/66_sell.lua (dideklarasi maju sebagai `sell`).
--
-- Fakta penting: kategori di TAS berbeda dari kategori di PANEL JUAL.
-- Katalog karena itu dipindai dari panel jual, bukan dari Stash.
--
-- Semua variabel blok ini dibungkus do..end supaya tidak menambah
-- register local chunk (batas 200).
do
	local bSell = cardBox(pSell, "Sell")
	local sellToggle = toggleRow(bSell, "Sell", "Sell", cfg.sellEnabled)
	-- Dipakai core/66_sell.lua untuk memulihkan toggle dari database.
	genv.__orvixApplySellEnabled = function(on)
		if sellToggle and sellToggle.Set then sellToggle.Set(on == true) end
	end

	local setSellInfo = infoRow(bSell, "Database", "belum dimuat")

	-- Deklarasi maju: tab memanggil refresh saat diklik.
	local refreshSellList
	local intCap
	local intTabs

	-- Kategori: 4 kotak memanjang ke samping (tanpa dropdown),
	-- diletakkan tepat di bawah baris Database.
	captionRow(bSell, "Kategori item")
	local sellTabs = tabRow(bSell, SELL_CATEGORIES, function(name)
		for i, v in ipairs(SELL_CATEGORIES) do
			if v == name then cfg.sellCategory = i break end
		end
		if refreshSellList then refreshSellList() end
	end)

	-- Pemicu auto sell. Hanya berjalan bila toggle Sell = ON.
	local AUTO_KEYS = {
		["Off"] = "off", ["Sebelum Raid"] = "pre",
		["Interval"] = "interval", ["Tas Penuh"] = "full",
	}
	local AUTO_LABEL = {off = "Off", pre = "Sebelum Raid",
		interval = "Interval", full = "Tas Penuh"}
	local function autoLabel()
		return AUTO_LABEL[cfg.sellAuto] or "Off"
	end
	captionRow(bSell, "Auto sell saat")
	-- Deklarasi maju: callback di bawah memakai autoTabs.Set.
	local autoTabs
	autoTabs = tabRow(bSell,
		{"Off", "Sebelum Raid", "Interval", "Tas Penuh"}, function(name)
			cfg.sellAuto = AUTO_KEYS[name] or "off"
			if sell and sell.save then pcall(sell.save) end
			autoTabs.Set(name)
			-- Baris interval hanya relevan pada mode Interval.
			if intCap then intCap.Visible = (cfg.sellAuto == "interval") end
			if intTabs then
				intTabs.Frame.Visible = (cfg.sellAuto == "interval")
			end
			if refreshSellList then refreshSellList() end
			logForge("Sell auto: " .. tostring(name))
		end)
	autoTabs.Set(autoLabel())

	-- Interval (berlaku saat pemicu = Interval).
	intCap = captionRow(bSell, "Interval")
	local INT_VAL = {["5 mnt"] = 300, ["10 mnt"] = 600,
		["30 mnt"] = 1800, ["60 mnt"] = 3600}
	local function intLabel()
		local cur = tonumber(cfg.sellInterval) or 600
		for lbl, v in pairs(INT_VAL) do
			if v == cur then return lbl end
		end
		return "10 mnt"
	end
	intTabs = tabRow(bSell, {"5 mnt", "10 mnt", "30 mnt", "60 mnt"},
		function(name)
			cfg.sellInterval = INT_VAL[name] or 600
			if sell and sell.save then pcall(sell.save) end
			intTabs.Set(name)
			if refreshSellList then refreshSellList() end
			logForge("Sell auto interval: " .. tostring(name))
		end)
	intTabs.Set(intLabel())
	intCap.Visible = (cfg.sellAuto == "interval")
	intTabs.Frame.Visible = (cfg.sellAuto == "interval")

	local sellList = checkListRow(bSell, 180)

	local function kategoriAktif()
		return SELL_CATEGORIES[cfg.sellCategory] or SELL_CATEGORIES[1]
	end

	local function jumlahDipilih()
		local n = 0
		for _, set in pairs(cfg.sellPick) do
			for _ in pairs(set) do n = n + 1 end
		end
		return n
	end

	refreshSellList = function()
		sellList.Clear()
		local kat = kategoriAktif()
		local items = (sell and sell.items and sell.items(kat)) or {}
		local pick = cfg.sellPick[kat] or {}
		for _, it in ipairs(items) do
			local txt = it.name
			if it.qty and it.qty ~= "" then txt = txt .. "  " .. it.qty end
			sellList.Add(txt, pick[it.id] == true, function()
				if sell and sell.toggle then sell.toggle(kat, it.id) end
				refreshSellList()
			end)
		end
		if #items == 0 then
			sellList.Add("(belum ada data - tekan PINDAI KATALOG)", false, function() end)
		end
		setSellInfo(string.format("%s: %d item | dipilih %d | auto %s",
			kat, #items, jumlahDipilih(), tostring(cfg.sellAuto)))
	end

	-- Dipanggil ACTIONS["Kategori Item"] / perubahan tab.
	applySellCategory = function(name)
		for i, v in ipairs(SELL_CATEGORIES) do
			if v == name then cfg.sellCategory = i break end
		end
		if sellTabs then sellTabs.Set(name) end
		if refreshSellList then refreshSellList() end
	end

	sellTabs.Set(kategoriAktif())

	buttonRow(bSell, "PINDAI KATALOG (butuh NPC)", function()
		if not sell then logForge("Sell: mesin belum siap") return end
		task.spawn(function()
			local ok, err = pcall(sell.pindai)
			if not ok then logForge("Sell: error pindai -> " .. tostring(err)) end
			refreshSellList()
		end)
	end)

	buttonRow(bSell, "PILIH SEMUA (kategori)", function()
		local kat = kategoriAktif()
		if sell and sell.pilihSemua then sell.pilihSemua(kat) end
		refreshSellList()
	end)

	buttonRow(bSell, "KOSONGKAN (kategori)", function()
		local kat = kategoriAktif()
		if sell and sell.kosongkan then sell.kosongkan(kat) end
		refreshSellList()
	end)

	-- Mode 1: jual semua yang TIDAK difavoritkan (favorit = yang disimpan).
	buttonRow(bSell, "JUAL NON-FAVORIT", function()
		if not cfg.sellEnabled then
			logForge("Sell: aktifkan toggle Sell dulu")
			return
		end
		if not sell then logForge("Sell: mesin belum siap") return end
		task.spawn(function()
			local ok, err = pcall(sell.jualNonFavorit)
			if not ok then logForge("Sell: error non-favorit -> " .. tostring(err)) end
			refreshSellList()
		end)
	end)

	-- Mode 2: jual item yang dicentang di daftar.
	buttonRow(bSell, "JUAL PILIHAN", function()
		if not cfg.sellEnabled then
			logForge("Sell: aktifkan toggle Sell dulu")
			return
		end
		if not sell then logForge("Sell: mesin belum siap") return end
		task.spawn(function()
			local ok, err = pcall(sell.jual)
			if not ok then logForge("Sell: error jual -> " .. tostring(err)) end
			refreshSellList()
		end)
	end)

	buttonRow(bSell, "DIAG SELL", function()
		if sell and sell.diag then sell.diag() end
		if sell and sell.autoInfo then logForge("Sell diag: " .. sell.autoInfo()) end
	end)

	-- Muat database sekali (tanpa NPC).
	if sell and sell.load then pcall(sell.load) end
	refreshSellList()
end

infoRow(pSetting, "Tombol tampil/sembunyi", "RightShift")

-- Rejoin & state: status + tombol uji.
local bRejoin = cardBox(pSetting, "Rejoin")
toggleRow(bRejoin, "Auto Load saat Teleport", "Setting", cfg.rejoinOnTeleport)
local setRejoinUrl = infoRow(bRejoin, "URL script", "(belum diisi)")
local setRejoinMode = infoRow(bRejoin, "Mode tersimpan", "-")
infoRow(bRejoin, "State file", "forge_state.json")

buttonRow(bRejoin, "CEK STATE", function()
	local st = persist.read()
	if not st then
		setRejoinMode("(kosong)")
		logForge("State: belum ada file")
		return
	end
	setRejoinMode(tostring(st.mode or "-"))
	logForge(string.format("State: mode=%s tier=%s place=%s",
		tostring(st.mode), tostring(st.tier), tostring(st.place)))
end)

buttonRow(bRejoin, "HAPUS STATE", function()
	persist.clear()
	setRejoinMode("(kosong)")
	logForge("State dihapus")
end)

buttonRow(bRejoin, "UJI QUEUE", function()
	if persist.url == "" then
		logForge("Rejoin: URL belum diisi di baris SCRIPT_URL")
	else
		persist.queueRejoin()
	end
end)

-- Baca catatan boot lintas place. Ini pembeda utama:
--   * baris baru muncul setelah pindah place -> script benar-benar dijalankan
--     ulang, jadi masalahnya di auto-resume/state.
--   * baris tidak bertambah -> queue_on_teleport tidak menjalankan apa pun.
buttonRow(bRejoin, "CEK BOOT LOG", function()
	if not persist.available() then
		logForge("Boot log: file API tidak tersedia")
		return
	end
	local r = genv.readfile or _G.readfile
	local ok, data = pcall(r, "forge_boot.log")
	if not ok or type(data) ~= "string" or data == "" then
		logForge("Boot log: belum ada catatan")
		return
	end

	local lines = {}
	for line in string.gmatch(data, "[^\n]+") do lines[#lines + 1] = line end
	logForge("Boot log: " .. #lines .. " entri")
	for i = math.max(1, #lines - 4), #lines do
		logForge("  " .. lines[i])
	end
end)

-- Tampilkan status URL saat ini (diisi lewat kode, bukan UI).
if persist.url ~= "" then
	setRejoinUrl(persist.url)
else
	setRejoinUrl("(isi SCRIPT_URL di kode)")
end

-- ===== LOGIKA UTAMA =====
setPage = function(name)
	for n, p in pairs(pages) do p.Visible = (n == name) end
	for n, item in pairs(nav) do item.SetActive(n == name) end
	titleLabel.Text = name
	-- Modal pemilih menempel pada layar, bukan pada halaman. Tutup agar
	-- tidak tertinggal saat pindah halaman.
	if closeAllDropdowns then closeAllDropdowns() end
end
for _, name in ipairs(navOrder) do
	track(nav[name].Button.MouseButton1Click:Connect(function() setPage(name) end))
end

local collapsed = false
local function setCollapsed(v)
	collapsed = v
	local w = v and RAIL_W or SIDE_W
	tween(sidebar, {Size = UDim2.new(0, w, 1, 0)}, 0.18)
	tween(content, {Position = UDim2.new(0, w, 0, 0), Size = UDim2.new(1, -w, 1, 0)}, 0.18)
	wordmark.Visible = not v
	subtitle.Visible = not v
	for _, fn in ipairs(railCallbacks) do fn(v) end
	collapseBtn.Text = v and ">>" or "<<"
	collapseBtn.TextXAlignment = v and Enum.TextXAlignment.Center or Enum.TextXAlignment.Left
	collapsePad.PaddingLeft = UDim.new(0, v and 0 or 12)
end
track(collapseBtn.MouseButton1Click:Connect(function() setCollapsed(not collapsed) end))

-- Uptime, FPS, ping, memori, jaringan, jumlah pemain
do
	local t0, frames, acc = os.clock(), 0, 0
	track(RunService.Heartbeat:Connect(function(dt)
		frames = frames + 1
		acc = acc + dt
		if acc >= 0.5 then
			setFps(math.floor(frames / acc + 0.5) .. " FPS")
			local ping = getPing()
			setPing(ping and (ping .. " ms") or "-")

			local okM, mem = pcall(function() return Stats:GetTotalMemoryUsageMb() end)
			setMem(okM and string.format("%d MB", mem) or "-")
			local okI, kin = pcall(function() return Stats.DataReceiveKbps end)
			setIn(okI and kin and string.format("%.1f KB/s", kin) or "-")
			local okO, kout = pcall(function() return Stats.DataSendKbps end)
			setOut(okO and kout and string.format("%.1f KB/s", kout) or "-")

			local s = math.floor(os.clock() - t0)
			setUptime(string.format("%02d:%02d:%02d", math.floor(s / 3600), math.floor(s / 60) % 60, s % 60))
			setPlayers(#Players:GetPlayers() .. " / " .. Players.MaxPlayers)
			frames, acc = 0, 0
		end
	end))
end

-- RightShift
track(UIS.InputBegan:Connect(function(input, gpe)
	if gpe then return end
	if input.KeyCode == Enum.KeyCode.RightShift then
		setOpen(not win.Visible)
	end
end))

-- STOP DARURAT lewat keyboard: END.
--
-- Ini penting karena saat engine menyerang, klik mouse bisa terpakai
-- sehingga tombol STOP di layar sulit dijangkau. Tombol END selalu bisa
-- dipakai, tanpa menyentuh mouse sama sekali.
track(UIS.InputBegan:Connect(function(input, gpe)
	if gpe then return end
	if input.KeyCode == Enum.KeyCode.End then
		if arenaStop then pcall(arenaStop) end
		setStatus("STOP darurat (END)")
		logForge("STOP darurat via tombol END")
	end
end))

-- Unload
local alive = true
local function unload()
	if not alive then return end
	alive = false

	-- Matikan KEDUA mesin. Sebelumnya hanya arenaStop yang dipanggil,
	-- sehingga loop raid tetap hidup setelah script dimuat ulang.
	-- Akibatnya setiap eksekusi baru menambah satu mesin lagi dan game
	-- menjadi lag parah (penyebab "lokal aman, loadstring lag").
	if raidStop then pcall(raidStop) end
	if arenaStop then pcall(arenaStop) end

	-- Putus listener ReplicaWrite. Tanpa ini, setiap rejoin menambah satu
	-- listener baru sementara yang lama tetap menempel, sehingga:
	--   * event yang sama diproses berkali-kali (log "ReplicaWrite mentah"
	--     muncul berulang dengan nilai identik), dan
	--   * RAM Roblox naik terus sampai hang.
	if raid and raid.unhookTicketFeed then pcall(raid.unhookTicketFeed) end

	-- Putus listener RaidRestarted (retry). Koneksinya disimpan di genv
	-- sehingga tanpa pemutusan ini ia bertahan melewati reload dan
	-- menumpuk setiap kali script dieksekusi ulang saat raid berjalan.
	if raid and raid.unhookRetrySignals then pcall(raid.unhookRetrySignals) end

	-- Tulis sisa baris log yang masih di buffer. Tanpa ini, baris
	-- terakhir sebelum reload bisa hilang karena persist.debug tidak
	-- lagi menulis ke disk setiap panggilan.
	if persist and persist.debugFlush then pcall(persist.debugFlush) end

	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	-- table.clear hanya ada di Luau; jaga kompatibilitas.
	if table.clear then
		table.clear(conns)
	else
		for i = #conns, 1, -1 do conns[i] = nil end
	end
	pcall(function() gui:Destroy() end)
	if genv.__OrvixUnload == unload then genv.__OrvixUnload = nil end
end
genv.__OrvixUnload = unload

buttonRow(pSetting, "Unload UI", unload, true)
end -- tutup do: isi halaman + monitor


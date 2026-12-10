-- ===== ACTIONS (key = nama toggle / slider / pilihan) =====
-- Handler mode raid dipisah sebagai fungsi lokal supaya bisa dipakai
-- dua nama baris ("Mode" dan "Raid Mode") tanpa merujuk ACTIONS dari
-- dalam konstruktornya sendiri.
local function setRaidMode(value, index)
	-- index 1 = Raid Biasa, 2 = Auto Raid.
	-- Hanya menyimpan pilihan; mesin dibaca saat Raid dinyalakan.
	cfg.autoRaid = (index == 2)
	logForge("Raid: mode " .. tostring(value))
	if setModeText then
		setModeText(cfg.autoRaid and "AUTO RAID" or "RAID BIASA")
	end
end

local ACTIONS = {
	-- Combat
	["Height"]              = function(value) cfg.glideHeight = value end,
	["Speed"]               = function(value) cfg.glideSpeed = value end,
	["Scan Area"]           = function(value) cfg.scanRadius = value end,
	-- Dodge
	["Dodge saat HP habis"] = function(on) cfg.dodge = on end,
	["Dodge di HP"]         = function(value) cfg.dodgeHp = value end,
	["Dodge jarak"]         = function(value) cfg.dodgeDist = value end,
	-- Anti fall
	["Anti Fall"]           = function(on) cfg.antiFall = on end,
	["Batas jatuh"]         = function(value) cfg.fallLimit = value end,
	["Angkat ke"]           = function(value) cfg.fallLift = value end,
	["Asura's"]             = function(on)
		if on then
			if arenaStart then arenaStart() end
		else
			if arenaStop then arenaStop() end
		end
	end,
	["Difficulty"]          = function(value, index)
		cfg.tier = index or 4
	end,
	-- Raid
	["Raid"]                = function(on)
		if on then
			if raidStart then raidStart() end
		else
			if raidStop then raidStop() end
		end
	end,
	["Raid Tier"]           = function(value, index)
		cfg.raidTier = index or 1
		pcall(persist.save, "raid")
	end,
	["Raid Mode"]           = function(value, index) setRaidMode(value, index) end,
	-- Nama baris di UI adalah "Mode". Tanpa alias ini, selectRow tidak
	-- menemukan ACTION dan pilihan tidak pernah tersimpan (bug nyata:
	-- memilih Auto Raid tetap tampil "Raid Biasa").
	["Mode"]                = function(value, index) setRaidMode(value, index) end,
	["Target Tiket"]        = function(value)
		cfg.targetTiket = value
		pcall(persist.save, "raid")
	end,
	["Auto Retry"]          = function(on)
		cfg.raidRetry = on
		pcall(persist.save, "raid")
	end,
	["Jeda Retry"]          = function(value)
		cfg.retryDelay = value
		pcall(persist.save, "raid")
	end,
	-- Sell (UI saja untuk sekarang)
	["Sell"]                = function(on)
		cfg.sellEnabled = on
		logForge("Sell: " .. (on and "ON" or "OFF"))
		if sell and sell.save then pcall(sell.save) end
		pcall(function()
			if genv.__orvixApplySellEnabled then
				genv.__orvixApplySellEnabled(cfg.sellEnabled)
			end
		end)
	end,
	["Kategori Sell"]       = function(value, index)
		cfg.sellCategory = index or 1
	end,
	["Kategori Item"]       = function(value)
		-- Dipanggil dropdown kategori. Indeks dicari dari nama agar tidak
		-- bergantung pada urutan argumen dropdown.
		for i, v in ipairs(SELL_CATEGORIES or {}) do
			if v == value then cfg.sellCategory = i break end
		end
		if applySellCategory then applySellCategory(value) end
	end,
	["Batu Rune"]           = function(value)
		-- value = nama rune yang dipilih dari dropdown (atau "").
		cfg.sellRune = value or ""
		logForge("Sell: batu rune dipilih -> " .. (cfg.sellRune == "" and "(kosong)" or cfg.sellRune))
	end,
	["Auto Load saat Teleport"] = function(on)
		cfg.rejoinOnTeleport = on
		if on then
			-- Langsung pasang antrean saat dinyalakan, supaya berlaku
			-- untuk perpindahan berikutnya tanpa menunggu Start.
			pcall(persist.queueRejoin, true)
			logForge("Rejoin: auto load saat teleport ON")
		else
			logForge("Rejoin: auto load saat teleport OFF")
		end
		-- Simpan preferensi agar bertahan setelah pindah place.
		-- Pakai mode terakhir bila ada, supaya tidak menghapus state.
		if persist.available and persist.available() then
			local st = persist.read()
			local mode = (st and st.mode) or "off"
			if mode ~= "off" then
				pcall(persist.save, mode)
			end
		end
	end,
}


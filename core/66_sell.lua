-- ============================================================
-- MESIN PENJUALAN (Sell)
-- ------------------------------------------------------------
-- Alur (sama seperti pemain):
--   teleport ke NPC -> prompt -> dialog "Yes." -> panel Sell
--   -> pilih item tersimpan -> Accept -> dialog "Deal."
--
-- Struktur asli game (diverifikasi langsung di client):
--   NPC        : workspace.Proximity["Greedy Cey"].ProximityPrompt
--   Dialog     : PlayerGui.DialogueUI.ResponseBillboard.List.<f>.Button
--   Panel      : PlayerGui.Sell.MiscSell (Frame.Visible)
--   Tab        : Sell.MiscSell.Frame.TabBar.Tabs.<All|Ore|Essence|Quest|Rune>
--   Item       : Sell.MiscSell.Frame.LeftMain.Background.TemplateParent.<Id>
--                -> .Main.ItemName / .Main.Select / .Main.SellPick
--   Clear      : Sell.MiscSell.Frame.Clear
--   Accept     : Sell.MiscSell.Frame.Accept (Activated)
--
-- CATATAN PENTING:
--   * Angka 1-9 = HOTBAR, bukan pilihan dialog.
--   * Kategori di TAS berbeda dari PANEL JUAL -> katalog dipindai dari
--     panel jual.
--   * Tanpa gamepass, Accept MENUTUP panel lalu menampilkan dialog Deal.
--   * Prompt hanya bisa dipicu dalam MaxActivationDistance, jadi setelah
--     teleport pemain digeser mendekat.
--
-- Modul ini TIDAK menambah local chunk: semua fungsi menjadi field
-- tabel `sell` (sudah dideklarasi maju di core/20_config.lua).
-- ============================================================

sell = {}

-- ------------------------------------------------------------
-- Util
-- ------------------------------------------------------------
function sell._prop(o, k)
	local ok, v = pcall(function() return o[k] end)
	if ok then return v end
	return nil
end

function sell._pg()
	local lp = game:GetService("Players").LocalPlayer
	return lp and lp:FindFirstChild("PlayerGui")
end

function sell._fire(node, order)
	if not node then return false end
	local fire = nil
	if type(firesignal) == "function" then fire = firesignal
	elseif type(fireSignal) == "function" then fire = fireSignal end
	if not fire then return false end
	for _, sig in ipairs(order or {"Activated", "MouseButton1Click"}) do
		local s
		pcall(function() s = node[sig] end)
		if s then
			if pcall(fire, s) then return true end
		end
	end
	return false
end

function sell._clickScreen(x, y)
	local vim = game:GetService("VirtualInputManager")
	if not vim then return false end
	local cam = workspace.CurrentCamera
	local vp = cam and sell._prop(cam, "ViewportSize")
	if vp and (x < 0 or y < 0 or x > vp.X or y > vp.Y) then return false end
	return pcall(function()
		vim:SendMouseMoveEvent(x, y, game)
		task.wait(0.1)
		vim:SendMouseButtonEvent(x, y, 0, true, game, 1)
		task.wait(0.05)
		vim:SendMouseButtonEvent(x, y, 0, false, game, 1)
	end)
end

-- ------------------------------------------------------------
-- Akses panel jual
-- ------------------------------------------------------------
function sell._misc()
	local g = sell._pg()
	local s = g and g:FindFirstChild("Sell")
	return s and s:FindFirstChild("MiscSell") or nil
end

function sell._frame()
	local m = sell._misc()
	return m and m:FindFirstChild("Frame") or nil
end

function sell.panelOpen()
	local m = sell._misc()
	return m ~= nil and sell._prop(m, "Visible") == true
end

function sell._container()
	local f = sell._frame()
	if not f then return nil end
	local left = f:FindFirstChild("LeftMain")
	local bg = left and left:FindFirstChild("Background")
	return bg and bg:FindFirstChild("TemplateParent") or nil
end

function sell._tabs()
	local f = sell._frame()
	local tb = f and f:FindFirstChild("TabBar")
	return tb and tb:FindFirstChild("Tabs") or nil
end

function sell._cardInfo(card)
	if not card:IsA("Frame") then return nil end
	local main = card:FindFirstChild("Main")
	if not main then return nil end
	local sel = main:FindFirstChild("Select")
	if not sel or not sel:IsA("GuiButton") then return nil end
	local nameLbl = main:FindFirstChild("ItemName")
	local qtyLbl = main:FindFirstChild("Quantity")
	local nm = nameLbl and tostring(sell._prop(nameLbl, "Text") or "") or ""
	return {
		id = tostring(card.Name),
		name = (nm ~= "" and nm) or tostring(card.Name),
		qty = qtyLbl and tostring(sell._prop(qtyLbl, "Text") or "") or "",
		card = card, main = main, select = sel,
		marker = main:FindFirstChild("SellPick"),
	}
end

function sell._panelItems(onlyVisible)
	local c = sell._container()
	if not c then return {} end
	local out = {}
	for _, card in ipairs(c:GetChildren()) do
		if card:IsA("Frame") and (not onlyVisible or card.Visible) then
			local info = sell._cardInfo(card)
			if info then out[#out + 1] = info end
		end
	end
	table.sort(out, function(a, b) return a.name < b.name end)
	return out
end

function sell._picked(it)
	local m = it and it.marker
	return m ~= nil and sell._prop(m, "Visible") == true
end

-- ------------------------------------------------------------
-- Dialog
-- ------------------------------------------------------------
function sell._dialogList()
	local g = sell._pg()
	local d = g and g:FindFirstChild("DialogueUI")
	if not d then return nil end
	local rb = d:FindFirstChild("ResponseBillboard", true)
	return rb and rb:FindFirstChild("List", true) or nil
end

function sell.dialogOpen()
	local g = sell._pg()
	local d = g and g:FindFirstChild("DialogueUI")
	if not d or sell._prop(d, "Enabled") ~= true then return false end
	local list = sell._dialogList()
	if not list then return false end
	for _, f in ipairs(list:GetChildren()) do
		if f:IsA("Frame") and sell._prop(f, "Visible") ~= false then
			local b = f:FindFirstChild("Button", true)
			if b and b:IsA("GuiButton") then return true end
		end
	end
	return false
end

function sell._dialogButton(words)
	local list = sell._dialogList()
	if not list then return nil end
	for _, f in ipairs(list:GetChildren()) do
		if f:IsA("Frame") and sell._prop(f, "Visible") ~= false then
			local b = f:FindFirstChild("Button", true)
			if b and b:IsA("GuiButton") then
				local tx = tostring(sell._prop(b, "Text") or ""):lower()
				for _, w in ipairs(words) do
					if tx:find(w, 1, true) then return b end
				end
			end
		end
	end
	return nil
end

-- ------------------------------------------------------------
-- Teleport + buka panel
-- ------------------------------------------------------------
function sell._waitFor(fn, timeout)
	local t0 = os.clock()
	repeat
		local ok, res = pcall(fn)
		if ok and res then return true end
		task.wait(0.15)
	until os.clock() - t0 > (timeout or 5)
	return false
end

function sell._npc()
	local prox = workspace:FindFirstChild("Proximity")
	return prox and prox:FindFirstChild("Greedy Cey") or nil
end

function sell._dekatkan()
	local npc = sell._npc()
	local npcRoot = npc and npc:FindFirstChild("HumanoidRootPart")
	local prompt = npc and npc:FindFirstChild("ProximityPrompt")
	local lp = game:GetService("Players").LocalPlayer
	local chr = lp.Character
	local hrp = chr and chr:FindFirstChild("HumanoidRootPart")
	if not (npcRoot and prompt and hrp) then return end
	local maxD = sell._prop(prompt, "MaxActivationDistance") or 10
	local dir = hrp.Position - npcRoot.Position
	if dir.Magnitude < 0.1 then dir = Vector3.new(0, 0, 1) end
	dir = dir.Unit
	local stand = npcRoot.Position + dir * math.max(4, maxD - 4)
	pcall(function() chr:PivotTo(CFrame.new(stand)) end)
	task.wait(0.3)
end

function sell._waypointTerdekat(target)
	local wp = workspace:FindFirstChild("Waypoints")
	if not wp then return nil end
	local bestName, bestDist, bestPos
	for _, c in ipairs(wp:GetChildren()) do
		local p
		if c:IsA("BasePart") then p = c.Position
		else
			local bp = c:FindFirstChildWhichIsA("BasePart")
			if bp then p = bp.Position end
		end
		if p then
			local d = (p - target).Magnitude
			if not bestDist or d < bestDist then
				bestName, bestDist, bestPos = c.Name, d, p
			end
		end
	end
	return bestName, bestDist, bestPos
end

-- Teleport: CFrame langsung dari pulau lain DITOLAK server. Yang bekerja:
-- RequestTeleport(waypoint terdekat) -> tunggu tiba -> lompat pendek.
function sell.teleport()
	local lp = game:GetService("Players").LocalPlayer
	local chr = lp.Character
	local hrp = chr and chr:FindFirstChild("HumanoidRootPart")
	if not hrp then return false, "karakter belum ada" end

	local target = cfg.sellCoord
	if (hrp.Position - target).Magnitude <= 12 then
		sell._dekatkan()
		return true, "sudah di lokasi"
	end

	if (hrp.Position - target).Magnitude > 120 then
		local name, wdist, wpos = sell._waypointTerdekat(target)
		if name then
			local ok, rf = pcall(function()
				return game:GetService("ReplicatedStorage").Shared.Packages.Knit
					.Services.WaypointService.RF.RequestTeleport
			end)
			if ok and rf then
				pcall(function() rf:InvokeServer(name) end)
				logForge(string.format("Sell: waypoint %s (%.0f studs)", name, wdist or 0))
				sell._waitFor(function()
					return wpos and (hrp.Position - wpos).Magnitude < 30
				end, 15)
			end
		end
	end

	pcall(function() chr:PivotTo(CFrame.new(target)) end)
	sell._waitFor(function()
		return (hrp.Position - target).Magnitude <= 12
	end, 4)
	sell._dekatkan()
	return true, string.format("%.1f, %.1f, %.1f", target.X, target.Y, target.Z)
end

function sell.bukaPanel()
	if sell.panelOpen() then return true end

	if sell.dialogOpen() then
		local yes = sell._dialogButton({"yes"})
		if yes then
			sell._fire(yes, {"MouseButton1Click"})
			if sell._waitFor(sell.panelOpen, 8) then return true end
		end
	end

	local npc = sell._npc()
	local prompt = npc and npc:FindFirstChild("ProximityPrompt")
	if not prompt then
		logForge("Sell: ProximityPrompt Greedy Cey tidak ada")
		return false
	end

	for _ = 1, 3 do
		if type(fireproximityprompt) == "function" then
			pcall(fireproximityprompt, prompt)
		else
			sell._fire(prompt, {"Activated"})
		end
		if sell._waitFor(sell.dialogOpen, 12) then break end
	end

	if not sell.dialogOpen() then
		logForge("Sell: dialog tidak muncul (dekatkan ke NPC)")
		return false
	end

	local yes = sell._dialogButton({"yes"})
	if not yes then
		logForge("Sell: tombol Yes tidak ditemukan")
		return false
	end
	sell._fire(yes, {"MouseButton1Click"})

	if not sell._waitFor(sell.panelOpen, 10) then
		logForge("Sell: panel jual tidak terbuka")
		return false
	end
	return true
end

function sell._clickTab(nama)
	local tabs = sell._tabs()
	local b = tabs and tabs:FindFirstChild(nama)
	if not b then return false end
	return sell._fire(b, {"Activated", "MouseButton1Click"})
end

-- ------------------------------------------------------------
-- Data pilihan
-- ------------------------------------------------------------
function sell.items(kat)
	return cfg.sellKatalog[kat] or {}
end

function sell.total()
	local n = 0
	for _, list in pairs(cfg.sellKatalog) do n = n + #list end
	return n
end

function sell.count()
	local n = 0
	for _, set in pairs(cfg.sellPick) do
		for _ in pairs(set) do n = n + 1 end
	end
	return n
end

function sell.toggle(kat, id)
	local set = cfg.sellPick[kat]
	if not set then set = {} cfg.sellPick[kat] = set end
	if set[id] then set[id] = nil else set[id] = true end
	sell.save()
end

function sell.pilihSemua(kat)
	local set = {}
	for _, it in ipairs(sell.items(kat)) do set[it.id] = true end
	cfg.sellPick[kat] = set
	sell.save()
	logForge(string.format("Sell: %s semua dipilih (%d)", kat, #sell.items(kat)))
end

function sell.kosongkan(kat)
	cfg.sellPick[kat] = {}
	sell.save()
	logForge("Sell: " .. kat .. " dikosongkan")
end

function sell.save()
	local http = game:GetService("HttpService")
	local payload = {
		katalog = cfg.sellKatalog,
		pilihan = cfg.sellPick,
		coord = {cfg.sellCoord.X, cfg.sellCoord.Y, cfg.sellCoord.Z},
		auto = {
			enabled = cfg.sellEnabled == true,
			mode = cfg.sellAuto,
			interval = cfg.sellInterval,
			lastAt = cfg.sellLastAt,
			lastReturn = cfg.sellLastReturn,
			lastPlace = cfg.sellLastPlace,
			fullPct = cfg.sellFullPct,
			fullCooldown = cfg.sellFullCooldown,
			fullAt = cfg.sellFullAt,
		},
	}
	local ok, json = pcall(function() return http:JSONEncode(payload) end)
	if not ok or type(json) ~= "string" then return false end
	if type(writefile) ~= "function" then return false end
	return pcall(writefile, cfg.sellDBFile, json)
end

function sell.load()
	if type(isfile) ~= "function" or type(readfile) ~= "function" then return false end
	local okFile = pcall(isfile, cfg.sellDBFile)
	if not okFile then return false end
	local okRead, raw = pcall(readfile, cfg.sellDBFile)
	if not okRead or type(raw) ~= "string" or raw == "" then return false end
	local http = game:GetService("HttpService")
	local ok, data = pcall(function() return http:JSONDecode(raw) end)
	if not ok or type(data) ~= "table" then return false end
	if type(data.katalog) == "table" then cfg.sellKatalog = data.katalog end
	if type(data.pilihan) == "table" then cfg.sellPick = data.pilihan end
	if type(data.coord) == "table" and #data.coord == 3 then
		cfg.sellCoord = Vector3.new(data.coord[1], data.coord[2], data.coord[3])
	end
	if type(data.auto) == "table" then
		local a = data.auto
		if a.enabled ~= nil then cfg.sellEnabled = a.enabled == true end
		if type(a.mode) == "string" then cfg.sellAuto = a.mode end
		if tonumber(a.interval) then cfg.sellInterval = tonumber(a.interval) end
		if tonumber(a.lastAt) then cfg.sellLastAt = tonumber(a.lastAt) end
		if type(a.lastReturn) == "string" then cfg.sellLastReturn = a.lastReturn end
		if type(a.lastPlace) == "string" then cfg.sellLastPlace = a.lastPlace end
		if tonumber(a.fullPct) then cfg.sellFullPct = tonumber(a.fullPct) end
		if tonumber(a.fullCooldown) then cfg.sellFullCooldown = tonumber(a.fullCooldown) end
		if tonumber(a.fullAt) then cfg.sellFullAt = tonumber(a.fullAt) end
	end
	logForge(string.format("Sell: database dimuat (%d item, %d dipilih, auto=%s)",
		sell.total(), sell.count(), tostring(cfg.sellAuto)))
	return true
end

-- ------------------------------------------------------------
-- Pindai katalog dari panel jual
-- ------------------------------------------------------------
function sell.pindai()
	if not sell.teleport() then
		logForge("Sell: teleport gagal")
		return false
	end
	if not sell.bukaPanel() then return false end

	cfg.sellKatalog = {}
	for _, kat in ipairs(SELL_CATEGORIES) do
		if sell._clickTab(kat) then
			task.wait(0.55)
			local list = {}
			for _, it in ipairs(sell._panelItems(true)) do
				list[#list + 1] = {id = it.id, name = it.name, qty = it.qty}
			end
			cfg.sellKatalog[kat] = list
			logForge(string.format("Sell: %s = %d item", kat, #list))
		else
			cfg.sellKatalog[kat] = {}
			logForge("Sell: tab " .. kat .. " tidak ada")
		end
	end
	sell._clickTab("All")
	task.wait(0.2)

	sell.save()
	logForge(string.format("Sell: katalog tersimpan (%d item)", sell.total()))
	return true
end

-- ------------------------------------------------------------
-- Jual
-- ------------------------------------------------------------
-- Bintang favorit: EMAS = favorit, ABU = bukan.
-- (Diverifikasi: aktif = Color3 1, 0.76, 0.28; non-aktif = 0.686 abu.)
function sell._favorite(it)
	local b = it and it.main and it.main:FindFirstChild("SellFav")
	if not b then return false end
	local c
	local ok = pcall(function() c = b.ImageColor3 end)
	if not ok or not c then return false end
	return c.R > 0.9 and c.G > 0.6 and c.B < 0.55
end

-- Accept -> dialog Deal. Dipakai kedua mode jual.
function sell._acceptDeal(f)
	local accept = f and f:FindFirstChild("Accept")
	if not accept then
		logForge("Sell: tombol Accept tidak ada")
		return false
	end
	sell._fire(accept, {"Activated"})
	logForge("Sell: Accept ditekan")

	if sell._waitFor(sell.dialogOpen, 10) then
		local deal = sell._dialogButton({"deal"})
		if deal then
			sell._fire(deal, {"MouseButton1Click"})
			task.wait(0.8)
			logForge("Sell: SELESAI")
			return true
		end
		logForge("Sell: tombol Deal tidak ada")
		return false
	end
	logForge("Sell: dialog Deal tidak muncul")
	return false
end

-- Mode 2: jual semua item yang TIDAK difavoritkan.
-- Tidak memakai "Select matching" agar tidak terpengaruh chip/filter:
-- kita baca langsung tiap kartu yang terlihat.
-- dry = true -> hanya pilih, tidak menekan Accept (untuk uji).
function sell.jualNonFavorit(dry)
	logForge("Sell: teleport ke NPC...")
	if not sell.teleport() then
		logForge("Sell: teleport gagal")
		return false
	end
	task.wait(0.6)
	if not sell.bukaPanel() then return false end

	local f = sell._frame()
	local clearBtn = f and f:FindFirstChild("Clear")
	if clearBtn then
		sell._fire(clearBtn, {"MouseButton1Click", "Activated"})
		task.wait(0.4)
	end
	sell._clickTab("All")
	task.wait(0.6)

	local terpilih, gagal, favCount = 0, 0, 0
	for _, it in ipairs(sell._panelItems(true)) do
		if sell._favorite(it) then
			favCount = favCount + 1
		elseif not sell._picked(it) then
			if sell._fire(it.select, {"Activated"}) then
				terpilih = terpilih + 1
			else
				gagal = gagal + 1
			end
			task.wait(0.02)
		end
	end
	logForge(string.format("Sell: non-favorit dipilih %d (favorit dilewati %d, gagal %d)",
		terpilih, favCount, gagal))

	if terpilih == 0 then
		logForge("Sell: tidak ada item non-favorit")
		return false
	end
	if dry then
		logForge("Sell: uji pilih non-favorit (tidak dijual)")
		if clearBtn then sell._fire(clearBtn, {"MouseButton1Click"}) end
		return true
	end
	return sell._acceptDeal(f)
end

function sell.jual()
	if sell.count() == 0 then
		logForge("Sell: belum ada item dipilih")
		return false
	end

	logForge("Sell: teleport ke NPC...")
	if not sell.teleport() then
		logForge("Sell: teleport gagal")
		return false
	end
	task.wait(0.6)

	if not sell.bukaPanel() then return false end

	local f = sell._frame()
	local clearBtn = f and f:FindFirstChild("Clear")
	if clearBtn then
		sell._fire(clearBtn, {"MouseButton1Click", "Activated"})
		task.wait(0.4)
	end

	-- Kumpulkan semua ID terpilih dari semua kategori.
	local wanted = {}
	for _, set in pairs(cfg.sellPick) do
		for id in pairs(set) do wanted[id] = true end
	end

	local terpilih, gagal = 0, 0
	if sell._clickTab("All") then
		task.wait(0.55)
		for _, it in ipairs(sell._panelItems(true)) do
			if wanted[it.id] and not sell._picked(it) then
				if sell._fire(it.select, {"Activated"}) then
					terpilih = terpilih + 1
				else
					gagal = gagal + 1
				end
				task.wait(0.03)
			end
		end
	else
		logForge("Sell: tab All gagal dibuka")
	end
	logForge(string.format("Sell: dipilih %d (gagal %d)", terpilih, gagal))

	if terpilih == 0 then
		logForge("Sell: tidak ada item berhasil dipilih")
		return false
	end

	return sell._acceptDeal(f)
end

function sell.diag()
	logForge(string.format("Sell diag: panel=%s dialog=%s katalog=%d dipilih=%d",
		tostring(sell.panelOpen()), tostring(sell.dialogOpen()),
		sell.total(), sell.count()))
	local counts = {}
	for _, kat in ipairs(SELL_CATEGORIES) do
		counts[#counts + 1] = string.format("%s=%d", kat, #sell.items(kat))
	end
	logForge("Sell diag: " .. table.concat(counts, ", "))
	logForge(string.format("Sell diag: koordinat %.1f, %.1f, %.1f",
		cfg.sellCoord.X, cfg.sellCoord.Y, cfg.sellCoord.Z))
end

-- ------------------------------------------------------------
-- AUTO SELL (3 pemicu): habis raid / interval / tas penuh
-- ------------------------------------------------------------
-- Semua pemicu hanya aktif bila toggle Sell = ON (cfg.sellEnabled).
-- Tidak pernah berjalan di place arena raid (agar tidak merusak raid).

function sell._inArena()
	return tostring(game.PlaceId) == tostring(cfg.raidPlaceId)
end

-- Kapasitas tas: "787 / 1,400" + label FULL.
function sell._stashUsage()
	local g = sell._pg()
	local menu = g and g:FindFirstChild("Menu")
	if not menu then return nil end
	local stash
	local function walk(n, d)
		if stash or d > 8 then return end
		for _, c in ipairs(n:GetChildren()) do
			if c.Name == "Stash" and c.ClassName == "Frame" then
				stash = c
				return
			end
			walk(c, d + 1)
		end
	end
	walk(menu, 0)
	if not stash then return nil end
	local counter = stash:FindFirstChild("Counter")
	local count = counter and counter:FindFirstChild("Count")
	local label = counter and counter:FindFirstChild("Label")
	local used, max
	if count then
		local txt = tostring(sell._prop(count, "Text") or "")
		local a, b = txt:match("([%d,]+)%s*/%s*([%d,]+)")
		if a then used = tonumber((a:gsub(",", ""))) end
		if b then max = tonumber((b:gsub(",", ""))) end
	end
	local full = label ~= nil and sell._prop(label, "Visible") == true
	return used, max, full
end

function sell._autoEnabled()
	return cfg.sellEnabled == true
		and type(cfg.sellAuto) == "string" and cfg.sellAuto ~= "off"
end

-- Ringkasan kondisi auto (untuk DIAG).
function sell.autoInfo()
	local used, max, full = sell._stashUsage()
	local now = os.time()
	local nextIn = nil
	if cfg.sellAuto == "interval" then
		nextIn = math.max(0, (tonumber(cfg.sellInterval) or 600)
			- (now - (tonumber(cfg.sellLastAt) or 0)))
	end
	return string.format("auto=%s siap=%s arena=%s tas=%s/%s penuh=%s berikut=%s",
		tostring(cfg.sellAuto), tostring(sell._autoEnabled()),
		tostring(sell._inArena()), tostring(used or "?"), tostring(max or "?"),
		tostring(full), tostring(nextIn or "-"))
end

function sell._runAuto(reason)
	if sell._busy then return false end
	if not sell._autoEnabled() then return false end
	if sell._inArena() then return false end
	if sell.panelOpen() or sell.dialogOpen() then return false end
	sell._busy = true
	task.spawn(function()
		local ok, err = pcall(sell.jualNonFavorit)
		sell._busy = false
		if not ok then
			logForge("Sell auto (" .. tostring(reason) .. ") error: " .. tostring(err))
		end
	end)
	return true
end

-- Jual non-favorit sebelum masuk portal raid (dipanggil dari
-- raid.gotoCheckpoint). Dibatasi sekali per 60 detik agar tidak
-- berulang saat retry/entry berkali-kali.
function sell.praRaid()
	if cfg.sellEnabled ~= true then return false end
	if cfg.sellAuto ~= "pre" then return false end
	if sell._inArena() then return false end
	if sell._busy then return false end
	local now = os.time()
	if now - (tonumber(sell._lastPra) or 0) < 60 then return false end
	sell._lastPra = now
	sell._busy = true
	logForge("Sell: pre-raid, jual non-favorit dulu")
	local ok, err = pcall(sell.jualNonFavorit)
	sell._busy = false
	if not ok then
		logForge("Sell: pre-raid error -> " .. tostring(err))
		return false
	end
	return true
end

function sell.autoTick()
	if not sell._autoEnabled() then return end
	if sell._inArena() then return end

	local mode = cfg.sellAuto
	if mode == "pre" then
		-- Dijalankan oleh raid.gotoCheckpoint() SEBELUM masuk portal,
		-- bukan dari loop ini. Lihat sell.praRaid().
		return
	elseif mode == "interval" then
		local now = os.time()
		local last = tonumber(cfg.sellLastAt) or 0
		-- Jeda awal: saat interval baru diaktifkan, mulai hitung dari
		-- sekarang supaya tidak langsung menjual.
		if last == 0 then
			cfg.sellLastAt = now
			sell.save()
			return
		end
		if now - last >= (tonumber(cfg.sellInterval) or 600) then
			cfg.sellLastAt = now
			sell.save()
			sell._runAuto("interval")
		end
	elseif mode == "full" then
		local used, max, full = sell._stashUsage()
		local over = full or (used and max and max > 0
			and (used / max) >= ((tonumber(cfg.sellFullPct) or 98) / 100))
		local now = os.time()
		if over and now - (tonumber(cfg.sellFullAt) or 0)
			>= (tonumber(cfg.sellFullCooldown) or 120) then
			cfg.sellFullAt = now
			sell.save()
			sell._runAuto("tas penuh")
		end
	end
end

-- ------------------------------------------------------------
-- Muat database + segarkan UI (UI dibangun sebelum modul ini).
-- ------------------------------------------------------------
-- Handle diagnostik (tidak mengubah perilaku).
pcall(function() genv.OrvixSell = sell genv.OrvixCfg = cfg end)

sell.load()

-- Catat perpindahan place. Script dimuat ulang tiap pindah place, jadi
-- arena -> pulau terdeteksi sebagai "baru kembali dari raid".
-- Dibungkus fungsi agar tidak menambah register local chunk.
function sell._syncPlace()
-- Pulihkan posisi toggle Sell di UI (UI dibangun sebelum modul ini).
pcall(function()
	if genv.__orvixApplySellEnabled then
		genv.__orvixApplySellEnabled(cfg.sellEnabled)
	end
end)
	local cur = tostring(game.PlaceId)
	local prev = tostring(cfg.sellLastPlace or "")
	if prev == cur then return end
	sell._returnedFromRaid =
		(prev == tostring(cfg.raidPlaceId) and cur ~= tostring(cfg.raidPlaceId))
	cfg.sellLastPlace = cur
	sell.save()
end
sell._syncPlace()
-- Pulihkan posisi toggle Sell di UI (UI dibangun sebelum modul ini).
pcall(function()
	if genv.__orvixApplySellEnabled then
		genv.__orvixApplySellEnabled(cfg.sellEnabled)
	end
end)

if applySellCategory then
	applySellCategory(SELL_CATEGORIES[cfg.sellCategory] or SELL_CATEGORIES[1])
end

-- Loop auto sell. Diberi jeda awal 8 detik agar game selesai memuat
-- (terutama setelah kembali dari arena raid).
task.spawn(function()
	task.wait(5)
	while true do
		pcall(sell.autoTick)
		task.wait(2)
	end
end)

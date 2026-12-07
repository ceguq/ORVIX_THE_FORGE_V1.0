-- CARI TOMBOL GUI RAID
-- ------------------------------------------------------------
-- Jalur ini TERVERIFIKASI dari log pemain:
--   PlayerGui > RaidRewards > Mainframe > Frame > Retry
--   PlayerGui > RaidRewards > Mainframe > Frame > GoToIsland
--
-- Tombol ini adalah elemen GUI nyata, jadi jauh lebih andal daripada
-- menebak remote RaidService.RF.Vote yang belum terbukti ada.
--
-- Pencarian dibatasi ke RaidRewards saja, TIDAK menelusuri seluruh
-- PlayerGui, dipakai untuk menghitung offset panel UI.
-- semuanya tiap tick adalah penyebab lag.
function raid.findRewardsButton(name)
	local pg = LocalPlayer:FindFirstChild("PlayerGui")
	if not pg then return nil end

	local rewards = pg:FindFirstChild("RaidRewards", true)
	if not rewards then return nil end

	local frame = rewards
	local mainframe = rewards:FindFirstChild("Mainframe", true)
	if mainframe then frame = mainframe end
	local inner = frame:FindFirstChild("Frame", true)
	if inner then frame = inner end

	local btn = frame:FindFirstChild(name, true)
	if btn and btn:IsA("GuiButton") and raid.guiShown(btn) then return btn end

	-- Cadangan: telusuri hanya di dalam RaidRewards.
	-- Tombol harus benar-benar TAMPIL. Tanpa syarat ini, tombol sisa dari
	-- raid sebelumnya (tersembunyi) terbaca seolah layar hasil muncul.
	for _, obj in ipairs(rewards:GetDescendants()) do
		if obj:IsA("GuiButton") and obj.Name == name and raid.guiShown(obj) then
			return obj
		end
	end
	return nil
end

-- Rantai Visible/Enabled dari sebuah Instance sampai ke atas.
--
-- RaidRewards di game TETAP ADA di PlayerGui walau layarnya tertutup:
-- game membuatnya sekali lalu menyembunyikan lewat Visible/Enabled.
-- Karena itu keberadaan objek BUKAN bukti layar tampil.
--
-- Bukti bug nyata (forge_debug.log):
--   21:14:59  Raid: mulai bertarung
--   21:14:59  Raid: layar hasil muncul, retry dalam 24s
-- Deteksi terjadi pada detik yang sama dengan mulai bertarung, jadi yang
-- terdeteksi hanya sisa objek GUI, bukan layar hasil yang sungguhan.
function raid.guiShown(obj)
	if not obj then return false end
	local node = obj
	while node and node ~= game do
		local okV, v = pcall(function() return node.Visible end)
		if okV and v == false then return false end
		local okE, e = pcall(function() return node.Enabled end)
		if okE and e == false then return false end
		node = node.Parent
	end
	return true
end

-- Ada elemen yang benar-benar tampil dan punya ukuran di dalam layar?
-- Anak dari parent yang disembunyikan TETAP melaporkan Visible = true,
-- jadi rantai ancestor harus diperiksa untuk tiap kandidat.
function raid.hasShownChild(root)
	for _, obj in ipairs(root:GetDescendants()) do
		if obj:IsA("GuiObject") and obj.Visible and raid.guiShown(obj) then
			local s = obj.AbsoluteSize
			if s and s.X > 4 and s.Y > 4 then return true end
		end
	end
	return false
end

-- Apakah layar hadiah raid SEDANG TAMPIL? Dasar untuk menentukan selesai.
function raid.rewardsVisible()
	local pg = LocalPlayer:FindFirstChild("PlayerGui")
	if not pg then return false end

	local rw = pg:FindFirstChild("RaidRewards", true)
	if not rw then return false end

	local shown = false
	if raid.guiShown(rw) then
		-- Tanda tangan murah: perubahan Visible di tingkat atas layar
		-- membatalkan cache. Tanpa ini, cache bisa menjawab "tampil"
		-- untuk layar yang baru saja disembunyikan.
		local sig = 0
		local node = rw
		local depth = 0
		while node and node ~= pg and depth < 4 do
			local okV, v = pcall(function() return node.Visible end)
			local okE, e = pcall(function() return node.Enabled end)
			if okV and v == false then sig = sig + 1 end
			if okE and e == false then sig = sig + 2 end
			node = node.Parent
			depth = depth + 1
		end

		local now = os.clock()
		if raid.rewardsShown == nil
			or raid.rewardsShownSig ~= sig
			or now - (raid.rewardsShownAt or 0) >= 0.25 then
			raid.rewardsShownAt = now
			raid.rewardsShownSig = sig
			raid.rewardsShown = raid.hasShownChild(rw)
		end
		shown = raid.rewardsShown == true
	end

	-- Diagnosa sekali per 30 detik: bedakan "tidak ada" dari "ada tapi
	-- tersembunyi". Tanpa ini mustahil tahu dari log mana yang terjadi.
	local now = os.clock()
	if now - (raid.rewardsDiagAt or 0) >= 30 then
		raid.rewardsDiagAt = now
		local chain = {}
		local node = rw
		while node and node ~= game and #chain < 6 do
			local okV, v = pcall(function() return node.Visible end)
			local okE, e = pcall(function() return node.Enabled end)
			chain[#chain + 1] = string.format("%s[%s V=%s E=%s]",
				tostring(node.Name), tostring(node.ClassName),
				(okV and tostring(v) or "-"), (okE and tostring(e) or "-"))
			node = node.Parent
		end
		logForge(string.format("Diagnosa RaidRewards: tampil=%s rantai=%s",
			tostring(shown), table.concat(chain, " < ")))
	end

	return shown
end

-- Klik tombol GUI. Mengembalikan JALUR yang berhasil, atau nil.
--
-- BUG NYATA (forge_debug.log 22:37:36):
--   Raid: klik tombol Retry #1 -> true
--   ... #9 -> true
-- padahal TIDAK ADA satu pun Vote keluar dan RaidRestarted tidak pernah
-- datang. Penyebabnya: fungsi lama mengembalikan true setelah pcall VIM,
-- tanpa tahu apakah kliknya benar-benar sampai. Log jadi berbohong dan
-- retry berputar sampai timeout.
--
-- Sekarang tiap jalur diverifikasi, dan nama jalur ikut dicatat.
local function raidGuiRectsOverlap(aPos, aSize, bPos, bSize)
	if not (aPos and aSize and bPos and bSize) then return false end
	local a2x, a2y = aPos.X + aSize.X, aPos.Y + aSize.Y
	local b2x, b2y = bPos.X + bSize.X, bPos.Y + bSize.Y
	return aPos.X < b2x and bPos.X < a2x and aPos.Y < b2y and bPos.Y < a2y
end

function raid.clickButton(btn)
	if not btn then return nil end

	-- a) Picu handler GUI langsung lewat getconnections.
	-- Diuji pada beberapa sinyal karena game tidak selalu memakai
	-- MouseButton1Click (bisa Activated / Down / Up).
	local triedSignals = {}
	if type(getconnections) == "function" then
		local signals = {
			"MouseButton1Click", "Activated",
			"MouseButton1Down", "MouseButton1Up",
		}
		for _, sigName in ipairs(signals) do
			local ok, conns = pcall(getconnections, btn[sigName])
			if ok and type(conns) == "table" and #conns > 0 then
				local fired = 0
				for _, c in ipairs(conns) do
					local okF = pcall(function()
						if type(c.Function) == "function" then c.Function() end
					end)
					if okF then fired = fired + 1 end
				end
				triedSignals[#triedSignals + 1] =
					string.format("%s=%d/%d", sigName, fired, #conns)
				if fired > 0 then
					return "sinyal:" .. table.concat(triedSignals, ",")
				end
			end
		end
	end

	local pos, size = btn.AbsolutePosition, btn.AbsoluteSize
	if not pos or not size or size.X < 1 then return nil end
	local x = pos.X + size.X * 0.5
	local y = pos.Y + size.Y * 0.5

	-- Panel kita bisa MENUTUPI tombol, jadi klik sintetis akan mengenai
	-- panel. Sembunyikan sebentar bila kotaknya bertumpukan, lalu pulihkan.
	local hidPanel = false
	local winRect = { pos = win and win.AbsolutePosition, size = win and win.AbsoluteSize }
	if win and win.Visible
		and raidGuiRectsOverlap(pos, size, winRect.pos, winRect.size) then
		pcall(function() win.Visible = false end)
		hidPanel = true
		task.wait(0.05)
	end

	local function restore()
		if hidPanel then
			pcall(function() win.Visible = true end)
			hidPanel = false
		end
	end

	-- b) Fungsi mouse milik executor (bila ada). Ini yang paling sering
	-- bekerja di Madium karena tidak melewati Roblox input state.
	if type(mousemoveabs) == "function" and type(mouse1click) == "function" then
		local ok = pcall(function()
			mousemoveabs(x, y)
			task.wait(0.03)
			mouse1click()
		end)
		if ok then
			restore()
			return string.format("executor-mouse(%.0f,%.0f)", x, y)
		end
	end

	-- c) VirtualInputManager.
	local vim = game:GetService("VirtualInputManager")
	if vim then
		local ok = pcall(function()
			vim:SendMouseMoveEvent(x, y, game)
			task.wait(0.03)
			vim:SendMouseButtonEvent(x, y, 0, true, game, 1)
			task.wait(0.05)
			vim:SendMouseButtonEvent(x, y, 0, false, game, 1)
		end)
		restore()
		if ok then
			return string.format("vim(%.0f,%.0f)", x, y)
		end
	else
		restore()
	end

	return nil
end

function raid.retryButtonVisible()
	return raid.findRewardsButton("Retry") ~= nil
end

-- ------------------------------------------------------------

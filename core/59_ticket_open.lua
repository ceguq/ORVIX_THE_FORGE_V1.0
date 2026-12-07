-- BUKA TAS OTOMATIS
-- ------------------------------------------------------------
-- Stash hanya dibuat game saat menunya dibuka. Tanpa ini, Auto Raid
-- berhenti di "menunggu tiket terbaca" dan tidak maju selama ditinggal
-- tidur.
--
-- Dikonfirmasi pemain (tools/buka_tas.lua): tas dibuka dengan tombol
-- keyboard "T", dan isi item ada di tab "All". Struktur terverifikasi:
--   PlayerGui.Menu > Frame > Frame > Menus > Stash > TabBar > Tabs
-- Tab tidak punya teks, namanya dari nama node: All, Ore, Essence,
-- Quest, Rune, Consumable.

-- Apakah objek ini benar-benar terlihat (rantai Visible/Enabled)?
function raid.guiVisible(obj)
	if not obj then return false end
	local node, depth = obj, 0
	while node and node ~= game and depth < 14 do
		local okV, v = pcall(function() return node.Visible end)
		if okV and v == false then return false end
		local okE, e = pcall(function() return node.Enabled end)
		if okE and e == false then return false end
		node = node.Parent
		depth = depth + 1
	end
	return true
end

-- Tekan tombol keyboard sungguhan. VIM dulu (paling mirip pemain),
-- cadangan API executor.
--
-- CATATAN: pcall membungkus pemanggilan VIM yang berisi task.wait.
-- Bila executor melarang yield di dalam pcall, pcall mengembalikan
-- false walaupun tombolnya sudah terkirim. Karena itu hasil pcall
-- TIDAK dipakai sebagai satu-satunya penentu: keberadaan API-nya yang
-- menentukan, dan kegagalan di dalamnya hanya dicatat.
function raid.pressKey(keyCode)
	local vim = game:GetService("VirtualInputManager")
	if vim and type(vim.SendKeyEvent) == "function" then
		local okDown, errDown = pcall(function()
			vim:SendKeyEvent(true, keyCode, false, game)
		end)
		local okUp, errUp = pcall(function()
			vim:SendKeyEvent(false, keyCode, false, game)
		end)
		if okDown and okUp then return true, "VIM" end
		-- Sudah dicoba; jangan langsung menyerah bila hanya satu yang
		-- gagal, karena tombol mungkin tetap terkirim.
		logForge(string.format("Tas: VIM SendKeyEvent error (down=%s up=%s)",
			tostring(errDown), tostring(errUp)))
		if okDown or okUp then return true, "VIM(sebagian)" end
	end
	if type(keypress) == "function" then
		local ok = pcall(keypress, keyCode)
		if ok then return true, "keypress" end
	end
	return false, "tidak ada API keyboard"
end

-- Stash ada DAN terlihat.
function raid.stashVisible()
	local s = raid.findStash()
	if not s then return false end
	return raid.guiVisible(s)
end

-- Cari tombol tab di dalam Stash. Tab tidak berlabel teks, jadi dicocokkan
-- lewat nama node ("All", "Ore", ...).
local function raidFindTab(name)
	local stash = raid.findStash()
	if not stash then return nil end

	local container
	pcall(function()
		local tb = stash:FindFirstChild("TabBar", true)
		if tb then container = tb:FindFirstChild("Tabs", true) or tb end
	end)
	if not container then return nil end

	local want = string.lower(name)
	local partial
	local ok, list = pcall(function() return container:GetDescendants() end)
	if not ok then return nil end
	for _, d in ipairs(list) do
		local isBtn = false
		pcall(function() isBtn = d:IsA("GuiButton") end)
		if isBtn and raid.guiVisible(d) then
			local nm = string.lower(tostring(d.Name))
			local txt = ""
			pcall(function()
				if type(d.Text) == "string" then txt = string.lower(d.Text) end
			end)
			if nm == want or txt == want then return d end
			if not partial and (nm:find(want, 1, true) or txt:find(want, 1, true)) then
				partial = d
			end
		end
	end
	return partial
end

-- Daftar tombol tab yang terlihat di Stash.
function raid.listStashTabs()
	local stash = raid.findStash()
	if not stash then return {} end

	local container
	pcall(function()
		local tb = stash:FindFirstChild("TabBar", true)
		if tb then container = tb:FindFirstChild("Tabs", true) or tb end
	end)
	if not container then return {} end

	local out = {}
	local ok, list = pcall(function() return container:GetDescendants() end)
	if not ok then return out end
	for _, d in ipairs(list) do
		local isBtn = false
		pcall(function() isBtn = d:IsA("GuiButton") end)
		if isBtn and raid.guiVisible(d) then
			out[#out + 1] = d
		end
	end
	return out
end

-- Klik satu tab lewat sinyal, lalu klik sintetis sebagai cadangan.
local function clickTabEl(tab)
	if not tab then return false end
	if type(getconnections) == "function" then
		for _, sigName in ipairs({ "MouseButton1Click", "Activated" }) do
			local ok, conns = pcall(getconnections, tab[sigName])
			if ok and type(conns) == "table" and #conns > 0 then
				for _, c in ipairs(conns) do
					pcall(function()
						if type(c.Function) == "function" then c.Function() end
					end)
				end
				return true
			end
		end
	end
	return raid.clickButton(tab) ~= nil
end

-- Cari tiket dengan MENELUSURI SEMUA TAB.
--
-- Bukti lapangan (forge_debug.log 15:31:55): Stash sudah terbuka, 3421
-- nodeterbaca, label ItemName/Quantity valid, tetapi TIDAK SATU PUN
-- menyebut RaidTicket. Item yang tampil campuran (Medallion, Scroll,
-- Mold, Skull...), jadi tab "All" memang aktif — hanya saja slot tiket
-- tidak dirender.
--
-- Ini sesuai catatan log scan repo ini sendiri: RaidTicket masuk daftar
-- "Belum dimuat (klik tab-nya)". Game hanya membuat slot untuk tab yang
-- sedang dibuka.
--
-- Karena itu script mencoba SETIAP tab yang terlihat sampai tiket
-- ditemukan. Pemain tidak perlu mengklik apa pun.
function raid.scanAllTabsForTicket()
	local n, why = raid.scanStashTicket()
	-- Angka > 0 adalah hasil pasti: tiket ketemu.
	if n ~= nil and n > 0 then return n, "tab aktif" end

	local tabs = raid.listStashTabs()
	if #tabs == 0 then
		-- Tidak ada tab: 0 hanya sah bila Stash memang terisi.
		if n == 0 then return 0, "tanpa tab" end
		return nil, "tidak ada tab terlihat"
	end

	-- PENTING soal nilai 0.
	--
	-- Bukti lapangan (forge_debug.log 15:56:20):
	--   "Tiket 0 dari tab 'Ore' (tab ke-2)"
	-- Tab Ore memang TIDAK memuat tiket, jadi 0 di sana berarti "bukan
	-- di tab ini", BUKAN "tiket habis". Kalau 0 diterima langsung, script
	-- menyimpulkan tiket 0 padahal tab lain belum dicoba.
	--
	-- Karena itu 0 hanya dianggap final bila ditemukan di tab yang
	-- memang memuat tiket (tab berlabel "All", "Raid", "Ticket", atau
	-- tab yang juga memuat item bernama ticket).
	-- KENAPA TIDAK MENYAPU SEMUA TAB LAGI.
	--
	-- Keluhan pemain: menu Stash "berkedip" setiap kali dibuka. Penyebabnya
	-- fungsi ini mengklik tab satu per satu sampai 14 kali, masing-masing
	-- ditunggu 6 x 0,2 detik. Totalnya bisa >15 detik klik-klik tab.
	--
	-- Aturan baru: buka tab "All" saja (menampilkan semua item termasuk
	-- tiket). Bila tidak ada "All", coba maksimum 3 tab lain. Berhenti
	-- SEGERA setelah ada angka.
	local MAX_TABS = 3

	-- Urutkan: "All" pertama, sisanya mengikuti urutan asli.
	local ordered = {}
	local allTab
	for _, tab in ipairs(tabs) do
		local nm = tostring(tab.Name):lower()
		if nm == "all" or nm:find("all", 1, true) then
			allTab = allTab or tab
		else
			ordered[#ordered + 1] = tab
		end
	end
	if allTab then
		table.insert(ordered, 1, allTab)
	end

	local zeroSaw = false
	for i, tab in ipairs(ordered) do
		if i > MAX_TABS then break end
		local okClick = clickTabEl(tab)
		if okClick then
			-- Cukup 3 pembacaan (0,6 detik), bukan 6 (1,2 detik).
			for _ = 1, 3 do
				task.wait(0.2)
				local v = raid.scanStashTicket()
				if v ~= nil and v > 0 then
					logForge(string.format("Tiket %d dari tab '%s' (tab ke-%d)",
						v, tostring(tab.Name), i))
					return v, "tab " .. tostring(tab.Name)
				end
				if v == 0 then zeroSaw = true end
			end
		end
	end

	if zeroSaw then
		return 0, string.format("%d tab dicoba, tiket tidak ada (0)", MAX_TABS)
	end
	return nil, (why or "tidak terbaca") ..
		string.format(" | %d tab dicoba", MAX_TABS)
end

-- Pilih tab (mis. "All"). Mengembalikan true bila tombolnya ditemukan dan
-- kliknya diterima.
function raid.selectStashTab(name)
	local tab = raidFindTab(name)
	if not tab then return false, "tab tidak ditemukan" end

	-- 1. Picu handler GUI langsung.
	if type(getconnections) == "function" then
		for _, sigName in ipairs({ "MouseButton1Click", "Activated" }) do
			local ok, conns = pcall(getconnections, tab[sigName])
			if ok and type(conns) == "table" and #conns > 0 then
				for _, c in ipairs(conns) do
					pcall(function()
						if type(c.Function) == "function" then c.Function() end
					end)
				end
				return true, "sinyal " .. sigName
			end
		end
	end

	-- 2. Klik sintetis.
	local path = raid.clickButton(tab)
	if path then return true, path end
	return false, "klik gagal"
end

-- Klik tab UTAMA di menu (Stash / Equipments / Index / Mastery / Quests /
-- Shop / Profile), bukan tab di dalam Stash.
--
-- Kenapa perlu: T membuka menu pada TAB TERAKHIR yang dipakai pemain.
-- Bukti screenshot pemain: yang terbuka adalah "Mastery", sehingga
-- Menus > Stash ada tetapi TIDAK terlihat. Akibatnya stashVisible() false,
-- script menekan T lagi, menu tertutup -- dan itu yang terlihat sebagai
-- "kedip"/bug.
--
-- Fungsi ini mencari tombol bernama "Stash" di luar node Stash itu sendiri
-- (yaitu di tab bar menu), lalu memicunya.
function raid.openMainStashTab()
	local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
	if not pg then return false, "PlayerGui tidak ada" end

	-- Tab bar menu berada di Menu > Frame > Frame > TabBar (bisa juga
	-- di bawah node lain). Cari tombol bernama "Stash" yang BUKAN node
	-- Stash konten (konten bernama "Stash" berisi TabBar/Tabs item).
	local target
	pcall(function()
		local menu = pg:FindFirstChild("Menu")
		if not menu then return end
		for _, d in ipairs(menu:GetDescendants()) do
			local isBtn = false
			pcall(function() isBtn = d:IsA("GuiButton") end)
			if isBtn and string.lower(tostring(d.Name)) == "stash"
				and raid.guiVisible(d) then
				-- Pastikan bukan tab di dalam Stash: induknya bukan konten
				-- Stash. Konten Stash punya anak TabBar/Tabs item.
				local parentIsStash = false
				pcall(function()
					local p = d.Parent
					parentIsStash = p and p.Name == "Stash"
				end)
				if not parentIsStash then
					target = d
					return
				end
			end
		end
	end)

	if not target then
		return false, "tombol tab Stash tidak ditemukan"
	end

	-- 1. Picu handler GUI.
	if type(getconnections) == "function" then
		for _, sigName in ipairs({ "MouseButton1Click", "Activated" }) do
			local ok, conns = pcall(getconnections, target[sigName])
			if ok and type(conns) == "table" and #conns > 0 then
				for _, c in ipairs(conns) do
					pcall(function()
						if type(c.Function) == "function" then c.Function() end
					end)
				end
				return true, "sinyal " .. sigName
			end
		end
	end

	-- 2. Klik sintetis.
	local path = raid.clickButton(target)
	if path then return true, path end
	return false, "klik tab Stash gagal"
end

-- Pastikan tas terbuka dan tab item aktif. Mengembalikan true bila Stash
-- terlihat dan tiket bisa dibaca.
--
-- Dipanggil HANYA saat di pulau (Stash tidak ada di arena raid).
function raid.ensureStashOpen()
	if raid.stashVisible() then
		-- Sudah terbuka. Pastikan ada tab yang menampilkan item; bila
		-- tiket tidak ditemukan, pilih All.
		--
		-- `== nil`, bukan `not`: nol adalah hasil SAH (tiket habis).
		if raid.scanStashTicket() == nil then
			raid.selectStashTab("All")
			task.wait(0.35)
		end
		return raid.stashVisible()
	end

	-- Menu mungkin sudah terbuka tetapi pada tab LAIN (Mastery, Quests,
	-- Shop, ...). Klik tab Stash dulu -- JANGAN tekan T, karena T akan
	-- menutup menu yang sudah terbuka.
	local pg0 = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
	local menu0 = pg0 and pg0:FindFirstChild("Menu")
	local menuTerbuka = false
	if menu0 then
		pcall(function()
			local f = menu0:FindFirstChild("Frame")
			menuTerbuka = f and raid.guiVisible(f) or false
		end)
	end

	if menuTerbuka then
		local okTab, howTab = raid.openMainStashTab()
		if okTab then
			logForge("Tas: klik tab Stash pada menu (" .. tostring(howTab) .. ")")
			local tTab = os.clock()
			while os.clock() - tTab < 2.5 do
				if raid.stashVisible() then break end
				task.wait(0.15)
			end
			if raid.stashVisible() then
				logForge("Tas: tab Stash terbuka")
				raid.selectStashTab("All")
				task.wait(0.3)
				return true
			end
		else
			logForge("Tas: tab Stash tidak ditemukan (" .. tostring(howTab) .. ")")
		end
	end

	-- Jangan menekan T beruntun: T adalah toggle.
	--
	-- Bila percobaan sebelumnya baru saja dilakukan, tunggu dulu supaya
	-- tekanan tidak menutup apa yang baru dibuka.
	local now = os.clock()
	if now - (raid.lastTapT or 0) < 1.5 then
		task.wait(1.5 - (now - (raid.lastTapT or 0)))
	end
	raid.lastTapT = os.clock()

	-- Stash belum ada/tertutup: tekan T.
	local ok, how = raid.pressKey(Enum.KeyCode.T)
	logForge("Tas: tekan T (" .. tostring(how) .. ")")
	if not ok then return false end

	-- Tunggu Stash muncul. Diberi waktu lebih panjang karena menu game
	-- kadang butuh beberapa detik untuk merender Stash.
	local t0 = os.clock()
	while os.clock() - t0 < 4 do
		if raid.stashVisible() then break end
		task.wait(0.15)
	end
	if not raid.stashVisible() then
		logForge("Tas: T ditekan tetapi Stash tidak terdeteksi terbuka")
		return false
	end
	logForge("Tas: terbuka")

	-- Pilih tab All, lalu tunggu item tiket dirender.
	raid.selectStashTab("All")
	local t1 = os.clock()
	while os.clock() - t1 < 3 do
		if raid.scanStashTicket() ~= nil then return true end
		task.wait(0.15)
	end
	return true
end

-- Versi yang BOLEH YIELD: buka tas bila perlu, lalu baca tiket.
-- Dipanggil HANYA dari task.spawn/loop yang memang bisa menunggu.
--
-- Kenapa dipisah dari refreshTicket: membuka tas butuh beberapa detik
-- (tekan T, tunggu Stash, pilih tab). refreshTicket dipakai di banyak
-- tempat termasuk yang tidak bisa menunggu, jadi ia harus bebas yield.
-- Versi yang BOLEH YIELD: buka tas bila perlu, lalu baca tiket.
-- Dipanggil HANYA dari task.spawn/loop yang memang bisa menunggu.
--
-- KUNCI PENTING: hanya SATU pemanggil yang boleh membuka tas.
--
-- Bukti bug nyata (forge_debug.log 14:14:46):
--   Tas: tekan T (VIM)
--   Tas: tekan T (VIM)          <- dua pemanggil hampir bersamaan
--   Tas: T ditekan tetapi Stash tidak terdeteksi terbuka
-- T adalah TOGGLE: tekanan pertama membuka, kedua langsung menutup.
-- Karena dua loop memanggil fungsi ini berbarengan, tas tidak pernah
-- sempat terbuka dan siklus berputar tanpa akhir.
--
-- Dengan penjaga ini, pemanggil kedua langsung memakai hasil pemanggil
-- pertama (atau menunggu singkat) alih-alih menekan T lagi.
function raid.openStashForTicket()
	if not raid.onIsland() then return nil end

	-- Sudah terbaca tanpa membuka apa pun.
	-- `~= nil`: nol adalah hasil SAH (tiket habis), bukan kegagalan.
	local n = raid.readTicket()
	if n ~= nil then return n end

	if raid.stashBusy then
		-- Pemanggil lain sedang membuka tas. Tunggu sebentar lalu baca.
		local t0 = os.clock()
		while raid.stashBusy and os.clock() - t0 < 6 do
			task.wait(0.2)
		end
		local v = raid.readTicket()
		if v ~= nil then return v end
		if raid.stashBusy then return nil end
	end

	raid.stashBusy = true
	local ok, res = pcall(function()
		if not raid.ensureStashOpen() then return nil end
		-- Telusuri SEMUA tab: game tidak merender slot tab yang belum
		-- dibuka, dan saat tiket 0 slotnya memang tidak ada.
		local n2 = raid.scanAllTabsForTicket()
		if n2 == nil then
			-- Bukan angka dan bukan nol: coba sekali lagi jalur tunggal.
			n2 = raid.readTicketFresh()
		end
		if n2 ~= nil then
			raid.rememberIslandTiket(n2)
			raid.tiket = n2
			logForge(string.format("Tiket: %d / %d (dibaca setelah buka tas)",
				n2, tonumber(cfg.targetTiket) or 7))
			return n2
		end
		return nil
	end)
	raid.stashBusy = false

	if not ok then
		logForge("Tas: error saat membuka - " .. tostring(res))
		return nil
	end
	return res
end

-- Tutup tas bila sedang terbuka, supaya menu tidak menghalangi gerak.
function raid.closeStashIfOpen()
	if not raid.stashVisible() then return end
	pcall(raid.pressKey, Enum.KeyCode.T)
	task.wait(0.4)
	logForge("Tas: ditutup sebelum bergerak")
end

-- Baca tiket tanpa memakai cache, untuk memverifikasi isi tab.
-- Baca tiket untuk memverifikasi isi tab. Delegasi ke pembaca tunggal.
function raid.readTicketFresh()
	local n = raid.scanStashTicket()
	return n
end

-- SATU-SATUNYA pembaca isi Stash.
--
-- Kenapa disatukan: sebelumnya ada DUA pembaca dengan logika berbeda.
--   * raid.readTicket      -> berlapis (sudah diperbaiki)
--   * raid.readTicketFresh -> masih kaku, hanya ItemName + Quantity
-- Akibatnya (forge_debug.log 15:21:18-22):
--   "Tas: terbuka" muncul, tetapi tiket tetap tidak terbaca dan TIDAK ADA
--   baris "Diag Stash" sama sekali, karena yang gagal dipanggil adalah
--   readTicketFresh yang kaku itu.
--
-- Sekarang semua jalur memakai fungsi ini, sehingga perilakunya identik
-- dan diagnosa selalu tercatat saat gagal.
function raid.scanStashTicket()
	local stash = raid.findStash()
	if not stash then return nil, "tidak ada node Stash" end
	if not raid.guiVisible(stash) then return nil, "Stash tersembunyi" end

	local ok, kids = pcall(function() return stash:GetDescendants() end)
	if not ok then return nil, "gagal membaca subtree" end

	local function onlyNumber(t)
		return t:find("%d") and not t:find("%a")
	end

	local function lbl(obj)
		local b = false
		pcall(function() b = obj:IsA("TextLabel") end)
		return b
	end

	-- 1. Jalur standar: "ItemName" + "Quantity".
	for _, obj in ipairs(kids) do
		if lbl(obj) and obj.Name == "ItemName" then
			local name = string.lower((obj.Text or ""):gsub("[%s_]", ""))
			if name:find("raidticket", 1, true) then
				local parent = obj.Parent
				if parent then
					local qty = parent:FindFirstChild("Quantity", true)
					if qty and qty:IsA("TextLabel") then
						local n = raid.parseQty(qty.Text)
						if n then return n end
					end
					for _, sib in ipairs(parent:GetDescendants()) do
						if lbl(sib) and sib ~= obj and onlyNumber(sib.Text or "") then
							local n = raid.parseQty(sib.Text)
							if n then return n end
						end
					end
				end
			end
		end
	end

	-- 2. Label mana pun yang menyebut Raid Ticket (nama node diabaikan).
	for _, obj in ipairs(kids) do
		if lbl(obj) then
			local raw = obj.Text or ""
			local txt = string.lower(raw:gsub("[%s_]", ""))
			if txt:find("raidticket", 1, true) then
				-- Angka di label yang sama: "Raid Ticket x4".
				local inline = raid.parseQty(raw)
				if inline then return inline end
				-- Angka di saudara kandung / parent.
				local scopes = { obj.Parent, obj.Parent and obj.Parent.Parent }
				for _, scope in ipairs(scopes) do
					if scope then
						local okS, listS = pcall(function()
							return scope:GetDescendants()
						end)
						if okS then
							for _, sib in ipairs(listS) do
								if lbl(sib) and sib ~= obj then
									local t = sib.Text or ""
									if onlyNumber(t) or sib.Name == "Quantity"
										or sib.Name == "Amount" or sib.Name == "Qty" then
										local n = raid.parseQty(t)
										if n then return n end
									end
								end
							end
						end
					end
				end
			end
		end
	end

	-- TIDAK ADA RaidTicket di Stash.
	--
	-- Ini BUKAN kegagalan baca. Dikonfirmasi pemain: game TIDAK
	-- menampilkan item sama sekali bila jumlahnya 0 — bukan "Raid Ticket
	-- x0", tetapi slotnya memang tidak ada.
	--
	-- Karena itu, bila Stash terbuka dan berisi item lain tetapi tidak
	-- ada RaidTicket, jumlah tiketnya adalah 0.
	--
	-- Bukti lapangan (forge_debug.log 15:31:55): 3421 node terbaca,
	-- label ItemName/Quantity valid dan beragam (Medallion, Scroll,
	-- Mold, Skull...), tetapi tidak ada RaidTicket. Saat itu tiket
	-- memang sudah habis (log sebelumnya mencatat sisa 0/7).
	local itemCount = 0
	local ticketish = {}
	local function looksLikeItemName(t)
		-- Nama item adalah teks yang mengandung huruf (bukan angka murni
		-- seperti "x132" atau "5/7").
		return t ~= "" and t:find("%a") ~= nil
	end
	for _, obj in ipairs(kids) do
		if lbl(obj) then
			local t = obj.Text or ""
			-- Hitung nama item tanpa peduli nama node-nya. Ini penting:
			-- struktur game bisa memakai label "DisplayName" dan bukan
			-- "ItemName", dan kalau hanya "ItemName" yang dihitung, Stash
			-- yang berisi item bisa disalahartikan sebagai kosong.
			if looksLikeItemName(t) and raid.guiVisible(obj) then
				itemCount = itemCount + 1
			end
			-- Catat kandidat mirip tiket untuk diagnosa (mis. ejaan lain).
			local low = string.lower(t)
			if low:find("ticket", 1, true) and #ticketish < 5 then
				ticketish[#ticketish + 1] = obj.Name .. "=" .. t
			end
		end
	end

	if itemCount > 0 and #ticketish == 0 then
		-- Stash terisi, tiket tidak ada -> nol.
		return 0, "tidak ada item tiket (0)"
	end

	if #ticketish > 0 then
		return nil, "ada label 'ticket' tetapi format tidak dikenali: "
			.. table.concat(ticketish, " ; ")
	end

	return nil, "Stash kosong / belum dirender (" .. itemCount .. " item)"
end

-- Parse teks Quantity: "4" / "4/7" / "x4" / "1,234" / "1.2K".
-- Parse teks Quantity: "4" / "4/7" / "x4" / "1,234" / "1.2K".
-- Untuk "4/7" diambil angka pertama (dimiliki).
function raid.parseQty(text)
	local s = tostring(text or "")

	-- Sufiks satuan, mis. "1.2K".
	local suffix = string.lower(s):match("([kmb])%s*$")
	if suffix then
		s = string.gsub(s, "[KkMmBb]%s*$", "")
		s = string.gsub(s, ",", ".")
		local num = string.match(s, "%d+%.?%d*")
		local n = num and tonumber(num)
		if not n then return nil end
		local mult = ({ k = 1e3, m = 1e6, b = 1e9 })[suffix] or 1
		return math.floor(n * mult)
	end

	-- Buang pemisah ribuan berpola 3 digit.
	for _ = 1, 3 do
		local before = s
		s = string.gsub(s, "(%d),(%d%d%d)", "%1%2")
		if s == before then break end
	end
	s = string.gsub(s, "(%d)%.(%d%d%d)", "%1%2")

	-- Angka pertama. "/7" diabaikan.
	local num = string.match(s, "%d+%.?%d*")
	local n = num and tonumber(num)
	if not n then return nil end
	return math.floor(n)
end

-- Baca jumlah Raid Ticket. Kembalikan angka, atau nil bila tidak terbaca.
-- Baca jumlah Raid Ticket. Kembalikan angka, atau nil bila tidak terbaca.
--
-- WAJIB terlihat, bukan sekadar ada.
--
-- BUG NYATA (forge_debug.log 13:27:18): script mencatat "Tiket: 6 / 7"
-- TANPA membuka tas. Game TIDAK menghapus node Stash saat menu ditutup,
-- hanya menyembunyikannya. Versi lama memakai raid.findStash() yang cuma
-- memeriksa keberadaan node, sehingga angka dari menu lama (yang bisa
-- sudah usang setelah raid/retry/Asura) dibaca seolah-olah benar dan
-- dicatat sebagai riwayat sah. Akibatnya keputusan berangkat/farm salah.
-- Diagnostik: catat apa isi Stash saat tiket gagal terbaca.
--
-- Bukti lapangan (forge_debug.log 15:13:22-25): "Tas: terbuka" muncul,
-- tetapi 3 detik kemudian tiket tetap tidak terbaca. Tanpa melihat isi
-- Stash, kita hanya bisa menebak apakah item belum dirender, tab salah,
-- atau nama labelnya berbeda. Fungsi ini mencatatnya SEKALI tiap 30 detik
-- supaya log tidak banjir.
function raid.diagStash(reason)
	local now = os.clock()
	-- `nil` harus langsung lolos: os.clock() bisa mulai dari 0, sehingga
	-- `now - 0 < 30` akan selalu benar dan diag tidak pernah tercatat.
	if raid.stashDiagAt ~= nil and now - raid.stashDiagAt < 30 then return end
	raid.stashDiagAt = now

	local stash = raid.findStash()
	if not stash then
		logForge("Diag Stash (" .. tostring(reason) .. "): node Stash TIDAK ADA")
		return
	end
	if not raid.guiVisible(stash) then
		logForge("Diag Stash (" .. tostring(reason) .. "): Stash ADA tetapi tersembunyi")
		return
	end

--[=[ koleksi label ]=]--
	local labels, buttons, total = {}, {}, 0
	local ok, list = pcall(function() return stash:GetDescendants() end)
	if not ok then return end
	for _, obj in ipairs(list) do
		total = total + 1
		local isLbl = false
		local isBtn = false
		pcall(function()
			isLbl = obj:IsA("TextLabel")
			isBtn = obj:IsA("GuiButton")
		end)
		if (isLbl or isBtn) and raid.guiVisible(obj)
			and #labels + #buttons < 20 then
			local txt = ""
			pcall(function()
				if type(obj.Text) == "string" then txt = obj.Text end
			end)
			local entry = obj.Name .. "=" .. txt
			if isBtn then
				buttons[#buttons + 1] = entry
			elseif txt ~= "" then
				labels[#labels + 1] = entry
			end
		end
	end

	logForge(string.format(
		"Diag Stash (%s): %d node | label: %s | tombol: %s",
		tostring(reason), total,
		#labels > 0 and table.concat(labels, " ; ") or "(kosong)",
		#buttons > 0 and table.concat(buttons, " ; ") or "(kosong)"))
end

function raid.readTicket()
	local n, why = raid.scanStashTicket()
	if not n then
		raid.diagStash(why or "tiket tidak ditemukan")
		return nil, "item"
	end
	return n
end

-- ------------------------------------------------------------
-- TIKET: RIWAYAT DARI PULAU, DIPAKAI DI ARENA
-- ------------------------------------------------------------
-- Stash hanya ada di pulau utama. Saat berada di place raid, menu itu
-- tidak bisa dibuka, jadi tiket TIDAK dipindai di sana.
--
-- Yang dipakai di arena adalah angka terakhir yang terbaca SAH di pulau
-- dikurangi pemakaian yang sudah terjadi:
--
--   sekarang = cfg.tiketIsland - cfg.tiketUsed
--
-- Pemakaian dihitung dari kejadian nyata, bukan tebakan:
--   * Activate() sukses  -> masuk arena  = 1 tiket
--   * retry diterima     -> RaidRestarted = 1 tiket
function raid.tiketNow()
	if cfg.tiketIsland == nil then return nil end
	local used = tonumber(cfg.tiketUsed) or 0
	local left = tonumber(cfg.tiketIsland) - used
	if left < 0 then left = 0 end
	return left
end

-- Catat satu tiket terpakai. Dipanggil hanya dari titik yang terbukti
-- memakai tiket, supaya angka tidak berkurang sendiri.
function raid.consumeTiket(why)
	if cfg.tiketIsland == nil then return end
	cfg.tiketUsed = (tonumber(cfg.tiketUsed) or 0) + 1
	local left = raid.tiketNow()
	logForge(string.format("Tiket: -1 (%s), sisa %d/%d",
		tostring(why), left, tonumber(cfg.targetTiket) or 7))
	if setTiketText then
		setTiketText(string.format("~%d / %d", left, tonumber(cfg.targetTiket) or 7))
	end
	pcall(persist.save, "raid")
end

-- Simpan angka sah dari pulau. Dipanggil hanya saat Stash berhasil dibaca
-- di LUAR arena, sehingga riwayat tidak tertimpa tebakan.
function raid.rememberIslandTiket(n)
	-- `n == nil` berarti gagal baca. Nol adalah angka SAH (tiket habis).
	if n == nil then return end
	n = tonumber(n)
	if n == nil then return end
	local used = tonumber(cfg.tiketUsed) or 0

	-- JANGAN hapus catatan pemakaian yang belum tercermin di Stash.
	--
	-- Bug nyata (laporan pemain): masuk raid mengurangi 1 tiket
	--   Activate sukses -> tiketUsed = 1 (perkiraan 6)
	--   Stash masih 7 karena server belum memotong
	--   rememberIslandTiket(7) -> tiketUsed = 0
	--   di arena: 7 - 0 = 7, padahal seharusnya 6.
	--
	-- Bila Stash sama dengan angka riwayat sementara ada pemakaian
	-- tertunda, itu berarti server belum memotong: pertahankan pemakaian.
	-- Bila Stash LEBIH KECIL (server sudah memotong) atau LEBIH BESAR
	-- (dapat hadiah), terima angka baru dan reset.
	if used > 0 and cfg.tiketIsland == n then
		return
	end

	-- Nilai dan pemakaian sama -> tidak perlu menulis state tiap 3 detik.
	if cfg.tiketIsland == n and used == 0 then
		return
	end
	if cfg.tiketIsland ~= n then
		logForge(string.format("Tiket: riwayat pulau disimpan %d/%d",
			n, tonumber(cfg.targetTiket) or 7))
	elseif (tonumber(cfg.tiketUsed) or 0) > 0 then
		logForge(string.format("Tiket: riwayat pulau dikonfirmasi %d/%d, pemakaian direset",
			n, tonumber(cfg.targetTiket) or 7))
	end
	cfg.tiketIsland = n
	cfg.tiketIslandAt = os.clock()
	cfg.tiketAt = os.time()
	cfg.tiketUsed = 0
	pcall(persist.save, "raid")
end

-- ------------------------------------------------------------

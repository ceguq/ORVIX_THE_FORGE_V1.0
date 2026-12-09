-- TIKET REAL-TIME DARI REPLICAWRITE
-- ------------------------------------------------------------
-- Inilah solusi sebenarnya untuk "tidak perlu buka Stash".
--
-- Menu inventory hanya membuat slot item untuk tab yang sedang dibuka,
-- sehingga tiket tidak terbaca kalau tabnya tidak dibuka. Tapi server
-- SUDAH mengirim jumlah tiket lewat remote, tanpa peduli tab mana yang
-- terbuka. Bukti dari log scan di repo ini (docs/alur-log-raid.md) dan
-- dari log pemain:
--
--   IN ReplicaWrite [RemoteEvent] 1, 10, "RaidTicket", 1
--
-- Empat argumen itu kemungkinan (id, slot, namaItem, jumlah). Karena
-- arti pastinya belum dipastikan, pembacaannya dibuat berdasarkan NAMA:
-- cari argumen teks yang menyebut "RaidTicket", lalu ambil angka
-- sesudahnya sebagai jumlah. Bila tidak ada angka sesudahnya, pakai
-- angka sebelumnya.
--
-- Nilai ini adalah KEBENARAN SERVER, jadi diperlakukan sebagai angka sah:
-- riwayat dan pemakaian direset mengikutinya. Efek sampingnya, bug
-- "masih 7/7 setelah teleport" juga hilang karena tidak lagi menebak.
raid.ticketFeed = { live = nil, at = 0, hooked = 0, rawLogged = 0, conns = {}, attached = {} }

local function flattenArgs(v, out, depth)
	if depth > 3 then return end
	if type(v) == "table" then
		for _, x in pairs(v) do flattenArgs(x, out, depth + 1) end
	else
		out[#out + 1] = v
	end
end

-- Ringkas isi tabel untuk log. TANPA ini, log hanya menulis "<table>"
-- sehingga isi payload tidak pernah terlihat -- itu yang terjadi pada
-- log pemain: "ReplicaWrite mentah: 118, <table>, 373.128".
local function describeValue(v, depth)
	depth = depth or 0
	if type(v) == "string" then return '"' .. v .. '"' end
	if type(v) ~= "table" then return tostring(v) end
	if depth >= 2 then return "{...}" end
	local parts = {}
	local n = 0
	for k, x in pairs(v) do
		n = n + 1
		if n > 12 then parts[#parts + 1] = "..." break end
		local key = (type(k) == "string") and k or tostring(k)
		parts[#parts + 1] = key .. "=" .. describeValue(x, depth + 1)
	end
	return "{" .. table.concat(parts, ", ") .. "}"
end

-- ------------------------------------------------------------
-- PARSER REPLICAWRITE (format nyata dari game)
-- ------------------------------------------------------------
-- Bentuk payload yang TERBUKTI dari forge_debug.log:
--
--   ReplicaWrite mentah: 110, {1="Weapon", 2="Damage"}, 437.99
--   ReplicaWrite mentah: 110, {1="Stamina"}, 350
--   ReplicaWrite mentah: 109, {1="CurrentIsland"}, "Crimson Sakura Isles"
--
-- Jadi: (idReplica, PATH, nilai). Tabel kedua adalah JALUR kunci, bukan
-- objek item. Nilai ada di argumen ketiga.
--
-- Konsekuensinya parser lama SALAH: ia mencari angka di mana saja di
-- dalam tabel dan bisa mengambil angka yang bukan jumlah tiket. Bukti
-- dari log: "Tiket (replica): 2/7" padahal Stash barusan 5/7.
--
-- Aturan baru:
--   * Jalur dibentuk dari tabel: {1="A",2="B"} -> "A.B"
--   * Hanya dianggap tiket bila segmen TERAKHIR jalur menyebut
--     "RaidTicket" (mis. "Inventory.RaidTicket").
--   * Nilainya adalah argumen setelah jalur (angka).
local function replicaPath(t)
	if type(t) ~= "table" then return nil end
	local parts = {}
	for i = 1, 32 do
		local v = t[i]
		if v == nil then break end
		if type(v) == "string" or type(v) == "number" then
			parts[#parts + 1] = tostring(v)
		else
			return nil
		end
	end
	-- Jalur juga bisa memakai kunci teks.
	if #parts == 0 then
		local keys = {}
		for k, v in pairs(t) do
			if (type(k) == "string" or type(k) == "number")
				and (type(v) == "string" or type(v) == "number") then
				keys[#keys + 1] = tostring(k) .. "=" .. tostring(v)
			else
				return nil
			end
		end
		if #keys == 0 then return nil end
		return table.concat(keys, ".")
	end
	return table.concat(parts, ".")
end

-- Apakah jalur ini menunjuk RaidTicket, dan bila ada angka di belakang
-- segmen terakhir?
--
--   "RaidTicket"            -> ya, tanpa angka
--   "Inventory.RaidTicket"  -> ya, tanpa angka
--   "RaidTicket.6"          -> ya, dengan angka 6 (jumlahnya di jalur)
--   "Weapon.Damage"         -> bukan
local function pathTicketValue(path)
	if not path then return nil end
	local segs = {}
	for s in string.gmatch(path, "[^%.]+") do segs[#segs + 1] = s end
	if #segs == 0 then return nil end

	-- Cari segmen terakhir yang BUKAN angka.
	local nameIdx
	for i = #segs, 1, -1 do
		if not tonumber(segs[i]) then nameIdx = i break end
	end
	if not nameIdx then return nil end

	local nm = string.lower((string.gsub(segs[nameIdx], "[%s_]", "")))
	if not string.find(nm, "raidticket", 1, true) then return nil end

	-- Angka setelah nama = jumlah.
	for i = nameIdx + 1, #segs do
		local n = tonumber(segs[i])
		if n then return math.floor(n) end
	end
	return false -- cocok, tetapi jumlahnya bukan di jalur
end

function raid.parseTicketReplica(...)
	if select("#", ...) == 0 then return nil end

	local args = table.pack(...)

	-- Format nyata: (id, pathTable, value)
	for i = 1, args.n do
		local path = replicaPath(args[i])
		if path then
			local q = pathTicketValue(path)
			if q then return q end
			if q == false then
				-- Jalur menunjuk RaidTicket; nilainya di argumen sesudahnya.
				for j = i + 1, args.n do
					local v = args[j]
					if type(v) == "number" then return math.floor(v) end
				end
				return nil
			end
		end
	end

	-- Cadangan: bentuk posisional lama 1, 10, "RaidTicket", 6
	local flat = {}
	for i = 1, args.n do flattenArgs(args[i], flat, 0) end

	local idx
	for i, v in ipairs(flat) do
		if type(v) == "string" then
			local s = string.lower((string.gsub(v, "[%s_]", "")))
			if string.find(s, "raidticket", 1, true) then idx = i break end
		end
	end
	if not idx then return nil end

	for i = idx + 1, #flat do
		if type(flat[i]) == "number" then return math.floor(flat[i]) end
	end
	for i = idx - 1, 1, -1 do
		if type(flat[i]) == "number" then return math.floor(flat[i]) end
	end
	return nil
end

-- Putus SEMUA listener ReplicaWrite yang pernah dipasang.
--
-- Kenapa wajib: script dimuat ulang setiap pindah place (rejoin). Tanpa
-- pemutusan, setiap sesi baru menambah satu listener sementara listener
-- lama tetap hidup menempel di remote yang sama.
--
-- Bukti nyata dari forge_debug.log 02:36-03:44:
--   * "Replica: listener terpasang" muncul 3x dalam 2 menit
--   * "ReplicaWrite mentah: 2, {1=\"Stamina\"}, 453.1814" muncul 6x
--     dengan nilai IDENTIK -> enam listener menangkap event yang sama
--   * RAM Roblox naik 1.393 MB -> 2.379 MB lalu hang
--
-- Setiap listener juga memegang closure berisi `table.pack(...)`, jadi
-- tiap event menahan memori sampai koneksinya diputus.
function raid.unhookTicketFeed()
	local conns = raid.ticketFeed and raid.ticketFeed.conns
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

	-- attached adalah tabel berisi referensi Instance; kosongkan supaya
	-- remote bisa dipasangi listener lagi di sesi berikutnya dan supaya
	-- Instance lama tidak ditahan hidup oleh tabel ini.
	if raid.ticketFeed.attached then
		if table.clear then
			table.clear(raid.ticketFeed.attached)
		else
			for k in pairs(raid.ticketFeed.attached) do
				raid.ticketFeed.attached[k] = nil
			end
		end
	end

	raid.ticketFeed.hooked = 0
	-- JANGAN reset rawLogged di sini.
	--
	-- Nilai itu adalah penghitung seumur sesi: "sudah berapa payload
	-- mirip-tiket yang dicatat". Bila direset setiap kali listener
	-- dipasang ulang, batas 6 tidak pernah tercapai dan log dibanjiri
	-- "ReplicaWrite mentah" (terbukti di log pemain: ratusan baris
	-- Stamina berulang tiap detik).
	return n
end

function raid.hookTicketFeed()
	-- FUNGSI INI DIPANGGIL TIAP ~3 DETIK oleh raid.refreshTicket().
	--
	-- Karena itu ia HARUS idempoten: bila listener yang sudah terpasang
	-- masih menempel pada remote yang sah, jangan disentuh sama sekali.
	--
	-- Kesalahan sebelumnya: fungsi ini memutus lalu memasang ulang setiap
	-- panggilan. Akibatnya log dipenuhi "listener terpasang" tiap 3 detik
	-- dan listener dibuat-hancurkan terus-menerus.
	--
	-- Penjaga `hooked > 0` saja juga tidak cukup: setelah pindah place,
	-- angka itu masih > 0 padahal remote lama sudah mati. Jadi yang
	-- diperiksa adalah apakah SEMUA remote yang tercatat masih hidup.
	if raid.ticketFeed.hooked > 0 then
		local allAlive = true
		for obj in pairs(raid.ticketFeed.attached or {}) do
			-- `Parent ~= nil` berarti Instance masih terpasang di pohon
			-- game. Setelah pindah place, remote lama kehilangan Parent.
			local ok, parent = pcall(function() return obj.Parent end)
			if not ok or parent == nil then
				allAlive = false
				break
			end
		end
		if allAlive then
			return raid.ticketFeed.hooked
		end
		-- Remote lama sudah mati: bersihkan lalu pasang lagi di bawah.
		raid.unhookTicketFeed()
	end

	if #(raid.ticketFeed.conns or {}) > 0 then
		raid.unhookTicketFeed()
	end

	local function attach(obj, why)
		if not obj or not obj:IsA("RemoteEvent") then return end
		-- Satu remote bisa ditemukan lewat beberapa jalur (FindFirstChild
		-- dan GetDescendants). Tanpa penjaga ini, listener terpasang dua
		-- kali pada objek yang sama sehingga setiap tiket diproses dua
		-- kali: terlihat di uji sebagai dua log "listener terpasang"
		-- untuk ReplicatedStorage.ReplicaWrite.
		if raid.ticketFeed.attached[obj] then return end
		raid.ticketFeed.attached[obj] = true
		local ok = pcall(function()
			local c = obj.OnClientEvent:Connect(function(...)
				local a = table.pack(...)
				local txt
				-- Log dibatasi, KECUALI yang menyebut tiket. Entri tiket
				-- selalu dicatat supaya nilainya bisa diverifikasi dari
				-- log game, bukan dari tebakan.
				local function render()
					if txt then return txt end
					local parts = {}
					for i = 1, a.n do
						parts[#parts + 1] = describeValue(a[i], 0)
					end
					txt = table.concat(parts, ", ")
					return txt
				end

				local mentionsTicket = false
				for i = 1, a.n do
					local v = a[i]
					if type(v) == "table" then
						for _, x in pairs(v) do
							if type(x) == "string"
								and string.find(string.lower(x), "raidticket", 1, true) then
								mentionsTicket = true
							end
						end
					elseif type(v) == "string"
						and string.find(string.lower(v), "raidticket", 1, true) then
						mentionsTicket = true
					end
				end

				if mentionsTicket then
					logForge("ReplicaWrite TIKET: " .. render())
				elseif raid.ticketFeed.rawLogged < 6 then
					raid.ticketFeed.rawLogged = raid.ticketFeed.rawLogged + 1
					logForge("ReplicaWrite mentah: " .. render())
				end

				-- JALUR CEPAT: hanya parse bila payload menyebut tiket.
				--
				-- Sebelumnya parseTicketReplica dipanggil untuk SETIAP
				-- event, termasuk "Stamina" dan "StaminaRegenTimer" yang
				-- datang puluhan kali per detik. Fungsi itu membuat tabel
				-- baru + menelusuri semua argumen, jadi biayanya terbuang.
				--
				-- log menunjukkan dampaknya: ratusan baris
				-- "ReplicaWrite mentah: 106, {1=\"Stamina\"}" per menit.
				if not mentionsTicket then return end

				-- CATATAN: versi asli memanggil parseTicketReplica DUA KALI
				-- berturut-turut pada baris yang identik (bug di sumber,
				-- bukan akibat pemecahan). Cukup sekali.
				local q = raid.parseTicketReplica(table.unpack(a, 1, a.n))
				if q ~= nil then
					-- PENTING: angka pada ReplicaWrite RaidTicket BUKAN
					-- jumlah total di tas, melainkan JUMLAH PERUBAHAN.
					--
					-- Bukti nyata (forge_debug.log 04:29:12):
					--   ReplicaWrite TIKET: 107, 10, "RaidTicket", 1
					--   Tiket (replica): 1/7        <- SALAH
					--   Tiket: -1 (masuk arena), sisa 0/7
					-- Saat itu tiket sebenarnya 7, lalu terpakai 1 menjadi 6.
					-- Angka "1" adalah banyaknya tiket yang berubah.
					--
					-- Versi sebelumnya menganggapnya total sehingga tiket
					-- langsung runtuh ke 1 lalu 0. Sekarang nilai itu hanya
					-- dipakai sebagai SINYAL bahwa tiket berubah: kita
					-- catat, lalu baca ulang sumber yang sah (Stash di pulau).
					raid.ticketFeed.live = nil   -- bukan angka total
					raid.ticketFeed.at = os.clock()
					raid.ticketFeed.why = why
					raid.ticketFeed.lastDelta = q
					raid.ticketFeed.dirty = true

					logForge(string.format("Tiket berubah di server (delta %d), membaca ulang", q))

					-- Bila sedang di pulau, Stash bisa dibaca langsung.
					if raid.onIsland and raid.onIsland() then
						local fresh = raid.readTicket()
						if fresh then
							raid.rememberIslandTiket(fresh)
							raid.tiket = fresh
							raid.ticketFeed.dirty = false
							if setTiketText then
								setTiketText(string.format("%d / %d", fresh,
									tonumber(cfg.targetTiket) or 7))
							end
						end
					end
				end
			end)
			raid.ticketFeed.conns[#raid.ticketFeed.conns + 1] = c
			raid.ticketFeed.hooked = raid.ticketFeed.hooked + 1
		end)
		if ok then
			logForge("Replica: listener terpasang di " .. why)
		end
	end

	local roots = { RS, workspace }
	local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
	if pg then roots[#roots + 1] = pg end
	if LocalPlayer then roots[#roots + 1] = LocalPlayer end

	for _, root in ipairs(roots) do
		if root then
			pcall(function()
				local direct = root:FindFirstChild("ReplicaWrite", true)
				if direct then attach(direct, "ReplicaWrite[" .. root.Name .. "]") end
			end)
			pcall(function()
				for _, obj in ipairs(root:GetDescendants()) do
					if obj:IsA("RemoteEvent")
						and (obj.Name == "ReplicaWrite" or obj.Name == "ReplicaSet") then
						attach(obj, obj:GetFullName())
					end
				end
			end)
		end
	end

	if raid.ticketFeed.hooked == 0 then
		logForge("Replica: remote ReplicaWrite tidak ditemukan")
	end
	return raid.ticketFeed.hooked
end

-- ------------------------------------------------------------

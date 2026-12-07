-- ============================================================
-- MESIN ARENA
-- Mulai aktif saat karakter SUDAH di dalam arena Asura.
-- ============================================================

local RUNNING = false
local engineToken = 0
local attacking = false
local lastSwingAt = 0

local BOSS_PATTERN = "asura"
local BOSS_MIN_HEALTH = 5000
local BOSS_MAX_HEALTH = 1e9

local SPAWN_TIMEOUT = 20
local RETURN_TIMEOUT = 20

-- Acuan posisi portal di pulau utama. Dipakai HANYA sebagai pembanding
-- jarak untuk membedakan "di arena" dan "sudah kembali ke pulau".
-- Arena berada di pulau terpisah, jadi jarak ke titik ini melonjak >600
-- saat karakter di arena (heuristik yang sama dipakai engine lama).
local PORTAL_POS = Vector3.new(90.762, 128.2, 226.069)
local RETURN_MAX_DISTANCE = 600

local phaseName = "TUNGGU_SPAWN"
local kills = 0
local spawnWaitStart = 0
local respawnStart = 0
local phase1Max = nil
local arenaPos = nil
local trackedBoss = nil
local lastTeleportPos = nil

logForge = function(msg)
	local line = os.date("%H:%M:%S", os.time()) .. "  " .. msg
	print("[FORGE] " .. line)
	if setLogText then setLogText(line) end
	-- Salin ke file agar bisa diperiksa meski print() tidak masuk log
	-- Roblox (Madium tidak meneruskannya ke file).
	pcall(persist.debug, msg)
end

local function setPhase(p)
	phaseName = p
	if setStateText then setStateText(p) end
end

setStatus = function(s)
	if setStatusText then setStatusText(s) end
end

local function getRoot()
	local char = LocalPlayer and LocalPlayer.Character
	if not char then return nil end
	return char:FindFirstChild("HumanoidRootPart")
end

local function getHumanoid()
	local char = LocalPlayer and LocalPlayer.Character
	if not char then return nil end
	return char:FindFirstChildOfClass("Humanoid")
end

local function fmtHealth(v)
	if v == math.huge then return "inf" end
	if v ~= v then return "nan" end
	return tostring(math.floor(v))
end

local function findBoss(rootPos, radius)
	local best, bestDist = nil, radius
	for _, obj in ipairs(workspace:GetDescendants()) do
		if obj:IsA("Model") and obj ~= LocalPlayer.Character then
			local hum = obj:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0
				and string.find(string.lower(obj.Name), BOSS_PATTERN, 1, true) then
				local maxHealth = hum.MaxHealth
				if maxHealth >= BOSS_MIN_HEALTH and maxHealth < BOSS_MAX_HEALTH then
					local part = obj:FindFirstChild("HumanoidRootPart") or obj:FindFirstChild("Head")
					if part then
						local d = (rootPos - part.Position).Magnitude
						if d < bestDist then
							best, bestDist = obj, d
						end
					end
				end
			end
		end
	end
	return best, bestDist
end

local function bossPart(boss)
	if not boss then return nil end
	return boss:FindFirstChild("HumanoidRootPart") or boss:FindFirstChild("Head")
end

local function bossHum(boss)
	if not boss then return nil end
	return boss:FindFirstChildOfClass("Humanoid")
end

-- Validasi referensi boss yang sudah dipegang, tanpa memindai workspace.
-- Full scan hanya dilakukan bila referensi ini tidak valid, sehingga saat
-- menyerang (4 tick/detik) tidak ada GetDescendants berulang.
local function isValidBoss(boss, rootPos)
	if not boss or not boss.Parent then return false end
	local hum = bossHum(boss)
	if not hum or hum.Health <= 0 then return false end
	local part = bossPart(boss)
	if not part then return false end
	return (rootPos - part.Position).Magnitude <= cfg.scanRadius
end

local function resolveBoss(rootPos)
	if isValidBoss(trackedBoss, rootPos) then
		return trackedBoss
	end
	return findBoss(rootPos, cfg.scanRadius)
end

-- ---------- GLIDE (MELAYANG MENGHAMPIRI BOS) ----------
-- Karakter TIDAK di-teleport. Sebuah AlignPosition menarik karakter menuju
-- titik di atas bos. Pengaturan:
--   Height  -> tinggi hover di atas bos
--   Speed   -> MaxVelocity AlignPosition (studs/detik)
--
-- AlignPosition (dengan RigidityEnabled=false) melambat sendiri saat
-- mendekati target, jadi karakter berhenti tepat di titik hover tanpa
-- berayun. BodyVelocity dengan kecepatan konstan sudah dicoba dan gagal:
-- karakter meleset melewati bos lalu berbalik bolak-balik.
local glideAlign = nil
local glideOri = nil
local glideAttach = nil
local glideActive = false

local function stopGlide()
	glideActive = false
	if glideAlign then pcall(function() glideAlign:Destroy() end) end
	glideAlign = nil
	if glideOri then pcall(function() glideOri:Destroy() end) end
	glideOri = nil
	if glideAttach then pcall(function() glideAttach:Destroy() end) end
	glideAttach = nil
end

-- Orientasi menghadap ke bawah yang STABIL dan TANPA ROLL.
--
-- Kenapa tidak memakai CFrame.Angles(-90, yaw, 0):
-- CFrame.Angles menerapkan rotasi sumbu X lebih dulu, lalu Y. Kombinasi
-- itu menyisipkan komponen ROLL, sehingga karakter terlihat miring
-- (kanan ke atas, kiri ke bawah). Sudah terbukti di game.
--
-- Solusi: susun basis rotasi secara eksplisit dengan fromMatrix.
--   LookVector (arah pandang) = (0,-1,0)  -> lurus ke bawah
--   Right  = horizontal, diputar oleh yaw  -> sumbu kanan tetap mendatar
--   Up     = horizontal, tegak lurus Right -> tidak ada roll
--   Back   = (0,1,0)
-- Dengan Up selalu mendatar (Y=0), kemiringan mustahil muncul.
local glideYaw = 0

local function faceDownCFrame(rootPos, bossPos)
	local flat = Vector3.new(bossPos.X - rootPos.X, 0, bossPos.Z - rootPos.Z)
	if flat.Magnitude > 2 then
		local atan2 = math.atan2 or math.atan
		glideYaw = atan2(-flat.X, -flat.Z)
	end

	local c, s = math.cos(glideYaw), math.sin(glideYaw)
	local right = Vector3.new(c, 0, -s)
	local up = Vector3.new(-s, 0, -c)
	local back = Vector3.new(0, 1, 0)

	local ok, cf = pcall(function()
		return CFrame.fromMatrix(rootPos, right, up, back)
	end)
	if ok and cf then return cf end

	-- Fallback: rotasi Euler. Bisa sedikit miring, tapi hanya dipakai
	-- bila fromMatrix tidak tersedia.
	local ok2, cf2 = pcall(function()
		return CFrame.Angles(0, glideYaw, 0) * CFrame.Angles(math.rad(-90), 0, 0)
	end)
	if ok2 and cf2 then return cf2 end
	return nil
end

-- Dipanggil tiap tick. Mengembalikan true bila sudah dekat bos.
local function glideToBoss(root, hum, bossPos)
	if not cfg.glide then return false end
	if not root or not hum then return false end

	local height = math.clamp(cfg.glideHeight, 0, 40)
	local speed = math.clamp(cfg.glideSpeed, 1, 400)

	local goal = bossPos + Vector3.new(0, height, 0)
	local delta = goal - root.Position
	local horizontal = Vector3.new(delta.X, 0, delta.Z).Magnitude

	if not glideAlign or glideAlign.Parent ~= root then
		stopGlide()

		hum.PlatformStand = true
		hum.AutoRotate = false

		glideAttach = Instance.new("Attachment")
		glideAttach.Name = "ForgeGlideAttach"
		glideAttach.Parent = root

		glideAlign = Instance.new("AlignPosition")
		glideAlign.Name = "ForgeGlide"
		glideAlign.Mode = Enum.PositionAlignmentMode.OneAttachment
		glideAlign.Attachment0 = glideAttach
		glideAlign.MaxForce = 1e6
		glideAlign.MaxVelocity = speed
		glideAlign.Responsiveness = 40
		glideAlign.RigidityEnabled = false
		glideAlign.ApplyAtCenterOfMass = true
		glideAlign.Position = goal
		glideAlign.Parent = root

		if cfg.faceDown then
			glideOri = Instance.new("AlignOrientation")
			glideOri.Name = "ForgeGlideFacing"
			glideOri.Mode = Enum.OrientationAlignmentMode.OneAttachment
			glideOri.Attachment0 = glideAttach
			glideOri.MaxTorque = 1e6
			glideOri.Responsiveness = 50
			glideOri.RigidityEnabled = false
			local cf = faceDownCFrame(root.Position, bossPos)
			if cf then glideOri.CFrame = cf end
			glideOri.Parent = root
		end

		glideActive = true
	end

	-- Perbarui target tiap tick: bos bisa bergerak.
	--
	-- Orientasi TIDAK diperbarui tiap tick. Memperbarui CFrame memakai
	-- root.Position yang sedang bergerak membuat sudut yaw berubah terus
	-- dan karakter tampak berkedip/berputar. Yaw sudah dikunci saat glide
	-- dimulai, jadi cukup dipasang sekali.
	glideAlign.MaxVelocity = speed
	glideAlign.Position = goal

	-- "Sudah dekat" diukur HORIZONTAL saja.
	--
	-- BUG yang pernah terjadi: syaratnya juga memeriksa abs(delta.Y) <= 4,
	-- padahal delta.Y dihitung terhadap titik hover setinggi Height. Saat
	-- karakter melayang sedikit di atas/bawah target (selalu terjadi karena
	-- physics), syarat itu gagal terus -> karakter melayang tetapi TIDAK
	-- PERNAH dianggap engaged, sehingga senjata tidak diayun.
	local engaged = horizontal <= cfg.engageRange
	return engaged
end

-- ---------- SENJATA & AYUNAN ----------
-- Fakta dari pengujian dan perbandingan dengan orvix.lua:
--   * Tool bernama "Weapon" HANYA berisi Script, tanpa RemoteEvent.
--   * cara orvix.lua menyerang: tool:Activate() + FireServer remote
--     (bila ada) + VirtualInputManager klik. Tidak memakai mouse OS.
--
-- Karena VIM mengirim input SINTETIS ke dalam game dan tidak menggeser
-- kursor OS, ayunan TIDAK perlu diblokir saat jendela tidak fokus.
-- Dulu ada pengaman fokus di sini; itu sebabnya serangan berhenti saat
-- kursor dipindah ke display lain. Pengaman itu dihapus.
--
-- Semua helper dikumpulkan dalam satu tabel `weapon` supaya jumlah
-- variabel lokal di chunk utama tidak melewati batas 200 milik Luau.
local weapon = {}

function weapon.held()
	local char = LocalPlayer and LocalPlayer.Character
	if not char then return nil end
	return char:FindFirstChildOfClass("Tool")
end

-- Turunkan senjata. Dipakai sebelum teleport: Tool yang terhunus membuat
-- server menolak perpindahan.
function weapon.unequip()
	local char = LocalPlayer and LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		pcall(function() hum:UnequipTools() end)
	end
end

-- Utamakan nama senjata; hindari tool tambang.
-- BUG yang pernah terjadi: kata kunci "axe" juga cocok dengan "Pickaxe",
-- sehingga Pickaxe ikut terpilih sebagai senjata. Sekarang "axe" hanya
-- diterima bila namanya memang axe dan BUKAN pickaxe.
function weapon.findInBackpack()
	local bp = LocalPlayer and LocalPlayer:FindFirstChild("Backpack")
	if not bp then return nil end
	local fallback = nil
	for _, obj in ipairs(bp:GetChildren()) do
		if obj:IsA("Tool") then
			local n = string.lower(obj.Name)
			local isPick = n:find("pick", 1, true) or n:find("drill", 1, true)
				or n:find("mining", 1, true)
			if not isPick then
				if n:find("weapon", 1, true) or n:find("sword", 1, true)
					or n:find("blade", 1, true) or n:find("scythe", 1, true)
					or n:find("great", 1, true) or n:find("katana", 1, true) then
					return obj
				end
				if not fallback then fallback = obj end
			end
		end
	end
	return fallback
end

-- Equip senjata. PENTING: jangan pernah menukar tool yang sudah terpegang.
--
-- BUG yang pernah terjadi: setiap tick engine memanggil equip; karena
-- Tool yang terpegang dianggap bukan senjata (mis. Pickaxe terpilih lebih
-- dulu), engine terus menukar tool -> karakter "kedip-kedip" dan berganti
-- senjata terus-menerus.
--
-- Sekarang tool yang sudah terpegang DIPERTAHANKAN, kecuali memang bukan
-- kandidat senjata dan ada senjata lain di Backpack.
function weapon.equip()
	local held = weapon.held()
	if held then
		local n = string.lower(held.Name)
		local isPick = n:find("pick", 1, true) or n:find("drill", 1, true)
			or n:find("mining", 1, true)
		if not isPick then
			-- Sudah memegang senjata yang sah: jangan tukar.
			return held
		end
	end

	local char = LocalPlayer and LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then return held end

	local tool = weapon.findInBackpack()
	if not tool then return held end
	if held and tool == held then return held end

	pcall(function() hum:EquipTool(tool) end)
	task.wait(0.25)

	-- Bila tool yang dipegang masih bukan senjata (mis. Pickaxe), turunkan
	-- dulu sebelum equip. Tanpa ini, weapon.held() terus mengembalikan
	-- Pickaxe dan equip dipanggil berulang-ulang pada tick berikutnya.
	local now = weapon.held()
	if now and now ~= tool then
		local nn = string.lower(now.Name)
		if nn:find("pick", 1, true) or nn:find("drill", 1, true)
			or nn:find("mining", 1, true) then
			pcall(function() hum:UnequipTools() end)
			task.wait(0.15)
			pcall(function() hum:EquipTool(tool) end)
			task.wait(0.2)
		end
	end

	return weapon.held() or tool
end

-- Titik klik ayunan. Disamakan dengan orvix.lua: bawah-tengah 0.78 lebih
-- dulu, karena panel biasanya berdiri di tengah/bawah 0.6.
-- Titik klik ayunan.
--
-- BUG LAG: versi lama menelusuri SELURUH PlayerGui (GetDescendants) setiap
-- kali dipanggil. Di The Forge, PlayerGui berisi ratusan/ribuan elemen
-- (announcement, backpack, hotbar, boss bar, dsb). Fungsi ini dipanggil
-- 4x/detik oleh serangan, jadi pemindaian besar itu berulang terus dan
-- membuat frame tersendat, jadi log dibatasi jumlah barisnya.
--
-- Sekarang hasil pemindaian di-cache 2 detik. Titik klik jarang berubah,
-- jadi tidak perlu dihitung ulang tiap ayunan.
local pointCache = { at = -999, x = 0, y = 0 }

function weapon.point()
	local now = os.clock()
	if now - pointCache.at < 2 then
		return pointCache.x, pointCache.y
	end

	local cam = workspace.CurrentCamera
	local v = (cam and cam.ViewportSize) or Vector2.new(1280, 720)
	local points = {
		{v.X * 0.5, v.Y * 0.78},
		{v.X * 0.78, v.Y * 0.70},
		{v.X * 0.22, v.Y * 0.70},
		{v.X * 0.5, v.Y * 0.50},
	}

	local playerGui = LocalPlayer:FindFirstChild("PlayerGui")
	local function blocked(x, y)
		if not playerGui then return false end
		-- Batasi kedalaman agar tidak menelusuri seluruh pohon GUI.
		local function walk(node, depth)
			if depth > 6 then return false end
			for _, obj in ipairs(node:GetChildren()) do
				if obj:IsA("GuiObject") and obj.Visible and obj.AbsoluteSize.X > 4 then
					local p, s = obj.AbsolutePosition, obj.AbsoluteSize
					if x >= p.X and x <= p.X + s.X and y >= p.Y and y <= p.Y + s.Y then
						return true
					end
				end
				if walk(obj, depth + 1) then return true end
			end
			return false
		end
		return walk(playerGui, 0)
	end

	local rx, ry = points[1][1], points[1][2]
	for _, pt in ipairs(points) do
		if not blocked(pt[1], pt[2]) then
			rx, ry = pt[1], pt[2]
			break
		end
	end

	pointCache.at, pointCache.x, pointCache.y = now, rx, ry
	return rx, ry
end


-- Ayunan: disamakan dengan orvix.lua yang sudah terbukti aman dan
-- mengayun di game ini.
--
-- Orvix memakai tiga hal sekaligus, bukan salah satu:
--   1. tool:Activate()            -> memicu event Activated tool
--   2. remote:FireServer()        -> remote serangan di dalam Tool (bila ada)
--   3. VIM SendMouseButtonEvent   -> klik sintetis di titik bebas panel
--
-- VIM TIDAK memindahkan kursor OS. Itu sebabnya orvix terasa aman.
-- Cache remote serangan per Tool.
--
-- Versi lama memanggil tool:GetDescendants() SETIAP ayunan (4x/detik).
-- Senjata seperti Hell Slayer punya ratusan part, sehingga pemindaian itu
-- mahal dan ikut menyebabkan lag. Daftar remote sekarang diambil sekali
-- per Tool, lalu dipakai ulang selama Tool-nya sama.
local swingCacheTool, swingCacheRemotes = nil, nil

local function weaponRemotes(tool)
	if swingCacheTool == tool and swingCacheRemotes then
		return swingCacheRemotes
	end
	local list = {}
	for _, remote in ipairs(tool:GetDescendants()) do
		if remote:IsA("RemoteEvent") then
			list[#list + 1] = remote
		end
	end
	swingCacheTool, swingCacheRemotes = tool, list
	return list
end

-- ------------------------------------------------------------
-- REMOTE SERANGAN: ToolActivated
-- ------------------------------------------------------------
-- Log scan pemain membuktikan remote serangan yang sebenarnya:
--
--   OUT ToolActivated [RemoteFunction] x8  "Weapon", <nil>
--
-- Remote ini BUKAN di dalam Tool (Tool hanya berisi Script), jadi
-- weaponRemotes() selalu kosong dan serangan tidak pernah terkirim.
-- Sekarang ToolActivated dicari di tempat yang mungkin, lalu dipanggil
-- langsung dengan argumen yang sama seperti klik manual.
--
-- Pencarian dicache: hanya sekali per Tool, tidak tiap ayunan.
local toolActivatedRemote = nil
-- Mulai dari -999, bukan 0: os.clock() dimulai dari angka kecil, sehingga
-- nilai 0 membuat pencarian PERTAMA dianggap "baru saja dicari" dan
-- langsung dilewati tanpa mencari.
local toolActivatedSearchedAt = -999

local function findToolActivated()
	-- PENTING: jangan memakai RS di sini. Variabel RS dideklarasikan jauh
	-- setelah fungsi ini (dekat mesin portal), sehingga di sini nilainya
	-- masih nil dan pencarian selalu gagal. Ambil service langsung.
	local replicated = game:GetService("ReplicatedStorage")

	-- Kalau sudah ketemu, pakai terus selama masih valid.
	if toolActivatedRemote and toolActivatedRemote.Parent then
		return toolActivatedRemote
	end
	-- Hasil "tidak ketemu" TIDAK boleh di-cache selamanya: remote bisa
	-- dibuat belakangan (setelah teleport / masuk raid). Cari ulang
	-- maksimal sekali tiap 3 detik.
	local now = os.clock()
	if now - (toolActivatedSearchedAt or 0) < 3 then
		return toolActivatedRemote
	end
	toolActivatedSearchedAt = now

	local roots = { replicated, workspace }
	local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
	if pg then roots[#roots + 1] = pg end

	for _, root in ipairs(roots) do
		pcall(function()
			local direct = root:FindFirstChild("ToolActivated", true)
			if direct and direct:IsA("RemoteFunction") then
				toolActivatedRemote = direct
			end
		end)
		if toolActivatedRemote then break end

		pcall(function()
			for _, obj in ipairs(root:GetDescendants()) do
				if obj.Name == "ToolActivated"
					and (obj:IsA("RemoteFunction") or obj:IsA("RemoteEvent")) then
					toolActivatedRemote = obj
					break
				end
			end
		end)
		if toolActivatedRemote then break end
	end
	return toolActivatedRemote
end

-- Panggil remote serangan. Tool adalah nama Tool yang dipegang.
function weapon.fireToolActivated(tool)
	local remote = findToolActivated()
	if not remote then return false end
	local name = tool and tool.Name or "Weapon"
	local ok = pcall(function()
		if remote:IsA("RemoteFunction") then
			local sent, ret = pcall(function() return remote:InvokeServer(name, nil) end)
			if not sent then
				warn("[FORGE] ToolActivated InvokeServer error: " .. tostring(ret))
			end
		else
			remote:FireServer(name, nil)
		end
	end)
	return ok
end

-- Dipakai sekali untuk memberi tahu apakah remote serangan ditemukan.
function weapon.hasToolActivated()
	return findToolActivated() ~= nil
end

function weapon.swing()
	local tool = weapon.held()

	if tool then
		pcall(function() tool:Activate() end)
		for _, remote in ipairs(weaponRemotes(tool)) do
			pcall(function() remote:FireServer() end)
		end
	end

	local vim = game:GetService("VirtualInputManager")
	if not vim then return true end

	local x, y = weapon.point()
	pcall(function()
		vim:SendMouseMoveEvent(x, y, game)
		vim:SendMouseButtonEvent(x, y, 0, true, game, 1)
		vim:SendMouseButtonEvent(x, y, 0, false, game, 1)
	end)
	return true
end

-- Melepas state melayang dan memulihkan humanoid. Hanya menyentuh
-- ChangeState bila PlatformStand memang aktif, supaya karakter yang
-- sedang berdiri normal tidak tersentak maju.
local function clearHover()
	local hum = getHumanoid()
	local root = getRoot()
	stopGlide()
	if hum then
		if hum.PlatformStand then
			hum.PlatformStand = false
			hum.AutoRotate = true
			pcall(function() hum:ChangeState(Enum.HumanoidStateType.GettingUp) end)
		end
	end
	if root then
		pcall(function()
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
		end)
	end
end

-- Teleport yang memindahkan SELURUH model sekaligus.
--
-- Versi lama hanya meng-anchor HumanoidRootPart lalu mengubah CFrame-nya.
-- Untuk lompatan ratusan stud (portal -> Tugu -> arena), bagian tubuh lain
-- tertinggal di tempat lama dan karakter bisa tampak hilang/terbelah,
-- karena sambungan (Motor6D/Weld) dipaksa merentang. PivotTo memindahkan
-- seluruh model sebagai satu unit.
local function teleportTo(pos)
	local char = LocalPlayer and LocalPlayer.Character
	if not char then return false end
	local root = char:FindFirstChild("HumanoidRootPart")
	if not root then return false end

	local ok = pcall(function() char:PivotTo(CFrame.new(pos)) end)

	if not ok then
		-- Fallback: anchor root seperti versi lama.
		pcall(function() root.Anchored = true end)
		ok = pcall(function() root.CFrame = CFrame.new(pos) end)
		task.wait(0.05)
		pcall(function() root.Anchored = false end)
	end

	if not ok then
		logForge("Teleport: gagal memindahkan karakter")
		return false
	end

	pcall(function()
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end)

	-- Verifikasi: karakter harus masih utuh dan benar-benar berpindah.
	-- Bila server menariknya kembali (ditolak karena combat/anti-cheat),
	-- selisih posisi akan besar dan kita laporkan gagal, bukan diam-diam.
	task.wait(0.05)
	local check = char:FindFirstChild("HumanoidRootPart")
	if not check then
		logForge("Teleport: karakter hilang setelah pindah (root nil)")
		return false
	end
	local delta = (check.Position - pos).Magnitude
	if delta > 50 then
		logForge(string.format("Teleport: ditolak/tertarik balik, selisih %.0f studs", delta))
		return false
	end
	return true
end

local function distanceToPortal(root)
	if not root then return math.huge end
	return (root.Position - PORTAL_POS).Magnitude
end

-- "Sudah kembali ke pulau" = karakter bergerak sangat jauh dari titik tempat
-- bos pertama terlihat. Arena berada di pulau terpisah, jadi perpindahannya
-- besar (ratusan stud). Ini tidak bergantung pada koordinat portal.
local function movedAwayFromArena(root)
	if not arenaPos or not root then return false end
	return (root.Position - arenaPos).Magnitude > 400
end


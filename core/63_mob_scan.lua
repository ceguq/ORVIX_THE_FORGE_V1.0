-- Pindai mob raid terdekat.
--
-- PENTING: jangan menolak target berdasarkan MaxHealth.
-- Versi lama memakai `hum.MaxHealth < 1e6`, sehingga mob wave tinggi yang
-- HP-nya menembus 1 juta dianggap "dummy" dan TIDAK diserang. Akibatnya
-- karakter berdiam diri di wave 5+ lalu mati.
--
-- Sekarang dummy dikenali dari NAMANYA, bukan dari HP.
function raid.isDummy(name)
	local n = string.lower(name)
	return string.find(n, "dummy", 1, true) ~= nil
		or string.find(n, "training", 1, true) ~= nil
end

-- Apakah model ini BOS ASURA, bukan mob raid?
--
-- Dipakai sebagai penjaga kedua selain menghapus "asura" dari daftar kata
-- kunci: kalau suatu saat kata kunci lain tidak sengaja cocok (mis. nama
-- "Asura's Incarnate" mengandung "incarnate"), bos tetap tidak dijadikan
-- target raid.
function raid.isAsuraBoss(name)
	-- DI ARENA RAID, Asura's Incarnate adalah MUSUH SAH.
	--
	-- Bukti lapangan: wave 10 punya DUA bos, yaitu Golem dan Asura.
	-- Versi sebelumnya menyaring semua nama "asura"/"incarnate" tanpa
	-- melihat tempat, sehingga setelah Golem mati tidak ada target lagi:
	-- karakter berhenti menyerang dan akhirnya mati.
	--
	-- Penyaringan ini hanya diperlukan di arena Asura, karena di sana
	-- bos Asura bisa terbaca sebagai "mob raid" oleh mesin raid.
	if raid.inRaidPlace() then return false end

	local n = string.lower(name or "")
	if string.find(n, "incarnate", 1, true) then return true end
	if string.find(n, "asura", 1, true) then
		-- "asura" saja bisa juga nama mob raid di masa depan, jadi hanya
		-- tolak bila ini memang bos (health besar diperiksa pemanggil).
		return true
	end
	return false
end

-- Cari mob raid terdekat.
--
-- FIX LAG PALING BESAR: versi lama memakai workspace:GetDescendants(),
-- yang menelusuri SELURUH isi map (ribuan objek: terrain, dekorasi, part,
-- efek). Itu dilakukan tiap 0,4 detik, dan lebih sering saat mob banyak.
-- Di The Forge, ini penyebab utama frame tersendat saat membunuh mob.
--
-- Sekarang hanya folder yang mungkin berisi mob yang diperiksa:
--   Workspace.Living  (tempat mob/bos biasanya)
--   Workspace         (anak langsung, untuk kasus mob di root)
-- Bila tidak ditemukan, baru jatuh ke pemindaian penuh sebagai upaya
-- terakhir, agar tidak menumpuk di memori.
raid.mobFolders = { "Living", "Mobs", "Mob", "Enemies", "Monsters" }
raid.lastFullScanAt = 0
-- ---------- PEMBACA WAVE DARI GAME ----------

-- ---------- HITUNG MOB (DASAR WAVE) ----------
-- Logika wave mengikuti permintaan pengguna, bukan teks UI:
--
--   1. Pindai area, hitung berapa mob hidup yang ada.
--   2. Bila jumlahnya 0 SETELAH sebelumnya ada mob -> wave selesai.
--   3. Jeda 3 detik, wave + 1, pindai lagi.
--   4. Ulangi sampai wave 10.
--
-- Ini jauh lebih andal daripada membaca label "Wave N" di UI, yang
-- sering tidak ketemu karena teksnya beda / belum tampil.

-- Hitung mob hidup dalam radius. Tidak memilih target, hanya menghitung.
function raid.countMobs(rootPos, radius)
	local count = 0
	local function scan(container)
		if not container then return end
		for _, obj in ipairs(container:GetChildren()) do
			if obj:IsA("Model") and obj ~= LocalPlayer.Character then
			local hum = obj:FindFirstChildOfClass("Humanoid")
			local part = obj:FindFirstChild("Head") or obj:FindFirstChild("HumanoidRootPart")
			if hum and part and hum.Health > 0 and not raid.isDummy(obj.Name)
				and not raid.isAsuraBoss(obj.Name) then
					local lower = string.lower(obj.Name)
					for _, kw in ipairs(RAID_KEYWORDS) do
						if string.find(lower, kw, 1, true) then
							count = count + 1
							break
						end
					end
				end
			end
		end
	end

	for _, folderName in ipairs(raid.mobFolders) do
		scan(workspace:FindFirstChild(folderName))
	end
	if count == 0 then
		scan(workspace)
	end
	return count
end


-- Apakah nama ini TARGET SAH di arena raid?
--
-- Wave 10 punya DUA bos: Golem dan Asura's Incarnate. Karena "asura" dan
-- "incarnate" sengaja TIDAK ada di RAID_KEYWORDS (agar bos Asura tidak
-- dikejar mesin raid di arena Asura), keduanya harus diizinkan secara
-- KHUSUS saat kita berada di place raid.
--
-- Bukti lapangan: golem mati duluan -> Asura diabaikan -> tidak ada target
-- -> karakter berhenti menyerang lalu mati.
function raid.isRaidTarget(name)
	local lower = string.lower(name or "")
	for _, kw in ipairs(RAID_KEYWORDS) do
		if string.find(lower, kw, 1, true) then return true end
	end
	-- Di arena raid, Asura's Incarnate adalah musuh sah.
	if raid.inRaidPlace() then
		if string.find(lower, "asura", 1, true)
			or string.find(lower, "incarnate", 1, true) then
			return true
		end
	end
	return false
end

function raid.scanContainer(container, rootPos, radius, best, bestDist)
	if not container then return best, bestDist end
	for _, obj in ipairs(container:GetChildren()) do
		if obj:IsA("Model") then
			local hum = obj:FindFirstChildOfClass("Humanoid")
			local part = obj:FindFirstChild("Head") or obj:FindFirstChild("HumanoidRootPart")
			if hum and part and hum.Health > 0 and not raid.isDummy(obj.Name)
				and not raid.isAsuraBoss(obj.Name) then
				if raid.isRaidTarget(obj.Name) then
					local mobPos = part.Position
					if math.abs(rootPos.Y - mobPos.Y) <= raid.maxHeightDiff then
						local d = (rootPos - mobPos).Magnitude
						if d < bestDist then
							bestDist = d
							best = obj
						end
					end
				end
			end
		end
	end
	return best, bestDist
end

function raid.findMob(rootPos, radius)
	local best, bestDist = nil, radius

	-- 1. Folder khusus mob (cepat, biasanya cukup).
	for _, folderName in ipairs(raid.mobFolders) do
		local folder = workspace:FindFirstChild(folderName)
		if folder then
			best, bestDist = raid.scanContainer(folder, rootPos, radius, best, bestDist)
		end
	end
	if best then return best end

	-- 2. Anak langsung workspace (mob yang tidak di dalam folder).
	best, bestDist = raid.scanContainer(workspace, rootPos, radius, best, bestDist)
	if best then return best end

	-- 3. Pemindaian penuh, maksimal tiap 2 detik.
	local now = os.clock()
	if now - raid.lastFullScanAt < 2 then return nil end
	raid.lastFullScanAt = now

	for _, obj in ipairs(workspace:GetDescendants()) do
		if obj:IsA("Model") and obj ~= LocalPlayer.Character then
			local hum = obj:FindFirstChildOfClass("Humanoid")
			local part = obj:FindFirstChild("Head") or obj:FindFirstChild("HumanoidRootPart")
			if hum and part and hum.Health > 0 and not raid.isDummy(obj.Name)
				and not raid.isAsuraBoss(obj.Name) then
				if raid.isRaidTarget(obj.Name) then
					local mobPos = part.Position
					if math.abs(rootPos.Y - mobPos.Y) <= raid.maxHeightDiff then
						local d = (rootPos - mobPos).Magnitude
						if d < bestDist then
							bestDist = d
							best = obj
						end
					end
				end
			end
		end
	end
	return best
end

-- Serangan memakai jalur yang sama dengan Asura: Activate + remote + VIM.
function raid.attackOnce(mob)
	local tool = weapon.held()
	if not tool then return end
	pcall(function() tool:Activate() end)

	-- UTAMA: panggil remote ToolActivated, sesuai bukti log scan:
	--   OUT ToolActivated [RemoteFunction] x8  "Weapon", <nil>
	-- Inilah jalur serangan yang benar; RemoteEvent di dalam Tool tidak ada.
	pcall(function() weapon.fireToolActivated(tool) end)

	-- Cadangan: RemoteEvent di dalam Tool (biasanya kosong).
	for _, remote in ipairs(weaponRemotes(tool)) do
		pcall(function() remote:FireServer(mob) end)
		pcall(function() remote:FireServer() end)
	end

	local vim = game:GetService("VirtualInputManager")
	if not vim then return end
	-- weapon.point() sudah punya cache internal, jadi aman dipanggil.
	local x, y = weapon.point()
	pcall(function()
		vim:SendMouseMoveEvent(x, y, game)
		vim:SendMouseButtonEvent(x, y, 0, true, game, 1)
		vim:SendMouseButtonEvent(x, y, 0, false, game, 1)
	end)
end

-- Mode standby: karakter berdiri di tanah, hover dilepas, senjata turun.
function raid.standbyUnit(root, hum)
	raidClearHover()
	raid.disableNoclip()
	if hum then
		hum.PlatformStand = false
		hum.AutoRotate = true
	end
	local tool = weapon.held()
	if tool then
		local n = string.lower(tool.Name)
		if not (n:find("pick", 1, true) or n:find("drill", 1, true)) then
			pcall(function() hum:UnequipTools() end)
		end
	end
end

function raid.stopAttack()
	raid.attacking = false
end

function raid.startAttack()
	if raid.attacking then return end
	raid.attacking = true
	task.spawn(function()
		while raid.running and raid.target do
			local mob = raid.target
			local mh = mob and mob:FindFirstChildOfClass("Humanoid")
			if not mob or not mob.Parent or not mh or mh.Health <= 0 then break end
			raid.attackOnce(mob)
			task.wait(0.25)
		end
		raid.attacking = false
	end)
end


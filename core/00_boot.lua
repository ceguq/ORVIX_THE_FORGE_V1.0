--[[
	Auto The Forge | Orvix
	Satu script, 100% lewat kode. Jalankan lewat executor.
]]

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local LocalPlayer = Players.LocalPlayer

local okG, g = pcall(function() return getgenv() end)
local genv = (okG and g) or _G

-- ------------------------------------------------------------
-- PENJAGA RE-ENTRY (WAJIB)
-- ------------------------------------------------------------
-- Bug fatal yang pernah terjadi: script memanggil queue_on_teleport setiap
-- kali dimuat. Executor (Velocity) menjalankan antrean itu, script dimuat
-- lagi, memasang antrean lagi, dan seterusnya. Hasilnya puluhan eksekusi
-- dalam satu detik yang membuat server memutus koneksi (Error Code 256).
--
-- Log bukti: 52x "Raid dimulai" dan 47x "Rejoin: melanjutkan mode Raid"
-- dalam waktu 03:05:57 yang sama.
--
-- Penjaga ini mencatat Place ID + waktu boot terakhir. Bila script dimuat
-- ulang untuk place yang SAMA dalam jendela singkat, eksekusi kedua dan
-- seterusnya dibatalkan sebelum menyentuh apa pun.
--
-- Penanda disimpan di genv sehingga bertahan antar-eksekusi dalam satu
-- sesi, tetapi otomatis hilang saat Roblox/executor restart.
local BOOT_GUARD_WINDOW = 5 -- detik

do
	local placeId = tostring(game.PlaceId)
	local now = os.clock()
	local guard = genv.__forgeBootGuard

	-- Izinkan pengguna memaksa eksekusi (mis. menekan Execute lagi).
	local forced = genv.__forgeForceBoot == true
	genv.__forgeForceBoot = nil

	-- Anggap "boot ganda" hanya bila place sama DAN masih dalam jendela.
	if not forced and type(guard) == "table" and guard.place == placeId
		and type(guard.at) == "number" and (now - guard.at) < BOOT_GUARD_WINDOW then
		warn("[Orvix] Boot ganda terdeteksi untuk place " .. placeId
			.. " (" .. string.format("%.1f", now - guard.at) .. "s lalu). Dibatalkan."
			.. " Set getgenv().__forgeForceBoot = true untuk memaksa.")
		return
	end

	genv.__forgeBootGuard = { place = placeId, at = now }
end

-- Bersihkan instance lama (koneksi lama diputus lewat __OrvixUnload)
pcall(function()
	if genv.__OrvixUnload then genv.__OrvixUnload() end
end)

local function candidateParents()
	local list = {}
	if gethui then
		local ok, h = pcall(gethui)
		if ok and h then list[#list + 1] = h end
	end
	local ok, cg = pcall(function() return game:GetService("CoreGui") end)
	if ok and cg then list[#list + 1] = cg end
	local pg = LocalPlayer and (LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:WaitForChild("PlayerGui", 5))
	if pg then list[#list + 1] = pg end
	return list
end

for _, p in ipairs(candidateParents()) do
	pcall(function()
		local old = p:FindFirstChild("OrvixUI")
		if old then old:Destroy() end
	end)
end


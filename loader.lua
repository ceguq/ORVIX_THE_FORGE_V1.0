--[[
	ORVIX — loader tahan HttpGet rusak
	------------------------------------------------------------
	Kenapa file ini ada:
	Di Madium 3.0.9, `game:HttpGet` bisa menggantung ~21 detik lalu
	timeout. Selama menggantung, thread utama Roblox ikut tertahan,
	sehingga map terlihat "freeze". Gejalanya khas:
	  * skrip yang isinya ditempel langsung -> jalan
	  * skrip wrapper loadstring(HttpGet(...)) -> freeze / gagal
	  * Dex, Infinite Yield, SimpleSpy, dan endpoint lain gagal
	    bersamaan walau URL-nya sehat dari browser.

	Loader ini TIDAK memakai HttpGet lebih dulu. Urutannya:
	  1. cache lokal (kalau pernah berhasil diambil)
	  2. request / syn.request / http_request / http.request
	  3. HttpGet  <- pilihan TERAKHIR

	Setelah berhasil, isi skrip disimpan ke cache sehingga eksekusi
	berikutnya tidak menyentuh jaringan sama sekali.

	Cara pakai (tempel di executor):
	  loadstring(game:HttpGet(".../loader.lua"))()
	atau, kalau HttpGet memang rusak, tempel isi file ini langsung.
]]

local URL = "https://raw.githubusercontent.com/ceguq/ORVIX_THE_FORGE_V1.0/main/the_forge_v1.lua"
local CACHE_FILE = "orvix_forge_cache.lua"
-- Cache dianggap sah bila ukurannya masuk akal. Skrip penuh ~250 KB;
-- batas bawah dibuat longgar supaya build yang lebih kecil tetap boleh.
local CACHE_MIN = 100 * 1024

local genv = (getgenv and getgenv()) or _G
local function say(msg)
	print("[ORVIX LOADER] " .. msg)
end

local function isSource(s)
	return type(s) == "string" and #s >= CACHE_MIN
end

-- ------------------------------------------------------------
-- 1. Cache lokal
-- ------------------------------------------------------------
local function readCache()
	local r = genv.readfile or readfile
	local f = genv.isfile or isfile
	if type(r) ~= "function" then return nil end
	if type(f) == "function" then
		local ok, exists = pcall(f, CACHE_FILE)
		if not ok or not exists then return nil end
	end
	local ok, data = pcall(r, CACHE_FILE)
	if ok and isSource(data) then return data end
	return nil
end

local function writeCache(src)
	local w = genv.writefile or writefile
	if type(w) ~= "function" then return false end
	local ok = pcall(w, CACHE_FILE, src)
	return ok
end

-- ------------------------------------------------------------
-- 2. request (paling andal di Madium)
-- ------------------------------------------------------------
local function viaRequest()
	local fns = {
		genv.request,
		genv.http_request,
		genv.http and genv.http.request,
		genv.syn and genv.syn.request,
		genv.http_request_async,
	}
	for _, fn in ipairs(fns) do
		if type(fn) == "function" then
			local ok, res = pcall(fn, { Url = URL, Method = "GET" })
			if ok and type(res) == "table" then
				local body = res.Body or res.body
				if isSource(body) then
					return body, res.StatusCode or res.Status
				end
			end
		end
	end
	return nil
end

-- ------------------------------------------------------------
-- 3. HttpGet (terakhir)
-- ------------------------------------------------------------
local function viaHttpGet()
	local fns = { genv.game and genv.game.HttpGet, game.HttpGet, game.HttpGetAsync }
	for _, fn in ipairs(fns) do
		if type(fn) == "function" then
			local ok, body = pcall(fn, game, URL)
			if ok and isSource(body) then return body end
		end
	end
	return nil
end

-- ------------------------------------------------------------
-- Jalankan
-- ------------------------------------------------------------
local src, how = readCache(), "cache"
if not src then
	src = viaRequest()
	how = "request"
end
if not src then
	src = viaHttpGet()
	how = "HttpGet"
end

if not src then
	say("GAGAL mengambil skrip.")
	say("Tempel isi the_forge_v1.lua langsung ke executor untuk sementara.")
	error("[ORVIX] semua metode HTTP gagal", 0)
end

say(string.format("sumber=%s (%d KB)", how, math.floor(#src / 1024)))

if how ~= "cache" then
	if writeCache(src) then
		say("cache disimpan: " .. CACHE_FILE)
	else
		say("peringatan: cache tidak bisa ditulis, akan unduh ulang tiap run")
	end
end

local chunk, err = loadstring(src, "@orvix_the_forge")
if not chunk then
	-- Cache lama bisa saja rusak/terpotong. Hapus lalu minta ulang.
	say("cache rusak: " .. tostring(err))
	local d = genv.delfile or delfile
	if type(d) == "function" then pcall(d, CACHE_FILE) end
	say("coba jalankan ulang; cache lama sudah dihapus")
	error("[ORVIX] gagal compile", 0)
end

chunk()

-- BACA RAID TICKET DARI MENU INVENTORY (Stash)
-- ------------------------------------------------------------
-- Sumber data sama dengan alat scan: PlayerGui.Menu.Frame.Frame.Menus.Stash.
-- Setiap item punya TextLabel "ItemName" dan "Quantity" di parent yang sama.
-- Nama dibandingkan tanpa spasi/garis bawah, supaya "Raid Ticket" dan
-- "RaidTicket" sama-sama cocok.
--
-- Nilai balik:
--   angka  -> jumlah tiket yang dimiliki
--   nil    -> tidak terbaca (Stash tertutup / item belum dirender)
--
-- CATATAN PENTING: game hanya membuat slot untuk tab yang sedang aktif.
-- Kalau tiket ada di tab yang belum dibuka, itemnya belum ada di PlayerGui
-- dan tidak bisa dibaca. Ini batasan game, bukan bug script.
local stashRef = nil

function raid.findStash()
	if stashRef and stashRef.Parent then
		return stashRef
	end
	stashRef = nil

	local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
	if not pg then return nil end

	-- FindFirstChild berantai, bukan pg.Menu.Frame.Frame... .
	-- Cara ini tidak error bila salah satu node tidak ada, dan tetap
	-- bekerja di Roblox maupun di harness uji.
	local node = nil
	pcall(function()
		node = pg
			:FindFirstChild("Menu")
		if node then node = node:FindFirstChild("Frame") end
		if node then node = node:FindFirstChild("Frame") end
		if node then node = node:FindFirstChild("Menus") end
		if node then node = node:FindFirstChild("Stash") end
	end)
	if not node then return nil end

	stashRef = node
	return node
end

-- ------------------------------------------------------------

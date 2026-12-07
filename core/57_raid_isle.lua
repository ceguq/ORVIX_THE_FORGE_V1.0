-- KEMBALI KE PULAU (penutup satu putaran Auto Raid)
-- ------------------------------------------------------------
-- Saat tiket habis, retry di arena tidak akan diterima lagi. Daripada
-- menunggu timeout, tekan tombol GoToIsland di layar hasil.
--
-- Bukti lapangan: keluar raid lewat tombol GoToIsland, dan game juga
-- mengeluarkan sendiri bila pemain diam (AGENTS.md).
--
-- Setelah kembali ke pulau, script dimuat ulang di sana; rejoin lalu
-- melanjutkan Auto Raid: baca tiket -> farm Asura bila kurang -> berangkat.
function raid.returnToIsland(why)
	if raid.leaving then return end
	raid.leaving = true
	logForge("Auto Raid: kembali ke pulau (" .. tostring(why) .. ")")

	local btn = raid.findRewardsButton("GoToIsland")
	if btn then
		local path = raid.clickButton(btn)
		logForge("Auto Raid: klik GoToIsland -> " .. tostring(path or "GAGAL"))
		if path then return true end
	end

	-- Cadangan: remote GoToIsland.
	local remote = raidRemote("GoToIsland")
	if remote then
		local ok, ret = pcall(function() return remote:InvokeServer() end)
		logForge("Auto Raid: GoToIsland remote -> "
			.. (ok and tostring(ret) or "ERROR"))
		return ok
	end

	logForge("Auto Raid: tombol/remote GoToIsland tidak ditemukan, tunggu game")
	return false
end

-- ------------------------------------------------------------

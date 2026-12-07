-- PENGECEKAN TIKET BERKALA
-- ------------------------------------------------------------
-- SATU pintu untuk tahu nilai tiket saat ini. Dipanggil berkala oleh
-- pembaca tiket dan oleh gerbang Auto Raid, sehingga tidak mungkin
-- keputusan memakai angka lama dari putaran sebelumnya.
--
-- Aturan (diminta): pemindaian Stash HANYA di pulau utama.
--
--   DI PULAU  -> pindai Stash. Hasilnya menjadi angka SAH (riwayat).
--                Gagal baca -> nil, bukan angka lama.
--   DI ARENA  -> tidak memindai. Pakai riwayat pulau - pemakaian.
--   DI LAINNYA (mis. arena Asura) -> tidak memindai dan tidak memakai
--                riwayat: nilai tidak diketahui, jadi nil.
--
-- Mengembalikan: nilai (angka/nil), sumber ("pulau"/"riwayat"/"luar")
function raid.refreshTicket()
	-- ReplicaWrite TIDAK dipakai sebagai nilai.
	--
	-- Angka pada ReplicaWrite RaidTicket adalah DELTA (jumlah yang
	-- berubah), bukan total di tas. Bukti nyata (forge_debug.log
	-- 04:29:12): "ReplicaWrite TIKET: 107, 10, "RaidTicket", 1" lalu
	-- "Tiket (replica): 1/7" padahal tiket sebenarnya 7 dan baru
	-- terpakai 1. Menganggapnya total membuat tiket runtuh ke 0.
	--
	-- Yang dipakai sebagai nilai tetap Stash (di pulau), dan riwayat
	-- dikurangi pemakaian (di arena). Replica hanya memberi tahu KAPAN
	-- harus membaca ulang; itu sudah ditangani di listener.
	pcall(raid.hookTicketFeed)

	-- 1. Stash hanya di pulau.
	if raid.onIsland() then
		local n = raid.readTicket()
		-- `n ~= nil`, BUKAN `if n`: di Lua angka 0 itu truthy, tetapi
		-- nol adalah hasil yang SAH (tiket habis). Memakai `if n` dulu
		-- membuat 0 dianggap gagal baca.
		if n ~= nil then
			raid.rememberIslandTiket(n)
			return n, "pulau"
		end
		-- TIDAK membuka tas di sini.
		--
		-- refreshTicket harus BEBAS YIELD: ia dipanggil juga dari tempat
		-- yang tidak bisa menunggu, dan membuka tas memerlukan beberapa
		-- detik. Pembukaan tas ditangani terpisah oleh
		-- raid.openStashForTicket() yang dipanggil dari loop (boleh yield).
		return nil, "pulau"
	end

	-- 3. Arena raid: riwayat pulau dikurangi pemakaian.
	if raid.inRaidPlace() then
		return raid.tiketNow(), "riwayat"
	end

	-- 4. Place lain (arena Asura / guild): nilai tidak diketahui.
	return nil, "luar"
end

-- ------------------------------------------------------------

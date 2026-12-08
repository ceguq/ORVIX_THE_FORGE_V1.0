-- ===== MULAI =====
setPage("General")
-- Mulai TERTUTUP: yang tampil saat load hanya ikon. Panel dibuka dengan
-- mengklik ikon (atau tombol RightShift). Ini mengurangi gangguan saat
-- script dimuat ulang tiap pindah place.
setOpen(false)

-- Isi awal baris status agar tidak menampilkan "-" saat panel dibuka.
setModeText(cfg.autoRaid and "AUTO RAID" or "RAID BIASA")
setTiketText("-")

-- Catat boot ini. Kalau setelah pindah place baris baru tidak muncul di
-- forge_boot.log, berarti script memang tidak dijalankan ulang dan
-- masalahnya ada di queue_on_teleport, bukan di kode ini.
pcall(persist.logBoot)

-- PENTING: pasang antrean rejoin SETIAP kali script dijalankan, bukan
-- hanya saat Asura/Raid dinyalakan.
--
-- BUG yang pernah terjadi: queueRejoin hanya dipanggil di dalam
-- arenaStart/raidStart. Akibatnya, kalau pemain menjalankan script lalu
-- langsung pindah place tanpa menyalakan mode apa pun, antrean belum
-- pernah dipasang dan UI tidak muncul lagi di place baru.
--
-- Antrean bersifat "sekali pakai" di banyak executor. Karena script ini
-- dijalankan ulang di tiap place, baris ini otomatis memasang antrean
-- untuk perpindahan berikutnya.
pcall(persist.queueRejoin)

-- ------------------------------------------------------------
-- AUTO-RESUME setelah pindah place
-- ------------------------------------------------------------
-- Saat script dimuat ulang di place baru (arena raid / guild / pulau),
-- pengaturan dari sesi sebelumnya dipulihkan (Height, Speed, Scan, Tier).
--
-- PENTING: mesin TIDAK dinyalakan otomatis kecuali cfg.autoResume = true.
--
-- Bug yang pernah terjadi: auto-resume selalu menyalakan mode terakhir.
-- Kalau pemain sebelumnya memakai Asura, setiap reload akan menyalakan
-- Asura lagi. Akibatnya tombol Raid selalu ditolak ("Asura masih
-- berjalan") dan log menampilkan "Gagal mencapai portal" berulang kali.
-- padahal pemain sedang menyalakan Raid.
--
-- Default sekarang: hanya pulihkan pengaturan, jangan nyalakan mesin.

task.spawn(function()
	if not persist.available() then return end

	local st = persist.read()
	if not st or not st.mode or st.mode == "off" then return end

	-- Abaikan state yang ditulis oleh sesi ini sendiri.
	if st.session == persist.session then return end

	persist.restoreSettings(st)

	-- Auto-resume SADAR PLACE.
	--
	-- Raid hanya dinyalakan bila kita benar-benar di arena raid.
	-- Di pulau utama, tidak ada yang dinyalakan.
	--
	-- PlaceId dibandingkan sebagai ANGKA, bukan string. game.PlaceId
	-- kadang terbaca sebagai float (mis. 84980181568016.0), sehingga
	-- perbandingan string bisa gagal padahal place-nya sama.
	local hereNum = tonumber(game.PlaceId)
	local raidNum = tonumber(cfg.raidPlaceId)
	local isRaidPlace = (hereNum ~= nil and raidNum ~= nil and hereNum == raidNum)

	if not cfg.autoResume then
		logForge("Rejoin: pengaturan dipulihkan (mesin tidak dinyalakan otomatis)")
		return
	end

	-- AUTO RAID BERSIKLUS: boleh dilanjutkan DI PULAU JUGA.
	--
	-- Sebelumnya rejoin menolak semua place selain arena:
	--   "Rejoin: bukan arena raid (place 74414241680540), mesin tidak dinyalakan"
	-- akibatnya setiap kali raid selesai dan game mengembalikan pemain ke
	-- pulau, tombol Raid mati dan siklus berhenti.
	--
	-- Untuk Auto Raid, pulau adalah TITIK MULAI siklus berikutnya: baca
	-- tiket, farm Asura bila kurang, lalu berangkat. Jadi diizinkan.
	--
	-- Raid Biasa tetap hanya di arena: mode itu tidak punya rute masuk,
	-- jadi menyalakannya di pulau hanya akan standby tanpa mob.
	local allowHere = isRaidPlace
	if not allowHere and st.autoRaid == "true" then
		allowHere = true
		logForge("Rejoin: Auto Raid di pulau, lanjutkan siklus tiket")
	end
	if not allowHere then
		logForge("Rejoin: bukan arena raid (place " .. tostring(game.PlaceId)
			.. "), mesin tidak dinyalakan")
		return
	end

	-- Tunggu karakter dan bos/mob tersedia.
	local waited = 0
	while waited < 30 do
		local char = LocalPlayer and LocalPlayer.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 then break end
		task.wait(0.5)
		waited = waited + 0.5
	end
	if waited >= 30 then
		logForge("Rejoin: karakter tidak siap, auto-resume dibatalkan")
		return
	end

	task.wait(1)

	-- Cek ULANG state tepat sebelum menyalakan. Selama jeda di atas,
	-- pengguna bisa saja menekan OFF (yang menghapus file state).
	local st2 = persist.read()
	if not st2 or st2.mode ~= st.mode then
		logForge("Rejoin: state berubah/terhapus, auto-resume dibatalkan")
		return
	end

	if st2.mode == "raid" then
		if raid.running then return end
		logForge("Rejoin: melanjutkan mode Raid")
		-- Set(true) memanggil raidStart lewat ACTIONS. Guard di raidStart
		-- mencegah dobel, jadi cukup satu pintu.
		if raidToggleRef then
			raidToggleRef.Set(true)
		elseif raidStart then
			pcall(raidStart)
		end
	elseif st2.mode == "asura" then
		if RUNNING then return end
		logForge("Rejoin: melanjutkan mode Asura")
		if asuraToggleRef then
			asuraToggleRef.Set(true)
		elseif arenaStart then
			pcall(arenaStart)
		end
	end
end)

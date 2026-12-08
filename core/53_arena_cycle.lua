-- ============================================================
-- SIKLUS PENUH: portal -> masuk arena -> tarung -> cooldown -> ulang
-- ============================================================
local function fullCycle(token)
	local attempts = 0

	while RUNNING and engineToken == token and gui.Parent do
		attempts = attempts + 1

		-- Catat tiket SEBELUM tarung. Ini pembanding untuk mengetahui
		-- apakah hadiah Asura benar-benar sudah masuk setelah kill.
		-- (Farm Asura: tier 4 menjatuhkan 3-4 tiket per match.)
		local tiketSebelum
		if raid and raid.tiket then
			tiketSebelum = raid.tiket
		elseif raid and raid.tiketNow then
			tiketSebelum = raid.tiketNow()
		end

		-- 1. Sudah di arena? Kalau ya, langsung tarung.
		setPhase("SCAN_AWAL")
		local root = getRoot()
		local bossHere = root and findBoss(root.Position, cfg.scanRadius)
		if bossHere then
			-- Tandai sedang di arena Asura MESKI tidak lewat portal.
			--
			-- Bug nyata (screenshot pemain): menu Stash/Mastery terbuka di
			-- tengah pertempuran Asura. Penyebabnya penanda `asuraEntered`
			-- hanya di-set pada jalur masuk portal (baris "result == ok" di
			-- bawah). Bila script rejoined saat karakter SUDAH di arena,
			-- cabang ini langsung tarung tanpa men-set penanda.
			--
			-- Saat bos berganti fase, modelnya dihapus sesaat sehingga
			-- asuraBossAlive() menjawab false. Akibatnya onIsland() menjawab
			-- "pulau" padahal karakter masih di arena, lalu gerbang Auto Raid
			-- menekan T dan membuka tas di tengah tarung.
			if raid then raid.asuraEntered = true end
			logForge("Bos sudah terlihat, langsung tarung")
			local result = fightLoop(token)
			if result == "kill" then
				setPhase("COOLDOWN")
				-- Tunggu tiket BENAR-BENAR bertambah (drop 3-4 tiket per
				-- match tier 4, dan hadiahnya tidak selalu masuk seketika).
				if raid and raid.waitTicketGain then
					raid.waitTicketGain(tiketSebelum, 20)
				end
				if raid and raid.farmGoalReached and raid.farmGoalReached() then
					logForge("Farm Asura: tiket cukup, tidak menunggu cooldown")
					break
				end
				logForge("Kill selesai, menunggu cooldown")
				waitCooldown(token)
			elseif result == "fail" then
				local remain = cooldownRemaining()
				if remain > 0 then
					setPhase("TUNGGU_COOLDOWN")
					logForge(string.format(
						"Tarung gagal, cooldown %d:%02d",
						math.floor(remain / 60), remain % 60))
					waitCooldown(token)
				end
			end
		else
			-- 2. Rute portal.
			setPhase("KE_PORTAL")
			if not gotoPortal(token) then
				setStatus("Gagal mencapai portal, ulangi...")
				task.wait(3)
			else
				-- 3. Masuk arena.
				setPhase("BUKA_UI")
				local result = enterArena(token)

				if result == "aborted" or not (RUNNING and engineToken == token) then
					break
				elseif result == "config" then
					setStatus("PartyService belum siap, ulangi...")
					logForge("PartyService belum siap")
					task.wait(3)
				elseif result == "retry" then
					setStatus("Terlempar, ulangi rute...")
					task.wait(1)
				elseif result == "cooldown" then
					-- 4. Cooldown: tunggu menit kelipatan 10.
					setPhase("TUNGGU_COOLDOWN")
					logForge("Bos cooldown, menunggu menit kelipatan 10")
					waitCooldown(token)
				elseif result == "ok" then
					setPhase("TUNGGU_TELEPORT")
					logForge("Masuk arena, menunggu teleport sistem")
					-- Tandai sudah di arena Asura SEBELUM bos spawn,
					-- supaya Auto Raid tidak mengira masih di pulau dan
					-- membuka tas di dalam arena.
					if raid then raid.asuraEntered = true end
					task.wait(3)
					if not (RUNNING and engineToken == token) then break end

					-- 5. Tarung.
					local fight = fightLoop(token)
					if fight == "kill" then
						setPhase("COOLDOWN")
						-- Tunggu tiket BENAR-BENAR bertambah. Drop tier 4
						-- adalah 3-4 tiket dan bisa masuk beberapa detik
						-- setelah bos hilang, jadi membaca sekali tepat
						-- setelah kill hampir selalu mendapat angka lama.
						if raid and raid.waitTicketGain then
							raid.waitTicketGain(tiketSebelum, 20)
						end
						-- Bila tiket sudah cukup, siklus Asura berhenti di
						-- sini: Auto Raid akan lanjut ke raid.
						if raid and raid.farmGoalReached and raid.farmGoalReached() then
							logForge("Farm Asura: tiket cukup, tidak menunggu cooldown")
							break
						end
						logForge("Kill selesai, menunggu cooldown")
						waitCooldown(token)
					elseif fight == "fail" then
						-- Bos tidak muncul / hilang tanpa bukti mati. Jendela
						-- arena kemungkinan sudah terpakai, jadi tunggu
						-- kelipatan 10 menit berikutnya dulu sebelum mengetuk
						-- pintu lagi. Ini mencegah spam CreateParty.
						local remain = cooldownRemaining()
						if remain > 0 then
							setPhase("TUNGGU_COOLDOWN")
							logForge(string.format(
								"Gagal masuk/tarung, cooldown %d:%02d",
								math.floor(remain / 60), remain % 60))
							waitCooldown(token)
						end
					end
				end
			end
		end

		if not (RUNNING and engineToken == token) then break end
		if attempts > 1000 then
			logForge("Batas percobaan tercapai, berhenti")
			break
		end
		task.wait(1)
	end
end



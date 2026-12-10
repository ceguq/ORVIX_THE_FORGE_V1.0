-- ===== KOMPONEN: KOTAK, SLIDER, PILIHAN =====

-- Kotak pembungkus beberapa baris. Baris dimasukkan lewat toggleRow(box, ...), sliderRow(box, ...), dst.
local function cardBox(page, title)
	rowCount[page] = rowCount[page] + 1
	local box = new("Frame", {
		Parent = page, LayoutOrder = rowCount[page], BackgroundColor3 = C.panel,
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
	})
	corner(box, 10)
	stroke(box, C.line, 1)
	new("UIPadding", {
		Parent = box, PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10),
		PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10),
	})
	new("UIListLayout", {Parent = box, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder})
	label(box, string.upper(title), 10, C.muted, true, {LayoutOrder = 0, Size = UDim2.new(1, 0, 0, 16)})
	rowCount[box] = 0
	return box
end

-- Tombol panah: tahan untuk mengulang otomatis
local function holdRepeat(btn, fn)
	local token = 0
	local function stop() token = token + 1 end
	track(btn.MouseButton1Down:Connect(function()
		token = token + 1
		local mine = token
		fn()
		task.spawn(function()
			task.wait(0.4)
			while token == mine and gui.Parent do
				fn()
				task.wait(0.06)
			end
		end)
	end))
	track(btn.MouseButton1Up:Connect(stop))
	track(btn.MouseLeave:Connect(stop))
	track(UIS.InputEnded:Connect(function(input)
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then stop() end
	end))
end

local function arrowButton(parent, text, props)
	props.Parent = parent
	props.Size = UDim2.fromOffset(22, 22)
	props.BackgroundColor3 = C.hover
	props.Text = text
	props.Font = Enum.Font.GothamBold
	props.TextSize = 12
	props.TextColor3 = C.ink
	local b = new("TextButton", props)
	corner(b, 6)
	hover(b, b, C.hover, C.line)
	return b
end

local function runAction(name, ...)
	local fn = ACTIONS[name]
	if not fn then return end
	local args = table.pack(...)

	-- Untuk aksi yang punya penanda on/off (toggle start/stop), jalankan
	-- LANGSUNG tanpa task.spawn. task.spawn membuat klik ON lalu OFF bisa
	-- dieksekusi tidak berurutan, sehingga engine tetap menyala walau
	-- toggle sudah OFF.
	task.spawn(function()
		local ok, err = pcall(fn, table.unpack(args, 1, args.n))
		if not ok then warn("[Orvix] Action '" .. name .. "' error: " .. tostring(err)) end
	end)
end

-- Slider geser + tombol panah. Nilai dikirim ke ACTIONS[name](value)
local function sliderRow(page, name, min, max, step, default, suffix)
	local row = rowBase(page)
	row.Size = UDim2.new(1, 0, 0, 58)
	label(row, name, 13, C.muted, false, {Position = UDim2.fromOffset(12, 6), Size = UDim2.new(0.5, -12, 0, 20)})
	local valLbl = label(row, "", 13, C.ink, true, {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 6),
		Size = UDim2.new(0.5, -12, 0, 20), TextXAlignment = Enum.TextXAlignment.Right,
	})

	local left = arrowButton(row, "<", {AnchorPoint = Vector2.new(0, 0), Position = UDim2.fromOffset(10, 30)})
	local right = arrowButton(row, ">", {AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 30)})

	local bar = new("Frame", {
		Parent = row, BackgroundColor3 = C.line,
		Position = UDim2.new(0, 42, 0, 39), Size = UDim2.new(1, -84, 0, 4),
	})
	corner(bar, 2)
	local fill = new("Frame", {Parent = bar, BackgroundColor3 = C.accent, Size = UDim2.fromScale(0, 1)})
	corner(fill, 2)
	local knob = new("Frame", {
		Parent = bar, AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = C.ink,
		Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(12, 12),
	})
	corner(knob, 6)
	local hit = new("TextButton", {
		Parent = row, BackgroundTransparency = 1, Text = "",
		Position = UDim2.new(0, 36, 0, 28), Size = UDim2.new(1, -72, 0, 26),
	})

	local value
	local initializing = true
	local function apply(v)
		v = math.clamp(math.floor((v - min) / step + 0.5) * step + min, min, max)
		if v == value then return end
		value = v
		local r = (max > min) and (v - min) / (max - min) or 0
		fill.Size = UDim2.fromScale(r, 1)
		knob.Position = UDim2.fromScale(r, 0.5)
		valLbl.Text = string.format("%g", v) .. (suffix or "")
		-- Saat UI dibangun, apply(default) hanya menampilkan nilai. Jangan
		-- panggil ACTION: kalau dipanggil lewat task.spawn, nilainya bisa
		-- mendarat BELAKANGAN dan menimpa pilihan pengguna.
		if not initializing then
			runAction(name, v)
		end
	end

	local dragging
	local function fromX(x)
		local w = bar.AbsoluteSize.X
		if w <= 0 then return end
		apply(min + (max - min) * math.clamp((x - bar.AbsolutePosition.X) / w, 0, 1))
	end
	local function setScroll(on)
		local sf = row:FindFirstAncestorOfClass("ScrollingFrame")
		if sf then sf.ScrollingEnabled = on end
	end
	track(hit.InputBegan:Connect(function(input)
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
			dragging = input
			setScroll(false)
			fromX(input.Position.X)
		end
	end))
	track(UIS.InputChanged:Connect(function(input)
		if not dragging then return end
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseMovement or (t == Enum.UserInputType.Touch and input == dragging) then
			fromX(input.Position.X)
		end
	end))
	track(UIS.InputEnded:Connect(function(input)
		if not dragging then return end
		if input == dragging or (input.UserInputType == Enum.UserInputType.MouseButton1 and dragging.UserInputType == Enum.UserInputType.MouseButton1) then
			dragging = nil
			setScroll(true)
		end
	end))

	holdRepeat(left, function() apply((value or default) - step) end)
	holdRepeat(right, function() apply((value or default) + step) end)

	apply(default)
	initializing = false
	return {Set = apply, Get = function() return value end}
end

-- Pilihan bergilir dengan panah kiri/kanan. Nilai dikirim ke ACTIONS[name](teks, index)
local function selectRow(page, name, options, default)
	local row = rowBase(page)
	label(row, name, 13, C.muted, false, {Position = UDim2.fromOffset(12, 0), Size = UDim2.new(0.4, -12, 1, 0)})
	local right = arrowButton(row, ">", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0)})
	local valLbl = label(row, "", 13, C.ink, true, {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -36, 0.5, 0),
		Size = UDim2.fromOffset(70, 22), TextXAlignment = Enum.TextXAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local left = arrowButton(row, "<", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -110, 0.5, 0)})

	local idx
	local initializing = true
	local function set(i)
		i = ((i - 1) % #options) + 1
		if i == idx then return end
		idx = i
		valLbl.Text = tostring(options[i])
		-- Saat UI dibangun, set(default) hanya menampilkan nilai.
		-- Jangan panggil ACTION: lewat task.spawn nilainya bisa mendarat
		-- belakangan dan menimpa pilihan pengguna (bug nyata pada
		-- Raid Tier yang kembali ke 1).
		if initializing then return end
		runAction(name, options[i], i)
	end
	holdRepeat(left, function() set((idx or default) - 1) end)
	holdRepeat(right, function() set((idx or default) + 1) end)
	set(default)
	initializing = false
	return {Set = set, Get = function() return options[idx], idx end}
end

-- ------------------------------------------------------------
-- ------------------------------------------------------------
-- DROPDOWN INLINE (mekar di dalam baris)
-- ------------------------------------------------------------
-- Riwayat: dua percobaan sebelumnya gagal.
--   1. Panel di `win`  -> meleset, menimpa kartu KONTROL.
--   2. Panel di `gui`  -> tetap melayang, karena baris ada di dalam
--      ScrollingFrame sehingga koordinat layar tidak mengikuti scroll.
--   3. Modal terpusat   -> bukan yang diminta; pemain ingin dropdown.
--
-- Solusi yang tidak mungkin salah posisi: dropdown MEKAR DI DALAM baris.
-- Baris berubah dari tinggi 40 menjadi kartu yang memuat header + daftar
-- opsi. Karena masih elemen yang sama di dalam UIListLayout, baris di
-- bawahnya otomatis terdorong turun. Tidak ada koordinat layar, tidak ada
-- lapisan mengambang, tidak ada yang bisa menimpa kartu lain.
local dropdownOpen = nil

local function closeAllDropdowns()
	if dropdownOpen then
		local fn = dropdownOpen
		dropdownOpen = nil
		pcall(fn)
	end
end

local function dropdownRow(page, name, onOpen)
	-- Wadah yang ikut membesar mengikuti isi.
	rowCount[page] = (rowCount[page] or 0) + 1
	local box = new("Frame", {
		Parent = page, LayoutOrder = rowCount[page],
		BackgroundColor3 = C.card, Size = UDim2.new(1, 0, 0, 40),
		AutomaticSize = Enum.AutomaticSize.Y, ClipsDescendants = true,
	})
	corner(box, 8)
	new("UIListLayout", {
		Parent = box, Padding = UDim.new(0, 0),
		SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Vertical,
	})

	-- Header: bagian yang selalu terlihat dan bisa diklik.
	local head = new("TextButton", {
		Parent = box, LayoutOrder = 1, BackgroundTransparency = 1, Text = "",
		Size = UDim2.new(1, 0, 0, 40),
	})
	hover(head, box, C.card, C.hover)
	label(head, name, 13, C.muted, false, {
		Position = UDim2.fromOffset(12, 0), Size = UDim2.new(0.38, -12, 1, 0),
	})
	local val = label(head, "-", 13, C.ink, true, {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -34, 0.5, 0),
		Size = UDim2.new(0.6, -46, 1, 0), TextXAlignment = Enum.TextXAlignment.Right,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local caret = label(head, "v", 12, C.muted, true, {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(14, 22), TextXAlignment = Enum.TextXAlignment.Center,
	})

	-- Wadah daftar: disembunyikan saat tertutup, jadi tidak ikut dihitung
	-- AutomaticSize.
	local listWrap = new("Frame", {
		Parent = box, LayoutOrder = 2, Visible = false,
		BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
	})
	new("UIPadding", {
		Parent = listWrap, PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6),
		PaddingBottom = UDim.new(0, 6),
	})
	local list = new("ScrollingFrame", {
		Parent = listWrap, BackgroundTransparency = 1, BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 28), CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y, ScrollBarThickness = 3,
		ScrollBarImageColor3 = C.line,
	})
	new("UIListLayout", {
		Parent = list, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder,
	})

	local api = { options = {}, value = "", _row = box, _list = list }

	local function setValue(text)
		api.value = text or ""
		val.Text = (api.value == "") and "-" or api.value
	end

	local function close()
		listWrap.Visible = false
		list.Size = UDim2.new(1, 0, 0, 28)
		-- Tinggi eksplisit, TIDAK bergantung AutomaticSize. Ini membuat
		-- tinggi baris pasti: 40 saat tertutup, 40 + tinggi daftar saat
		-- terbuka. Baris di bawahnya terdorong turun karena UIListLayout.
		box.Size = UDim2.new(1, 0, 0, 40)
		caret.Text = "v"
		if dropdownOpen == close then dropdownOpen = nil end
	end

	function api.SetOptions(opts)
		api.options = opts or {}
		local kids = list:GetChildren()
		for _, ch in ipairs(kids) do
			if ch:IsA("GuiButton") then ch:Destroy() end
		end

		if #api.options == 0 then
			local empty = new("TextButton", {
				Parent = list, BackgroundTransparency = 1, Text = "(kosong)",
				Font = Enum.Font.GothamMedium, TextSize = 12,
				TextColor3 = C.muted, Size = UDim2.new(1, 0, 0, 26),
				TextXAlignment = Enum.TextXAlignment.Left,
			})
			new("UIPadding", {Parent = empty, PaddingLeft = UDim.new(0, 8)})
			return
		end

		for i, text in ipairs(api.options) do
			local isCurrent = (tostring(text) == tostring(api.value))
			local btn = new("TextButton", {
				Parent = list, LayoutOrder = i,
				BackgroundColor3 = isCurrent and C.hover or C.panel,
				Text = tostring(text),
				Font = isCurrent and Enum.Font.GothamBold or Enum.Font.GothamMedium,
				TextSize = 12, TextColor3 = isCurrent and C.accent or C.ink,
				TextXAlignment = Enum.TextXAlignment.Left,
				Size = UDim2.new(1, 0, 0, 26),
			})
			corner(btn, 6)
			new("UIPadding", {Parent = btn, PaddingLeft = UDim.new(0, 8)})
			hover(btn, btn, isCurrent and C.hover or C.panel, C.hover)
			track(btn.MouseButton1Click:Connect(function()
				setValue(tostring(text))
				close()
				-- Susun ulang penanda "aktif" mengikuti pilihan baru.
				api.SetOptions(api.options)
				runAction(name, api.value)
			end))
		end
	end

	function api.Set(text)
		setValue(text)
		if api.options then api.SetOptions(api.options) end
	end

	function api.Get() return api.value end

	track(head.MouseButton1Click:Connect(function()
		if listWrap.Visible then close() return end
		closeAllDropdowns()

		if onOpen then
			local ok, opts = pcall(onOpen, api)
			if ok and type(opts) == "table" then api.SetOptions(opts) end
		end

		if #api.options == 0 then
			runAction(name, "")
			setValue("")
			return
		end

		-- Tinggi daftar mengikuti jumlah opsi, dibatasi agar tidak
		-- memanjang melebihi jendela.
		local shown = math.min(#api.options, 8)
		local listH = shown * 30
		list.Size = UDim2.new(1, 0, 0, listH)
		list.CanvasSize = UDim2.new(0, 0, 0, #api.options * 30)
		listWrap.Visible = true
		box.Size = UDim2.new(1, 0, 0, 40 + listH + 6)
		dropdownOpen = close
		caret.Text = "^"
	end))

	return api
end

-- Kartu profil: foto karakter + nama
local function profileHeader(page)
	rowCount[page] = rowCount[page] + 1
	local card = new("Frame", {
		Parent = page, LayoutOrder = rowCount[page], BackgroundColor3 = C.card,
		Size = UDim2.new(1, 0, 0, 84),
	})
	corner(card, 10)

	local av = new("Frame", {
		Parent = card, BackgroundColor3 = C.hover,
		Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(60, 60), ClipsDescendants = true,
	})
	corner(av, 10)
	local initial = label(av, string.upper(string.sub(LocalPlayer.DisplayName, 1, 1)), 22, C.muted, true, {
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local img = new("ImageLabel", {
		Parent = av, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
		ScaleType = Enum.ScaleType.Crop,
		Image = "rbxthumb://type=AvatarBust&id=" .. LocalPlayer.UserId .. "&w=150&h=150",
	})
	local function checkLoaded()
		local ok, loaded = pcall(function() return img.IsLoaded end)
		if ok and loaded then initial.Visible = false end
	end
	track(img:GetPropertyChangedSignal("IsLoaded"):Connect(checkLoaded))
	checkLoaded()
	task.spawn(function()
		task.wait(4)
		if not gui.Parent then return end
		checkLoaded()
		if initial.Visible then
			local ok, res = pcall(function()
				return (Players:GetUserThumbAsync(LocalPlayer.UserId, Enum.ThumbnailType.AvatarBust, Enum.ThumbnailSize.Size150x150))
			end)
			if ok and res and gui.Parent then img.Image = res end
			task.wait(2)
			if gui.Parent then checkLoaded() end
		end
	end)

	label(card, LocalPlayer.DisplayName, 16, C.ink, true, {
		Position = UDim2.fromOffset(84, 20), Size = UDim2.new(1, -96, 0, 22),
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	label(card, "@" .. LocalPlayer.Name, 12, C.muted, false, {
		Position = UDim2.fromOffset(84, 44), Size = UDim2.new(1, -96, 0, 18),
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	return card
end


-- ------------------------------------------------------------
-- DAFTAR CENTANG (checklist) di dalam kotak.
-- Mengembalikan objek: Add(text, checked, onClick), Clear(), SetHeight(h).
-- Dipakai halaman Sell untuk memilih item per kategori.
-- ------------------------------------------------------------
local function checkListRow(parent, height)
	rowCount[parent] = rowCount[parent] + 1
	local sf = new("ScrollingFrame", {
		Parent = parent, LayoutOrder = rowCount[parent],
		BackgroundColor3 = C.card, BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, height or 200),
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 3, ScrollBarImageColor3 = C.line,
	})
	corner(sf, 8)
	new("UIPadding", {
		Parent = sf, PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4),
		PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4),
	})
	new("UIListLayout", {
		Parent = sf, Padding = UDim.new(0, 2),
		SortOrder = Enum.SortOrder.LayoutOrder,
	})

	local n = 0
	local api = {Frame = sf}

	function api.Clear()
		for _, c in ipairs(sf:GetChildren()) do
			if c:IsA("TextButton") then c:Destroy() end
		end
		n = 0
	end

	function api.Add(text, checked, onClick)
		n = n + 1
		local b = new("TextButton", {
			Parent = sf, LayoutOrder = n, AutoButtonColor = false,
			Size = UDim2.new(1, 0, 0, 22), BorderSizePixel = 0,
			BackgroundColor3 = checked and C.accent or C.card,
			Font = Enum.Font.Gotham, TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = C.ink,
			Text = "  " .. (checked and "[x] " or "[ ] ") .. tostring(text),
		})
		track(b.MouseButton1Click:Connect(function()
			local ok, err = pcall(onClick, b)
			if not ok then warn("[Orvix] Checklist error: " .. tostring(err)) end
		end))
		return b
	end

	function api.SetHeight(h)
		sf.Size = UDim2.new(1, 0, 0, h)
	end

	return api
end
-- ------------------------------------------------------------
-- DERETAN TAB HORIZONTAL (tanpa dropdown).
-- options = array nama; onPick(name) dipanggil saat diklik.
-- Mengembalikan api.Set(activeName) untuk menyorot tab aktif.
-- ------------------------------------------------------------
local function tabRow(parent, options, onPick)
	rowCount[parent] = rowCount[parent] + 1
	local wrap = new("Frame", {
		Parent = parent, LayoutOrder = rowCount[parent],
		BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 30),
	})
	new("UIGridLayout", {
		Parent = wrap,
		CellSize = UDim2.new(0.25, -5, 1, 0),
		CellPadding = UDim2.fromOffset(6, 0),
		FillDirection = Enum.FillDirection.Horizontal,
		SortOrder = Enum.SortOrder.LayoutOrder,
	})

	local api = {buttons = {}}
	local nameOf = {}

	local function setActive(name)
		for _, b in ipairs(api.buttons) do
			local on = (nameOf[b] == name)
			tween(b, {BackgroundColor3 = on and C.accent or C.card}, 0.12)
			b.TextColor3 = on and C.ink or C.muted
		end
	end

	for i, name in ipairs(options) do
		local b = new("TextButton", {
			Parent = wrap, LayoutOrder = i, Text = tostring(name),
			BackgroundColor3 = C.card, BorderSizePixel = 0,
			AutoButtonColor = false,
			Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = C.muted,
		})
		corner(b, 8)
		nameOf[b] = name
		api.buttons[#api.buttons + 1] = b
		track(b.MouseButton1Click:Connect(function()
			setActive(name)
			if onPick then
				local ok, err = pcall(onPick, name)
				if not ok then warn("[Orvix] Tab error: " .. tostring(err)) end
			end
		end))
	end

	api.Set = setActive
	api.Frame = wrap
	return api
end

-- Judul kecil di atas deretan tab (agar baris tidak tertukar).
local function captionRow(parent, text)
	rowCount[parent] = rowCount[parent] + 1
	return new("TextLabel", {
		Parent = parent, LayoutOrder = rowCount[parent],
		BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 14),
		Font = Enum.Font.GothamBold, TextSize = 9,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.muted, Text = string.upper(text),
	})
end
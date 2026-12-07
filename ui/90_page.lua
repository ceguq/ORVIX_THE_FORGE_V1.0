-- ===== HALAMAN & KOMPONEN BARIS =====
local pages, rowCount = {}, {}

local function newPage(name)
	local sf = new("ScrollingFrame", {
		Name = name, Parent = pageHolder, BackgroundTransparency = 1, Visible = false,
		Size = UDim2.fromScale(1, 1), CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 3, ScrollBarImageColor3 = C.line,
	})
	new("UIListLayout", {Parent = sf, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder})
	new("UIPadding", {
		Parent = sf, PaddingTop = UDim.new(0, 14), PaddingBottom = UDim.new(0, 14),
		PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14),
	})
	pages[name] = sf
	rowCount[sf] = 0
	return sf
end

local function rowBase(page, class)
	rowCount[page] = rowCount[page] + 1
	local f = new(class or "Frame", {
		Parent = page, LayoutOrder = rowCount[page],
		BackgroundColor3 = C.card, Size = UDim2.new(1, 0, 0, 40),
	})
	corner(f, 8)
	return f
end

local function infoRow(page, text, value)
	local row = rowBase(page)
	label(row, text, 13, C.muted, false, {Position = UDim2.fromOffset(14, 0), Size = UDim2.new(0.45, -14, 1, 0)})
	local val = label(row, tostring(value), 13, C.ink, true, {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 0),
		Size = UDim2.new(0.55, -14, 1, 0), TextXAlignment = Enum.TextXAlignment.Right,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	return function(v) val.Text = tostring(v) end
end

local function refreshBadge(group)
	if nav[group] then nav[group].SetBadge(counts[group] or 0) end
end

local function toggleRow(page, name, group, default)
	local row = rowBase(page)
	label(row, name, 13, C.ink, false, {
		Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -80, 1, 0),
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local pill = new("Frame", {
		Parent = row, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(38, 20), BackgroundColor3 = C.line,
	})
	corner(pill, 10)
	local knob = new("Frame", {
		Parent = pill, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 3, 0.5, 0),
		Size = UDim2.fromOffset(14, 14), BackgroundColor3 = C.muted,
	})
	corner(knob, 7)
	local btn = new("TextButton", {Parent = row, BackgroundTransparency = 1, Text = "", Size = UDim2.fromScale(1, 1)})
	hover(btn, row, C.card, C.hover)

	local state = false
	local initializing = true
	local function set(on)
		if state == on then return end
		state = on
		tween(pill, {BackgroundColor3 = on and C.accent or C.line}, 0.15)
		tween(knob, {
			Position = on and UDim2.new(0, 21, 0.5, 0) or UDim2.new(0, 3, 0.5, 0),
			BackgroundColor3 = on and C.ink or C.muted,
		}, 0.15)
		if group then
			counts[group] = (counts[group] or 0) + (on and 1 or -1)
			refreshBadge(group)
		end
		-- Saat UI dibangun, set(default) hanya menampilkan posisi.
		-- Jangan panggil ACTION: lewat task.spawn nilainya bisa mendarat
		-- belakangan dan menimpa pilihan pengguna.
		if initializing then return end

		local fn = ACTIONS[name]
		if fn then
			task.spawn(function()
				local ok, err = pcall(fn, on)
				if not ok then warn("[Orvix] Action '" .. name .. "' error: " .. tostring(err)) end
			end)
		end
	end
	track(btn.MouseButton1Click:Connect(function() set(not state) end))
	if default then set(true) end
	initializing = false
	return {Set = set, Get = function() return state end}
end

local function buttonRow(page, text, callback, danger)
	local row = rowBase(page, "TextButton")
	row.Text = text
	row.Font = Enum.Font.GothamBold
	row.TextSize = 13
	row.TextColor3 = danger and C.danger or C.ink
	stroke(row, danger and C.danger or C.line, 1)
	hover(row, row, C.card, C.hover)
	track(row.MouseButton1Click:Connect(function()
		local ok, err = pcall(callback)
		if not ok then warn("[Orvix] Button error: " .. tostring(err)) end
	end))
	return row
end


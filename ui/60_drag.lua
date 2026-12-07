-- ===== DRAG & RESIZE (mouse + touch) =====
local function dragger(handle, onStart, onDelta, onEnd)
	local active, startPos
	track(handle.InputBegan:Connect(function(input)
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
			active = input
			startPos = input.Position
			onStart()
		end
	end))
	track(UIS.InputChanged:Connect(function(input)
		if not active then return end
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseMovement or (t == Enum.UserInputType.Touch and input == active) then
			onDelta(input.Position - startPos)
		end
	end))
	track(UIS.InputEnded:Connect(function(input)
		if not active then return end
		if input == active or (input.UserInputType == Enum.UserInputType.MouseButton1 and active.UserInputType == Enum.UserInputType.MouseButton1) then
			active = nil
			if onEnd then onEnd() end
		end
	end))
end

local function makeDraggable(handle, target, onTap)
	local startUI, moved
	dragger(handle,
		function() startUI = target.Position moved = false end,
		function(d)
			if not moved and d.Magnitude < 4 then return end
			moved = true
			local v = viewport()
			local x = math.clamp(startUI.X.Offset + d.X, -target.AbsoluteSize.X + 80, v.X - 80)
			local y = math.clamp(startUI.Y.Offset + d.Y, 0, v.Y - 40)
			target.Position = UDim2.fromOffset(x, y)
		end,
		function() if not moved and onTap then onTap() end end
	)
end

-- Ikon kembali ke atas tengah setiap kali UI ditutup
local function iconHome()
	local v = viewport()
	icon.Position = UDim2.fromOffset(math.floor((v.X - 44) / 2), 10)
end
iconHome()

local function setOpen(v)
	if not v then iconHome() end
	win.Visible = v
	icon.Visible = not v
end

makeDraggable(sideHeader, win)
makeDraggable(header, win)
makeDraggable(icon, icon, function() setOpen(true) end)

do
	-- Resize dari grip pojok kanan-bawah.
	-- Lebar minimum diturunkan agar UI bisa dibuat kecil, dan tinggi
	-- minimum juga supaya masih bisa dipakai.
	local startSize
	dragger(grip,
		function() startSize = win.AbsoluteSize end,
		function(d)
			win.Size = UDim2.fromOffset(
				math.clamp(startSize.X + d.X, 280, 960),
				math.clamp(startSize.Y + d.Y, 240, 900)
			)
		end
	)
end

-- Grip kedua di sisi kanan (tengah vertikal): menariknya hanya mengubah
-- LEBAR, ketinggian tetap. Berguna untuk memanjangkan panel tanpa
-- mengubah tinggi.
do
	local sideGrip = new("TextButton", {
		Parent = win, AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -2, 0.5, 0),
		Size = UDim2.fromOffset(10, 60),
		BackgroundTransparency = 1, Text = "", ZIndex = 10,
	})
	new("Frame", {
		Parent = sideGrip, AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -3, 0.5, 0),
		Size = UDim2.fromOffset(2, 40),
		BackgroundColor3 = C.line, BackgroundTransparency = 0.3, ZIndex = 10,
	})
	local startSize
	dragger(sideGrip,
		function() startSize = win.AbsoluteSize end,
		function(d)
			win.Size = UDim2.fromOffset(
				math.clamp(startSize.X + d.X, 280, 960),
				win.AbsoluteSize.Y
			)
		end
	)
end

track(closeBtn.MouseButton1Click:Connect(function() setOpen(false) end))


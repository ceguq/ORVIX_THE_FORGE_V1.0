-- ===== KONEKSI, PALET, HELPER =====
local conns = {}
local function track(c) conns[#conns + 1] = c return c end

local C = {
	bg     = Color3.fromRGB(11, 12, 14),
	panel  = Color3.fromRGB(16, 18, 20),
	card   = Color3.fromRGB(26, 28, 31),
	hover  = Color3.fromRGB(33, 36, 40),
	line   = Color3.fromRGB(42, 45, 49),
	ink    = Color3.fromRGB(242, 242, 240),
	muted  = Color3.fromRGB(138, 141, 146),
	accent = Color3.fromRGB(43, 179, 238),
	danger = Color3.fromRGB(239, 68, 68),
}

local function new(class, props, children)
	local o = Instance.new(class)
	if o:IsA("GuiObject") then o.BorderSizePixel = 0 end
	if o:IsA("GuiButton") then o.AutoButtonColor = false end
	local parent
	for k, v in pairs(props or {}) do
		if k == "Parent" then parent = v else o[k] = v end
	end
	for _, ch in ipairs(children or {}) do ch.Parent = o end
	if parent then o.Parent = parent end
	return o
end

local function corner(parent, r)
	return new("UICorner", {CornerRadius = UDim.new(0, r), Parent = parent})
end

local function stroke(parent, color, thickness)
	return new("UIStroke", {
		Color = color or C.line,
		Thickness = thickness or 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = parent,
	})
end

local function label(parent, text, size, color, bold, props)
	local p = {
		Parent = parent,
		BackgroundTransparency = 1,
		Text = text,
		TextSize = size or 13,
		TextColor3 = color or C.ink,
		Font = bold and Enum.Font.GothamBold or Enum.Font.GothamMedium,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		Size = UDim2.fromScale(1, 1),
	}
	for k, v in pairs(props or {}) do p[k] = v end
	return new("TextLabel", p)
end

local function tween(o, props, t)
	local tw = TweenService:Create(o, TweenInfo.new(t or 0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local function hover(btn, target, normal, over)
	track(btn.MouseEnter:Connect(function() tween(target, {BackgroundColor3 = over}, 0.1) end))
	track(btn.MouseLeave:Connect(function() tween(target, {BackgroundColor3 = normal}, 0.1) end))
end


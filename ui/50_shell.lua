-- ===== SHELL JENDELA =====
-- Panel dibuat seperti di game: hampir selebar layar, memanjang hampir
-- penuh ke bawah, ditempel di kiri. Ukuran mengikuti viewport sehingga
-- di HP (portrait) panel mengisi layar, di PC tetap dibatasi agar tidak
-- terlalu lebar.
local WIN_W, WIN_MAX_H = 520, 900
local SIDE_W, RAIL_W = 132, 48

local gui = new("ScreenGui", {
	Name = "OrvixUI", DisplayOrder = 999999, ResetOnSpawn = false,
	IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
pcall(function() if syn and syn.protect_gui then syn.protect_gui(gui) end end)

local attached = false
for _, p in ipairs(candidateParents()) do
	local ok = pcall(function() gui.Parent = p end)
	if ok and gui.Parent == p then attached = true break end
end
if not attached then
	gui:Destroy()
	return warn("[Orvix] Tidak ada parent GUI yang bisa dipakai.")
end

local cam = workspace.CurrentCamera
local function viewport()
	local a = gui.AbsoluteSize
	if a.X <= 0 or a.Y <= 0 then a = (cam and cam.ViewportSize) or Vector2.new(1280, 720) end
	return a
end
local vp = viewport()

-- Ukuran mengikuti viewport, dengan margin agar bagian game tetap terlihat.
-- TOP_GAP    : ruang untuk topbar Roblox (chat, menu, emote)
-- RIGHT_GAP  : sisa layar di kanan, supaya game tidak tertutup penuh
-- BOTTOM_GAP : ruang di bawah untuk HUD (level, uang, hotbar)
local TOP_GAP = 48
local RIGHT_GAP = 60
local BOTTOM_GAP = 120
local EDGE = 8

-- Lebar: layar dikurangi margin kiri dan kanan, dibatasi WIN_W.
local winW = math.min(WIN_W, vp.X - EDGE - RIGHT_GAP)

-- Tinggi: layar dikurangi topbar dan margin bawah, dibatasi WIN_MAX_H.
local winH = math.min(WIN_MAX_H, vp.Y - TOP_GAP - BOTTOM_GAP)

local win = new("Frame", {
	Name = "Window", Parent = gui, BackgroundColor3 = C.bg, ClipsDescendants = true,
	Size = UDim2.fromOffset(winW, winH),
	-- Tempel di sisi kiri layar, di bawah topbar.
	Position = UDim2.fromOffset(EDGE, TOP_GAP),
})
corner(win, 12)
stroke(win, C.line, 1)

local sidebar = new("Frame", {
	Name = "Sidebar", Parent = win, BackgroundColor3 = C.panel,
	Size = UDim2.new(0, SIDE_W, 1, 0), ClipsDescendants = true,
})
corner(sidebar, 12)
new("Frame", { -- pengisi supaya sisi kanan sidebar lurus
	Parent = sidebar, BackgroundColor3 = C.panel, AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 12, 1, 0),
})
new("Frame", { -- garis pemisah
	Parent = sidebar, BackgroundColor3 = C.line, AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 1, 1, 0),
})

local content = new("Frame", {
	Name = "Content", Parent = win, BackgroundTransparency = 1,
	Position = UDim2.new(0, SIDE_W, 0, 0), Size = UDim2.new(1, -SIDE_W, 1, 0),
})

-- Header sidebar
local sideHeader = new("Frame", {
	Parent = sidebar, BackgroundTransparency = 1, Active = true, Size = UDim2.new(1, 0, 0, 52),
})
local mark = brandMark(sideHeader, 28)
mark.Position = UDim2.fromOffset(12, 12)
local wordmark = label(sideHeader, "Orvix", 14, C.ink, true, {Position = UDim2.fromOffset(48, 9), Size = UDim2.new(1, -52, 0, 18)})
local subtitle = label(sideHeader, "Auto The Forge", 11, C.muted, false, {Position = UDim2.fromOffset(48, 27), Size = UDim2.new(1, -52, 0, 14)})

-- Header konten
local header = new("Frame", {
	Parent = content, BackgroundTransparency = 1, Active = true, Size = UDim2.new(1, 0, 0, 48),
})
local titleLabel = label(header, "", 15, C.ink, true, {Position = UDim2.fromOffset(16, 0), Size = UDim2.new(1, -60, 1, 0)})
new("Frame", {
	Parent = header, BackgroundColor3 = C.line, AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 1),
})
local closeBtn = new("TextButton", {
	Parent = header, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0),
	Size = UDim2.fromOffset(28, 28), BackgroundColor3 = C.hover, BackgroundTransparency = 1,
	Text = "X", Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = C.muted,
})
corner(closeBtn, 6)
track(closeBtn.MouseEnter:Connect(function()
	closeBtn.BackgroundTransparency = 0
	closeBtn.TextColor3 = C.danger
end))
track(closeBtn.MouseLeave:Connect(function()
	closeBtn.BackgroundTransparency = 1
	closeBtn.TextColor3 = C.muted
end))

local pageHolder = new("Frame", {
	Parent = content, BackgroundTransparency = 1, ClipsDescendants = true,
	Position = UDim2.fromOffset(0, 48), Size = UDim2.new(1, 0, 1, -48),
})

-- Grip resize (tiga titik di pojok kanan bawah)
local grip = new("TextButton", {
	Parent = win, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -3, 1, -3),
	Size = UDim2.fromOffset(18, 18), BackgroundTransparency = 1, Text = "", ZIndex = 10,
})
for _, p in ipairs({{12, 12}, {12, 6}, {6, 12}}) do
	new("Frame", {Parent = grip, BackgroundColor3 = C.muted, Position = UDim2.fromOffset(p[1], p[2]), Size = UDim2.fromOffset(2, 2), ZIndex = 10})
end

-- Ikon kecil saat jendela disembunyikan
local icon = new("TextButton", {
	Name = "Icon", Parent = gui, BackgroundColor3 = C.panel, Text = "", Visible = false,
	Position = UDim2.fromOffset(24, 24), Size = UDim2.fromOffset(44, 44),
})
corner(icon, 12)
stroke(icon, C.line, 1)
local iconMark = brandMark(icon, 28)
iconMark.AnchorPoint = Vector2.new(0.5, 0.5)
iconMark.Position = UDim2.fromScale(0.5, 0.5)


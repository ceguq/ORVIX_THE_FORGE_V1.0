-- ===== NAVIGASI =====
local nav, navOrder, railCallbacks, counts = {}, {}, {}, {}

local navFrame = new("Frame", {
	Parent = sidebar, BackgroundTransparency = 1,
	Position = UDim2.fromOffset(0, 56), Size = UDim2.new(1, 0, 1, -100),
})
new("UIListLayout", {Parent = navFrame, Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder})
new("UIPadding", {Parent = navFrame, PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 4)})

local function navItem(parent, text, builder, order)
	local btn = new("TextButton", {
		Parent = parent, LayoutOrder = order, Size = UDim2.new(1, 0, 0, 34),
		BackgroundColor3 = C.card, BackgroundTransparency = 1, Text = "",
	})
	corner(btn, 8)
	local ic = builder(btn)
	ic.Frame.Position = UDim2.fromOffset(10, 9)
	local lbl = label(btn, text, 13, C.muted, false, {Position = UDim2.fromOffset(36, 0), Size = UDim2.new(1, -66, 1, 0)})
	local badge = new("Frame", {
		Parent = btn, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.fromOffset(22, 18), BackgroundColor3 = C.line, Visible = false,
	})
	corner(badge, 9)
	local badgeText = label(badge, "0", 11, C.accent, true, {TextXAlignment = Enum.TextXAlignment.Center})

	local active, hovering, rail, count = false, false, false, 0
	local function paint()
		btn.BackgroundColor3 = active and C.card or C.hover
		btn.BackgroundTransparency = (active or hovering) and 0 or 1
		lbl.TextColor3 = active and C.ink or C.muted
		lbl.Visible = not rail
		ic.SetColor(active and C.accent or C.muted)
		badge.Visible = (not rail) and count > 0
		badgeText.Text = tostring(count)
	end
	track(btn.MouseEnter:Connect(function() hovering = true paint() end))
	track(btn.MouseLeave:Connect(function() hovering = false paint() end))
	paint()

	return {
		Button = btn,
		SetActive = function(v) active = v paint() end,
		SetBadge = function(n) count = n paint() end,
		SetRail = function(v) rail = v paint() end,
	}
end

local function groupLabel(parent, text, order)
	local f = new("Frame", {Parent = parent, LayoutOrder = order, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 28)})
	local l = label(f, string.upper(text), 10, C.muted, true, {Position = UDim2.fromOffset(10, 8), Size = UDim2.new(1, -10, 0, 14)})
	local line = new("Frame", {
		Parent = f, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(20, 1), BackgroundColor3 = C.line, Visible = false,
	})
	railCallbacks[#railCallbacks + 1] = function(r) l.Visible = not r line.Visible = r end
end

local function addNav(name, iconKey, order)
	nav[name] = navItem(navFrame, name, ICONS[iconKey], order)
	navOrder[#navOrder + 1] = name
	railCallbacks[#railCallbacks + 1] = nav[name].SetRail
end

addNav("Profil", "profil", 1)
groupLabel(navFrame, "Features", 2)
addNav("General", "general", 3)
addNav("Combat", "combat", 4)
addNav("Sell", "sell", 5)
addNav("Setting", "setting", 6)

-- Tombol lipat sidebar
local collapseBtn = new("TextButton", {
	Parent = sidebar, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 8, 1, -8),
	Size = UDim2.new(1, -16, 0, 32), BackgroundColor3 = C.hover, BackgroundTransparency = 1,
	Text = "<<", Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = C.muted,
	TextXAlignment = Enum.TextXAlignment.Left,
})
corner(collapseBtn, 8)
local collapsePad = new("UIPadding", {Parent = collapseBtn, PaddingLeft = UDim.new(0, 12)})
track(collapseBtn.MouseEnter:Connect(function() collapseBtn.BackgroundTransparency = 0 end))
track(collapseBtn.MouseLeave:Connect(function() collapseBtn.BackgroundTransparency = 1 end))


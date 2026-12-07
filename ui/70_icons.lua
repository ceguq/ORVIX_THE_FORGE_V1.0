-- ===== IKON MENU (digambar dari Frame) =====
local function iconBase(parent)
	local f = new("Frame", {Parent = parent, BackgroundTransparency = 1, Size = UDim2.fromOffset(16, 16)})
	local parts = {}
	local function part(props, round)
		props.Parent = f
		props.BackgroundColor3 = C.muted
		local p = new("Frame", props)
		if round then corner(p, round) end
		parts[#parts + 1] = p
		return p
	end
	local function setColor(col)
		for _, p in ipairs(parts) do p.BackgroundColor3 = col end
	end
	return f, part, setColor
end

local ICONS = {}
local ctr = Vector2.new(0.5, 0.5)

ICONS.general = function(parent)
	local f, part, set = iconBase(parent)
	for _, p in ipairs({{1, 1}, {9, 1}, {1, 9}, {9, 9}}) do
		part({Position = UDim2.fromOffset(p[1], p[2]), Size = UDim2.fromOffset(6, 6)}, 2)
	end
	return {Frame = f, SetColor = set}
end

-- Ikon profil: kepala (lingkaran) + bahu (busur). Bahu dipotong oleh mask
-- supaya hanya bagian atas lingkaran yang terlihat.
ICONS.profil = function(parent)
	local f, part, set = iconBase(parent)
	part({Position = UDim2.fromOffset(5, 1), Size = UDim2.fromOffset(6, 6)}, 3)

	local mask = new("Frame", {
		Parent = f, BackgroundTransparency = 1, ClipsDescendants = true,
		Position = UDim2.fromOffset(2, 9), Size = UDim2.fromOffset(12, 6),
	})
	local shoulder = part({
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(12, 12),
	}, 6)
	shoulder.Parent = mask

	return {Frame = f, SetColor = set}
end

ICONS.combat = function(parent)
	local f, part, set = iconBase(parent)
	part({AnchorPoint = ctr, Position = UDim2.fromOffset(9, 7), Size = UDim2.fromOffset(2, 14), Rotation = 45}, 1)
	part({AnchorPoint = ctr, Position = UDim2.fromOffset(7, 9), Size = UDim2.fromOffset(8, 2), Rotation = 45}, 1)
	return {Frame = f, SetColor = set}
end

ICONS.mine = function(parent)
	local f, part, set = iconBase(parent)
	part({AnchorPoint = ctr, Position = UDim2.fromOffset(8, 9), Size = UDim2.fromOffset(2, 14), Rotation = 45}, 1)
	part({AnchorPoint = ctr, Position = UDim2.fromOffset(11, 6), Size = UDim2.fromOffset(10, 2), Rotation = 45}, 1)
	return {Frame = f, SetColor = set}
end

-- Ikon jual: koin bertumpuk (dua lingkaran) di atas alas.
ICONS.sell = function(parent)
	local f, part, set = iconBase(parent)
	part({Position = UDim2.fromOffset(2, 3), Size = UDim2.fromOffset(13, 5)}, 3)
	part({Position = UDim2.fromOffset(2, 9), Size = UDim2.fromOffset(13, 5)}, 3)
	return {Frame = f, SetColor = set}
end

ICONS.setting = function(parent)
	local f, part, set = iconBase(parent)
	local ys = {1, 6, 11}
	local xs = {9, 3, 10}
	for i = 1, 3 do
		part({Position = UDim2.fromOffset(1, ys[i] + 1), Size = UDim2.fromOffset(14, 2)}, 1)
		part({Position = UDim2.fromOffset(xs[i], ys[i]), Size = UDim2.fromOffset(4, 4)}, 2)
	end
	return {Frame = f, SetColor = set}
end


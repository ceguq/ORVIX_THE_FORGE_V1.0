-- ===== AKHIR LOGO ORVIX =====

local function monogram(parent, s)
	local f = new("Frame", {Parent = parent, BackgroundTransparency = 1, Size = UDim2.fromOffset(s, s)})
	local t = math.max(2, math.floor(s * 0.09))
	local d = math.floor(s * 0.5)
	local ring = new("Frame", {
		Parent = f, BackgroundTransparency = 1,
		Position = UDim2.fromOffset(math.floor(s * 0.02), math.floor(s * 0.25)),
		Size = UDim2.fromOffset(d, d),
	})
	corner(ring, d)
	stroke(ring, C.ink, t)
	local L = math.floor(s * 0.54)
	local cx, cy, off = s * 0.78, s * 0.5, s * 0.09
	for _, a in ipairs({{-1, -20}, {1, 20}}) do
		new("Frame", {
			Parent = f, AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = C.ink,
			Position = UDim2.fromOffset(math.floor(cx + a[1] * off), math.floor(cy)),
			Size = UDim2.fromOffset(t, L), Rotation = a[2],
		})
	end
	return f
end

local function brandMark(parent, s)
	local asset = getLogoAsset()
	if asset then
		return new("ImageLabel", {
			Parent = parent, BackgroundTransparency = 1, Image = asset,
			Size = UDim2.fromOffset(s, s), ScaleType = Enum.ScaleType.Fit,
		})
	end
	return monogram(parent, s)
end


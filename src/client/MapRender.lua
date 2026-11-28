-- MapRender: отрисовка карты (вид сверху) в Frame с координатами 0..100
-- Стиль: тёмные «крыши» между проходами, тени стен на полу, плитка, тематический декор.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Maps = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Maps"))

local MapRender = {}

local function rgb(t, mul)
	mul = mul or 1
	return Color3.fromRGB(math.clamp(t[1] * mul, 0, 255), math.clamp(t[2] * mul, 0, 255), math.clamp(t[3] * mul, 0, 255))
end

local function rect(parent, x1, y1, x2, y2, color, z, transparency)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color
	f.BackgroundTransparency = transparency or 0
	f.Position = UDim2.new(x1 / 100, 0, y1 / 100, 0)
	f.Size = UDim2.new((x2 - x1) / 100, 0, (y2 - y1) / 100, 0)
	f.ZIndex = z or 1
	f.Parent = parent
	return f
end

local function round(f, full)
	local c = Instance.new("UICorner")
	c.CornerRadius = full and UDim.new(1, 0) or UDim.new(0, 3)
	c.Parent = f
	return f
end

local function stroke(f, color, th, tr)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = th or 1
	s.Transparency = tr or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = f
	return s
end

local function gradient(f, a, b, rot)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(a, b)
	g.Rotation = rot or 90
	g.Parent = f
	return g
end

local WHITE = Color3.new(1, 1, 1)
local BOX = {
	wood = { 176, 128, 76 },
	metal = { 128, 138, 150 },
	orange = { 214, 112, 44 },
	blue = { 56, 108, 176 },
	cloth = { 196, 64, 60 },
	cloth2 = { 60, 140, 120 },
	stone = { 150, 140, 120 },
}

-- декор
local function drawProp(frame, p, z)
	local x1, y1, x2, y2 = p[1], p[2], p[3], p[4]
	local t = p.t
	if t == "water" then
		local col = p.c == "ice" and Color3.fromRGB(176, 220, 240) or Color3.fromRGB(52, 128, 168)
		local f = rect(frame, x1, y1, x2, y2, col, z)
		gradient(f, WHITE, Color3.fromRGB(190, 200, 210), 90)
		if p.c == "round" then
			round(f, true)
			stroke(f, Color3.fromRGB(120, 110, 96), 2)
		else
			-- блики на воде
			local w, h = x2 - x1, y2 - y1
			for i = 1, 3 do
				local yy = y1 + h * (i / 4)
				local xx = x1 + w * ((i * 0.27) % 0.7)
				rect(frame, xx, yy, math.min(x2, xx + w * 0.22), yy + 0.35, Color3.fromRGB(150, 210, 230), z + 1, 0.45)
			end
		end
	elseif t == "tree" then
		local f = round(rect(frame, x1, y1, x2, y2, Color3.fromRGB(46, 104, 52), z), true)
		gradient(f, WHITE, Color3.fromRGB(150, 150, 150), 45)
		local w = (x2 - x1) * 0.45
		round(rect(frame, x1 + w * 0.3, y1 + w * 0.3, x1 + w * 1.3, y1 + w * 1.3, Color3.fromRGB(84, 150, 76), z + 1, 0.2), true)
	elseif t == "plant" then
		round(rect(frame, x1, y1, x2, y2, Color3.fromRGB(70, 140, 70), z), true)
		round(rect(frame, x1 + 0.6, y1 + 0.6, x2 - 0.6, y2 - 0.6, Color3.fromRGB(110, 180, 90), z + 1), true)
	elseif t == "snow" then
		local f = round(rect(frame, x1, y1, x2, y2, Color3.fromRGB(236, 242, 248), z, 0.15), true)
		gradient(f, WHITE, Color3.fromRGB(200, 214, 228), 60)
	elseif t == "rock" then
		local col = p.c == "ice" and Color3.fromRGB(200, 228, 240) or Color3.fromRGB(110, 106, 100)
		local f = round(rect(frame, x1, y1, x2, y2, col, z), true)
		gradient(f, WHITE, Color3.fromRGB(150, 150, 150), 45)
	elseif t == "glow" then
		local col = p.c == "blue" and Color3.fromRGB(90, 170, 240) or (p.c == "gold" and Color3.fromRGB(240, 200, 90) or Color3.fromRGB(236, 104, 30))
		local f = rect(frame, x1, y1, x2, y2, col, z, p.under and 0 or 0.65)
		if p.under then
			gradient(f, Color3.fromRGB(255, 220, 120), Color3.fromRGB(200, 70, 20), 90)
			local w, h = x2 - x1, y2 - y1
			round(rect(frame, x1 + w * 0.2, y1 + h * 0.25, x2 - w * 0.2, y2 - h * 0.25, Color3.fromRGB(255, 200, 80), z + 1, 0.35), true)
		else
			round(f, true)
		end
	elseif t == "box" then
		local base = BOX[p.c or "wood"] or BOX.wood
		rect(frame, x1 + 0.4, y1 + 0.5, x2 + 0.4, y2 + 0.5, Color3.new(0, 0, 0), z, 0.65)
		local f = rect(frame, x1, y1, x2, y2, rgb(base), z + 1)
		gradient(f, WHITE, Color3.fromRGB(180, 180, 180), 45)
		stroke(f, rgb(base, 0.55), 1)
		local w, h = x2 - x1, y2 - y1
		rect(frame, x1 + w * 0.2, y1 + h * 0.2, x2 - w * 0.2, y2 - h * 0.2, rgb(base, 1.15), z + 2, 0.55)
	elseif t == "barrel" then
		rect(frame, x1 + 0.3, y1 + 0.4, x2 + 0.3, y2 + 0.4, Color3.new(0, 0, 0), z, 0.65)
		local f = round(rect(frame, x1, y1, x2, y2, Color3.fromRGB(70, 110, 150), z + 1), true)
		stroke(f, Color3.fromRGB(40, 60, 84), 1)
	elseif t == "pillar" then
		rect(frame, x1 + 0.5, y1 + 0.7, x2 + 0.5, y2 + 0.7, Color3.new(0, 0, 0), z, 0.55)
		local f = rect(frame, x1, y1, x2, y2, Color3.fromRGB(96, 92, 88), z + 1)
		gradient(f, WHITE, Color3.fromRGB(160, 160, 160), 45)
	elseif t == "lamp" then
		round(rect(frame, x1 - 1.5, y1 - 1.5, x2 + 1.5, y2 + 1.5, Color3.fromRGB(255, 220, 140), z, 0.8), true)
		round(rect(frame, x1, y1, x2, y2, Color3.fromRGB(255, 230, 160), z + 1), true)
	elseif t == "carpet" then
		local col = p.c == "blue" and Color3.fromRGB(60, 90, 160) or Color3.fromRGB(150, 50, 46)
		local f = rect(frame, x1, y1, x2, y2, col, z, 0.35)
		stroke(f, Color3.fromRGB(220, 180, 90), 1, 0.3)
	elseif t == "stairs" or t == "planks" or t == "rail" then
		local w, h = x2 - x1, y2 - y1
		local horizontal = w >= h -- длинная сторона
		local col = t == "planks" and (p.c == "metal" and Color3.fromRGB(120, 124, 130) or Color3.fromRGB(150, 116, 76)) or Color3.fromRGB(0, 0, 0)
		if t == "planks" then
			local f = rect(frame, x1, y1, x2, y2, col, z)
			stroke(f, Color3.new(0, 0, 0), 1, 0.6)
		end
		if t == "rail" then
			-- шпалы и рельсы
			local n = math.floor((horizontal and w or h) / 1.6)
			for i = 0, n do
				local a = (horizontal and x1 or y1) + i * 1.6
				if horizontal then
					rect(frame, a, y1, a + 0.6, y2, Color3.fromRGB(96, 76, 60), z)
				else
					rect(frame, x1, a, x2, a + 0.6, Color3.fromRGB(96, 76, 60), z)
				end
			end
			if horizontal then
				rect(frame, x1, y1 + h * 0.22, x2, y1 + h * 0.22 + 0.4, Color3.fromRGB(200, 204, 210), z + 1)
				rect(frame, x1, y2 - h * 0.22 - 0.4, x2, y2 - h * 0.22, Color3.fromRGB(200, 204, 210), z + 1)
			else
				rect(frame, x1 + w * 0.22, y1, x1 + w * 0.22 + 0.4, y2, Color3.fromRGB(200, 204, 210), z + 1)
				rect(frame, x2 - w * 0.22 - 0.4, y1, x2 - w * 0.22, y2, Color3.fromRGB(200, 204, 210), z + 1)
			end
		else
			-- ступени/доски поперёк длинной стороны
			local step = t == "stairs" and 1.2 or 1.4
			local len = horizontal and w or h
			local n = math.floor(len / step)
			for i = 1, n do
				local a = (horizontal and x1 or y1) + i * step
				if horizontal then
					rect(frame, a, y1, a + 0.25, y2, Color3.new(0, 0, 0), z + 1, 0.7)
				else
					rect(frame, x1, a, x2, a + 0.25, Color3.new(0, 0, 0), z + 1, 0.7)
				end
			end
		end
	end
end

-- заполнение пустот между проходами по теме карты
local function hash(s, i)
	local h = i * 7919
	for k = 1, #s do
		h = (h * 31 + string.byte(s, k)) % 1000003
	end
	return h
end

local function drawVoid(frame, m, z)
	local style = m.void or "roof"
	local cell = 10
	for gx = 0, 9 do
		for gy = 0, 9 do
			local h = hash(m.id, gx * 10 + gy)
			local x1, y1 = gx * cell, gy * cell
			if style == "roof" then
				local mul = 0.9 + (h % 25) / 100
				local f = rect(frame, x1 + 0.7, y1 + 0.7, x1 + cell - 0.7, y1 + cell - 0.7, rgb(m.wall, mul), z)
				if h % 3 == 0 then
					-- конёк крыши
					rect(frame, x1 + 0.7, y1 + cell / 2 - 0.2, x1 + cell - 0.7, y1 + cell / 2 + 0.2, rgb(m.wall, mul * 1.15), z + 1)
				elseif h % 3 == 1 then
					rect(frame, x1 + 2.5, y1 + 2.5, x1 + 4.5, y1 + 4.5, rgb(m.wall, mul * 0.8), z + 1)
				end
				f.BackgroundTransparency = 0.1
			elseif style == "sand" then
				local r = 3 + h % 4
				local cx, cy = x1 + 2 + (h % 6), y1 + 2 + (h % 5)
				round(rect(frame, cx, cy, cx + r * 1.6, cy + r, rgb(m.wall, 1.12), z, 0.35), true)
			elseif style == "jungle" then
				local r = 4 + h % 5
				local cx, cy = x1 + (h % 5), y1 + (h % 4)
				local f = round(rect(frame, cx, cy, cx + r, cy + r, Color3.fromRGB(38 + h % 20, 86 + h % 30, 44), z), true)
				gradient(f, WHITE, Color3.fromRGB(150, 150, 150), 45)
			elseif style == "snow" then
				local r = 3 + h % 5
				local cx, cy = x1 + 1 + (h % 6), y1 + 1 + (h % 5)
				round(rect(frame, cx, cy, cx + r * 1.4, cy + r, Color3.fromRGB(214, 226, 238), z, 0.25), true)
			end
		end
	end
end

-- opts: { labels = bool, labelSize = number, baseZ = number, siteSize = number, detail = bool }
function MapRender.draw(frame, mapId, opts)
	opts = opts or {}
	local z = opts.baseZ or 1
	local m = Maps.get(mapId)
	local detail = opts.detail ~= false
	frame.BackgroundColor3 = rgb(m.wall)
	frame.BackgroundTransparency = 0
	frame.ClipsDescendants = true
	-- фон: «крыши» с лёгким градиентом
	local bg = rect(frame, 0, 0, 100, 100, rgb(m.wall), z)
	gradient(bg, WHITE, Color3.fromRGB(170, 170, 170), 45)
	if detail then
		drawVoid(frame, m, z + 1)
	end
	-- декор под полом (вода, деревья, лава)
	for _, p in ipairs(m.props) do
		if p.under then
			drawProp(frame, p, z + 1)
		end
	end
	local floors = {}
	for _, r in ipairs(m.corridors) do
		floors[#floors + 1] = r
	end
	for _, r in ipairs(m.extras) do
		floors[#floors + 1] = r
	end
	for _, r in ipairs(m.rooms) do
		floors[#floors + 1] = r
	end
	-- контур стен (чуть шире пола) и тень стен на полу
	local edge = rgb(m.wall, 0.6)
	for _, r in ipairs(floors) do
		rect(frame, r.x1 - 0.5, r.y1 - 0.5, r.x2 + 0.5, r.y2 + 0.5, edge, z + 3)
	end
	local shade = rgb(m.floor, 0.68)
	for _, r in ipairs(floors) do
		rect(frame, r.x1, r.y1, r.x2, r.y2, r.kind == "in" and rgb(m.floorIn, 0.7) or shade, z + 4)
	end
	-- пол (сдвиг даёт тень от стен сверху и слева)
	local SH = 1.1
	local roomFrames = {}
	for _, r in ipairs(floors) do
		local col = r.kind == "in" and rgb(m.floorIn) or rgb(m.floor)
		if r.id == "TS" then
			col = col:Lerp(Color3.fromRGB(232, 150, 40), 0.16)
		elseif r.id == "CTS" then
			col = col:Lerp(Color3.fromRGB(70, 130, 220), 0.16)
		end
		local f = rect(frame, r.x1 + SH * 0.7, r.y1 + SH, r.x2, r.y2, col, z + 5)
		if r.label then
			roomFrames[#roomFrames + 1] = { f = f, r = r }
		end
	end
	-- плитка на открытых площадках
	if detail then
		local line = rgb(m.floor, 0.82)
		for _, rf in ipairs(roomFrames) do
			local r = rf.r
			if r.kind ~= "in" and not r.site and (r.x2 - r.x1) >= 10 then
				local x = math.ceil(r.x1 / 5) * 5
				while x < r.x2 - 1 do
					rect(frame, x, r.y1 + SH, x + 0.18, r.y2, line, z + 6, 0.55)
					x = x + 5
				end
				local y = math.ceil(r.y1 / 5) * 5
				while y < r.y2 - 1 do
					rect(frame, r.x1 + SH, y, r.x2, y + 0.18, line, z + 6, 0.55)
					y = y + 5
				end
			end
		end
	end
	-- пленты
	for _, r in ipairs(m.rooms) do
		if r.site then
			local inner = rect(frame, r.x1 + 1.6, r.y1 + 1.8, r.x2 - 1, r.y2 - 1, rgb(m.siteColor), z + 6, 0.8)
			stroke(inner, rgb(m.siteColor), 2, 0.15)
			local lbl = Instance.new("TextLabel")
			lbl.BackgroundTransparency = 1
			lbl.Size = UDim2.new(1, 0, 1, 0)
			lbl.Text = r.site
			lbl.Font = Enum.Font.GothamBlack
			lbl.TextScaled = true
			lbl.TextColor3 = rgb(m.siteColor)
			lbl.TextTransparency = 0.25
			lbl.ZIndex = z + 9
			lbl.Parent = inner
			local c = Instance.new("UITextSizeConstraint")
			c.MaxTextSize = opts.siteSize or 48
			c.Parent = lbl
		end
	end
	-- декор на полу
	if detail then
		for _, p in ipairs(m.props) do
			if not p.under then
				drawProp(frame, p, z + 7)
			end
		end
	end
	-- подписи зон
	if opts.labels then
		for _, rf in ipairs(roomFrames) do
			local r = rf.r
			if not r.site and r.label then
				local lbl = Instance.new("TextLabel")
				lbl.BackgroundTransparency = 1
				lbl.Size = UDim2.new(1, 0, 1, 0)
				lbl.Text = r.label
				lbl.Font = Enum.Font.GothamBold
				lbl.TextSize = opts.labelSize or 10
				lbl.TextColor3 = rgb(m.wall, 0.8)
				lbl.TextTransparency = 0.25
				lbl.TextWrapped = true
				lbl.ZIndex = z + 10
				lbl.Parent = rf.f
			end
		end
	end
	return m
end

function MapRender.node(mapId, id)
	local m = Maps.get(mapId)
	return m.nodes[id]
end

return MapRender

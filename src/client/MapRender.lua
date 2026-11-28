-- MapRender: отрисовка карты (вид сверху) по сетке 50×50 в Frame с координатами 0..100.
-- Стиль: светлый пол, приподнятые стены с тёмной гранью и тенью на полу, объёмные ящики,
-- настилы, лестницы, рельсы, вода и лёгкая текстура пола.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Maps = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Maps"))

local MapRender = {}

local N = 50
local U = 2 -- единиц карты в клетке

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

local function gradient(f, a, b, rot)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(a, b)
	g.Rotation = rot or 90
	g.Parent = f
	return g
end

local WHITE = Color3.new(1, 1, 1)
local WALK = { ["."] = true, [","] = true, a = true, b = true, t = true, c = true, ["="] = true, ["^"] = true, r = true }
local SOLID = { ["#"] = true, [" "] = true }

local function cellOf(m, gx, gy)
	if gx < 0 or gy < 0 or gx >= N or gy >= N then
		return "#"
	end
	return m.cell[gy * N + gx] or "#"
end

-- объединение клеток в прямоугольники: pred(gx, gy) -> ключ или nil
local function mergeRects(pred)
	local runs = {}
	for gy = 0, N - 1 do
		local gx = 0
		while gx < N do
			local k = pred(gx, gy)
			if k then
				local x2 = gx
				while x2 + 1 < N and pred(x2 + 1, gy) == k do
					x2 = x2 + 1
				end
				runs[#runs + 1] = { x1 = gx, x2 = x2, y1 = gy, y2 = gy, k = k }
				gx = x2 + 1
			else
				gx = gx + 1
			end
		end
	end
	-- склейка по вертикали одинаковых полос
	local open, out = {}, {}
	table.sort(runs, function(a, b)
		if a.y1 ~= b.y1 then
			return a.y1 < b.y1
		end
		return a.x1 < b.x1
	end)
	for _, r in ipairs(runs) do
		local key = r.x1 .. ":" .. r.x2 .. ":" .. tostring(r.k)
		local o = open[key]
		if o and o.y2 == r.y1 - 1 then
			o.y2 = r.y1
		else
			local nr = { x1 = r.x1, x2 = r.x2, y1 = r.y1, y2 = r.y1, k = r.k }
			open[key] = nr
			out[#out + 1] = nr
		end
	end
	return out
end

local function hash(a, b)
	return ((a * 73856093) % 1000003 + (b * 19349663) % 1000003) % 997
end

-- opts: { labels = bool, labelSize = number, baseZ = number, siteSize = number, detail = bool }
function MapRender.draw(frame, mapId, opts)
	opts = opts or {}
	local z = opts.baseZ or 1
	local m = Maps.get(mapId)
	local detail = opts.detail ~= false
	local floorC, inC, wallC, siteC = rgb(m.floor), rgb(m.floorIn), rgb(m.wall), rgb(m.siteColor)
	frame.BackgroundColor3 = wallC
	frame.BackgroundTransparency = 0
	frame.ClipsDescendants = true
	-- верх стен: лёгкий градиент
	local top = rect(frame, 0, 0, 100, 100, wallC, z)
	gradient(top, WHITE, Color3.fromRGB(196, 196, 196), 45)

	local FLOOR = {
		["."] = floorC,
		[","] = inC,
		a = floorC:Lerp(siteC, 0.18),
		b = floorC:Lerp(siteC, 0.18),
		t = floorC:Lerp(Color3.fromRGB(232, 150, 40), 0.14),
		c = floorC:Lerp(Color3.fromRGB(70, 130, 220), 0.14),
		["="] = Color3.fromRGB(150, 112, 74),
		["^"] = floorC:Lerp(Color3.new(0, 0, 0), 0.08),
		r = Color3.fromRGB(104, 98, 92),
		["~"] = Color3.fromRGB(58, 132, 170),
		L = Color3.fromRGB(236, 110, 30),
	}
	if mapId == "glacier" then
		FLOOR["~"] = Color3.fromRGB(150, 205, 232)
	end
	-- пол, вода, расплав
	for _, r in ipairs(mergeRects(function(gx, gy)
		local ch = cellOf(m, gx, gy)
		if FLOOR[ch] then
			return ch
		end
		return nil
	end)) do
		local f = rect(frame, r.x1 * U, r.y1 * U, (r.x2 + 1) * U, (r.y2 + 1) * U, FLOOR[r.k], z + 1)
		if r.k == "~" then
			gradient(f, WHITE, Color3.fromRGB(190, 200, 210), 90)
		elseif r.k == "L" then
			gradient(f, Color3.fromRGB(255, 230, 140), Color3.fromRGB(210, 80, 30), 90)
		end
	end
	if detail then
		-- текстура пола: редкие пятна
		local spot = rgb(m.floor, 0.9)
		for gy = 0, N - 1 do
			for gx = 0, N - 1 do
				local ch = cellOf(m, gx, gy)
				if (ch == "." or ch == "a" or ch == "b") and hash(gx, gy) % 11 == 0 then
					local h = hash(gy, gx)
					local w = 0.8 + (h % 3) * 0.4
					rect(frame, gx * U + (h % 5) * 0.2, gy * U + (h % 4) * 0.25, gx * U + (h % 5) * 0.2 + w, gy * U + (h % 4) * 0.25 + w * 0.6, spot, z + 2, 0.55)
				end
			end
		end
		-- блики на воде
		for _, r in ipairs(mergeRects(function(gx, gy)
			return cellOf(m, gx, gy) == "~" and (gy % 3 == 1) and "w" or nil
		end)) do
			if r.x2 - r.x1 >= 2 then
				rect(frame, r.x1 * U + 1, r.y1 * U + 0.8, r.x1 * U + 1 + (r.x2 - r.x1) * U * 0.4, r.y1 * U + 1.1, Color3.fromRGB(170, 220, 236), z + 2, 0.4)
			end
		end
	end
	-- тень от стен на полу (слева и сверху от проходов)
	local function isFloorish(ch)
		return WALK[ch] or ch == "~" or ch == "L"
	end
	for _, r in ipairs(mergeRects(function(gx, gy)
		return isFloorish(cellOf(m, gx, gy)) and SOLID[cellOf(m, gx, gy - 1)] and "s" or nil
	end)) do
		rect(frame, r.x1 * U, r.y1 * U, (r.x2 + 1) * U, r.y1 * U + 1.2, Color3.new(0, 0, 0), z + 3, 0.7)
	end
	for _, r in ipairs(mergeRects(function(gx, gy)
		return isFloorish(cellOf(m, gx, gy)) and SOLID[cellOf(m, gx - 1, gy)] and "s" or nil
	end)) do
		rect(frame, r.x1 * U, r.y1 * U, r.x1 * U + 0.9, (r.y2 + 1) * U, Color3.new(0, 0, 0), z + 3, 0.78)
	end
	-- грань стены (видна снизу у стены, над проходом)
	local face = rgb(m.wall, 0.62)
	for _, r in ipairs(mergeRects(function(gx, gy)
		return SOLID[cellOf(m, gx, gy)] and isFloorish(cellOf(m, gx, gy + 1)) and "f" or nil
	end)) do
		rect(frame, r.x1 * U, (r.y2 + 1) * U - 0.9, (r.x2 + 1) * U, (r.y2 + 1) * U, face, z + 4)
	end
	-- светлая кромка верха стен
	local rim = rgb(m.wall, 1.18)
	for _, r in ipairs(mergeRects(function(gx, gy)
		return SOLID[cellOf(m, gx, gy)] and isFloorish(cellOf(m, gx, gy - 1)) and "r" or nil
	end)) do
		rect(frame, r.x1 * U, r.y1 * U, (r.x2 + 1) * U, r.y1 * U + 0.35, rim, z + 4)
	end
	for _, r in ipairs(mergeRects(function(gx, gy)
		return SOLID[cellOf(m, gx, gy)] and isFloorish(cellOf(m, gx + 1, gy)) and "r" or nil
	end)) do
		rect(frame, (r.x2 + 1) * U - 0.35, r.y1 * U, (r.x2 + 1) * U, (r.y2 + 1) * U, rim, z + 4)
	end
	if detail then
		-- настилы, лестницы, рельсы
		for _, r in ipairs(mergeRects(function(gx, gy)
			local ch = cellOf(m, gx, gy)
			return (ch == "=" or ch == "^" or ch == "r") and ch or nil
		end)) do
			local x1, y1, x2, y2 = r.x1 * U, r.y1 * U, (r.x2 + 1) * U, (r.y2 + 1) * U
			local horizontal = (x2 - x1) >= (y2 - y1)
			if r.k == "r" then
				local len = horizontal and (x2 - x1) or (y2 - y1)
				for i = 0, math.floor(len / 1.6) do
					local a = (horizontal and x1 or y1) + i * 1.6
					if horizontal then
						rect(frame, a, y1 + 0.6, a + 0.55, y2 - 0.6, Color3.fromRGB(122, 96, 72), z + 5)
					else
						rect(frame, x1 + 0.6, a, x2 - 0.6, a + 0.55, Color3.fromRGB(122, 96, 72), z + 5)
					end
				end
				local h = horizontal and (y2 - y1) or (x2 - x1)
				for _, k in ipairs({ 0.3, 0.7 }) do
					if horizontal then
						rect(frame, x1, y1 + h * k - 0.2, x2, y1 + h * k + 0.2, Color3.fromRGB(206, 210, 216), z + 6)
					else
						rect(frame, x1 + h * k - 0.2, y1, x1 + h * k + 0.2, y2, Color3.fromRGB(206, 210, 216), z + 6)
					end
				end
			else
				-- доски/ступени поперёк прохода
				local step = r.k == "^" and 1.0 or 1.3
				local across = r.k == "=" and not horizontal or (r.k == "^" and horizontal)
				local len = across and (y2 - y1) or (x2 - x1)
				for i = 1, math.floor(len / step) do
					local a = (across and y1 or x1) + i * step
					if across then
						rect(frame, x1, a, x2, a + 0.22, Color3.new(0, 0, 0), z + 5, 0.72)
					else
						rect(frame, a, y1, a + 0.22, y2, Color3.new(0, 0, 0), z + 5, 0.72)
					end
				end
			end
		end
	end
	-- ящики и колонны (объёмные)
	for _, r in ipairs(mergeRects(function(gx, gy)
		local ch = cellOf(m, gx, gy)
		return (ch == "x" or ch == "o") and ch or nil
	end)) do
		local x1, y1, x2, y2 = r.x1 * U, r.y1 * U, (r.x2 + 1) * U, (r.y2 + 1) * U
		rect(frame, x1 + 0.5, y1 + 0.7, x2 + 0.5, y2 + 0.7, Color3.new(0, 0, 0), z + 6, 0.6)
		if r.k == "x" then
			local base = Color3.fromRGB(176, 132, 82)
			if mapId == "harbor" or mapId == "foundry" or mapId == "metro" then
				base = (r.x1 + r.y1) % 2 == 0 and Color3.fromRGB(206, 108, 44) or Color3.fromRGB(64, 112, 172)
			elseif mapId == "glacier" then
				base = Color3.fromRGB(120, 136, 152)
			elseif mapId == "temple" then
				base = Color3.fromRGB(150, 140, 118)
			end
			rect(frame, x1, y1 + (y2 - y1) * 0.72, x2, y2, base:Lerp(Color3.new(0, 0, 0), 0.35), z + 7)
			local topF = rect(frame, x1, y1, x2, y1 + (y2 - y1) * 0.72, base, z + 7)
			gradient(topF, WHITE, Color3.fromRGB(200, 200, 200), 45)
			rect(frame, x1 + 0.6, y1 + 0.5, x2 - 0.6, y1 + (y2 - y1) * 0.72 - 0.5, base:Lerp(WHITE, 0.15), z + 8, 0.5)
		else
			local col = rgb(m.wall, 0.9)
			rect(frame, x1, y1 + (y2 - y1) * 0.7, x2, y2, rgb(m.wall, 0.55), z + 7)
			local topF = rect(frame, x1, y1, x2, y1 + (y2 - y1) * 0.7, col, z + 7)
			gradient(topF, WHITE, Color3.fromRGB(190, 190, 190), 45)
		end
	end
	-- буквы плентов
	for _, r in ipairs(m.rooms) do
		if r.site then
			local lbl = Instance.new("TextLabel")
			lbl.BackgroundTransparency = 1
			lbl.Position = UDim2.new((r.x - 8) / 100, 0, (r.y - 8) / 100, 0)
			lbl.Size = UDim2.new(16 / 100, 0, 16 / 100, 0)
			lbl.Text = r.site
			lbl.Font = Enum.Font.GothamBlack
			lbl.TextScaled = true
			lbl.TextColor3 = siteC
			lbl.TextTransparency = 0.35
			lbl.ZIndex = z + 9
			lbl.Parent = frame
			local c = Instance.new("UITextSizeConstraint")
			c.MaxTextSize = opts.siteSize or 48
			c.Parent = lbl
		end
	end
	-- подписи зон
	if opts.labels then
		for _, r in ipairs(m.rooms) do
			if not r.site and r.label then
				local lbl = Instance.new("TextLabel")
				lbl.BackgroundTransparency = 1
				lbl.Position = UDim2.new((r.x - 9) / 100, 0, (r.y - 2) / 100, 0)
				lbl.Size = UDim2.new(18 / 100, 0, 4 / 100, 0)
				lbl.Text = r.label
				lbl.Font = Enum.Font.GothamBold
				lbl.TextSize = opts.labelSize or 10
				lbl.TextColor3 = rgb(m.floor, 0.45)
				lbl.TextTransparency = 0.3
				lbl.ZIndex = z + 10
				lbl.Parent = frame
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

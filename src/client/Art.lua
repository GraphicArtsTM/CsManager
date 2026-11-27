-- Art: флаги, эмблемы, лица, футболки, логотипы спонсоров, фон
local Art = {}

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local function fr(parent, x, y, w, h, color, z)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color
	f.Position = UDim2.new(x, 0, y, 0)
	f.Size = UDim2.new(w, 0, h, 0)
	if z then
		f.ZIndex = z
	end
	f.Parent = parent
	return f
end

local function corner(inst, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = r or UDim.new(0, 4)
	c.Parent = inst
	return inst
end

local function hashOf(s)
	s = tostring(s or "")
	local h = 5381
	for i = 1, #s do
		h = (h * 33 + string.byte(s, i)) % 2147483647
	end
	return h
end
Art.hash = hashOf

---------------------------------------------------------------------
-- Флаги (упрощённые, из полос и фигур)
---------------------------------------------------------------------
local W, R, B, Y, G, K = rgb(245, 245, 245), rgb(214, 40, 40), rgb(30, 70, 160), rgb(250, 205, 30), rgb(20, 140, 70), rgb(25, 25, 25)
local SKY = rgb(110, 175, 230)
local FLAGS = {
	DE = { "h", { K, R, Y } },
	FR = { "v", { B, W, R } },
	DK = { "cross", R, W },
	SE = { "cross", rgb(0, 95, 160), Y },
	NO = { "cross", R, W },
	FI = { "cross", W, B },
	PL = { "h", { W, R } },
	GB = { "cross", B, W, R },
	ES = { "h", { R, Y, Y, R } },
	PT = { "v", { G, G, R, R, R } },
	NL = { "h", { R, W, B } },
	CZ = { "h", { W, R }, canton = B },
	TR = { "dot", R, W },
	RU = { "h", { W, B, R } },
	UA = { "h", { B, Y } },
	KZ = { "dot", SKY, Y },
	BY = { "h", { R, R, G } },
	US = { "h", { R, W, R, W, R, W, R }, canton = B },
	CA = { "v", { R, W, W, R }, dot = R },
	MX = { "v", { G, W, R } },
	BR = { "diamond", G, Y, B },
	AR = { "h", { SKY, W, SKY } },
	CL = { "h", { W, R }, canton = B },
	CN = { "star", R, Y },
	MN = { "v", { R, B, R } },
	KR = { "dot", W, R },
	JP = { "dot", W, R },
	AU = { "star", B, W },
	NZ = { "star", B, R },
}

function Art.flag(parent, code, pos, w, h)
	w, h = w or 24, h or 16
	local holder = Instance.new("Frame")
	holder.Position = pos or UDim2.new()
	holder.Size = UDim2.new(0, w, 0, h)
	holder.BackgroundColor3 = rgb(80, 80, 90)
	holder.BorderSizePixel = 0
	holder.ClipsDescendants = true
	holder.Parent = parent
	corner(holder, UDim.new(0, 2))
	local def = FLAGS[code]
	if not def then
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.new(1, 0, 1, 0)
		t.Text = code or "?"
		t.TextSize = 9
		t.Font = Enum.Font.GothamBold
		t.TextColor3 = W
		t.Parent = holder
		return holder
	end
	local kind = def[1]
	if kind == "h" or kind == "v" then
		local cols = def[2]
		local n = #cols
		for i, c in ipairs(cols) do
			if kind == "h" then
				fr(holder, 0, (i - 1) / n, 1, 1 / n + 0.01, c)
			else
				fr(holder, (i - 1) / n, 0, 1 / n + 0.01, 1, c)
			end
		end
		if def.canton then
			fr(holder, 0, 0, 0.42, 0.55, def.canton)
		end
		if def.dot then
			local d = fr(holder, 0.4, 0.3, 0.2, 0.4, def.dot)
			corner(d, UDim.new(1, 0))
		end
	elseif kind == "cross" then
		holder.BackgroundColor3 = def[2]
		fr(holder, 0.3, 0, 0.14, 1, def[3])
		fr(holder, 0, 0.42, 1, 0.18, def[3])
		if def[4] then
			fr(holder, 0.33, 0, 0.08, 1, def[4])
			fr(holder, 0, 0.46, 1, 0.1, def[4])
		end
	elseif kind == "dot" then
		holder.BackgroundColor3 = def[2]
		local d = fr(holder, 0.32, 0.2, 0.36 * h / w * 1.5, 0.6, def[3])
		d.Position = UDim2.new(0.5, -h * 0.3, 0.2, 0)
		d.Size = UDim2.new(0, h * 0.6, 0.6, 0)
		corner(d, UDim.new(1, 0))
	elseif kind == "diamond" then
		holder.BackgroundColor3 = def[2]
		local d = fr(holder, 0, 0, 0, 0, def[3])
		d.AnchorPoint = Vector2.new(0.5, 0.5)
		d.Position = UDim2.new(0.5, 0, 0.5, 0)
		d.Size = UDim2.new(0, h * 0.7, 0, h * 0.7)
		d.Rotation = 45
		local c = fr(holder, 0, 0, 0, 0, def[4])
		c.AnchorPoint = Vector2.new(0.5, 0.5)
		c.Position = UDim2.new(0.5, 0, 0.5, 0)
		c.Size = UDim2.new(0, h * 0.4, 0, h * 0.4)
		corner(c, UDim.new(1, 0))
	elseif kind == "star" then
		holder.BackgroundColor3 = def[2]
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Position = UDim2.new(0, 1, 0, 0)
		t.Size = UDim2.new(0.5, 0, 0.7, 0)
		t.Text = "★"
		t.TextScaled = true
		t.TextColor3 = def[3]
		t.Font = Enum.Font.GothamBold
		t.Parent = holder
	end
	return holder
end

---------------------------------------------------------------------
-- Эмблема команды
---------------------------------------------------------------------
function Art.emblem(parent, team, pos, size)
	size = size or 28
	local col = team and team.color
	local c = col and Color3.fromRGB(col[1], col[2], col[3]) or rgb(110, 110, 120)
	local f = Instance.new("Frame")
	f.Position = pos or UDim2.new()
	f.Size = UDim2.new(0, size, 0, size)
	f.BackgroundColor3 = c
	f.BorderSizePixel = 0
	f.Parent = parent
	corner(f, UDim.new(0, math.floor(size * 0.28)))
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(c:Lerp(Color3.new(1, 1, 1), 0.25), c:Lerp(Color3.new(0, 0, 0), 0.35))
	g.Rotation = 90
	g.Parent = f
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.new(1, 0, 1, 0)
	t.Text = (team and team.emblem) or ((team and team.short) or "?"):sub(1, 3)
	t.TextSize = math.floor(size * ((team and team.emblem) and 0.62 or 0.36))
	t.Font = Enum.Font.GothamBold
	t.TextColor3 = Color3.new(1, 1, 1)
	t.Parent = f
	return f
end

---------------------------------------------------------------------
-- Лицо (аватар)
---------------------------------------------------------------------
Art.SKIN = { rgb(255, 224, 196), rgb(240, 200, 160), rgb(214, 166, 120), rgb(170, 120, 80), rgb(120, 80, 55), rgb(85, 58, 40) }
Art.HAIR = { rgb(240, 220, 160), rgb(170, 120, 70), rgb(95, 60, 35), rgb(45, 30, 20), rgb(20, 20, 22), rgb(170, 170, 175), rgb(200, 80, 40) }
Art.HAIR_STYLES = 6
Art.EYES_STYLES = 3
Art.NOSE_STYLES = 3
Art.MOUTH_STYLES = 3
Art.BEARD_STYLES = 4

function Art.paramsFromSeed(seed)
	local h = hashOf(seed)
	local function pick(n)
		local v = h % n
		h = math.floor(h / n) + 7919 * (v + 1)
		return v
	end
	return {
		skin = pick(#Art.SKIN) + 1,
		hair = pick(Art.HAIR_STYLES),
		hairColor = pick(#Art.HAIR) + 1,
		eyes = pick(Art.EYES_STYLES) + 1,
		nose = pick(Art.NOSE_STYLES) + 1,
		mouth = pick(Art.MOUTH_STYLES) + 1,
		beard = (pick(3) == 0) and (pick(Art.BEARD_STYLES - 1) + 1) or 0,
		shirt = pick(6),
	}
end

local SHIRTS = { rgb(45, 90, 160), rgb(160, 50, 50), rgb(40, 40, 45), rgb(220, 220, 225), rgb(50, 130, 80), rgb(200, 130, 40) }

-- params: таблица или строка-сид
function Art.avatar(parent, params, pos, size, bg)
	size = size or 48
	if type(params) ~= "table" then
		params = Art.paramsFromSeed(params)
	end
	local skin = Art.SKIN[math.clamp(params.skin or 2, 1, #Art.SKIN)]
	local hairC = Art.HAIR[math.clamp(params.hairColor or 3, 1, #Art.HAIR)]
	local f = Instance.new("Frame")
	f.Position = pos or UDim2.new()
	f.Size = UDim2.new(0, size, 0, size)
	f.BackgroundColor3 = bg or rgb(52, 62, 76)
	f.BorderSizePixel = 0
	f.ClipsDescendants = true
	f.Parent = parent
	corner(f, UDim.new(1, 0))
	-- плечи
	local sh = fr(f, 0.12, 0.78, 0.76, 0.4, SHIRTS[((params.shirt or 0) % #SHIRTS) + 1])
	corner(sh, UDim.new(0.4, 0))
	fr(f, 0.42, 0.7, 0.16, 0.12, skin:Lerp(Color3.new(0, 0, 0), 0.12))
	-- голова
	local head = fr(f, 0.27, 0.2, 0.46, 0.56, skin)
	corner(head, UDim.new(0.45, 0))
	-- уши
	local e1 = fr(f, 0.23, 0.43, 0.08, 0.12, skin:Lerp(Color3.new(0, 0, 0), 0.08))
	corner(e1, UDim.new(1, 0))
	local e2 = fr(f, 0.69, 0.43, 0.08, 0.12, skin:Lerp(Color3.new(0, 0, 0), 0.08))
	corner(e2, UDim.new(1, 0))
	-- волосы
	local hs = params.hair or 1
	if hs == 1 then
		local h1 = fr(f, 0.25, 0.14, 0.5, 0.18, hairC)
		corner(h1, UDim.new(0.5, 0))
	elseif hs == 2 then
		local h1 = fr(f, 0.22, 0.13, 0.56, 0.2, hairC)
		corner(h1, UDim.new(0.5, 0))
		fr(f, 0.22, 0.25, 0.08, 0.38, hairC)
		fr(f, 0.7, 0.25, 0.08, 0.38, hairC)
	elseif hs == 3 then
		local h1 = fr(f, 0.43, 0.08, 0.14, 0.2, hairC)
		corner(h1, UDim.new(0.5, 0))
	elseif hs == 4 then
		for i = 0, 4 do
			local b = fr(f, 0.22 + i * 0.1, 0.11 + (i % 2) * 0.03, 0.14, 0.14, hairC)
			corner(b, UDim.new(1, 0))
		end
	elseif hs == 5 then
		local h1 = fr(f, 0.27, 0.18, 0.46, 0.08, hairC)
		corner(h1, UDim.new(0.5, 0))
		h1.BackgroundTransparency = 0.35
	end
	-- глаза
	local es = params.eyes or 1
	local ew = es == 2 and 0.08 or 0.06
	local eh = es == 3 and 0.035 or 0.06
	local eye1 = fr(f, 0.36, 0.42, ew, eh, rgb(30, 30, 35))
	corner(eye1, UDim.new(1, 0))
	local eye2 = fr(f, 0.64 - ew, 0.42, ew, eh, rgb(30, 30, 35))
	corner(eye2, UDim.new(1, 0))
	-- брови
	fr(f, 0.34, 0.37, 0.11, 0.025, hairC:Lerp(Color3.new(0, 0, 0), 0.3))
	fr(f, 0.55, 0.37, 0.11, 0.025, hairC:Lerp(Color3.new(0, 0, 0), 0.3))
	-- нос
	local ns = params.nose or 1
	local nose = fr(f, 0.47, 0.47, ns == 2 and 0.08 or 0.06, ns == 3 and 0.12 or 0.09, skin:Lerp(Color3.new(0, 0, 0), 0.15))
	corner(nose, UDim.new(0.5, 0))
	-- борода
	local bs = params.beard or 0
	if bs == 1 then
		local b = fr(f, 0.29, 0.56, 0.42, 0.2, hairC)
		b.BackgroundTransparency = 0.65
		corner(b, UDim.new(0.45, 0))
	elseif bs == 2 then
		local b = fr(f, 0.27, 0.54, 0.46, 0.24, hairC)
		corner(b, UDim.new(0.45, 0))
	elseif bs == 3 then
		local b = fr(f, 0.43, 0.64, 0.14, 0.12, hairC)
		corner(b, UDim.new(0.4, 0))
	end
	-- рот
	local ms = params.mouth or 1
	local mouth = fr(f, ms == 2 and 0.42 or 0.44, 0.62, ms == 2 and 0.16 or 0.12, ms == 3 and 0.04 or 0.025, rgb(130, 50, 50))
	corner(mouth, UDim.new(1, 0))
	return f
end

---------------------------------------------------------------------
-- Футболка
---------------------------------------------------------------------
function Art.shirt(parent, color, pos, size, frontText, emblem)
	size = size or 120
	local c = color and Color3.fromRGB(color[1], color[2], color[3]) or rgb(200, 200, 210)
	local holder = Instance.new("Frame")
	holder.Position = pos or UDim2.new()
	holder.Size = UDim2.new(0, size, 0, size)
	holder.BackgroundTransparency = 1
	holder.Parent = parent
	local s1 = fr(holder, 0.02, 0.12, 0.34, 0.24, c:Lerp(Color3.new(0, 0, 0), 0.08))
	s1.Rotation = -28
	corner(s1, UDim.new(0, 6))
	local s2 = fr(holder, 0.64, 0.12, 0.34, 0.24, c:Lerp(Color3.new(0, 0, 0), 0.08))
	s2.Rotation = 28
	corner(s2, UDim.new(0, 6))
	local body = fr(holder, 0.22, 0.08, 0.56, 0.86, c)
	corner(body, UDim.new(0, 8))
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(c:Lerp(Color3.new(1, 1, 1), 0.15), c:Lerp(Color3.new(0, 0, 0), 0.15))
	g.Rotation = 90
	g.Parent = body
	local collar = fr(holder, 0.4, 0.05, 0.2, 0.08, c:Lerp(Color3.new(0, 0, 0), 0.3))
	corner(collar, UDim.new(1, 0))
	if emblem then
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Position = UDim2.new(0.55, 0, 0.2, 0)
		t.Size = UDim2.new(0.18, 0, 0.16, 0)
		t.Text = emblem
		t.TextScaled = true
		t.ZIndex = 3
		t.Parent = holder
	end
	if frontText then
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Position = UDim2.new(0.24, 0, 0.42, 0)
		t.Size = UDim2.new(0.52, 0, 0.14, 0)
		t.Text = frontText
		t.TextScaled = true
		t.Font = Enum.Font.GothamBold
		t.TextColor3 = (c.R + c.G + c.B > 1.8) and rgb(30, 30, 35) or Color3.new(1, 1, 1)
		t.ZIndex = 3
		t.Parent = holder
	end
	return holder
end

---------------------------------------------------------------------
-- Логотип спонсора
---------------------------------------------------------------------
local LOGO_ICONS = {
	Coffee = "☕", Energy = "⚡", Bank = "🏦", Chairs = "🪑", Mouse = "🖱️", Noodles = "🍜", Cola = "🥤", Motors = "🏎️",
	Labs = "🧪", Hosting = "🖥️", Shed = "🏺", Barbers = "💈", Gear = "⚙️", Peripherals = "🎧", Airlines = "✈️",
}
local LOGO_BG = { rgb(250, 236, 226), rgb(34, 30, 40), rgb(24, 110, 70), rgb(245, 245, 240), rgb(30, 60, 120), rgb(200, 60, 60), rgb(255, 205, 60) }

function Art.logo(parent, name, pos, size)
	size = size or 120
	local h = hashOf(name)
	local bg = LOGO_BG[(h % #LOGO_BG) + 1]
	local dark = (bg.R + bg.G + bg.B) < 1.5
	local f = Instance.new("Frame")
	f.Position = pos or UDim2.new()
	f.Size = UDim2.new(0, size, 0, size)
	f.BackgroundColor3 = bg
	f.BorderSizePixel = 0
	f.Parent = parent
	corner(f, UDim.new(0, 4))
	local icon = "★"
	for w in string.gmatch(name or "", "%S+") do
		if LOGO_ICONS[w] then
			icon = LOGO_ICONS[w]
		end
	end
	local ring = fr(f, 0.3, 0.14, 0.4, 0.4, dark and rgb(255, 255, 255) or rgb(30, 30, 35))
	ring.BackgroundTransparency = 0.88
	corner(ring, UDim.new(1, 0))
	local i = Instance.new("TextLabel")
	i.BackgroundTransparency = 1
	i.Position = UDim2.new(0.3, 0, 0.14, 0)
	i.Size = UDim2.new(0.4, 0, 0.4, 0)
	i.Text = icon
	i.TextScaled = true
	i.Parent = f
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Position = UDim2.new(0.06, 0, 0.6, 0)
	t.Size = UDim2.new(0.88, 0, 0.22, 0)
	t.Text = name or ""
	t.TextScaled = true
	t.Font = ((h % 3) == 0) and Enum.Font.Garamond or (((h % 3) == 1) and Enum.Font.GothamBlack or Enum.Font.Arcade)
	t.TextColor3 = dark and rgb(245, 245, 245) or rgb(40, 35, 35)
	t.Parent = f
	return f
end

---------------------------------------------------------------------
-- Значок региона
---------------------------------------------------------------------
local REGION_COL = { EU = rgb(46, 104, 170), CIS = rgb(150, 60, 160), NA = rgb(196, 58, 52), SA = rgb(40, 150, 90), AS = rgb(222, 150, 36), OC = rgb(40, 160, 170) }
function Art.region(parent, code, pos)
	local f = Instance.new("Frame")
	f.Position = pos or UDim2.new()
	f.Size = UDim2.new(0, 30, 0, 16)
	f.BackgroundColor3 = REGION_COL[code] or rgb(100, 100, 110)
	f.BorderSizePixel = 0
	f.Parent = parent
	corner(f, UDim.new(0, 3))
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.new(1, 0, 1, 0)
	t.Text = code or "?"
	t.TextSize = 9
	t.Font = Enum.Font.GothamBold
	t.TextColor3 = Color3.new(1, 1, 1)
	t.Parent = f
	return f
end

---------------------------------------------------------------------
-- Значок оценки (A..F, ?)
---------------------------------------------------------------------
local GRADE_COL = { A = rgb(46, 160, 80), B = rgb(120, 170, 60), C = rgb(222, 170, 36), D = rgb(222, 118, 36), F = rgb(196, 58, 52) }
function Art.grade(parent, g, pos, size)
	size = size or 34
	local f = Instance.new("Frame")
	f.Position = pos or UDim2.new()
	f.Size = UDim2.new(0, size, 0, size)
	f.BackgroundTransparency = 1
	f.Parent = parent
	local st = Instance.new("UIStroke")
	st.Color = GRADE_COL[g] or rgb(120, 130, 145)
	st.Thickness = 2
	st.Parent = f
	corner(f, UDim.new(1, 0))
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.new(1, 0, 1, 0)
	t.Text = g or "?"
	t.TextSize = math.floor(size * 0.5)
	t.Font = Enum.Font.GothamBold
	t.TextColor3 = GRADE_COL[g] or rgb(150, 160, 175)
	t.Parent = f
	return f
end

return Art

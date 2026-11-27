-- Maps: 7 оригинальных карт (координаты 0..100, вид сверху)
-- Т-спавн внизу, КТ-спавн вверху. Коридоры — L-образные (hv: сначала по X, потом по Y; vh — наоборот).
local Maps = {}

local CORRIDOR = 7

local DEFS = {
	{
		id = "harbor",
		name = "Гавань",
		floor = { 196, 202, 208 },
		wall = { 72, 80, 92 },
		siteColor = { 232, 120, 110 },
		nodes = {
			TS = { 50, 90, 24, 10, "Т-спавн" },
			CTS = { 52, 10, 22, 10, "КТ-спавн" },
			A = { 16, 24, 22, 18, "Плент A", site = "A" },
			B = { 84, 26, 20, 18, "Плент B", site = "B" },
			AApp = { 14, 60, 10, 12, "A Длинный" },
			BApp = { 86, 60, 10, 12, "B Тоннель" },
			TL = { 26, 84, 8, 8, "Т-проход" },
			TR = { 76, 84, 8, 8, "Т-ангар" },
			MidT = { 50, 66, 10, 10, "Низ мида" },
			MidCT = { 50, 38, 12, 10, "Верх мида" },
			AShort = { 32, 40, 8, 8, "Шорт A" },
			BWin = { 68, 44, 8, 8, "Окно B" },
			ACon = { 36, 18, 8, 8, "КТ к A" },
			BCon = { 68, 16, 8, 8, "КТ к B" },
		},
		edges = {
			{ "TS", "TL", "hv" }, { "TL", "AApp", "hv" }, { "AApp", "A", "vh" },
			{ "TS", "TR", "hv" }, { "TR", "BApp", "hv" }, { "BApp", "B", "vh" },
			{ "TS", "MidT", "vh" }, { "MidT", "MidCT", "vh" }, { "MidCT", "CTS", "vh" },
			{ "MidCT", "AShort", "hv" }, { "AShort", "A", "vh" },
			{ "MidCT", "BWin", "hv" }, { "BWin", "B", "vh" },
			{ "CTS", "ACon", "hv" }, { "ACon", "A", "hv" },
			{ "CTS", "BCon", "hv" }, { "BCon", "B", "hv" },
		},
		def = { AAnchor = "A", ARotator = "AShort", Mid = "MidCT", BRotator = "BWin", BAnchor = "B" },
	},
	{
		id = "oasis",
		name = "Оазис",
		floor = { 234, 214, 180 },
		wall = { 152, 122, 92 },
		siteColor = { 230, 110, 90 },
		nodes = {
			TS = { 50, 88, 26, 10, "Т-спавн" },
			CTS = { 46, 12, 20, 10, "КТ-спавн" },
			B = { 16, 30, 20, 18, "Плент B", site = "B" },
			A = { 80, 22, 22, 16, "Плент A", site = "A" },
			BApp = { 18, 66, 10, 10, "B Аллея" },
			AApp = { 84, 58, 10, 12, "A Длинный" },
			TL = { 30, 80, 8, 8, "Рынок" },
			TR = { 70, 80, 8, 8, "Колодец" },
			MidT = { 50, 64, 12, 8, "Арка" },
			MidCT = { 52, 38, 12, 10, "Двор" },
			BCon = { 30, 22, 8, 8, "Подход B" },
			ACon = { 64, 14, 8, 8, "КТ к A" },
			Cat = { 70, 40, 8, 8, "Карниз" },
		},
		edges = {
			{ "TS", "TL", "hv" }, { "TL", "BApp", "hv" }, { "BApp", "B", "vh" },
			{ "TS", "TR", "hv" }, { "TR", "AApp", "hv" }, { "AApp", "A", "vh" },
			{ "TS", "MidT", "vh" }, { "MidT", "MidCT", "vh" }, { "MidCT", "CTS", "vh" },
			{ "MidCT", "Cat", "hv" }, { "Cat", "A", "vh" },
			{ "MidCT", "BCon", "hv" },
			{ "CTS", "BCon", "hv" }, { "BCon", "B", "hv" },
			{ "CTS", "ACon", "hv" }, { "ACon", "A", "hv" },
		},
		def = { AAnchor = "A", ARotator = "Cat", Mid = "MidCT", BRotator = "BCon", BAnchor = "B" },
	},
	{
		id = "citadel",
		name = "Цитадель",
		floor = { 206, 192, 172 },
		wall = { 96, 82, 72 },
		siteColor = { 220, 100, 90 },
		nodes = {
			TS = { 50, 90, 24, 10, "Т-спавн" },
			CTS = { 50, 10, 24, 10, "КТ-спавн" },
			A = { 20, 30, 22, 18, "Плент A", site = "A" },
			B = { 78, 34, 22, 16, "Плент B", site = "B" },
			AApp = { 16, 64, 10, 12, "Ворота A" },
			BApp = { 80, 68, 12, 10, "Банк" },
			TL = { 30, 86, 8, 8, "Конюшни" },
			TR = { 72, 84, 8, 8, "Лавка" },
			MidT = { 46, 66, 10, 8, "Нижний двор" },
			MidCT = { 54, 46, 12, 12, "Колокольня" },
			Arch = { 36, 48, 8, 8, "Арка A" },
			ACon = { 34, 16, 8, 8, "КТ к A" },
			BCon = { 70, 16, 8, 8, "КТ к B" },
		},
		edges = {
			{ "TS", "TL", "hv" }, { "TL", "AApp", "hv" }, { "AApp", "A", "vh" },
			{ "TS", "TR", "hv" }, { "TR", "BApp", "hv" }, { "BApp", "B", "vh" },
			{ "TS", "MidT", "hv" }, { "MidT", "MidCT", "hv" }, { "MidCT", "CTS", "hv" },
			{ "MidCT", "Arch", "hv" }, { "Arch", "A", "vh" },
			{ "MidCT", "B", "hv" },
			{ "CTS", "ACon", "hv" }, { "ACon", "A", "hv" },
			{ "CTS", "BCon", "hv" }, { "BCon", "B", "hv" },
		},
		def = { AAnchor = "A", ARotator = "Arch", Mid = "MidCT", BRotator = "BCon", BAnchor = "B" },
	},
	{
		id = "foundry",
		name = "Литейная",
		floor = { 182, 174, 164 },
		wall = { 62, 58, 58 },
		siteColor = { 235, 130, 60 },
		nodes = {
			TS = { 50, 88, 22, 10, "Т-спавн" },
			CTS = { 50, 12, 22, 10, "КТ-спавн" },
			A = { 22, 24, 20, 16, "Плент A", site = "A" },
			B = { 78, 22, 20, 16, "Плент B", site = "B" },
			AApp = { 12, 56, 10, 14, "Склад" },
			BApp = { 88, 56, 10, 14, "Цех" },
			TL = { 30, 80, 8, 8, "Погрузка" },
			TR = { 70, 80, 8, 8, "Котельная" },
			MidT = { 50, 70, 10, 8, "Конвейер" },
			MidCT = { 50, 44, 14, 10, "Печь" },
			AShort = { 34, 40, 8, 8, "Мостик A" },
			BShort = { 66, 40, 8, 8, "Мостик B" },
			ACon = { 36, 12, 6, 6, "КТ к A" },
			BCon = { 64, 12, 6, 6, "КТ к B" },
		},
		edges = {
			{ "TS", "TL", "hv" }, { "TL", "AApp", "hv" }, { "AApp", "A", "vh" },
			{ "TS", "TR", "hv" }, { "TR", "BApp", "hv" }, { "BApp", "B", "vh" },
			{ "TS", "MidT", "vh" }, { "MidT", "MidCT", "vh" }, { "MidCT", "CTS", "vh" },
			{ "TL", "MidT", "hv" },
			{ "MidCT", "AShort", "hv" }, { "AShort", "A", "vh" },
			{ "MidCT", "BShort", "hv" }, { "BShort", "B", "vh" },
			{ "CTS", "ACon", "hv" }, { "ACon", "A", "hv" },
			{ "CTS", "BCon", "hv" }, { "BCon", "B", "hv" },
		},
		def = { AAnchor = "A", ARotator = "AShort", Mid = "MidCT", BRotator = "BShort", BAnchor = "B" },
	},
	{
		id = "glacier",
		name = "Ледник",
		floor = { 226, 236, 244 },
		wall = { 108, 128, 150 },
		siteColor = { 90, 150, 230 },
		nodes = {
			TS = { 40, 90, 22, 10, "Т-спавн" },
			CTS = { 60, 10, 22, 10, "КТ-спавн" },
			A = { 18, 40, 20, 18, "Плент A", site = "A" },
			B = { 80, 22, 22, 16, "Плент B", site = "B" },
			AApp = { 16, 72, 10, 10, "Пещера" },
			BApp = { 84, 62, 10, 12, "Трубы" },
			TL = { 24, 86, 8, 6, "Сугроб" },
			TR = { 66, 82, 8, 8, "Ангар" },
			MidT = { 44, 66, 10, 8, "Расщелина" },
			MidCT = { 54, 40, 12, 10, "Станция" },
			ACon = { 34, 26, 8, 8, "Лестница" },
			BCon = { 70, 14, 8, 8, "КТ к B" },
		},
		edges = {
			{ "TS", "TL", "hv" }, { "TL", "AApp", "vh" }, { "AApp", "A", "vh" },
			{ "TS", "TR", "hv" }, { "TR", "BApp", "hv" }, { "BApp", "B", "vh" },
			{ "TS", "MidT", "hv" }, { "MidT", "MidCT", "hv" }, { "MidCT", "CTS", "hv" },
			{ "MidCT", "ACon", "hv" }, { "ACon", "A", "hv" },
			{ "CTS", "ACon", "hv" },
			{ "CTS", "BCon", "hv" }, { "BCon", "B", "hv" },
			{ "MidCT", "B", "hv" },
		},
		def = { AAnchor = "A", ARotator = "ACon", Mid = "MidCT", BRotator = "BCon", BAnchor = "B" },
	},
	{
		id = "metro",
		name = "Метро",
		floor = { 190, 196, 182 },
		wall = { 56, 66, 62 },
		siteColor = { 230, 200, 70 },
		nodes = {
			TS = { 50, 90, 26, 8, "Т-спавн" },
			CTS = { 50, 10, 26, 8, "КТ-спавн" },
			A = { 16, 26, 20, 20, "Плент A", site = "A" },
			B = { 84, 28, 20, 20, "Плент B", site = "B" },
			AApp = { 14, 62, 10, 10, "Платформа A" },
			BApp = { 86, 64, 10, 10, "Платформа B" },
			TL = { 28, 84, 8, 8, "Депо" },
			TR = { 72, 84, 8, 8, "Касса" },
			MidT = { 50, 70, 8, 8, "Турникеты" },
			MidCT = { 50, 46, 12, 8, "Вестибюль" },
			ALink = { 30, 48, 8, 8, "Переход A" },
			BLink = { 70, 48, 8, 8, "Переход B" },
			ACon = { 32, 12, 8, 8, "КТ к A" },
			BCon = { 68, 12, 8, 8, "КТ к B" },
		},
		edges = {
			{ "TS", "TL", "hv" }, { "TL", "AApp", "hv" }, { "AApp", "A", "vh" },
			{ "TS", "TR", "hv" }, { "TR", "BApp", "hv" }, { "BApp", "B", "vh" },
			{ "TS", "MidT", "vh" }, { "MidT", "MidCT", "vh" }, { "MidCT", "CTS", "vh" },
			{ "MidCT", "ALink", "hv" }, { "ALink", "A", "vh" },
			{ "MidCT", "BLink", "hv" }, { "BLink", "B", "vh" },
			{ "AApp", "ALink", "vh" },
			{ "CTS", "ACon", "hv" }, { "ACon", "A", "hv" },
			{ "CTS", "BCon", "hv" }, { "BCon", "B", "hv" },
		},
		def = { AAnchor = "A", ARotator = "ALink", Mid = "MidCT", BRotator = "BLink", BAnchor = "B" },
	},
	{
		id = "temple",
		name = "Храм",
		floor = { 200, 210, 172 },
		wall = { 72, 96, 62 },
		siteColor = { 220, 90, 80 },
		nodes = {
			TS = { 54, 90, 22, 10, "Т-спавн" },
			CTS = { 46, 10, 22, 10, "КТ-спавн" },
			A = { 20, 22, 22, 16, "Плент A", site = "A" },
			B = { 80, 36, 20, 20, "Плент B", site = "B" },
			AApp = { 20, 62, 12, 10, "Руины" },
			BApp = { 78, 70, 12, 8, "Мост" },
			TL = { 34, 84, 8, 8, "Джунгли" },
			TR = { 74, 86, 6, 6, "Водопад" },
			MidT = { 52, 64, 10, 10, "Алтарь" },
			MidCT = { 50, 36, 10, 10, "Святилище" },
			ACon = { 36, 20, 8, 8, "Галерея A" },
			BCon = { 66, 22, 8, 8, "Галерея B" },
		},
		edges = {
			{ "TS", "TL", "hv" }, { "TL", "AApp", "hv" }, { "AApp", "A", "vh" },
			{ "TS", "TR", "hv" }, { "TR", "BApp", "hv" }, { "BApp", "B", "vh" },
			{ "TS", "MidT", "hv" }, { "MidT", "MidCT", "hv" }, { "MidCT", "CTS", "hv" },
			{ "MidCT", "ACon", "hv" }, { "ACon", "A", "hv" },
			{ "CTS", "ACon", "hv" },
			{ "MidCT", "BCon", "hv" }, { "BCon", "B", "hv" },
			{ "CTS", "BCon", "hv" },
		},
		def = { AAnchor = "A", ARotator = "ACon", Mid = "MidCT", BRotator = "BCon", BAnchor = "B" },
	},
}

Maps.LIST = {}
Maps.BY_ID = {}
Maps.IDS = {}

-- точки L-коридора между двумя узлами
local function cornerPoints(a, b, mode)
	if a.x == b.x or a.y == b.y then
		return {}
	end
	if mode == "vh" then
		return { { a.x, b.y } }
	end
	return { { b.x, a.y } }
end

local function rectFromSegment(x1, y1, x2, y2, w)
	local h = w / 2
	return {
		x1 = math.min(x1, x2) - h,
		y1 = math.min(y1, y2) - h,
		x2 = math.max(x1, x2) + h,
		y2 = math.max(y1, y2) + h,
	}
end

local function build(def)
	local m = {
		id = def.id,
		name = def.name,
		floor = def.floor,
		wall = def.wall,
		siteColor = def.siteColor,
		def = def.def,
		nodes = {},
		nodeList = {},
		adj = {},
		edgeCorners = {},
		rects = {},
		rooms = {},
		corridors = {},
	}
	for id, n in pairs(def.nodes) do
		local node = { id = id, x = n[1], y = n[2], w = n[3], h = n[4], label = n[5], site = n.site }
		m.nodes[id] = node
		m.nodeList[#m.nodeList + 1] = node
		m.adj[id] = {}
		local r = { x1 = node.x - node.w / 2, y1 = node.y - node.h / 2, x2 = node.x + node.w / 2, y2 = node.y + node.h / 2, site = node.site }
		m.rects[#m.rects + 1] = r
		m.rooms[#m.rooms + 1] = { x1 = r.x1, y1 = r.y1, x2 = r.x2, y2 = r.y2, site = node.site, label = node.label, id = id }
	end
	table.sort(m.nodeList, function(a, b)
		return a.id < b.id
	end)
	for _, e in ipairs(def.edges) do
		local a, b = m.nodes[e[1]], m.nodes[e[2]]
		assert(a and b, "bad edge on map " .. def.id .. ": " .. tostring(e[1]) .. "-" .. tostring(e[2]))
		local corners = cornerPoints(a, b, e[3])
		local pts = { { a.x, a.y } }
		for _, c in ipairs(corners) do
			pts[#pts + 1] = c
		end
		pts[#pts + 1] = { b.x, b.y }
		local len = 0
		for i = 1, #pts - 1 do
			local p, q = pts[i], pts[i + 1]
			len = len + math.abs(q[1] - p[1]) + math.abs(q[2] - p[2])
			local r = rectFromSegment(p[1], p[2], q[1], q[2], CORRIDOR)
			m.rects[#m.rects + 1] = r
			m.corridors[#m.corridors + 1] = r
		end
		m.adj[a.id][#m.adj[a.id] + 1] = { to = b.id, len = len }
		m.adj[b.id][#m.adj[b.id] + 1] = { to = a.id, len = len }
		m.edgeCorners[a.id .. ">" .. b.id] = corners
		local rev = {}
		for i = #corners, 1, -1 do
			rev[#rev + 1] = corners[i]
		end
		m.edgeCorners[b.id .. ">" .. a.id] = rev
	end
	m.distCache = {}
	-- сетка пола 1x1 для быстрых проверок
	local grid = {}
	for gx = 0, 100 do
		for gy = 0, 100 do
			local cx, cy = gx + 0.5, gy + 0.5
			for _, r in ipairs(m.rects) do
				if cx >= r.x1 and cx <= r.x2 and cy >= r.y1 and cy <= r.y2 then
					grid[gx * 101 + gy] = true
					break
				end
			end
		end
	end
	m.grid = grid
	return m
end

for _, d in ipairs(DEFS) do
	local m = build(d)
	Maps.LIST[#Maps.LIST + 1] = m
	Maps.BY_ID[m.id] = m
	Maps.IDS[#Maps.IDS + 1] = m.id
end

function Maps.get(id)
	return Maps.BY_ID[id]
end

function Maps.name(id)
	local m = Maps.BY_ID[id]
	return m and m.name or tostring(id)
end

-- точка на полу?
function Maps.onFloor(m, x, y)
	if x < 0 or y < 0 or x > 100 or y > 100 then
		return false
	end
	return m.grid[math.floor(x) * 101 + math.floor(y)] == true
end

-- прямая видимость между точками (сэмплирование по отрезку)
function Maps.lineOfSight(m, x1, y1, x2, y2)
	local dx, dy = x2 - x1, y2 - y1
	local d = math.sqrt(dx * dx + dy * dy)
	local steps = math.max(1, math.floor(d / 1.2))
	for i = 1, steps - 1 do
		local t = i / steps
		if not Maps.onFloor(m, x1 + dx * t, y1 + dy * t) then
			return false
		end
	end
	return true
end

-- ближайший узел
function Maps.nearestNode(m, x, y)
	local best, bd = nil, math.huge
	for _, n in ipairs(m.nodeList) do
		local dx, dy = n.x - x, n.y - y
		local d = dx * dx + dy * dy
		if d < bd then
			bd = d
			best = n
		end
	end
	return best
end

-- зона точки: "A", "B" или nil
function Maps.zoneAt(m, x, y)
	for _, r in ipairs(m.rooms) do
		if r.site and x >= r.x1 - 6 and x <= r.x2 + 6 and y >= r.y1 - 6 and y <= r.y2 + 6 then
			return r.site
		end
	end
	return nil
end

-- Дейкстра: путь из узла from в узел to (список id)
function Maps.path(m, from, to)
	if from == to then
		return { from }
	end
	local key = from .. ">" .. to
	local cached = m.distCache[key]
	if cached then
		return cached.path, cached.len
	end
	local dist, prev, done = {}, {}, {}
	for id in pairs(m.nodes) do
		dist[id] = math.huge
	end
	dist[from] = 0
	while true do
		local u, ud = nil, math.huge
		for id, d in pairs(dist) do
			if not done[id] and d < ud then
				u, ud = id, d
			end
		end
		if not u or u == to then
			break
		end
		done[u] = true
		for _, e in ipairs(m.adj[u]) do
			local nd = ud + e.len
			if nd < dist[e.to] then
				dist[e.to] = nd
				prev[e.to] = u
			end
		end
	end
	local path = {}
	local cur = to
	while cur do
		table.insert(path, 1, cur)
		cur = prev[cur]
	end
	if path[1] ~= from then
		path = { from, to }
	end
	m.distCache[key] = { path = path, len = dist[to] }
	return path, dist[to]
end

-- Полилиния (список точек) по пути из узлов
function Maps.polyline(m, nodePath)
	local pts = {}
	for i = 1, #nodePath do
		local n = m.nodes[nodePath[i]]
		if i > 1 then
			local corners = m.edgeCorners[nodePath[i - 1] .. ">" .. nodePath[i]] or {}
			for _, c in ipairs(corners) do
				pts[#pts + 1] = { c[1], c[2] }
			end
		end
		pts[#pts + 1] = { n.x, n.y }
	end
	return pts
end

-- Данные для отрисовки на клиенте
function Maps.renderData(id)
	local m = Maps.BY_ID[id]
	return {
		id = m.id,
		name = m.name,
		floor = m.floor,
		wall = m.wall,
		siteColor = m.siteColor,
		rooms = m.rooms,
		corridors = m.corridors,
	}
end

return Maps

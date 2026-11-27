-- Tactics: расстановка по картам, перетаскивание позиций, стратегии, общие настройки
local UserInputService = game:GetService("UserInputService")

return function(App, root, args)
	local UI = App.UI
	local C = UI.C
	local Art = UI.Art
	local MapRender = require(script.Parent.Parent:WaitForChild("MapRender"))
	local Config = require(App.Shared:WaitForChild("Config"))
	local Maps = require(App.Shared:WaitForChild("Maps"))
	local d = App.call("tactics", { mapId = args.mapId })
	if not d then
		return
	end
	local mapId = d.mapId
	local m = Maps.get(mapId)
	local showSide = args.showSide or "both"

	---------------------------------------------------------------------
	-- шапка
	---------------------------------------------------------------------
	local head = UI.frame(root, UDim2.new(0, 10, 0, 4), UDim2.new(0, 470, 0, 62))
	UI.teamBadge(head, d.team, UDim2.new(0, 0, 0, 2), 24)
	UI.text(head, "СВОЯ КОМАНДА", UDim2.new(0, 30, 0, 0), UDim2.new(0, 110, 0, 12), { TextSize = 9, TextColor3 = C.sub, Font = UI.BOLD })
	UI.text(head, d.team.name, UDim2.new(0, 30, 0, 12), UDim2.new(0, 110, 0, 16), { TextSize = 12, Font = UI.BOLD })
	UI.text(head, "КОМФОРТ НА КАРТЕ", UDim2.new(0, 146, 0, 0), UDim2.new(0, 110, 0, 12), { TextSize = 9, TextColor3 = C.sub, Font = UI.BOLD })
	UI.bar(head, d.ownComfort / 100, C.blue, UDim2.new(0, 146, 0, 16), UDim2.new(0, 100, 0, 8))
	if d.opp then
		UI.teamBadge(head, d.opp, UDim2.new(0, 0, 0, 34), 24)
		UI.text(head, "СЛЕДУЮЩИЙ СОПЕРНИК", UDim2.new(0, 30, 0, 32), UDim2.new(0, 110, 0, 12), { TextSize = 9, TextColor3 = C.sub, Font = UI.BOLD })
		UI.text(head, d.opp.name, UDim2.new(0, 30, 0, 44), UDim2.new(0, 110, 0, 16), { TextSize = 12, Font = UI.BOLD })
		UI.bar(head, d.opp.comfort / 100, C.orange, UDim2.new(0, 146, 0, 48), UDim2.new(0, 100, 0, 8))
	else
		UI.text(head, "Соперник не определён", UDim2.new(0, 30, 0, 40), UDim2.new(0, 200, 0, 16), { TextSize = 11, TextColor3 = C.dim })
	end
	local function sideToggle(x, y, label, side, col)
		local on = showSide == "both" or showSide == side
		local b = UI.button(head, label, UDim2.new(0, x, 0, y), UDim2.new(0, 64, 0, 24), on and col or C.panel2, function()
			App.go("Tactics", { mapId = mapId, showSide = (showSide == side) and "both" or side }, true)
		end, { TextSize = 11 })
		UI.stroke(b, col)
	end
	sideToggle(256, 2, "Защита", "def", C.blue)
	sideToggle(326, 2, "Атака", "att", C.orange)
	UI.button(head, "Защиту → все карты", UDim2.new(0, 256, 0, 34), UDim2.new(0, 104, 0, 24), C.panel2, function()
		if App.call("copyTactics", { mapId = mapId, side = "def" }) then
			UI.toast("Расстановка в защите скопирована на все карты", C.greenD)
		end
	end, { TextSize = 9 })
	UI.button(head, "Атаку → все карты", UDim2.new(0, 364, 0, 34), UDim2.new(0, 104, 0, 24), C.panel2, function()
		if App.call("copyTactics", { mapId = mapId, side = "att" }) then
			UI.toast("Расстановка в атаке скопирована на все карты", C.greenD)
		end
	end, { TextSize = 9 })

	-- плитки карт
	for i, mi in ipairs(d.maps) do
		local b = UI.button(root, "", UDim2.new(0, 488 + (i - 1) * 112, 0, 4), UDim2.new(0, 106, 0, 62), mi.id == mapId and C.blue or C.panel, function()
			App.go("Tactics", { mapId = mi.id, showSide = showSide }, true)
		end)
		UI.text(b, mi.name, UDim2.new(0, 6, 0, 4), UDim2.new(1, -12, 0, 16), { Font = UI.BOLD, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Center })
		local wl = UI.frame(b, UDim2.new(1, -38, 0, 24), UDim2.new(0, 34, 0, 14))
		UI.text(wl, tostring(mi.w), UDim2.new(), UDim2.new(0.5, 0, 1, 0), { TextSize = 10, Font = UI.BOLD, TextColor3 = C.green, TextXAlignment = Enum.TextXAlignment.Center })
		UI.text(wl, tostring(mi.l), UDim2.new(0.5, 0, 0, 0), UDim2.new(0.5, 0, 1, 0), { TextSize = 10, Font = UI.BOLD, TextColor3 = C.red, TextXAlignment = Enum.TextXAlignment.Center })
		UI.text(b, "Сила " .. mi.strength, UDim2.new(0, 6, 0, 24), UDim2.new(1, -44, 0, 14), { TextSize = 10, TextColor3 = C.sub })
		UI.bar(b, mi.comfort / 100, mi.comfort >= 60 and C.green or C.yellow, UDim2.new(0, 6, 0, 46), UDim2.new(1, -12, 0, 6))
		if mi.focus then
			UI.text(b, "★", UDim2.new(0, 4, 0, 2), UDim2.new(0, 14, 0, 14), { TextColor3 = C.yellow, TextSize = 11 })
		end
	end

	---------------------------------------------------------------------
	-- таблицы сторон
	---------------------------------------------------------------------
	local playerOpts = {}
	for _, p in ipairs(d.players) do
		playerOpts[#playerOpts + 1] = { id = p.id, name = p.nick }
	end
	local rowY = {}
	local function sideTable(x, rows, side, color, title)
		local strip = UI.frame(root, UDim2.new(0, x, 0, 74), UDim2.new(0, 400, 0, 30), color)
		UI.corner(strip, 3)
		UI.text(strip, title, UDim2.new(0, 10, 0, 2), UDim2.new(1, -20, 0, 12), { TextSize = 9, Font = UI.BOLD, TextColor3 = Color3.new(1, 1, 1) })
		UI.text(strip, d.mapName, UDim2.new(0, 10, 0, 13), UDim2.new(1, -20, 0, 16), { TextSize = 13, Font = UI.BOLD })
		local p = UI.frame(root, UDim2.new(0, x, 0, 106), UDim2.new(0, 400, 0, 224), C.panel)
		UI.corner(p, 3)
		local hdr = { { "ИГРОК", 8 }, { "НА ПОЗИЦИИ", 132 }, { "ПОЗИЦИЯ", 214 }, { "МНЕНИЕ", 316 } }
		for _, h in ipairs(hdr) do
			UI.text(p, h[1], UDim2.new(0, h[2], 0, 4), UDim2.new(0, 100, 0, 14), { TextSize = 9, TextColor3 = C.sub, Font = UI.BOLD })
		end
		rowY[side] = {}
		for i, r in ipairs(rows) do
			local y = 22 + (i - 1) * 40
			rowY[side][r.slot] = 106 + y + 15
			UI.dropdown(p, playerOpts, r.pid, function(pid)
				if App.call("setSlot", { mapId = mapId, side = side, slot = r.slot, pid = pid }) then
					App.reload()
				end
			end, UDim2.new(0, 6, 0, y), UDim2.new(0, 120, 0, 30), { TextSize = 12 })
			UI.stars(p, r.rating or 0, UDim2.new(0, 132, 0, y + 8), 14)
			local dot = UI.frame(p, UDim2.new(0, 214, 0, y + 10), UDim2.new(0, 10, 0, 10), r.like == 1 and C.green or (r.like == -1 and C.red or C.dim))
			UI.corner(dot, 5)
			UI.text(p, r.name, UDim2.new(0, 228, 0, y), UDim2.new(0, 86, 0, 30), { TextSize = 12 })
			local function op(v)
				if v == 1 then
					return "Нравится", C.green
				elseif v == -1 then
					return "Не нрав.", C.red
				end
				return "Нейтр.", C.sub
			end
			local t1, c1 = op(r.like)
			local t2, c2 = op(r.mapLike)
			UI.text(p, "поз.: " .. t1, UDim2.new(0, 316, 0, y + 1), UDim2.new(0, 84, 0, 14), { TextSize = 10, TextColor3 = c1 })
			UI.text(p, "карта: " .. t2, UDim2.new(0, 316, 0, y + 15), UDim2.new(0, 84, 0, 14), { TextSize = 10, TextColor3 = c2 })
		end
		return p
	end
	sideTable(10, d.def, "def", C.blue, "В ЗАЩИТЕ")
	sideTable(870, d.att, "att", C.orange, "В АТАКЕ")

	-- зоны обороны и кнопки под таблицей защиты
	local zp = UI.frame(root, UDim2.new(0, 10, 0, 336), UDim2.new(0, 400, 0, 80))
	local ZCOL = { C.red, C.yellow, C.green }
	for i, z in ipairs({ { "A", "ЗАЩИТА A" }, { "M", "ЗАЩИТА МИДА" }, { "B", "ЗАЩИТА B" } }) do
		local x = (i - 1) * 134
		local info = d.zones[z[1]]
		UI.text(zp, z[2], UDim2.new(0, x, 0, 0), UDim2.new(0, 130, 0, 14), { TextSize = 9, TextColor3 = C.sub, Font = UI.BOLD })
		local sh = UI.frame(zp, UDim2.new(0, x, 0, 18), UDim2.new(0, 18, 0, 20), ZCOL[info.level])
		UI.corner(sh, 6)
		UI.text(zp, info.text, UDim2.new(0, x + 24, 0, 18), UDim2.new(0, 100, 0, 20), { TextSize = 12, Font = UI.BOLD })
	end

	---------------------------------------------------------------------
	-- карта с перетаскиваемыми позициями
	---------------------------------------------------------------------
	local MAPPX = 440
	local mapX, mapY = 420, 74
	local mapFrame = UI.frame(root, UDim2.new(0, mapX, 0, mapY), UDim2.new(0, MAPPX, 0, MAPPX), C.bg)
	UI.corner(mapFrame, 4)
	MapRender.draw(mapFrame, mapId, { labels = true, labelSize = 9, siteSize = 44 })
	local lines = UI.frame(root, UDim2.new(), UDim2.new(1, 0, 1, 0))
	lines.ZIndex = 6
	-- точки привязки
	for _, n in ipairs(m.nodeList) do
		local dot = UI.frame(mapFrame, UDim2.new(n.x / 100, -3, n.y / 100, -3), UDim2.new(0, 6, 0, 6), Color3.new(1, 1, 1))
		dot.BackgroundTransparency = 0.6
		dot.ZIndex = 8
		UI.corner(dot, 3)
	end

	local function line(x1, y1, x2, y2, col)
		local dx, dy = x2 - x1, y2 - y1
		local len = math.sqrt(dx * dx + dy * dy)
		local f = UI.frame(lines, UDim2.new(0, (x1 + x2) / 2, 0, (y1 + y2) / 2), UDim2.new(0, len, 0, 2), col)
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Rotation = math.deg(math.atan2(dy, dx))
		f.BackgroundTransparency = 0.35
		f.ZIndex = 6
	end

	local defaultAtt = {}
	do
		local site = d.sitePref == "B" and "B" or "A"
		local other = site == "A" and "B" or "A"
		local viaMid = d.sitePref == "Mid"
		local spread = d.attack.spread or "Balanced"
		defaultAtt.Entry1 = site .. "App"
		defaultAtt.Entry2 = viaMid and "MidT" or (site .. "App")
		defaultAtt.Support = viaMid and "MidT" or (site .. "App")
		defaultAtt.Lurker = spread == "Grouped" and (site .. "App") or (other .. "App")
		defaultAtt.Closer = spread == "Spread" and (other .. "App") or "MidT"
	end

	local dragging = nil
	local function makePin(side, r, nodeId, color, offset, custom)
		local n = m.nodes[nodeId] or m.nodes.MidCT
		local px, py = n.x / 100 * MAPPX, n.y / 100 * MAPPX + offset
		local pin = UI.button(mapFrame, (r.nick or "?"), UDim2.new(0, px - 44, 0, py - 10), UDim2.new(0, 88, 0, 20), color, nil, { TextSize = 10, Font = UI.BOLD, AutoButtonColor = false })
		pin.ZIndex = 12
		if custom then
			UI.stroke(pin, Color3.new(1, 1, 1), 1.5)
		end
		-- линия к строке таблицы
		local ry = rowY[side][r.slot]
		if ry then
			if side == "def" then
				line(410, ry, mapX + px - 44, mapY + py, color)
			else
				line(870, ry, mapX + px + 44, mapY + py, color)
			end
		end
		pin.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragging = { pin = pin, side = side, slot = r.slot, startPos = input.Position, moved = false }
			end
		end)
		return pin
	end

	local conns = {}
	conns[#conns + 1] = UserInputService.InputChanged:Connect(function(input)
		if not dragging or not dragging.pin.Parent then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			local scale = mapFrame.AbsoluteSize.X / MAPPX
			local lx = (input.Position.X - mapFrame.AbsolutePosition.X) / scale
			local ly = (input.Position.Y - mapFrame.AbsolutePosition.Y) / scale
			dragging.pin.Position = UDim2.new(0, lx - 44, 0, ly - 10)
			dragging.lx, dragging.ly = lx, ly
			dragging.moved = true
		end
	end)
	conns[#conns + 1] = UserInputService.InputEnded:Connect(function(input)
		if not dragging then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			local dr = dragging
			dragging = nil
			if dr.moved and dr.lx and dr.pin.Parent then
				local mx, my = dr.lx / MAPPX * 100, dr.ly / MAPPX * 100
				local node = Maps.nearestNode(m, mx, my)
				if node then
					App.call("setSpot", { mapId = mapId, side = dr.side, slot = dr.slot, node = node.id })
					App.reload()
				end
			end
		end
	end)
	-- отключение при уходе с экрана
	mapFrame.AncestryChanged:Connect(function()
		if not mapFrame.Parent then
			for _, c in ipairs(conns) do
				c:Disconnect()
			end
		end
	end)

	local used = {}
	local function offsetFor(nodeId)
		used[nodeId] = (used[nodeId] or 0) + 1
		return (used[nodeId] - 1) * 22 - 10
	end
	if showSide ~= "att" then
		for _, r in ipairs(d.def) do
			local custom = d.defSpots[r.slot]
			local nodeId = custom or m.def[r.slot]
			makePin("def", r, nodeId, C.blue, offsetFor(nodeId), custom ~= nil)
		end
	end
	if showSide ~= "def" then
		for _, r in ipairs(d.att) do
			local custom = d.attSpots[r.slot]
			local nodeId = custom or defaultAtt[r.slot]
			makePin("att", r, nodeId, C.orange, offsetFor(nodeId), custom ~= nil)
		end
	end
	UI.text(root, "Перетащите метку игрока на карте, чтобы задать его точку (белая рамка — своя точка)", UDim2.new(0, mapX, 0, mapY + MAPPX + 2), UDim2.new(0, MAPPX, 0, 14), { TextSize = 10, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Center })

	---------------------------------------------------------------------
	-- давление, стратегии
	---------------------------------------------------------------------
	local pr = UI.frame(root, UDim2.new(0, 870, 0, 336), UDim2.new(0, 400, 0, 80))
	for i, sp in ipairs(Config.SITE_PREF) do
		local on = d.sitePref == sp
		UI.button(pr, (on and "◉ " or "○ ") .. Config.SITE_PREF_NAME[sp], UDim2.new(0, (i - 1) * 100, 0, 0), UDim2.new(0, 96, 0, 28), on and C.orange or C.orange:Lerp(C.panel, 0.65), function()
			App.call("setSitePref", { mapId = mapId, value = sp })
			App.reload()
		end, { TextSize = 11 })
	end

	local function stratsModal(side)
		local box, close = UI.modal("Стратегии на карте " .. d.mapName, 980, 540)
		local mf = UI.frame(box, UDim2.new(), UDim2.new(0, 440, 0, 440), C.bg)
		MapRender.draw(mf, mapId, { labels = true, labelSize = 9, siteSize = 48 })
		local rightP = UI.frame(box, UDim2.new(0, 460, 0, 0), UDim2.new(0, 488, 1, 0))
		local cur = side
		local draft = { site = "A", style = "exec", setup = "default", weight = 2 }
		local render
		render = function()
			UI.clear(rightP)
			UI.button(rightP, "В ЗАЩИТЕ", UDim2.new(0, 0, 0, 0), UDim2.new(0.5, -4, 0, 32), cur == "ct" and C.blue or C.panel2, function()
				cur = "ct"
				render()
			end)
			UI.button(rightP, "В АТАКЕ", UDim2.new(0.5, 4, 0, 0), UDim2.new(0.5, -4, 0, 32), cur == "t" and C.orange or C.panel2, function()
				cur = "t"
				render()
			end)
			UI.title(rightP, "Текущие стратегии", UDim2.new(0, 0, 0, 44))
			local list = (cur == "t") and d.strats.t or d.strats.ct
			local styleName, setupName, weightName = {}, {}, {}
			for _, s in ipairs(Config.STRAT_T_STYLES) do
				styleName[s[1]] = s[2]
			end
			for _, s in ipairs(Config.STRAT_CT_SETUPS) do
				setupName[s[1]] = s[2]
			end
			for _, s in ipairs(Config.STRAT_WEIGHTS) do
				weightName[s[1]] = s[2]
			end
			if #list == 0 then
				UI.text(rightP, "Стратегий нет — капитан играет по общим настройкам.", UDim2.new(0, 0, 0, 64), UDim2.new(1, 0, 0, 20), { TextSize = 12, TextColor3 = C.sub })
			end
			for i, st in ipairs(list) do
				local y = 64 + (i - 1) * 32
				local row = UI.frame(rightP, UDim2.new(0, 0, 0, y), UDim2.new(1, 0, 0, 28), C.panel2)
				UI.corner(row, 3)
				local txt = cur == "t" and (styleName[st.style] .. " на " .. st.site) or setupName[st.setup]
				UI.text(row, i .. ". " .. txt, UDim2.new(0, 10, 0, 0), UDim2.new(0, 250, 1, 0), { TextSize = 13 })
				UI.text(row, weightName[st.weight] or "", UDim2.new(0, 270, 0, 0), UDim2.new(0, 100, 1, 0), { TextSize = 12, TextColor3 = C.sub })
				UI.button(row, "✕", UDim2.new(1, -30, 0, 3), UDim2.new(0, 24, 0, 22), C.red, function()
					if App.call("removeStrat", { mapId = mapId, side = cur, index = i }) then
						table.remove(list, i)
						render()
					end
				end, { TextSize = 11 })
			end
			local fy = 268
			UI.title(rightP, "Новая стратегия", UDim2.new(0, 0, 0, fy))
			local function choice(y, opts, key)
				local w = math.floor(488 / #opts) - 4
				for i, o in ipairs(opts) do
					UI.button(rightP, o[2], UDim2.new(0, (i - 1) * (w + 4), 0, y), UDim2.new(0, w, 0, 28), draft[key] == o[1] and C.blue or C.panel2, function()
						draft[key] = o[1]
						render()
					end, { TextSize = 11 })
				end
			end
			if cur == "t" then
				choice(fy + 20, { { "A", "Плент A" }, { "B", "Плент B" } }, "site")
				choice(fy + 54, Config.STRAT_T_STYLES, "style")
			else
				choice(fy + 20, Config.STRAT_CT_SETUPS, "setup")
			end
			choice(fy + 88, Config.STRAT_WEIGHTS, "weight")
			UI.button(rightP, "Добавить стратегию", UDim2.new(0, 0, 0, fy + 126), UDim2.new(1, 0, 0, 34), C.green, function()
				local ok = App.act("addStrat", { mapId = mapId, side = cur, site = draft.site, style = draft.style, setup = draft.setup, weight = draft.weight }, "Стратегия добавлена", true)
				if ok then
					if cur == "t" then
						table.insert(d.strats.t, { site = draft.site, style = draft.style, weight = draft.weight })
					else
						table.insert(d.strats.ct, { setup = draft.setup, weight = draft.weight })
					end
					render()
				end
			end, { Font = UI.BOLD })
			UI.text(rightP, "В 75% раундов с режимом «На усмотрение капитана» команда выбирает одну из этих стратегий с учётом частоты.", UDim2.new(0, 0, 1, -40), UDim2.new(1, 0, 0, 36), { TextSize = 11, TextColor3 = C.sub, TextWrapped = true, TextTruncate = Enum.TextTruncate.None })
		end
		render()
	end
	UI.button(pr, "⚙ Стратегии атаки (" .. #d.strats.t .. ")", UDim2.new(0, 0, 0, 36), UDim2.new(0, 196, 0, 28), C.orange:Lerp(C.panel, 0.4), function()
		stratsModal("t")
	end, { TextSize = 11 })
	UI.button(pr, "↺ Сбросить точки", UDim2.new(0, 200, 0, 36), UDim2.new(0, 96, 0, 28), C.panel2, function()
		App.call("resetSpots", { mapId = mapId })
		App.reload()
	end, { TextSize = 10 })
	UI.button(pr, "Авто", UDim2.new(0, 300, 0, 36), UDim2.new(0, 96, 0, 28), C.panel2, function()
		if App.call("autoTactics", { mapId = mapId }) then
			App.reload()
		end
	end, { TextSize = 11 })
	UI.button(zp, "⚙ Стратегии защиты (" .. #d.strats.ct .. ")", UDim2.new(0, 0, 0, 48), UDim2.new(0, 196, 0, 28), C.blue:Lerp(C.panel, 0.3), function()
		stratsModal("ct")
	end, { TextSize = 11 })

	---------------------------------------------------------------------
	-- нижняя полоса: общие настройки
	---------------------------------------------------------------------
	local bot = UI.frame(root, UDim2.new(0, 10, 0, 532), UDim2.new(1, -20, 0, 64), C.panel)
	UI.corner(bot, 3)
	local hb = UI.frame(bot, UDim2.new(0, 0, 0, 0), UDim2.new(0.36, 0, 0, 16), C.blue)
	UI.text(hb, "ВСЕ КАРТЫ | В ЗАЩИТЕ", UDim2.new(0, 8, 0, 0), UDim2.new(1, -16, 1, 0), { TextSize = 9, Font = UI.BOLD })
	local hm = UI.frame(bot, UDim2.new(0.36, 0, 0, 0), UDim2.new(0.28, 0, 0, 16), C.panel2)
	UI.text(hm, "МЕНТАЛИТЕТ", UDim2.new(), UDim2.new(1, 0, 1, 0), { TextSize = 9, Font = UI.BOLD, TextXAlignment = Enum.TextXAlignment.Center })
	local ha = UI.frame(bot, UDim2.new(0.64, 0, 0, 0), UDim2.new(0.36, 0, 0, 16), C.orange)
	UI.text(ha, "ВСЕ КАРТЫ | В АТАКЕ", UDim2.new(0, 8, 0, 0), UDim2.new(1, -16, 1, 0), { TextSize = 9, Font = UI.BOLD })
	local function opts(list, names)
		local r = {}
		for _, id in ipairs(list) do
			r[#r + 1] = { id = id, name = names[id] }
		end
		return r
	end
	local function setting(x, label, list, names, cur, key, col)
		UI.text(bot, label, UDim2.new(0, x, 0, 18), UDim2.new(0, 140, 0, 14), { TextSize = 9, TextColor3 = C.sub, Font = UI.BOLD })
		UI.dropdown(bot, opts(list, names), cur, function(v)
			App.call("setTactic", { key = key, value = v })
			if key == "spread" then
				App.reload()
			end
		end, UDim2.new(0, x, 0, 33), UDim2.new(0, 140, 0, 24), { TextSize = 11, BackgroundColor3 = col })
	end
	local blueD, orangeD = C.blue:Lerp(C.panel, 0.4), C.orange:Lerp(C.panel, 0.45)
	setting(8, "ПУШИ", Config.FREQ, Config.FREQ_NAME, d.defense.pushing, "pushing", blueD)
	setting(156, "СТАКИ", Config.FREQ, Config.FREQ_NAME, d.defense.stack, "stack", blueD)
	setting(304, "ФОРС-БАЙ", Config.FREQ, Config.FREQ_NAME, d.defense.forceBuy, "defForce", blueD)
	setting(540, "СТИЛЬ КОМАНДЫ", Config.MENTALITY, Config.MENTALITY_NAME, d.mentality, "mentality", C.panel2)
	setting(808, "ТЕМП", Config.PACE, Config.PACE_NAME, d.attack.pace, "pace", orangeD)
	setting(956, "РАЗБРОС", Config.SPREAD, Config.SPREAD_NAME, d.attack.spread or "Balanced", "spread", orangeD)
	setting(1104, "ФОРС-БАЙ", Config.FREQ, Config.FREQ_NAME, d.attack.forceBuy, "attForce", orangeD)
end

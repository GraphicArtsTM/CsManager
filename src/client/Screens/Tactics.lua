-- Tactics: тактика по картам
return function(App, root, args)
	local UI = App.UI
	local C = UI.C
	local MapRender = require(script.Parent.Parent:WaitForChild("MapRender"))
	local Config = require(App.Shared:WaitForChild("Config"))
	local d = App.call("tactics", { mapId = args.mapId })
	if not d then
		return
	end
	local mapId = d.mapId

	-- полоса карт
	for i, m in ipairs(d.maps) do
		local b = UI.button(root, "", UDim2.new(0, 10 + (i - 1) * 128, 0, 6), UDim2.new(0, 122, 0, 52), m.id == mapId and C.blue or C.panel, function()
			App.go("Tactics", { mapId = m.id }, true)
		end)
		UI.text(b, m.name, UDim2.new(0, 8, 0, 4), UDim2.new(1, -16, 0, 18), { Font = UI.BOLD, TextSize = 13 })
		UI.text(b, "Сила " .. m.strength, UDim2.new(0, 8, 0, 22), UDim2.new(1, -16, 0, 14), { TextSize = 11, TextColor3 = C.sub })
		UI.bar(b, m.comfort / 100, m.comfort >= 60 and C.green or C.yellow, UDim2.new(0, 8, 0, 40), UDim2.new(1, -16, 0, 5))
		if m.focus then
			UI.text(b, "★", UDim2.new(1, -20, 0, 2), UDim2.new(0, 16, 0, 16), { TextColor3 = C.yellow, TextSize = 12 })
		end
	end
	UI.button(root, "Авто-расстановка", UDim2.new(0, 910, 0, 6), UDim2.new(0, 170, 0, 24), C.panel2, function()
		if App.call("autoTactics", { mapId = mapId }) then
			App.reload()
		end
	end, { TextSize = 12 })
	UI.button(root, "Защиту → на все карты", UDim2.new(0, 1090, 0, 6), UDim2.new(0, 180, 0, 24), C.panel2, function()
		if App.call("copyTactics", { mapId = mapId, side = "def" }) then
			UI.toast("Расстановка в защите скопирована", C.greenD)
		end
	end, { TextSize = 12 })
	UI.button(root, "Сравнить с соперником", UDim2.new(0, 910, 0, 34), UDim2.new(0, 170, 0, 24), C.panel2, function()
		if d.opp then
			UI.toast(d.mapName .. ": вы " .. d.ownStrength .. " — " .. d.opp.name .. " " .. d.opp.strength, C.panel2)
		else
			UI.toast("Нет ближайшего соперника", C.panel2)
		end
	end, { TextSize = 12 })
	UI.button(root, "Атаку → на все карты", UDim2.new(0, 1090, 0, 34), UDim2.new(0, 180, 0, 24), C.panel2, function()
		if App.call("copyTactics", { mapId = mapId, side = "att" }) then
			UI.toast("Расстановка в атаке скопирована", C.greenD)
		end
	end, { TextSize = 12 })

	local playerOpts = {}
	for _, p in ipairs(d.players) do
		playerOpts[#playerOpts + 1] = { id = p.id, name = p.nick }
	end

	local function sideTable(parent, rows, side, color)
		UI.text(parent, "ИГРОК", UDim2.new(0, 10, 0, 0), UDim2.new(0, 120, 0, 16), { TextSize = 10, TextColor3 = C.sub, Font = UI.BOLD })
		UI.text(parent, "ПОЗИЦИЯ", UDim2.new(0, 146, 0, 0), UDim2.new(0, 100, 0, 16), { TextSize = 10, TextColor3 = C.sub, Font = UI.BOLD })
		UI.text(parent, "НА ПОЗИЦИИ", UDim2.new(0, 246, 0, 0), UDim2.new(0, 90, 0, 16), { TextSize = 10, TextColor3 = C.sub, Font = UI.BOLD })
		UI.text(parent, "МНЕНИЕ", UDim2.new(0, 330, 0, 0), UDim2.new(0, 70, 0, 16), { TextSize = 10, TextColor3 = C.sub, Font = UI.BOLD })
		for i, r in ipairs(rows) do
			local y = 20 + (i - 1) * 36
			UI.dropdown(parent, playerOpts, r.pid, function(pid)
				if App.call("setSlot", { mapId = mapId, side = side, slot = r.slot, pid = pid }) then
					App.reload()
				end
			end, UDim2.new(0, 8, 0, y), UDim2.new(0, 132, 0, 28))
			local tag = UI.frame(parent, UDim2.new(0, 146, 0, y + 3), UDim2.new(0, 92, 0, 22), color)
			UI.corner(tag, 3)
			UI.text(tag, r.name, UDim2.new(), UDim2.new(1, 0, 1, 0), { TextSize = 12, TextXAlignment = Enum.TextXAlignment.Center, Font = UI.BOLD })
			UI.stars(parent, r.rating or 0, UDim2.new(0, 246, 0, y + 7), 15)
			local function op(v)
				if v == 1 then
					return "Нравится", C.green
				elseif v == -1 then
					return "Не нравится", C.red
				end
				return "Нейтр.", C.sub
			end
			local t1, c1 = op(r.like)
			UI.text(parent, t1, UDim2.new(0, 330, 0, y), UDim2.new(0, 80, 0, 16), { TextSize = 11, TextColor3 = c1 })
			local t2, c2 = op(r.mapLike)
			UI.text(parent, "карта: " .. t2:lower(), UDim2.new(0, 330, 0, y + 15), UDim2.new(0, 90, 0, 14), { TextSize = 10, TextColor3 = c2 })
		end
	end

	local _, defC = UI.panel(root, UDim2.new(0, 10, 0, 64), UDim2.new(0, 420, 0, 228), "В защите — " .. d.mapName)
	sideTable(defC, d.def, "def", C.blue)
	local _, attC = UI.panel(root, UDim2.new(0, 850, 0, 64), UDim2.new(0, 420, 0, 228), "В атаке — " .. d.mapName)
	sideTable(attC, d.att, "att", C.orange)

	-- миникарта
	local mapFrame = UI.frame(root, UDim2.new(0, 440, 0, 64), UDim2.new(0, 400, 0, 400), C.bg)
	UI.corner(mapFrame, 4)
	local m = MapRender.draw(mapFrame, mapId, { labels = true, labelSize = 9, siteSize = 40 })
	local function pin(nodeId, text, color, dx, dy)
		local n = m.nodes[nodeId]
		if not n then
			return
		end
		local f = UI.frame(mapFrame, UDim2.new(n.x / 100, -44 + (dx or 0), n.y / 100, -10 + (dy or 0)), UDim2.new(0, 88, 0, 20), color)
		f.ZIndex = 10
		UI.corner(f, 3)
		UI.text(f, text, UDim2.new(), UDim2.new(1, 0, 1, 0), { TextSize = 10, Font = UI.BOLD, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 11 })
	end
	local defSpots = { AAnchor = "A", ARotator = nil, Mid = nil, BRotator = nil, BAnchor = "B" }
	local mapDef = require(App.Shared:WaitForChild("Maps")).get(mapId).def
	for _, r in ipairs(d.def) do
		pin(mapDef[r.slot] or defSpots[r.slot] or "MidCT", (r.nick or "?"), C.blue, 0, -12)
	end
	local site = d.sitePref == "B" and "B" or "A"
	local other = site == "A" and "B" or "A"
	local attSpots = { Entry1 = site .. "App", Entry2 = site .. "App", Support = site .. "App", Lurker = other .. "App", Closer = "MidT" }
	local attOffsets = { Entry1 = -12, Entry2 = 10, Support = 32 }
	for _, r in ipairs(d.att) do
		pin(attSpots[r.slot], r.nick or "?", C.orange, 0, attOffsets[r.slot] or 0)
	end

	-- роли и настройки
	local _, rolesC = UI.panel(root, UDim2.new(0, 10, 0, 298), UDim2.new(0, 420, 0, 166), "Роли и план на карте")
	UI.text(rolesC, "Капитан (IGL)", UDim2.new(0, 12, 0, 2), UDim2.new(0, 130, 0, 26), { TextSize = 13 })
	UI.dropdown(rolesC, playerOpts, d.igl, function(pid)
		App.call("setRole", { pid = pid, role = "igl" })
		App.reload()
	end, UDim2.new(0, 150, 0, 2), UDim2.new(0, 160, 0, 26))
	UI.text(rolesC, "Снайпер", UDim2.new(0, 12, 0, 36), UDim2.new(0, 130, 0, 26), { TextSize = 13 })
	UI.dropdown(rolesC, playerOpts, d.sniper, function(pid)
		App.call("setRole", { pid = pid, role = "sniper" })
		App.reload()
	end, UDim2.new(0, 150, 0, 36), UDim2.new(0, 160, 0, 26))
	UI.text(rolesC, "Атака на карте", UDim2.new(0, 12, 0, 70), UDim2.new(0, 130, 0, 26), { TextSize = 13 })
	for i, sp in ipairs(Config.SITE_PREF) do
		UI.button(rolesC, Config.SITE_PREF_NAME[sp], UDim2.new(0, 150 + (i - 1) * 86, 0, 70), UDim2.new(0, 82, 0, 26), d.sitePref == sp and C.orange or C.panel2, function()
			App.call("setSitePref", { mapId = mapId, value = sp })
			App.reload()
		end, { TextSize = 12 })
	end
	local iglP, snP
	for _, p in ipairs(d.players) do
		if p.id == d.igl then
			iglP = p
		end
		if p.id == d.sniper then
			snP = p
		end
	end
	UI.text(rolesC, string.format("Лидерство IGL: %s · Снайперка снайпера: %s", iglP and iglP.leadership or "-", snP and snP.snipers or "-"), UDim2.new(0, 12, 0, 106), UDim2.new(1, -24, 0, 20), { TextSize = 12, TextColor3 = C.sub })

	local _, setC = UI.panel(root, UDim2.new(0, 850, 0, 298), UDim2.new(0, 420, 0, 166), "Общие настройки (все карты)")
	local function freq(list, names)
		local r = {}
		for _, id in ipairs(list) do
			r[#r + 1] = { id = id, name = names[id] }
		end
		return r
	end
	local settings = {
		{ "Менталитет", freq(Config.MENTALITY, Config.MENTALITY_NAME), d.mentality, "mentality" },
		{ "Темп атаки", freq(Config.PACE, Config.PACE_NAME), d.attack.pace, "pace" },
		{ "Форс-бай в атаке", freq(Config.FREQ, Config.FREQ_NAME), d.attack.forceBuy, "attForce" },
		{ "Пуши в защите", freq(Config.FREQ, Config.FREQ_NAME), d.defense.pushing, "pushing" },
		{ "Стаки в защите", freq(Config.FREQ, Config.FREQ_NAME), d.defense.stack, "stack" },
		{ "Форс-бай в защите", freq(Config.FREQ, Config.FREQ_NAME), d.defense.forceBuy, "defForce" },
	}
	for i, s in ipairs(settings) do
		local col = (i - 1) % 2
		local row = math.floor((i - 1) / 2)
		local x = 12 + col * 202
		local y = row * 44
		UI.text(setC, s[1], UDim2.new(0, x, 0, y), UDim2.new(0, 190, 0, 16), { TextSize = 11, TextColor3 = C.sub })
		UI.dropdown(setC, s[2], s[3], function(v)
			App.call("setTactic", { key = s[4], value = v })
		end, UDim2.new(0, x, 0, y + 16), UDim2.new(0, 190, 0, 24), { TextSize = 12 })
	end

	-- подсказка
	local _, hintC = UI.panel(root, UDim2.new(0, 10, 0, 470), UDim2.new(1, -20, 1, -476))
	UI.text(hintC, "Подсказка: рейтинг на позиции (звёзды) и отношение игрока к позиции и карте влияют на исход дуэлей. Якоря держат плент, ротаторы и мид первыми реагируют на информацию. В атаке энтри открывают раунд, саппорт несёт бомбу, люркер отрезает ротации, клоузер дожимает раунды.", UDim2.new(0, 14, 0, 6), UDim2.new(1, -28, 1, -12), { TextWrapped = true, TextTruncate = Enum.TextTruncate.None, TextSize = 12, TextColor3 = C.sub, TextYAlignment = Enum.TextYAlignment.Top })
end

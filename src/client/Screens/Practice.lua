-- Practice: тренировки
return function(App, root)
	local UI = App.UI
	local C = UI.C
	local Config = require(App.Shared:WaitForChild("Config"))
	local d = App.call("practice")
	if not d then
		return
	end
	local focus = {}
	for k, v in pairs(d.focus) do
		focus[k] = v
	end
	local maps = {}
	for _, m in ipairs(d.maps) do
		maps[#maps + 1] = m
	end

	local function save()
		App.call("setPractice", { intensity = d.intensity, focus = focus, maps = maps }, true)
	end

	local _, intC = UI.panel(root, UDim2.new(0, 10, 0, 6), UDim2.new(0, 620, 0, 100), "Интенсивность")
	local INT = { { "Low", "Низкая", "Больше отдыха, медленнее рост" }, { "Normal", "Обычная", "Баланс роста и усталости" }, { "High", "Высокая", "Быстрый рост, игроки устают" } }
	for i, it in ipairs(INT) do
		local b = UI.button(intC, "", UDim2.new(0, 12 + (i - 1) * 200, 0, 0), UDim2.new(0, 192, 0, 60), d.intensity == it[1] and C.blue or C.panel2, function()
			d.intensity = it[1]
			save()
			App.reload()
		end)
		UI.text(b, it[2], UDim2.new(0, 10, 0, 6), UDim2.new(1, -20, 0, 22), { Font = UI.BOLD })
		UI.text(b, it[3], UDim2.new(0, 10, 0, 30), UDim2.new(1, -20, 0, 20), { TextSize = 11, TextColor3 = C.sub })
	end

	local _, focC = UI.panel(root, UDim2.new(0, 10, 0, 112), UDim2.new(0, 620, 0, 300), "Распределение времени")
	local total = 0
	for _, p in ipairs(Config.PRACTICE) do
		total = total + (focus[p.id] or 0)
	end
	for i, p in ipairs(Config.PRACTICE) do
		local y = (i - 1) * 52
		UI.text(focC, p.name, UDim2.new(0, 14, 0, y), UDim2.new(0, 160, 0, 22), { Font = UI.BOLD })
		UI.text(focC, p.desc, UDim2.new(0, 14, 0, y + 22), UDim2.new(0, 300, 0, 18), { TextSize = 11, TextColor3 = C.sub })
		local v = focus[p.id] or 0
		for k = 1, 3 do
			local seg = UI.frame(focC, UDim2.new(0, 330 + (k - 1) * 56, 0, y + 8), UDim2.new(0, 52, 0, 18), k <= v and C.green or C.bg2)
			UI.corner(seg, 3)
		end
		UI.button(focC, "−", UDim2.new(0, 510, 0, y + 4), UDim2.new(0, 30, 0, 26), C.panel2, function()
			focus[p.id] = math.max(0, v - 1)
			save()
			App.reload()
		end)
		UI.button(focC, "+", UDim2.new(0, 544, 0, y + 4), UDim2.new(0, 30, 0, 26), C.panel2, function()
			focus[p.id] = math.min(3, v + 1)
			save()
			App.reload()
		end)
		local pct = total > 0 and math.floor(v / total * 100 + 0.5) or 0
		UI.text(focC, pct .. "%", UDim2.new(0, 578, 0, y + 4), UDim2.new(0, 40, 0, 26), { TextSize = 12, TextColor3 = C.sub })
	end

	local _, mapC = UI.panel(root, UDim2.new(0, 10, 0, 418), UDim2.new(0, 620, 1, -424), "Карты для отработки (до 3)")
	for i, m in ipairs(d.allMaps) do
		local on = table.find(maps, m.id) ~= nil
		UI.button(mapC, (on and "✓ " or "") .. m.name, UDim2.new(0, 12 + (i - 1) * 86, 0, 4), UDim2.new(0, 82, 0, 40), on and C.green or C.panel2, function()
			local idx = table.find(maps, m.id)
			if idx then
				table.remove(maps, idx)
			elseif #maps < 3 then
				table.insert(maps, m.id)
			else
				UI.toast("Можно выбрать не больше 3 карт", C.red)
				return
			end
			save()
			App.reload()
		end, { TextSize = 12 })
	end
	UI.text(mapC, "Знание отрабатываемых карт растёт, остальные понемногу забываются.", UDim2.new(0, 12, 0, 52), UDim2.new(1, -24, 0, 20), { TextSize = 11, TextColor3 = C.sub })

	-- игроки
	local _, plC = UI.panel(root, UDim2.new(0, 640, 0, 6), UDim2.new(0, 630, 0, 406), "Состояние игроков")
	UI.table(plC, UDim2.new(0, 6, 0, 0), UDim2.new(1, -12, 1, -6), {
		{ name = "Игрок", w = 150, key = "nick" },
		{ name = "Возраст", w = 70, key = "age", align = "c" },
		{ name = "Умение", w = 90, render = function(cell, r)
			UI.stars(cell, r.stars, UDim2.new(0, 0, 0, 6), 14)
		end },
		{ name = "Потенциал", w = 90, render = function(cell, r)
			UI.stars(cell, r.pot, UDim2.new(0, 0, 0, 6), 14, C.starPot)
		end },
		{ name = "Энергия", w = 100, render = function(cell, r)
			UI.bar(cell, r.energy / 100, r.energy > 60 and C.green or (r.energy > 30 and C.yellow or C.red), UDim2.new(0, 0, 0, 10), UDim2.new(1, -30, 0, 6))
			UI.text(cell, tostring(r.energy), UDim2.new(1, -26, 0, 0), UDim2.new(0, 26, 1, 0), { TextSize = 11 })
		end },
		{ name = "Настроение", w = 100, render = function(cell, r)
			UI.bar(cell, r.mood / 100, r.mood > 60 and C.green or (r.mood > 35 and C.yellow or C.red), UDim2.new(0, 0, 0, 10), UDim2.new(1, -30, 0, 6))
			UI.text(cell, tostring(r.mood), UDim2.new(1, -26, 0, 0), UDim2.new(0, 26, 1, 0), { TextSize = 11 })
		end },
	}, d.players, { onClick = function(r)
		App.openPlayer(r.id)
	end })

	local _, facC = UI.panel(root, UDim2.new(0, 640, 0, 418), UDim2.new(0, 630, 1, -424), "Бонусы базы")
	local items = {
		{ "Оптоволокно (механика)", d.facilities.fiber, 5 },
		{ "Кофемашина (ментал)", d.facilities.coffee, 4 },
		{ "Вентиляция (маппул)", d.facilities.ventilation, 5 },
		{ "Комната отдыха (сыгранность)", d.facilities.recreation, 5 },
	}
	for i, it in ipairs(items) do
		local y = (i - 1) * 24
		UI.text(facC, it[1], UDim2.new(0, 14, 0, y), UDim2.new(0, 300, 0, 22), { TextSize = 13 })
		UI.text(facC, "+" .. (it[2] * it[3]) .. "%", UDim2.new(0, 320, 0, y), UDim2.new(0, 80, 0, 22), { TextSize = 13, Font = UI.BOLD, TextColor3 = C.green })
	end
	UI.text(facC, "Сыгранность: " .. d.cohesion .. " / " .. d.chem.cap, UDim2.new(0, 420, 0, 0), UDim2.new(0, 200, 0, 22), { Font = UI.BOLD })
end

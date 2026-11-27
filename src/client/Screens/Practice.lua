-- Practice: недельное расписание, пресеты, интенсивность, качество практики, маппул
return function(App, root)
	local UI = App.UI
	local C = UI.C
	local d = App.call("practice")
	if not d then
		return
	end
	local FOCUS = {
		mechanics = { "🔫", "Механика", Color3.fromRGB(46, 104, 170) },
		mental = { "🧠", "Ментал", Color3.fromRGB(110, 80, 170) },
		maps = { "🗺️", "Маппул", Color3.fromRGB(40, 140, 120) },
		cohesion = { "🤝", "Сыгранность", Color3.fromRGB(190, 120, 40) },
		rest = { "🌿", "Отдых", Color3.fromRGB(60, 80, 70) },
	}
	local ORDER = { "mechanics", "mental", "maps", "cohesion", "rest" }
	local sched = d.schedule

	local function save(extra)
		local args = extra or {}
		App.call("setPractice", args, true)
	end

	-- верхняя панель
	local top = UI.panel(root, UDim2.new(0, 10, 0, 6), UDim2.new(0, 770, 0, 76))
	UI.title(top, "Пресеты расписания", UDim2.new(0, 10, 0, 4))
	for i, p in ipairs(d.presets) do
		UI.button(top, p.name, UDim2.new(0, 10 + (i - 1) * 124, 0, 24), UDim2.new(0, 120, 0, 28), C.panel2, function()
			save({ preset = p.id })
			App.reload()
		end, { TextSize = 12 })
	end
	UI.text(top, d.auto and ("Авто-режим: каждый понедельник расписание подбирается по состоянию игроков" .. (d.autoPreset and (" (сейчас: " .. d.autoPreset .. ")") or "")) or "Нажмите на ячейку, чтобы сменить занятие", UDim2.new(0, 10, 0, 56), UDim2.new(1, -20, 0, 16), { TextSize = 10, TextColor3 = C.sub })

	local side = UI.panel(root, UDim2.new(0, 790, 0, 6), UDim2.new(0, 480, 0, 76))
	UI.title(side, "Интенсивность", UDim2.new(0, 10, 0, 4))
	local INT = { { "Low", "Низкая" }, { "Normal", "Средняя" }, { "High", "Высокая" } }
	local idx = d.intensity == "Low" and 1 or (d.intensity == "High" and 3 or 2)
	UI.bar(side, (idx - 1) / 2, C.blue, UDim2.new(0, 14, 0, 30), UDim2.new(0, 200, 0, 6))
	for i, it in ipairs(INT) do
		local knob = UI.button(side, "", UDim2.new(0, 14 + (i - 1) * 100 - 8, 0, 25), UDim2.new(0, 16, 0, 16), i == idx and C.text or C.panel2, function()
			save({ intensity = it[1] })
			App.reload()
		end)
		UI.corner(knob, 8)
		UI.text(side, it[2], UDim2.new(0, 14 + (i - 1) * 100 - 30, 0, 44), UDim2.new(0, 60, 0, 14), { TextSize = 10, TextColor3 = i == idx and C.text or C.sub, TextXAlignment = Enum.TextXAlignment.Center })
	end
	UI.title(side, "Автоматизировать тренировки", UDim2.new(0, 260, 0, 4), UDim2.new(0, 210, 0, 16))
	local tog = UI.button(side, "", UDim2.new(0, 260, 0, 26), UDim2.new(0, 46, 0, 22), d.auto and C.green or C.panel2, function()
		save({ auto = not d.auto })
		App.reload()
	end)
	UI.corner(tog, 11)
	local knob = UI.frame(tog, UDim2.new(0, d.auto and 26 or 2, 0, 2), UDim2.new(0, 18, 0, 18), C.text)
	UI.corner(knob, 9)
	UI.text(side, d.auto and "Включено" or "Выключено", UDim2.new(0, 314, 0, 26), UDim2.new(0, 150, 0, 22), { TextSize = 12, TextColor3 = d.auto and C.green or C.sub })

	-- сетка расписания
	local grid = UI.panel(root, UDim2.new(0, 10, 0, 88), UDim2.new(0, 770, 0, 210))
	local SESS = { { "Сессия 1", "10:00 – 13:00" }, { "Сессия 2", "13:00 – 16:00" }, { "Сессия 3", "16:00 – 19:00" } }
	local cw = 92
	for i, day in ipairs(d.days) do
		local x = 108 + (i - 1) * (cw + 2)
		UI.text(grid, day.name, UDim2.new(0, x, 0, 4), UDim2.new(0, cw, 0, 14), { TextSize = 9, Font = UI.BOLD, TextColor3 = day.today and C.yellow or C.sub })
		UI.text(grid, day.date, UDim2.new(0, x, 0, 18), UDim2.new(0, cw, 0, 12), { TextSize = 9, TextColor3 = C.dim })
	end
	for s = 1, 3 do
		local y = 34 + (s - 1) * 58
		UI.text(grid, SESS[s][1], UDim2.new(0, 10, 0, y + 10), UDim2.new(0, 96, 0, 16), { TextSize = 12, Font = UI.BOLD })
		UI.text(grid, SESS[s][2], UDim2.new(0, 10, 0, y + 28), UDim2.new(0, 96, 0, 14), { TextSize = 10, TextColor3 = C.sub })
		for dday = 1, 7 do
			local x = 108 + (dday - 1) * (cw + 2)
			local cur = sched[dday][s]
			local f = FOCUS[cur] or FOCUS.rest
			local cell = UI.button(grid, "", UDim2.new(0, x, 0, y), UDim2.new(0, cw, 0, 54), f[3], function()
				local i = table.find(ORDER, cur) or 5
				sched[dday][s] = ORDER[(i % #ORDER) + 1]
				save({ schedule = sched })
				App.reload()
			end)
			UI.text(cell, f[1], UDim2.new(0, 0, 0, 6), UDim2.new(1, 0, 0, 22), { TextSize = 16, TextXAlignment = Enum.TextXAlignment.Center })
			UI.text(cell, f[2], UDim2.new(0, 0, 0, 30), UDim2.new(1, 0, 0, 18), { TextSize = 11, TextXAlignment = Enum.TextXAlignment.Center })
		end
	end

	-- качество практики
	local qp = UI.panel(root, UDim2.new(0, 10, 0, 304), UDim2.new(0, 770, 1, -310))
	UI.title(qp, "Качество практики", UDim2.new(0, 10, 0, 4))
	local AREAS = { { "mechanics", "🔫 Механика" }, { "mental", "🧠 Ментал" }, { "maps", "🗺️ Маппул" }, { "cohesion", "🤝 Сыгранность" } }
	for i, a in ipairs(AREAS) do
		UI.text(qp, a[2], UDim2.new(0, 240 + (i - 1) * 130, 0, 22), UDim2.new(0, 126, 0, 16), { TextSize = 11, Font = UI.BOLD, TextColor3 = C.sub })
	end
	local function fmt(v)
		if v == nil then
			return "—"
		end
		return (v >= 0 and "+" or "") .. string.format("%.1f", v) .. "%"
	end
	local y = 42
	for _, r in ipairs(d.quality.rows) do
		if r.kind == "staff" then
			UI.avatar(qp, r.id, UDim2.new(0, 10, 0, y), 24)
		elseif r.kind == "manager" then
			UI.text(qp, "👔", UDim2.new(0, 10, 0, y), UDim2.new(0, 24, 0, 24), { TextSize = 16 })
		else
			UI.text(qp, "🏗️", UDim2.new(0, 10, 0, y), UDim2.new(0, 24, 0, 24), { TextSize = 16 })
		end
		UI.text(qp, string.upper(r.roleName), UDim2.new(0, 40, 0, y), UDim2.new(0, 190, 0, 12), { TextSize = 9, TextColor3 = C.sub })
		UI.text(qp, r.nick, UDim2.new(0, 40, 0, y + 11), UDim2.new(0, 190, 0, 14), { TextSize = 12 })
		for i, a in ipairs(AREAS) do
			local v = r.values[a[1]]
			UI.text(qp, fmt(v), UDim2.new(0, 240 + (i - 1) * 130, 0, y + 4), UDim2.new(0, 126, 0, 18), { TextSize = 12, TextColor3 = v == nil and C.dim or (v >= 0 and C.green or C.red) })
		end
		y = y + 30
	end
	UI.frame(qp, UDim2.new(0, 10, 0, y), UDim2.new(1, -20, 0, 1), C.line)
	UI.text(qp, "ИТОГО", UDim2.new(0, 40, 0, y + 6), UDim2.new(0, 190, 0, 18), { TextSize = 12, Font = UI.BOLD })
	for i, a in ipairs(AREAS) do
		local v = d.quality.totals[a[1]]
		UI.text(qp, fmt(v), UDim2.new(0, 240 + (i - 1) * 130, 0, y + 6), UDim2.new(0, 126, 0, 18), { TextSize = 13, Font = UI.BOLD, TextColor3 = v >= 0 and C.green or C.red })
	end

	-- карты
	local mp = UI.panel(root, UDim2.new(0, 790, 0, 88), UDim2.new(0, 480, 0, 330))
	UI.text(mp, "КАРТЫ (ДО 3 НА ОТРАБОТКУ)", UDim2.new(0, 10, 0, 4), UDim2.new(0, 200, 0, 14), { TextSize = 9, Font = UI.BOLD, TextColor3 = C.sub })
	UI.text(mp, "КОМФОРТ", UDim2.new(0, 150, 0, 4), UDim2.new(0, 100, 0, 14), { TextSize = 9, Font = UI.BOLD, TextColor3 = C.sub })
	UI.text(mp, "ЗА НЕДЕЛЮ", UDim2.new(0, 330, 0, 4), UDim2.new(0, 70, 0, 14), { TextSize = 9, Font = UI.BOLD, TextColor3 = C.sub })
	UI.text(mp, "ПОБЕДЫ", UDim2.new(0, 410, 0, 4), UDim2.new(0, 60, 0, 14), { TextSize = 9, Font = UI.BOLD, TextColor3 = C.sub })
	local focus = {}
	for _, id in ipairs(d.focusMaps or {}) do
		focus[#focus + 1] = id
	end
	for i, mi in ipairs(d.maps) do
		local yy = 22 + (i - 1) * 43
		local tile = UI.button(mp, "", UDim2.new(0, 10, 0, yy), UDim2.new(0, 130, 0, 38), mi.focus and C.blue or C.panel2, function()
			local ix = table.find(focus, mi.id)
			if ix then
				table.remove(focus, ix)
			elseif #focus < 3 then
				table.insert(focus, mi.id)
			else
				UI.toast("Можно выбрать не больше 3 карт", C.red)
				return
			end
			save({ maps = focus })
			App.reload()
		end)
		UI.text(tile, mi.name, UDim2.new(0, 8, 0, 2), UDim2.new(1, -16, 0, 18), { TextSize = 12, Font = UI.BOLD, TextColor3 = mi.focus and C.text or C.sub })
		UI.text(tile, mi.w .. " / " .. mi.l, UDim2.new(0, 8, 0, 20), UDim2.new(1, -16, 0, 14), { TextSize = 10, TextColor3 = C.sub })
		UI.bar(mp, mi.comfort / 100, mi.focus and C.blueL or C.dim, UDim2.new(0, 150, 0, yy + 15), UDim2.new(0, 170, 0, 8))
		UI.text(mp, (mi.delta >= 0 and "+" or "") .. string.format("%.2f", mi.delta), UDim2.new(0, 330, 0, yy + 10), UDim2.new(0, 70, 0, 18), { TextSize = 12, TextColor3 = mi.delta > 0 and C.green or (mi.delta < 0 and C.red or C.sub) })
		UI.text(mp, mi.winrate and (mi.winrate .. "%") or "—", UDim2.new(0, 410, 0, yy + 10), UDim2.new(0, 60, 0, 18), { TextSize = 12, TextColor3 = C.sub })
	end

	-- игроки
	local pp = UI.panel(root, UDim2.new(0, 790, 0, 424), UDim2.new(0, 480, 1, -430))
	UI.text(pp, "ИГРОК", UDim2.new(0, 10, 0, 4), UDim2.new(0, 100, 0, 14), { TextSize = 9, Font = UI.BOLD, TextColor3 = C.sub })
	UI.text(pp, "ФОРМА", UDim2.new(0, 170, 0, 4), UDim2.new(0, 100, 0, 14), { TextSize = 9, Font = UI.BOLD, TextColor3 = C.sub })
	UI.text(pp, "ЭНЕРГИЯ", UDim2.new(0, 270, 0, 4), UDim2.new(0, 100, 0, 14), { TextSize = 9, Font = UI.BOLD, TextColor3 = C.sub })
	UI.text(pp, "ТРЕНД", UDim2.new(0, 410, 0, 4), UDim2.new(0, 60, 0, 14), { TextSize = 9, Font = UI.BOLD, TextColor3 = C.sub })
	local BURN = { fresh = C.green, tired = C.yellow, exhausted = C.orange, burnout = C.red }
	for i, p in ipairs(d.players) do
		local yy = 22 + (i - 1) * 22
		if yy > 150 then
			break
		end
		UI.avatar(pp, p.id, UDim2.new(0, 10, 0, yy), 18)
		UI.text(pp, p.nick, UDim2.new(0, 34, 0, yy), UDim2.new(0, 130, 0, 18), { TextSize = 12 })
		UI.text(pp, p.burnout.text, UDim2.new(0, 170, 0, yy), UDim2.new(0, 90, 0, 18), { TextSize = 12, TextColor3 = BURN[p.burnout.id] or C.sub })
		UI.bar(pp, p.energy / 100, BURN[p.burnout.id] or C.green, UDim2.new(0, 270, 0, yy + 6), UDim2.new(0, 120, 0, 6))
		UI.text(pp, p.trend > 0 and "▲" or (p.trend < 0 and "▼" or "▶"), UDim2.new(0, 410, 0, yy), UDim2.new(0, 30, 0, 18), { TextSize = 13, TextColor3 = p.trend > 0 and C.green or (p.trend < 0 and C.red or C.yellow) })
	end
end

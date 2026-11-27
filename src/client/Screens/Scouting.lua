-- Scouting: поиск игроков
return function(App, root, args)
	local UI = App.UI
	local C = UI.C
	local Util = App.Util
	local filters = args.filters or { mode = "all", region = "all", sort = "ability", minStars = 0, maxAge = 99, query = "" }

	local top = UI.panel(root, UDim2.new(0, 10, 0, 6), UDim2.new(0, 1000, 0, 44))
	local modes = { { "all", "Все игроки" }, { "free", "Свободные агенты" }, { "short", "Шортлист" } }
	for i, m in ipairs(modes) do
		UI.button(top, m[2], UDim2.new(0, 8 + (i - 1) * 150, 0, 7), UDim2.new(0, 144, 0, 30), filters.mode == m[1] and C.blue or C.panel2, function()
			filters.mode = m[1]
			App.go("Scouting", { filters = filters }, true)
		end, { TextSize = 13 })
	end
	local regions = { { id = "all", name = "Все регионы" }, { id = "EU", name = "Европа" }, { id = "CIS", name = "СНГ" }, { id = "NA", name = "Сев. Америка" }, { id = "SA", name = "Юж. Америка" }, { id = "AS", name = "Азия" }, { id = "OC", name = "Океания" } }
	UI.dropdown(top, regions, filters.region, function(v)
		filters.region = v
		App.go("Scouting", { filters = filters }, true)
	end, UDim2.new(0, 462, 0, 7), UDim2.new(0, 140, 0, 30), { TextSize = 12 })
	local sorts = { { id = "ability", name = "По умению" }, { id = "potential", name = "По потенциалу" }, { id = "age", name = "По возрасту" }, { id = "value", name = "По стоимости" } }
	UI.dropdown(top, sorts, filters.sort, function(v)
		filters.sort = v
		App.go("Scouting", { filters = filters }, true)
	end, UDim2.new(0, 608, 0, 7), UDim2.new(0, 140, 0, 30), { TextSize = 12 })
	local ages = { { id = 99, name = "Любой возраст" }, { id = 21, name = "До 21" }, { id = 24, name = "До 24" }, { id = 28, name = "До 28" } }
	UI.dropdown(top, ages, filters.maxAge, function(v)
		filters.maxAge = v
		App.go("Scouting", { filters = filters }, true)
	end, UDim2.new(0, 754, 0, 7), UDim2.new(0, 120, 0, 30), { TextSize = 12 })
	local search = UI.input(top, "Поиск по нику", UDim2.new(0, 880, 0, 7), UDim2.new(0, 112, 0, 30), filters.query)
	search.FocusLost:Connect(function(enter)
		filters.query = search.Text
		App.go("Scouting", { filters = filters }, true)
	end)

	local d = App.call("scouting", filters)
	if not d then
		return
	end
	local _, listC = UI.panel(root, UDim2.new(0, 10, 0, 56), UDim2.new(0, 1000, 1, -62), "Игроки (" .. d.total .. ")")
	local STATUS = { Star = "Звезда", Regular = "Основной", Rotation = "Ротация" }
	UI.table(listC, UDim2.new(0, 6, 0, 0), UDim2.new(1, -12, 1, -6), {
		{ name = "Игрок", w = 160, render = function(cell, r)
			UI.flag(cell, r.country, UDim2.new(0, 0, 0, 5))
			UI.text(cell, r.nick, UDim2.new(0, 32, 0, 0), UDim2.new(1, -32, 1, 0), { Font = UI.BOLD, TextSize = 13 })
		end },
		{ name = "Команда", w = 150, key = function(r)
			return r.team or "Свободный агент"
		end, color = function(r)
			return r.team and C.text or C.green
		end },
		{ name = "Возр.", w = 46, key = "age", align = "c" },
		{ name = "Умение", w = 86, render = function(cell, r)
			UI.starRange(cell, r.stars, UDim2.new(0, 0, 0, 6), 14)
		end },
		{ name = "Потенциал", w = 86, render = function(cell, r)
			UI.starRange(cell, r.pot, UDim2.new(0, 0, 0, 6), 14, C.starPot)
		end },
		{ name = "Репутация", w = 110, key = "rep" },
		{ name = "Стоимость", w = 90, key = function(r)
			return Util.shortMoney(r.value)
		end, align = "r" },
		{ name = "Зарплата", w = 80, key = function(r)
			return r.salary and Util.shortMoney(r.salary) or "-"
		end, align = "r" },
		{ name = "", w = 40, render = function(cell, r)
			UI.button(cell, r.shortlisted and "★" or "☆", UDim2.new(0, 4, 0, 2), UDim2.new(0, 26, 0, 22), C.panel2, function(b)
				local res = App.call("shortlist", { pid = r.id })
				if res then
					b.Text = res.on and "★" or "☆"
				end
			end, { TextColor3 = C.yellow })
		end },
		{ name = "", w = 110, render = function(cell, r)
			if r.known >= 100 then
				UI.text(cell, "Изучен", UDim2.new(0, 8, 0, 0), UDim2.new(1, -8, 1, 0), { TextColor3 = C.green, TextSize = 12 })
			elseif r.scouting then
				UI.text(cell, "В работе: " .. r.scouting .. " дн.", UDim2.new(0, 8, 0, 0), UDim2.new(1, -8, 1, 0), { TextColor3 = C.yellow, TextSize = 12 })
			else
				UI.button(cell, "Скаут", UDim2.new(0, 8, 0, 2), UDim2.new(0, 90, 0, 22), C.blue, function()
					if App.act("scout", { pid = r.id }, "Скаут отправлен") then
						App.go("Scouting", { filters = filters }, true)
					end
				end, { TextSize = 12 })
			end
		end },
	}, d.rows, { rowHeight = 28, onClick = function(r)
		App.openPlayer(r.id)
	end })

	local _, asC = UI.panel(root, UDim2.new(0, 1020, 0, 6), UDim2.new(0, 250, 1, -12), "Задания скаутов")
	for i = 1, d.slots do
		local a = d.assignments[i]
		local slot = UI.frame(asC, UDim2.new(0, 10, 0, (i - 1) * 40), UDim2.new(1, -20, 0, 34), C.panel2)
		UI.corner(slot, 4)
		if a then
			UI.text(slot, a.nick .. " | " .. a.days .. " дн.", UDim2.new(0, 10, 0, 0), UDim2.new(1, -46, 1, 0), { TextSize = 13 })
			UI.button(slot, "✕", UDim2.new(1, -30, 0, 6), UDim2.new(0, 22, 0, 22), C.red, function()
				App.call("cancelScout", { pid = a.pid })
				App.go("Scouting", { filters = filters }, true)
			end, { TextSize = 11 })
		else
			UI.text(slot, "Свободно", UDim2.new(), UDim2.new(1, 0, 1, 0), { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.dim })
		end
	end
	UI.text(asC, "Наймите скаута, чтобы получить больше слотов и ускорить изучение игроков. Изученные игроки показывают точные навыки и потенциал.", UDim2.new(0, 10, 0, d.slots * 40 + 10), UDim2.new(1, -20, 0, 90), { TextWrapped = true, TextTruncate = Enum.TextTruncate.None, TextSize = 12, TextColor3 = C.sub, TextYAlignment = Enum.TextYAlignment.Top })
end

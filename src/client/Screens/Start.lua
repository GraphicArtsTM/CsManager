-- Start: выбор команды / создание организации
return function(App, root, args)
	local UI = App.UI
	local C = UI.C
	local Util = App.Util

	App.setChrome(false)

	local function titleBlock()
		UI.text(root, "CLUTCH", UDim2.new(0, 0, 0, 40), UDim2.new(1, 0, 0, 80), { Font = UI.BOLD, TextSize = 72, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.orange })
		UI.text(root, "ESPORTS MANAGER", UDim2.new(0, 0, 0, 118), UDim2.new(1, 0, 0, 30), { Font = UI.BOLD, TextSize = 22, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.sub })
		UI.text(root, "Тактический менеджер киберспортивной команды. Соберите состав, отточите маппул и поднимитесь на вершину рейтинга!", UDim2.new(0.5, -380, 0, 156), UDim2.new(0, 760, 0, 40), { TextXAlignment = Enum.TextXAlignment.Center, TextWrapped = true, TextColor3 = C.sub, TextTruncate = Enum.TextTruncate.None })
	end

	local showMain, showPick, showCreate

	showMain = function()
		UI.clear(root)
		titleBlock()
		local function card(x, title, desc, color, fn)
			local b = UI.button(root, "", UDim2.new(0.5, x, 0, 230), UDim2.new(0, 360, 0, 220), C.panel, fn)
			UI.stroke(b, color, 2)
			UI.text(b, title, UDim2.new(0, 20, 0, 20), UDim2.new(1, -40, 0, 30), { Font = UI.BOLD, TextSize = 22, TextColor3 = color })
			UI.text(b, desc, UDim2.new(0, 20, 0, 60), UDim2.new(1, -40, 0, 140), { TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = C.sub, TextTruncate = Enum.TextTruncate.None })
		end
		card(-375, "Встать у руля команды", "Выберите одну из более чем 140 команд: от хаотичных любительских коллективов до киберспортивной элиты — и пройдите с ней путь от начала до конца.", C.blueL, showPick)
		card(15, "Создать организацию", "Основайте собственную организацию в любом уголке мира и поднимитесь на вершину с самых низов: любительский состав, скромный бюджет и большие амбиции.", C.orange, showCreate)
		if args.storeOk == false then
			UI.text(root, "⚠ Сохранения недоступны: включите «Enable Studio Access to API Services» в настройках игры.", UDim2.new(0, 0, 1, -40), UDim2.new(1, 0, 0, 24), { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.yellow, TextSize = 13 })
		end
	end

	showPick = function()
		UI.clear(root)
		UI.text(root, "ВЫБОР КОМАНДЫ", UDim2.new(0, 30, 0, 16), UDim2.new(0, 400, 0, 30), { Font = UI.BOLD, TextSize = 22 })
		UI.button(root, "◀ Назад", UDim2.new(1, -150, 0, 16), UDim2.new(0, 120, 0, 30), C.panel2, showMain)
		local loading = UI.text(root, "Генерация мира...", UDim2.new(0, 0, 0.5, 0), UDim2.new(1, 0, 0, 30), { TextXAlignment = Enum.TextXAlignment.Center })
		local data = App.call("preview")
		loading:Destroy()
		if not data then
			return
		end
		local regionFilter, tierFilter = "all", "all"
		local listPanel = UI.panel(root, UDim2.new(0, 30, 0, 60), UDim2.new(0, 780, 1, -80))
		local side = UI.panel(root, UDim2.new(0, 830, 0, 60), UDim2.new(0, 420, 1, -80))
		local tableHolder = UI.frame(listPanel, UDim2.new(0, 8, 0, 44), UDim2.new(1, -16, 1, -52))

		local function showTeam(row)
			UI.clear(side)
			UI.teamBadge(side, row, UDim2.new(0, 16, 0, 16), 54)
			UI.text(side, row.name, UDim2.new(0, 82, 0, 16), UDim2.new(1, -96, 0, 26), { Font = UI.BOLD, TextSize = 20 })
			UI.text(side, row.region .. " · #" .. row.rank .. " · " .. row.difficulty, UDim2.new(0, 82, 0, 44), UDim2.new(1, -96, 0, 20), { TextColor3 = C.sub })
			UI.text(side, "Бюджет: " .. Util.money(row.balance) .. "   Репутация: " .. row.rep, UDim2.new(0, 16, 0, 84), UDim2.new(1, -32, 0, 20), { TextSize = 13 })
			local info = App.call("previewTeam", { teamId = row.id })
			if info then
				UI.title(side, "Состав", UDim2.new(0, 16, 0, 116))
				for i, p in ipairs(info.roster) do
					local y = 138 + (i - 1) * 30
					UI.flag(side, p.country, UDim2.new(0, 16, 0, y + 5))
					UI.text(side, p.nick, UDim2.new(0, 48, 0, y), UDim2.new(0, 140, 0, 26), { Font = UI.BOLD })
					UI.text(side, p.age .. " л.", UDim2.new(0, 190, 0, y), UDim2.new(0, 50, 0, 26), { TextColor3 = C.sub, TextSize = 13 })
					UI.stars(side, p.stars, UDim2.new(0, 240, 0, y + 6), 14)
					UI.stars(side, p.pot, UDim2.new(0, 320, 0, y + 6), 14, C.starPot)
				end
			end
			UI.button(side, "НАЧАТЬ КАРЬЕРУ", UDim2.new(0, 16, 1, -56), UDim2.new(1, -32, 0, 42), C.green, function()
				local h = App.call("newCareer", { mode = "team", teamId = row.id })
				if h then
					App.startCareer(h)
				end
			end, { Font = UI.BOLD, TextSize = 16 })
		end

		local function renderList()
			UI.clear(tableHolder)
			local rows = {}
			for _, r in ipairs(data.teams) do
				local ok = (regionFilter == "all" or r.regionId == regionFilter) and (tierFilter == "all" or r.difficulty == tierFilter)
				if ok then
					rows[#rows + 1] = r
				end
			end
			UI.table(tableHolder, UDim2.new(), UDim2.new(1, 0, 1, 0), {
				{ name = "#", w = 50, key = "rank" },
				{ name = "Команда", w = 260, render = function(cell, r)
					UI.teamBadge(cell, r, UDim2.new(0, 0, 0, 2), 22)
					UI.text(cell, r.name, UDim2.new(0, 28, 0, 0), UDim2.new(1, -28, 1, 0), { Font = UI.BOLD, TextSize = 13 })
				end },
				{ name = "Регион", w = 130, key = "region" },
				{ name = "Состав", w = 110, render = function(cell, r)
					UI.stars(cell, r.stars, UDim2.new(0, 0, 0, 6), 13)
				end },
				{ name = "Уровень", w = 110, key = "difficulty" },
				{ name = "Бюджет", w = 100, key = function(r)
					return Util.shortMoney(r.balance)
				end, align = "r" },
			}, rows, { onClick = showTeam })
		end

		local regions = { { id = "all", name = "Все регионы" }, { id = "EU", name = "Европа" }, { id = "CIS", name = "СНГ" }, { id = "NA", name = "Сев. Америка" }, { id = "SA", name = "Юж. Америка" }, { id = "AS", name = "Азия" }, { id = "OC", name = "Океания" } }
		local tiers = { { id = "all", name = "Любой уровень" }, { id = "Элита", name = "Элита" }, { id = "Профи", name = "Профи" }, { id = "Полупрофи", name = "Полупрофи" }, { id = "Любители", name = "Любители" } }
		UI.dropdown(listPanel, regions, "all", function(v)
			regionFilter = v
			renderList()
		end, UDim2.new(0, 8, 0, 8), UDim2.new(0, 180, 0, 28))
		UI.dropdown(listPanel, tiers, "all", function(v)
			tierFilter = v
			renderList()
		end, UDim2.new(0, 196, 0, 8), UDim2.new(0, 180, 0, 28))
		renderList()
		UI.text(side, "Выберите команду из списка слева", UDim2.new(0, 0, 0.5, -10), UDim2.new(1, 0, 0, 20), { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.sub })
	end

	showCreate = function()
		UI.clear(root)
		titleBlock()
		local data = App.call("preview")
		local p = UI.panel(root, UDim2.new(0.5, -260, 0, 220), UDim2.new(0, 520, 0, 320))
		UI.text(p, "НОВАЯ ОРГАНИЗАЦИЯ", UDim2.new(0, 20, 0, 14), UDim2.new(1, -40, 0, 24), { Font = UI.BOLD, TextSize = 18 })
		UI.text(p, "Название", UDim2.new(0, 20, 0, 56), UDim2.new(0, 120, 0, 28), { TextColor3 = C.sub })
		local name = UI.input(p, "Например, Northern Lights", UDim2.new(0, 150, 0, 56), UDim2.new(0, 340, 0, 30))
		UI.text(p, "Тег (до 4)", UDim2.new(0, 20, 0, 100), UDim2.new(0, 120, 0, 28), { TextColor3 = C.sub })
		local short = UI.input(p, "NRL", UDim2.new(0, 150, 0, 100), UDim2.new(0, 120, 0, 30))
		UI.text(p, "Страна", UDim2.new(0, 20, 0, 144), UDim2.new(0, 120, 0, 28), { TextColor3 = C.sub })
		local country = "RU"
		local opts = {}
		for _, c in ipairs((data and data.countries) or {}) do
			opts[#opts + 1] = { id = c.code, name = c.name .. " (" .. c.region .. ")" }
		end
		UI.dropdown(p, opts, country, function(v)
			country = v
		end, UDim2.new(0, 150, 0, 144), UDim2.new(0, 340, 0, 30))
		UI.text(p, "Старт: любительский состав, бюджет $75,000, минимальная инфраструктура.", UDim2.new(0, 20, 0, 190), UDim2.new(1, -40, 0, 40), { TextWrapped = true, TextColor3 = C.sub, TextSize = 13, TextTruncate = Enum.TextTruncate.None })
		UI.button(p, "◀ Назад", UDim2.new(0, 20, 1, -56), UDim2.new(0, 140, 0, 40), C.panel2, showMain)
		UI.button(p, "ОСНОВАТЬ", UDim2.new(1, -220, 1, -56), UDim2.new(0, 200, 0, 40), C.green, function()
			local h = App.call("newCareer", { mode = "custom", name = name.Text, short = short.Text, country = country })
			if h then
				App.startCareer(h)
			end
		end, { Font = UI.BOLD, TextSize = 16 })
	end

	showMain()
end

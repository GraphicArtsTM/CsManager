-- Start: главное меню, слоты сохранений, выбор команды, создание организации и менеджера
return function(App, root, args)
	local UI = App.UI
	local C = UI.C
	local Art = UI.Art
	local Util = App.Util
	local Config = require(App.Shared:WaitForChild("Config"))

	App.setChrome(false)
	local profile = args.profile or App.call("profile", nil, true) or { slots = {}, settings = {} }
	App.profile = profile

	local career = { slot = nil, mode = nil, teamId = nil, custom = nil }
	local showMenu, showSlots, showMode, showPick, showCreateTeam, showManager

	local function logo(parent, x, y, big)
		local size = big and 96 or 52
		local t = UI.text(parent, "CLUTCH", UDim2.new(0, x, 0, y), UDim2.new(1, -2 * x, 0, size + 4), { Font = Enum.Font.GothamBlack, TextSize = size, TextXAlignment = big and Enum.TextXAlignment.Left or Enum.TextXAlignment.Center, TextColor3 = Color3.new(1, 1, 1) })
		UI.gradient(t, C.accent, C.accent2, 0)
		local line = UI.frame(parent, big and UDim2.new(0, x + 4, 0, y + size + 8) or UDim2.new(0.5, -90, 0, y + size + 6), UDim2.new(0, big and 300 or 180, 0, 3), C.accent)
		UI.gradient(line, Color3.new(1, 1, 1), C.accent2:Lerp(Color3.new(1, 1, 1), 0.2), 0, 0, 0.8)
		UI.text(parent, "E S P O R T S   M A N A G E R", UDim2.new(0, big and x + 4 or x, 0, y + size + 14), UDim2.new(1, -2 * x, 0, 24), { Font = UI.BOLD, TextSize = big and 18 or 14, TextXAlignment = big and Enum.TextXAlignment.Left or Enum.TextXAlignment.Center, TextColor3 = C.text })
	end

	local function windowPanel(w, h, title)
		local p = UI.frame(root, UDim2.new(0.5, -w / 2, 0.5, -h / 2), UDim2.new(0, w, 0, h), C.panel)
		p.BackgroundTransparency = 0.04
		UI.corner(p, 12)
		UI.gradient(p, Color3.new(1, 1, 1), Color3.fromRGB(170, 176, 214), 90)
		UI.make("UIStroke", { Color = C.accent, Thickness = 1, Transparency = 0.6, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = p })
		if title then
			UI.text(p, UI.upper(title), UDim2.new(), UDim2.new(1, 0, 0, 36), { Font = UI.BOLD, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Center })
			UI.frame(p, UDim2.new(0, 0, 0, 36), UDim2.new(1, 0, 0, 1), C.line)
		end
		return p
	end

	---------------------------------------------------------------------
	-- Главное меню
	---------------------------------------------------------------------
	showMenu = function()
		UI.clear(root)
		-- логотип и меню слева
		local left = UI.frame(root, UDim2.new(0, 70, 0, 60), UDim2.new(0, 470, 0, 620))
		logo(left, 0, 0, true)
		UI.text(left, "Соберите команду мечты и выиграйте мейджор", UDim2.new(0, 4, 0, 150), UDim2.new(1, 0, 0, 22), { TextSize = 15, TextColor3 = C.sub })
		local y = 196
		local last = profile.last and profile.slots and profile.slots[profile.last]
		local function item(text, sub, fn, color, enabled, hero)
			local hgt = hero and 70 or 50
			local b = UI.button(left, "", UDim2.new(0, 0, 0, y), UDim2.new(0, 420, 0, hgt), color or C.panel2, fn)
			b.BackgroundTransparency = hero and 0 or 0.15
			local bar = UI.frame(b, UDim2.new(0, 0, 0, 0), UDim2.new(0, 5, 1, 0), hero and C.lime or C.accent)
			UI.corner(bar, 3)
			UI.text(b, text, UDim2.new(0, 22, 0, sub and 10 or 0), UDim2.new(1, -60, 0, sub and 24 or hgt), { Font = Enum.Font.GothamBlack, TextSize = hero and 20 or 16 })
			if sub then
				UI.text(b, sub, UDim2.new(0, 22, 0, 36), UDim2.new(1, -60, 0, 18), { TextSize = 12, TextColor3 = hero and Color3.fromRGB(230, 255, 220) or C.sub })
			end
			UI.text(b, "▶", UDim2.new(1, -40, 0, 0), UDim2.new(0, 28, 1, 0), { TextSize = 16, Font = UI.BOLD, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = hero and C.lime or C.accent })
			if hero then
				UI.gradient(b, Color3.fromRGB(150, 255, 160), Color3.fromRGB(40, 150, 110), 0)
				UI.shine(b)
			end
			if enabled == false then
				UI.setEnabled(b, false)
			end
			y = y + hgt + 10
		end
		if last and not last.empty then
			local info = last.info
			item("ПРОДОЛЖИТЬ", info.manager .. " · " .. info.team .. " · " .. (info.date or ""), function()
				local h = App.call("loadSlot", { slot = profile.last })
				if h then
					App.startCareer(h)
				end
			end, C.green, nil, true)
		end
		item("НОВАЯ КАРЬЕРА", "Своя команда или новая организация", function()
			showSlots("new")
		end, C.blue)
		item("ЗАГРУЗИТЬ ИГРУ", nil, function()
			showSlots("load")
		end)
		item("РЕЙТИНГ МЕНЕДЖЕРОВ", nil, function()
			App.go("Rankings", { tab = "managers", fromMenu = true })
		end)
		item("НАСТРОЙКИ", nil, App.showSettings)
		item("КАК ИГРАТЬ", nil, App.showHelp)
		local best = UI.frame(root, UDim2.new(0, 70, 1, -44), UDim2.new(0, 260, 0, 30), C.panel)
		best.BackgroundTransparency = 0.2
		UI.corner(best, 15)
		UI.text(best, "🏅  Лучший результат: " .. tostring(profile.best or 0) .. " очк.", UDim2.new(0, 14, 0, 0), UDim2.new(1, -28, 1, 0), { TextSize = 12, Font = UI.BOLD })
		-- карточки возможностей справа
		local feats = {
			{ "🏆", "144 команды", "6 регионов — от любителей до элиты", C.yellow },
			{ "♟️", "Тактика на 7 картах", "Роли, позиции, точки и стратегии", C.accent },
			{ "🤝", "Сыгранность", "Характеры, языки и мнения игроков", C.lime },
			{ "🎯", "Живые матчи", "Указания, напутствия и тайм-ауты", C.orange },
			{ "💰", "Клуб и финансы", "Спонсоры, база, персонал, владелец", C.teal },
			{ "🌍", "Мировой рейтинг", "Соревнуйтесь со всеми игроками Roblox", C.accent2 },
		}
		for i, f in ipairs(feats) do
			local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
			local card = UI.frame(root, UDim2.new(0, 640 + col * 300, 0, 120 + row * 160), UDim2.new(0, 286, 0, 146), C.panel)
			card.BackgroundTransparency = 0.12
			UI.corner(card, 12)
			UI.gradient(card, Color3.new(1, 1, 1), Color3.fromRGB(160, 166, 210), 120)
			UI.make("UIStroke", { Color = f[4], Thickness = 1, Transparency = 0.55, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = card })
			local glow = UI.frame(card, UDim2.new(0, 16, 0, 16), UDim2.new(0, 54, 0, 54), f[4])
			glow.BackgroundTransparency = 0.75
			UI.corner(glow, 14)
			UI.text(glow, f[1], UDim2.new(), UDim2.new(1, 0, 1, 0), { TextSize = 28, TextXAlignment = Enum.TextXAlignment.Center })
			UI.text(card, f[2], UDim2.new(0, 16, 0, 80), UDim2.new(1, -32, 0, 24), { Font = Enum.Font.GothamBlack, TextSize = 17 })
			UI.text(card, f[3], UDim2.new(0, 16, 0, 106), UDim2.new(1, -32, 0, 32), { TextSize = 12, TextColor3 = C.sub, TextWrapped = true, TextTruncate = Enum.TextTruncate.None, TextYAlignment = Enum.TextYAlignment.Top })
		end
		if args.storeOk == false then
			UI.text(root, "⚠ Сохранения недоступны: включите «Enable Studio Access to API Services» в настройках игры.", UDim2.new(0, 0, 1, -40), UDim2.new(1, 0, 0, 24), { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.yellow, TextSize = 13 })
		end
		App.animateIn()
	end

	---------------------------------------------------------------------
	-- Слоты сохранений
	---------------------------------------------------------------------
	showSlots = function(mode)
		UI.clear(root)
		local p = windowPanel(820, 400, mode == "new" and "Новая карьера: выберите слот" or "Загрузить игру")
		for i = 1, 3 do
			local sl = profile.slots[i] or { slot = i, empty = true }
			local x = 20 + (i - 1) * 262
			local card = UI.frame(p, UDim2.new(0, x, 0, 56), UDim2.new(0, 250, 0, 250), C.panel2)
			UI.corner(card, 6)
			UI.text(card, "СЛОТ " .. i, UDim2.new(0, 14, 0, 10), UDim2.new(1, -28, 0, 18), { Font = UI.BOLD, TextSize = 12, TextColor3 = C.sub })
			if sl.empty then
				UI.text(card, "Пусто", UDim2.new(0, 0, 0, 90), UDim2.new(1, 0, 0, 30), { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.dim, TextSize = 18 })
			else
				local info = sl.info
				UI.teamBadge(card, info, UDim2.new(0, 14, 0, 38), 48)
				UI.text(card, info.team, UDim2.new(0, 72, 0, 40), UDim2.new(1, -86, 0, 22), { Font = UI.BOLD, TextSize = 15 })
				UI.text(card, "#" .. tostring(info.rank or "-") .. " в рейтинге", UDim2.new(0, 72, 0, 64), UDim2.new(1, -86, 0, 18), { TextSize = 12, TextColor3 = C.orange })
				UI.text(card, "Менеджер: " .. info.manager, UDim2.new(0, 14, 0, 104), UDim2.new(1, -28, 0, 18), { TextSize = 13 })
				UI.text(card, info.date or "", UDim2.new(0, 14, 0, 126), UDim2.new(1, -28, 0, 18), { TextSize = 13, TextColor3 = C.sub })
				UI.text(card, "Очки менеджера: " .. tostring(info.score or 0), UDim2.new(0, 14, 0, 148), UDim2.new(1, -28, 0, 18), { TextSize = 13, TextColor3 = C.sub })
				if info.fired then
					UI.text(card, "Уволен", UDim2.new(0, 14, 0, 170), UDim2.new(1, -28, 0, 18), { TextSize = 13, TextColor3 = C.red })
				end
			end
			if mode == "new" then
				UI.button(card, sl.empty and "Начать здесь" or "Перезаписать", UDim2.new(0, 14, 1, -46), UDim2.new(1, -28, 0, 34), sl.empty and C.green or C.orange, function()
					local go = function()
						career.slot = i
						showMode()
					end
					if sl.empty then
						go()
					else
						UI.confirm("Перезаписать слот " .. i .. "? Текущая карьера в нём будет удалена.", go, "Перезаписать")
					end
				end)
			else
				local lb = UI.button(card, "Загрузить", UDim2.new(0, 14, 1, -46), UDim2.new(0.62, -14, 0, 34), C.green, function()
					local h = App.call("loadSlot", { slot = i })
					if h then
						App.startCareer(h)
					end
				end)
				local db = UI.button(card, "Удалить", UDim2.new(0.62, 6, 1, -46), UDim2.new(0.38, -20, 0, 34), C.red, function()
					UI.confirm("Удалить сохранение в слоте " .. i .. "?", function()
						local pv = App.call("deleteSlot", { slot = i })
						if pv then
							profile = pv
							App.profile = pv
							showSlots(mode)
						end
					end, "Удалить")
				end, { TextSize = 12 })
				UI.setEnabled(lb, not sl.empty)
				UI.setEnabled(db, not sl.empty)
			end
		end
		UI.button(p, "◀ Назад", UDim2.new(0, 20, 1, -54), UDim2.new(0, 140, 0, 36), C.panel2, showMenu)
	end

	---------------------------------------------------------------------
	-- Выбор режима
	---------------------------------------------------------------------
	showMode = function()
		UI.clear(root)
		local p = windowPanel(560, 260, nil)
		local function card(x, icon, title, desc, fn)
			local b = UI.button(p, "", UDim2.new(0, x, 0, 16), UDim2.new(0, 254, 0, 170), C.blue:Lerp(C.panel, 0.45), fn)
			UI.text(b, icon, UDim2.new(0, 0, 0, 16), UDim2.new(1, 0, 0, 50), { TextSize = 42, TextXAlignment = Enum.TextXAlignment.Center })
			UI.text(b, title, UDim2.new(0, 0, 0, 74), UDim2.new(1, 0, 0, 26), { Font = UI.BOLD, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Center })
			UI.text(b, desc, UDim2.new(0, 16, 0, 104), UDim2.new(1, -32, 0, 50), { TextSize = 12, TextColor3 = C.sub, TextWrapped = true, TextTruncate = Enum.TextTruncate.None, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Top })
		end
		card(18, "🎮", "Выбрать команду", "Возьмите под контроль любую из 144 команд и ведите её своим путём", function()
			career.mode = "team"
			showPick()
		end)
		card(288, "🛡️", "Создать команду", "Начните с нуля и выведите свою организацию на вершину", function()
			career.mode = "custom"
			showCreateTeam()
		end)
		UI.button(p, "◀ Назад", UDim2.new(0, 18, 1, -54), UDim2.new(0, 120, 0, 34), C.panel2, function()
			showSlots("new")
		end)
	end

	---------------------------------------------------------------------
	-- Выбор команды
	---------------------------------------------------------------------
	showPick = function()
		UI.clear(root)
		local p = windowPanel(1180, 640, "Выбор команды")
		local loading = UI.text(p, "Генерация мира...", UDim2.new(0, 0, 0.5, 0), UDim2.new(1, 0, 0, 30), { TextXAlignment = Enum.TextXAlignment.Center })
		local data = App.call("preview")
		loading:Destroy()
		if not data then
			return
		end
		local filt = { status = "all", region = "all", query = "" }
		local selected = nil
		-- фильтры
		local left = UI.frame(p, UDim2.new(0, 16, 0, 48), UDim2.new(0, 200, 1, -64))
		UI.title(left, "Поиск", UDim2.new(0, 0, 0, 0))
		local search = UI.input(left, "Название команды", UDim2.new(0, 0, 0, 20), UDim2.new(1, 0, 0, 30))
		local listHolder = UI.frame(p, UDim2.new(0, 230, 0, 48), UDim2.new(0, 520, 1, -64))
		local side = UI.frame(p, UDim2.new(0, 764, 0, 48), UDim2.new(0, 400, 1, -110), C.panel2)
		UI.corner(side, 4)
		local cont

		local renderList, showTeam
		local filterBtns = {}
		local function filterGroup(y, title, key, options)
			UI.title(left, title, UDim2.new(0, 0, 0, y))
			filterBtns[key] = {}
			for i, o in ipairs(options) do
				local b = UI.button(left, o[2], UDim2.new(0, 0, 0, y + 20 + (i - 1) * 30), UDim2.new(1, 0, 0, 27), filt[key] == o[1] and C.blue or C.panel2, function()
					filt[key] = o[1]
					for id, bb in pairs(filterBtns[key]) do
						bb.BackgroundColor3 = (id == o[1]) and C.blue or C.panel2
					end
					renderList()
				end, { TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left })
				UI.pad(b, 8)
				filterBtns[key][o[1]] = b
			end
		end
		filterGroup(64, "Статус", "status", { { "all", "Все" }, { "Профи", "Профессиональные" }, { "Полупрофи", "Полупрофессиональные" }, { "Любители", "Любительские" }, { "Элита", "Элита (топ-16)" } })
		filterGroup(236, "Регион", "region", { { "all", "Все" }, { "EU", "Европа" }, { "CIS", "СНГ" }, { "NA", "Сев. Америка" }, { "SA", "Юж. Америка" }, { "AS", "Азия" }, { "OC", "Океания" } })

		showTeam = function(row)
			selected = row
			UI.clear(side)
			UI.teamBadge(side, row, UDim2.new(0, 14, 0, 14), 44)
			UI.text(side, row.name, UDim2.new(0, 68, 0, 14), UDim2.new(1, -150, 0, 24), { Font = UI.BOLD, TextSize = 18 })
			local info = App.call("previewTeam", { teamId = row.id })
			if not info then
				return
			end
			UI.flag(side, info.country, UDim2.new(1, -40, 0, 18), 26, 18)
			UI.text(side, info.countryName, UDim2.new(1, -150, 0, 14), UDim2.new(0, 104, 0, 18), { TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right })
			UI.text(side, info.region, UDim2.new(1, -150, 0, 32), UDim2.new(0, 104, 0, 16), { TextSize = 11, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Right })
			local function kv(x, y, k, v)
				UI.text(side, k, UDim2.new(0, x, 0, y), UDim2.new(0, 180, 0, 14), { TextSize = 10, TextColor3 = C.sub, Font = UI.BOLD })
				UI.text(side, v, UDim2.new(0, x, 0, y + 14), UDim2.new(0, 180, 0, 18), { TextSize = 13 })
			end
			kv(14, 72, "МИРОВОЙ РЕЙТИНГ", "#" .. tostring(info.rank) .. " · " .. tostring(info.points or 0) .. " очк.")
			kv(200, 72, "РЕПУТАЦИЯ", info.rep)
			kv(14, 110, "СТАТУС", info.status)
			kv(200, 110, "ФИНАНСЫ", info.finance .. " (" .. Util.shortMoney(info.balance) .. ")")
			UI.title(side, "Игроки", UDim2.new(0, 14, 0, 156), UDim2.new(0, 180, 0, 16))
			UI.title(side, "Персонал", UDim2.new(0, 210, 0, 156), UDim2.new(0, 180, 0, 16))
			for i, pl in ipairs(info.roster) do
				local y = 178 + (i - 1) * 40
				UI.avatar(side, pl.id, UDim2.new(0, 14, 0, y), 32)
				UI.text(side, pl.nick, UDim2.new(0, 52, 0, y), UDim2.new(0, 140, 0, 18), { TextSize = 13, TextColor3 = C.blueL })
				UI.stars(side, pl.stars, UDim2.new(0, 52, 0, y + 18), 12)
			end
			for i, st in ipairs(info.staff) do
				local y = 178 + (i - 1) * 40
				UI.text(side, st.nick, UDim2.new(0, 210, 0, y), UDim2.new(0, 180, 0, 18), { TextSize = 13, TextColor3 = C.blueL })
				UI.text(side, st.role, UDim2.new(0, 210, 0, y + 17), UDim2.new(0, 110, 0, 16), { TextSize = 10, TextColor3 = C.sub })
				UI.stars(side, st.stars, UDim2.new(0, 322, 0, y + 19), 12)
			end
			UI.setEnabled(cont, true)
			renderList()
		end

		renderList = function()
			UI.clear(listHolder)
			local q = string.lower(filt.query or "")
			local rows = {}
			for _, r in ipairs(data.teams) do
				local ok = (filt.region == "all" or r.regionId == filt.region) and (filt.status == "all" or r.difficulty == filt.status)
				if ok and q ~= "" and not string.find(string.lower(r.name), q, 1, true) then
					ok = false
				end
				if ok then
					r._highlight = selected and selected.id == r.id
					rows[#rows + 1] = r
				end
			end
			UI.table(listHolder, UDim2.new(), UDim2.new(1, 0, 1, 0), {
				{ name = "", w = 28, render = function(cell, r)
					local ring = UI.frame(cell, UDim2.new(0, 2, 0, 6), UDim2.new(0, 16, 0, 16))
					UI.corner(ring, 8)
					UI.stroke(ring, C.sub, 1.5)
					if selected and selected.id == r.id then
						local dot = UI.frame(ring, UDim2.new(0, 4, 0, 4), UDim2.new(0, 8, 0, 8), C.text)
						UI.corner(dot, 4)
					end
				end },
				{ name = "Команда", w = 250, render = function(cell, r)
					UI.teamBadge(cell, r, UDim2.new(0, 0, 0, 2), 24)
					UI.text(cell, r.name, UDim2.new(0, 32, 0, 0), UDim2.new(1, -32, 1, 0), { TextSize = 13 })
				end },
				{ name = "Рейтинг", w = 80, key = function(r)
					return "#" .. r.rank
				end },
				{ name = "Состав", w = 90, render = function(cell, r)
					UI.stars(cell, r.stars, UDim2.new(0, 0, 0, 8), 12)
				end },
				{ name = "Страна", w = 60, render = function(cell, r)
					UI.flag(cell, r.country, UDim2.new(0, 6, 0, 6), 24, 16)
				end },
			}, rows, { rowHeight = 28, onClick = showTeam })
		end
		search.FocusLost:Connect(function()
			filt.query = search.Text
			renderList()
		end)
		search:GetPropertyChangedSignal("Text"):Connect(function()
			filt.query = search.Text
			renderList()
		end)
		UI.text(side, "Выберите команду из списка", UDim2.new(0, 0, 0.5, -10), UDim2.new(1, 0, 0, 20), { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.sub })
		UI.button(p, "Назад", UDim2.new(0, 764, 1, -52), UDim2.new(0, 190, 0, 38), C.panel2, showMode)
		cont = UI.button(p, "Продолжить", UDim2.new(0, 974, 1, -52), UDim2.new(0, 190, 0, 38), C.green, function()
			if selected then
				career.teamId = selected.id
				career.country = selected.country
				showManager()
			end
		end, { Font = UI.BOLD })
		UI.setEnabled(cont, false)
		renderList()
	end

	---------------------------------------------------------------------
	-- Создание организации
	---------------------------------------------------------------------
	showCreateTeam = function()
		UI.clear(root)
		local data = App.call("preview")
		local p = windowPanel(640, 520, "Новая организация")
		local c = career.custom or { name = "", short = "", country = "RU", emblem = "🐺", color = 1 }
		career.custom = c
		UI.text(p, "Название", UDim2.new(0, 24, 0, 60), UDim2.new(0, 120, 0, 30), { TextColor3 = C.sub })
		local name = UI.input(p, "Например, Северное Сияние", UDim2.new(0, 160, 0, 60), UDim2.new(0, 450, 0, 32), c.name)
		UI.text(p, "Тег (до 4)", UDim2.new(0, 24, 0, 104), UDim2.new(0, 120, 0, 30), { TextColor3 = C.sub })
		local short = UI.input(p, "NRL", UDim2.new(0, 160, 0, 104), UDim2.new(0, 120, 0, 32), c.short)
		UI.text(p, "Страна", UDim2.new(0, 24, 0, 148), UDim2.new(0, 120, 0, 30), { TextColor3 = C.sub })
		local opts = {}
		for _, cc in ipairs((data and data.countries) or {}) do
			opts[#opts + 1] = { id = cc.code, name = cc.name .. " (" .. cc.region .. ")" }
		end
		UI.dropdown(p, opts, c.country, function(v)
			c.country = v
		end, UDim2.new(0, 160, 0, 148), UDim2.new(0, 450, 0, 32))
		UI.text(p, "Эмблема", UDim2.new(0, 24, 0, 194), UDim2.new(0, 120, 0, 30), { TextColor3 = C.sub })
		local EMB = { "🐺", "🦅", "🐉", "🦈", "🦊", "🐻", "⚔️", "🛡️", "👑", "🔥", "⚡", "💀", "🚀", "⭐", "🎯", "🦁" }
		local embBtns = {}
		for i, e in ipairs(EMB) do
			local col = (i - 1) % 8
			local row = math.floor((i - 1) / 8)
			local b = UI.button(p, e, UDim2.new(0, 160 + col * 56, 0, 194 + row * 54), UDim2.new(0, 50, 0, 48), c.emblem == e and C.blue or C.panel2, function()
				c.emblem = e
				for ee, bb in pairs(embBtns) do
					bb.BackgroundColor3 = ee == e and C.blue or C.panel2
				end
			end, { TextSize = 26 })
			embBtns[e] = b
		end
		UI.text(p, "Старт: любительский состав, бюджет $75,000, минимальная инфраструктура. Самый сложный и самый интересный путь.", UDim2.new(0, 24, 0, 312), UDim2.new(1, -48, 0, 40), { TextWrapped = true, TextColor3 = C.sub, TextSize = 13, TextTruncate = Enum.TextTruncate.None })
		UI.button(p, "Назад", UDim2.new(0, 24, 1, -58), UDim2.new(0, 160, 0, 40), C.panel2, showMode)
		UI.button(p, "Далее: менеджер", UDim2.new(1, -224, 1, -58), UDim2.new(0, 200, 0, 40), C.green, function()
			c.name = name.Text
			c.short = short.Text
			if #c.name < 2 then
				UI.toast("Введите название организации", C.red)
				return
			end
			career.country = c.country
			showManager()
		end, { Font = UI.BOLD })
	end

	---------------------------------------------------------------------
	-- Создание менеджера
	---------------------------------------------------------------------
	showManager = function()
		UI.clear(root)
		local data = App.call("preview")
		local p = windowPanel(1000, 600, "Создайте своего менеджера")
		local m = career.manager or {
			name = "",
			nation = career.country or "RU",
			avatar = { skin = 2, hair = 1, hairColor = 3, eyes = 1, nose = 1, mouth = 1, beard = 0, shirt = 0 },
			preset = "average",
			skills = { tactical = 10, mental = 10, motivation = 10, discipline = 10, youngsters = 10, judgingAbility = 10, judgingPotential = 10 },
		}
		career.manager = m
		local PRESETS = { { "great", "Великолепные", 15, "×0.7 очков" }, { "good", "Хорошие", 12, "×0.85 очков" }, { "average", "Средние", 10, "×1.0 очков" }, { "poor", "Слабые", 7, "×1.25 очков" }, { "bad", "Плохие", 5, "×1.5 очков" } }
		local TOTAL = { great = 105, good = 87, average = 70, poor = 52, bad = 35 }

		-- нация
		UI.title(p, "Гражданство", UDim2.new(0, 16, 0, 48))
		local natList = UI.scroll(p, UDim2.new(0, 16, 0, 70), UDim2.new(0, 260, 1, -136), 1)
		local natBtns = {}
		for i, cc in ipairs((data and data.countries) or {}) do
			local b = UI.make("TextButton", { Size = UDim2.new(1, -8, 0, 28), BackgroundColor3 = cc.code == m.nation and C.blue or C.panel2, BorderSizePixel = 0, Text = "", LayoutOrder = i, Parent = natList })
			UI.flag(b, cc.code, UDim2.new(0, 8, 0, 6), 24, 16)
			UI.text(b, cc.name, UDim2.new(0, 40, 0, 0), UDim2.new(1, -44, 1, 0), { TextSize = 13 })
			natBtns[cc.code] = b
			b.MouseButton1Click:Connect(function()
				m.nation = cc.code
				for code, bb in pairs(natBtns) do
					bb.BackgroundColor3 = code == cc.code and C.blue or C.panel2
				end
			end)
		end

		-- внешность
		local face = UI.frame(p, UDim2.new(0, 296, 0, 52), UDim2.new(0, 110, 0, 110))
		local function redrawFace()
			UI.clear(face)
			UI.avatar(face, m.avatar, UDim2.new(), 110)
		end
		redrawFace()
		UI.title(p, "Имя", UDim2.new(0, 420, 0, 52))
		local nameBox = UI.input(p, "Ваше имя", UDim2.new(0, 420, 0, 72), UDim2.new(0, 560, 0, 32), m.name)
		local function swatches(x, y, title, list, key)
			UI.title(p, title, UDim2.new(0, x, 0, y), UDim2.new(0, 240, 0, 16))
			for i, col in ipairs(list) do
				local b = UI.button(p, "", UDim2.new(0, x + (i - 1) * 30, 0, y + 20), UDim2.new(0, 26, 0, 26), col, function()
					m.avatar[key] = i
					redrawFace()
				end)
				UI.stroke(b, C.line, 1)
			end
		end
		swatches(420, 116, "Цвет кожи", UI.Art.SKIN, "skin")
		swatches(700, 116, "Цвет волос", UI.Art.HAIR, "hairColor")
		local function stepper(x, y, title, key, count, zeroBased, names)
			UI.title(p, title, UDim2.new(0, x, 0, y), UDim2.new(0, 200, 0, 16))
			local lbl = UI.text(p, "", UDim2.new(0, x, 0, y + 18), UDim2.new(0, 130, 0, 26), { TextSize = 13 })
			local function upd()
				local v = m.avatar[key] or (zeroBased and 0 or 1)
				lbl.Text = names and names[v + (zeroBased and 1 or 0)] or (title .. " " .. tostring(v + (zeroBased and 1 or 0)))
			end
			upd()
			local function step(d)
				local v = (m.avatar[key] or (zeroBased and 0 or 1)) + d
				local lo, hi = zeroBased and 0 or 1, zeroBased and count - 1 or count
				if v < lo then
					v = hi
				elseif v > hi then
					v = lo
				end
				m.avatar[key] = v
				upd()
				redrawFace()
			end
			UI.button(p, "◀", UDim2.new(0, x + 136, 0, y + 18), UDim2.new(0, 26, 0, 26), C.blue, function()
				step(-1)
			end, { TextSize = 11 })
			UI.button(p, "▶", UDim2.new(0, x + 166, 0, y + 18), UDim2.new(0, 26, 0, 26), C.blue, function()
				step(1)
			end, { TextSize = 11 })
		end
		stepper(296, 176, "Причёска", "hair", UI.Art.HAIR_STYLES, true, { "Лысый", "Короткая", "Длинная", "Ирокез", "Кудри", "Ёжик" })
		stepper(296, 226, "Борода", "beard", UI.Art.BEARD_STYLES, true, { "Нет", "Щетина", "Борода", "Эспаньолка" })
		stepper(520, 176, "Глаза", "eyes", UI.Art.EYES_STYLES, false)
		stepper(520, 226, "Нос", "nose", UI.Art.NOSE_STYLES, false)
		stepper(744, 176, "Рот", "mouth", UI.Art.MOUTH_STYLES, false)
		stepper(744, 226, "Одежда", "shirt", 6, true)

		-- навыки
		local skillArea = UI.frame(p, UDim2.new(0, 296, 0, 286), UDim2.new(0, 690, 0, 250))
		local renderSkills
		renderSkills = function()
			UI.clear(skillArea)
			UI.title(skillArea, "Стартовые навыки", UDim2.new(0, 0, 0, 0))
			for i, pr in ipairs(PRESETS) do
				local b = UI.button(skillArea, "", UDim2.new(0, 0, 0, 22 + (i - 1) * 42), UDim2.new(0, 170, 0, 36), m.preset == pr[1] and C.blue or C.panel2, function()
					m.preset = pr[1]
					for k in pairs(m.skills) do
						m.skills[k] = pr[3]
					end
					renderSkills()
				end)
				UI.text(b, pr[2], UDim2.new(0, 10, 0, 2), UDim2.new(1, -20, 0, 18), { TextSize = 13, Font = UI.BOLD })
				UI.text(b, pr[4], UDim2.new(0, 10, 0, 18), UDim2.new(1, -20, 0, 14), { TextSize = 10, TextColor3 = C.sub })
			end
			local used = 0
			for _, v in pairs(m.skills) do
				used = used + v
			end
			local pool = TOTAL[m.preset] - used
			UI.text(skillArea, "Свободные очки: " .. pool, UDim2.new(0, 190, 0, 0), UDim2.new(0, 300, 0, 18), { TextSize = 12, TextColor3 = pool > 0 and C.green or C.sub })
			for i, sk in ipairs(Config.STAFF_SKILLS) do
				local col = (i - 1) % 2
				local row = math.floor((i - 1) / 2)
				local x, y = 190 + col * 250, 22 + row * 54
				UI.text(skillArea, sk.name, UDim2.new(0, x, 0, y), UDim2.new(0, 240, 0, 16), { TextSize = 12 })
				UI.skillBox(skillArea, { lo = m.skills[sk.id], hi = m.skills[sk.id] }, UDim2.new(0, x, 0, y + 18), UDim2.new(0, 150, 0, 26))
				UI.button(skillArea, "−", UDim2.new(0, x + 156, 0, y + 18), UDim2.new(0, 28, 0, 26), C.panel2, function()
					if m.skills[sk.id] > 1 then
						m.skills[sk.id] = m.skills[sk.id] - 1
						renderSkills()
					end
				end)
				UI.button(skillArea, "+", UDim2.new(0, x + 188, 0, y + 18), UDim2.new(0, 28, 0, 26), C.panel2, function()
					if pool > 0 and m.skills[sk.id] < 20 then
						m.skills[sk.id] = m.skills[sk.id] + 1
						renderSkills()
					end
				end)
			end
		end
		renderSkills()

		UI.button(p, "Назад", UDim2.new(1, -440, 1, -54), UDim2.new(0, 200, 0, 40), C.panel2, function()
			m.name = nameBox.Text
			if career.mode == "custom" then
				showCreateTeam()
			else
				showPick()
			end
		end)
		UI.button(p, "НАЧАТЬ ИГРУ", UDim2.new(1, -220, 1, -54), UDim2.new(0, 200, 0, 40), C.green, function()
			m.name = nameBox.Text
			if #m.name < 2 then
				UI.toast("Введите имя менеджера", C.red)
				return
			end
			local req = { slot = career.slot or 1, manager = m }
			if career.mode == "custom" then
				req.mode = "custom"
				req.name = career.custom.name
				req.short = career.custom.short
				req.country = career.custom.country
				req.emblem = career.custom.emblem
			else
				req.mode = "team"
				req.teamId = career.teamId
			end
			local h = App.call("newCareer", req)
			if h then
				App.startCareer(h)
			end
		end, { Font = UI.BOLD, TextSize = 16 })
	end

	showMenu()
end

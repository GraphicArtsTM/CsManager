-- Scouting: поиск игроков и персонала, фильтры, задания скаутов
return function(App, root, args)
	local UI = App.UI
	local C = UI.C
	local Util = App.Util
	local Config = require(App.Shared:WaitForChild("Config"))
	local QuickProfile = require(script.Parent.Parent:WaitForChild("QuickProfile"))
	local tab = args.tab or "players"
	local f = args.filters or { region = "all", language = "all", mentality = "all", nations = {}, attPos = {}, defPos = {}, roles = {}, sort = "ability", maxAge = 99, query = "" }

	local function reload(newF, newTab)
		App.go("Scouting", { tab = newTab or tab, filters = newF or f }, true)
	end

	-- активные фильтры (счётчик)
	local active = 0
	for _, k in ipairs({ "shortlisted", "interested", "benched", "free" }) do
		if f[k] then
			active = active + 1
		end
	end
	active = active + #(f.nations or {}) + #(f.attPos or {}) + #(f.defPos or {}) + #(f.roles or {})
	for _, k in ipairs({ "region", "language", "mentality" }) do
		if f[k] and f[k] ~= "all" then
			active = active + 1
		end
	end

	local top = UI.panel(root, UDim2.new(0, 10, 0, 6), UDim2.new(0, 1000, 0, 44))
	UI.button(top, "👥 Игроки", UDim2.new(0, 8, 0, 7), UDim2.new(0, 140, 0, 30), tab == "players" and C.blue or C.panel2, function()
		reload(nil, "players")
	end, { TextSize = 13 })
	UI.button(top, "🧑‍🏫 Персонал", UDim2.new(0, 154, 0, 7), UDim2.new(0, 140, 0, 30), tab == "staff" and C.blue or C.panel2, function()
		reload({ region = "all", language = "all", nations = {}, roles = {}, query = "" }, "staff")
	end, { TextSize = 13 })
	local search = UI.input(top, "Поиск по нику", UDim2.new(0, 310, 0, 7), UDim2.new(0, 200, 0, 30), f.query)
	search.FocusLost:Connect(function()
		f.query = search.Text
		reload()
	end)
	if tab == "players" then
		local sorts = { { id = "ability", name = "По умению" }, { id = "potential", name = "По потенциалу" }, { id = "age", name = "По возрасту" }, { id = "value", name = "По стоимости" } }
		UI.dropdown(top, sorts, f.sort or "ability", function(v)
			f.sort = v
			reload()
		end, UDim2.new(0, 520, 0, 7), UDim2.new(0, 140, 0, 30), { TextSize = 12 })
		local ages = { { id = 99, name = "Любой возраст" }, { id = 21, name = "До 21" }, { id = 24, name = "До 24" }, { id = 28, name = "До 28" } }
		UI.dropdown(top, ages, f.maxAge or 99, function(v)
			f.maxAge = v
			reload()
		end, UDim2.new(0, 666, 0, 7), UDim2.new(0, 120, 0, 30), { TextSize = 12 })
	end

	local d
	if tab == "players" then
		d = App.call("scouting", f)
	else
		d = App.call("scoutStaff", f)
	end
	if not d then
		return
	end

	---------------------------------------------------------------------
	-- окно фильтров
	---------------------------------------------------------------------
	local function openFilters()
		local box, close = UI.modal("Фильтры", 900, 560)
		local nf = {}
		for k, v in pairs(f) do
			nf[k] = type(v) == "table" and Util.copy(v) or v
		end
		local function listToggle(key, id, on)
			nf[key] = nf[key] or {}
			local i = table.find(nf[key], id)
			if on and not i then
				table.insert(nf[key], id)
			elseif not on and i then
				table.remove(nf[key], i)
			end
		end
		local left = UI.frame(box, UDim2.new(), UDim2.new(0, 500, 1, -48))
		local function dd(y, label, opts, key)
			UI.text(left, string.upper(label), UDim2.new(0, 0, 0, y), UDim2.new(0, 240, 0, 14), { TextSize = 10, Font = UI.BOLD, TextColor3 = C.sub })
			UI.dropdown(left, opts, nf[key] or "all", function(v)
				nf[key] = v
			end, UDim2.new(0, 0, 0, y + 16), UDim2.new(0, 480, 0, 26), { TextSize = 12 })
		end
		local regions = { { id = "all", name = "Все" }, { id = "EU", name = "Европа" }, { id = "CIS", name = "СНГ" }, { id = "NA", name = "Сев. Америка" }, { id = "SA", name = "Юж. Америка" }, { id = "AS", name = "Азия" }, { id = "OC", name = "Океания" } }
		dd(0, "Регион", regions, "region")
		local langs = { { id = "all", name = "Любой" } }
		for _, l in ipairs(d.languages or {}) do
			langs[#langs + 1] = l
		end
		dd(48, "Язык", langs, "language")
		local y = 96
		if tab == "players" then
			local ments = { { id = "all", name = "Любой" } }
			for _, m in ipairs(Config.MENTALITY) do
				ments[#ments + 1] = { id = m, name = Config.MENTALITY_NAME[m] }
			end
			dd(96, "Менталитет", ments, "mentality")
			y = 146
		end
		UI.text(left, "ОБЩИЕ ФИЛЬТРЫ", UDim2.new(0, 0, 0, y), UDim2.new(0, 240, 0, 14), { TextSize = 10, Font = UI.BOLD, TextColor3 = C.sub })
		local general = { { "shortlisted", "В шортлисте" }, { "interested", "Заинтересованы" }, { "free", "Свободные агенты" } }
		if tab == "players" then
			table.insert(general, 3, { "benched", "В запасе у своей команды" })
		end
		for i, g in ipairs(general) do
			local col = (i - 1) % 2
			local row = math.floor((i - 1) / 2)
			UI.checkbox(left, g[2], nf[g[1]] == true, function(v)
				nf[g[1]] = v or nil
			end, UDim2.new(0, col * 240, 0, y + 18 + row * 24), 230)
		end
		y = y + 18 + math.ceil(#general / 2) * 24 + 10
		if tab == "players" then
			UI.text(left, "ЛУЧШАЯ ПОЗИЦИЯ В АТАКЕ", UDim2.new(0, 0, 0, y), UDim2.new(0, 240, 0, 14), { TextSize = 10, Font = UI.BOLD, TextColor3 = C.sub })
			UI.text(left, "ЛУЧШАЯ ПОЗИЦИЯ В ЗАЩИТЕ", UDim2.new(0, 240, 0, y), UDim2.new(0, 240, 0, 14), { TextSize = 10, Font = UI.BOLD, TextColor3 = C.sub })
			for i, pos in ipairs(Config.ATT_POSITIONS) do
				UI.checkbox(left, Config.POSITION_NAME[pos], table.find(nf.attPos or {}, pos) ~= nil, function(v)
					listToggle("attPos", pos, v)
				end, UDim2.new(0, 0, 0, y + 16 + (i - 1) * 22), 230)
			end
			for i, pos in ipairs(Config.DEF_POSITIONS) do
				UI.checkbox(left, Config.POSITION_NAME[pos], table.find(nf.defPos or {}, pos) ~= nil, function(v)
					listToggle("defPos", pos, v)
				end, UDim2.new(0, 240, 0, y + 16 + (i - 1) * 22), 230)
			end
			y = y + 16 + 4 * 22 + 8
			UI.text(left, "РОЛИ", UDim2.new(0, 0, 0, y), UDim2.new(0, 240, 0, 14), { TextSize = 10, Font = UI.BOLD, TextColor3 = C.sub })
			local roles = { { "iglPrimary", "Основной IGL" }, { "sniperPrimary", "Основной снайпер" }, { "iglSecondary", "Второй IGL" }, { "sniperSecondary", "Второй снайпер" }, { "iglNone", "Без роли IGL" }, { "sniperNone", "Без роли снайпера" } }
			for i, r in ipairs(roles) do
				local col = (i - 1) % 2
				local row = math.floor((i - 1) / 2)
				UI.checkbox(left, r[2], table.find(nf.roles or {}, r[1]) ~= nil, function(v)
					listToggle("roles", r[1], v)
				end, UDim2.new(0, col * 240, 0, y + 16 + row * 22), 230)
			end
		else
			UI.text(left, "ЛУЧШАЯ ДОЛЖНОСТЬ", UDim2.new(0, 0, 0, y), UDim2.new(0, 240, 0, 14), { TextSize = 10, Font = UI.BOLD, TextColor3 = C.sub })
			for i, r in ipairs(Config.STAFF_ROLES) do
				local col = (i - 1) % 2
				local row = math.floor((i - 1) / 2)
				UI.checkbox(left, r.name, table.find(nf.roles or {}, r.id) ~= nil, function(v)
					listToggle("roles", r.id, v)
				end, UDim2.new(0, col * 240, 0, y + 16 + row * 22), 230)
			end
		end
		-- страны
		UI.text(box, "СТРАНЫ", UDim2.new(0, 520, 0, 0), UDim2.new(0, 200, 0, 14), { TextSize = 10, Font = UI.BOLD, TextColor3 = C.sub })
		local nl = UI.scroll(box, UDim2.new(0, 520, 0, 18), UDim2.new(0, 348, 1, -70), 1)
		for i, n in ipairs(d.nations or {}) do
			local row = UI.frame(nl, nil, UDim2.new(1, -8, 0, 26), (i % 2 == 0) and C.rowAlt or C.row)
			row.LayoutOrder = i
			UI.checkbox(row, "", table.find(nf.nations or {}, n.code) ~= nil, function(v)
				listToggle("nations", n.code, v)
			end, UDim2.new(0, 6, 0, 2), 320)
			UI.flag(row, n.code, UDim2.new(0, 30, 0, 6), 22, 14)
			UI.text(row, n.name, UDim2.new(0, 60, 0, 0), UDim2.new(1, -66, 1, 0), { TextSize = 12 })
		end
		UI.button(box, "Сбросить фильтры", UDim2.new(0, 0, 1, -36), UDim2.new(0, 220, 0, 34), C.panel2, function()
			close()
			reload({ region = "all", language = "all", mentality = "all", nations = {}, attPos = {}, defPos = {}, roles = {}, sort = f.sort, maxAge = 99, query = "" })
		end)
		UI.button(box, "Применить", UDim2.new(1, -220, 1, -36), UDim2.new(0, 220, 0, 34), C.green, function()
			close()
			reload(nf)
		end, { Font = UI.BOLD })
	end
	UI.button(top, "⚙ Фильтры" .. (active > 0 and (" (" .. active .. ")") or ""), UDim2.new(0, 800, 0, 7), UDim2.new(0, 100, 0, 30), active > 0 and C.orange or C.panel2, openFilters, { TextSize = 12 })
	UI.button(top, "Сбросить", UDim2.new(0, 906, 0, 7), UDim2.new(0, 86, 0, 30), C.panel2, function()
		reload({ region = "all", language = "all", mentality = "all", nations = {}, attPos = {}, defPos = {}, roles = {}, sort = f.sort, maxAge = 99, query = "" })
	end, { TextSize = 12 })

	---------------------------------------------------------------------
	-- таблица
	---------------------------------------------------------------------
	local _, listC = UI.panel(root, UDim2.new(0, 10, 0, 56), UDim2.new(0, 1000, 1, -62), (tab == "players" and "Игроки" or "Персонал") .. " (" .. d.total .. ")")
	if tab == "players" then
		UI.table(listC, UDim2.new(0, 6, 0, 0), UDim2.new(1, -12, 1, -6), {
			{ name = "Игрок", w = 150, render = function(cell, r)
				UI.avatar(cell, r.id, UDim2.new(0, 0, 0, 2), 24)
				UI.text(cell, r.nick, UDim2.new(0, 30, 0, 0), UDim2.new(1, -30, 1, 0), { Font = UI.BOLD, TextSize = 13 })
			end },
			{ name = "Нац.", w = 34, render = function(cell, r)
				UI.flag(cell, r.country, UDim2.new(0, 0, 0, 7), 22, 14)
			end },
			{ name = "Команда", w = 140, render = function(cell, r)
				if r.teamId then
					UI.text(cell, r.team or "", UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 1, 0), { TextSize = 12 })
				else
					UI.text(cell, "Свободный агент", UDim2.new(), UDim2.new(1, 0, 1, 0), { TextSize = 12, TextColor3 = C.green })
				end
			end },
			{ name = "Возр.", w = 40, key = "age", align = "c" },
			{ name = "Умение", w = 80, render = function(cell, r)
				UI.starRange(cell, r.stars, UDim2.new(0, 0, 0, 7), 13)
			end },
			{ name = "Потенциал", w = 80, render = function(cell, r)
				UI.starRange(cell, r.pot, UDim2.new(0, 0, 0, 7), 13, C.starPot)
			end },
			{ name = "Репутация", w = 100, key = "rep" },
			{ name = "Стоимость", w = 84, key = function(r)
				return Util.shortMoney(r.value)
			end, align = "r" },
			{ name = "Зарплата", w = 74, key = function(r)
				return r.salary and Util.shortMoney(r.salary) or "—"
			end, align = "r" },
			{ name = "Контракт", w = 90, key = function(r)
				return r.expiry or "—"
			end, align = "r" },
			{ name = "", w = 30, render = function(cell, r)
				UI.button(cell, r.shortlisted and "★" or "☆", UDim2.new(0, 2, 0, 2), UDim2.new(0, 24, 0, 22), C.panel2, function(b)
					local res = App.call("shortlist", { pid = r.id })
					if res then
						b.Text = res.on and "★" or "☆"
					end
				end, { TextColor3 = C.yellow })
			end },
			{ name = "", w = 86, render = function(cell, r)
				if r.known >= 100 then
					UI.text(cell, "✓ Изучен", UDim2.new(0, 6, 0, 0), UDim2.new(1, -6, 1, 0), { TextColor3 = C.green, TextSize = 12 })
				elseif r.scouting then
					UI.text(cell, "⏳ " .. r.scouting .. " дн.", UDim2.new(0, 6, 0, 0), UDim2.new(1, -6, 1, 0), { TextColor3 = C.yellow, TextSize = 12 })
				else
					UI.button(cell, "🔍 Скаут", UDim2.new(0, 4, 0, 2), UDim2.new(0, 78, 0, 22), C.blue, function()
						if App.act("scout", { pid = r.id }, "Скаут отправлен") then
							reload()
						end
					end, { TextSize = 11 })
				end
			end },
		}, d.rows, { rowHeight = 28, onClick = function(r)
			QuickProfile.open(App, r.id)
		end })
	else
		UI.table(listC, UDim2.new(0, 6, 0, 0), UDim2.new(1, -12, 1, -6), {
			{ name = "Специалист", w = 150, render = function(cell, r)
				UI.avatar(cell, r.id, UDim2.new(0, 0, 0, 2), 24)
				UI.text(cell, r.nick, UDim2.new(0, 30, 0, 0), UDim2.new(1, -30, 1, 0), { Font = UI.BOLD, TextSize = 13 })
			end },
			{ name = "Нац.", w = 34, render = function(cell, r)
				UI.flag(cell, r.country, UDim2.new(0, 0, 0, 7), 22, 14)
			end },
			{ name = "Команда", w = 140, key = function(r)
				return r.team and r.team.name or "Свободен"
			end, color = function(r)
				return r.team and C.text or C.green
			end },
			{ name = "Возр.", w = 40, key = "age", align = "c" },
			{ name = "Лучшая должность", w = 150, key = "bestRoleName" },
			{ name = "Умение", w = 80, render = function(cell, r)
				UI.stars(cell, r.stars, UDim2.new(0, 0, 0, 7), 13)
			end },
			{ name = "Потенциал", w = 80, render = function(cell, r)
				UI.stars(cell, r.pot or r.stars, UDim2.new(0, 0, 0, 7), 13, C.starPot)
			end },
			{ name = "Репутация", w = 100, key = "rep" },
			{ name = "Зарплата", w = 80, key = function(r)
				return Util.shortMoney(r.salary)
			end, align = "r" },
			{ name = "", w = 30, render = function(cell, r)
				UI.button(cell, r.shortlisted and "★" or "☆", UDim2.new(0, 2, 0, 2), UDim2.new(0, 24, 0, 22), C.panel2, function(b)
					local res = App.call("staffShortlist", { sid = r.id })
					if res then
						b.Text = res.on and "★" or "☆"
					end
				end, { TextColor3 = C.yellow })
			end },
			{ name = "", w = 90, render = function(cell, r)
				UI.button(cell, "Профиль", UDim2.new(0, 4, 0, 2), UDim2.new(0, 80, 0, 22), C.blue, function()
					App.go("StaffProfile", { sid = r.id })
				end, { TextSize = 11 })
			end },
		}, d.rows, { rowHeight = 28, onClick = function(r)
			App.go("StaffProfile", { sid = r.id })
		end })
	end

	-- задания скаутов
	local _, asC = UI.panel(root, UDim2.new(0, 1020, 0, 6), UDim2.new(0, 250, 1, -12), "Задания скаутов")
	local assignments = d.assignments or {}
	if tab == "staff" then
		local sd = App.call("scouting", { mode = "short" }, true)
		assignments = sd and sd.assignments or {}
		d.slots = sd and sd.slots or 2
	end
	for i = 1, d.slots or 2 do
		local a = assignments[i]
		local slot = UI.frame(asC, UDim2.new(0, 10, 0, (i - 1) * 40), UDim2.new(1, -20, 0, 34), C.panel2)
		UI.corner(slot, 4)
		if a then
			UI.text(slot, a.nick .. " | " .. a.days .. " дн.", UDim2.new(0, 10, 0, 0), UDim2.new(1, -46, 1, 0), { TextSize = 13 })
			UI.button(slot, "✕", UDim2.new(1, -30, 0, 6), UDim2.new(0, 22, 0, 22), C.red, function()
				App.call("cancelScout", { pid = a.pid })
				reload()
			end, { TextSize = 11 })
		else
			UI.text(slot, "Свободно", UDim2.new(), UDim2.new(1, 0, 1, 0), { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.dim })
		end
	end
	UI.text(asC, "Изученные скаутом игроки показывают точные навыки и потенциал. Нажмите на строку, чтобы открыть быстрый профиль.", UDim2.new(0, 10, 0, (d.slots or 2) * 40 + 10), UDim2.new(1, -20, 0, 90), { TextWrapped = true, TextTruncate = Enum.TextTruncate.None, TextSize = 12, TextColor3 = C.sub, TextYAlignment = Enum.TextYAlignment.Top })
end

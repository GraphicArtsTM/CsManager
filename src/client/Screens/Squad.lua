-- Squad: состав, роли команды, язык, сыгранность, проблемы и трансферы
return function(App, root)
	local UI = App.UI
	local C = UI.C
	local Util = App.Util
	local QuickProfile = require(script.Parent.Parent:WaitForChild("QuickProfile"))
	local d = App.call("squad")
	if not d then
		return
	end

	local STATUS = { Star = "Звезда", Regular = "Основной", Rotation = "Ротация" }
	local BURN_COL = { fresh = C.green, tired = C.yellow, exhausted = C.orange, burnout = C.red }
	local function opDot(cell, v, text)
		local col = v > 0 and C.green or (v < 0 and C.red or C.dim)
		local dot = UI.frame(cell, UDim2.new(0, 12, 0, 9), UDim2.new(0, 12, 0, 12), col)
		UI.corner(dot, 6)
	end

	-- таблица состава
	local left = UI.panel(root, UDim2.new(0, 10, 0, 6), UDim2.new(0, 930, 0, 290))
	UI.table(left, UDim2.new(0, 6, 0, 4), UDim2.new(1, -12, 1, -8), {
		{ name = "", w = 44, render = function(cell, r)
			local up = UI.button(cell, "▲", UDim2.new(0, 0, 0, 5), UDim2.new(0, 19, 0, 20), C.panel2, function()
				if App.call("swapRoster", { i = r.idx, j = r.idx - 1 }) then
					App.reload()
				end
			end, { TextSize = 9 })
			local dn = UI.button(cell, "▼", UDim2.new(0, 21, 0, 5), UDim2.new(0, 19, 0, 20), C.panel2, function()
				if App.call("swapRoster", { i = r.idx, j = r.idx + 1 }) then
					App.reload()
				end
			end, { TextSize = 9 })
			up.Visible = r.idx > 1
			dn.Visible = r.idx < #d.players
		end },
		{ name = "Игрок", w = 132, render = function(cell, r)
			UI.frame(cell, UDim2.new(0, 0, 0, 5), UDim2.new(0, 3, 0, 20), r.starter and C.green or C.dim)
			UI.avatar(cell, r.id, UDim2.new(0, 7, 0, 2), 26)
			UI.text(cell, r.nick, UDim2.new(0, 38, 0, 0), UDim2.new(1, -38, 1, 0), { Font = UI.BOLD, TextSize = 13 })
		end },
		{ name = "Нац.", w = 30, render = function(cell, r)
			UI.flag(cell, r.country, UDim2.new(0, 0, 0, 8), 22, 14)
		end },
		{ name = "Возр.", w = 34, key = "age", align = "c" },
		{ name = "Умение", w = 74, render = function(cell, r)
			UI.starRange(cell, r.stars, UDim2.new(0, 0, 0, 8), 13)
		end },
		{ name = "Потенциал", w = 74, render = function(cell, r)
			UI.starRange(cell, r.pot, UDim2.new(0, 0, 0, 8), 13, C.starPot)
		end },
		{ name = "Поз.", w = 46, render = function(cell, r)
			local a = UI.frame(cell, UDim2.new(0, 0, 0, 7), UDim2.new(0, 18, 0, 16), C.blue)
			UI.corner(a, 8)
			UI.text(a, r.bestDef or "?", UDim2.new(), UDim2.new(1, 0, 1, 0), { TextSize = 10, Font = UI.BOLD, TextXAlignment = Enum.TextXAlignment.Center })
			local b = UI.frame(cell, UDim2.new(0, 21, 0, 7), UDim2.new(0, 18, 0, 16), C.orange)
			UI.corner(b, 8)
			UI.text(b, r.bestAtt or "?", UDim2.new(), UDim2.new(1, 0, 1, 0), { TextSize = 10, Font = UI.BOLD, TextXAlignment = Enum.TextXAlignment.Center })
		end },
		{ name = "Статус", w = 66, key = function(r)
			return STATUS[r.status] or "-"
		end },
		{ name = "Зарплата", w = 62, key = function(r)
			return Util.shortMoney(r.salary or 0)
		end, align = "r" },
		{ name = "Контракт", w = 80, key = "expiry", align = "r" },
		{ name = "Роли", w = 52, render = function(cell, r)
			local x = 4
			local ICON = { igl = { "C", C.yellow }, igl2 = { "C2", C.yellow:Lerp(C.panel, 0.4) }, sniper = { "S", C.teal }, sniper2 = { "S2", C.teal:Lerp(C.panel, 0.4) } }
			for _, role in ipairs(r.roles or {}) do
				local ic = ICON[role]
				local b = UI.frame(cell, UDim2.new(0, x, 0, 7), UDim2.new(0, 20, 0, 16), ic[2])
				UI.corner(b, 8)
				UI.text(b, ic[1], UDim2.new(), UDim2.new(1, 0, 1, 0), { TextSize = 9, Font = UI.BOLD, TextColor3 = C.bg, TextXAlignment = Enum.TextXAlignment.Center })
				x = x + 22
			end
		end },
		{ name = "Форма", w = 66, key = function(r)
			return r.burnout and r.burnout.text or "-"
		end, color = function(r)
			return BURN_COL[r.burnout and r.burnout.id] or C.sub
		end },
		{ name = "Настр.", w = 36, render = function(cell, r)
			local col = r.mood > 60 and C.green or (r.mood > 35 and C.yellow or C.red)
			local dot = UI.frame(cell, UDim2.new(0, 8, 0, 8), UDim2.new(0, 14, 0, 14), col)
			UI.corner(dot, 7)
		end },
		{ name = "Карты", w = 40, render = function(cell, r)
			opDot(cell, r.opMapsV or 0)
		end },
		{ name = "Поз.", w = 40, render = function(cell, r)
			opDot(cell, r.opPosV or 0)
		end },
		{ name = "Роли", w = 40, render = function(cell, r)
			opDot(cell, r.opRolesV or 0)
		end },
	}, d.players, { rowHeight = 30, onClick = function(r)
		QuickProfile.open(App, r.id)
	end })

	-- трансферы и проблемы
	local _, trC = UI.panel(root, UDim2.new(0, 10, 0, 302), UDim2.new(0, 930, 0, 120), "Трансферы в процессе")
	if #d.transfers == 0 then
		UI.text(trC, "Сейчас нет входящих или исходящих трансферов", UDim2.new(0, 14, 0, 0), UDim2.new(1, -28, 0, 22), { TextSize = 12, TextColor3 = C.sub })
	end
	local tl = UI.scroll(trC, UDim2.new(0, 8, 0, 0), UDim2.new(1, -16, 1, -6), 1)
	for i, t in ipairs(d.transfers) do
		local row = UI.frame(tl, nil, UDim2.new(1, -8, 0, 24), (i % 2 == 0) and C.rowAlt or C.row)
		row.LayoutOrder = i
		UI.text(row, t.nick, UDim2.new(0, 8, 0, 0), UDim2.new(0, 150, 1, 0), { TextSize = 12, Font = UI.BOLD })
		UI.text(row, t.kind, UDim2.new(0, 170, 0, 0), UDim2.new(0, 300, 1, 0), { TextSize = 12 })
		UI.text(row, t.info, UDim2.new(1, -220, 0, 0), UDim2.new(0, 210, 1, 0), { TextSize = 12, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Right })
	end
	local _, isC = UI.panel(root, UDim2.new(0, 10, 0, 428), UDim2.new(0, 930, 1, -434), "Проблемы состава")
	if #d.issues == 0 then
		UI.text(isC, "Проблем в составе нет", UDim2.new(0, 14, 0, 0), UDim2.new(1, -28, 0, 22), { TextSize = 12, TextColor3 = C.green })
	end
	local il = UI.scroll(isC, UDim2.new(0, 8, 0, 0), UDim2.new(1, -16, 1, -6), 1)
	for i, it in ipairs(d.issues) do
		local row = UI.frame(il, nil, UDim2.new(1, -8, 0, 24), (i % 2 == 0) and C.rowAlt or C.row)
		row.LayoutOrder = i
		UI.frame(row, UDim2.new(0, 0, 0, 0), UDim2.new(0, 3, 1, 0), it.sev >= 3 and C.red or (it.sev == 2 and C.orange or C.yellow))
		UI.text(row, it.nick, UDim2.new(0, 10, 0, 0), UDim2.new(0, 170, 1, 0), { TextSize = 12, Font = UI.BOLD })
		UI.text(row, it.text, UDim2.new(0, 190, 0, 0), UDim2.new(0, 500, 1, 0), { TextSize = 12 })
		if it.expiry then
			UI.text(row, it.expiry, UDim2.new(1, -170, 0, 0), UDim2.new(0, 160, 1, 0), { TextSize = 12, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Right })
		end
	end

	-- правая панель
	local right = UI.panel(root, UDim2.new(0, 950, 0, 6), UDim2.new(0, 320, 1, -12))
	UI.text(right, "ЗВЁЗДЫ В СОСТАВЕ", UDim2.new(0, 0, 0, 8), UDim2.new(1, 0, 0, 14), { TextSize = 10, Font = UI.BOLD, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Center })
	UI.bar(right, d.stars / d.maxStars, C.green, UDim2.new(0, 40, 0, 26), UDim2.new(1, -80, 0, 8))
	for i = 0, d.maxStars do
		UI.text(right, tostring(i), UDim2.new(0, 40 + (240 * i / d.maxStars) - 6, 0, 36), UDim2.new(0, 12, 0, 14), { TextSize = 10, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Center })
	end

	local ROLE_INFO = {
		{ "igl", "Капитан (IGL)", "leadership", "Лидерство", "iglPref" },
		{ "igl2", "Второй капитан", "leadership", "Лидерство", "iglPref" },
		{ "sniper", "Снайпер", "snipers", "Снайперки", "sniperPref" },
		{ "sniper2", "Второй снайпер", "snipers", "Снайперки", "sniperPref" },
	}
	local PREF = { primary = { "Основная", C.green }, secondary = { "Вторичная", C.yellow }, none = { "Нет", C.sub } }
	local function openRole(info)
		local box, close = UI.modal(info[2], 520, 360)
		UI.text(box, "ИГРОК", UDim2.new(0, 0, 0, 0), UDim2.new(0, 160, 0, 16), { TextSize = 10, Font = UI.BOLD, TextColor3 = C.sub })
		UI.text(box, "ЖЕЛАЕМАЯ РОЛЬ", UDim2.new(0, 190, 0, 0), UDim2.new(0, 120, 0, 16), { TextSize = 10, Font = UI.BOLD, TextColor3 = C.sub })
		UI.text(box, string.upper(info[4]), UDim2.new(0, 310, 0, 0), UDim2.new(0, 80, 0, 16), { TextSize = 10, Font = UI.BOLD, TextColor3 = C.sub })
		local y = 20
		for _, r in ipairs(d.players) do
			if r.starter then
				local row = UI.frame(box, UDim2.new(0, 0, 0, y), UDim2.new(1, 0, 0, 38), C.panel2)
				UI.corner(row, 3)
				UI.avatar(row, r.id, UDim2.new(0, 6, 0, 4), 30)
				UI.text(row, r.nick, UDim2.new(0, 44, 0, 0), UDim2.new(0, 140, 1, 0), { TextSize = 13 })
				local pref = PREF[r[info[5]]] or PREF.none
				UI.text(row, pref[1], UDim2.new(0, 190, 0, 0), UDim2.new(0, 110, 1, 0), { TextSize = 12, TextColor3 = pref[2] })
				UI.text(row, tostring(r[info[3]]), UDim2.new(0, 310, 0, 0), UDim2.new(0, 60, 1, 0), { TextSize = 13, Font = UI.BOLD })
				local current = d.roles[info[1]] and d.roles[info[1]].id == r.id
				UI.button(row, current and "✓ Выбран" or "Выбрать", UDim2.new(1, -96, 0, 5), UDim2.new(0, 88, 0, 28), current and C.greenD or C.blue, function()
					if App.act("setRole", { pid = r.id, role = info[1] }, nil, true) then
						close()
						App.reload()
					end
				end, { TextSize = 12 })
				y = y + 42
			end
		end
		if info[1] == "igl2" or info[1] == "sniper2" then
			UI.button(box, "Очистить", UDim2.new(0, 0, 1, -34), UDim2.new(0.48, 0, 0, 32), C.panel2, function()
				App.call("clearRole", { role = info[1] })
				close()
				App.reload()
			end)
		end
		UI.button(box, "Готово", UDim2.new(0.52, 0, 1, -34), UDim2.new(0.48, 0, 0, 32), C.green, close)
	end

	UI.text(right, "РОЛИ КОМАНДЫ", UDim2.new(0, 0, 0, 60), UDim2.new(1, 0, 0, 14), { TextSize = 10, Font = UI.BOLD, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Center })
	for i, info in ipairs(ROLE_INFO) do
		local y = 80 + (i - 1) * 44
		local who = d.roles[info[1]]
		if who then
			UI.avatar(right, who.id, UDim2.new(0, 12, 0, y + 2), 34)
		else
			local e = UI.frame(right, UDim2.new(0, 12, 0, y + 2), UDim2.new(0, 34, 0, 34), C.panel2)
			UI.corner(e, 17)
		end
		UI.text(right, string.upper(info[2]), UDim2.new(0, 54, 0, y + 2), UDim2.new(0, 170, 0, 14), { TextSize = 10, TextColor3 = C.sub, Font = UI.BOLD })
		UI.text(right, who and who.nick or "—", UDim2.new(0, 54, 0, y + 17), UDim2.new(0, 170, 0, 18), { TextSize = 13, Font = UI.BOLD })
		UI.button(right, "Выбрать", UDim2.new(1, -86, 0, y + 6), UDim2.new(0, 74, 0, 28), C.blue, function()
			openRole(info)
		end, { TextSize = 12 })
	end

	-- сыгранность и язык
	local cy = 262
	UI.text(right, "СЫГРАННОСТЬ", UDim2.new(0, 0, 0, cy), UDim2.new(1, 0, 0, 14), { TextSize = 10, Font = UI.BOLD, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Center })
	local coh = d.cohesion
	local cohText = coh >= 75 and "Отличная" or (coh >= 55 and "Хорошая" or (coh >= 35 and "Средняя" or "Слабая"))
	UI.text(right, cohText, UDim2.new(0, 12, 0, cy + 18), UDim2.new(0, 80, 0, 16), { TextSize = 12, TextColor3 = coh >= 55 and C.green or C.yellow })
	UI.bar(right, coh / 100, coh >= 55 and C.green or C.yellow, UDim2.new(0, 92, 0, cy + 22), UDim2.new(0, 150, 0, 8))
	UI.text(right, coh .. " / " .. d.chem.cap, UDim2.new(0, 248, 0, cy + 18), UDim2.new(0, 60, 0, 16), { TextSize = 11, TextColor3 = C.sub })
	UI.text(right, "ЯЗЫК КОМАНДЫ", UDim2.new(0, 12, 0, cy + 44), UDim2.new(0, 140, 0, 14), { TextSize = 10, Font = UI.BOLD, TextColor3 = C.sub })
	UI.text(right, d.language.name .. (d.languageAuto and " (авто)" or ""), UDim2.new(0, 12, 0, cy + 58), UDim2.new(0, 160, 0, 18), { TextSize = 13, Font = UI.BOLD })
	UI.text(right, "СР. БЕГЛОСТЬ", UDim2.new(0, 180, 0, cy + 44), UDim2.new(0, 130, 0, 14), { TextSize = 10, Font = UI.BOLD, TextColor3 = C.sub })
	UI.text(right, d.language.fluency .. "%", UDim2.new(0, 180, 0, cy + 58), UDim2.new(0, 120, 0, 18), { TextSize = 13, TextColor3 = d.language.fluency >= 70 and C.green or C.yellow })
	UI.button(right, "Выбрать язык", UDim2.new(0, 12, 0, cy + 84), UDim2.new(1, -24, 0, 28), C.blue, function()
		local box, close = UI.modal("Язык команды", 420, 380)
		local list = UI.scroll(box, UDim2.new(), UDim2.new(1, 0, 1, -40), 3)
		local opts = { { code = "auto", name = "Автоматически (лучший общий)", fluency = nil } }
		for _, l in ipairs(d.languages) do
			opts[#opts + 1] = l
		end
		for i, l in ipairs(opts) do
			local b = UI.make("TextButton", { Size = UDim2.new(1, -8, 0, 34), BackgroundColor3 = C.panel2, BorderSizePixel = 0, Text = "", LayoutOrder = i, Parent = list })
			UI.corner(b, 3)
			UI.text(b, l.name, UDim2.new(0, 10, 0, 0), UDim2.new(0.6, 0, 1, 0), { TextSize = 13 })
			if l.fluency then
				UI.text(b, l.fluency .. "% · говорят " .. l.speakers .. "/5", UDim2.new(0.55, 0, 0, 0), UDim2.new(0.45, -10, 1, 0), { TextSize = 11, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Right })
			end
			b.MouseButton1Click:Connect(function()
				App.call("setLanguage", { code = l.code })
				close()
				App.reload()
			end)
		end
		UI.button(box, "Закрыть", UDim2.new(0.5, -70, 1, -34), UDim2.new(0, 140, 0, 32), C.panel2, close)
	end, { TextSize = 12 })
	local fy = cy + 124
	for i, f in ipairs(d.factors) do
		if fy > 560 then
			break
		end
		UI.text(right, f.good and "👍" or "👎", UDim2.new(0, 12, 0, fy), UDim2.new(0, 20, 0, 18), { TextSize = 13 })
		local t = UI.text(right, f.text, UDim2.new(0, 36, 0, fy), UDim2.new(1, -48, 0, 34), { TextSize = 11, TextWrapped = true, TextTruncate = Enum.TextTruncate.None, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = f.good and C.text or C.orange })
		fy = fy + 36
	end
end

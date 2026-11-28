-- PreMatch: подготовка к матчу — сравнение команд, шансы, прогноз рейтинга и вето карт
return function(App, root)
	local UI = App.UI
	local C = UI.C
	local Util = App.Util
	local d = App.call("matchStart")
	if not d then
		UI.text(root, "Сегодня нет матча", UDim2.new(0, 20, 0, 20), UDim2.new(1, -40, 0, 30))
		return
	end
	App.setChrome(true)
	local pre = d.pre
	local v = d.veto
	local CENTER = Enum.TextXAlignment.Center
	local RIGHT = Enum.TextXAlignment.Right

	local function pct(x)
		return math.floor(x * 100 + 0.5) .. "%"
	end
	local function probColor(p)
		return p >= 0.5 and C.green or C.red
	end

	---------------------------------------------------------------------
	-- Левая панель: сравнение команд
	---------------------------------------------------------------------
	local left = UI.panel(root, UDim2.new(0, 10, 0, 6), UDim2.new(0, 740, 0, 592))
	local cols = { 14, 466 }
	local refs = { d.user, d.opp }
	local probs = { pre.winProb, 1 - pre.winProb }
	for ti = 1, 2 do
		local x = cols[ti]
		local ref = refs[ti]
		local align = ti == 1 and Enum.TextXAlignment.Left or RIGHT
		local head = UI.frame(left, UDim2.new(0, x, 0, 10), UDim2.new(0, 260, 0, 30))
		local bx = ti == 1 and 0 or 230
		UI.teamBadge(head, ref, UDim2.new(0, bx, 0, 0), 30)
		UI.text(head, "#" .. tostring(ref.rank or "—") .. "  " .. ref.name, UDim2.new(0, ti == 1 and 38 or 0, 0, 0), UDim2.new(0, 190, 0, 18), { Font = UI.BOLD, TextSize = 14, TextXAlignment = align })
		UI.text(head, pct(probs[ti]), UDim2.new(0, ti == 1 and 38 or 0, 0, 16), UDim2.new(0, 190, 0, 14), { TextSize = 12, Font = UI.BOLD, TextColor3 = probColor(probs[ti]), TextXAlignment = align })
		local cp = pre.comp[ti]
		local rows = {
			{ "Средний рейтинг", cp.rating and string.format("%.2f", cp.rating) or "—" },
			{ "Сыгранность", nil, cp.cohesion / 100, C.teal },
			{ "Средняя энергия", nil, cp.energy / 100, cp.energy >= 60 and C.green or C.yellow },
			{ "Среднее настроение", nil, cp.mood / 100, cp.mood >= 60 and C.green or C.yellow },
		}
		for i, r in ipairs(rows) do
			local y = 50 + (i - 1) * 30
			UI.text(left, UI.upper(r[1]), UDim2.new(0, x, 0, y), UDim2.new(0, 260, 0, 12), { TextSize = 9, TextColor3 = C.sub, TextXAlignment = align })
			if r[2] then
				UI.text(left, r[2], UDim2.new(0, x, 0, y + 12), UDim2.new(0, 260, 0, 16), { TextSize = 13, Font = UI.BOLD, TextXAlignment = align })
			else
				UI.bar(left, r[3], r[4], UDim2.new(0, x, 0, y + 16), UDim2.new(0, 260, 0, 7))
			end
		end
		UI.text(left, "ПОСЛЕДНИЕ МАТЧИ", UDim2.new(0, x, 0, 172), UDim2.new(0, 260, 0, 12), { TextSize = 9, TextColor3 = C.sub, TextXAlignment = align })
		if #cp.recent == 0 then
			UI.text(left, "нет данных", UDim2.new(0, x, 0, 186), UDim2.new(0, 260, 0, 16), { TextSize = 11, TextColor3 = C.dim, TextXAlignment = align })
		end
		for i, res in ipairs(cp.recent) do
			local cx = ti == 1 and (x + (i - 1) * 26) or (x + 260 - i * 26 + 2)
			local chip = UI.frame(left, UDim2.new(0, cx, 0, 186), UDim2.new(0, 24, 0, 16), res == "W" and C.green or C.red)
			UI.corner(chip, 3)
			UI.text(chip, res == "W" and "В" or "П", UDim2.new(), UDim2.new(1, 0, 1, 0), { TextSize = 10, Font = UI.BOLD, TextXAlignment = CENTER })
		end
		-- состав
		UI.text(left, "ИГРОК", UDim2.new(0, x, 0, 214), UDim2.new(0, 120, 0, 12), { TextSize = 9, TextColor3 = C.sub })
		UI.text(left, "УМЕНИЕ", UDim2.new(0, x + 128, 0, 214), UDim2.new(0, 80, 0, 12), { TextSize = 9, TextColor3 = C.sub })
		UI.text(left, "РЕЙТИНГ", UDim2.new(0, x + 210, 0, 214), UDim2.new(0, 50, 0, 12), { TextSize = 9, TextColor3 = C.sub, TextXAlignment = RIGHT })
		for i, p in ipairs(cp.lineup) do
			local y = 230 + (i - 1) * 26
			local row = UI.frame(left, UDim2.new(0, x - 4, 0, y), UDim2.new(0, 268, 0, 24), i % 2 == 0 and C.row or C.panel2)
			UI.corner(row, 3)
			UI.flag(row, p.country, UDim2.new(0, 6, 0, 5), 20, 13)
			UI.text(row, p.nick, UDim2.new(0, 32, 0, 0), UDim2.new(0, 96, 1, 0), { TextSize = 12, Font = UI.BOLD })
			UI.stars(row, p.stars, UDim2.new(0, 132, 0, 5), 13)
			UI.text(row, p.rating and string.format("%.2f", p.rating) or "—", UDim2.new(0, 210, 0, 0), UDim2.new(0, 52, 1, 0), { TextSize = 12, TextXAlignment = RIGHT, TextColor3 = p.rating and (p.rating >= 1 and C.green or C.text) or C.dim })
		end
	end
	-- центр: турнир
	local ti = pre.tourInfo
	UI.text(left, "🏆", UDim2.new(0, 290, 0, 10), UDim2.new(0, 160, 0, 28), { TextSize = 24, TextXAlignment = CENTER })
	UI.text(left, ti.name, UDim2.new(0, 284, 0, 42), UDim2.new(0, 172, 0, 34), { TextSize = 12, Font = UI.BOLD, TextXAlignment = CENTER, TextWrapped = true, TextTruncate = Enum.TextTruncate.None })
	UI.text(left, ti.stage, UDim2.new(0, 284, 0, 78), UDim2.new(0, 172, 0, 16), { TextSize = 11, TextColor3 = C.sub, TextXAlignment = CENTER })
	UI.text(left, (ti.online and "Онлайн" or "LAN") .. " · BO" .. d.bo, UDim2.new(0, 284, 0, 96), UDim2.new(0, 172, 0, 16), { TextSize = 11, TextXAlignment = CENTER })
	UI.text(left, ti.dates, UDim2.new(0, 284, 0, 114), UDim2.new(0, 172, 0, 14), { TextSize = 10, TextColor3 = C.sub, TextXAlignment = CENTER })
	UI.text(left, Util.money(ti.prize or 0) .. " · команд: " .. ti.teams, UDim2.new(0, 284, 0, 130), UDim2.new(0, 172, 0, 14), { TextSize = 10, TextColor3 = C.sub, TextXAlignment = CENTER })
	UI.text(left, d.seriesScore[1] .. " : " .. d.seriesScore[2], UDim2.new(0, 284, 0, 150), UDim2.new(0, 172, 0, 34), { TextSize = 26, Font = UI.BOLD, TextXAlignment = CENTER })
	UI.text(left, "ЛИЧНЫЕ ВСТРЕЧИ", UDim2.new(0, 284, 0, 372), UDim2.new(0, 172, 0, 12), { TextSize = 9, TextColor3 = C.sub, TextXAlignment = CENTER })
	local h = pre.h2h
	UI.text(left, (h.w + h.l) > 0 and (h.w .. " – " .. h.l) or "Встреч ещё не было", UDim2.new(0, 284, 0, 386), UDim2.new(0, 172, 0, 18), { TextSize = 12, Font = UI.BOLD, TextXAlignment = CENTER })

	-- прогноз рейтинга
	local fp = UI.frame(left, UDim2.new(0, 14, 0, 420), UDim2.new(1, -28, 0, 160), C.bg2)
	UI.corner(fp, 4)
	UI.text(fp, "ПРОГНОЗ РЕЙТИНГА", UDim2.new(0, 12, 0, 8), UDim2.new(0, 300, 0, 16), { TextSize = 11, Font = UI.BOLD, TextColor3 = C.yellow })
	UI.text(fp, "Сейчас", UDim2.new(0, 290, 0, 8), UDim2.new(0, 120, 0, 16), { TextSize = 10, TextColor3 = C.sub, TextXAlignment = CENTER })
	UI.text(fp, "При победе", UDim2.new(0, 420, 0, 8), UDim2.new(0, 130, 0, 16), { TextSize = 10, TextColor3 = C.green, TextXAlignment = CENTER })
	UI.text(fp, "При поражении", UDim2.new(0, 560, 0, 8), UDim2.new(0, 130, 0, 16), { TextSize = 10, TextColor3 = C.red, TextXAlignment = CENTER })
	local fcs = { pre.forecast.user, pre.forecast.opp }
	for i = 1, 2 do
		local y = 36 + (i - 1) * 56
		local ref = refs[i]
		local cp = pre.comp[i]
		UI.teamBadge(fp, ref, UDim2.new(0, 12, 0, y + 6), 28)
		UI.text(fp, ref.name, UDim2.new(0, 48, 0, y + 8), UDim2.new(0, 230, 0, 22), { TextSize = 14, Font = UI.BOLD })
		UI.text(fp, "#" .. tostring(cp.rank or "—") .. "  " .. cp.points .. " очк.", UDim2.new(0, 290, 0, y + 8), UDim2.new(0, 120, 0, 22), { TextSize = 12, TextXAlignment = CENTER })
		local function cell(x, f, col)
			local sign = f.delta >= 0 and "+" or ""
			UI.text(fp, sign .. f.delta .. " очк.", UDim2.new(0, x, 0, y), UDim2.new(0, 130, 0, 16), { TextSize = 10, TextColor3 = col, TextXAlignment = CENTER })
			UI.text(fp, "#" .. f.rank .. "  " .. f.points .. " очк.", UDim2.new(0, x, 0, y + 16), UDim2.new(0, 130, 0, 20), { TextSize = 12, Font = UI.BOLD, TextXAlignment = CENTER })
		end
		cell(420, fcs[i].win, C.green)
		cell(560, fcs[i].loss, C.red)
	end

	---------------------------------------------------------------------
	-- Правая панель: вето
	---------------------------------------------------------------------
	local right = UI.panel(root, UDim2.new(0, 760, 0, 6), UDim2.new(0, 510, 0, 592))
	local actionText = v.action == "ban" and "Ваш ход: ЗАБАНЬТЕ карту" or "Ваш ход: ВЫБЕРИТЕ карту"
	if v.phase ~= "veto" then
		actionText = "Карты определены — матч готов"
	elseif not v.userTurn then
		actionText = "Ход соперника..."
	end
	UI.text(right, actionText, UDim2.new(0, 12, 0, 8), UDim2.new(1, -150, 0, 24), { Font = UI.BOLD, TextSize = 14, TextColor3 = v.userTurn and C.yellow or C.text })
	if v.userTurn then
		UI.button(right, "Авто-вето", UDim2.new(1, -128, 0, 8), UDim2.new(0, 116, 0, 26), C.panel2, function()
			local best, bv = nil, nil
			for _, m in ipairs(v.maps) do
				if m.available then
					local val = m.own - m.opp
					if v.action == "ban" then
						val = -val
					end
					if not bv or val > bv then
						best, bv = m, val
					end
				end
			end
			if best then
				App.call("veto", { mapId = best.id })
				App.reload()
			end
		end, { TextSize = 12 })
	end
	-- слоты выбранных карт
	local logState = {}
	for _, l in ipairs(v.log) do
		logState[l.map] = l
	end
	local mapName = {}
	for _, m in ipairs(pre.board) do
		mapName[m.id] = m.name
	end
	local slots = math.max(1, d.bo)
	for i = 1, slots do
		local y = 42 + (i - 1) * 34
		local mid = v.selected[i]
		local st = mid and logState[mid]
		local who = "—"
		if st then
			who = st.action == "decider" and "Решающая" or (st.user and "Выбор: вы" or "Выбор: соперник")
		end
		local res = d.results[i]
		local slot = UI.frame(right, UDim2.new(0, 12, 0, y), UDim2.new(1, -24, 0, 30), mid and C.greenD or C.bg2)
		UI.corner(slot, 3)
		UI.text(slot, "Карта " .. i, UDim2.new(0, 10, 0, 0), UDim2.new(0, 80, 1, 0), { TextSize = 11, TextColor3 = C.sub })
		UI.text(slot, mid and mapName[mid] or "Не определена", UDim2.new(0, 90, 0, 0), UDim2.new(0, 180, 1, 0), { TextSize = 13, Font = UI.BOLD })
		UI.text(slot, res and (res.user .. " : " .. res.opp) or who, UDim2.new(1, -170, 0, 0), UDim2.new(0, 160, 1, 0), { TextSize = 11, TextXAlignment = RIGHT, TextColor3 = res and (res.user > res.opp and C.green or C.red) or C.text })
	end
	-- доска карт
	local by = 42 + slots * 34 + 8
	UI.text(right, "ВЫ · В/П · КОМФОРТ", UDim2.new(0, 12, 0, by), UDim2.new(0, 160, 0, 14), { TextSize = 9, TextColor3 = C.sub })
	UI.text(right, "КАРТА · ШАНС", UDim2.new(0, 175, 0, by), UDim2.new(0, 160, 0, 14), { TextSize = 9, TextColor3 = C.sub, TextXAlignment = CENTER })
	UI.text(right, "СОПЕРНИК · В/П · КОМФОРТ", UDim2.new(1, -172, 0, by), UDim2.new(0, 160, 0, 14), { TextSize = 9, TextColor3 = C.sub, TextXAlignment = RIGHT })
	local rowH = 40
	local function comfortColor(c)
		return c >= 65 and C.green or (c >= 45 and C.yellow or C.red)
	end
	for i, m in ipairs(pre.board) do
		local y = by + 18 + (i - 1) * (rowH + 4)
		local st = logState[m.id]
		local color = C.panel2
		local tag = nil
		if st then
			if st.action == "ban" then
				color = Color3.fromRGB(96, 42, 42)
				tag = st.user and "Бан: вы" or "Бан: соперник"
			elseif st.action == "pick" then
				color = C.greenD
				tag = st.user and "Пик: вы" or "Пик: соперник"
			elseif st.action == "decider" then
				color = C.blue
				tag = "Решающая"
			end
		end
		local avail = false
		for _, vm in ipairs(v.maps) do
			if vm.id == m.id then
				avail = vm.available
			end
		end
		local b = UI.button(right, "", UDim2.new(0, 12, 0, y), UDim2.new(1, -24, 0, rowH), color, function()
			if v.userTurn and avail then
				local res = App.call("veto", { mapId = m.id })
				if res and res.ok then
					App.reload()
				elseif res then
					UI.toast(res.err or "Нельзя", C.red)
				end
			end
		end)
		UI.text(b, tostring(m.own.w + m.own.l), UDim2.new(0, 10, 0, 0), UDim2.new(0, 24, 1, 0), { TextSize = 12 })
		UI.text(b, m.own.w .. "/" .. m.own.l, UDim2.new(0, 38, 0, 0), UDim2.new(0, 46, 1, 0), { TextSize = 12, TextColor3 = C.sub })
		UI.text(b, m.own.comfort .. "%", UDim2.new(0, 88, 0, 0), UDim2.new(0, 60, 1, 0), { TextSize = 12, Font = UI.BOLD, TextColor3 = comfortColor(m.own.comfort) })
		UI.text(b, m.name, UDim2.new(0.5, -90, 0, 3), UDim2.new(0, 180, 0, 18), { TextSize = 13, Font = UI.BOLD, TextXAlignment = CENTER })
		UI.text(b, tag or ("шанс " .. m.prob .. "%"), UDim2.new(0.5, -90, 0, 21), UDim2.new(0, 180, 0, 14), { TextSize = 10, TextXAlignment = CENTER, TextColor3 = tag and C.text or (m.prob >= 50 and C.green or C.red) })
		local oc = m.opp.lo == m.opp.hi and (m.opp.lo .. "%") or (m.opp.lo .. "–" .. m.opp.hi .. "%")
		UI.text(b, oc, UDim2.new(1, -150, 0, 0), UDim2.new(0, 70, 1, 0), { TextSize = 12, Font = UI.BOLD, TextXAlignment = RIGHT, TextColor3 = comfortColor((m.opp.lo + m.opp.hi) / 2) })
		UI.text(b, m.opp.w .. "/" .. m.opp.l, UDim2.new(1, -76, 0, 0), UDim2.new(0, 40, 1, 0), { TextSize = 12, TextColor3 = C.sub, TextXAlignment = RIGHT })
		UI.text(b, tostring(m.opp.w + m.opp.l), UDim2.new(1, -32, 0, 0), UDim2.new(0, 24, 1, 0), { TextSize = 12, TextXAlignment = RIGHT })
	end

	-- кнопки
	local canStart = v.phase == "ready" or d.phase == "between" or d.phase == "map"
	local nextIdx = #d.results + 1
	local finish = function()
		local r = App.call("matchFinish")
		if r then
			App.header = r.header
			App.showMatchSummary(r.summary)
		end
	end
	if d.phase == "done" then
		UI.button(right, "ЗАВЕРШИТЬ МАТЧ", UDim2.new(0, 12, 1, -48), UDim2.new(0.5, -18, 0, 38), C.green, finish, { Font = UI.BOLD, TextSize = 14 })
	else
		local startBtn = UI.button(right, (d.phase == "map" and "ПРОДОЛЖИТЬ КАРТУ " or "НАЧАТЬ КАРТУ ") .. nextIdx, UDim2.new(0, 12, 1, -48), UDim2.new(0.5, -18, 0, 38), C.green, function()
			App.go("Match", nil, true)
		end, { Font = UI.BOLD, TextSize = 14 })
		UI.setEnabled(startBtn, canStart)
	end
	UI.button(right, "Симулировать весь матч", UDim2.new(0.5, 6, 1, -48), UDim2.new(0.5, -18, 0, 38), C.panel2, function()
		UI.confirm("Сыграть матч без просмотра? Результат рассчитает тот же движок.", finish, "Симулировать")
	end, { TextSize = 12 })
	UI.button(right, "Тактика", UDim2.new(0, 12, 1, -88), UDim2.new(0.5, -18, 0, 32), C.panel2, function()
		App.go("Tactics")
	end, { TextSize = 12 })
	UI.button(right, "Состав", UDim2.new(0.5, 6, 1, -88), UDim2.new(0.5, -18, 0, 32), C.panel2, function()
		App.go("Squad")
	end, { TextSize = 12 })
end

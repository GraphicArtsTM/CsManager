-- Tournaments: таблица турниров с регистрацией, затратами и деталями
return function(App, root, args)
	local UI = App.UI
	local C = UI.C
	local Art = UI.Art
	local Util = App.Util
	local d = App.call("tournaments")
	if not d then
		return
	end
	local filter = args.filter or "all"
	local KIND = { league = "Лига", cup = "Кубок", major = "Мейджор", qual = "Квалификация" }
	local KIND_ICON = { league = "🏁", cup = "🏆", major = "👑", qual = "🎟️" }

	local top = UI.panel(root, UDim2.new(0, 10, 0, 6), UDim2.new(1, -20, 0, 44))
	local filters = { { "all", "Все" }, { "eligible", "Только доступные" }, { "mine", "Мои турниры" }, { "running", "Идут" }, { "finished", "Завершённые" } }
	for i, f in ipairs(filters) do
		UI.button(top, f[2], UDim2.new(0, 8 + (i - 1) * 150, 0, 7), UDim2.new(0, 144, 0, 30), filter == f[1] and C.blue or C.panel2, function()
			App.go("Tournaments", { filter = f[1] }, true)
		end, { TextSize = 13 })
	end
	UI.text(top, "🌐 онлайн — без перелёта   ·   LAN — перелёт и усталость", UDim2.new(1, -420, 0, 7), UDim2.new(0, 410, 0, 30), { TextSize = 11, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Right })

	local rows = {}
	for _, t in ipairs(d.list) do
		local ok = true
		if filter == "eligible" then
			ok = t.canRegister or t.mine
		elseif filter == "mine" then
			ok = t.mine or t.invite == "accepted"
		elseif filter == "running" then
			ok = t.status == "running"
		elseif filter == "finished" then
			ok = t.status == "finished"
		end
		if ok then
			t._highlight = t.mine
			rows[#rows + 1] = t
		end
	end

	local function showDetail(id)
		local t = App.call("tournament", { tourId = id })
		if not t then
			return
		end
		local box = UI.modal(t.name, 900, 560)
		UI.text(box, (KIND[t.kind] or "") .. " · " .. (t.region or "") .. " · старт " .. t.start .. " · призовые " .. Util.money(t.prize), UDim2.new(), UDim2.new(1, 0, 0, 18), { TextSize = 12, TextColor3 = C.sub })
		local y0 = 26
		if t.standings then
			UI.table(box, UDim2.new(0, 0, 0, y0), UDim2.new(0.5, -8, 1, -y0), {
				{ name = "#", w = 28, key = function(_, i)
					return i
				end },
				{ name = "Команда", w = 200, render = function(cell, r)
					UI.teamBadge(cell, r.team, UDim2.new(0, 0, 0, 2), 20)
					local me = r.team.id == (App.header and App.header.team.id)
					UI.text(cell, r.team.name, UDim2.new(0, 26, 0, 0), UDim2.new(1, -26, 1, 0), { TextSize = 12, Font = me and UI.BOLD or UI.FONT, TextColor3 = me and C.orange or C.text })
				end },
				{ name = "В-П", w = 50, key = function(r)
					return r.w .. "-" .. r.l
				end, align = "c" },
				{ name = "±", w = 40, key = "rd", align = "c" },
				{ name = "О", w = 30, key = "p", align = "c" },
			}, t.standings, { rowHeight = 24 })
		end
		local mx = t.standings and 0.5 or 0
		local holder = UI.frame(box, UDim2.new(mx, 4, 0, y0), UDim2.new(1 - mx, -4, 1, -y0))
		local ml = UI.scroll(holder, UDim2.new(), UDim2.new(1, 0, 1, 0), 2)
		local uid = App.header and App.header.team.id
		local lastLabel = nil
		for i, m in ipairs(t.matches) do
			if m.label ~= lastLabel then
				lastLabel = m.label
				UI.text(ml, string.upper(m.label or ""), nil, UDim2.new(1, -8, 0, 20), { TextSize = 11, Font = UI.BOLD, TextColor3 = C.sub, LayoutOrder = i * 2 - 1 })
			end
			local mine = (m.a and m.a.id == uid) or (m.b and m.b.id == uid)
			local row = UI.frame(ml, nil, UDim2.new(1, -8, 0, 26), mine and C.blue:Lerp(C.row, 0.6) or C.row)
			row.LayoutOrder = i * 2
			UI.text(row, m.date, UDim2.new(0, 6, 0, 0), UDim2.new(0, 46, 1, 0), { TextSize = 11, TextColor3 = C.dim })
			local aw = m.done and m.winner == (m.a and m.a.id)
			local bw = m.done and m.winner == (m.b and m.b.id)
			UI.text(row, m.a and m.a.name or "?", UDim2.new(0, 54, 0, 0), UDim2.new(0.5, -84, 1, 0), { TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right, Font = aw and UI.BOLD or UI.FONT, TextColor3 = aw and C.green or C.text })
			UI.text(row, m.done and m.score or ("BO" .. m.bo), UDim2.new(0.5, -28, 0, 0), UDim2.new(0, 56, 1, 0), { TextSize = 12, Font = UI.BOLD, TextXAlignment = Enum.TextXAlignment.Center })
			UI.text(row, m.b and m.b.name or "?", UDim2.new(0.5, 30, 0, 0), UDim2.new(0.5, -40, 1, 0), { TextSize = 12, Font = bw and UI.BOLD or UI.FONT, TextColor3 = bw and C.green or C.text })
		end
		if #t.matches == 0 then
			UI.text(ml, "Матчи ещё не назначены. Участники (" .. #t.teams .. "):", nil, UDim2.new(1, -8, 0, 24), { TextColor3 = C.sub, TextSize = 12 })
			for i, tm in ipairs(t.teams) do
				UI.text(ml, i .. ". " .. tm.name, nil, UDim2.new(1, -8, 0, 20), { TextSize = 12, LayoutOrder = i + 1 })
			end
		end
	end

	local function register(t, accept)
		local ok = App.act("invite", { tourId = t.id, accept = accept }, accept and "Заявка отправлена" or "Вы отказались", true)
		if ok then
			App.refreshHeader()
			App.reload()
		end
	end

	local STATUS = { running = { "Идёт", C.green }, invite = { "Регистрация", C.blueL }, upcoming = { "Скоро", C.yellow }, finished = { "Завершён", C.dim } }
	local _, tc = UI.panel(root, UDim2.new(0, 10, 0, 56), UDim2.new(1, -20, 1, -62))
	UI.table(tc, UDim2.new(0, 6, 0, 6), UDim2.new(1, -12, 1, -12), {
		{ name = "Турнир", w = 270, render = function(cell, t)
			UI.text(cell, KIND_ICON[t.kind] or "🏆", UDim2.new(0, 0, 0, 0), UDim2.new(0, 24, 1, 0), { TextSize = 16 })
			UI.text(cell, t.name, UDim2.new(0, 28, 0, 1), UDim2.new(1, -28, 0, 18), { TextSize = 12, Font = t.mine and UI.BOLD or UI.FONT, TextColor3 = t.mine and C.orange or C.text })
			local st = STATUS[t.status] or STATUS.upcoming
			UI.text(cell, st[1] .. " · " .. (KIND[t.kind] or ""), UDim2.new(0, 28, 0, 18), UDim2.new(1, -28, 0, 14), { TextSize = 10, TextColor3 = st[2] })
		end },
		{ name = "Репутация", w = 86, render = function(cell, t)
			UI.stars(cell, t.rep or 0, UDim2.new(0, 0, 0, 10), 14)
		end },
		{ name = "Площадка", w = 72, render = function(cell, t)
			if t.online then
				UI.text(cell, "🌐 онлайн", UDim2.new(), UDim2.new(1, 0, 1, 0), { TextSize = 11 })
			else
				Art.region(cell, t.regionCode, UDim2.new(0, 0, 0, 9))
				UI.text(cell, "LAN", UDim2.new(0, 34, 0, 0), UDim2.new(0, 34, 1, 0), { TextSize = 10, TextColor3 = C.sub })
			end
		end },
		{ name = "Доступ", w = 70, render = function(cell, t)
			local tag = UI.frame(cell, UDim2.new(0, 0, 0, 9), UDim2.new(0, 64, 0, 16), C.teal)
			UI.corner(tag, 3)
			UI.text(tag, t.elig, UDim2.new(), UDim2.new(1, 0, 1, 0), { TextSize = 9, Font = UI.BOLD, TextXAlignment = Enum.TextXAlignment.Center })
		end },
		{ name = "Команд", w = 54, key = "teamsCount", align = "c" },
		{ name = "Даты", w = 100, key = "dates" },
		{ name = "Призовые", w = 76, key = function(t)
			return t.prize > 0 and Util.shortMoney(t.prize) or "—"
		end, color = function()
			return C.green
		end },
		{ name = "Перелёт", w = 70, key = function(t)
			return t.travelCost > 0 and Util.shortMoney(t.travelCost) or "—"
		end, color = function(t)
			return t.travelCost > 0 and C.red or C.sub
		end },
		{ name = "Взнос", w = 56, key = function(t)
			return t.fee > 0 and Util.shortMoney(t.fee) or "—"
		end, color = function(t)
			return t.fee > 0 and C.red or C.sub
		end },
		{ name = "Дедлайн", w = 64, key = function(t)
			return t.status == "invite" and (t.deadline or "") or "—"
		end },
		{ name = "Победитель", w = 110, key = function(t)
			return t.winner or "—"
		end },
		{ name = "", w = 170, render = function(cell, t)
			if t.mine and t.status ~= "invite" then
				local ok = UI.frame(cell, UDim2.new(0, 4, 0, 4), UDim2.new(0, 156, 0, 26), C.greenD)
				UI.corner(ok, 4)
				UI.text(ok, t.status == "finished" and "✓ Сыграли" or "✓ Участвуем", UDim2.new(), UDim2.new(1, 0, 1, 0), { TextSize = 12, TextXAlignment = Enum.TextXAlignment.Center })
			elseif t.status == "invite" and t.invite == "accepted" then
				UI.button(cell, "✓ Заявлены", UDim2.new(0, 4, 0, 4), UDim2.new(0, 156, 0, 26), C.greenD, function()
					UI.confirm("Отозвать заявку на «" .. t.name .. "»?", function()
						register(t, false)
					end, "Отозвать")
				end, { TextSize = 12 })
			elseif t.canRegister and t.invite ~= "declined" then
				local label = t.kind == "qual" and "В квалификацию" or (t.invite == "pending" and "Принять приглашение" or "Записаться")
				local b = UI.button(cell, "📝 " .. label, UDim2.new(0, 4, 0, 4), UDim2.new(0, 156, 0, 26), t.conflict and C.panel2 or C.blue, function()
					if t.conflict then
						UI.alert("Нельзя записаться на «" .. t.name .. "»: даты пересекаются с «" .. t.conflict .. "», где вы уже участвуете.")
						return
					end
					local cost = t.travelCost + t.fee
					if cost > 0 then
						UI.confirm("Записаться на «" .. t.name .. "»? Ожидаемые расходы: " .. Util.money(cost) .. (t.travelCost > 0 and " (перелёт утомит игроков)" or "") .. ".", function()
							register(t, true)
						end, "Записаться")
					else
						register(t, true)
					end
				end, { TextSize = 11 })
			elseif t.invite == "declined" then
				UI.text(cell, "Отказались", UDim2.new(0, 8, 0, 0), UDim2.new(1, -8, 1, 0), { TextSize = 11, TextColor3 = C.dim })
			end
		end },
	}, rows, { rowHeight = 34, onClick = function(t)
		showDetail(t.id)
	end, empty = "Нет турниров по этому фильтру" })
end

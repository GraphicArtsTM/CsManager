-- Home: входящие (письма с отправителем, категорией, обязательным ответом), сводка команды
return function(App, root, args)
	local UI = App.UI
	local C = UI.C
	local Util = App.Util
	local data = App.call("home")
	if not data then
		return
	end

	local KIND = {
		match = { "МАТЧ", C.orange },
		invite = { "ТУРНИР", C.blueL },
		finance = { "ФИНАНСЫ", C.green },
		transfer = { "ТРАНСФЕРЫ", C.teal },
		board = { "ВЛАДЕЛЕЦ", C.yellow },
		info = { "КОМАНДА", C.sub },
	}

	-- входящие
	-- календарь недели
	local cal = UI.panel(root, UDim2.new(0, 400, 0, 6), UDim2.new(0, 870, 0, 150))
	local FOC = { mechanics = { "🔫", "Механика" }, mental = { "🧠", "Ментал" }, maps = { "🗺️", "Маппул" }, cohesion = { "🤝", "Сыгранность" }, rest = { "🌿", "Отдых" } }
	local cw = math.floor((870 - 20) / 7)
	for i, day in ipairs(data.calendar or {}) do
		local x = 10 + (i - 1) * cw
		local col = UI.frame(cal, UDim2.new(0, x, 0, 6), UDim2.new(0, cw - 6, 0, 138), day.today and C.blue:Lerp(C.panel, 0.7) or C.bg2)
		col.BackgroundTransparency = 0.2
		UI.corner(col, 4)
		UI.text(col, UI.upper(day.weekday), UDim2.new(0, 8, 0, 4), UDim2.new(1, -16, 0, 14), { TextSize = 10, Font = UI.BOLD, TextColor3 = day.today and C.yellow or C.sub })
		UI.text(col, day.date, UDim2.new(0, 8, 0, 18), UDim2.new(1, -16, 0, 14), { TextSize = 11 })
		if day.match then
			local mc = UI.frame(col, UDim2.new(0, 6, 0, 38), UDim2.new(1, -12, 0, 60), C.orange:Lerp(C.panel, 0.35))
			UI.corner(mc, 4)
			UI.text(mc, "МАТЧ · BO" .. day.match.bo, UDim2.new(0, 6, 0, 2), UDim2.new(1, -12, 0, 14), { TextSize = 9, Font = UI.BOLD })
			if day.match.opp then
				UI.teamBadge(mc, day.match.opp, UDim2.new(0, 6, 0, 20), 20)
				UI.text(mc, day.match.opp.name, UDim2.new(0, 30, 0, 18), UDim2.new(1, -36, 0, 24), { TextSize = 11, Font = UI.BOLD, TextWrapped = true, TextTruncate = Enum.TextTruncate.None })
			else
				UI.text(mc, "Соперник не определён", UDim2.new(0, 6, 0, 20), UDim2.new(1, -12, 0, 18), { TextSize = 10 })
			end
			UI.text(mc, day.match.tour, UDim2.new(0, 6, 0, 42), UDim2.new(1, -12, 0, 14), { TextSize = 9, TextColor3 = C.sub })
		else
			for k, sid in ipairs(day.sessions or {}) do
				local fo = FOC[sid] or FOC.rest
				local srow = UI.frame(col, UDim2.new(0, 6, 0, 38 + (k - 1) * 21), UDim2.new(1, -12, 0, 19), sid == "rest" and C.panel2 or C.blue:Lerp(C.panel, 0.45))
				UI.corner(srow, 3)
				UI.text(srow, fo[1] .. " " .. fo[2], UDim2.new(0, 6, 0, 0), UDim2.new(1, -12, 1, 0), { TextSize = 10 })
			end
		end
		for k, ev in ipairs(day.events or {}) do
			if k > 2 then
				break
			end
			UI.text(col, "📌 " .. ev, UDim2.new(0, 8, 0, 102 + (k - 1) * 16), UDim2.new(1, -16, 0, 15), { TextSize = 9, TextColor3 = C.yellow })
		end
	end

	local inboxP = UI.panel(root, UDim2.new(0, 10, 0, 6), UDim2.new(0, 380, 1, -12))
	UI.text(inboxP, "✉  ВХОДЯЩИЕ", UDim2.new(0, 14, 0, 6), UDim2.new(0, 200, 0, 22), { Font = UI.BOLD, TextSize = 14 })
	UI.button(inboxP, "Прочитать всё", UDim2.new(1, -124, 0, 6), UDim2.new(0, 114, 0, 22), C.panel2, function()
		App.call("readNews", { all = true }, true)
		App.refreshHeader()
		App.reload()
	end, { TextSize = 11 })
	local list = UI.scroll(inboxP, UDim2.new(0, 6, 0, 34), UDim2.new(1, -12, 1, -40), 3)

	-- письмо открывается в окне
	local detail = nil

	local renderAttach
	local ROLE_ICON = { igl = "🎙️", igl2 = "🎙️", sniper = "🎯", sniper2 = "🎯" }

	-- полный отчёт перед матчем (модальное окно)
	local function openReport(r)
		local box, close = UI.modal("Отчёт перед матчем", 900, 600)
		-- турнир
		local th = UI.frame(box, UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 0, 52), C.panel2)
		UI.corner(th, 4)
		UI.text(th, "🏆 " .. r.tour.name .. (r.tour.stage ~= "" and ("  ·  " .. r.tour.stage) or ""), UDim2.new(0, 10, 0, 4), UDim2.new(1, -20, 0, 20), { Font = UI.BOLD, TextSize = 14 })
		UI.text(th, r.tour.date .. "  ·  BO" .. r.tour.bo .. "  ·  " .. (r.tour.online and "Онлайн" or "LAN") .. "  ·  Команд: " .. r.tour.teams .. "  ·  Призовые: " .. Util.money(r.tour.prize or 0), UDim2.new(0, 10, 0, 26), UDim2.new(1, -20, 0, 18), { TextSize = 11, TextColor3 = C.sub })
		-- соперник
		local oh = UI.frame(box, UDim2.new(0, 0, 0, 60), UDim2.new(0, 300, 0, 200), C.bg2)
		UI.corner(oh, 4)
		UI.teamBadge(oh, r.opp, UDim2.new(0, 10, 0, 10), 44)
		UI.text(oh, r.opp.name, UDim2.new(0, 62, 0, 10), UDim2.new(1, -70, 0, 22), { Font = UI.BOLD, TextSize = 15 })
		UI.flag(oh, r.opp.country, UDim2.new(0, 62, 0, 36), 20, 13)
		UI.text(oh, r.countryName .. " · " .. r.regionName, UDim2.new(0, 88, 0, 33), UDim2.new(1, -96, 0, 18), { TextSize = 11, TextColor3 = C.sub })
		local facts = {
			{ "Мировой рейтинг", "#" .. tostring(r.opp.rank or "—") .. "  (" .. tostring(r.oppPoints or 0) .. " очк.)" },
			{ "Сыгранность", r.cohesion .. "%" },
			{ "Средняя энергия", r.energy .. "%" },
			{ "Личные встречи", r.h2h.w .. " – " .. r.h2h.l },
		}
		for i, f in ipairs(facts) do
			local y = 64 + (i - 1) * 24
			UI.text(oh, f[1], UDim2.new(0, 10, 0, y), UDim2.new(0.55, -10, 0, 20), { TextSize = 12, TextColor3 = C.sub })
			UI.text(oh, f[2], UDim2.new(0.55, 0, 0, y), UDim2.new(0.45, -10, 0, 20), { TextSize = 12, Font = UI.BOLD, TextXAlignment = Enum.TextXAlignment.Right })
		end
		UI.text(oh, "Последние матчи", UDim2.new(0, 10, 0, 164), UDim2.new(0, 120, 0, 20), { TextSize = 11, TextColor3 = C.sub })
		if #(r.recent or {}) == 0 then
			UI.text(oh, "нет данных", UDim2.new(0, 120, 0, 164), UDim2.new(0, 160, 0, 20), { TextSize = 11, TextColor3 = C.sub })
		end
		for i, x in ipairs(r.recent or {}) do
			local col = x.res == "W" and C.green or (x.res == "L" and C.red or C.sub)
			local chip = UI.frame(oh, UDim2.new(0, 120 + (i - 1) * 34, 0, 164), UDim2.new(0, 30, 0, 20), col)
			UI.corner(chip, 3)
			UI.text(chip, x.res == "W" and "В" or (x.res == "L" and "П" or "Н"), UDim2.new(), UDim2.new(1, 0, 1, 0), { TextSize = 11, Font = UI.BOLD, TextXAlignment = Enum.TextXAlignment.Center })
		end
		-- ожидаемая тактика
		local tp = UI.frame(box, UDim2.new(0, 0, 0, 268), UDim2.new(0, 300, 0, 236), C.bg2)
		UI.corner(tp, 4)
		UI.text(tp, "ОЖИДАЕМАЯ ТАКТИКА", UDim2.new(0, 10, 0, 6), UDim2.new(1, -20, 0, 18), { TextSize = 11, Font = UI.BOLD, TextColor3 = C.yellow })
		local tac = {
			{ "Менталитет", r.tactics.mentality },
			{ "Защита: давление", r.tactics.pushing },
			{ "Защита: стек", r.tactics.stack },
			{ "Защита: форс-бай", r.tactics.defForce },
			{ "Атака: темп", r.tactics.pace },
			{ "Атака: разброс", r.tactics.spread },
			{ "Атака: форс-бай", r.tactics.attForce },
		}
		for i, f in ipairs(tac) do
			local y = 30 + (i - 1) * 28
			UI.text(tp, f[1], UDim2.new(0, 10, 0, y), UDim2.new(0.55, -10, 0, 22), { TextSize = 12, TextColor3 = C.sub })
			UI.text(tp, f[2], UDim2.new(0.55, 0, 0, y), UDim2.new(0.45, -10, 0, 22), { TextSize = 12, Font = UI.BOLD, TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = f[2] == "Неизвестно" and C.sub or C.text })
		end
		-- состав соперника
		local lp = UI.frame(box, UDim2.new(0, 312, 0, 60), UDim2.new(1, -312, 0, 444), C.bg2)
		UI.corner(lp, 4)
		UI.text(lp, "ВЕРОЯТНЫЙ СОСТАВ", UDim2.new(0, 10, 0, 6), UDim2.new(1, -20, 0, 18), { TextSize = 11, Font = UI.BOLD, TextColor3 = C.yellow })
		local heads = { { "Игрок", 56 }, { "Умение", 216 }, { "Защ.", 316 }, { "Атк.", 362 }, { "Роли", 408 }, { "Состояние", 462 } }
		for _, h in ipairs(heads) do
			UI.text(lp, h[1], UDim2.new(0, h[2], 0, 28), UDim2.new(0, 100, 0, 16), { TextSize = 10, TextColor3 = C.sub })
		end
		for i, p in ipairs(r.lineup) do
			local y = 48 + (i - 1) * 76
			local row = UI.frame(lp, UDim2.new(0, 6, 0, y), UDim2.new(1, -12, 0, 70), i % 2 == 0 and C.row or C.panel2)
			UI.corner(row, 3)
			UI.avatar(row, p.id, UDim2.new(0, 6, 0, 8), 40)
			UI.text(row, p.nick, UDim2.new(0, 50, 0, 10), UDim2.new(0, 150, 0, 20), { Font = UI.BOLD, TextSize = 14 })
			UI.flag(row, p.country, UDim2.new(0, 50, 0, 36), 20, 13)
			UI.text(row, "настроение " .. p.mood, UDim2.new(0, 76, 0, 34), UDim2.new(0, 120, 0, 16), { TextSize = 10, TextColor3 = C.sub })
			UI.starRange(row, p.stars, UDim2.new(0, 210, 0, 26), 16)
			UI.text(row, p.bestDef or "—", UDim2.new(0, 310, 0, 24), UDim2.new(0, 40, 0, 20), { Font = UI.BOLD, TextSize = 14 })
			UI.text(row, p.bestAtt or "—", UDim2.new(0, 356, 0, 24), UDim2.new(0, 40, 0, 20), { Font = UI.BOLD, TextSize = 14 })
			local icons = ""
			for _, ro in ipairs(p.roles or {}) do
				icons = icons .. (ROLE_ICON[ro] or "")
			end
			UI.text(row, icons ~= "" and icons or "—", UDim2.new(0, 402, 0, 24), UDim2.new(0, 56, 0, 20), { TextSize = 14 })
			local bc = (p.burnout.id == "fresh" and C.green) or (p.burnout.id == "tired" and C.yellow) or C.red
			UI.text(row, p.burnout.text, UDim2.new(0, 456, 0, 24), UDim2.new(0, 100, 0, 20), { TextSize = 12, Font = UI.BOLD, TextColor3 = bc })
		end
		UI.text(box, "Аналитик: " .. (r.analyst or "нет") .. "  ·  точность данных ~" .. r.accuracy .. "%", UDim2.new(0, 0, 1, -28), UDim2.new(0.7, 0, 0, 24), { TextSize = 11, TextColor3 = C.sub })
		UI.button(box, "Закрыть", UDim2.new(1, -140, 1, -30), UDim2.new(0, 140, 0, 28), C.blue, close, { Font = UI.BOLD })
	end

	-- вложение письма: карточка игрока или отчёт перед матчем
	renderAttach = function(att)
		local card = UI.frame(detail, UDim2.new(0, 14, 0, 160), UDim2.new(1, -28, 1, -226), C.bg2)
		UI.corner(card, 4)
		if att.type == "player" then
			local d = App.call("player", { pid = att.pid }, true)
			if not d then
				UI.text(card, "Игрок больше недоступен", UDim2.new(0, 10, 0, 10), UDim2.new(1, -20, 0, 20), { TextColor3 = C.sub })
				return
			end
			local r = d.row
			UI.avatar(card, r.id, UDim2.new(0, 10, 0, 10), 56)
			UI.text(card, r.nick, UDim2.new(0, 76, 0, 8), UDim2.new(0, 200, 0, 22), { Font = UI.BOLD, TextSize = 16 })
			UI.flag(card, r.country, UDim2.new(0, 76, 0, 34), 20, 13)
			UI.text(card, r.age .. " лет · " .. (r.team or "свободный агент"), UDim2.new(0, 102, 0, 31), UDim2.new(0, 200, 0, 18), { TextSize = 11, TextColor3 = C.sub })
			UI.text(card, "Умение", UDim2.new(0, 290, 0, 6), UDim2.new(0, 80, 0, 14), { TextSize = 10, TextColor3 = C.sub })
			UI.starRange(card, r.stars, UDim2.new(0, 290, 0, 20), 14)
			UI.text(card, "Потенциал", UDim2.new(0, 290, 0, 38), UDim2.new(0, 80, 0, 14), { TextSize = 10, TextColor3 = C.sub })
			UI.starRange(card, r.pot, UDim2.new(0, 290, 0, 52), 14)
			if d.interest then
				local ic = d.interest >= 60 and C.green or (d.interest >= 35 and C.yellow or C.red)
				UI.text(card, "Интерес к вам: " .. d.interest .. "%", UDim2.new(0, 10, 0, 70), UDim2.new(0, 200, 0, 16), { TextSize = 11, Font = UI.BOLD, TextColor3 = ic })
			end
			-- сетка навыков: 3 группы в колонки
			local cw = math.floor((440 - 20) / 3)
			for gi, g in ipairs(d.skills) do
				local x = 10 + (gi - 1) * cw
				UI.text(card, UI.upper(g.name), UDim2.new(0, x, 0, 90), UDim2.new(0, cw - 6, 0, 14), { TextSize = 9, Font = UI.BOLD, TextColor3 = C.yellow })
				for si, sk in ipairs(g.skills) do
					local y = 104 + (si - 1) * 14
					UI.text(card, sk.name, UDim2.new(0, x, 0, y), UDim2.new(0, cw - 48, 0, 14), { TextSize = 10 })
					local v = sk.r.lo == sk.r.hi and tostring(sk.r.lo) or (sk.r.lo .. "-" .. sk.r.hi)
					UI.text(card, v, UDim2.new(0, x + cw - 50, 0, y), UDim2.new(0, 42, 0, 14), { TextSize = 10, Font = UI.BOLD, TextXAlignment = Enum.TextXAlignment.Right })
				end
			end
			UI.button(detail, "Открыть профиль", UDim2.new(0, 14, 1, -54), UDim2.new(1, -28, 0, 42), C.blue, function()
				App.go("Player", { pid = r.id })
			end, { Font = UI.BOLD, TextSize = 13 })
		elseif att.type == "article" then
			local r = App.call("matchReport", { id = att.reportId }, true)
			if not r then
				UI.text(card, "Статья устарела — хранятся последние 6 матчей", UDim2.new(0, 10, 0, 10), UDim2.new(1, -20, 0, 20), { TextColor3 = C.sub })
				return
			end
			UI.text(card, "📰 " .. r.tour, UDim2.new(0, 10, 0, 6), UDim2.new(0, 270, 0, 14), { TextSize = 10, TextColor3 = C.blueL })
			UI.text(card, r.title, UDim2.new(0, 10, 0, 22), UDim2.new(0, 280, 0, 34), { TextSize = 13, Font = UI.BOLD, TextWrapped = true, TextTruncate = Enum.TextTruncate.None, TextYAlignment = Enum.TextYAlignment.Top })
			UI.text(card, r.text, UDim2.new(0, 10, 0, 58), UDim2.new(0, 280, 1, -64), { TextSize = 11, TextColor3 = C.sub, TextWrapped = true, TextTruncate = Enum.TextTruncate.AtEnd, TextYAlignment = Enum.TextYAlignment.Top })
			if r.mvp then
				local mx = 300
				UI.text(card, "MVP · " .. r.mvp.nick .. " · " .. string.format("%.2f", r.mvp.rating), UDim2.new(0, mx, 0, 6), UDim2.new(0, 160, 0, 16), { TextSize = 11, Font = UI.BOLD })
				UI.avatar(card, r.mvp.id, UDim2.new(0, mx, 0, 26), 60)
				local lines = { "Убийства: " .. r.mvp.k, "Помощь: " .. r.mvp.a, "Смерти: " .. r.mvp.d }
				for i, l in ipairs(lines) do
					UI.text(card, l, UDim2.new(0, mx + 68, 0, 26 + (i - 1) * 18), UDim2.new(0, 100, 0, 16), { TextSize = 11 })
				end
				UI.text(card, (r.mvp.def or "") .. (r.mvp.att and (" · " .. r.mvp.att) or ""), UDim2.new(0, mx, 0, 92), UDim2.new(0, 160, 0, 16), { TextSize = 10, TextColor3 = C.sub })
			end
			UI.button(detail, "Отчёт о матче", UDim2.new(0, 14, 1, -54), UDim2.new(1, -28, 0, 42), C.blue, function()
				App.go("MatchReport", { id = att.reportId })
			end, { Font = UI.BOLD, TextSize = 13 })
		elseif att.type == "prematch" then
			local r = App.call("prematchReport", { tourId = att.tourId, matchId = att.matchId }, true)
			if not r then
				UI.text(card, "Отчёт устарел", UDim2.new(0, 10, 0, 10), UDim2.new(1, -20, 0, 20), { TextColor3 = C.sub })
				return
			end
			UI.teamBadge(card, r.opp, UDim2.new(0, 10, 0, 10), 48)
			UI.text(card, r.opp.name, UDim2.new(0, 68, 0, 8), UDim2.new(1, -78, 0, 22), { Font = UI.BOLD, TextSize = 16 })
			UI.text(card, r.tour.name .. " · BO" .. r.tour.bo .. " · " .. r.tour.date, UDim2.new(0, 68, 0, 32), UDim2.new(1, -78, 0, 18), { TextSize = 11, TextColor3 = C.sub })
			local facts = {
				{ "Рейтинг", "#" .. tostring(r.opp.rank or "—") },
				{ "Сыгранность", r.cohesion .. "%" },
				{ "Энергия", r.energy .. "%" },
				{ "Личные встречи", r.h2h.w .. " – " .. r.h2h.l },
				{ "Менталитет", r.tactics.mentality },
				{ "Темп атаки", r.tactics.pace },
			}
			for i, f in ipairs(facts) do
				local col = (i - 1) % 2
				local y = 70 + math.floor((i - 1) / 2) * 22
				local x = 10 + col * 220
				UI.text(card, f[1], UDim2.new(0, x, 0, y), UDim2.new(0, 110, 0, 18), { TextSize = 11, TextColor3 = C.sub })
				UI.text(card, f[2], UDim2.new(0, x + 110, 0, y), UDim2.new(0, 100, 0, 18), { TextSize = 11, Font = UI.BOLD })
			end
			UI.button(detail, "Открыть отчёт", UDim2.new(0, 14, 1, -54), UDim2.new(1, -28, 0, 42), C.blue, function()
				openReport(r)
			end, { Font = UI.BOLD, TextSize = 13 })
		end
	end

	local buttons = {}
	local function showItem(it, btn)
		local mbox = UI.modal("Входящие", 532, 500)
		detail = UI.frame(mbox, UDim2.new(0, -16, 0, -8), UDim2.new(1, 32, 1, 18))
		local head = UI.frame(detail, UDim2.new(), UDim2.new(1, 0, 0, 58), C.panel2)
		UI.text(head, "ОТ: " .. UI.upper(it.sender or (KIND[it.kind] or KIND.info)[1]) .. "  |  ПОЛУЧЕНО: " .. it.date, UDim2.new(0, 14, 0, 6), UDim2.new(1, -28, 0, 16), { TextSize = 10, TextColor3 = C.sub })
		UI.text(head, it.title, UDim2.new(0, 14, 0, 24), UDim2.new(1, -28, 0, 26), { Font = UI.BOLD, TextSize = 16 })
		UI.avatar(detail, it.kind == "board" and ("owner" .. (data.owner or "")) or (it.sender or it.kind or "x"), UDim2.new(0, 14, 0, 70), 30)
		UI.text(detail, it.sender or "Команда", UDim2.new(0, 52, 0, 76), UDim2.new(1, -66, 0, 18), { TextSize = 12, TextColor3 = C.blueL })
		local att = it.attach
		UI.text(detail, it.body, UDim2.new(0, 14, 0, 110), UDim2.new(1, -28, att and 0 or 1, att and 46 or -180), { TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, TextTruncate = Enum.TextTruncate.None, TextSize = 13 })
		if att then
			renderAttach(att)
		end
		if not it.read then
			it.read = true
			App.call("readNews", { id = it.id }, true)
			if btn then
				btn.BackgroundColor3 = C.row
			end
		end
		local function done()
			it.done = true
			it.mustRespond = false
			App.refreshHeader()
			App.reload()
		end
		local function two(t1, c1, f1, t2, c2, f2)
			UI.button(detail, t1, UDim2.new(0, 14, 1, -54), UDim2.new(0.5, -20, 0, 42), c1, f1, { Font = UI.BOLD, TextSize = 13 })
			UI.button(detail, t2, UDim2.new(0.5, 6, 1, -54), UDim2.new(0.5, -20, 0, 42), c2, f2, { Font = UI.BOLD, TextSize = 13 })
		end
		if it.action and not it.done then
			local a = it.action
			if a.type == "goals" then
				two("ОБЫЧНЫЕ ЦЕЛИ", C.blue, function()
					if App.act("commitGoals", { level = "regular" }, "Цели согласованы") then
						done()
					end
				end, "ВЫСОКИЕ ЦЕЛИ", C.orange, function()
					UI.confirm("Взять высокие цели? Бюджет больше, но владелец будет требовательнее.", function()
						if App.act("commitGoals", { level = "high" }, "Высокие цели приняты") then
							done()
						end
					end, "Беру")
				end)
			elseif a.type == "invite" then
				two("Принять приглашение", C.green, function()
					if App.act("invite", { tourId = a.tourId, accept = true }, "Приглашение принято", true) then
						done()
					end
				end, "Отказаться", C.red, function()
					if App.act("invite", { tourId = a.tourId, accept = false }, "Вы отказались от участия") then
						done()
					end
				end)
			elseif a.type == "sign" then
				two("Отозвать контракт", C.red, function()
					if App.act("sign", { kind = a.kind, id = a.id, accept = false }, "Контракт отозван") then
						done()
					end
				end, "Подписать контракт", C.blue, function()
					local ok, r = App.act("sign", { kind = a.kind, id = a.id, accept = true }, nil, true)
					if ok then
						it.done = true
						it.mustRespond = false
						App.refreshHeader()
						UI.dealSummary(r.summary or {}, function()
							App.reload()
						end)
					end
				end)
			elseif a.type == "bid" then
				two("Продать игрока", C.green, function()
					if App.act("bid", { bidId = a.bidId, accept = true }, "Игрок продан") then
						done()
					end
				end, "Отклонить", C.red, function()
					if App.act("bid", { bidId = a.bidId, accept = false }, "Предложение отклонено") then
						done()
					end
				end)
			end
		elseif it.action and it.done then
			UI.text(detail, "✓ Ответ отправлен", UDim2.new(0, 14, 1, -40), UDim2.new(1, -28, 0, 24), { TextColor3 = C.green })
		end
	end

	local firstPending, firstItem = nil, nil
	for i, it in ipairs(data.inbox) do
		local b = UI.make("TextButton", {
			Size = UDim2.new(1, -6, 0, 52),
			BackgroundColor3 = it.read and C.row or C.panel2,
			BackgroundTransparency = it.read and 0.35 or 0.1,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = "",
			LayoutOrder = i,
			Parent = list,
		})
		UI.corner(b, 6)
		UI.hoverFx(b, 6)
		local k = KIND[it.kind] or KIND.info
		UI.text(b, UI.upper(it.sender or k[1]), UDim2.new(0, 10, 0, 4), UDim2.new(1, -110, 0, 14), { TextSize = 10, TextColor3 = C.sub })
		UI.text(b, it.title, UDim2.new(0, 10, 0, 20), UDim2.new(1, -110, 0, 22), { Font = it.read and UI.FONT or UI.BOLD, TextSize = 13 })
		UI.text(b, k[1], UDim2.new(1, -100, 0, 4), UDim2.new(0, 84, 0, 14), { TextSize = 10, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Right })
		UI.frame(b, UDim2.new(1, -6, 0, 6), UDim2.new(0, 3, 0, 14), k[2])
		UI.text(b, it.date, UDim2.new(1, -100, 0, 18), UDim2.new(0, 84, 0, 14), { TextSize = 10, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Right })
		if it.mustRespond then
			local tag = UI.frame(b, UDim2.new(1, -112, 0, 33), UDim2.new(0, 104, 0, 15), C.red)
			UI.corner(tag, 3)
			UI.text(tag, "Требует ответа", UDim2.new(), UDim2.new(1, 0, 1, 0), { TextSize = 10, Font = UI.BOLD, TextXAlignment = Enum.TextXAlignment.Center })
			firstPending = firstPending or { it, b }
		elseif it.action and not it.done then
			UI.text(b, "Ждёт ответа", UDim2.new(1, -100, 0, 33), UDim2.new(0, 92, 0, 14), { TextSize = 10, TextColor3 = C.yellow, TextXAlignment = Enum.TextXAlignment.Right })
		end
		b.MouseButton1Click:Connect(function()
			showItem(it, b)
		end)
		buttons[#buttons + 1] = b
		if i == 1 then
			firstItem = { it, b }
		end
	end
	local show = firstPending
	if show then
		showItem(show[1], show[2])
	end

	-- большая карточка следующего матча по центру (как в хабе карьеры)
	local h = App.header or {}
	local nm = h.nextMatch
	local hero = UI.frame(root, UDim2.new(0, 400, 0, 162), UDim2.new(0, 520, 1, -168), C.glass)
	UI.corner(hero, 12)
	hero.ClipsDescendants = true
	UI.gradient(hero, Color3.fromRGB(70, 96, 140), Color3.fromRGB(14, 20, 32), 90)
	UI.make("UIStroke", { Color = Color3.fromRGB(150, 200, 255), Thickness = 1, Transparency = 0.7, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = hero })
	-- свет арены и диагональные блики
	local glowL = UI.frame(hero, UDim2.new(0.5, -230, 0, -160), UDim2.new(0, 460, 0, 300), Color3.fromRGB(150, 200, 255))
	glowL.BackgroundTransparency = 0.88
	UI.corner(glowL, 230)
	UI.make("UIGradient", { Transparency = NumberSequence.new(0.3, 1), Rotation = 90, Parent = glowL })
	local floorGlow = UI.frame(hero, UDim2.new(0, 0, 1, -150), UDim2.new(1, 0, 0, 150), C.orange)
	floorGlow.BackgroundTransparency = 0.82
	UI.make("UIGradient", { Transparency = NumberSequence.new(1, 0.2), Rotation = 90, Parent = floorGlow })
	if nm then
		local myTeam = h.team or { short = "?", color = { 120, 120, 120 } }
		UI.teamBadge(hero, myTeam, UDim2.new(0, 60, 0, 40), 124)
		UI.teamBadge(hero, { short = nm.oppShort, color = nm.oppColor, emblem = nm.oppEmblem }, UDim2.new(1, -184, 0, 40), 124)
		local vs = UI.text(hero, "VS", UDim2.new(0.5, -60, 0, 72), UDim2.new(0, 120, 0, 64), { Font = Enum.Font.GothamBlack, TextSize = 58, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Color3.fromRGB(200, 236, 255) })
		pcall(function()
			vs.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy, Enum.FontStyle.Italic)
		end)
		UI.text(hero, UI.upper(myTeam.short or ""), UDim2.new(0, 40, 0, 172), UDim2.new(0, 164, 0, 30), { Font = UI.BOLD, TextSize = 24, TextXAlignment = Enum.TextXAlignment.Center })
		UI.text(hero, UI.upper(nm.oppShort or ""), UDim2.new(1, -204, 0, 172), UDim2.new(0, 164, 0, 30), { Font = UI.BOLD, TextSize = 24, TextXAlignment = Enum.TextXAlignment.Center })
		local when = nm.days == 0 and "СЕГОДНЯ" or ("ЧЕРЕЗ " .. nm.days .. " ДН.")
		local title = UI.make("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 10, 0, 222),
			Size = UDim2.new(1, -20, 0, 32),
			RichText = true,
			Font = UI.BOLD,
			TextSize = 24,
			TextColor3 = C.text,
			Text = 'СЛЕДУЮЩИЙ МАТЧ — <font color="#F6C440">' .. when .. "</font>",
			Parent = hero,
		})
		UI.text(hero, (nm.tour or "") .. " — BO" .. tostring(nm.bo or 1), UDim2.new(0, 10, 0, 258), UDim2.new(1, -20, 0, 20), { TextSize = 14, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Center })
		UI.text(hero, UI.upper(nm.date or ""), UDim2.new(0, 10, 0, 280), UDim2.new(1, -20, 0, 18), { TextSize = 12, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Center })
		UI.cta(hero, h.matchToday and "К МАТЧУ  ▶" or "ТУРНИРЫ  ▶", UDim2.new(0.5, -110, 1, -78), UDim2.new(0, 220, 0, 46), function()
			App.go(h.matchToday and "PreMatch" or "Tournaments")
		end)
		title.TextXAlignment = Enum.TextXAlignment.Center
	else
		UI.text(hero, "МАТЧЕЙ ПОКА НЕТ", UDim2.new(0, 10, 0, 140), UDim2.new(1, -20, 0, 36), { TextSize = 26, Font = UI.BOLD, TextXAlignment = Enum.TextXAlignment.Center })
		UI.text(hero, "Запишитесь на турнир или примите приглашение", UDim2.new(0, 10, 0, 180), UDim2.new(1, -20, 0, 20), { TextSize = 14, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Center })
		UI.cta(hero, "ТУРНИРЫ  ▶", UDim2.new(0.5, -110, 1, -78), UDim2.new(0, 220, 0, 46), function()
			App.go("Tournaments")
		end)
	end

	-- правая колонка
	local right = UI.frame(root, UDim2.new(0, 930, 0, 162), UDim2.new(0, 340, 1, -168))
	local _, sumC = UI.panel(right, UDim2.new(), UDim2.new(1, 0, 0, 150), "Команда — " .. ((h.team and h.team.name) or ""))
	local function stat(x, y, label, value, col)
		UI.text(sumC, label, UDim2.new(0, x, 0, y), UDim2.new(0, 160, 0, 14), { TextSize = 10, TextColor3 = C.sub })
		UI.text(sumC, value, UDim2.new(0, x, 0, y + 14), UDim2.new(0, 160, 0, 20), { Font = UI.BOLD, TextSize = 14, TextColor3 = col or C.text })
	end
	stat(14, 0, "Мировой рейтинг", "#" .. tostring(data.rank or "-") .. " (" .. tostring(data.points or 0) .. ")")
	stat(176, 0, "Цели сезона", data.board.level == "high" and "Высокие" or (data.board.level == "regular" and "Обычные" or "Не выбраны"), data.board.level and C.text or C.red)
	stat(14, 38, "Сыгранность", data.cohesion .. " / " .. data.chemCap, data.cohesion >= 60 and C.green or C.yellow)
	stat(176, 38, "Очки менеджера", tostring(data.managerScore), C.orange)
	UI.button(sumC, "Доверие владельца: " .. data.board.security .. "%  →", UDim2.new(0, 14, 0, 82), UDim2.new(1, -28, 0, 28), C.panel2, function()
		App.go("Board")
	end, { TextSize = 12 })

	local _, wn = UI.panel(right, UDim2.new(0, 0, 0, 158), UDim2.new(1, 0, 1, -158), "Трансферы в мире")
	local wl = UI.scroll(wn, UDim2.new(0, 6, 0, 0), UDim2.new(1, -12, 1, -34), 2)
	if #(data.worldMoves or {}) == 0 then
		UI.text(wl, "Пока тихо — новостей нет", nil, UDim2.new(1, 0, 0, 22), { TextSize = 12, TextColor3 = C.sub })
	end
	for i, mv in ipairs(data.worldMoves or {}) do
		local row = UI.frame(wl, nil, UDim2.new(1, -6, 0, 34), (i % 2 == 0) and C.rowAlt or C.row)
		row.LayoutOrder = i
		if mv.team then
			UI.teamBadge(row, mv.team, UDim2.new(0, 4, 0, 6), 22)
		end
		UI.text(row, mv.text, UDim2.new(0, 32, 0, 2), UDim2.new(1, -36, 0, 30), { TextSize = 10, TextWrapped = true, TextTruncate = Enum.TextTruncate.None })
	end
	UI.text(wn, "💡 " .. (data.tip or ""), UDim2.new(0, 8, 1, -32), UDim2.new(1, -16, 0, 28), { TextSize = 10, TextColor3 = C.sub, TextWrapped = true, TextTruncate = Enum.TextTruncate.None })
end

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
	local cal = UI.panel(root, UDim2.new(0, 10, 0, 6), UDim2.new(1, -20, 0, 150))
	local FOC = { mechanics = { "🔫", "Механика" }, mental = { "🧠", "Ментал" }, maps = { "🗺️", "Маппул" }, cohesion = { "🤝", "Сыгранность" }, rest = { "🌿", "Отдых" } }
	local cw = math.floor((1260 - 20) / 7)
	for i, day in ipairs(data.calendar or {}) do
		local x = 10 + (i - 1) * cw
		local col = UI.frame(cal, UDim2.new(0, x, 0, 6), UDim2.new(0, cw - 6, 0, 138), day.today and C.blue:Lerp(C.panel, 0.7) or C.bg2)
		col.BackgroundTransparency = 0.2
		UI.corner(col, 4)
		UI.text(col, string.upper(day.weekday), UDim2.new(0, 8, 0, 4), UDim2.new(1, -16, 0, 14), { TextSize = 10, Font = UI.BOLD, TextColor3 = day.today and C.yellow or C.sub })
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

	local inboxP = UI.panel(root, UDim2.new(0, 10, 0, 162), UDim2.new(0, 400, 1, -168))
	UI.text(inboxP, "✉  Входящие", UDim2.new(0, 12, 0, 6), UDim2.new(0, 200, 0, 22), { Font = UI.BOLD, TextSize = 14 })
	UI.button(inboxP, "Прочитать всё", UDim2.new(1, -124, 0, 6), UDim2.new(0, 114, 0, 22), C.panel2, function()
		App.call("readNews", { all = true }, true)
		App.refreshHeader()
		App.reload()
	end, { TextSize = 11 })
	local list = UI.scroll(inboxP, UDim2.new(0, 6, 0, 34), UDim2.new(1, -12, 1, -40), 3)

	local detailP = UI.panel(root, UDim2.new(0, 420, 0, 162), UDim2.new(0, 500, 1, -168))
	local detail = UI.frame(detailP, UDim2.new(), UDim2.new(1, 0, 1, 0))

	local buttons = {}
	local function showItem(it, btn)
		UI.clear(detail)
		local head = UI.frame(detail, UDim2.new(), UDim2.new(1, 0, 0, 58), C.panel2)
		UI.text(head, "ОТ: " .. string.upper(it.sender or (KIND[it.kind] or KIND.info)[1]) .. "  |  ПОЛУЧЕНО: " .. it.date, UDim2.new(0, 14, 0, 6), UDim2.new(1, -28, 0, 16), { TextSize = 10, TextColor3 = C.sub })
		UI.text(head, it.title, UDim2.new(0, 14, 0, 24), UDim2.new(1, -28, 0, 26), { Font = UI.BOLD, TextSize = 16 })
		UI.avatar(detail, it.kind == "board" and ("owner" .. (data.owner or "")) or (it.sender or it.kind or "x"), UDim2.new(0, 14, 0, 70), 30)
		UI.text(detail, it.sender or "Команда", UDim2.new(0, 52, 0, 76), UDim2.new(1, -66, 0, 18), { TextSize = 12, TextColor3 = C.blueL })
		UI.text(detail, it.body, UDim2.new(0, 14, 0, 110), UDim2.new(1, -28, 1, -180), { TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, TextTruncate = Enum.TextTruncate.None, TextSize = 13 })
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
			BorderSizePixel = 0,
			Text = "",
			LayoutOrder = i,
			Parent = list,
		})
		UI.corner(b, 3)
		local k = KIND[it.kind] or KIND.info
		UI.text(b, string.upper(it.sender or k[1]), UDim2.new(0, 10, 0, 4), UDim2.new(1, -110, 0, 14), { TextSize = 10, TextColor3 = C.sub })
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
	local show = (args.pending and firstPending) or firstPending or firstItem
	if show then
		showItem(show[1], show[2])
	end

	-- правая колонка
	local right = UI.frame(root, UDim2.new(0, 930, 0, 162), UDim2.new(0, 340, 1, -168))
	local _, sumC = UI.panel(right, UDim2.new(), UDim2.new(1, 0, 0, 150), "Команда")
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

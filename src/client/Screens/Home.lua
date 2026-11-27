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
	local inboxP = UI.panel(root, UDim2.new(0, 10, 0, 6), UDim2.new(0, 400, 1, -12))
	UI.text(inboxP, "✉  Входящие", UDim2.new(0, 12, 0, 6), UDim2.new(0, 200, 0, 22), { Font = UI.BOLD, TextSize = 14 })
	UI.button(inboxP, "Прочитать всё", UDim2.new(1, -124, 0, 6), UDim2.new(0, 114, 0, 22), C.panel2, function()
		App.call("readNews", { all = true }, true)
		App.refreshHeader()
		App.reload()
	end, { TextSize = 11 })
	local list = UI.scroll(inboxP, UDim2.new(0, 6, 0, 34), UDim2.new(1, -12, 1, -40), 3)

	local detailP = UI.panel(root, UDim2.new(0, 420, 0, 6), UDim2.new(0, 500, 1, -12))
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
	local right = UI.frame(root, UDim2.new(0, 930, 0, 6), UDim2.new(0, 340, 1, -12))
	local _, sumC = UI.panel(right, UDim2.new(), UDim2.new(1, 0, 0, 196), "Команда")
	local function stat(x, y, label, value, col)
		UI.text(sumC, label, UDim2.new(0, x, 0, y), UDim2.new(0, 160, 0, 16), { TextSize = 11, TextColor3 = C.sub })
		UI.text(sumC, value, UDim2.new(0, x, 0, y + 16), UDim2.new(0, 160, 0, 22), { Font = UI.BOLD, TextSize = 16, TextColor3 = col or C.text })
	end
	stat(14, 0, "Мировой рейтинг", "#" .. tostring(data.rank or "-") .. " (" .. tostring(data.points or 0) .. ")")
	stat(176, 0, "Цели сезона", data.board.level == "high" and "Высокие" or (data.board.level == "regular" and "Обычные" or "Не выбраны"), data.board.level and C.text or C.red)
	stat(14, 44, "Сыгранность", data.cohesion .. " / " .. data.chemCap, data.cohesion >= 60 and C.green or C.yellow)
	stat(176, 44, "Трофеи", tostring(data.trophies))
	stat(14, 88, "Очки менеджера", tostring(data.managerScore), C.orange)
	stat(176, 88, "Баланс", Util.shortMoney(data.balance), UI.moneyColor(data.balance))
	UI.button(sumC, "Доверие владельца: " .. data.board.security .. "%  →", UDim2.new(0, 14, 0, 136), UDim2.new(1, -28, 0, 28), C.panel2, function()
		App.go("Board")
	end, { TextSize = 12 })

	local _, upC = UI.panel(right, UDim2.new(0, 0, 0, 204), UDim2.new(1, 0, 0, 214), "Ближайшие матчи")
	if #data.upcoming == 0 then
		UI.text(upC, "Нет матчей. Запишитесь на турнир!", UDim2.new(0, 14, 0, 4), UDim2.new(1, -28, 0, 22), { TextColor3 = C.sub, TextSize = 13 })
	end
	for i, m in ipairs(data.upcoming) do
		local y = (i - 1) * 30
		UI.text(upC, m.date, UDim2.new(0, 12, 0, y), UDim2.new(0, 50, 0, 28), { TextSize = 11, TextColor3 = C.sub })
		if m.opp then
			UI.teamBadge(upC, m.opp, UDim2.new(0, 62, 0, y + 3), 22)
			UI.text(upC, m.opp.name, UDim2.new(0, 90, 0, y), UDim2.new(0, 130, 0, 28), { TextSize = 12, Font = UI.BOLD })
		else
			UI.text(upC, "Соперник не определён", UDim2.new(0, 62, 0, y), UDim2.new(0, 160, 0, 28), { TextSize = 11, TextColor3 = C.dim })
		end
		UI.text(upC, "BO" .. m.bo, UDim2.new(1, -52, 0, y), UDim2.new(0, 40, 0, 28), { TextSize = 11, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Right })
	end

	local _, recC = UI.panel(right, UDim2.new(0, 0, 0, 426), UDim2.new(1, 0, 1, -426), "Последние результаты")
	local rl = UI.scroll(recC, UDim2.new(0, 6, 0, 0), UDim2.new(1, -12, 1, -6), 2)
	if #data.recent == 0 then
		UI.text(rl, "Пока нет сыгранных матчей", nil, UDim2.new(1, 0, 0, 24), { TextColor3 = C.sub, TextSize = 13 })
	end
	for i, r in ipairs(data.recent) do
		local row = UI.frame(rl, nil, UDim2.new(1, -6, 0, 26), (i % 2 == 0) and C.rowAlt or C.row)
		row.LayoutOrder = i
		local res = UI.frame(row, UDim2.new(0, 4, 0, 3), UDim2.new(0, 22, 0, 20), r.res == "W" and C.green or C.red)
		UI.corner(res, 3)
		UI.text(res, r.res == "W" and "В" or "П", UDim2.new(), UDim2.new(1, 0, 1, 0), { TextXAlignment = Enum.TextXAlignment.Center, Font = UI.BOLD, TextSize = 12 })
		UI.text(row, r.score, UDim2.new(0, 32, 0, 0), UDim2.new(0, 36, 1, 0), { Font = UI.BOLD, TextSize = 12 })
		UI.text(row, r.opp and r.opp.name or "?", UDim2.new(0, 70, 0, 0), UDim2.new(0, 170, 1, 0), { TextSize = 12 })
		UI.text(row, r.date, UDim2.new(1, -54, 0, 0), UDim2.new(0, 50, 1, 0), { TextSize = 11, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Right })
	end
end

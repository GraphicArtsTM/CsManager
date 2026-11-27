-- Home: новости, ближайшие матчи, форма команды
return function(App, root)
	local UI = App.UI
	local C = UI.C
	local Util = App.Util
	local data = App.call("home")
	if not data then
		return
	end

	-- Новости
	local _, inboxC = UI.panel(root, UDim2.new(0, 10, 0, 6), UDim2.new(0, 420, 1, -12), "Новости")
	local _, detailC = UI.panel(root, UDim2.new(0, 440, 0, 6), UDim2.new(0, 440, 1, -12), "Сообщение")
	local list = UI.scroll(inboxC, UDim2.new(0, 6, 0, 0), UDim2.new(1, -12, 1, -6), 2)

	local KIND_COL = { match = C.orange, invite = C.blueL, finance = C.green, transfer = C.teal, board = C.yellow, info = C.sub }

	local function showItem(it, btn)
		UI.clear(detailC)
		UI.text(detailC, it.title, UDim2.new(0, 14, 0, 4), UDim2.new(1, -28, 0, 40), { Font = UI.BOLD, TextSize = 17, TextWrapped = true, TextTruncate = Enum.TextTruncate.None })
		UI.text(detailC, it.date, UDim2.new(0, 14, 0, 46), UDim2.new(1, -28, 0, 18), { TextColor3 = C.sub, TextSize = 12 })
		UI.text(detailC, it.body, UDim2.new(0, 14, 0, 72), UDim2.new(1, -28, 0, 200), { TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, TextTruncate = Enum.TextTruncate.None, TextColor3 = C.text })
		if not it.read then
			it.read = true
			App.call("readNews", { id = it.id }, true)
			if btn then
				btn.BackgroundColor3 = C.row
			end
		end
		if it.action and not it.done then
			if it.action.type == "invite" then
				UI.button(detailC, "Принять приглашение", UDim2.new(0, 14, 1, -54), UDim2.new(0.5, -20, 0, 40), C.green, function()
					if App.act("invite", { tourId = it.action.tourId, accept = true }, "Приглашение принято") then
						it.done = true
						showItem(it)
					end
				end)
				UI.button(detailC, "Отказаться", UDim2.new(0.5, 6, 1, -54), UDim2.new(0.5, -20, 0, 40), C.red, function()
					if App.act("invite", { tourId = it.action.tourId, accept = false }, "Вы отказались от участия") then
						it.done = true
						showItem(it)
					end
				end)
			elseif it.action.type == "bid" then
				UI.button(detailC, "Продать игрока", UDim2.new(0, 14, 1, -54), UDim2.new(0.5, -20, 0, 40), C.green, function()
					if App.act("bid", { bidId = it.action.bidId, accept = true }, "Игрок продан") then
						it.done = true
						App.refreshHeader()
						showItem(it)
					end
				end)
				UI.button(detailC, "Отклонить", UDim2.new(0.5, 6, 1, -54), UDim2.new(0.5, -20, 0, 40), C.red, function()
					if App.act("bid", { bidId = it.action.bidId, accept = false }, "Предложение отклонено") then
						it.done = true
						showItem(it)
					end
				end)
			end
		elseif it.action and it.done then
			UI.text(detailC, "✓ Ответ отправлен", UDim2.new(0, 14, 1, -40), UDim2.new(1, -28, 0, 24), { TextColor3 = C.green })
		end
	end

	for i, it in ipairs(data.inbox) do
		local b = UI.make("TextButton", {
			Size = UDim2.new(1, -6, 0, 50),
			BackgroundColor3 = it.read and C.row or C.panel2,
			BorderSizePixel = 0,
			Text = "",
			LayoutOrder = i,
			Parent = list,
		})
		UI.frame(b, UDim2.new(0, 0, 0, 0), UDim2.new(0, 4, 1, 0), KIND_COL[it.kind] or C.sub)
		UI.text(b, it.title, UDim2.new(0, 12, 0, 4), UDim2.new(1, -80, 0, 22), { Font = it.read and UI.FONT or UI.BOLD, TextSize = 13 })
		UI.text(b, it.body, UDim2.new(0, 12, 0, 25), UDim2.new(1, -20, 0, 20), { TextSize = 11, TextColor3 = C.sub })
		UI.text(b, it.date, UDim2.new(1, -70, 0, 4), UDim2.new(0, 62, 0, 20), { TextSize = 11, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Right })
		if it.action and not it.done then
			UI.text(b, "!", UDim2.new(1, -18, 0, 26), UDim2.new(0, 12, 0, 20), { TextColor3 = C.red, Font = UI.BOLD })
		end
		b.MouseButton1Click:Connect(function()
			showItem(it, b)
		end)
		if i == 1 then
			showItem(it, b)
		end
	end
	UI.button(inboxC, "Прочитать всё", UDim2.new(1, -130, 0, -26), UDim2.new(0, 120, 0, 22), C.panel2, function()
		App.call("readNews", { all = true }, true)
		App.refreshHeader()
		App.reload()
	end, { TextSize = 11 })

	-- Правая колонка
	local right = UI.frame(root, UDim2.new(0, 890, 0, 6), UDim2.new(0, 380, 1, -12))
	local _, sumC = UI.panel(right, UDim2.new(), UDim2.new(1, 0, 0, 150), "Команда")
	local function stat(x, y, label, value, col)
		UI.text(sumC, label, UDim2.new(0, x, 0, y), UDim2.new(0, 170, 0, 16), { TextSize = 11, TextColor3 = C.sub })
		UI.text(sumC, value, UDim2.new(0, x, 0, y + 16), UDim2.new(0, 170, 0, 22), { Font = UI.BOLD, TextSize = 16, TextColor3 = col or C.text })
	end
	stat(14, 0, "Мировой рейтинг", "#" .. tostring(data.rank or "-") .. " (" .. tostring(data.points or 0) .. " очк.)")
	stat(200, 0, "Цель владельца", "Топ-" .. tostring(data.board.target or "-"))
	stat(14, 44, "Сыгранность", data.cohesion .. " / " .. data.chemCap, data.cohesion >= 60 and C.green or C.yellow)
	stat(200, 44, "Трофеи", tostring(data.trophies))
	stat(14, 88, "Очки менеджера", tostring(data.managerScore), C.orange)
	stat(200, 88, "Баланс", Util.shortMoney(data.balance), UI.moneyColor(data.balance))

	local _, upC = UI.panel(right, UDim2.new(0, 0, 0, 158), UDim2.new(1, 0, 0, 220), "Ближайшие матчи")
	if #data.upcoming == 0 then
		UI.text(upC, "Нет матчей. Примите приглашение на турнир!", UDim2.new(0, 14, 0, 4), UDim2.new(1, -28, 0, 22), { TextColor3 = C.sub, TextSize = 13 })
	end
	for i, m in ipairs(data.upcoming) do
		local y = (i - 1) * 31
		UI.text(upC, m.date, UDim2.new(0, 12, 0, y), UDim2.new(0, 54, 0, 28), { TextSize = 12, TextColor3 = C.sub })
		if m.opp then
			UI.teamBadge(upC, m.opp, UDim2.new(0, 66, 0, y + 3), 22)
			UI.text(upC, m.opp.name, UDim2.new(0, 94, 0, y), UDim2.new(0, 130, 0, 28), { TextSize = 13, Font = UI.BOLD })
		else
			UI.text(upC, "Соперник не определён", UDim2.new(0, 66, 0, y), UDim2.new(0, 160, 0, 28), { TextSize = 12, TextColor3 = C.dim })
		end
		UI.text(upC, m.tour .. " · BO" .. m.bo, UDim2.new(0, 226, 0, y), UDim2.new(0, 145, 0, 28), { TextSize = 11, TextColor3 = C.sub })
	end

	local _, recC = UI.panel(right, UDim2.new(0, 0, 0, 386), UDim2.new(1, 0, 1, -386), "Последние результаты")
	local rl = UI.scroll(recC, UDim2.new(0, 6, 0, 0), UDim2.new(1, -12, 1, -6), 2)
	if #data.recent == 0 then
		UI.text(rl, "Пока нет сыгранных матчей", nil, UDim2.new(1, 0, 0, 24), { TextColor3 = C.sub, TextSize = 13 })
	end
	for i, r in ipairs(data.recent) do
		local row = UI.frame(rl, nil, UDim2.new(1, -6, 0, 28), (i % 2 == 0) and C.rowAlt or C.row)
		row.LayoutOrder = i
		local res = UI.frame(row, UDim2.new(0, 4, 0, 4), UDim2.new(0, 22, 0, 20), r.res == "W" and C.green or C.red)
		UI.corner(res, 3)
		UI.text(res, r.res == "W" and "П" or "П", UDim2.new(), UDim2.new(1, 0, 1, 0), { TextXAlignment = Enum.TextXAlignment.Center, Font = UI.BOLD, TextSize = 12, Text = r.res == "W" and "В" or "П" })
		UI.text(row, r.score, UDim2.new(0, 32, 0, 0), UDim2.new(0, 36, 1, 0), { Font = UI.BOLD, TextSize = 13 })
		UI.text(row, r.opp and r.opp.name or "?", UDim2.new(0, 72, 0, 0), UDim2.new(0, 150, 1, 0), { TextSize = 13 })
		UI.text(row, r.tour, UDim2.new(0, 224, 0, 0), UDim2.new(0, 100, 1, 0), { TextSize = 11, TextColor3 = C.sub })
		UI.text(row, r.date, UDim2.new(1, -54, 0, 0), UDim2.new(0, 50, 1, 0), { TextSize = 11, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Right })
	end
end

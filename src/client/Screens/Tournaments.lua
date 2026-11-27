-- Tournaments: список турниров и детали
return function(App, root, args)
	local UI = App.UI
	local C = UI.C
	local Util = App.Util
	local d = App.call("tournaments")
	if not d then
		return
	end
	local STATUS = { running = "Идёт", invite = "Регистрация", upcoming = "Скоро", finished = "Завершён" }
	local STATUS_COL = { running = C.green, invite = C.blueL, upcoming = C.yellow, finished = C.dim }
	local KIND = { league = "Лига", cup = "Кубок", major = "Мейджор" }

	local _, listC = UI.panel(root, UDim2.new(0, 10, 0, 6), UDim2.new(0, 520, 1, -12), "Турниры")
	local _, detC = UI.panel(root, UDim2.new(0, 540, 0, 6), UDim2.new(0, 730, 1, -12), "Подробности")
	local list = UI.scroll(listC, UDim2.new(0, 6, 0, 0), UDim2.new(1, -12, 1, -6), 3)

	local function showTour(id)
		UI.clear(detC)
		local t = App.call("tournament", { tourId = id })
		if not t then
			return
		end
		UI.text(detC, t.name, UDim2.new(0, 14, 0, 0), UDim2.new(1, -28, 0, 26), { Font = UI.BOLD, TextSize = 18 })
		UI.text(detC, (KIND[t.kind] or "") .. " · " .. (t.region or "") .. " · старт " .. t.start .. " · призовые " .. Util.money(t.prize), UDim2.new(0, 14, 0, 26), UDim2.new(1, -28, 0, 18), { TextSize = 12, TextColor3 = C.sub })
		local y0 = 52
		if t.canRegister then
			local st = t.invite
			local txt = st == "accepted" and "Вы зарегистрированы" or (st == "declined" and "Вы отказались" or (st == "pending" and "Есть приглашение" or "Открытая регистрация"))
			UI.text(detC, txt, UDim2.new(0, 14, 0, y0), UDim2.new(0, 200, 0, 30), { TextColor3 = C.blueL })
			if st ~= "accepted" then
				UI.button(detC, "Участвовать", UDim2.new(0, 220, 0, y0), UDim2.new(0, 140, 0, 30), C.green, function()
					if App.act("invite", { tourId = id, accept = true }, "Заявка принята") then
						showTour(id)
					end
				end, { TextSize = 13 })
			end
			if st ~= "declined" then
				UI.button(detC, "Отказаться", UDim2.new(0, 368, 0, y0), UDim2.new(0, 140, 0, 30), C.red, function()
					if App.act("invite", { tourId = id, accept = false }, "Вы отказались") then
						showTour(id)
					end
				end, { TextSize = 13 })
			end
			y0 = y0 + 40
		end
		if t.standings then
			UI.table(detC, UDim2.new(0, 6, 0, y0), UDim2.new(0.5, -10, 1, -y0 - 6), {
				{ name = "#", w = 28, key = function(_, i)
					return i
				end },
				{ name = "Команда", w = 170, render = function(cell, r)
					UI.teamBadge(cell, r.team, UDim2.new(0, 0, 0, 3), 20)
					UI.text(cell, r.team.name, UDim2.new(0, 26, 0, 0), UDim2.new(1, -26, 1, 0), { TextSize = 12, Font = r.team.id == (App.header and App.header.team.id) and UI.BOLD or UI.FONT, TextColor3 = r.team.id == (App.header and App.header.team.id) and C.orange or C.text })
				end },
				{ name = "В-П", w = 50, key = function(r)
					return r.w .. "-" .. r.l
				end, align = "c" },
				{ name = "±", w = 40, key = "rd", align = "c" },
				{ name = "О", w = 30, key = "p", align = "c" },
			}, t.standings, { rowHeight = 24, onClick = function(r)
				App.openTeam(r.team.id)
			end })
		end
		local mx = t.standings and 0.5 or 0
		local holder = UI.frame(detC, UDim2.new(mx, 4, 0, y0), UDim2.new(1 - mx, -10, 1, -y0 - 6))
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
			local an = m.a and m.a.name or "?"
			local bn = m.b and m.b.name or "?"
			local aw = m.done and m.winner == (m.a and m.a.id)
			local bw = m.done and m.winner == (m.b and m.b.id)
			UI.text(row, an, UDim2.new(0, 54, 0, 0), UDim2.new(0.5, -84, 1, 0), { TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right, Font = aw and UI.BOLD or UI.FONT, TextColor3 = aw and C.green or C.text })
			UI.text(row, m.done and m.score or ("BO" .. m.bo), UDim2.new(0.5, -28, 0, 0), UDim2.new(0, 56, 1, 0), { TextSize = 12, Font = UI.BOLD, TextXAlignment = Enum.TextXAlignment.Center })
			UI.text(row, bn, UDim2.new(0.5, 30, 0, 0), UDim2.new(0.5, -40, 1, 0), { TextSize = 12, Font = bw and UI.BOLD or UI.FONT, TextColor3 = bw and C.green or C.text })
		end
		if #t.matches == 0 then
			UI.text(ml, "Матчи ещё не назначены. Участники: " .. #t.teams, nil, UDim2.new(1, -8, 0, 24), { TextColor3 = C.sub, TextSize = 12 })
			for i, tm in ipairs(t.teams) do
				UI.text(ml, i .. ". " .. tm.name, nil, UDim2.new(1, -8, 0, 20), { TextSize = 12, LayoutOrder = i + 1 })
			end
		end
	end

	local first = nil
	for i, t in ipairs(d.list) do
		local b = UI.make("TextButton", { Size = UDim2.new(1, -6, 0, 52), BackgroundColor3 = t.mine and C.panel2 or C.row, BorderSizePixel = 0, Text = "", LayoutOrder = i, Parent = list })
		UI.corner(b, 3)
		local chip = UI.frame(b, UDim2.new(0, 8, 0, 8), UDim2.new(0, 90, 0, 18), STATUS_COL[t.status] or C.dim)
		UI.corner(chip, 3)
		UI.text(chip, STATUS[t.status] or t.status, UDim2.new(), UDim2.new(1, 0, 1, 0), { TextSize = 10, Font = UI.BOLD, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.bg })
		UI.text(b, t.name, UDim2.new(0, 106, 0, 4), UDim2.new(1, -116, 0, 22), { Font = t.mine and UI.BOLD or UI.FONT, TextSize = 13, TextColor3 = t.mine and C.orange or C.text })
		local extra = t.winner and ("Победитель: " .. t.winner) or (t.region .. " · " .. t.start .. " · " .. Util.shortMoney(t.prize))
		if t.travel and t.travel > 0 and t.status ~= "finished" then
			extra = extra .. " · перелёт " .. string.rep("✈", t.travel)
		end
		UI.text(b, extra, UDim2.new(0, 106, 0, 26), UDim2.new(1, -116, 0, 20), { TextSize = 11, TextColor3 = C.sub })
		if t.canRegister and t.invite ~= "accepted" and t.invite ~= "declined" then
			UI.text(b, t.invite == "pending" and "Приглашение!" or "Можно записаться", UDim2.new(0, 8, 0, 30), UDim2.new(0, 96, 0, 16), { TextSize = 10, TextColor3 = C.blueL })
		elseif t.invite == "accepted" then
			UI.text(b, "Заявлены", UDim2.new(0, 8, 0, 30), UDim2.new(0, 96, 0, 16), { TextSize = 10, TextColor3 = C.green })
		end
		b.MouseButton1Click:Connect(function()
			showTour(t.id)
		end)
		if not first and (t.mine or args.tourId == t.id) then
			first = t.id
		end
	end
	if args.tourId then
		first = args.tourId
	end
	if first or d.list[1] then
		showTour(first or d.list[1].id)
	end
end

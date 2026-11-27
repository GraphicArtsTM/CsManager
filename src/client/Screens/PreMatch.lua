-- PreMatch: подготовка к матчу и вето карт
return function(App, root)
	local UI = App.UI
	local C = UI.C
	local d = App.call("matchStart")
	if not d then
		UI.text(root, "Сегодня нет матча", UDim2.new(0, 20, 0, 20), UDim2.new(1, -40, 0, 30))
		return
	end
	App.setChrome(true)

	local head = UI.panel(root, UDim2.new(0, 10, 0, 6), UDim2.new(1, -20, 0, 90))
	UI.teamBadge(head, d.user, UDim2.new(0, 20, 0, 16), 58)
	UI.text(head, d.user.name, UDim2.new(0, 88, 0, 18), UDim2.new(0, 360, 0, 30), { Font = UI.BOLD, TextSize = 22 })
	UI.text(head, "#" .. tostring(d.user.rank or "-"), UDim2.new(0, 88, 0, 48), UDim2.new(0, 200, 0, 20), { TextColor3 = C.sub })
	UI.teamBadge(head, d.opp, UDim2.new(1, -78, 0, 16), 58)
	UI.text(head, d.opp.name, UDim2.new(1, -448, 0, 18), UDim2.new(0, 360, 0, 30), { Font = UI.BOLD, TextSize = 22, TextXAlignment = Enum.TextXAlignment.Right })
	UI.text(head, "#" .. tostring(d.opp.rank or "-"), UDim2.new(1, -288, 0, 48), UDim2.new(0, 200, 0, 20), { TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Right })
	UI.text(head, d.seriesScore[1] .. " : " .. d.seriesScore[2], UDim2.new(0.5, -100, 0, 10), UDim2.new(0, 200, 0, 40), { Font = UI.BOLD, TextSize = 34, TextXAlignment = Enum.TextXAlignment.Center })
	UI.text(head, d.tour .. " · " .. d.label .. " · BO" .. d.bo, UDim2.new(0.5, -250, 0, 54), UDim2.new(0, 500, 0, 20), { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.sub, TextSize = 13 })

	local function lineup(x, title, list)
		local _, c = UI.panel(root, UDim2.new(0, x, 0, 104), UDim2.new(0, 300, 0, 230), title)
		for i, p in ipairs(list) do
			local y = (i - 1) * 38
			UI.flag(c, p.country, UDim2.new(0, 12, 0, y + 8))
			UI.text(c, p.nick, UDim2.new(0, 44, 0, y), UDim2.new(0, 130, 0, 20), { Font = UI.BOLD, TextSize = 13 })
			UI.stars(c, p.stars, UDim2.new(0, 44, 0, y + 20), 12)
			UI.text(c, "Энергия", UDim2.new(0, 180, 0, y), UDim2.new(0, 100, 0, 16), { TextSize = 10, TextColor3 = C.sub })
			UI.bar(c, p.energy / 100, p.energy > 60 and C.green or (p.energy > 30 and C.yellow or C.red), UDim2.new(0, 180, 0, y + 20), UDim2.new(0, 100, 0, 6))
		end
	end
	lineup(10, "Ваш состав", d.userLineup)
	lineup(970, "Соперник", d.oppLineup)

	-- вето
	local v = d.veto
	local _, vC = UI.panel(root, UDim2.new(0, 320, 0, 104), UDim2.new(0, 640, 0, 494), "Вето карт")
	local actionText = v.action == "ban" and "Ваш ход: ЗАБАНЬТЕ карту" or "Ваш ход: ВЫБЕРИТЕ карту"
	if v.phase ~= "veto" then
		actionText = "Вето завершено"
	elseif not v.userTurn then
		actionText = "Ход соперника..."
	end
	UI.text(vC, actionText, UDim2.new(0, 14, 0, 0), UDim2.new(1, -28, 0, 24), { Font = UI.BOLD, TextColor3 = v.userTurn and C.yellow or C.sub, TextXAlignment = Enum.TextXAlignment.Center })
	local logState = {}
	for _, l in ipairs(v.log) do
		logState[l.map] = l
	end
	for i, m in ipairs(v.maps) do
		local col = (i - 1) % 4
		local row = math.floor((i - 1) / 4)
		local st = logState[m.id]
		local color = C.panel2
		local label = "Доступна"
		if st then
			if st.action == "ban" then
				color = Color3.fromRGB(70, 40, 40)
				label = (st.user and "Бан: вы" or "Бан: соперник")
			elseif st.action == "pick" then
				color = C.greenD
				label = (st.user and "Пик: вы" or "Пик: соперник")
			elseif st.action == "decider" then
				color = C.blue
				label = "Решающая"
			end
		end
		local b = UI.button(vC, "", UDim2.new(0, 14 + col * 152, 0, 32 + row * 120), UDim2.new(0, 144, 0, 110), color, function()
			if v.userTurn and m.available then
				local res = App.call("veto", { mapId = m.id })
				if res and res.ok then
					App.reload()
				elseif res then
					UI.toast(res.err or "Нельзя", C.red)
				end
			end
		end)
		UI.text(b, m.name, UDim2.new(0, 10, 0, 8), UDim2.new(1, -20, 0, 22), { Font = UI.BOLD, TextSize = 16 })
		UI.text(b, label, UDim2.new(0, 10, 0, 30), UDim2.new(1, -20, 0, 18), { TextSize = 12, TextColor3 = st and C.text or C.sub })
		UI.text(b, "Вы: " .. m.own, UDim2.new(0, 10, 0, 58), UDim2.new(1, -20, 0, 18), { TextSize = 12, TextColor3 = m.own >= m.opp and C.green or C.red })
		UI.text(b, "Соперник: " .. m.opp, UDim2.new(0, 10, 0, 78), UDim2.new(1, -20, 0, 18), { TextSize = 12, TextColor3 = C.sub })
	end
	-- выбранные карты
	local selText = {}
	for i, mid in ipairs(v.selected) do
		local name = mid
		for _, m in ipairs(v.maps) do
			if m.id == mid then
				name = m.name
			end
		end
		local res = d.results[i]
		selText[#selText + 1] = i .. ". " .. name .. (res and (" (" .. res.user .. ":" .. res.opp .. ")") or "")
	end
	UI.text(vC, "Карты: " .. (#selText > 0 and table.concat(selText, "   ") or "—"), UDim2.new(0, 14, 0, 280), UDim2.new(1, -28, 0, 22), { TextSize = 13 })

	local canStart = v.phase == "ready" or d.phase == "between" or d.phase == "map"
	local nextIdx = #d.results + 1
	if d.phase == "done" then
		UI.button(vC, "ЗАВЕРШИТЬ МАТЧ", UDim2.new(0, 14, 1, -110), UDim2.new(0.5, -20, 0, 44), C.green, function()
			local r = App.call("matchFinish")
			if r then
				App.header = r.header
				App.showMatchSummary(r.summary)
			end
		end, { Font = UI.BOLD, TextSize = 16 })
	else
		local startBtn = UI.button(vC, (d.phase == "map" and "ПРОДОЛЖИТЬ КАРТУ " or "НАЧАТЬ КАРТУ ") .. (d.phase == "map" and #d.results + 1 or nextIdx), UDim2.new(0, 14, 1, -110), UDim2.new(0.5, -20, 0, 44), C.green, function()
			App.go("Match", nil, true)
		end, { Font = UI.BOLD, TextSize = 16 })
		UI.setEnabled(startBtn, canStart)
	end
	UI.button(vC, "Симулировать весь матч", UDim2.new(0.5, 6, 1, -110), UDim2.new(0.5, -20, 0, 44), C.panel2, function()
		UI.confirm("Сыграть матч без просмотра? Результат рассчитает тот же движок.", function()
			local r = App.call("matchFinish")
			if r then
				App.header = r.header
				App.showMatchSummary(r.summary)
			end
		end, "Симулировать")
	end, { TextSize = 14 })
	if v.userTurn then
		UI.button(vC, "Авто-вето", UDim2.new(0, 14, 1, -58), UDim2.new(1, -28, 0, 36), C.panel2, function()
			-- выбираем лучшую/худшую карту автоматически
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
		end, { TextSize = 13 })
	end

	-- результаты карт
	local _, rC = UI.panel(root, UDim2.new(0, 10, 0, 342), UDim2.new(0, 300, 0, 256), "Подсказка")
	UI.text(rC, "Сила на карте учитывает умение игроков, знание карты, энергию и сыгранность. Баньте карты, где соперник сильнее, и выбирайте свои лучшие.", UDim2.new(0, 12, 0, 0), UDim2.new(1, -24, 1, -10), { TextWrapped = true, TextTruncate = Enum.TextTruncate.None, TextSize = 12, TextColor3 = C.sub, TextYAlignment = Enum.TextYAlignment.Top })
	local _, tC = UI.panel(root, UDim2.new(0, 970, 0, 342), UDim2.new(0, 300, 0, 256), "Перед стартом")
	UI.button(tC, "Открыть тактику", UDim2.new(0, 12, 0, 4), UDim2.new(1, -24, 0, 34), C.blue, function()
		App.go("Tactics")
	end)
	UI.button(tC, "Состав", UDim2.new(0, 12, 0, 46), UDim2.new(1, -24, 0, 34), C.panel2, function()
		App.go("Squad")
	end)
	UI.text(tC, "Тактику можно поменять до начала каждой карты.", UDim2.new(0, 12, 0, 90), UDim2.new(1, -24, 0, 40), { TextWrapped = true, TextTruncate = Enum.TextTruncate.None, TextSize = 12, TextColor3 = C.sub })
end

-- Rankings: мировой рейтинг команд и глобальный рейтинг менеджеров
return function(App, root, args)
	local UI = App.UI
	local C = UI.C
	local tab = args.tab or "teams"
	UI.button(root, "Рейтинг команд", UDim2.new(0, 10, 0, 6), UDim2.new(0, 200, 0, 32), tab == "teams" and C.blue or C.panel2, function()
		App.go("Rankings", { tab = "teams" }, true)
	end)
	UI.button(root, "Менеджеры Roblox", UDim2.new(0, 216, 0, 6), UDim2.new(0, 200, 0, 32), tab == "managers" and C.blue or C.panel2, function()
		App.go("Rankings", { tab = "managers" }, true)
	end)
	if tab == "teams" then
		local d = App.call("rankings")
		if not d then
			return
		end
		for _, r in ipairs(d.rows) do
			r._highlight = r.isUser
		end
		local _, c = UI.panel(root, UDim2.new(0, 10, 0, 44), UDim2.new(1, -20, 1, -50), "Мировой рейтинг")
		UI.table(c, UDim2.new(0, 6, 0, 0), UDim2.new(1, -12, 1, -6), {
			{ name = "#", w = 60, key = "rank" },
			{ name = "Команда", w = 360, render = function(cell, r)
				UI.teamBadge(cell, r, UDim2.new(0, 0, 0, 2), 22)
				UI.text(cell, r.name, UDim2.new(0, 30, 0, 0), UDim2.new(1, -30, 1, 0), { Font = UI.BOLD, TextSize = 13, TextColor3 = r.isUser and C.orange or C.text })
			end },
			{ name = "Регион", w = 180, key = "region" },
			{ name = "Состав", w = 140, render = function(cell, r)
				UI.stars(cell, r.stars, UDim2.new(0, 0, 0, 6), 14)
			end },
			{ name = "Очки", w = 120, key = "points", align = "r" },
		}, d.rows, { onClick = function(r)
			App.openTeam(r.id)
		end })
	else
		local d = App.call("leaderboard")
		if not d then
			return
		end
		local _, c = UI.panel(root, UDim2.new(0, 10, 0, 44), UDim2.new(0, 700, 1, -50), "Глобальный рейтинг менеджеров")
		UI.table(c, UDim2.new(0, 6, 0, 0), UDim2.new(1, -12, 1, -6), {
			{ name = "#", w = 60, key = "rank" },
			{ name = "Менеджер", w = 400, key = "name" },
			{ name = "Очки", w = 180, key = "score", align = "r" },
		}, d.rows, { empty = "Рейтинг пока пуст (или DataStore недоступен в Studio)" })
		local _, me = UI.panel(root, UDim2.new(0, 720, 0, 44), UDim2.new(0, 550, 0, 200), "Ваши очки")
		UI.text(me, tostring(d.own), UDim2.new(0, 14, 0, 0), UDim2.new(1, -28, 0, 50), { Font = UI.BOLD, TextSize = 40, TextColor3 = C.orange })
		UI.text(me, "Лучший результат: " .. tostring(d.best), UDim2.new(0, 14, 0, 54), UDim2.new(1, -28, 0, 20), { TextColor3 = C.sub })
		UI.text(me, "Очки начисляются за места на турнирах (по шкале рейтинга), трофеи и победы. Таблица обновляется при сохранении.", UDim2.new(0, 14, 0, 84), UDim2.new(1, -28, 0, 60), { TextWrapped = true, TextTruncate = Enum.TextTruncate.None, TextSize = 12, TextColor3 = C.sub, TextYAlignment = Enum.TextYAlignment.Top })
	end
end

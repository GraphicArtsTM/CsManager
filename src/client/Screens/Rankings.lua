-- Rankings: мировой рейтинг команд и глобальный рейтинг менеджеров
return function(App, root, args)
	local UI = App.UI
	local C = UI.C
	local Art = UI.Art
	local tab = args.tab or "teams"
	local x0 = 10
	if args.fromMenu then
		UI.button(root, "◀ В меню", UDim2.new(0, 10, 0, 10), UDim2.new(0, 120, 0, 32), C.panel2, function()
			App.go("Start", nil, true)
		end)
		x0 = 140
	else
		UI.button(root, "Рейтинг команд", UDim2.new(0, x0, 0, 6), UDim2.new(0, 200, 0, 32), tab == "teams" and C.blue or C.panel2, function()
			App.go("Rankings", { tab = "teams" }, true)
		end)
		UI.button(root, "Менеджеры Roblox", UDim2.new(0, x0 + 206, 0, 6), UDim2.new(0, 200, 0, 32), tab == "managers" and C.blue or C.panel2, function()
			App.go("Rankings", { tab = "managers" }, true)
		end)
	end
	if tab == "teams" then
		local d = App.call("rankings")
		if not d then
			return
		end
		for _, r in ipairs(d.rows) do
			r._highlight = r.isUser
		end
		local _, c = UI.panel(root, UDim2.new(0.5, -440, 0, 44), UDim2.new(0, 880, 1, -50), "Мировой рейтинг")
		UI.table(c, UDim2.new(0, 6, 0, 0), UDim2.new(1, -12, 1, -6), {
			{ name = "Команда", w = 270, render = function(cell, r)
				UI.teamBadge(cell, r, UDim2.new(0, 0, 0, 2), 24)
				UI.text(cell, r.name, UDim2.new(0, 32, 0, 0), UDim2.new(1, -32, 1, 0), { Font = UI.BOLD, TextSize = 13, TextColor3 = r.isUser and C.orange or C.text })
			end },
			{ name = "Место", w = 120, key = function(r)
				return "#" .. r.rank .. "   " .. tostring(r.points) .. " очк."
			end },
			{ name = "Репутация", w = 110, render = function(cell, r)
				UI.stars(cell, r.repStars or 0, UDim2.new(0, 0, 0, 7), 14)
			end },
			{ name = "Состав", w = 100, render = function(cell, r)
				UI.stars(cell, r.stars, UDim2.new(0, 0, 0, 7), 13, C.starPot)
			end },
			{ name = "Страна", w = 170, render = function(cell, r)
				UI.flag(cell, r.country, UDim2.new(0, 0, 0, 5), 26, 18)
				UI.text(cell, r.countryName or "", UDim2.new(0, 34, 0, 0), UDim2.new(1, -34, 1, 0), { TextSize = 12 })
			end },
			{ name = "Регион", w = 70, render = function(cell, r)
				Art.region(cell, r.regionCode, UDim2.new(0, 0, 0, 6))
			end },
		}, d.rows, { rowHeight = 28, onClick = function(r)
			App.openTeam(r.id)
		end })
	else
		local d = App.call("leaderboard")
		if not d then
			return
		end
		local _, c = UI.panel(root, UDim2.new(0, x0, 0, 50), UDim2.new(0, 700, 1, -56), "Глобальный рейтинг менеджеров")
		UI.table(c, UDim2.new(0, 6, 0, 0), UDim2.new(1, -12, 1, -6), {
			{ name = "#", w = 60, key = "rank" },
			{ name = "Менеджер", w = 400, render = function(cell, r)
				UI.avatar(cell, r.name, UDim2.new(0, 0, 0, 2), 24)
				UI.text(cell, r.name, UDim2.new(0, 32, 0, 0), UDim2.new(1, -32, 1, 0), { TextSize = 13 })
			end },
			{ name = "Очки", w = 180, key = "score", align = "r" },
		}, d.rows, { rowHeight = 28, empty = "Рейтинг пока пуст (или DataStore недоступен в Studio)" })
		local _, me = UI.panel(root, UDim2.new(0, x0 + 710, 0, 50), UDim2.new(0, 410, 0, 220), "Ваши очки")
		UI.text(me, tostring(d.own), UDim2.new(0, 14, 0, 0), UDim2.new(1, -28, 0, 50), { Font = UI.BOLD, TextSize = 40, TextColor3 = C.orange })
		UI.text(me, "Лучший результат: " .. tostring(d.best), UDim2.new(0, 14, 0, 54), UDim2.new(1, -28, 0, 20), { TextColor3 = C.sub })
		UI.text(me, "Очки начисляются за места на турнирах, трофеи, победы и выполненные цели сезона. Множитель зависит от стартовых навыков менеджера: чем они ниже, тем больше очков.", UDim2.new(0, 14, 0, 84), UDim2.new(1, -28, 0, 90), { TextWrapped = true, TextTruncate = Enum.TextTruncate.None, TextSize = 12, TextColor3 = C.sub, TextYAlignment = Enum.TextYAlignment.Top })
	end
end

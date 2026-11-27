-- Org: организация (своя или чужая)
return function(App, root, args)
	local UI = App.UI
	local C = UI.C
	local Util = App.Util
	local d = App.call("org", { teamId = args.teamId })
	if not d then
		return
	end

	local _, infoC = UI.panel(root, UDim2.new(0, 10, 0, 6), UDim2.new(0, 400, 1, -12))
	UI.teamBadge(infoC, d.team, UDim2.new(0, 14, 0, 14), 56)
	UI.text(infoC, d.team.name, UDim2.new(0, 82, 0, 14), UDim2.new(1, -96, 0, 28), { Font = UI.BOLD, TextSize = 20 })
	UI.text(infoC, "#" .. tostring(d.rank) .. " · " .. tostring(d.points) .. " очк.", UDim2.new(0, 82, 0, 44), UDim2.new(1, -96, 0, 20), { TextColor3 = C.orange })
	local function kv(y, k, v)
		UI.text(infoC, k, UDim2.new(0, 14, 0, y), UDim2.new(0, 170, 0, 20), { TextSize = 12, TextColor3 = C.sub })
		UI.text(infoC, v, UDim2.new(0, 190, 0, y), UDim2.new(0, 196, 0, 20), { TextSize = 13 })
	end
	kv(86, "Страна / регион", (d.countryName or "-") .. " / " .. d.regionName)
	kv(108, "Репутация", d.rep)
	kv(130, "Финансы", d.balanceClass)
	kv(152, "Фанаты", tostring(d.fans))
	UI.title(infoC, "Инфраструктура", UDim2.new(0, 14, 0, 184))
	for i, f in ipairs(d.facilities) do
		local col = (i - 1) % 2
		local row = math.floor((i - 1) / 2)
		local x, y = 14 + col * 190, 206 + row * 30
		local g = UI.frame(infoC, UDim2.new(0, x, 0, y), UDim2.new(0, 28, 0, 22), f.level >= 3 and C.green or (f.level >= 1 and C.yellow or C.panel2))
		UI.corner(g, 3)
		UI.text(g, f.grade, UDim2.new(), UDim2.new(1, 0, 1, 0), { Font = UI.BOLD, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.bg })
		UI.text(infoC, f.name, UDim2.new(0, x + 34, 0, y), UDim2.new(0, 150, 0, 22), { TextSize = 12 })
	end
	UI.title(infoC, "Трофеи (" .. #d.trophies .. ")", UDim2.new(0, 14, 0, 310))
	for i, t in ipairs(d.trophies) do
		if i > 8 then
			break
		end
		UI.text(infoC, "🏆 " .. t.name, UDim2.new(0, 14, 0, 310 + i * 22), UDim2.new(1, -28, 0, 20), { TextSize = 12, TextColor3 = C.yellow })
	end

	local _, rC = UI.panel(root, UDim2.new(0, 420, 0, 6), UDim2.new(0, 520, 0, 300), "Игроки")
	UI.table(rC, UDim2.new(0, 6, 0, 0), UDim2.new(1, -12, 1, -6), {
		{ name = "Игрок", w = 150, render = function(cell, r)
			UI.flag(cell, r.country, UDim2.new(0, 0, 0, 5))
			UI.text(cell, r.nick, UDim2.new(0, 32, 0, 0), UDim2.new(1, -32, 1, 0), { Font = UI.BOLD, TextSize = 13 })
		end },
		{ name = "Возр.", w = 44, key = "age", align = "c" },
		{ name = "Умение", w = 86, render = function(cell, r)
			UI.starRange(cell, r.stars, UDim2.new(0, 0, 0, 6), 14)
		end },
		{ name = "Зарплата", w = 90, key = function(r)
			return r.salary and Util.shortMoney(r.salary) or "-"
		end, align = "r" },
		{ name = "Контракт", w = 120, key = "expiry", align = "r" },
	}, d.roster, { onClick = function(r)
		App.openPlayer(r.id)
	end })

	local _, sC = UI.panel(root, UDim2.new(0, 420, 0, 312), UDim2.new(0, 520, 1, -318), "Персонал")
	for i, s in ipairs(d.staff) do
		local y = (i - 1) * 28
		UI.text(sC, s.roleName, UDim2.new(0, 14, 0, y), UDim2.new(0, 170, 0, 24), { TextSize = 12, TextColor3 = C.sub })
		UI.text(sC, s.nick, UDim2.new(0, 190, 0, y), UDim2.new(0, 150, 0, 24), { TextSize = 13, Font = UI.BOLD })
		UI.stars(sC, s.stars, UDim2.new(0, 350, 0, y + 5), 14)
	end

	local _, hC = UI.panel(root, UDim2.new(0, 950, 0, 6), UDim2.new(0, 320, 0, 300), "Рейтинг по месяцам")
	if #d.rankHistory < 2 then
		UI.text(hC, "История появится со временем", UDim2.new(0, 14, 0, 4), UDim2.new(1, -28, 0, 22), { TextColor3 = C.sub, TextSize = 12 })
	else
		local chart = UI.frame(hC, UDim2.new(0, 14, 0, 4), UDim2.new(1, -28, 1, -40), C.bg2)
		local maxR = 1
		for _, h in ipairs(d.rankHistory) do
			maxR = math.max(maxR, h.rank)
		end
		local n = #d.rankHistory
		for i, h in ipairs(d.rankHistory) do
			local x = (i - 1) / math.max(1, n - 1)
			local y = (h.rank - 1) / math.max(1, maxR - 1)
			local dot = UI.frame(chart, UDim2.new(x, -3, y, -3), UDim2.new(0, 6, 0, 6), C.orange)
			UI.corner(dot, 3)
		end
		UI.text(hC, "лучший: #1 вверху · худший: #" .. maxR .. " внизу", UDim2.new(0, 14, 1, -30), UDim2.new(1, -28, 0, 20), { TextSize = 11, TextColor3 = C.sub })
	end

	local _, recC = UI.panel(root, UDim2.new(0, 950, 0, 312), UDim2.new(0, 320, 1, -318), "Последние матчи")
	for i, r in ipairs(d.recent) do
		if i > 9 then
			break
		end
		local y = (i - 1) * 26
		local res = UI.frame(recC, UDim2.new(0, 12, 0, y + 3), UDim2.new(0, 20, 0, 20), r.res == "W" and C.green or C.red)
		UI.corner(res, 3)
		UI.text(res, r.res == "W" and "В" or "П", UDim2.new(), UDim2.new(1, 0, 1, 0), { TextXAlignment = Enum.TextXAlignment.Center, TextSize = 11, Font = UI.BOLD })
		UI.text(recC, r.score, UDim2.new(0, 38, 0, y), UDim2.new(0, 36, 0, 26), { TextSize = 12, Font = UI.BOLD })
		UI.text(recC, r.opp and r.opp.name or "?", UDim2.new(0, 76, 0, y), UDim2.new(0, 160, 0, 26), { TextSize = 12 })
		UI.text(recC, r.date, UDim2.new(1, -58, 0, y), UDim2.new(0, 50, 0, 26), { TextSize = 11, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Right })
	end
end

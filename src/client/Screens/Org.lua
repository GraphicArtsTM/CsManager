-- Org: организация (своя или чужая) — инфо, база, рейтинг, состав, персонал, турниры, форма, движения
return function(App, root, args)
	local UI = App.UI
	local C = UI.C
	local Art = UI.Art
	local Util = App.Util
	local d = App.call("org", { teamId = args.teamId })
	if not d then
		return
	end

	-- левая колонка: инфо и база
	local _, infoC = UI.panel(root, UDim2.new(0, 10, 0, 6), UDim2.new(0, 330, 0, 290))
	UI.teamBadge(infoC, d.team, UDim2.new(0, 14, 0, 6), 50)
	UI.text(infoC, d.team.name, UDim2.new(0, 74, 0, 6), UDim2.new(1, -150, 0, 24), { Font = UI.BOLD, TextSize = 17 })
	UI.text(infoC, "#" .. tostring(d.rank) .. " · " .. tostring(d.points) .. " очк.", UDim2.new(0, 74, 0, 32), UDim2.new(1, -150, 0, 18), { TextColor3 = C.orange, TextSize = 13 })
	UI.flag(infoC, d.team.country, UDim2.new(1, -44, 0, 10), 28, 18)
	UI.text(infoC, d.countryName or "", UDim2.new(1, -150, 0, 32), UDim2.new(0, 136, 0, 16), { TextSize = 11, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Right })
	local function kv(x, y, k, v)
		UI.text(infoC, k, UDim2.new(0, x, 0, y), UDim2.new(0, 150, 0, 13), { TextSize = 9, TextColor3 = C.sub, Font = UI.BOLD })
		UI.text(infoC, v, UDim2.new(0, x, 0, y + 13), UDim2.new(0, 150, 0, 16), { TextSize = 12 })
	end
	kv(14, 66, "РЕГИОН", d.regionName)
	kv(170, 66, "ФИНАНСЫ", d.balanceClass)
	kv(14, 100, "РЕПУТАЦИЯ", d.rep)
	kv(170, 100, "ФАНАТЫ", tostring(d.fans))
	for i, f in ipairs(d.facilities) do
		local col = (i - 1) % 2
		local row = math.floor((i - 1) / 2)
		local x, y = 14 + col * 156, 142 + row * 28
		local g = UI.frame(infoC, UDim2.new(0, x, 0, y), UDim2.new(0, 26, 0, 22), f.level >= 3 and C.green or (f.level >= 1 and C.yellow or C.panel2))
		UI.corner(g, 3)
		UI.text(g, f.grade, UDim2.new(), UDim2.new(1, 0, 1, 0), { Font = UI.BOLD, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.bg })
		UI.text(infoC, f.name, UDim2.new(0, x + 32, 0, y), UDim2.new(0, 120, 0, 22), { TextSize = 11 })
	end
	-- последние матчи полосой
	UI.title(infoC, "Последние матчи", UDim2.new(0, 14, 0, 230))
	for i, r in ipairs(d.recent) do
		if i > 10 then
			break
		end
		local sq = UI.frame(infoC, UDim2.new(0, 14 + (i - 1) * 30, 0, 250), UDim2.new(0, 26, 0, 18), r.res == "W" and C.green or C.red)
		UI.corner(sq, 3)
		UI.text(sq, r.score, UDim2.new(), UDim2.new(1, 0, 1, 0), { TextSize = 9, Font = UI.BOLD, TextXAlignment = Enum.TextXAlignment.Center })
	end
	if #d.recent == 0 then
		UI.text(infoC, "Матчей ещё не было", UDim2.new(0, 14, 0, 250), UDim2.new(1, -28, 0, 18), { TextSize = 11, TextColor3 = C.dim })
	end

	-- рейтинг: график, текущее и пиковое место
	local _, hC = UI.panel(root, UDim2.new(0, 10, 0, 302), UDim2.new(0, 330, 1, -308), "Рейтинг")
	UI.text(hC, "ТЕКУЩЕЕ", UDim2.new(0, 14, 0, 0), UDim2.new(0, 100, 0, 13), { TextSize = 9, TextColor3 = C.sub, Font = UI.BOLD })
	UI.text(hC, "#" .. tostring(d.rank), UDim2.new(0, 14, 0, 13), UDim2.new(0, 100, 0, 20), { TextSize = 16, Font = UI.BOLD })
	UI.text(hC, "ЛУЧШЕЕ", UDim2.new(1, -114, 0, 0), UDim2.new(0, 100, 0, 13), { TextSize = 9, TextColor3 = C.sub, Font = UI.BOLD, TextXAlignment = Enum.TextXAlignment.Right })
	UI.text(hC, "#" .. tostring(d.peakRank), UDim2.new(1, -114, 0, 13), UDim2.new(0, 100, 0, 20), { TextSize = 16, Font = UI.BOLD, TextColor3 = C.yellow, TextXAlignment = Enum.TextXAlignment.Right })
	local chart = UI.frame(hC, UDim2.new(0, 14, 0, 42), UDim2.new(1, -28, 1, -54), C.bg2)
	chart.BackgroundTransparency = 0.3
	if #d.rankHistory < 2 then
		UI.text(chart, "История появится со временем", UDim2.new(), UDim2.new(1, 0, 1, 0), { TextColor3 = C.sub, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Center })
	else
		local maxR = 1
		for _, h in ipairs(d.rankHistory) do
			maxR = math.max(maxR, h.rank)
		end
		local n = #d.rankHistory
		for i, h in ipairs(d.rankHistory) do
			local dot = UI.frame(chart, UDim2.new((i - 1) / math.max(1, n - 1), -3, (h.rank - 1) / math.max(1, maxR - 1), -3), UDim2.new(0, 6, 0, 6), C.orange)
			UI.corner(dot, 3)
		end
	end

	-- центр: игроки и персонал
	local _, rC = UI.panel(root, UDim2.new(0, 350, 0, 6), UDim2.new(0, 540, 0, 270), "Игроки")
	UI.table(rC, UDim2.new(0, 6, 0, 0), UDim2.new(1, -12, 1, -6), {
		{ name = "Игрок", w = 150, render = function(cell, r)
			UI.avatar(cell, r.id, UDim2.new(0, 0, 0, 1), 24)
			UI.text(cell, r.nick, UDim2.new(0, 30, 0, 0), UDim2.new(1, -30, 1, 0), { Font = UI.BOLD, TextSize = 12 })
		end },
		{ name = "Нац.", w = 32, render = function(cell, r)
			UI.flag(cell, r.country, UDim2.new(0, 0, 0, 6), 22, 14)
		end },
		{ name = "Возр.", w = 40, key = "age", align = "c" },
		{ name = "Умение", w = 80, render = function(cell, r)
			UI.starRange(cell, r.stars, UDim2.new(0, 0, 0, 6), 13)
		end },
		{ name = "Зарплата", w = 70, key = function(r)
			return r.salary and Util.shortMoney(r.salary) or "-"
		end, align = "r" },
		{ name = "Контракт", w = 100, key = "expiry", align = "r" },
		{ name = "Роли", w = 50, render = function(cell, r)
			local x = 4
			if r.igl then
				local b = UI.frame(cell, UDim2.new(0, x, 0, 6), UDim2.new(0, 18, 0, 14), C.yellow)
				UI.corner(b, 7)
				UI.text(b, "C", UDim2.new(), UDim2.new(1, 0, 1, 0), { TextSize = 9, Font = UI.BOLD, TextColor3 = C.bg, TextXAlignment = Enum.TextXAlignment.Center })
				x = x + 20
			end
			if r.sniper then
				local b = UI.frame(cell, UDim2.new(0, x, 0, 6), UDim2.new(0, 18, 0, 14), C.teal)
				UI.corner(b, 7)
				UI.text(b, "S", UDim2.new(), UDim2.new(1, 0, 1, 0), { TextSize = 9, Font = UI.BOLD, TextColor3 = C.bg, TextXAlignment = Enum.TextXAlignment.Center })
			end
		end },
	}, d.roster, { rowHeight = 26, onClick = function(r)
		App.openPlayer(r.id)
	end })

	local _, sC = UI.panel(root, UDim2.new(0, 350, 0, 282), UDim2.new(0, 540, 1, -288), "Персонал")
	for i, s in ipairs(d.staff) do
		local y = (i - 1) * 30
		if s.id then
			UI.avatar(sC, s.id, UDim2.new(0, 14, 0, y), 24)
		end
		UI.text(sC, s.nick, UDim2.new(0, 46, 0, y), UDim2.new(0, 140, 0, 24), { TextSize = 12, Font = UI.BOLD })
		UI.stars(sC, s.stars, UDim2.new(0, 190, 0, y + 6), 12)
		UI.text(sC, s.roleName, UDim2.new(0, 270, 0, y), UDim2.new(0, 160, 0, 24), { TextSize = 12, TextColor3 = C.sub })
		UI.text(sC, s.salary and Util.shortMoney(s.salary) or "", UDim2.new(1, -90, 0, y), UDim2.new(0, 76, 0, 24), { TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right })
	end
	if #d.staff == 0 then
		UI.text(sC, "Персонала нет", UDim2.new(0, 14, 0, 0), UDim2.new(1, -28, 0, 22), { TextSize = 12, TextColor3 = C.dim })
	end

	-- правая колонка: турниры, трофеи и форма, движения
	local _, tC = UI.panel(root, UDim2.new(0, 900, 0, 6), UDim2.new(0, 370, 0, 196), "Турниры")
	if #d.tournaments == 0 then
		UI.text(tC, "Нет турниров", UDim2.new(0, 14, 0, 0), UDim2.new(1, -28, 0, 20), { TextSize = 12, TextColor3 = C.dim })
	end
	for i, t in ipairs(d.tournaments) do
		local y = (i - 1) * 26
		UI.text(tC, t.name, UDim2.new(0, 14, 0, y), UDim2.new(0, 200, 0, 22), { TextSize = 11 })
		UI.text(tC, Util.shortMoney(t.prize or 0), UDim2.new(0, 214, 0, y), UDim2.new(0, 60, 0, 22), { TextSize = 11, TextColor3 = C.green })
		local res = t.place and ("#" .. t.place) or t.date
		UI.text(tC, res, UDim2.new(1, -90, 0, y), UDim2.new(0, 76, 0, 22), { TextSize = 11, TextColor3 = t.place == 1 and C.yellow or C.sub, TextXAlignment = Enum.TextXAlignment.Right })
	end

	local _, shC = UI.panel(root, UDim2.new(0, 900, 0, 208), UDim2.new(0, 370, 0, 200), "Трофеи и форма")
	UI.text(shC, "🏆 " .. #d.trophies .. (#d.trophies > 0 and (" · последний: " .. d.trophies[#d.trophies].name) or ""), UDim2.new(0, 14, 0, 0), UDim2.new(1, -28, 0, 18), { TextSize = 11, TextColor3 = C.yellow })
	Art.shirt(shC, d.team.color, UDim2.new(0, 40, 0, 26), 130, nil, d.team.emblem)
	Art.shirt(shC, d.team.color, UDim2.new(0, 200, 0, 26), 130, d.team.short)

	local _, mvC = UI.panel(root, UDim2.new(0, 900, 0, 414), UDim2.new(0, 370, 1, -420), "Движения состава")
	if #d.moves == 0 then
		UI.text(mvC, "Изменений состава пока не было", UDim2.new(0, 14, 0, 0), UDim2.new(1, -28, 0, 20), { TextSize = 12, TextColor3 = C.dim })
	end
	for i, mv in ipairs(d.moves) do
		if i > 5 then
			break
		end
		local y = (i - 1) * 30
		UI.text(mvC, mv.date, UDim2.new(0, 14, 0, y), UDim2.new(0, 50, 0, 28), { TextSize = 10, TextColor3 = C.dim })
		UI.text(mvC, mv.text, UDim2.new(0, 64, 0, y), UDim2.new(1, -78, 0, 28), { TextSize = 10, TextWrapped = true, TextTruncate = Enum.TextTruncate.None })
	end
end

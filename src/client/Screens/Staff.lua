-- Staff: текущий персонал, сравнение с лигой, свободные специалисты
return function(App, root)
	local UI = App.UI
	local C = UI.C
	local Util = App.Util
	local d = App.call("staff")
	if not d then
		return
	end

	-- таблица текущего персонала
	local left = UI.panel(root, UDim2.new(0, 10, 0, 6), UDim2.new(0, 850, 0, 256))
	local rows = {}
	for _, e in ipairs(d.current) do
		rows[#rows + 1] = { role = e.role, roleName = e.roleName, s = e.staff }
	end
	UI.table(left, UDim2.new(0, 6, 0, 4), UDim2.new(1, -12, 1, -8), {
		{ name = "Сотрудник", w = 150, render = function(cell, r)
			if r.s then
				UI.avatar(cell, r.s.id, UDim2.new(0, 0, 0, 2), 26)
				UI.text(cell, r.s.nick, UDim2.new(0, 32, 0, 0), UDim2.new(1, -32, 1, 0), { TextSize = 13, Font = UI.BOLD })
			else
				UI.text(cell, "Вакансия", UDim2.new(0, 32, 0, 0), UDim2.new(1, -32, 1, 0), { TextSize = 12, TextColor3 = C.dim })
			end
		end },
		{ name = "Нац.", w = 34, render = function(cell, r)
			if r.s then
				UI.flag(cell, r.s.country, UDim2.new(0, 0, 0, 8), 22, 14)
			end
		end },
		{ name = "Возр.", w = 40, key = function(r)
			return r.s and r.s.age or "-"
		end, align = "c" },
		{ name = "Умение", w = 80, render = function(cell, r)
			if r.s then
				UI.stars(cell, r.s.stars, UDim2.new(0, 0, 0, 8), 13)
			end
		end },
		{ name = "Потенциал", w = 80, render = function(cell, r)
			if r.s then
				UI.stars(cell, r.s.pot, UDim2.new(0, 0, 0, 8), 13, C.starPot)
			end
		end },
		{ name = "Предпочитает", w = 120, key = function(r)
			return r.s and r.s.bestRoleName or "-"
		end, color = function(r)
			return (r.s and r.s.bestRole == r.role) and C.green or C.sub
		end },
		{ name = "Зарплата", w = 60, key = function(r)
			return r.s and Util.shortMoney(r.s.salary) or "-"
		end, align = "r" },
		{ name = "Контракт", w = 84, key = function(r)
			return r.s and r.s.expiry or "-"
		end, align = "r" },
		{ name = "Должность", w = 120, key = "roleName" },
		{ name = "", w = 70, render = function(cell, r)
			if r.s then
				UI.button(cell, "Уволить", UDim2.new(0, 0, 0, 4), UDim2.new(0, 64, 0, 22), C.red, function()
					UI.confirm("Уволить " .. r.s.nick .. "? Компенсация — 3 месячные зарплаты.", function()
						if App.act("fireStaff", { sid = r.s.id }, "Сотрудник уволен") then
							App.refreshHeader()
							App.reload()
						end
					end, "Уволить")
				end, { TextSize = 11 })
			end
		end },
	}, rows, { rowHeight = 32 })

	-- сравнение с лигой
	local cp = UI.panel(root, UDim2.new(0, 10, 0, 268), UDim2.new(0, 850, 1, -274))
	UI.title(cp, "Сравнение персонала с лигой", UDim2.new(0, 12, 0, 6), UDim2.new(0, 260, 0, 16))
	local legend = UI.frame(cp, UDim2.new(0, 280, 0, 12), UDim2.new(0, 22, 0, 3), C.yellow)
	UI.text(cp, "средний уровень лиги", UDim2.new(0, 308, 0, 5), UDim2.new(0, 200, 0, 16), { TextSize = 11, TextColor3 = C.sub })
	local chartTop, chartH = 40, 220
	UI.frame(cp, UDim2.new(0, 20, 0, chartTop), UDim2.new(1, -40, 0, 2), C.line)
	UI.frame(cp, UDim2.new(0, 20, 0, chartTop + chartH), UDim2.new(1, -40, 0, 2), C.line)
	local n = #d.compare
	local slot = math.floor((850 - 40) / n)
	local popup = nil
	for i, c in ipairs(d.compare) do
		local cx = 20 + (i - 1) * slot + math.floor(slot / 2)
		local bg = UI.frame(cp, UDim2.new(0, cx - 14, 0, chartTop + 2), UDim2.new(0, 28, 0, chartH - 2), C.panel2)
		local h = math.floor(chartH * math.clamp(c.own / 100, 0, 1))
		local col = c.own >= c.avg and C.teal or C.orange
		local bar = UI.button(cp, "", UDim2.new(0, cx - 14, 0, chartTop + chartH - h), UDim2.new(0, 28, 0, math.max(2, h)), col, function()
			if popup then
				popup:Destroy()
			end
			popup = UI.frame(cp, UDim2.new(0, math.clamp(cx + 20, 10, 850 - 240), 0, chartTop + 20), UDim2.new(0, 220, 0, 150), C.bg2)
			popup.ZIndex = 10
			UI.corner(popup, 4)
			UI.stroke(popup, C.line)
			UI.text(popup, string.upper(c.roleName), UDim2.new(0, 10, 0, 6), UDim2.new(1, -40, 0, 16), { TextSize = 11, Font = UI.BOLD, ZIndex = 11 })
			local x = UI.button(popup, "✕", UDim2.new(1, -26, 0, 4), UDim2.new(0, 20, 0, 20), C.panel2, function()
				popup:Destroy()
				popup = nil
			end, { TextSize = 10 })
			x.ZIndex = 11
			local function line(y, label, entry)
				UI.text(popup, label, UDim2.new(0, 10, 0, y), UDim2.new(1, -20, 0, 14), { TextSize = 10, TextColor3 = C.sub, ZIndex = 11 })
				if entry then
					local e = UI.teamBadge(popup, entry.team, UDim2.new(0, 10, 0, y + 16), 22)
					e.ZIndex = 11
					UI.text(popup, entry.team.name .. " (" .. entry.v .. ")", UDim2.new(0, 38, 0, y + 16), UDim2.new(1, -46, 0, 22), { TextSize = 12, ZIndex = 11 })
				else
					UI.text(popup, "—", UDim2.new(0, 10, 0, y + 16), UDim2.new(1, -20, 0, 22), { TextSize = 12, ZIndex = 11 })
				end
			end
			line(28, "ЛУЧШИЙ", c.best)
			line(70, "ХУДШИЙ", c.worst)
			UI.text(popup, "Ваш: " .. c.own .. "  ·  среднее: " .. c.avg, UDim2.new(0, 10, 0, 118), UDim2.new(1, -20, 0, 18), { TextSize = 12, TextColor3 = col, ZIndex = 11 })
		end)
		local avgY = chartTop + chartH - math.floor(chartH * math.clamp(c.avg / 100, 0, 1))
		local avgLine = UI.frame(cp, UDim2.new(0, cx - 22, 0, avgY - 1), UDim2.new(0, 44, 0, 3), C.yellow)
		avgLine.ZIndex = 3
		UI.text(cp, c.roleName, UDim2.new(0, cx - slot / 2, 0, chartTop + chartH + 6), UDim2.new(0, slot, 0, 16), { TextSize = 11, TextXAlignment = Enum.TextXAlignment.Center })
		UI.text(cp, tostring(c.own), UDim2.new(0, cx - 30, 0, chartTop + chartH + 22), UDim2.new(0, 60, 0, 14), { TextSize = 10, TextColor3 = col, TextXAlignment = Enum.TextXAlignment.Center })
	end
	UI.text(cp, "Нажмите на столбец, чтобы увидеть лучшую и худшую команду лиги по этой должности", UDim2.new(0, 12, 1, -22), UDim2.new(1, -24, 0, 16), { TextSize = 10, TextColor3 = C.sub })

	-- свободные специалисты
	local _, freeC = UI.panel(root, UDim2.new(0, 870, 0, 6), UDim2.new(0, 400, 1, -12), "Свободные специалисты")
	local roleOpts = {}
	for _, r in ipairs(d.roles) do
		roleOpts[#roleOpts + 1] = { id = r.id, name = r.name }
	end
	UI.table(freeC, UDim2.new(0, 6, 0, 0), UDim2.new(1, -12, 1, -6), {
		{ name = "Специалист", w = 150, render = function(cell, r)
			UI.avatar(cell, r.id, UDim2.new(0, 0, 0, 2), 24)
			UI.text(cell, r.nick, UDim2.new(0, 30, 0, 0), UDim2.new(1, -30, 0, 16), { Font = UI.BOLD, TextSize = 12 })
			UI.text(cell, r.bestRoleName or "", UDim2.new(0, 30, 0, 14), UDim2.new(1, -30, 0, 14), { TextSize = 10, TextColor3 = C.sub })
		end },
		{ name = "Уровень", w = 74, render = function(cell, r)
			UI.stars(cell, r.stars, UDim2.new(0, 0, 0, 8), 12)
		end },
		{ name = "Зарплата", w = 60, key = function(r)
			return Util.shortMoney(r.salary)
		end, align = "r" },
		{ name = "", w = 86, render = function(cell, r)
			UI.button(cell, "Нанять", UDim2.new(0, 6, 0, 3), UDim2.new(0, 74, 0, 24), C.green, function()
				local box, close = UI.modal("Нанять " .. r.nick, 380, 360)
				UI.text(box, "Выберите должность:", UDim2.new(), UDim2.new(1, 0, 0, 20), { TextColor3 = C.sub })
				for i, ro in ipairs(roleOpts) do
					local b = UI.button(box, "", UDim2.new(0, 0, 0, 26 + (i - 1) * 42), UDim2.new(1, 0, 0, 36), ro.id == r.bestRole and C.blue or C.panel2, function()
						close()
						if App.act("hireStaff", { sid = r.id, role = ro.id }, r.nick .. " нанят") then
							App.refreshHeader()
							App.reload()
						end
					end)
					UI.text(b, ro.name, UDim2.new(0, 10, 0, 0), UDim2.new(0.6, 0, 1, 0), { TextSize = 13 })
					UI.stars(b, r.roleStars[ro.id] or 0, UDim2.new(1, -86, 0, 11), 14)
				end
			end, { TextSize = 12 })
		end },
	}, d.free, { rowHeight = 32 })
end

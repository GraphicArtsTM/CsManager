-- Squad: состав команды
return function(App, root)
	local UI = App.UI
	local C = UI.C
	local Util = App.Util
	local data = App.call("squad")
	if not data then
		return
	end

	local _, rosterC = UI.panel(root, UDim2.new(0, 10, 0, 6), UDim2.new(0, 900, 0, 330), "Состав (первые 5 — основа, " .. #data.players .. "/" .. data.maxRoster .. ")")
	local STATUS = { Star = "Звезда", Regular = "Основной", Rotation = "Ротация" }
	UI.table(rosterC, UDim2.new(0, 6, 0, 0), UDim2.new(1, -12, 1, -6), {
		{ name = "", w = 54, render = function(cell, r)
			local up = UI.button(cell, "▲", UDim2.new(0, 0, 0, 3), UDim2.new(0, 22, 0, 22), C.panel2, function()
				if r.idx > 1 and App.call("swapRoster", { i = r.idx, j = r.idx - 1 }) then
					App.reload()
				end
			end, { TextSize = 10 })
			local dn = UI.button(cell, "▼", UDim2.new(0, 25, 0, 3), UDim2.new(0, 22, 0, 22), C.panel2, function()
				if r.idx < #data.players and App.call("swapRoster", { i = r.idx, j = r.idx + 1 }) then
					App.reload()
				end
			end, { TextSize = 10 })
			up.Visible = r.idx > 1
			dn.Visible = r.idx < #data.players
		end },
		{ name = "Игрок", w = 150, render = function(cell, r)
			UI.frame(cell, UDim2.new(0, 0, 0, 4), UDim2.new(0, 3, 0, 20), r.starter and C.green or C.dim)
			UI.avatar(cell, r.id, UDim2.new(0, 7, 0, 2), 24)
			UI.text(cell, r.nick, UDim2.new(0, 36, 0, 0), UDim2.new(1, -66, 1, 0), { Font = UI.BOLD, TextSize = 13 })
			UI.flag(cell, r.country, UDim2.new(1, -28, 0, 7), 22, 14)
		end },
		{ name = "Роль", w = 72, render = function(cell, r)
			local x = 0
			if r.igl then
				local b = UI.frame(cell, UDim2.new(0, x, 0, 6), UDim2.new(0, 32, 0, 16), C.yellow)
				UI.corner(b, 3)
				UI.text(b, "IGL", UDim2.new(), UDim2.new(1, 0, 1, 0), { TextSize = 10, Font = UI.BOLD, TextColor3 = C.bg, TextXAlignment = Enum.TextXAlignment.Center })
				x = x + 36
			end
			if r.sniper then
				local b = UI.frame(cell, UDim2.new(0, x, 0, 6), UDim2.new(0, 34, 0, 16), C.teal)
				UI.corner(b, 3)
				UI.text(b, "AWP", UDim2.new(), UDim2.new(1, 0, 1, 0), { TextSize = 10, Font = UI.BOLD, TextXAlignment = Enum.TextXAlignment.Center })
			end
		end },
		{ name = "Возр.", w = 44, key = "age", align = "c" },
		{ name = "Умение", w = 80, render = function(cell, r)
			UI.starRange(cell, r.stars, UDim2.new(0, 0, 0, 6), 14)
		end },
		{ name = "Потенциал", w = 80, render = function(cell, r)
			UI.starRange(cell, r.pot, UDim2.new(0, 0, 0, 6), 14, C.starPot)
		end },
		{ name = "Статус", w = 72, key = function(r)
			return STATUS[r.status] or "-"
		end },
		{ name = "Энергия", w = 60, render = function(cell, r)
			UI.bar(cell, r.energy / 100, r.energy > 60 and C.green or (r.energy > 30 and C.yellow or C.red), UDim2.new(0, 0, 0, 10), UDim2.new(1, -8, 0, 6))
		end },
		{ name = "Настр.", w = 56, render = function(cell, r)
			UI.bar(cell, r.mood / 100, r.mood > 60 and C.green or (r.mood > 35 and C.yellow or C.red), UDim2.new(0, 0, 0, 10), UDim2.new(1, -8, 0, 6))
		end },
		{ name = "Рейт.", w = 46, key = function(r)
			return r.rating and string.format("%.2f", r.rating) or "-"
		end, align = "c" },
		{ name = "Зарплата", w = 80, key = function(r)
			return Util.shortMoney(r.salary or 0)
		end, align = "r" },
		{ name = "Контракт", w = 96, key = "expiry", align = "r" },
	}, data.players, { rowHeight = 28, onClick = function(r)
		App.openPlayer(r.id)
	end })

	-- Сыгранность
	local _, chemC = UI.panel(root, UDim2.new(0, 920, 0, 6), UDim2.new(0, 350, 0, 330), "Сыгранность")
	UI.text(chemC, data.cohesion .. " / " .. data.chem.cap, UDim2.new(0, 14, 0, 0), UDim2.new(1, -28, 0, 34), { Font = UI.BOLD, TextSize = 28, TextColor3 = data.cohesion >= 60 and C.green or C.yellow })
	UI.bar(chemC, data.cohesion / 100, C.green, UDim2.new(0, 14, 0, 40), UDim2.new(1, -28, 0, 8))
	UI.frame(chemC, UDim2.new(0, 14 + math.floor(322 * data.chem.cap / 100), 0, 36), UDim2.new(0, 2, 0, 16), C.yellow)
	UI.text(chemC, "Предел сыгранности зависит от общих языков, характеров и лидерства капитана. Растёт от тренировок «Сыгранность» и комнаты отдыха.", UDim2.new(0, 14, 0, 58), UDim2.new(1, -28, 0, 60), { TextWrapped = true, TextSize = 12, TextColor3 = C.sub, TextTruncate = Enum.TextTruncate.None, TextYAlignment = Enum.TextYAlignment.Top })
	UI.text(chemC, "Языковая совместимость: " .. data.chem.lang .. "%", UDim2.new(0, 14, 0, 124), UDim2.new(1, -28, 0, 20), { TextColor3 = data.chem.lang >= 60 and C.green or C.orange })
	UI.text(chemC, "Конфликты характеров:", UDim2.new(0, 14, 0, 150), UDim2.new(1, -28, 0, 20))
	if #data.chem.conflicts == 0 then
		UI.text(chemC, "нет", UDim2.new(0, 14, 0, 172), UDim2.new(1, -28, 0, 20), { TextColor3 = C.green })
	end
	for i, c in ipairs(data.chem.conflicts) do
		if i > 5 then
			break
		end
		UI.text(chemC, "⚡ " .. c[1] .. " — " .. c[2], UDim2.new(0, 14, 0, 150 + i * 22), UDim2.new(1, -28, 0, 20), { TextColor3 = C.red, TextSize = 13 })
	end

	-- Персонал
	local _, stC = UI.panel(root, UDim2.new(0, 10, 0, 344), UDim2.new(0, 560, 1, -350), "Персонал")
	for i, s in ipairs(data.staff) do
		local y = (i - 1) * 32
		UI.text(stC, s.roleName, UDim2.new(0, 14, 0, y), UDim2.new(0, 180, 0, 28), { TextColor3 = C.sub, TextSize = 13 })
		if s.name then
			UI.text(stC, s.name, UDim2.new(0, 200, 0, y), UDim2.new(0, 170, 0, 28), { Font = UI.BOLD, TextSize = 13 })
			UI.stars(stC, s.stars, UDim2.new(0, 380, 0, y + 7), 14)
		else
			UI.text(stC, "Вакансия", UDim2.new(0, 200, 0, y), UDim2.new(0, 170, 0, 28), { TextColor3 = C.dim, TextSize = 13 })
		end
	end
	UI.button(stC, "Персонал →", UDim2.new(1, -130, 1, -36), UDim2.new(0, 116, 0, 28), C.blue, function()
		App.go("Staff")
	end)

	-- Академия
	local _, acC = UI.panel(root, UDim2.new(0, 580, 0, 344), UDim2.new(0, 690, 1, -350), "Академия")
	if #data.academy == 0 then
		UI.text(acC, "В академии нет игроков. Постройте академию в разделе «База» — набор проходит 1 марта.", UDim2.new(0, 14, 0, 4), UDim2.new(1, -28, 0, 40), { TextWrapped = true, TextColor3 = C.sub, TextSize = 13, TextTruncate = Enum.TextTruncate.None })
	else
		UI.table(acC, UDim2.new(0, 6, 0, 0), UDim2.new(1, -12, 1, -6), {
			{ name = "Игрок", w = 180, render = function(cell, r)
				UI.flag(cell, r.country, UDim2.new(0, 0, 0, 5))
				UI.text(cell, r.nick, UDim2.new(0, 32, 0, 0), UDim2.new(1, -32, 1, 0), { Font = UI.BOLD, TextSize = 13 })
			end },
			{ name = "Возр.", w = 50, key = "age", align = "c" },
			{ name = "Умение", w = 90, render = function(cell, r)
				UI.starRange(cell, r.stars, UDim2.new(0, 0, 0, 5), 14)
			end },
			{ name = "Потенциал", w = 90, render = function(cell, r)
				UI.starRange(cell, r.pot, UDim2.new(0, 0, 0, 5), 14, C.starPot)
			end },
			{ name = "", w = 200, render = function(cell, r)
				UI.button(cell, "В основу", UDim2.new(0, 0, 0, 2), UDim2.new(0, 90, 0, 22), C.green, function()
					if App.act("academyPromote", { pid = r.id }, "Игрок переведён в основной состав") then
						App.reload()
					end
				end, { TextSize = 12 })
				UI.button(cell, "Отчислить", UDim2.new(0, 96, 0, 2), UDim2.new(0, 90, 0, 22), C.red, function()
					UI.confirm("Отчислить " .. r.nick .. " из академии?", function()
						if App.act("academyRelease", { pid = r.id }) then
							App.reload()
						end
					end)
				end, { TextSize = 12 })
			end },
		}, data.academy, { onClick = function(r)
			App.openPlayer(r.id)
		end })
	end
end

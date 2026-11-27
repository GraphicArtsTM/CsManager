-- Board: доверие владельца, разбивка оценок, цели, тренеры других команд
return function(App, root)
	local UI = App.UI
	local C = UI.C
	local Art = UI.Art
	local Util = App.Util
	local d = App.call("board")
	if not d then
		return
	end

	local left = UI.panel(root, UDim2.new(0, 10, 0, 6), UDim2.new(0, 560, 1, -12))
	UI.avatar(left, d.ownerSeed, UDim2.new(0, 18, 0, 14), 70)
	UI.text(left, d.owner, UDim2.new(0, 18, 0, 86), UDim2.new(0, 70, 0, 18), { TextSize = 12, TextXAlignment = Enum.TextXAlignment.Center })
	local bubble = UI.frame(left, UDim2.new(0, 108, 0, 14), UDim2.new(1, -124, 0, 86), C.panel2)
	UI.corner(bubble, 6)
	UI.stroke(bubble, C.line)
	local tail = UI.frame(left, UDim2.new(0, 101, 0, 40), UDim2.new(0, 14, 0, 14), C.panel2)
	tail.Rotation = 45
	local secCol = d.security >= 60 and C.green or (d.security >= 30 and C.yellow or C.red)
	UI.text(bubble, "ДОВЕРИЕ ВЛАДЕЛЬЦА: " .. d.security .. "%", UDim2.new(0, 14, 0, 8), UDim2.new(1, -28, 0, 18), { Font = UI.BOLD, TextSize = 13, TextColor3 = secCol })
	UI.text(bubble, d.mood, UDim2.new(0, 14, 0, 28), UDim2.new(1, -28, 0, 36), { TextSize = 12, TextWrapped = true, TextTruncate = Enum.TextTruncate.None, TextYAlignment = Enum.TextYAlignment.Top })
	UI.bar(bubble, d.security / 100, secCol, UDim2.new(0, 14, 0, 70), UDim2.new(1, -28, 0, 6))

	UI.title(left, "Разбивка", UDim2.new(0, 18, 0, 116))
	for i, it in ipairs(d.items) do
		local col = (i - 1) % 2
		local row = math.floor((i - 1) / 2)
		local cell = UI.frame(left, UDim2.new(0, 10 + col * 272, 0, 138 + row * 78), UDim2.new(0, 266, 0, 72), C.bg2)
		cell.BackgroundTransparency = 0.3
		UI.corner(cell, 4)
		Art.grade(cell, it.grade, UDim2.new(0, 12, 0, 18), 36)
		UI.text(cell, string.upper(it.name) .. ": " .. (it.grade == "?" and "ОЖИДАНИЕ" or it.grade), UDim2.new(0, 58, 0, 8), UDim2.new(1, -66, 0, 16), { TextSize = 11, Font = UI.BOLD, TextColor3 = it.grade == "F" and C.red or C.sub })
		UI.text(cell, it.text, UDim2.new(0, 58, 0, 26), UDim2.new(1, -66, 0, 42), { TextSize = 11, TextWrapped = true, TextTruncate = Enum.TextTruncate.None, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = C.text })
	end
	local gy = 138 + 4 * 78 + 4
	if d.goals then
		UI.title(left, "Цели сезона «" .. d.goals.season .. "» (" .. (d.goals.level == "high" and "высокие" or "обычные") .. ")", UDim2.new(0, 18, 0, gy), UDim2.new(1, -36, 0, 16))
		UI.text(left, "Бюджет владельца: " .. Util.money(d.goals.budget) .. " в месяц", UDim2.new(0, 18, 0, gy + 20), UDim2.new(1, -36, 0, 18), { TextSize = 12, TextColor3 = C.sub })
	elseif d.offer then
		UI.button(left, "Выберите цели на сезон во входящих →", UDim2.new(0, 18, 0, gy), UDim2.new(1, -36, 0, 30), C.red, function()
			App.go("Home", { pending = true })
		end, { TextSize = 13 })
	end
	if #d.history > 0 then
		local parts = {}
		for i, h in ipairs(d.history) do
			if i > 4 then
				break
			end
			parts[#parts + 1] = h.season .. ": " .. h.grade
		end
		UI.text(left, "История: " .. table.concat(parts, "  ·  "), UDim2.new(0, 18, 0, gy + 40), UDim2.new(1, -36, 0, 18), { TextSize = 12, TextColor3 = C.sub })
	end

	-- тренеры
	local _, rc = UI.panel(root, UDim2.new(0, 580, 0, 6), UDim2.new(0, 690, 1, -12), "Главные тренеры топ-команд")
	for _, r in ipairs(d.coaches) do
		r._highlight = r.isUser
	end
	local STATUS_COL = { ["Стабильно"] = C.green, ["Неуверенно"] = C.yellow, ["Под угрозой"] = C.red, ["Ожидание"] = C.sub }
	UI.table(rc, UDim2.new(0, 6, 0, 0), UDim2.new(1, -12, 1, -6), {
		{ name = "Команда", w = 210, render = function(cell, r)
			UI.teamBadge(cell, r, UDim2.new(0, 0, 0, 2), 24)
			UI.text(cell, r.name, UDim2.new(0, 30, 0, 0), UDim2.new(1, -30, 1, 0), { TextSize = 13, Font = r.isUser and UI.BOLD or UI.FONT, TextColor3 = r.isUser and C.orange or C.text })
		end },
		{ name = "Рейтинг", w = 110, key = function(r)
			return "#" .. tostring(r.rank) .. "  " .. tostring(r.points or 0)
		end },
		{ name = "Репутация", w = 100, render = function(cell, r)
			UI.stars(cell, r.rep or 0, UDim2.new(0, 0, 0, 8), 13)
		end },
		{ name = "Тренер", w = 120, key = "coach" },
		{ name = "Положение", w = 110, key = "status", color = function(r)
			return STATUS_COL[r.status] or C.sub
		end },
	}, d.coaches, { rowHeight = 28, onClick = function(r)
		App.openTeam(r.id)
	end })
end

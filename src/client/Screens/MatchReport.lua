-- MatchReport: подробный отчёт о сыгранном матче (карты, статистика, первые дуэли, матрица убийств)
return function(App, root, args)
	local UI = App.UI
	local C = UI.C
	local r = App.call("matchReport", { id = args and args.id })
	if not r then
		UI.text(root, "Отчёт о матче недоступен — сохраняются последние 6 матчей.", UDim2.new(0, 20, 0, 20), UDim2.new(1, -40, 0, 30), { TextColor3 = C.sub })
		return
	end
	local CEN = Enum.TextXAlignment.Center
	local RIGHT = Enum.TextXAlignment.Right
	local refs = { r.user, r.opp }
	local REASON_ICON = { e = "☠", b = "💣", d = "✂", t = "⏱" }

	---------------------------------------------------------------------
	-- Шапка: турнир, счёт, рейтинг до/после
	---------------------------------------------------------------------
	local head = UI.panel(root, UDim2.new(0, 10, 0, 6), UDim2.new(0, 470, 0, 204))
	UI.text(head, r.tour, UDim2.new(0, 12, 0, 8), UDim2.new(1, -24, 0, 18), { TextSize = 13, Font = UI.BOLD, TextXAlignment = CEN })
	UI.text(head, r.label .. " · " .. r.date .. " · BO" .. r.bo, UDim2.new(0, 12, 0, 26), UDim2.new(1, -24, 0, 16), { TextSize = 11, TextColor3 = C.sub, TextXAlignment = CEN })
	UI.teamBadge(head, r.user, UDim2.new(0, 16, 0, 52), 30)
	UI.text(head, r.user.name, UDim2.new(0, 52, 0, 56), UDim2.new(0, 150, 0, 22), { TextSize = 14, Font = UI.BOLD })
	local sc = UI.frame(head, UDim2.new(0.5, -40, 0, 54), UDim2.new(0, 80, 0, 28), r.won and C.greenD or Color3.fromRGB(96, 42, 42))
	UI.corner(sc, 4)
	UI.text(sc, r.score[1] .. " : " .. r.score[2], UDim2.new(), UDim2.new(1, 0, 1, 0), { TextSize = 18, Font = UI.BOLD, TextXAlignment = CEN })
	UI.teamBadge(head, r.opp, UDim2.new(1, -46, 0, 52), 30)
	UI.text(head, r.opp.name, UDim2.new(1, -202, 0, 56), UDim2.new(0, 150, 0, 22), { TextSize = 14, Font = UI.BOLD, TextXAlignment = RIGHT })
	UI.text(head, "ДО МАТЧА", UDim2.new(0, 190, 0, 100), UDim2.new(0, 110, 0, 14), { TextSize = 9, TextColor3 = C.sub, TextXAlignment = CEN })
	UI.text(head, "ПОСЛЕ МАТЧА", UDim2.new(0, 330, 0, 100), UDim2.new(0, 120, 0, 14), { TextSize = 9, TextColor3 = C.sub, TextXAlignment = CEN })
	for i = 1, 2 do
		local y = 118 + (i - 1) * 40
		UI.text(head, refs[i].name, UDim2.new(0, 16, 0, y), UDim2.new(0, 170, 0, 30), { TextSize = 12 })
		UI.text(head, "#" .. r.before[(i - 1) * 2 + 1] .. "  " .. r.before[(i - 1) * 2 + 2] .. " очк.", UDim2.new(0, 190, 0, y), UDim2.new(0, 110, 0, 30), { TextSize = 12, TextXAlignment = CEN })
		local dl = r.delta[i]
		UI.text(head, (dl >= 0 and "+" or "") .. dl, UDim2.new(0, 330, 0, y - 4), UDim2.new(0, 120, 0, 14), { TextSize = 10, TextColor3 = dl >= 0 and C.green or C.red, TextXAlignment = CEN })
		UI.text(head, "#" .. r.after[(i - 1) * 2 + 1] .. "  " .. r.after[(i - 1) * 2 + 2] .. " очк.", UDim2.new(0, 330, 0, y + 10), UDim2.new(0, 120, 0, 20), { TextSize = 12, Font = UI.BOLD, TextXAlignment = CEN })
	end

	-- переключатель карт
	local selP = UI.panel(root, UDim2.new(0, 490, 0, 6), UDim2.new(0, 330, 0, 204))
	local statP = UI.panel(root, UDim2.new(0, 830, 0, 6), UDim2.new(0, 440, 0, 204))
	local tableP = UI.panel(root, UDim2.new(0, 10, 0, 218), UDim2.new(0, 640, 0, 380))
	local rightP = UI.panel(root, UDim2.new(0, 660, 0, 218), UDim2.new(0, 610, 0, 380))
	local selBtns = {}
	local render

	for i, v in ipairs(r.views) do
		local col = (i - 1) % 2
		local row = math.floor((i - 1) / 2)
		local b = UI.button(selP, "", UDim2.new(0, 10 + col * 158, 0, 10 + row * 64), UDim2.new(0, 150, 0, 58), C.panel2, function()
			render(i)
		end)
		UI.text(b, v.name, UDim2.new(0, 8, 0, 6), UDim2.new(1, -16, 0, 18), { TextSize = 13, Font = UI.BOLD, TextXAlignment = CEN })
		local s = v.score or r.score
		UI.text(b, s[1] .. " : " .. s[2], UDim2.new(0, 8, 0, 28), UDim2.new(1, -16, 0, 22), { TextSize = 16, Font = UI.BOLD, TextXAlignment = CEN, TextColor3 = s[1] > s[2] and C.green or C.red })
		selBtns[i] = b
	end

	---------------------------------------------------------------------
	-- Содержимое для выбранной карты
	---------------------------------------------------------------------
	render = function(idx)
		for i, b in ipairs(selBtns) do
			b.BackgroundColor3 = i == idx and C.blue or C.panel2
		end
		local view = r.views[idx]
		local d = view.data
		-- статистика команд
		UI.clear(statP)
		UI.teamBadge(statP, r.user, UDim2.new(0, 160, 0, 8), 22)
		UI.teamBadge(statP, r.opp, UDim2.new(1, -36, 0, 8), 22)
		local stats = {
			{ "Рейтинг команды", d.rating[1], d.rating[2], true },
			{ "Первые убийства", d.ts[1].fk, d.ts[2].fk },
			{ "Выигранные клатчи", d.ts[1].clutches, d.ts[2].clutches },
			{ "Сейвы", d.ts[1].saves, d.ts[2].saves },
			{ "Полные закупки", d.ts[1].fullBuys, d.ts[2].fullBuys },
		}
		for i, s in ipairs(stats) do
			local y = 38 + (i - 1) * 32
			UI.text(statP, UI.upper(s[1]), UDim2.new(0, 12, 0, y), UDim2.new(0, 140, 0, 20), { TextSize = 10, TextColor3 = C.sub })
			UI.text(statP, s[4] and string.format("%.2f", s[2]) or tostring(s[2]), UDim2.new(0, 150, 0, y), UDim2.new(0, 40, 0, 20), { TextSize = 12, Font = UI.BOLD })
			local tot = s[2] + s[3]
			UI.bar(statP, tot > 0 and s[2] / tot or 0.5, C.blue, UDim2.new(0, 196, 0, y + 7), UDim2.new(0, 176, 0, 8), C.orange:Lerp(C.bg2, 0.3))
			UI.text(statP, s[4] and string.format("%.2f", s[3]) or tostring(s[3]), UDim2.new(1, -52, 0, y), UDim2.new(0, 40, 0, 20), { TextSize = 12, Font = UI.BOLD, TextXAlignment = RIGHT })
		end
		-- таблицы игроков
		UI.clear(tableP)
		local heads = { { "", 12, 150 }, { "У", 170, 36 }, { "П", 210, 36 }, { "С", 250, 36 }, { "ADR", 290, 44 }, { "ПД%", 340, 50 }, { "УПД%", 396, 54 }, { "РЕЙТ.", 456, 50 }, { "", 512, 60 } }
		local best, bestR = nil, -1
		for ti = 1, 2 do
			for _, p in ipairs(d.players[ti]) do
				if p.rating > bestR then
					best, bestR = p.id, p.rating
				end
			end
		end
		for ti = 1, 2 do
			local y0 = 8 + (ti - 1) * 180
			UI.teamBadge(tableP, refs[ti], UDim2.new(0, 12, 0, y0), 18)
			UI.text(tableP, UI.upper(refs[ti].name), UDim2.new(0, 36, 0, y0), UDim2.new(0, 130, 0, 18), { TextSize = 10, Font = UI.BOLD })
			for j, hd in ipairs(heads) do
				if j > 1 then
					UI.text(tableP, hd[1], UDim2.new(0, hd[2], 0, y0 + 2), UDim2.new(0, hd[3], 0, 14), { TextSize = 9, TextColor3 = C.sub })
				end
			end
			local rows = {}
			for _, p in ipairs(d.players[ti]) do
				rows[#rows + 1] = p
			end
			table.sort(rows, function(a, b)
				return a.rating > b.rating
			end)
			for i, p in ipairs(rows) do
				local y = y0 + 24 + (i - 1) * 28
				local row = UI.frame(tableP, UDim2.new(0, 6, 0, y), UDim2.new(1, -12, 0, 26), i % 2 == 0 and C.row or C.panel2)
				UI.corner(row, 3)
				local rc = p.rating >= 1.1 and C.green or (p.rating >= 0.9 and C.text or (p.rating >= 0.7 and C.yellow or C.red))
				local vals = { p.nick, p.k, p.a, p.d, p.adr, p.oa .. "%", p.os .. "%", string.format("%.2f", p.rating) }
				for j, v in ipairs(vals) do
					local hd = heads[j]
					UI.text(row, tostring(v), UDim2.new(0, hd[2] - 6, 0, 0), UDim2.new(0, hd[3], 1, 0), { TextSize = 12, Font = (j == 1 or j == 8) and UI.BOLD or UI.FONT, TextColor3 = j == 8 and rc or C.text })
				end
				if p.id == best then
					local mv = UI.frame(row, UDim2.new(0, 506, 0, 4), UDim2.new(0, 46, 0, 18), C.blue)
					UI.corner(mv, 3)
					UI.text(mv, "MVP", UDim2.new(), UDim2.new(1, 0, 1, 0), { TextSize = 10, Font = UI.BOLD, TextXAlignment = CEN })
				end
			end
		end
		UI.text(tableP, "ПД% — участие в первой дуэли раунда, УПД% — доля выигранных первых дуэлей", UDim2.new(0, 12, 1, -18), UDim2.new(1, -24, 0, 14), { TextSize = 9, TextColor3 = C.dim })
		-- итог, ход карты, матрица убийств
		UI.clear(rightP)
		UI.text(rightP, "ИТОГ", UDim2.new(0, 12, 0, 6), UDim2.new(0, 100, 0, 14), { TextSize = 9, TextColor3 = C.sub })
		UI.text(rightP, r.title, UDim2.new(0, 12, 0, 20), UDim2.new(1, -24, 0, 18), { TextSize = 13, Font = UI.BOLD })
		UI.text(rightP, r.text, UDim2.new(0, 12, 0, 40), UDim2.new(1, -24, 0, 54), { TextSize = 11, TextColor3 = C.sub, TextWrapped = true, TextTruncate = Enum.TextTruncate.None, TextYAlignment = Enum.TextYAlignment.Top })
		UI.text(rightP, "ХОД КАРТЫ", UDim2.new(0, 12, 0, 98), UDim2.new(0, 100, 0, 14), { TextSize = 9, TextColor3 = C.sub })
		if d.timeline then
			local n = math.floor(#d.timeline / 2)
			local w = math.min(18, math.floor((610 - 24) / math.max(1, n)))
			for i = 1, n do
				local who = string.sub(d.timeline, i * 2 - 1, i * 2 - 1)
				local why = string.sub(d.timeline, i * 2, i * 2)
				local chip = UI.frame(rightP, UDim2.new(0, 12 + (i - 1) * w, 0, 114 + (who == "u" and 0 or 20)), UDim2.new(0, w - 2, 0, 18), who == "u" and C.blue or C.orange)
				UI.corner(chip, 2)
				UI.text(chip, REASON_ICON[why] or "", UDim2.new(), UDim2.new(1, 0, 1, 0), { TextSize = 9, TextXAlignment = CEN })
			end
		else
			UI.text(rightP, "Выберите карту, чтобы увидеть ход раундов", UDim2.new(0, 12, 0, 116), UDim2.new(1, -24, 0, 16), { TextSize = 11, TextColor3 = C.dim })
		end
		UI.text(rightP, "МАТРИЦА УБИЙСТВ (синие — убили вы, оранжевые — убили вас)", UDim2.new(0, 12, 0, 160), UDim2.new(1, -24, 0, 14), { TextSize = 9, TextColor3 = C.sub })
		local cw = math.floor((610 - 130) / 5)
		for j, p in ipairs(d.players[2]) do
			UI.text(rightP, p.nick, UDim2.new(0, 120 + (j - 1) * cw, 0, 178), UDim2.new(0, cw, 0, 16), { TextSize = 11, Font = UI.BOLD, TextXAlignment = CEN })
		end
		for i, p in ipairs(d.players[1]) do
			local y = 198 + (i - 1) * 30
			UI.text(rightP, p.nick, UDim2.new(0, 12, 0, y), UDim2.new(0, 104, 0, 24), { TextSize = 11, Font = UI.BOLD })
			for j = 1, 5 do
				local x = 120 + (j - 1) * cw + math.floor(cw / 2) - 26
				local a = UI.frame(rightP, UDim2.new(0, x, 0, y + 2), UDim2.new(0, 24, 0, 20), C.blue)
				UI.corner(a, 3)
				UI.text(a, tostring(d.ku[i][j]), UDim2.new(), UDim2.new(1, 0, 1, 0), { TextSize = 11, Font = UI.BOLD, TextXAlignment = CEN })
				local b = UI.frame(rightP, UDim2.new(0, x + 28, 0, y + 2), UDim2.new(0, 24, 0, 20), C.orange:Lerp(C.panel, 0.25))
				UI.corner(b, 3)
				UI.text(b, tostring(d.ko[i][j]), UDim2.new(), UDim2.new(1, 0, 1, 0), { TextSize = 11, Font = UI.BOLD, TextXAlignment = CEN })
			end
		end
	end
	render(1)
end

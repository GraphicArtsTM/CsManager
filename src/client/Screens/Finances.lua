-- Finances: бюджет (месяц/год), спонсоры со слотами, предложения, форма команды
return function(App, root, args)
	local UI = App.UI
	local C = UI.C
	local Art = UI.Art
	local Util = App.Util
	local d = App.call("finances")
	if not d then
		return
	end
	local b = d.breakdown
	local yearly = args.yearly == true

	-- бюджет
	local left = UI.panel(root, UDim2.new(0, 10, 0, 6), UDim2.new(0, 560, 0, 400))
	UI.text(left, "ТЕКУЩИЙ БАЛАНС", UDim2.new(0, 0, 0, 12), UDim2.new(1, 0, 0, 16), { TextSize = 11, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Center })
	UI.text(left, Util.money(d.balance), UDim2.new(0, 0, 0, 28), UDim2.new(1, 0, 0, 30), { Font = UI.BOLD, TextSize = 24, TextColor3 = UI.moneyColor(d.balance), TextXAlignment = Enum.TextXAlignment.Center })
	local tg = UI.button(left, yearly and "Год ●" or "● Месяц", UDim2.new(1, -110, 0, 12), UDim2.new(0, 96, 0, 24), C.panel2, function()
		App.go("Finances", { yearly = not yearly }, true)
	end, { TextSize = 12 })
	local mul = yearly and 12 or 1
	local function column(x, title, rows, total, positive)
		UI.text(left, title, UDim2.new(0, x, 0, 76), UDim2.new(0, 250, 0, 18), { TextSize = 12, Font = UI.BOLD, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Center })
		if total then
			UI.text(left, "Итог: " .. (total >= 0 and "+" or "") .. Util.money(total), UDim2.new(0, x, 0, 94), UDim2.new(0, 250, 0, 16), { TextSize = 11, TextColor3 = UI.moneyColor(total), TextXAlignment = Enum.TextXAlignment.Center })
		end
		for i, r in ipairs(rows) do
			local y = 116 + (i - 1) * 22
			UI.text(left, r[1], UDim2.new(0, x + 6, 0, y), UDim2.new(0, 150, 0, 20), { TextSize = 12 })
			UI.text(left, Util.money(r[2]), UDim2.new(0, x + 150, 0, y), UDim2.new(0, 96, 0, 20), { TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = positive and C.green or C.red })
		end
	end
	column(14, yearly and "ДОХОДЫ ЗА ГОД (ПЛАН)" or "ДОХОДЫ В МЕСЯЦ", {
		{ "Вклад владельца", b.income.owner * mul },
		{ "Продажа мерча", b.income.merch * mul },
		{ "Спонсоры", b.income.sponsors * mul },
	}, b.net * mul, true)
	column(290, yearly and "РАСХОДЫ ЗА ГОД (ПЛАН)" or "РАСХОДЫ В МЕСЯЦ", {
		{ "Зарплаты игроков", b.expenses.salaries * mul },
		{ "Зарплаты персонала", b.expenses.staff * mul },
		{ "Содержание базы", b.expenses.facilities * mul },
	}, nil, false)
	UI.frame(left, UDim2.new(0, 14, 0, 196), UDim2.new(1, -28, 0, 1), C.line)
	local function vcolumn(x, title, rows, positive)
		UI.text(left, title, UDim2.new(0, x, 0, 206), UDim2.new(0, 250, 0, 18), { TextSize = 12, Font = UI.BOLD, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Center })
		for i, r in ipairs(rows) do
			local y = 230 + (i - 1) * 22
			UI.text(left, r.name, UDim2.new(0, x + 6, 0, y), UDim2.new(0, 150, 0, 20), { TextSize = 12 })
			UI.text(left, Util.money(r.v), UDim2.new(0, x + 150, 0, y), UDim2.new(0, 96, 0, 20), { TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = positive and C.green or C.red })
		end
	end
	vcolumn(14, "ПЕРЕМЕННЫЕ ДОХОДЫ " .. d.year, d.yearIn, true)
	vcolumn(290, "ПЕРЕМЕННЫЕ РАСХОДЫ " .. d.year, d.yearOut, false)

	-- история
	local _, hC = UI.panel(root, UDim2.new(0, 10, 0, 412), UDim2.new(0, 560, 1, -418), "История по месяцам")
	if #d.history == 0 then
		UI.text(hC, "Данные появятся в начале следующего месяца", UDim2.new(0, 14, 0, 4), UDim2.new(1, -28, 0, 20), { TextSize = 12, TextColor3 = C.sub })
	else
		local maxAbs = 1
		for _, h in ipairs(d.history) do
			maxAbs = math.max(maxAbs, math.abs(h.net))
		end
		local n = math.min(12, #d.history)
		local bw = math.floor((540 - 20) / 12)
		for i = 1, n do
			local h = d.history[n - i + 1]
			local x = 14 + (i - 1) * bw
			local hgt = math.max(2, math.floor(math.abs(h.net) / maxAbs * 70))
			local bar = UI.frame(hC, UDim2.new(0, x, 0, h.net >= 0 and (80 - hgt) or 80), UDim2.new(0, bw - 6, 0, hgt), h.net >= 0 and C.green or C.red)
			UI.corner(bar, 2)
			UI.text(hC, h.date, UDim2.new(0, x - 4, 0, 156), UDim2.new(0, bw + 2, 0, 14), { TextSize = 9, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Center })
		end
		UI.frame(hC, UDim2.new(0, 10, 0, 80), UDim2.new(1, -20, 0, 1), C.line)
	end

	-- спонсоры
	local sp = UI.panel(root, UDim2.new(0, 580, 0, 6), UDim2.new(0, 690, 1, -12))
	UI.text(sp, "СПОНСОРЫ", UDim2.new(0, 0, 0, 8), UDim2.new(1, 0, 0, 18), { Font = UI.BOLD, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Center })
	local function repCol(x, label, v)
		UI.text(sp, label, UDim2.new(0, x, 0, 32), UDim2.new(0, 180, 0, 14), { TextSize = 10, TextColor3 = C.sub, Font = UI.BOLD })
		UI.stars(sp, v, UDim2.new(0, x, 0, 48), 15)
	end
	repCol(20, "РЕПУТАЦИЯ КОМАНДЫ", d.teamRep)
	repCol(240, "БРЕНДИНГ-ЦЕНТР", math.min(5, d.branding * 5 / 9))
	repCol(460, "МАКС. УРОВЕНЬ СПОНСОРОВ", d.maxStars)

	local function openOffers()
		local box, close = UI.modal("Предложения спонсоров", 1040, 520)
		if #d.offers == 0 then
			UI.text(box, "Новых предложений нет. Они появляются в начале каждого месяца.", UDim2.new(), UDim2.new(1, 0, 0, 30), { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.sub })
		end
		for i, o in ipairs(d.offers) do
			local x = (i - 1) * 200
			local card = UI.frame(box, UDim2.new(0, x, 0, 0), UDim2.new(0, 190, 1, 0), C.panel2)
			UI.corner(card, 4)
			Art.logo(card, o.name, UDim2.new(0, 25, 0, 10), 140)
			UI.text(card, o.name, UDim2.new(0, 0, 0, 156), UDim2.new(1, 0, 0, 18), { Font = UI.BOLD, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Center })
			UI.stars(card, o.stars, UDim2.new(0.5, -37, 0, 176), 15)
			local function kv(y, k, v, col)
				UI.text(card, k, UDim2.new(0, 0, 0, y), UDim2.new(1, 0, 0, 14), { TextSize = 10, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Center })
				UI.text(card, v, UDim2.new(0, 6, 0, y + 14), UDim2.new(1, -12, 0, 16), { TextSize = 12, TextColor3 = col or C.text, TextXAlignment = Enum.TextXAlignment.Center })
			end
			kv(198, "СРОК КОНТРАКТА", o.months .. " мес.")
			kv(230, "ЕЖЕМЕСЯЧНО", Util.money(o.monthly), C.green)
			kv(262, "БОНУС", Util.money(o.bonus), C.green)
			UI.text(card, "УСЛОВИЕ БОНУСА", UDim2.new(0, 0, 0, 294), UDim2.new(1, 0, 0, 14), { TextSize = 10, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Center })
			UI.text(card, o.cond or "", UDim2.new(0, 8, 0, 308), UDim2.new(1, -16, 0, 44), { TextSize = 11, TextWrapped = true, TextTruncate = Enum.TextTruncate.None, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = C.blueL })
			kv(352, "ДЕЙСТВУЕТ ДО", o.expires)
			UI.button(card, "Принять", UDim2.new(0, 10, 1, -76), UDim2.new(1, -20, 0, 30), C.blue, function()
				if App.act("sponsorAccept", { id = o.id }, "Спонсор подписан", true) then
					close()
					App.refreshHeader()
					App.reload()
				end
			end, { TextSize = 13 })
			UI.button(card, "Отклонить", UDim2.new(0, 10, 1, -40), UDim2.new(1, -20, 0, 30), C.red, function()
				App.call("sponsorDecline", { id = o.id })
				close()
				App.refreshHeader()
				App.reload()
			end, { TextSize = 13 })
		end
	end

	local slots = math.max(3, d.maxSponsors)
	local sw = math.floor((690 - 40) / slots) - 10
	for i = 1, slots do
		local s = d.sponsors[i]
		local x = 20 + (i - 1) * (sw + 10)
		local hdr = UI.frame(sp, UDim2.new(0, x, 0, 76), UDim2.new(0, sw, 0, 24), C.panel2)
		UI.text(hdr, "СЛОТ " .. i, UDim2.new(), UDim2.new(1, 0, 1, 0), { TextSize = 11, Font = UI.BOLD, TextXAlignment = Enum.TextXAlignment.Center })
		local body = UI.frame(sp, UDim2.new(0, x, 0, 102), UDim2.new(0, sw, 0, 230), C.bg2)
		body.BackgroundTransparency = 0.3
		if i > d.maxSponsors then
			UI.text(body, "🔒 Улучшите брендинг-центр", UDim2.new(0, 6, 0.5, -20), UDim2.new(1, -12, 0, 40), { TextSize = 12, TextColor3 = C.dim, TextWrapped = true, TextTruncate = Enum.TextTruncate.None, TextXAlignment = Enum.TextXAlignment.Center })
		elseif s then
			local lsz = math.min(sw - 40, 110)
			Art.logo(body, s.name, UDim2.new(0.5, -lsz / 2, 0, 10), lsz)
			UI.text(body, s.name, UDim2.new(0, 4, 0, lsz + 14), UDim2.new(1, -8, 0, 18), { Font = UI.BOLD, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Center })
			UI.text(body, Util.money(s.monthly) .. "/мес · до " .. s.ends, UDim2.new(0, 4, 0, lsz + 32), UDim2.new(1, -8, 0, 16), { TextSize = 10, TextColor3 = C.green, TextXAlignment = Enum.TextXAlignment.Center })
			UI.text(body, (s.paid and "✓ " or "") .. "Бонус " .. Util.money(s.bonus) .. ": " .. (s.cond or ""), UDim2.new(0, 6, 0, lsz + 50), UDim2.new(1, -12, 0, 50), { TextSize = 10, TextColor3 = C.sub, TextWrapped = true, TextTruncate = Enum.TextTruncate.None, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Top })
		else
			local ob = UI.button(body, "Предложения", UDim2.new(0.5, -60, 0.5, -16), UDim2.new(0, 120, 0, 32), C.blue, openOffers, { TextSize = 13 })
			if #d.offers > 0 then
				local dot = UI.frame(ob, UDim2.new(1, -8, 0, -8), UDim2.new(0, 18, 0, 18), C.red)
				UI.corner(dot, 9)
				UI.text(dot, tostring(#d.offers), UDim2.new(), UDim2.new(1, 0, 1, 0), { TextSize = 10, Font = UI.BOLD, TextXAlignment = Enum.TextXAlignment.Center })
			end
		end
	end
	-- форма
	UI.title(sp, "Форма команды", UDim2.new(0, 20, 0, 344))
	local main = d.sponsors[1] and d.sponsors[1].name or nil
	Art.shirt(sp, d.team.color, UDim2.new(0, 150, 0, 360), 180, main, d.team.emblem)
	Art.shirt(sp, d.team.color, UDim2.new(0, 370, 0, 360), 180, d.team.name)
	UI.text(sp, "спереди", UDim2.new(0, 150, 1, -24), UDim2.new(0, 180, 0, 16), { TextSize = 11, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Center })
	UI.text(sp, "сзади", UDim2.new(0, 370, 1, -24), UDim2.new(0, 180, 0, 16), { TextSize = 11, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Center })
end

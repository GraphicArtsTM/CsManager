-- Finances: финансы и спонсоры
return function(App, root)
	local UI = App.UI
	local C = UI.C
	local Util = App.Util
	local d = App.call("finances")
	if not d then
		return
	end
	local b = d.breakdown

	local _, sumC = UI.panel(root, UDim2.new(0, 10, 0, 6), UDim2.new(0, 420, 1, -12), "Ежемесячный бюджет")
	UI.text(sumC, "Баланс", UDim2.new(0, 14, 0, 0), UDim2.new(1, -28, 0, 18), { TextColor3 = C.sub, TextSize = 12 })
	UI.text(sumC, Util.money(d.balance), UDim2.new(0, 14, 0, 18), UDim2.new(1, -28, 0, 34), { Font = UI.BOLD, TextSize = 28, TextColor3 = UI.moneyColor(d.balance) })
	local y = 66
	local function line(label, v, col)
		UI.text(sumC, label, UDim2.new(0, 24, 0, y), UDim2.new(0, 220, 0, 22), { TextSize = 13, TextColor3 = C.sub })
		UI.text(sumC, Util.money(v), UDim2.new(0, 240, 0, y), UDim2.new(0, 150, 0, 22), { TextSize = 13, TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = col or C.text })
		y = y + 24
	end
	UI.title(sumC, "Доходы", UDim2.new(0, 14, 0, y))
	y = y + 22
	line("Вклад владельца", b.income.owner, C.green)
	line("Спонсоры", b.income.sponsors, C.green)
	line("Мерч (фанаты)", b.income.merch, C.green)
	y = y + 6
	UI.title(sumC, "Расходы", UDim2.new(0, 14, 0, y))
	y = y + 22
	line("Зарплаты игроков", -b.expenses.salaries, C.red)
	line("Зарплаты персонала", -b.expenses.staff, C.red)
	line("Содержание базы", -b.expenses.facilities, C.red)
	y = y + 10
	UI.frame(sumC, UDim2.new(0, 14, 0, y), UDim2.new(1, -28, 0, 1), C.line)
	y = y + 8
	UI.text(sumC, "Итого в месяц", UDim2.new(0, 14, 0, y), UDim2.new(0, 200, 0, 24), { Font = UI.BOLD })
	UI.text(sumC, Util.money(b.net), UDim2.new(0, 240, 0, y), UDim2.new(0, 150, 0, 24), { Font = UI.BOLD, TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = UI.moneyColor(b.net) })
	y = y + 40
	UI.title(sumC, "История (по месяцам)", UDim2.new(0, 14, 0, y))
	y = y + 20
	for i, h in ipairs(d.history) do
		if i > 6 then
			break
		end
		UI.text(sumC, h.date, UDim2.new(0, 24, 0, y), UDim2.new(0, 100, 0, 20), { TextSize = 12, TextColor3 = C.sub })
		UI.text(sumC, Util.money(h.net), UDim2.new(0, 130, 0, y), UDim2.new(0, 120, 0, 20), { TextSize = 12, TextColor3 = UI.moneyColor(h.net) })
		UI.text(sumC, Util.money(h.balance), UDim2.new(0, 260, 0, y), UDim2.new(0, 130, 0, 20), { TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right })
		y = y + 20
	end

	-- спонсоры
	local _, spC = UI.panel(root, UDim2.new(0, 440, 0, 6), UDim2.new(0, 830, 0, 220), "Спонсоры (" .. #d.sponsors .. "/" .. d.maxSponsors .. ")")
	for i = 1, d.maxSponsors do
		local s = d.sponsors[i]
		local card = UI.frame(spC, UDim2.new(0, 10 + (i - 1) * 204, 0, 0), UDim2.new(0, 196, 1, -10), C.panel2)
		UI.corner(card, 4)
		if s then
			UI.text(card, s.name, UDim2.new(0, 10, 0, 8), UDim2.new(1, -20, 0, 20), { Font = UI.BOLD })
			UI.stars(card, s.stars, UDim2.new(0, 10, 0, 32), 13)
			UI.text(card, Util.money(s.monthly) .. "/мес", UDim2.new(0, 10, 0, 52), UDim2.new(1, -20, 0, 18), { TextColor3 = C.green, TextSize = 13 })
			UI.text(card, "Бонус " .. Util.money(s.bonus) .. (s.paid and " ✓" or ""), UDim2.new(0, 10, 0, 72), UDim2.new(1, -20, 0, 18), { TextSize = 12 })
			UI.text(card, s.cond or "", UDim2.new(0, 10, 0, 92), UDim2.new(1, -20, 0, 50), { TextSize = 11, TextColor3 = C.sub, TextWrapped = true, TextTruncate = Enum.TextTruncate.None, TextYAlignment = Enum.TextYAlignment.Top })
			UI.text(card, "до " .. s.ends, UDim2.new(0, 10, 1, -24), UDim2.new(1, -20, 0, 18), { TextSize = 11, TextColor3 = C.dim })
		else
			UI.text(card, "Свободный слот", UDim2.new(), UDim2.new(1, 0, 1, 0), { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.dim })
		end
	end

	local _, ofC = UI.panel(root, UDim2.new(0, 440, 0, 232), UDim2.new(0, 830, 1, -238), "Предложения спонсоров (макс. уровень " .. d.maxStars .. "★)")
	if #d.offers == 0 then
		UI.text(ofC, "Новых предложений нет. Они появляются в начале каждого месяца.", UDim2.new(0, 14, 0, 4), UDim2.new(1, -28, 0, 22), { TextColor3 = C.sub })
	end
	for i, o in ipairs(d.offers) do
		local card = UI.frame(ofC, UDim2.new(0, 10 + (i - 1) * 204, 0, 0), UDim2.new(0, 196, 1, -10), C.panel2)
		UI.corner(card, 4)
		UI.text(card, o.name, UDim2.new(0, 10, 0, 8), UDim2.new(1, -20, 0, 20), { Font = UI.BOLD })
		UI.stars(card, o.stars, UDim2.new(0, 10, 0, 32), 13)
		UI.text(card, "Срок: " .. o.months .. " мес.", UDim2.new(0, 10, 0, 52), UDim2.new(1, -20, 0, 18), { TextSize = 12 })
		UI.text(card, "В месяц: " .. Util.money(o.monthly), UDim2.new(0, 10, 0, 72), UDim2.new(1, -20, 0, 18), { TextSize = 12, TextColor3 = C.green })
		UI.text(card, "Бонус: " .. Util.money(o.bonus), UDim2.new(0, 10, 0, 92), UDim2.new(1, -20, 0, 18), { TextSize = 12 })
		UI.text(card, o.cond or "", UDim2.new(0, 10, 0, 112), UDim2.new(1, -20, 0, 50), { TextSize = 11, TextColor3 = C.sub, TextWrapped = true, TextTruncate = Enum.TextTruncate.None, TextYAlignment = Enum.TextYAlignment.Top })
		UI.text(card, "Действует до " .. o.expires, UDim2.new(0, 10, 0, 166), UDim2.new(1, -20, 0, 16), { TextSize = 11, TextColor3 = C.dim })
		UI.button(card, "Принять", UDim2.new(0, 10, 1, -70), UDim2.new(1, -20, 0, 28), C.blue, function()
			if App.act("sponsorAccept", { id = o.id }, "Спонсор подписан") then
				App.reload()
			end
		end, { TextSize = 13 })
		UI.button(card, "Отклонить", UDim2.new(0, 10, 1, -38), UDim2.new(1, -20, 0, 28), C.red, function()
			App.call("sponsorDecline", { id = o.id })
			App.reload()
		end, { TextSize = 13 })
	end
end

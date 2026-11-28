-- Negotiation: переговоры по контракту
return function(App, root, args)
	local UI = App.UI
	local C = UI.C
	local Util = App.Util
	local Calendar = require(App.Shared:WaitForChild("Calendar"))
	local d = App.call("negotiation", { pid = args.pid })
	if not d then
		UI.text(root, "Переговоры не найдены", UDim2.new(0, 20, 0, 20), UDim2.new(1, -40, 0, 30))
		return
	end
	local offer = {
		status = d.offer.status,
		salary = d.offer.salary,
		expiry = d.offer.expiry,
		igl = d.offer.igl,
		sniper = d.offer.sniper,
		bonus = d.offer.bonus,
	}

	-- левая колонка
	local _, leftC = UI.panel(root, UDim2.new(0, 10, 0, 6), UDim2.new(0, 280, 1, -12))
	UI.avatar(leftC, d.pid, UDim2.new(0, 14, 0, 8), 56)
	UI.flag(leftC, d.row.country, UDim2.new(0, 80, 0, 14))
	UI.text(leftC, d.nick, UDim2.new(0, 110, 0, 8), UDim2.new(1, -124, 0, 28), { Font = UI.BOLD, TextSize = 20 })
	UI.starRange(leftC, d.row.stars, UDim2.new(0, 80, 0, 40), 16)
	-- облачко с репликой
	local bub = UI.frame(leftC, UDim2.new(0, 14, 0, 72), UDim2.new(1, -28, 0, 56), C.panel2)
	UI.corner(bub, 6)
	UI.text(bub, d.message, UDim2.new(0, 10, 0, 6), UDim2.new(1, -20, 1, -12), { TextWrapped = true, TextTruncate = Enum.TextTruncate.None, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = d.agreed and C.green or C.text })
	UI.title(leftC, "Терпение", UDim2.new(0, 14, 0, 130))
	UI.bar(leftC, math.min(1, d.patience / 5), d.patience > 1 and C.green or C.red, UDim2.new(0, 14, 0, 150), UDim2.new(1, -28, 0, 8))
	UI.title(leftC, "Что влияет на интерес (" .. tostring(d.interest) .. "%)", UDim2.new(0, 14, 0, 172), UDim2.new(1, -28, 0, 16))
	for i, rs in ipairs(d.reasons or {}) do
		if i > 7 then
			break
		end
		UI.text(leftC, rs.text, UDim2.new(0, 14, 0, 172 + i * 20), UDim2.new(1, -28, 0, 18), { TextSize = 12, TextColor3 = rs.good and C.green or C.red })
	end
	if d.currentContract then
		UI.title(leftC, "Текущий контракт", UDim2.new(0, 14, 0, 340))
		UI.text(leftC, "Статус: " .. d.currentContract.status, UDim2.new(0, 14, 0, 360), UDim2.new(1, -28, 0, 18), { TextSize = 12 })
		UI.text(leftC, "Зарплата: " .. Util.money(d.currentContract.salary), UDim2.new(0, 14, 0, 380), UDim2.new(1, -28, 0, 18), { TextSize = 12 })
		UI.text(leftC, "До: " .. d.currentContract.expiry, UDim2.new(0, 14, 0, 400), UDim2.new(1, -28, 0, 18), { TextSize = 12 })
	end
	if d.buyout > 0 then
		UI.text(leftC, "Выкуп согласован: " .. Util.money(d.buyout), UDim2.new(0, 14, 0, 430), UDim2.new(1, -28, 0, 18), { TextSize = 12, TextColor3 = C.yellow })
	end

	-- условия
	local _, midC = UI.panel(root, UDim2.new(0, 300, 0, 6), UDim2.new(0, 700, 1, -12), "Условия контракта")
	local cols = { { "ПУНКТ", 14, 120 }, { "ПРЕДЛОЖЕНИЕ", 140, 200 }, { "ОТВЕТ", 350, 160 }, { "ВАЖНОСТЬ", 516, 170 } }
	for _, c in ipairs(cols) do
		UI.text(midC, c[1], UDim2.new(0, c[2], 0, 0), UDim2.new(0, c[3], 0, 18), { TextSize = 11, Font = UI.BOLD, TextColor3 = C.sub })
	end
	local rowsHolder = UI.frame(midC, UDim2.new(0, 0, 0, 24), UDim2.new(1, 0, 1, -90))
	local STATUS_LIST = { "Rotation", "Regular", "Star" }
	local STATUS_NAME = { Rotation = "Ротация", Regular = "Основной", Star = "Звезда" }
	local PREF_LIST = { "none", "secondary", "primary" }
	local PREF_NAME = { none = "Нет", secondary = "Вторичный", primary = "Основной" }

	local renderRows
	local function cycle(list, value, dir)
		local i = table.find(list, value) or 1
		i = math.clamp(i + dir, 1, #list)
		return list[i]
	end

	renderRows = function()
		UI.clear(rowsHolder)
		local terms = {
			{ key = "status", name = "Статус", text = STATUS_NAME[offer.status], step = function(dir)
				offer.status = cycle(STATUS_LIST, offer.status, dir)
			end },
			{ key = "salary", name = "Зарплата / год", text = Util.money(offer.salary), step = function(dir)
				local s = offer.salary >= 200000 and 25000 or (offer.salary >= 50000 and 5000 or 1000)
				offer.salary = math.max(0, offer.salary + dir * s)
			end },
			{ key = "expiry", name = "Срок", text = Calendar.format(offer.expiry), step = function(dir)
				local years = math.floor((offer.expiry - d.day) / 365 + 0.5)
				years = math.clamp(years + dir, 1, 5)
				offer.expiry = d.day + years * 365
			end },
			{ key = "igl", name = "Капитан (IGL)", text = PREF_NAME[offer.igl], step = function(dir)
				offer.igl = cycle(PREF_LIST, offer.igl, dir)
			end },
			{ key = "sniper", name = "Снайпер", text = PREF_NAME[offer.sniper], step = function(dir)
				offer.sniper = cycle(PREF_LIST, offer.sniper, dir)
			end },
			{ key = "bonus", name = "Бонус за подпись", text = Util.money(offer.bonus), step = function(dir)
				local s = offer.bonus >= 50000 and 5000 or 1000
				offer.bonus = math.max(0, offer.bonus + dir * s)
			end },
		}
		for i, t in ipairs(terms) do
			local y = (i - 1) * 58
			UI.text(rowsHolder, t.name, UDim2.new(0, 14, 0, y), UDim2.new(0, 120, 0, 44), { TextSize = 13 })
			local box = UI.frame(rowsHolder, UDim2.new(0, 140, 0, y + 6), UDim2.new(0, 200, 0, 32), C.panel2)
			UI.corner(box, 4)
			UI.text(box, t.text, UDim2.new(0, 10, 0, 0), UDim2.new(1, -80, 1, 0), { TextSize = 13, Font = UI.BOLD })
			UI.button(box, "◀", UDim2.new(1, -62, 0, 4), UDim2.new(0, 26, 0, 24), C.blue, function()
				t.step(-1)
				renderRows()
			end, { TextSize = 11 })
			UI.button(box, "▶", UDim2.new(1, -32, 0, 4), UDim2.new(0, 26, 0, 24), C.blue, function()
				t.step(1)
				renderRows()
			end, { TextSize = 11 })
			local fb = d.feedback and d.feedback[t.key]
			UI.text(rowsHolder, fb and fb.text or "Жду вашего предложения", UDim2.new(0, 350, 0, y), UDim2.new(0, 160, 0, 44), { TextSize = 12, TextWrapped = true, TextTruncate = Enum.TextTruncate.None, TextColor3 = fb and (fb.ok and C.green or C.red) or C.sub })
			UI.text(rowsHolder, d.importance[t.key] or "", UDim2.new(0, 516, 0, y), UDim2.new(0, 170, 0, 44), { TextSize = 12, TextWrapped = true, TextTruncate = Enum.TextTruncate.None, TextColor3 = C.sub })
		end
	end
	renderRows()

	UI.button(midC, "Отозвать", UDim2.new(0, 14, 1, -52), UDim2.new(0, 160, 0, 38), C.red, function()
		App.call("negWithdraw", { pid = d.pid })
		App.back()
	end)
	local suggest = UI.button(midC, "Предложить", UDim2.new(0.5, -90, 1, -52), UDim2.new(0, 180, 0, 38), C.blue, function()
		local res = App.call("negSuggest", { pid = d.pid, offer = offer })
		if res and res.ok then
			App.reload()
		elseif res then
			UI.toast(res.err, C.red)
		end
	end)
	local confirm = UI.button(midC, "Подтвердить", UDim2.new(1, -174, 1, -52), UDim2.new(0, 160, 0, 38), C.green, function()
		local ok = App.act("negConfirm", { pid = d.pid }, "Игрок даст окончательный ответ через несколько дней", true)
		if ok then
			App.reload()
		end
	end)
	UI.setEnabled(confirm, d.agreed == true and not d.pending)
	if d.blocked or d.pending then
		UI.setEnabled(suggest, false)
	end
	if d.pending then
		UI.text(midC, "⏳ Ответ придёт во входящие через 1–3 дня", UDim2.new(0, 14, 1, -84), UDim2.new(1, -28, 0, 22), { TextSize = 13, TextColor3 = C.yellow, TextXAlignment = Enum.TextXAlignment.Center })
	end

	-- состав
	local _, rightC = UI.panel(root, UDim2.new(0, 1010, 0, 6), UDim2.new(0, 260, 1, -12), "Текущий состав")
	UI.text(rightC, "Максимум звёзд: " .. d.maxStars, UDim2.new(0, 14, 0, 0), UDim2.new(1, -28, 0, 20), { TextSize = 12, TextColor3 = C.sub })
	for i, p in ipairs(d.roster) do
		local y = 26 + (i - 1) * 24
		UI.text(rightC, p.nick, UDim2.new(0, 14, 0, y), UDim2.new(0, 130, 0, 22), { TextSize = 13 })
		UI.text(rightC, p.status, UDim2.new(0, 150, 0, y), UDim2.new(0, 96, 0, 22), { TextSize = 12, TextColor3 = p.status == "Звезда" and C.yellow or C.sub })
	end
end

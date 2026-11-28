-- StaffNegotiation: переговоры с персоналом (должность, зарплата, срок)
return function(App, root, args)
	local UI = App.UI
	local C = UI.C
	local Util = App.Util
	local Calendar = require(App.Shared:WaitForChild("Calendar"))
	local d = App.call("staffNegotiation", { sid = args.sid })
	if not d then
		UI.text(root, "Переговоры не найдены", UDim2.new(0, 20, 0, 20), UDim2.new(1, -40, 0, 30))
		return
	end
	local offer = { role = d.offer.role, salary = d.offer.salary, expiry = d.offer.expiry }

	-- слева: специалист, реплика, терпение, интересы
	local _, leftC = UI.panel(root, UDim2.new(0, 10, 0, 6), UDim2.new(0, 300, 1, -12))
	UI.avatar(leftC, d.sid, UDim2.new(0, 14, 0, 8), 64)
	UI.text(leftC, d.nick, UDim2.new(0, 14, 0, 76), UDim2.new(0, 64, 0, 16), { TextSize = 11, TextXAlignment = Enum.TextXAlignment.Center })
	local bub = UI.frame(leftC, UDim2.new(0, 90, 0, 8), UDim2.new(1, -104, 0, 74), C.panel2)
	UI.corner(bub, 6)
	UI.text(bub, d.message, UDim2.new(0, 8, 0, 6), UDim2.new(1, -16, 1, -12), { TextWrapped = true, TextTruncate = Enum.TextTruncate.None, TextYAlignment = Enum.TextYAlignment.Top, TextSize = 12, TextColor3 = d.agreed and C.green or C.text })
	UI.title(leftC, "Терпение", UDim2.new(0, 14, 0, 100))
	UI.bar(leftC, math.min(1, d.patience / 3), d.patience > 1 and C.green or C.red, UDim2.new(0, 14, 0, 120), UDim2.new(1, -28, 0, 8))
	UI.title(leftC, "Интерес к должностям", UDim2.new(0, 14, 0, 142), UDim2.new(1, -28, 0, 16))
	for i, it in ipairs(d.interests) do
		local y = 164 + (i - 1) * 38
		UI.text(leftC, it.name, UDim2.new(0, 14, 0, y), UDim2.new(1, -28, 0, 16), { TextSize = 11 })
		UI.bar(leftC, it.v / 100, it.v >= 70 and C.green or (it.v >= 45 and C.yellow or C.orange), UDim2.new(0, 14, 0, y + 19), UDim2.new(1, -28, 0, 6))
	end

	-- условия
	local _, midC = UI.panel(root, UDim2.new(0, 320, 0, 6), UDim2.new(0, 950, 1, -12), "Условия контракта")
	local cols = { { "ПУНКТ", 14 }, { "ПРЕДЛОЖЕНИЕ", 160 }, { "ОТВЕТ", 440 }, { "ПОЖЕЛАНИЕ", 690 } }
	for _, c in ipairs(cols) do
		UI.text(midC, c[1], UDim2.new(0, c[2], 0, 0), UDim2.new(0, 200, 0, 16), { TextSize = 10, Font = UI.BOLD, TextColor3 = C.sub })
	end
	local rowsHolder = UI.frame(midC, UDim2.new(0, 0, 0, 22), UDim2.new(1, 0, 1, -100))
	local ROLE_IDS, ROLE_NAMES = {}, {}
	for _, r in ipairs(d.roles) do
		ROLE_IDS[#ROLE_IDS + 1] = r.id
		ROLE_NAMES[r.id] = r.name
	end
	local renderRows
	renderRows = function()
		UI.clear(rowsHolder)
		local terms = {
			{ key = "role", name = "Должность", text = ROLE_NAMES[offer.role], step = function(dir)
				local i = table.find(ROLE_IDS, offer.role) or 1
				i = ((i - 1 + dir) % #ROLE_IDS) + 1
				offer.role = ROLE_IDS[i]
			end },
			{ key = "salary", name = "Зарплата / год", text = Util.money(offer.salary), step = function(dir)
				local s = offer.salary >= 100000 and 5000 or 1000
				offer.salary = math.max(0, offer.salary + dir * s)
			end },
			{ key = "expiry", name = "Срок", text = Calendar.format(offer.expiry), step = function(dir)
				local years = math.floor((offer.expiry - d.day) / 365 + 0.5)
				years = math.clamp(years + dir, 1, 5)
				offer.expiry = d.day + years * 365
			end },
		}
		for i, t in ipairs(terms) do
			local y = (i - 1) * 64
			UI.text(rowsHolder, t.name, UDim2.new(0, 14, 0, y), UDim2.new(0, 140, 0, 44), { TextSize = 13 })
			local box = UI.frame(rowsHolder, UDim2.new(0, 160, 0, y + 6), UDim2.new(0, 260, 0, 32), C.panel2)
			UI.corner(box, 4)
			UI.text(box, t.text, UDim2.new(0, 10, 0, 0), UDim2.new(1, -80, 1, 0), { TextSize = 13, Font = UI.BOLD })
			if not d.pending and not d.blocked then
				UI.button(box, "◀", UDim2.new(1, -62, 0, 4), UDim2.new(0, 26, 0, 24), C.blue, function()
					t.step(-1)
					renderRows()
				end, { TextSize = 11 })
				UI.button(box, "▶", UDim2.new(1, -32, 0, 4), UDim2.new(0, 26, 0, 24), C.blue, function()
					t.step(1)
					renderRows()
				end, { TextSize = 11 })
			end
			local fb = d.feedback and d.feedback[t.key]
			if fb then
				local icon = UI.frame(rowsHolder, UDim2.new(0, 440, 0, y + 14), UDim2.new(0, 16, 0, 16), fb.ok and C.green or C.red)
				UI.corner(icon, 8)
				UI.text(icon, fb.ok and "✓" or "✕", UDim2.new(), UDim2.new(1, 0, 1, 0), { TextSize = 10, Font = UI.BOLD, TextXAlignment = Enum.TextXAlignment.Center })
			end
			UI.text(rowsHolder, fb and fb.text or "Жду вашего предложения", UDim2.new(0, 462, 0, y), UDim2.new(0, 220, 0, 44), { TextSize = 12, TextWrapped = true, TextTruncate = Enum.TextTruncate.None, TextColor3 = fb and (fb.ok and C.green or C.red) or C.sub })
			UI.text(rowsHolder, d.preference[t.key] or "", UDim2.new(0, 690, 0, y), UDim2.new(0, 240, 0, 44), { TextSize = 12, TextWrapped = true, TextTruncate = Enum.TextTruncate.None, TextColor3 = C.sub })
		end
	end
	renderRows()
	if d.pending then
		UI.text(midC, "⏳ Окончательный ответ придёт во входящие через 1–3 дня", UDim2.new(0, 14, 1, -84), UDim2.new(1, -28, 0, 22), { TextSize = 13, TextColor3 = C.yellow, TextXAlignment = Enum.TextXAlignment.Center })
	end
	UI.button(midC, "Отозвать", UDim2.new(0, 14, 1, -52), UDim2.new(0, 170, 0, 38), C.red, function()
		App.call("staffNegWithdraw", { sid = d.sid })
		App.back()
	end)
	local suggest = UI.button(midC, "Предложить", UDim2.new(0.5, -95, 1, -52), UDim2.new(0, 190, 0, 38), C.blue, function()
		local res = App.call("staffNegSuggest", { sid = d.sid, offer = offer })
		if res and res.ok then
			App.reload()
		elseif res then
			UI.toast(res.err, C.red)
		end
	end)
	local confirm = UI.button(midC, "Подтвердить", UDim2.new(1, -184, 1, -52), UDim2.new(0, 170, 0, 38), C.green, function()
		if App.act("staffNegConfirm", { sid = d.sid }, "Специалист даст ответ через несколько дней", true) then
			App.reload()
		end
	end)
	UI.setEnabled(confirm, d.agreed == true and not d.pending)
	UI.setEnabled(suggest, not d.pending and not d.blocked)
end

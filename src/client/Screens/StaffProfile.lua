-- StaffProfile: профиль специалиста (интерес к должностям, навыки, языки)
return function(App, root, args)
	local UI = App.UI
	local C = UI.C
	local Util = App.Util
	local d = App.call("staffProfile", { sid = args.sid })
	if not d then
		return
	end
	local r = d.row

	local head = UI.panel(root, UDim2.new(0, 10, 0, 6), UDim2.new(1, -20, 0, 100))
	UI.avatar(head, r.id, UDim2.new(0, 14, 0, 12), 74)
	UI.flag(head, r.country, UDim2.new(0, 98, 0, 16), 22, 14)
	UI.text(head, r.nick, UDim2.new(0, 126, 0, 10), UDim2.new(0, 220, 0, 26), { Font = UI.BOLD, TextSize = 20 })
	UI.text(head, "Возраст: " .. r.age, UDim2.new(0, 98, 0, 42), UDim2.new(0, 200, 0, 18), { TextSize = 13, TextColor3 = C.sub })
	UI.text(head, d.team and d.team.name or "Свободный агент", UDim2.new(0, 98, 0, 62), UDim2.new(0, 220, 0, 18), { TextSize = 13, TextColor3 = d.team and C.text or C.green })
	local function kv(x, y, k, v)
		UI.text(head, k, UDim2.new(0, x, 0, y), UDim2.new(0, 160, 0, 14), { TextSize = 10, TextColor3 = C.sub, Font = UI.BOLD })
		UI.text(head, v or "-", UDim2.new(0, x, 0, y + 14), UDim2.new(0, 180, 0, 18), { TextSize = 13 })
	end
	UI.text(head, "УМЕНИЕ", UDim2.new(0, 360, 0, 12), UDim2.new(0, 100, 0, 14), { TextSize = 10, TextColor3 = C.sub, Font = UI.BOLD })
	UI.stars(head, r.stars, UDim2.new(0, 360, 0, 28), 15)
	UI.text(head, "ПОТЕНЦИАЛ", UDim2.new(0, 360, 0, 52), UDim2.new(0, 100, 0, 14), { TextSize = 10, TextColor3 = C.sub, Font = UI.BOLD })
	UI.stars(head, r.pot or r.stars, UDim2.new(0, 360, 0, 68), 15, C.starPot)
	kv(480, 12, "РЕПУТАЦИЯ", d.rep)
	kv(480, 52, "СТИЛЬ РАБОТЫ", d.prefMentality)
	kv(660, 12, "ЗАРПЛАТА (ОЖИДАЕТ)", Util.money(r.salary))
	kv(660, 52, "ДОЛЖНОСТЬ", r.roleName or "—")

	local bx = 1260 - 20 - 230
	if not d.isOwn then
		UI.button(head, d.negotiating and "Продолжить переговоры" or "📝 Предложить контракт", UDim2.new(0, bx, 0, 12), UDim2.new(0, 220, 0, 32), C.green, function()
			if d.negotiating then
				App.go("StaffNegotiation", { sid = r.id })
				return
			end
			local res = App.call("staffNegStart", { sid = r.id })
			if res and res.ok then
				App.go("StaffNegotiation", { sid = r.id })
			elseif res then
				UI.alert(res.err or "Отказ")
			end
		end, { TextSize = 13 })
		UI.button(head, d.shortlisted and "Убрать из шортлиста" or "★ В шортлист", UDim2.new(0, bx, 0, 52), UDim2.new(0, 220, 0, 32), C.blue, function()
			App.call("staffShortlist", { sid = r.id })
			App.reload()
		end, { TextSize = 13 })
	end

	-- интерес к должностям
	local _, ic = UI.panel(root, UDim2.new(0, 10, 0, 112), UDim2.new(0, 300, 1, -118), "Интерес к должностям")
	for i, it in ipairs(d.interests) do
		local y = (i - 1) * 46
		UI.text(ic, it.name, UDim2.new(0, 14, 0, y), UDim2.new(1, -28, 0, 18), { TextSize = 12 })
		local col = it.v >= 70 and C.green or (it.v >= 45 and C.yellow or C.orange)
		UI.bar(ic, it.v / 100, col, UDim2.new(0, 14, 0, y + 22), UDim2.new(1, -28, 0, 8))
	end

	-- навыки
	local _, sc = UI.panel(root, UDim2.new(0, 320, 0, 112), UDim2.new(0, 420, 1, -118), "Навыки")
	for i, sk in ipairs(d.skills) do
		local col = (i - 1) % 2
		local row = math.floor((i - 1) / 2)
		local x, y = 14 + col * 200, row * 52
		UI.text(sc, sk.name, UDim2.new(0, x, 0, y), UDim2.new(0, 190, 0, 16), { TextSize = 12, TextColor3 = C.sub })
		UI.skillBox(sc, { lo = sk.v, hi = sk.v }, UDim2.new(0, x, 0, y + 18), UDim2.new(0, 180, 0, 24))
	end

	-- языки и карьера
	local _, lc = UI.panel(root, UDim2.new(0, 750, 0, 112), UDim2.new(0, 520, 1, -118), "Языки и карьера")
	for i, l in ipairs(d.langs) do
		if i > 4 then
			break
		end
		local y = (i - 1) * 26
		UI.text(lc, l.name, UDim2.new(0, 14, 0, y), UDim2.new(0, 150, 0, 20), { TextSize = 12 })
		UI.bar(lc, l.v / 100, C.green, UDim2.new(0, 170, 0, y + 7), UDim2.new(0, 200, 0, 6))
	end
	UI.title(lc, "История работы", UDim2.new(0, 14, 0, 120))
	if #d.history == 0 then
		UI.text(lc, "Нет записей", UDim2.new(0, 14, 0, 142), UDim2.new(1, -28, 0, 18), { TextSize = 12, TextColor3 = C.dim })
	end
	for i, h in ipairs(d.history) do
		UI.text(lc, h.team or "", UDim2.new(0, 14, 0, 120 + i * 22), UDim2.new(1, -28, 0, 18), { TextSize = 12 })
	end
end

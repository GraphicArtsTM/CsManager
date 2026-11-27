-- Player: профиль игрока
return function(App, root, args)
	local UI = App.UI
	local C = UI.C
	local Util = App.Util
	local d = App.call("player", { pid = args.pid })
	if not d then
		return
	end
	local r = d.row

	-- шапка
	local head = UI.panel(root, UDim2.new(0, 10, 0, 6), UDim2.new(1, -20, 0, 112))
	UI.avatar(head, r.id, UDim2.new(0, 14, 0, 14), 74)
	UI.flag(head, r.country, UDim2.new(0, 96, 0, 18))
	UI.text(head, r.nick, UDim2.new(0, 128, 0, 12), UDim2.new(0, 200, 0, 28), { Font = UI.BOLD, TextSize = 22 })
	UI.text(head, "Возраст: " .. r.age, UDim2.new(0, 96, 0, 44), UDim2.new(0, 200, 0, 18), { TextColor3 = C.sub, TextSize = 13 })
	UI.text(head, "Стоимость: " .. Util.money(r.value), UDim2.new(0, 96, 0, 64), UDim2.new(0, 220, 0, 18), { TextColor3 = C.sub, TextSize = 13 })
	if r.known < 100 then
		UI.text(head, "Знание скаутов: " .. r.known .. "%", UDim2.new(0, 96, 0, 84), UDim2.new(0, 220, 0, 18), { TextColor3 = C.yellow, TextSize = 12 })
	end

	local function info(x, y, label, value, col)
		UI.text(head, label, UDim2.new(0, x, 0, y), UDim2.new(0, 140, 0, 14), { TextSize = 11, TextColor3 = C.sub })
		if value ~= nil then
			UI.text(head, tostring(value), UDim2.new(0, x, 0, y + 14), UDim2.new(0, 150, 0, 20), { TextSize = 14, TextColor3 = col or C.text })
		end
	end
	info(330, 10, "КОМАНДА", r.team or (d.isAcademy and "Академия" or "Свободный агент"))
	info(330, 54, "КОНТРАКТ ДО", r.expiry or "-")
	info(480, 10, "СТАТУС", d.statusName or "-")
	info(480, 54, "ЗАРПЛАТА", r.salary and Util.money(r.salary) or "-")
	info(630, 10, "УМЕНИЕ", nil)
	UI.starRange(head, r.stars, UDim2.new(0, 630, 0, 28), 16)
	info(630, 54, "ПОТЕНЦИАЛ", nil)
	UI.starRange(head, r.pot, UDim2.new(0, 630, 0, 72), 16, C.starPot)
	info(740, 10, "РЕПУТАЦИЯ", r.rep)
	info(740, 54, "НАСТРОЕНИЕ / ЭНЕРГИЯ", r.mood .. " / " .. r.energy, (r.mood > 50 and r.energy > 50) and C.green or C.yellow)
	UI.text(head, "Менталитет: " .. tostring(d.prefMentality) .. "   ·   Форма: " .. (d.burnout and d.burnout.text or "-") .. "   ·   Лучшие позиции: " .. (d.bestPos and (d.bestPos.defName .. " / " .. d.bestPos.attName) or "-"), UDim2.new(0, 330, 0, 90), UDim2.new(0, 690, 0, 16), { TextSize = 11, TextColor3 = C.sub })
	info(890, 10, "IGL", d.iglPrefName)
	info(890, 54, "СНАЙПЕР", d.sniperPrefName)

	-- действия
	local bx = 1260 - 20 - 230
	local by = 8
	local function action(text, color, fn)
		UI.button(head, text, UDim2.new(0, bx, 0, by), UDim2.new(0, 220, 0, 28), color, fn, { TextSize = 13 })
		by = by + 32
	end
	local function openNeg()
		App.go("Negotiation", { pid = r.id })
	end
	local function startNeg()
		local res = App.call("negStart", { pid = r.id })
		if res and res.ok then
			openNeg()
		elseif res then
			UI.toast(res.err or "Отказ", C.red)
		end
	end
	if d.isOwn then
		action(d.negotiating and "Продолжить переговоры" or "Продлить контракт", C.green, function()
			if d.negotiating then
				openNeg()
			else
				startNeg()
			end
		end)
		action("Сменить статус", C.blue, function()
			local box, close = UI.modal("Статус игрока", 320, 210)
			local y = 0
			for _, st in ipairs({ { "Star", "Звезда" }, { "Regular", "Основной" }, { "Rotation", "Ротация" } }) do
				UI.button(box, st[2], UDim2.new(0, 0, 0, y), UDim2.new(1, 0, 0, 36), d.status == st[1] and C.blue or C.panel2, function()
					close()
					if App.act("setStatus", { pid = r.id, status = st[1] }, "Статус изменён") then
						App.reload()
					end
				end)
				y = y + 42
			end
		end)
		action("Отчислить", C.red, function()
			UI.confirm("Расторгнуть контракт с " .. r.nick .. "? Придётся выплатить компенсацию (50% остатка зарплаты).", function()
				if App.act("release", { pid = r.id }, r.nick .. " отчислен") then
					App.refreshHeader()
					App.go("Squad", nil, true)
				end
			end, "Отчислить")
		end)
	elseif not d.isAcademy then
		if r.teamId and not d.buyoutAgreed then
			action("Выкупить контракт", C.green, function()
				local box, close = UI.modal("Выкуп контракта " .. r.nick, 420, 230)
				UI.text(box, "Команда: " .. (r.team or "-") .. "\nОриентировочная цена: " .. Util.money(d.asking or 0), UDim2.new(), UDim2.new(1, 0, 0, 44), { TextWrapped = true, TextTruncate = Enum.TextTruncate.None })
				local inp = UI.input(box, "Сумма", UDim2.new(0, 0, 0, 60), UDim2.new(1, 0, 0, 32), tostring(d.asking or 0))
				UI.button(box, "Отправить предложение", UDim2.new(0, 0, 1, -38), UDim2.new(1, 0, 0, 38), C.green, function()
					local amount = tonumber((inp.Text:gsub("[^%d]", ""))) or 0
					local res = App.call("buyout", { pid = r.id, amount = amount })
					if res then
						close()
						if res.ok == false then
							UI.toast(res.err, C.red)
						else
							UI.toast(res.message, res.accepted and C.greenD or C.red)
							if res.accepted then
								App.reload()
							end
						end
					end
				end)
			end)
		else
			action(d.negotiating and "Продолжить переговоры" or "Предложить контракт", C.green, function()
				if d.negotiating then
					openNeg()
				else
					startNeg()
				end
			end)
		end
		if r.scouting then
			action("Скаут: " .. r.scouting .. " дн.", C.panel2, function()
				if App.act("cancelScout", { pid = r.id }, "Задание отменено") then
					App.reload()
				end
			end)
		elseif r.known < 100 then
			action("Отправить скаута", C.blue, function()
				if App.act("scout", { pid = r.id }, "Скаут отправлен") then
					App.reload()
				end
			end)
		end
		action(r.shortlisted and "Убрать из шортлиста" or "В шортлист", C.panel2, function()
			App.call("shortlist", { pid = r.id })
			App.reload()
		end)
	end

	-- Карты и позиции
	local _, mpC = UI.panel(root, UDim2.new(0, 10, 0, 124), UDim2.new(0, 330, 1, -130), "Карты и позиции")
	for i, m in ipairs(d.maps) do
		local col = (i - 1) % 2
		local row = math.floor((i - 1) / 2)
		local tile = UI.frame(mpC, UDim2.new(0, 10 + col * 156, 0, row * 40), UDim2.new(0, 150, 0, 34), C.panel2)
		UI.corner(tile, 3)
		UI.text(tile, m.name, UDim2.new(0, 8, 0, 0), UDim2.new(1, -40, 0, 20), { TextSize = 12, Font = UI.BOLD })
		UI.bar(tile, m.fam / 100, C.blueL, UDim2.new(0, 8, 0, 23), UDim2.new(1, -40, 0, 5))
		local icon = m.like == 1 and "♥" or (m.like == -1 and "✕" or "")
		UI.text(tile, icon, UDim2.new(1, -28, 0, 0), UDim2.new(0, 24, 1, 0), { TextColor3 = m.like == 1 and C.green or C.red, TextXAlignment = Enum.TextXAlignment.Center, TextSize = 16 })
	end
	local py = 166
	UI.title(mpC, "Защита", UDim2.new(0, 10, 0, py))
	UI.title(mpC, "Атака", UDim2.new(0, 170, 0, py))
	local dy, ay = py + 22, py + 22
	for _, p in ipairs(d.positions) do
		local x = p.side == "def" and 10 or 170
		local y = p.side == "def" and dy or ay
		local likeCol = p.like == 1 and C.green or (p.like == -1 and C.red or C.dim)
		UI.frame(mpC, UDim2.new(0, x, 0, y + 6), UDim2.new(0, 8, 0, 8), likeCol).BackgroundColor3 = likeCol
		UI.text(mpC, p.name, UDim2.new(0, x + 14, 0, y), UDim2.new(0, 70, 0, 20), { TextSize = 12 })
		UI.stars(mpC, p.r, UDim2.new(0, x + 84, 0, y + 4), 12)
		if p.side == "def" then
			dy = dy + 24
		else
			ay = ay + 24
		end
	end
	UI.text(mpC, "● нравится   ● не нравится", UDim2.new(0, 10, 1, -24), UDim2.new(1, -20, 0, 18), { TextSize = 11, TextColor3 = C.sub })

	-- Навыки
	local _, skC = UI.panel(root, UDim2.new(0, 350, 0, 124), UDim2.new(0, 450, 1, -130), "Навыки")
	for gi, g in ipairs(d.skills) do
		local x = 10 + (gi - 1) * 146
		UI.title(skC, g.name, UDim2.new(0, x, 0, 0), UDim2.new(0, 140, 0, 16))
		for si, s in ipairs(g.skills) do
			local y = 20 + (si - 1) * 44
			UI.text(skC, s.name, UDim2.new(0, x, 0, y), UDim2.new(0, 140, 0, 16), { TextSize = 12, TextColor3 = C.sub })
			UI.skillBox(skC, s.r, UDim2.new(0, x, 0, y + 17), UDim2.new(0, 136, 0, 22))
		end
	end

	-- Личность, языки, статистика
	local _, ppC = UI.panel(root, UDim2.new(0, 810, 0, 124), UDim2.new(0, 460, 1, -130), "Личность")
	for i, pr in ipairs(d.personality) do
		local y = (i - 1) * 28
		UI.text(ppC, pr.left, UDim2.new(0, 10, 0, y), UDim2.new(0, 110, 0, 18), { TextSize = 11, TextColor3 = C.sub })
		UI.text(ppC, pr.right, UDim2.new(0, 330, 0, y), UDim2.new(0, 110, 0, 18), { TextSize = 11, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Right })
		local bar = UI.frame(ppC, UDim2.new(0, 10, 0, y + 18), UDim2.new(0, 430, 0, 5), C.bg2)
		UI.corner(bar, 2)
		local lo, hi = pr.v.lo / 20, pr.v.hi / 20
		local seg = UI.frame(bar, UDim2.new(lo, -4, 0, -2), UDim2.new(math.max(hi - lo, 0) , 8, 0, 9), C.blueL)
		UI.corner(seg, 4)
	end
	UI.title(ppC, "Языки", UDim2.new(0, 10, 0, 146))
	for i, l in ipairs(d.langs) do
		if i > 4 then
			break
		end
		local y = 166 + (i - 1) * 22
		UI.text(ppC, l.name, UDim2.new(0, 10, 0, y), UDim2.new(0, 130, 0, 18), { TextSize = 12 })
		UI.bar(ppC, l.v / 100, C.green, UDim2.new(0, 140, 0, y + 7), UDim2.new(0, 120, 0, 5))
	end
	local cs = d.career
	UI.title(ppC, "Карьера", UDim2.new(0, 280, 0, 146), UDim2.new(0, 160, 0, 16))
	local stats = {
		{ "Матчи", cs.m },
		{ "Победы", cs.w },
		{ "K / D", cs.k .. " / " .. cs.d },
		{ "Рейтинг", cs.rating and string.format("%.2f", cs.rating) or "-" },
		{ "MVP / Трофеи", cs.mvp .. " / " .. cs.trophies },
	}
	for i, s in ipairs(stats) do
		local y = 166 + (i - 1) * 20
		UI.text(ppC, s[1], UDim2.new(0, 280, 0, y), UDim2.new(0, 90, 0, 18), { TextSize = 12, TextColor3 = C.sub })
		UI.text(ppC, tostring(s[2]), UDim2.new(0, 370, 0, y), UDim2.new(0, 80, 0, 18), { TextSize = 12, Font = UI.BOLD })
	end
	if d.interest then
		UI.title(ppC, "Интерес к вашей команде: " .. d.interest .. "%", UDim2.new(0, 10, 0, 276), UDim2.new(1, -20, 0, 16))
		for i, rs in ipairs(d.reasons or {}) do
			if i > 6 then
				break
			end
			UI.text(ppC, (rs.good and "+ " or "− ") .. rs.text, UDim2.new(0, 10, 0, 276 + i * 19), UDim2.new(1, -20, 0, 18), { TextSize = 12, TextColor3 = rs.good and C.green or C.red })
		end
	end
end

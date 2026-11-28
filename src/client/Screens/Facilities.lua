-- Facilities: база и академия
return function(App, root)
	local UI = App.UI
	local C = UI.C
	local Util = App.Util
	local d = App.call("facilities")
	if not d then
		return
	end

	local _, fC = UI.panel(root, UDim2.new(0, 10, 0, 6), UDim2.new(0, 760, 1, -12), "Штаб-квартира")
	for i, f in ipairs(d.list) do
		local y = (i - 1) * 84
		local card = UI.frame(fC, UDim2.new(0, 10, 0, y), UDim2.new(1, -20, 0, 76), C.panel2)
		UI.corner(card, 4)
		local g = UI.frame(card, UDim2.new(0, 12, 0, 18), UDim2.new(0, 40, 0, 40), f.level >= 3 and C.green or (f.level >= 1 and C.yellow or C.bg2))
		UI.corner(g, 20)
		UI.text(g, f.grade, UDim2.new(), UDim2.new(1, 0, 1, 0), { Font = UI.BOLD, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.bg })
		UI.text(card, f.name, UDim2.new(0, 64, 0, 10), UDim2.new(0, 220, 0, 22), { Font = UI.BOLD })
		UI.text(card, "Уровень " .. f.level .. " из " .. f.maxLevel, UDim2.new(0, 64, 0, 34), UDim2.new(0, 200, 0, 18), { TextSize = 12, TextColor3 = C.sub })
		UI.text(card, f.effect, UDim2.new(0, 280, 0, 10), UDim2.new(0, 200, 0, 18), { TextSize = 11, TextColor3 = C.sub })
		UI.text(card, f.bonus, UDim2.new(0, 280, 0, 30), UDim2.new(0, 200, 0, 20), { Font = UI.BOLD, TextColor3 = C.green, TextSize = 13 })
		UI.text(card, "Содержание: " .. Util.money(f.upkeep) .. "/мес", UDim2.new(0, 280, 0, 50), UDim2.new(0, 200, 0, 18), { TextSize = 11, TextColor3 = C.dim })
		local down = UI.button(card, "Понизить", UDim2.new(1, -260, 0, 22), UDim2.new(0, 110, 0, 32), C.panel, function()
			UI.confirm("Понизить уровень «" .. f.name .. "»? Деньги не возвращаются, но снижается содержание.", function()
				if App.act("downgrade", { id = f.id }) then
					App.reload()
				end
			end)
		end, { TextSize = 13 })
		UI.setEnabled(down, f.level > 0)
		local up = UI.button(card, f.cost and ("Улучшить · " .. Util.shortMoney(f.cost)) or "Максимум", UDim2.new(1, -144, 0, 22), UDim2.new(0, 132, 0, 32), C.green, function()
			-- окно сравнения: сейчас → после улучшения
			local box, close = UI.modal("Улучшить: " .. f.name, 520, 300)
			local function col(x, title, grade, level, bonus, upkeep, accent)
				local g = UI.frame(box, UDim2.new(0, x, 0, 4), UDim2.new(0, 34, 0, 34), accent)
				UI.corner(g, 17)
				UI.text(g, grade or "?", UDim2.new(), UDim2.new(1, 0, 1, 0), { Font = UI.BOLD, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.bg })
				UI.text(box, title, UDim2.new(0, x + 42, 0, 2), UDim2.new(0, 180, 0, 16), { TextSize = 10, Font = UI.BOLD, TextColor3 = C.sub })
				UI.text(box, "Уровень " .. level .. " из " .. f.maxLevel, UDim2.new(0, x + 42, 0, 18), UDim2.new(0, 180, 0, 18), { TextSize = 13 })
				UI.text(box, string.upper(f.effect), UDim2.new(0, x, 0, 52), UDim2.new(0, 220, 0, 28), { TextSize = 10, TextColor3 = C.sub, TextWrapped = true, TextTruncate = Enum.TextTruncate.None })
				UI.text(box, bonus or "-", UDim2.new(0, x, 0, 82), UDim2.new(0, 220, 0, 20), { TextSize = 14, Font = UI.BOLD, TextColor3 = C.green })
				UI.text(box, "СОДЕРЖАНИЕ В МЕСЯЦ", UDim2.new(0, x, 0, 110), UDim2.new(0, 220, 0, 14), { TextSize = 10, TextColor3 = C.sub })
				UI.text(box, Util.money(upkeep or 0), UDim2.new(0, x, 0, 126), UDim2.new(0, 220, 0, 18), { TextSize = 13 })
			end
			col(0, "СЕЙЧАС", f.grade, f.level, f.bonus, f.upkeep, f.level >= 1 and C.yellow or C.panel2)
			UI.text(box, "→", UDim2.new(0.5, -20, 0, 70), UDim2.new(0, 40, 0, 30), { TextSize = 24, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.sub })
			col(268, "ПОСЛЕ УЛУЧШЕНИЯ", f.nextGrade, f.level + 1, f.nextBonus, f.nextUpkeep, C.green)
			UI.text(box, "Стоимость улучшения: " .. Util.money(f.cost), UDim2.new(0, 0, 0, 162), UDim2.new(1, 0, 0, 20), { TextSize = 14, Font = UI.BOLD, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = d.balance >= f.cost and C.text or C.red })
			UI.button(box, "Отмена", UDim2.new(0, 0, 1, -36), UDim2.new(0.48, 0, 0, 34), C.panel2, close)
			UI.button(box, "Улучшить", UDim2.new(0.52, 0, 1, -36), UDim2.new(0.48, 0, 0, 34), C.green, function()
				close()
				if App.act("upgrade", { id = f.id }, "Улучшено!", true) then
					App.refreshHeader()
					App.reload()
				end
			end, { Font = UI.BOLD })
		end, { TextSize = 13 })
		UI.setEnabled(up, f.cost ~= nil and d.balance >= f.cost)
	end

	local _, aC = UI.panel(root, UDim2.new(0, 780, 0, 6), UDim2.new(0, 490, 1, -12), "Академия")
	UI.text(aC, "Глава академии: " .. (d.head or "нет (наймите в разделе «Персонал»)"), UDim2.new(0, 14, 0, 0), UDim2.new(1, -28, 0, 20), { TextSize = 13, TextColor3 = C.sub })
	UI.text(aC, "Новые воспитанники приходят каждый год 1 марта. Их количество и талант зависят от уровня академии и её главы.", UDim2.new(0, 14, 0, 24), UDim2.new(1, -28, 0, 36), { TextSize = 12, TextColor3 = C.sub, TextWrapped = true, TextTruncate = Enum.TextTruncate.None })
	UI.table(aC, UDim2.new(0, 6, 0, 68), UDim2.new(1, -12, 1, -74), {
		{ name = "Игрок", w = 150, render = function(cell, r)
			UI.flag(cell, r.country, UDim2.new(0, 0, 0, 5))
			UI.text(cell, r.nick, UDim2.new(0, 32, 0, 0), UDim2.new(1, -32, 1, 0), { Font = UI.BOLD, TextSize = 13 })
		end },
		{ name = "Возр.", w = 46, key = "age", align = "c" },
		{ name = "Умение", w = 86, render = function(cell, r)
			UI.starRange(cell, r.stars, UDim2.new(0, 0, 0, 6), 14)
		end },
		{ name = "Потенциал", w = 86, render = function(cell, r)
			UI.starRange(cell, r.pot, UDim2.new(0, 0, 0, 6), 14, C.starPot)
		end },
		{ name = "", w = 90, render = function(cell, r)
			UI.button(cell, "В основу", UDim2.new(0, 0, 0, 2), UDim2.new(0, 84, 0, 22), C.green, function()
				if App.act("academyPromote", { pid = r.id }, "Переведён в основу") then
					App.reload()
				end
			end, { TextSize = 12 })
		end },
	}, d.academy, { empty = "Академия пуста", onClick = function(r)
		App.openPlayer(r.id)
	end })
end

-- Staff: персонал
return function(App, root)
	local UI = App.UI
	local C = UI.C
	local Util = App.Util
	local d = App.call("staff")
	if not d then
		return
	end

	local _, curC = UI.panel(root, UDim2.new(0, 10, 0, 6), UDim2.new(0, 520, 1, -12), "Текущий персонал")
	for i, e in ipairs(d.current) do
		local y = (i - 1) * 92
		local card = UI.frame(curC, UDim2.new(0, 10, 0, y), UDim2.new(1, -20, 0, 84), C.panel2)
		UI.corner(card, 4)
		UI.text(card, e.roleName, UDim2.new(0, 12, 0, 6), UDim2.new(0, 200, 0, 18), { TextSize = 12, TextColor3 = C.sub, Font = UI.BOLD })
		if e.staff then
			local s = e.staff
			UI.avatar(card, s.id, UDim2.new(0, 12, 0, 26), 46)
			UI.flag(card, s.country, UDim2.new(0, 64, 0, 32), 22, 14)
			UI.text(card, s.nick, UDim2.new(0, 92, 0, 26), UDim2.new(0, 110, 0, 24), { Font = UI.BOLD, TextSize = 15 })
			UI.stars(card, s.stars, UDim2.new(0, 64, 0, 54), 14)
			UI.text(card, Util.money(s.salary) .. "/год · до " .. (s.expiry or "-"), UDim2.new(0, 200, 0, 28), UDim2.new(0, 190, 0, 20), { TextSize = 12, TextColor3 = C.sub })
			local sk = {}
			for _, x in ipairs(s.skills) do
				sk[#sk + 1] = (x.name:match("^%S+") or x.name) .. " " .. x.v
			end
			UI.text(card, table.concat(sk, " · "), UDim2.new(0, 200, 0, 50), UDim2.new(1, -310, 0, 28), { TextSize = 10, TextColor3 = C.dim, TextWrapped = true, TextTruncate = Enum.TextTruncate.None })
			UI.button(card, "Уволить", UDim2.new(1, -96, 0, 28), UDim2.new(0, 84, 0, 28), C.red, function()
				UI.confirm("Уволить " .. s.nick .. "? Компенсация — 3 месячные зарплаты.", function()
					if App.act("fireStaff", { sid = s.id }, "Сотрудник уволен") then
						App.refreshHeader()
						App.reload()
					end
				end, "Уволить")
			end, { TextSize = 12 })
		else
			UI.text(card, "Вакансия — выберите специалиста справа", UDim2.new(0, 12, 0, 32), UDim2.new(1, -24, 0, 22), { TextColor3 = C.dim })
		end
	end

	local _, freeC = UI.panel(root, UDim2.new(0, 540, 0, 6), UDim2.new(0, 730, 1, -12), "Свободные специалисты")
	local roleOpts = {}
	for _, r in ipairs(d.roles) do
		roleOpts[#roleOpts + 1] = { id = r.id, name = r.name }
	end
	UI.table(freeC, UDim2.new(0, 6, 0, 0), UDim2.new(1, -12, 1, -6), {
		{ name = "Имя", w = 150, render = function(cell, r)
			UI.flag(cell, r.country, UDim2.new(0, 0, 0, 5))
			UI.text(cell, r.nick, UDim2.new(0, 32, 0, 0), UDim2.new(1, -32, 1, 0), { Font = UI.BOLD, TextSize = 13 })
		end },
		{ name = "Возраст", w = 60, key = "age", align = "c" },
		{ name = "Лучшая роль", w = 160, key = "bestRoleName" },
		{ name = "Уровень", w = 90, render = function(cell, r)
			UI.stars(cell, r.stars, UDim2.new(0, 0, 0, 6), 14)
		end },
		{ name = "Зарплата", w = 90, key = function(r)
			return Util.shortMoney(r.salary)
		end, align = "r" },
		{ name = "", w = 140, render = function(cell, r)
			UI.button(cell, "Нанять", UDim2.new(0, 8, 0, 2), UDim2.new(0, 110, 0, 22), C.green, function()
				local box, close = UI.modal("Нанять " .. r.nick, 380, 360)
				UI.text(box, "Выберите должность:", UDim2.new(), UDim2.new(1, 0, 0, 20), { TextColor3 = C.sub })
				for i, ro in ipairs(roleOpts) do
					local b = UI.button(box, "", UDim2.new(0, 0, 0, 26 + (i - 1) * 42), UDim2.new(1, 0, 0, 36), ro.id == r.bestRole and C.blue or C.panel2, function()
						close()
						if App.act("hireStaff", { sid = r.id, role = ro.id }, r.nick .. " нанят") then
							App.refreshHeader()
							App.reload()
						end
					end)
					UI.text(b, ro.name, UDim2.new(0, 10, 0, 0), UDim2.new(0.6, 0, 1, 0), { TextSize = 13 })
					UI.stars(b, r.roleStars[ro.id] or 0, UDim2.new(1, -86, 0, 11), 14)
				end
			end, { TextSize = 12 })
		end },
	}, d.free, { rowHeight = 28 })
end

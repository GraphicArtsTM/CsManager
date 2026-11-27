-- QuickProfile: всплывающий быстрый профиль игрока (карты, позиции, навыки)
local QuickProfile = {}

function QuickProfile.open(App, pid)
	local UI = App.UI
	local C = UI.C
	local Util = App.Util
	local d = App.call("player", { pid = pid })
	if not d then
		return
	end
	local r = d.row
	local box, close = UI.modal("Профиль игрока", 900, 470)
	UI.avatar(box, r.id, UDim2.new(0, 0, 0, 0), 76)
	UI.flag(box, r.country, UDim2.new(0, 86, 0, 4), 22, 14)
	UI.text(box, r.nick, UDim2.new(0, 114, 0, 0), UDim2.new(0, 150, 0, 22), { Font = UI.BOLD, TextSize = 17 })
	UI.text(box, "Возраст: " .. r.age .. " · " .. Util.money(r.value), UDim2.new(0, 86, 0, 26), UDim2.new(0, 180, 0, 16), { TextSize = 11, TextColor3 = C.sub })
	local function kv(x, y, k, v, col)
		UI.text(box, k, UDim2.new(0, x, 0, y), UDim2.new(0, 130, 0, 14), { TextSize = 10, TextColor3 = C.sub, Font = UI.BOLD })
		UI.text(box, v or "-", UDim2.new(0, x, 0, y + 14), UDim2.new(0, 150, 0, 18), { TextSize = 12, TextColor3 = col or C.text })
	end
	kv(280, 0, "КОМАНДА", r.team or "Свободный агент")
	kv(280, 36, "СТАТУС", d.statusName)
	kv(420, 0, "ЗАРПЛАТА", r.salary and Util.money(r.salary))
	kv(420, 36, "КОНТРАКТ ДО", r.expiry)
	UI.text(box, "УМЕНИЕ", UDim2.new(0, 560, 0, 0), UDim2.new(0, 100, 0, 14), { TextSize = 10, TextColor3 = C.sub, Font = UI.BOLD })
	UI.starRange(box, r.stars, UDim2.new(0, 560, 0, 15), 14)
	UI.text(box, "ПОТЕНЦИАЛ", UDim2.new(0, 560, 0, 36), UDim2.new(0, 100, 0, 14), { TextSize = 10, TextColor3 = C.sub, Font = UI.BOLD })
	UI.starRange(box, r.pot, UDim2.new(0, 560, 0, 51), 14, C.starPot)
	kv(660, 0, "IGL", d.iglPrefName)
	kv(660, 36, "СНАЙПЕР", d.sniperPrefName)
	kv(770, 0, "МЕНТАЛИТЕТ", d.prefMentality)
	local bo = d.burnout or { text = "-" }
	kv(770, 36, "ФОРМА", bo.text, (bo.id == "fresh") and C.green or ((bo.id == "tired") and C.yellow or C.red))

	-- карты
	UI.title(box, "Карты и позиции", UDim2.new(0, 0, 0, 86), UDim2.new(0, 300, 0, 16))
	for i, m in ipairs(d.maps) do
		local col = (i - 1) % 4
		local row = math.floor((i - 1) / 4)
		local t = UI.frame(box, UDim2.new(0, col * 74, 0, 106 + row * 36), UDim2.new(0, 70, 0, 32), C.panel2)
		UI.corner(t, 3)
		UI.text(t, m.name, UDim2.new(0, 4, 0, 1), UDim2.new(1, -18, 0, 16), { TextSize = 10, Font = UI.BOLD })
		UI.bar(t, m.fam / 100, C.blueL, UDim2.new(0, 4, 0, 22), UDim2.new(1, -8, 0, 4))
		if m.like ~= 0 then
			UI.text(t, m.like == 1 and "♥" or "✕", UDim2.new(1, -16, 0, 1), UDim2.new(0, 14, 0, 16), { TextSize = 11, TextColor3 = m.like == 1 and C.green or C.red })
		end
	end
	UI.title(box, "Защита", UDim2.new(0, 0, 0, 186), UDim2.new(0, 140, 0, 16))
	UI.title(box, "Атака", UDim2.new(0, 150, 0, 186), UDim2.new(0, 140, 0, 16))
	local dy, ay = 206, 206
	for _, p in ipairs(d.positions) do
		local x = p.side == "def" and 0 or 150
		local y = p.side == "def" and dy or ay
		local dot = UI.frame(box, UDim2.new(0, x, 0, y + 4), UDim2.new(0, 10, 0, 10), p.like == 1 and C.green or (p.like == -1 and C.red or C.dim))
		UI.corner(dot, 5)
		UI.text(box, p.name, UDim2.new(0, x + 14, 0, y), UDim2.new(0, 70, 0, 18), { TextSize = 11 })
		UI.stars(box, p.r, UDim2.new(0, x + 82, 0, y + 3), 11)
		if p.side == "def" then
			dy = dy + 24
		else
			ay = ay + 24
		end
	end

	-- навыки
	UI.title(box, "Навыки", UDim2.new(0, 310, 0, 86), UDim2.new(0, 300, 0, 16))
	for gi, g in ipairs(d.skills) do
		local x = 310 + (gi - 1) * 186
		UI.text(box, g.name, UDim2.new(0, x, 0, 104), UDim2.new(0, 180, 0, 14), { TextSize = 11, TextColor3 = C.sub, Font = UI.BOLD })
		for si, s in ipairs(g.skills) do
			local y = 120 + (si - 1) * 34
			UI.text(box, s.name, UDim2.new(0, x, 0, y), UDim2.new(0, 180, 0, 13), { TextSize = 10, TextColor3 = C.sub })
			UI.skillBox(box, s.r, UDim2.new(0, x, 0, y + 13), UDim2.new(0, 170, 0, 18))
		end
	end
	UI.button(box, "Открыть полный профиль", UDim2.new(0, 0, 1, -34), UDim2.new(0, 290, 0, 32), C.blue, function()
		close()
		App.openPlayer(pid)
	end, { TextSize = 13 })
	return close
end

return QuickProfile

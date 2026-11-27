-- Match: просмотр матча в реальном времени (вид сверху)
local RunService = game:GetService("RunService")

return function(App, root)
	local UI = App.UI
	local C = UI.C
	local Util = App.Util
	local Config = require(App.Shared:WaitForChild("Config"))
	local MapRender = require(script.Parent.Parent:WaitForChild("MapRender"))

	local info = App.call("mapStart")
	if not info then
		App.go("PreMatch", nil, true)
		return
	end
	App.setChrome(false)

	local MAPPX = 580
	local S = MAPPX / 100
	local WEAPON_SHORT = { pistol = "Пистолет", deagle = "Тяж. пист.", smg = "ПП", rifleT = "Винтовка", rifleCT = "Карабин", sniper = "Снайперка" }
	local REASON = { elim = "все противники уничтожены", bomb = "бомба взорвана", defuse = "бомба обезврежена", time = "время вышло" }

	local calls = { t = "auto", ct = "auto", buy = "auto" }
	local speed = (App.settings and App.settings.speed) or 4
	local showBubbles = not (App.settings and App.settings.bubbles == false)
	local paused = false
	local alive = true
	local conn

	-- состояние
	local sides = { info.board.teams[1].side, info.board.teams[2].side }
	local score = { info.board.score[1], info.board.score[2] }
	local cur = nil
	local pt = 0
	local evIdx = 1
	local hp = {}
	local dead = {}
	local carrier = nil
	local bomb = nil -- {x,y,plantedAt}
	local roundOver = false
	local mapDone = info.finished
	local history = {}

	---------------------------------------------------------------------
	-- Верхняя панель
	---------------------------------------------------------------------
	local top = UI.frame(root, UDim2.new(), UDim2.new(1, 0, 0, 46), C.bg2)
	local scoreBox = UI.frame(top, UDim2.new(0.5, -170, 0, 3), UDim2.new(0, 340, 0, 40), C.panel)
	UI.corner(scoreBox, 4)
	local leftName = UI.text(scoreBox, info.teams[1].short, UDim2.new(0, 8, 0, 0), UDim2.new(0, 90, 1, 0), { Font = UI.BOLD, TextSize = 16 })
	local leftScore = UI.text(scoreBox, "0", UDim2.new(0, 100, 0, 0), UDim2.new(0, 40, 1, 0), { Font = UI.BOLD, TextSize = 24, TextXAlignment = Enum.TextXAlignment.Center })
	local midLbl = UI.text(scoreBox, "РАУНД 1", UDim2.new(0, 140, 0, 2), UDim2.new(0, 60, 0, 18), { TextSize = 10, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Center })
	local timerLbl = UI.text(scoreBox, "1:55", UDim2.new(0, 140, 0, 18), UDim2.new(0, 60, 0, 20), { Font = UI.BOLD, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Center })
	local rightScore = UI.text(scoreBox, "0", UDim2.new(0, 200, 0, 0), UDim2.new(0, 40, 1, 0), { Font = UI.BOLD, TextSize = 24, TextXAlignment = Enum.TextXAlignment.Center })
	local rightName = UI.text(scoreBox, info.teams[2].short, UDim2.new(0, 242, 0, 0), UDim2.new(0, 90, 1, 0), { Font = UI.BOLD, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Right })
	UI.text(top, info.mapName .. " · карта " .. info.mapIndex .. " · серия " .. info.seriesScore[1] .. ":" .. info.seriesScore[2], UDim2.new(0, 10, 0, 4), UDim2.new(0, 280, 0, 18), { TextSize = 11, TextColor3 = C.sub })

	local timeoutBtn
	local function timeoutText()
		return "Тайм-аут (" .. tostring(info.board.teams[1].timeouts) .. ")"
	end
	timeoutBtn = UI.button(top, timeoutText(), UDim2.new(0, 10, 0, 22), UDim2.new(0, 120, 0, 20), C.panel2, function()
		local r = App.call("timeout")
		if r and r.ok then
			info.board.teams[1].timeouts = r.left
			timeoutBtn.Text = timeoutText()
			App.matchLog("Тайм-аут! Команда перегруппировалась (бонус на 2 раунда)", C.yellow)
		elseif r then
			UI.toast(r.err or "Нельзя", C.red)
		end
	end, { TextSize = 11 })
	local tOpts, ctOpts, bOpts = {}, {}, {}
	for _, o in ipairs(Config.T_CALLS) do
		tOpts[#tOpts + 1] = { id = o.id, name = "Атака: " .. o.name }
	end
	for _, o in ipairs(Config.CT_CALLS) do
		ctOpts[#ctOpts + 1] = { id = o.id, name = "Защита: " .. o.name }
	end
	for _, o in ipairs(Config.BUY_CALLS) do
		bOpts[#bOpts + 1] = { id = o.id, name = o.name }
	end
	local tDrop = UI.dropdown(top, tOpts, calls.t, function(v)
		calls.t = v
	end, UDim2.new(0, 136, 0, 22), UDim2.new(0, 160, 0, 20), { TextSize = 10 })
	local ctDrop = UI.dropdown(top, ctOpts, calls.ct, function(v)
		calls.ct = v
	end, UDim2.new(0, 300, 0, 22), UDim2.new(0, 160, 0, 20), { TextSize = 10 })
	UI.dropdown(top, bOpts, calls.buy, function(v)
		calls.buy = v
	end, UDim2.new(0, 300, 0, 2), UDim2.new(0, 160, 0, 18), { TextSize = 10 })

	local speedBtns = {}
	local function renderSpeed()
		for v, b in pairs(speedBtns) do
			b.BackgroundColor3 = ((v == 0 and paused) or (v == speed and not paused)) and C.blue or C.panel2
		end
	end
	local sx = 1280 - 360
	for _, v in ipairs({ 0, 1, 2, 4, 8, 16 }) do
		speedBtns[v] = UI.button(top, v == 0 and "❚❚" or (v .. "x"), UDim2.new(0, sx, 0, 8), UDim2.new(0, 40, 0, 30), C.panel2, function()
			if v == 0 then
				paused = not paused
			else
				speed = v
				paused = false
			end
			renderSpeed()
		end, { TextSize = 12 })
		sx = sx + 42
	end
	local simBtn = UI.button(top, "Досимулировать", UDim2.new(1, -106, 0, 8), UDim2.new(0, 98, 0, 30), C.orange, nil, { TextSize = 11 })
	renderSpeed()

	---------------------------------------------------------------------
	-- Карта
	---------------------------------------------------------------------
	local mapFrame = UI.frame(root, UDim2.new(0, 350, 0, 52), UDim2.new(0, MAPPX, 0, MAPPX), C.bg)
	MapRender.draw(mapFrame, info.mapId, { labels = true, labelSize = 9, siteSize = 60 })
	local fx = UI.frame(mapFrame, UDim2.new(), UDim2.new(1, 0, 1, 0))
	fx.ZIndex = 8
	local banner = UI.frame(mapFrame, UDim2.new(0, 40, 0.5, -36), UDim2.new(1, -80, 0, 72), Color3.new(0, 0, 0))
	banner.BackgroundTransparency = 0.25
	banner.ZIndex = 30
	banner.Visible = false
	UI.corner(banner, 6)
	local bannerTitle = UI.text(banner, "", UDim2.new(0, 10, 0, 8), UDim2.new(1, -20, 0, 30), { Font = UI.BOLD, TextSize = 22, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 31 })
	local bannerSub = UI.text(banner, "", UDim2.new(0, 10, 0, 40), UDim2.new(1, -20, 0, 22), { TextSize = 14, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.sub, ZIndex = 31 })

	local function sideColor(slot)
		local team = slot <= 5 and 1 or 2
		return sides[team] == "T" and C.T or C.CT
	end

	local dots = {}
	for slot = 1, 10 do
		local team = slot <= 5 and 1 or 2
		local pi = slot <= 5 and slot or slot - 5
		local pinfo = info.players[team][pi]
		local dot = UI.frame(mapFrame, UDim2.new(0, 0, 0, 0), UDim2.new(0, 14, 0, 14), sideColor(slot))
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.ZIndex = 12
		UI.corner(dot, 7)
		if team == 1 then
			UI.stroke(dot, Color3.new(1, 1, 1), 2)
		else
			UI.stroke(dot, Color3.fromRGB(30, 30, 30), 1)
		end
		local name = UI.text(mapFrame, pinfo.nick, UDim2.new(), UDim2.new(0, 90, 0, 12), { TextSize = 10, Font = UI.BOLD, TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0.4, ZIndex = 13 })
		name.AnchorPoint = Vector2.new(0.5, 0)
		local bombMark = UI.frame(dot, UDim2.new(1, -4, 0, -4), UDim2.new(0, 7, 0, 7), C.red)
		bombMark.ZIndex = 14
		bombMark.Visible = false
		local bubble = UI.text(mapFrame, "", UDim2.new(), UDim2.new(0, 150, 0, 18), { TextSize = 10, BackgroundTransparency = 0.1, BackgroundColor3 = Color3.fromRGB(250, 250, 250), TextColor3 = Color3.fromRGB(20, 20, 20), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 15, Visible = false, AutomaticSize = Enum.AutomaticSize.X })
		bubble.AnchorPoint = Vector2.new(0.5, 1)
		UI.corner(bubble, 3)
		local status = UI.text(mapFrame, "", UDim2.new(), UDim2.new(0, 90, 0, 12), { TextSize = 9, TextColor3 = C.yellow, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 13, TextStrokeTransparency = 0.5 })
		status.AnchorPoint = Vector2.new(0.5, 0)
		dots[slot] = { dot = dot, name = name, bomb = bombMark, bubble = bubble, bubbleUntil = 0, status = status, x = 50, y = 50 }
	end
	local bombIcon = UI.frame(mapFrame, UDim2.new(), UDim2.new(0, 10, 0, 10), C.red)
	bombIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	bombIcon.ZIndex = 11
	bombIcon.Visible = false
	UI.stroke(bombIcon, Color3.new(1, 1, 1), 1)

	---------------------------------------------------------------------
	-- Карточки игроков
	---------------------------------------------------------------------
	local cards = {}
	local function makeCards(x, team)
		local panel = UI.frame(root, UDim2.new(0, x, 0, 52), UDim2.new(0, 330, 0, MAPPX), C.panel)
		UI.corner(panel, 4)
		local hdr = UI.text(panel, info.teams[team].name, UDim2.new(0, 10, 0, 4), UDim2.new(1, -20, 0, 22), { Font = UI.BOLD, TextSize = 15 })
		local sideLbl = UI.text(panel, "", UDim2.new(1, -60, 0, 4), UDim2.new(0, 50, 0, 22), { Font = UI.BOLD, TextXAlignment = Enum.TextXAlignment.Right })
		for pi = 1, 5 do
			local slot = (team - 1) * 5 + pi
			local y = 30 + (pi - 1) * 92
			local card = UI.frame(panel, UDim2.new(0, 8, 0, y), UDim2.new(1, -16, 0, 86), C.panel2)
			UI.corner(card, 4)
			local stripe = UI.frame(card, UDim2.new(), UDim2.new(0, 4, 1, 0), sideColor(slot))
			local nick = UI.text(card, info.players[team][pi].nick, UDim2.new(0, 12, 0, 4), UDim2.new(0, 160, 0, 20), { Font = UI.BOLD, TextSize = 14 })
			local hpTxt = UI.text(card, "100", UDim2.new(1, -46, 0, 4), UDim2.new(0, 38, 0, 20), { Font = UI.BOLD, TextXAlignment = Enum.TextXAlignment.Right })
			local _, hpFill = UI.bar(card, 1, C.green, UDim2.new(0, 12, 0, 26), UDim2.new(1, -20, 0, 5))
			local weapon = UI.text(card, "Пистолет", UDim2.new(0, 12, 0, 36), UDim2.new(0, 150, 0, 18), { TextSize = 12, TextColor3 = C.sub })
			local money = UI.text(card, "$800", UDim2.new(1, -110, 0, 36), UDim2.new(0, 100, 0, 18), { TextSize = 12, TextColor3 = C.green, TextXAlignment = Enum.TextXAlignment.Right })
			local kd = UI.text(card, "0 / 0 / 0", UDim2.new(0, 12, 0, 58), UDim2.new(0, 150, 0, 18), { TextSize = 12 })
			local adr = UI.text(card, "ADR 0", UDim2.new(0, 160, 0, 58), UDim2.new(0, 80, 0, 18), { TextSize = 11, TextColor3 = C.sub })
			local gear = UI.text(card, "", UDim2.new(1, -90, 0, 58), UDim2.new(0, 80, 0, 18), { TextSize = 11, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Right })
			cards[slot] = { card = card, stripe = stripe, hpTxt = hpTxt, hpFill = hpFill, weapon = weapon, money = money, kd = kd, adr = adr, gear = gear, nick = nick }
		end
		local eco = UI.text(panel, "", UDim2.new(0, 10, 1, -24), UDim2.new(1, -20, 0, 20), { TextSize = 11, TextColor3 = C.sub })
		return sideLbl, eco
	end
	local side1Lbl, eco1 = makeCards(10, 1)
	local side2Lbl, eco2 = makeCards(940, 2)

	---------------------------------------------------------------------
	-- Лента событий и история раундов
	---------------------------------------------------------------------
	local logPanel = UI.frame(root, UDim2.new(0, 10, 0, 640), UDim2.new(0, 760, 0, 74), C.panel)
	UI.corner(logPanel, 4)
	local logList = UI.scroll(logPanel, UDim2.new(0, 8, 0, 4), UDim2.new(1, -16, 1, -8), 0)
	local logN = 0
	function App.matchLog(text, color)
		logN = logN + 1
		local t = UI.text(logList, text, nil, UDim2.new(1, -8, 0, 16), { TextSize = 11, TextColor3 = color or C.text, LayoutOrder = -logN })
		local items = logList:GetChildren()
		if #items > 60 then
			for _, ch in ipairs(items) do
				if ch:IsA("TextLabel") and ch.LayoutOrder > -logN + 55 then
					ch:Destroy()
				end
			end
		end
		return t
	end
	local histPanel = UI.frame(root, UDim2.new(0, 780, 0, 640), UDim2.new(0, 490, 0, 74), C.panel)
	UI.corner(histPanel, 4)
	UI.text(histPanel, "ИСТОРИЯ РАУНДОВ", UDim2.new(0, 10, 0, 2), UDim2.new(1, -20, 0, 16), { TextSize = 10, Font = UI.BOLD, TextColor3 = C.sub })
	local histRow = UI.frame(histPanel, UDim2.new(0, 10, 0, 22), UDim2.new(1, -20, 0, 46))
	local function renderHistory()
		UI.clear(histRow)
		for i, h in ipairs(history) do
			local x = ((i - 1) % 24) * 19
			local y = math.floor((i - 1) / 24) * 24
			local f = UI.frame(histRow, UDim2.new(0, x, 0, y), UDim2.new(0, 16, 0, 20), h.win and (h.side == "T" and C.T or C.CT) or C.bg2)
			UI.corner(f, 3)
			UI.text(f, h.win and "✓" or "", UDim2.new(), UDim2.new(1, 0, 1, 0), { TextSize = 10, TextXAlignment = Enum.TextXAlignment.Center })
		end
	end

	-- килфид
	local feed = UI.frame(mapFrame, UDim2.new(1, -230, 0, 6), UDim2.new(0, 224, 0, 200))
	feed.ZIndex = 20
	UI.make("UIListLayout", { Padding = UDim.new(0, 2), HorizontalAlignment = Enum.HorizontalAlignment.Right, SortOrder = Enum.SortOrder.LayoutOrder, Parent = feed })
	local feedN = 0
	local function addFeed(killer, victim, weapon, hs)
		feedN = feedN + 1
		local row = UI.frame(feed, nil, UDim2.new(0, 0, 0, 18), Color3.new(0, 0, 0))
		row.BackgroundTransparency = 0.35
		row.AutomaticSize = Enum.AutomaticSize.X
		row.LayoutOrder = feedN
		row.ZIndex = 21
		UI.corner(row, 3)
		local kn = info.players[killer <= 5 and 1 or 2][killer <= 5 and killer or killer - 5].nick
		local vn = info.players[victim <= 5 and 1 or 2][victim <= 5 and victim or victim - 5].nick
		local lbl = UI.make("TextLabel", {
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.new(0, 0, 1, 0),
			RichText = true,
			Font = UI.FONT,
			TextSize = 11,
			TextColor3 = C.text,
			ZIndex = 22,
			Text = string.format(' <font color="#%s">%s</font> [%s%s] <font color="#%s">%s</font> ', sideColor(killer):ToHex(), kn, WEAPON_SHORT[weapon] or weapon, hs and " ⊕" or "", sideColor(victim):ToHex(), vn),
			Parent = row,
		})
		local items = {}
		for _, ch in ipairs(feed:GetChildren()) do
			if ch:IsA("Frame") then
				items[#items + 1] = ch
			end
		end
		if #items > 6 then
			table.sort(items, function(a, b)
				return a.LayoutOrder < b.LayoutOrder
			end)
			items[1]:Destroy()
		end
		task.delay(8, function()
			if row.Parent then
				row:Destroy()
			end
		end)
	end

	local function tracer(x1, y1, x2, y2, color)
		local dx, dy = (x2 - x1) * S, (y2 - y1) * S
		local len = math.sqrt(dx * dx + dy * dy)
		local line = UI.frame(fx, UDim2.new(0, (x1 + x2) / 2 * S, 0, (y1 + y2) / 2 * S), UDim2.new(0, len, 0, 2), color or C.yellow)
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.Rotation = math.deg(math.atan2(dy, dx))
		line.ZIndex = 9
		task.delay(0.35, function()
			line:Destroy()
		end)
	end

	local function deathMark(x, y)
		local m = UI.text(fx, "✕", UDim2.new(0, x * S, 0, y * S), UDim2.new(0, 14, 0, 14), { TextColor3 = Color3.fromRGB(90, 90, 90), Font = UI.BOLD, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 9 })
		m.AnchorPoint = Vector2.new(0.5, 0.5)
		m.Name = "Death"
	end

	---------------------------------------------------------------------
	-- Обновление UI
	---------------------------------------------------------------------
	local function updateScore()
		leftScore.Text = tostring(score[1])
		rightScore.Text = tostring(score[2])
		leftName.TextColor3 = sides[1] == "T" and C.T or C.CT
		rightName.TextColor3 = sides[2] == "T" and C.T or C.CT
		side1Lbl.Text = sides[1] == "T" and "T" or "CT"
		side1Lbl.TextColor3 = sides[1] == "T" and C.T or C.CT
		side2Lbl.Text = sides[2] == "T" and "T" or "CT"
		side2Lbl.TextColor3 = sides[2] == "T" and C.T or C.CT
		tDrop.BackgroundColor3 = sides[1] == "T" and C.orange:Lerp(C.panel2, 0.4) or C.panel2
		ctDrop.BackgroundColor3 = sides[1] == "CT" and C.blue:Lerp(C.panel2, 0.2) or C.panel2
	end

	local function updateCard(slot)
		local c = cards[slot]
		local h = hp[slot] or 100
		c.hpTxt.Text = tostring(math.max(0, h))
		c.hpFill.Size = UDim2.new(math.clamp(h / 100, 0, 1), 0, 1, 0)
		c.hpFill.BackgroundColor3 = h > 60 and C.green or (h > 25 and C.yellow or C.red)
		c.card.BackgroundTransparency = dead[slot] and 0.55 or 0
		c.nick.TextColor3 = dead[slot] and C.dim or C.text
		c.stripe.BackgroundColor3 = sideColor(slot)
	end

	local function applyBoard(board)
		for team = 1, 2 do
			for pi, r in ipairs(board.teams[team].players) do
				local slot = (team - 1) * 5 + pi
				local c = cards[slot]
				c.money.Text = Util.money(r.money)
				c.kd.Text = r.k .. " / " .. r.d .. " / " .. r.a
				c.adr.Text = "ADR " .. r.adr
			end
			local total = 0
			for _, r in ipairs(board.teams[team].players) do
				total = total + r.money
			end
			local streak = board.teams[team].lossStreak or 0
			local lb = streak > 0 and math.min(1400 + 500 * (streak - 1), 3400) or 1400
			local txt = "Деньги команды: " .. Util.money(total) .. " · бонус за поражение: " .. Util.money(lb)
			if team == 1 then
				eco1.Text = txt
			else
				eco2.Text = txt
			end
		end
	end

	local function placeDot(slot, x, y)
		local d = dots[slot]
		d.x, d.y = x, y
		d.dot.Position = UDim2.new(0, x * S, 0, y * S)
		d.name.Position = UDim2.new(0, x * S, 0, y * S + 8)
		d.status.Position = UDim2.new(0, x * S, 0, y * S + 19)
		d.bubble.Position = UDim2.new(0, x * S, 0, y * S - 9)
	end

	local function showBanner(title, sub, color)
		banner.Visible = true
		bannerTitle.Text = title
		bannerTitle.TextColor3 = color or C.text
		bannerSub.Text = sub or ""
	end

	---------------------------------------------------------------------
	-- Раунды
	---------------------------------------------------------------------
	local requestRound, showMapEnd

	local function startRound(res)
		cur = res
		pt = 0
		evIdx = 1
		roundOver = false
		bomb = nil
		banner.Visible = false
		for _, ch in ipairs(fx:GetChildren()) do
			ch:Destroy()
		end
		sides = { res.header.sides[1], res.header.sides[2] }
		carrier = res.header.carrier
		for slot = 1, 10 do
			hp[slot] = 100
			dead[slot] = false
			local d = dots[slot]
			d.dot.Visible = true
			d.name.Visible = true
			d.dot.BackgroundColor3 = sideColor(slot)
			d.bomb.Visible = slot == carrier
			d.status.Text = ""
			d.bubble.Visible = false
			local b = res.header.buys[slot]
			local c = cards[slot]
			c.weapon.Text = WEAPON_SHORT[b.weapon] or b.weapon
			c.money.Text = Util.money(b.money)
			local gear = {}
			if b.armor == 2 then
				gear[#gear + 1] = "броня+шлем"
			elseif b.armor == 1 then
				gear[#gear + 1] = "броня"
			end
			if b.kit then
				gear[#gear + 1] = "кит"
			end
			c.gear.Text = table.concat(gear, " · ")
			updateCard(slot)
		end
		bombIcon.Visible = false
		midLbl.Text = "РАУНД " .. res.round
		updateScore()
		local f = res.frames[1]
		for slot = 1, 10 do
			placeDot(slot, f[(slot - 1) * 2 + 1], f[(slot - 1) * 2 + 2])
		end
		local buyNames = { pistol = "пистолетный", eco = "эко", force = "форс-бай", full = "полная закупка" }
		App.matchLog("— Раунд " .. res.round .. " — " .. info.teams[1].short .. ": " .. (buyNames[res.header.buyType[1]] or "") .. ", " .. info.teams[2].short .. ": " .. (buyNames[res.header.buyType[2]] or ""), C.sub)
		if res.oppTimeout then
			App.matchLog(info.teams[2].name .. " взяли тайм-аут", C.yellow)
		end
		if res.round == 13 then
			showBanner("СМЕНА СТОРОН", "Вторая половина", C.yellow)
			task.delay(1.2, function()
				if cur == res and not roundOver then
					banner.Visible = false
				end
			end)
		end
	end

	local function nick(slot)
		local team = slot <= 5 and 1 or 2
		return info.players[team][slot <= 5 and slot or slot - 5].nick
	end

	local function processEvent(e)
		if e.type == "kill" then
			local k, v = e.killer, e.victim
			dead[v] = true
			hp[v] = 0
			hp[k] = e.khp
			local kd, vd = dots[k], dots[v]
			tracer(kd.x, kd.y, vd.x, vd.y, sideColor(k))
			deathMark(vd.x, vd.y)
			vd.dot.Visible = false
			vd.name.Visible = false
			vd.bubble.Visible = false
			vd.status.Text = ""
			updateCard(k)
			updateCard(v)
			addFeed(k, v, e.weapon, e.hs)
			App.matchLog(nick(k) .. " убивает " .. nick(v) .. (e.hs and " (в голову)" or ""), sideColor(k))
		elseif e.type == "call" then
			local d = dots[e.slot]
			d.bubble.Text = " " .. e.text .. " "
			d.bubble.Visible = showBubbles and not dead[e.slot]
			d.bubbleUntil = pt + 6
			App.matchLog(nick(e.slot) .. ": «" .. e.text .. "»", C.sub)
		elseif e.type == "plant" then
			bomb = { x = e.x, y = e.y, plantedAt = e.t }
			carrier = nil
			for slot = 1, 10 do
				dots[slot].bomb.Visible = false
				dots[slot].status.Text = ""
			end
			bombIcon.Visible = true
			bombIcon.Position = UDim2.new(0, e.x * S, 0, e.y * S)
			App.matchLog("Бомба заложена на плент " .. e.site .. "!", C.red)
		elseif e.type == "planting" then
			dots[e.slot].status.Text = "закладывает..."
		elseif e.type == "defusing" then
			dots[e.slot].status.Text = e.kit and "разминирует (кит)" or "разминирует..."
		elseif e.type == "defuse" then
			bombIcon.Visible = false
			App.matchLog(nick(e.slot) .. " обезвредил бомбу!", C.CT)
		elseif e.type == "explode" then
			if bomb then
				local boom = UI.frame(fx, UDim2.new(0, bomb.x * S, 0, bomb.y * S), UDim2.new(0, 120, 0, 120), C.orange)
				boom.AnchorPoint = Vector2.new(0.5, 0.5)
				boom.BackgroundTransparency = 0.3
				UI.corner(boom, 60)
				task.delay(0.6, function()
					boom:Destroy()
				end)
			end
			bombIcon.Visible = false
			App.matchLog("Бомба взорвалась!", C.T)
		elseif e.type == "drop" then
			carrier = nil
			for slot = 1, 10 do
				dots[slot].bomb.Visible = false
			end
			bombIcon.Visible = true
			bombIcon.Position = UDim2.new(0, e.x * S, 0, e.y * S)
		elseif e.type == "pickup" then
			carrier = e.slot
			dots[e.slot].bomb.Visible = true
			bombIcon.Visible = false
		end
	end

	local function endRound()
		roundOver = true
		local res = cur
		score = { res.score[1], res.score[2] }
		updateScore()
		applyBoard(res.board)
		local userWon = res.winner == 1
		history[#history + 1] = { win = userWon, side = sides[1] }
		renderHistory()
		local winTeam = info.teams[res.winner]
		local mvpTxt = res.mvp and ("MVP раунда: " .. nick(res.mvp)) or ""
		showBanner((userWon and "ПОБЕДА В РАУНДЕ" or "ПОРАЖЕНИЕ В РАУНДЕ") .. " — " .. winTeam.short, (REASON[res.reason] or "") .. (mvpTxt ~= "" and (" · " .. mvpTxt) or ""), userWon and C.green or C.red)
		App.matchLog("Раунд " .. res.round .. ": " .. winTeam.name .. " (" .. res.winnerSide .. ") — " .. (REASON[res.reason] or ""), userWon and C.green or C.red)
		if res.finished then
			mapDone = true
			task.delay(1.5, function()
				if alive then
					showMapEnd(res)
				end
			end)
		else
			task.delay(math.max(0.4, 2.0 / math.sqrt(speed)), function()
				if alive then
					requestRound()
				end
			end)
		end
	end

	local requesting = false
	requestRound = function()
		if requesting or mapDone or not alive then
			return
		end
		while paused and alive do
			task.wait(0.1)
		end
		if not alive then
			return
		end
		requesting = true
		local res = App.call("round", { calls = calls })
		requesting = false
		if res then
			startRound(res)
		end
	end

	showMapEnd = function(res)
		alive = false
		if conn then
			conn:Disconnect()
		end
		local board = res.board
		local userWon = board.score[1] > board.score[2]
		local box, close = UI.modal("Карта завершена: " .. info.mapName, 760, 470)
		UI.text(box, info.teams[1].name .. "  " .. board.score[1] .. " : " .. board.score[2] .. "  " .. info.teams[2].name, UDim2.new(), UDim2.new(1, 0, 0, 34), { Font = UI.BOLD, TextSize = 22, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = userWon and C.green or C.red })
		for team = 1, 2 do
			local x = (team - 1) * 368
			UI.text(box, info.teams[team].name, UDim2.new(0, x, 0, 44), UDim2.new(0, 360, 0, 20), { Font = UI.BOLD, TextColor3 = C.sub })
			UI.text(box, "K / D / A        ADR", UDim2.new(0, x + 170, 0, 44), UDim2.new(0, 190, 0, 20), { TextSize = 11, TextColor3 = C.dim })
			local rows = {}
			for _, r in ipairs(board.teams[team].players) do
				rows[#rows + 1] = r
			end
			table.sort(rows, function(a, b)
				return a.k > b.k
			end)
			for i, r in ipairs(rows) do
				local y = 66 + (i - 1) * 30
				UI.text(box, r.nick, UDim2.new(0, x, 0, y), UDim2.new(0, 160, 0, 26), { TextSize = 13 })
				UI.text(box, r.k .. " / " .. r.d .. " / " .. r.a, UDim2.new(0, x + 170, 0, y), UDim2.new(0, 100, 0, 26), { TextSize = 13, Font = UI.BOLD })
				UI.text(box, tostring(r.adr), UDim2.new(0, x + 280, 0, y), UDim2.new(0, 60, 0, 26), { TextSize = 13 })
			end
		end
		local phase = res.phase
		local ss = res.seriesScore or { 0, 0 }
		UI.text(box, "Счёт серии: " .. ss[1] .. " : " .. ss[2], UDim2.new(0, 0, 0, 230), UDim2.new(1, 0, 0, 24), { TextXAlignment = Enum.TextXAlignment.Center, Font = UI.BOLD })
		if phase == "between" then
			UI.button(box, "СЛЕДУЮЩАЯ КАРТА", UDim2.new(0.5, -150, 1, -50), UDim2.new(0, 300, 0, 44), C.green, function()
				close()
				App.go("PreMatch", nil, true)
			end, { Font = UI.BOLD, TextSize = 16 })
		else
			UI.button(box, "ЗАВЕРШИТЬ МАТЧ", UDim2.new(0.5, -150, 1, -50), UDim2.new(0, 300, 0, 44), C.green, function()
				close()
				local r = App.call("matchFinish")
				if r then
					App.header = r.header
					App.showMatchSummary(r.summary)
				end
			end, { Font = UI.BOLD, TextSize = 16 })
		end
	end

	simBtn.MouseButton1Click:Connect(function()
		UI.confirm("Досимулировать карту без просмотра?", function()
			alive = false
			local r = App.call("simMap")
			if r then
				showMapEnd(r)
			end
		end, "Досимулировать")
	end)

	---------------------------------------------------------------------
	-- Цикл воспроизведения
	---------------------------------------------------------------------
	conn = RunService.RenderStepped:Connect(function(dt)
		if not top.Parent then
			alive = false
			conn:Disconnect()
			return
		end
		if not cur or roundOver or paused then
			return
		end
		pt = pt + dt * speed
		local frames = cur.frames
		local fdt = cur.dt
		local fi = math.floor(pt / fdt) + 1
		local a = math.clamp(fi, 1, #frames)
		local b = math.clamp(fi + 1, 1, #frames)
		local t = math.clamp((pt - (a - 1) * fdt) / fdt, 0, 1)
		local fa, fb = frames[a], frames[b]
		for slot = 1, 10 do
			if not dead[slot] then
				local x = fa[(slot - 1) * 2 + 1] + (fb[(slot - 1) * 2 + 1] - fa[(slot - 1) * 2 + 1]) * t
				local y = fa[(slot - 1) * 2 + 2] + (fb[(slot - 1) * 2 + 2] - fa[(slot - 1) * 2 + 2]) * t
				placeDot(slot, x, y)
				local d = dots[slot]
				if d.bubble.Visible and pt > d.bubbleUntil then
					d.bubble.Visible = false
				end
			end
		end
		while evIdx <= #cur.events and cur.events[evIdx].t <= pt do
			processEvent(cur.events[evIdx])
			evIdx = evIdx + 1
		end
		-- таймер
		local secs
		if bomb then
			secs = math.max(0, Config.BOMB_TIME - (pt - bomb.plantedAt))
			timerLbl.TextColor3 = C.red
			bombIcon.BackgroundTransparency = (math.floor(pt * 2) % 2 == 0) and 0 or 0.5
		else
			secs = math.max(0, Config.ROUND_TIME - pt)
			timerLbl.TextColor3 = C.text
		end
		timerLbl.Text = string.format("%d:%02d", math.floor(secs / 60), math.floor(secs % 60))
		if pt >= cur.duration + 0.6 then
			while evIdx <= #cur.events do
				processEvent(cur.events[evIdx])
				evIdx = evIdx + 1
			end
			endRound()
		end
	end)

	applyBoard(info.board)
	updateScore()
	if mapDone then
		showMapEnd({ board = info.board, phase = "between", seriesScore = info.seriesScore })
	else
		task.spawn(requestRound)
	end
end

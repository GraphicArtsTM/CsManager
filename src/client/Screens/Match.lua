-- Match: просмотр матча в реальном времени — карта во весь экран, карточки игроков снизу,
-- реплики капитана и лента событий слева, ход карты справа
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

	local TOP = 36
	local CARDY = 720 - 128
	local VIEWW, VIEWH = 1280, CARDY - TOP - 2
	local ZOOMS = { 1, 1.45, 1.85, 2.4 }
	local zoomIdx = 3
	local follow = true
	local MAPPX = math.floor(VIEWH * ZOOMS[zoomIdx])
	local S = MAPPX / 100
	local CEN = Enum.TextXAlignment.Center
	local RIGHT = Enum.TextXAlignment.Right
	local WEAPON_SHORT = { pistol = "Пистолет", deagle = "Тяж. пист.", smg = "ПП", rifleT = "Винтовка", rifleCT = "Карабин", sniper = "Снайперка" }
	local WEAPON_COST = { pistol = 200, deagle = 700, smg = 1250, rifleT = 2700, rifleCT = 2900, sniper = 4750 }
	local REASON = { elim = "все противники уничтожены", bomb = "бомба взорвалась", defuse = "бомба обезврежена", time = "время вышло" }

	local calls = { t = "auto", ct = "auto", buy = "auto" }
	local nextCall = nil -- установка на один раунд
	local blockers = {} -- открытые окна ставят матч на паузу
	local highlight = nil -- { saved = скорость, panel = Frame }
	local highlights = not (App.settings and App.settings.highlights == false)
	local MOOD_COLOR = { great = C.green, good = Color3.fromRGB(120, 190, 80), avg = C.yellow, bad = C.orange, awful = C.red }
	local function moodKey(m)
		if m >= 78 then
			return "great", "Отлично"
		elseif m >= 62 then
			return "good", "Хорошо"
		elseif m >= 45 then
			return "avg", "Средне"
		elseif m >= 30 then
			return "bad", "Плохо"
		end
		return "awful", "Ужасно"
	end
	local function blocked()
		for i = #blockers, 1, -1 do
			if not blockers[i].Parent then
				table.remove(blockers, i)
			end
		end
		return #blockers > 0
	end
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
	local lastBoard = info.board

	local function sideColor(slot)
		local team = slot <= 5 and 1 or 2
		return sides[team] == "T" and C.T or C.CT
	end
	local function nick(slot)
		local team = slot <= 5 and 1 or 2
		return info.players[team][slot <= 5 and slot or slot - 5].nick
	end
	local function pid(slot)
		local team = slot <= 5 and 1 or 2
		return info.players[team][slot <= 5 and slot or slot - 5].id
	end

	-- фон
	local bgFill = UI.frame(root, UDim2.new(), UDim2.new(1, 0, 1, 0), C.bg)
	bgFill.ZIndex = 0

	---------------------------------------------------------------------
	-- Верхняя панель
	---------------------------------------------------------------------
	local top = UI.frame(root, UDim2.new(), UDim2.new(1, 0, 0, TOP), C.bg2)
	top.ZIndex = 20
	local function topBtn(text, x, w, fn)
		local b = UI.button(top, text, UDim2.new(0, x, 0, 4), UDim2.new(0, w, 0, TOP - 8), C.panel2, fn, { TextSize = 11 })
		b.ZIndex = 21
		return b
	end
	topBtn("📊 Обзор", 6, 84, function()
		App.matchOverview()
	end)
	topBtn("📣 Установка", 94, 98, function()
		App.matchTalk("Установка на раунд", true, true)
	end)
	local timeoutBtn
	local function timeoutText()
		return "⏳ Тайм-аут (" .. tostring(info.board.teams[1].timeouts) .. ")"
	end
	timeoutBtn = topBtn(timeoutText(), 196, 104, function()
		local r = App.call("timeout")
		if r and r.ok then
			info.board.teams[1].timeouts = r.left
			timeoutBtn.Text = timeoutText()
			App.matchEvent("⏳ Тайм-аут! Команда перегруппировалась", C.yellow)
			App.matchTalk("Тайм-аут", true)
		elseif r then
			UI.toast(r.err or "Нельзя", C.red)
		end
	end)
	-- быстрые указания: выпадающая панель
	local quickPanel = nil
	topBtn("⚙ Указания ▾", 304, 104, function()
		if quickPanel and quickPanel.Parent then
			quickPanel:Destroy()
			quickPanel = nil
			return
		end
		quickPanel = UI.frame(root, UDim2.new(0, 304, 0, TOP), UDim2.new(0, 250, 0, 186), C.panel)
		quickPanel.ZIndex = 40
		UI.corner(quickPanel, 4)
		UI.stroke(quickPanel, C.line)
		UI.text(quickPanel, "Действуют со следующего раунда до отмены", UDim2.new(0, 10, 0, 6), UDim2.new(1, -20, 0, 28), { TextSize = 10, TextColor3 = C.sub, TextWrapped = true, ZIndex = 41 })
		local function opts(list, prefix)
			local r = {}
			for _, o in ipairs(list) do
				r[#r + 1] = { id = o.id, name = prefix .. o.name }
			end
			return r
		end
		local labels = { { "АТАКА", Config.T_CALLS, "t", "" }, { "ЗАЩИТА", Config.CT_CALLS, "ct", "" }, { "ЗАКУПКА", Config.BUY_CALLS, "buy", "" } }
		for i, l in ipairs(labels) do
			local y = 36 + (i - 1) * 48
			UI.text(quickPanel, l[1], UDim2.new(0, 10, 0, y), UDim2.new(1, -20, 0, 14), { TextSize = 9, TextColor3 = C.sub, ZIndex = 41 })
			local dd = UI.dropdown(quickPanel, opts(l[2], l[4]), calls[l[3]], function(v)
				calls[l[3]] = v
			end, UDim2.new(0, 10, 0, y + 15), UDim2.new(1, -20, 0, 26), { TextSize = 11 })
			dd.ZIndex = 42
		end
	end)
	-- счёт
	local scoreBox = UI.frame(top, UDim2.new(0.5, -170, 0, 2), UDim2.new(0, 340, 0, TOP - 4), C.panel)
	scoreBox.ZIndex = 21
	UI.corner(scoreBox, 4)
	local leftName = UI.text(scoreBox, info.teams[1].short, UDim2.new(0, 10, 0, 0), UDim2.new(0, 90, 1, 0), { Font = UI.BOLD, TextSize = 15, ZIndex = 22 })
	local leftScore = UI.text(scoreBox, "0", UDim2.new(0, 98, 0, 0), UDim2.new(0, 40, 1, 0), { Font = UI.BOLD, TextSize = 22, TextXAlignment = CEN, ZIndex = 22 })
	local midLbl = UI.text(scoreBox, "РАУНД 1", UDim2.new(0, 138, 0, 1), UDim2.new(0, 64, 0, 14), { TextSize = 9, TextColor3 = C.sub, TextXAlignment = CEN, ZIndex = 22 })
	local timerLbl = UI.text(scoreBox, "1:55", UDim2.new(0, 138, 0, 13), UDim2.new(0, 64, 0, 18), { Font = UI.BOLD, TextSize = 14, TextXAlignment = CEN, ZIndex = 22 })
	local rightScore = UI.text(scoreBox, "0", UDim2.new(0, 202, 0, 0), UDim2.new(0, 40, 1, 0), { Font = UI.BOLD, TextSize = 22, TextXAlignment = CEN, ZIndex = 22 })
	local rightName = UI.text(scoreBox, info.teams[2].short, UDim2.new(0, 240, 0, 0), UDim2.new(0, 90, 1, 0), { Font = UI.BOLD, TextSize = 15, TextXAlignment = RIGHT, ZIndex = 22 })
	-- скорость
	local speedBtns = {}
	local function renderSpeed()
		for v, b in pairs(speedBtns) do
			b.BackgroundColor3 = ((v == 0 and paused) or (v == speed and not paused)) and C.blue or C.panel2
		end
	end
	local sx = 1280 - 6 - 96 - 6 * 38
	for _, v in ipairs({ 0, 1, 2, 4, 8, 16 }) do
		local b = UI.button(top, v == 0 and "❚❚" or (v .. "x"), UDim2.new(0, sx, 0, 4), UDim2.new(0, 36, 0, TOP - 8), C.panel2, function()
			if v == 0 then
				paused = not paused
			else
				speed = v
				paused = false
			end
			renderSpeed()
		end, { TextSize = 11 })
		b.ZIndex = 21
		speedBtns[v] = b
		sx = sx + 38
	end
	local simBtn = UI.button(top, "Досимулировать", UDim2.new(1, -100, 0, 4), UDim2.new(0, 94, 0, TOP - 8), C.orange, nil, { TextSize = 10 })
	simBtn.ZIndex = 21
	renderSpeed()

	---------------------------------------------------------------------
	-- Карта
	---------------------------------------------------------------------
	local mapView = UI.frame(root, UDim2.new(0, 0, 0, TOP), UDim2.new(0, VIEWW, 0, VIEWH), C.bg)
	mapView.ClipsDescendants = true
	local mapFrame = UI.frame(mapView, UDim2.new(0, 0, 0, 0), UDim2.new(0, MAPPX, 0, MAPPX), C.bg)
	local mapData = MapRender.draw(mapFrame, info.mapId, { labels = true, labelSize = 10, siteSize = 90 })
	mapView.BackgroundColor3 = Color3.fromRGB(mapData.wall[1] * 0.8, mapData.wall[2] * 0.8, mapData.wall[3] * 0.8)
	-- камера: плавно следит за действием
	local camX, camY = 50, 50
	local function applyCamera()
		local ox, oy
		if MAPPX <= VIEWW then
			ox = math.floor((VIEWW - MAPPX) / 2)
		else
			ox = math.clamp(math.floor(VIEWW / 2 - camX * S), VIEWW - MAPPX, 0)
		end
		if MAPPX <= VIEWH then
			oy = math.floor((VIEWH - MAPPX) / 2)
		else
			oy = math.clamp(math.floor(VIEWH / 2 - camY * S), VIEWH - MAPPX, 0)
		end
		mapFrame.Position = UDim2.new(0, ox, 0, oy)
	end
	local function setZoom(i)
		zoomIdx = math.clamp(i, 1, #ZOOMS)
		MAPPX = math.floor(VIEWH * ZOOMS[zoomIdx])
		S = MAPPX / 100
		mapFrame.Size = UDim2.new(0, MAPPX, 0, MAPPX)
		applyCamera()
	end
	local fx = UI.frame(mapFrame, UDim2.new(), UDim2.new(1, 0, 1, 0))
	fx.ZIndex = 18
	local marks = UI.frame(mapFrame, UDim2.new(), UDim2.new(1, 0, 1, 0)) -- кровь, дым, гильзы
	marks.ZIndex = 17
	local banner = UI.frame(mapView, UDim2.new(0.5, -160, 0.5, -44), UDim2.new(0, 320, 0, 84), C.panel)
	banner.ZIndex = 40
	banner.Visible = false
	UI.corner(banner, 4)
	local bannerTitle = UI.text(banner, "", UDim2.new(0, 10, 0, 12), UDim2.new(1, -20, 0, 28), { Font = UI.BOLD, TextSize = 20, TextXAlignment = CEN, ZIndex = 41 })
	local bannerSub = UI.text(banner, "", UDim2.new(0, 10, 0, 44), UDim2.new(1, -20, 0, 22), { TextSize = 13, TextXAlignment = CEN, ZIndex = 41 })

	local dots = {}
	for slot = 1, 10 do
		local team = slot <= 5 and 1 or 2
		local pi = slot <= 5 and slot or slot - 5
		local pinfo = info.players[team][pi]
		local dot = UI.frame(mapFrame, UDim2.new(0, 0, 0, 0), UDim2.new(0, 18, 0, 18), sideColor(slot))
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.ZIndex = 22
		UI.corner(dot, 9)
		UI.stroke(dot, team == 1 and Color3.new(1, 1, 1) or Color3.fromRGB(30, 30, 30), team == 1 and 2 or 1)
		local name = UI.text(mapFrame, pinfo.nick, UDim2.new(), UDim2.new(0, 90, 0, 12), { TextSize = 10, Font = UI.BOLD, TextXAlignment = CEN, TextStrokeTransparency = 0.4, ZIndex = 23 })
		name.AnchorPoint = Vector2.new(0.5, 0)
		local bombMark = UI.frame(dot, UDim2.new(1, -4, 0, -4), UDim2.new(0, 7, 0, 7), C.red)
		bombMark.ZIndex = 24
		bombMark.Visible = false
		local bubble = UI.text(mapFrame, "", UDim2.new(), UDim2.new(0, 150, 0, 16), { TextSize = 9, BackgroundTransparency = 0.05, BackgroundColor3 = Color3.fromRGB(250, 250, 250), TextColor3 = Color3.fromRGB(20, 20, 20), TextXAlignment = CEN, ZIndex = 25, Visible = false, AutomaticSize = Enum.AutomaticSize.X })
		bubble.AnchorPoint = Vector2.new(0.5, 1)
		UI.corner(bubble, 3)
		local status = UI.text(mapFrame, "", UDim2.new(), UDim2.new(0, 90, 0, 12), { TextSize = 9, TextColor3 = C.yellow, TextXAlignment = CEN, ZIndex = 23, TextStrokeTransparency = 0.5 })
		status.AnchorPoint = Vector2.new(0.5, 0)
		dots[slot] = { dot = dot, name = name, bomb = bombMark, bubble = bubble, bubbleUntil = 0, status = status, x = 50, y = 50 }
	end
	local bombIcon = UI.frame(mapFrame, UDim2.new(), UDim2.new(0, 10, 0, 10), C.red)
	bombIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	bombIcon.ZIndex = 21
	bombIcon.Visible = false
	UI.stroke(bombIcon, Color3.new(1, 1, 1), 1)

	local zoomBar = UI.frame(root, UDim2.new(1, -168, 0, CARDY - 42), UDim2.new(0, 160, 0, 34), C.panel)
	zoomBar.BackgroundTransparency = 0.1
	zoomBar.ZIndex = 30
	UI.corner(zoomBar, 4)
	UI.button(zoomBar, "−", UDim2.new(0, 4, 0, 4), UDim2.new(0, 30, 0, 26), C.panel2, function()
		setZoom(zoomIdx - 1)
	end, { Font = UI.BOLD, TextSize = 16 })
	UI.button(zoomBar, "+", UDim2.new(0, 38, 0, 4), UDim2.new(0, 30, 0, 26), C.panel2, function()
		setZoom(zoomIdx + 1)
	end, { Font = UI.BOLD, TextSize = 16 })
	local followBtn
	followBtn = UI.button(zoomBar, "Камера: за игрой", UDim2.new(0, 72, 0, 4), UDim2.new(0, 84, 0, 26), C.blue, function()
		follow = not follow
		followBtn.Text = follow and "Камера: за игрой" or "Камера: стоп"
		followBtn.BackgroundColor3 = follow and C.blue or C.panel2
	end, { TextSize = 9, TextWrapped = true })

	---------------------------------------------------------------------
	-- Слева: капитан и лента событий
	---------------------------------------------------------------------
	local leftCol = UI.frame(root, UDim2.new(0, 8, 0, TOP + 8), UDim2.new(0, 330, 0, VIEWH - 60))
	leftCol.ZIndex = 30
	local iglCard = UI.frame(leftCol, UDim2.new(), UDim2.new(1, 0, 0, 62), C.panel)
	iglCard.BackgroundTransparency = 0.08
	UI.corner(iglCard, 4)
	local iglAvatarHolder = UI.frame(iglCard, UDim2.new(0, 6, 0, 6), UDim2.new(0, 50, 0, 50))
	local iglName = UI.text(iglCard, "КАПИТАН", UDim2.new(0, 62, 0, 4), UDim2.new(1, -70, 0, 14), { TextSize = 9, TextColor3 = C.sub })
	local iglText = UI.text(iglCard, "Ждём начала раунда", UDim2.new(0, 62, 0, 18), UDim2.new(1, -70, 0, 40), { TextSize = 12, Font = UI.BOLD, TextWrapped = true, TextTruncate = Enum.TextTruncate.None, TextYAlignment = Enum.TextYAlignment.Top })
	local iglShown = nil
	local function setIgl(slot, text)
		if iglShown ~= slot then
			UI.clear(iglAvatarHolder)
			UI.avatar(iglAvatarHolder, pid(slot), UDim2.new(), 50)
			iglShown = slot
		end
		iglName.Text = "КАПИТАН · " .. nick(slot)
		iglText.Text = text
	end
	local feedList = UI.frame(leftCol, UDim2.new(0, 0, 0, 70), UDim2.new(1, 0, 1, -70))
	feedList.ClipsDescendants = true
	UI.make("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder, Parent = feedList })
	local feedN = 0
	function App.matchEvent(text, color)
		feedN = feedN + 1
		local chip = UI.make("TextLabel", {
			BackgroundColor3 = C.panel,
			BackgroundTransparency = 0.12,
			Size = UDim2.new(1, 0, 0, 20),
			RichText = true,
			Font = UI.FONT,
			TextSize = 11,
			TextColor3 = color or C.text,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = "  " .. text,
			LayoutOrder = -feedN,
			Parent = feedList,
		})
		UI.corner(chip, 3)
		local items = {}
		for _, ch in ipairs(feedList:GetChildren()) do
			if ch:IsA("TextLabel") then
				items[#items + 1] = ch
			end
		end
		if #items > 12 then
			table.sort(items, function(a, b)
				return a.LayoutOrder > b.LayoutOrder
			end)
			items[#items]:Destroy()
		end
		return chip
	end
	App.matchLog = App.matchEvent

	---------------------------------------------------------------------
	-- Справа: шанс, серия, ход карты
	---------------------------------------------------------------------
	local rightCol = UI.frame(root, UDim2.new(0, 1280 - 318, 0, TOP + 8), UDim2.new(0, 310, 0, VIEWH - 60))
	local probCard = UI.frame(rightCol, UDim2.new(), UDim2.new(1, 0, 0, 62), C.panel)
	probCard.BackgroundTransparency = 0.08
	rightCol.ZIndex = 30
	UI.corner(probCard, 4)
	UI.text(probCard, "ШАНС НА КАРТЕ", UDim2.new(0, 10, 0, 4), UDim2.new(0, 160, 0, 14), { TextSize = 9, TextColor3 = C.sub })
	local probLbl = UI.text(probCard, "—", UDim2.new(0, 10, 0, 18), UDim2.new(0, 120, 0, 26), { TextSize = 22, Font = UI.BOLD })
	local _, probFill = UI.bar(probCard, 0.5, C.blue, UDim2.new(0, 10, 0, 48), UDim2.new(1, -20, 0, 6), C.orange)
	UI.text(probCard, info.mapName .. " · карта " .. info.mapIndex .. " из " .. info.bo .. " · серия " .. info.seriesScore[1] .. ":" .. info.seriesScore[2], UDim2.new(0, 130, 0, 18), UDim2.new(1, -140, 0, 26), { TextSize = 10, TextColor3 = C.sub, TextXAlignment = RIGHT, TextWrapped = true })
	local function setProb(p)
		if p then
			probLbl.Text = math.floor(p * 100 + 0.5) .. "%"
			probLbl.TextColor3 = p >= 0.5 and C.green or C.red
			probFill.Size = UDim2.new(math.clamp(p, 0, 1), 0, 1, 0)
		end
	end
	local histCard = UI.frame(rightCol, UDim2.new(0, 0, 0, 70), UDim2.new(1, 0, 0, 132), C.panel)
	histCard.BackgroundTransparency = 0.08
	UI.corner(histCard, 4)
	UI.text(histCard, "ХОД КАРТЫ", UDim2.new(0, 10, 0, 4), UDim2.new(0, 160, 0, 14), { TextSize = 9, TextColor3 = C.sub })
	UI.text(histCard, info.teams[1].short, UDim2.new(0, 10, 0, 24), UDim2.new(0, 40, 0, 16), { TextSize = 10, Font = UI.BOLD })
	UI.text(histCard, info.teams[2].short, UDim2.new(0, 10, 0, 46), UDim2.new(0, 40, 0, 16), { TextSize = 10, Font = UI.BOLD })
	local histRow = UI.frame(histCard, UDim2.new(0, 52, 0, 22), UDim2.new(1, -60, 0, 106))
	local REASON_ICON = { elim = "☠", bomb = "💣", defuse = "✂", time = "⏱" }
	local function renderHistory()
		UI.clear(histRow)
		for i, h in ipairs(history) do
			local x = ((i - 1) % 13) * 18
			local block = math.floor((i - 1) / 13)
			local y = block * 52 + (h.win and 0 or 22)
			local f = UI.frame(histRow, UDim2.new(0, x, 0, y), UDim2.new(0, 16, 0, 18), (h.side == "T") and C.T or C.CT)
			UI.corner(f, 3)
			UI.text(f, REASON_ICON[h.reason] or "", UDim2.new(), UDim2.new(1, 0, 1, 0), { TextSize = 9, TextXAlignment = CEN })
		end
	end
	local tipCard = UI.frame(rightCol, UDim2.new(0, 0, 0, 210), UDim2.new(1, 0, 0, 92), C.panel)
	tipCard.BackgroundTransparency = 0.08
	UI.corner(tipCard, 4)
	UI.text(tipCard, "ПОДСКАЗКИ", UDim2.new(0, 10, 0, 4), UDim2.new(0, 160, 0, 14), { TextSize = 9, TextColor3 = C.sub })
	local tipText = UI.text(tipCard, "", UDim2.new(0, 10, 0, 20), UDim2.new(1, -20, 1, -26), { TextSize = 11, TextColor3 = C.text, TextWrapped = true, TextTruncate = Enum.TextTruncate.None, TextYAlignment = Enum.TextYAlignment.Top })
	local function updateTips(board)
		local lines = {}
		local my = board.teams[1]
		local money = 0
		for _, r in ipairs(my.players) do
			money = money + r.money
		end
		if money < 10000 then
			lines[#lines + 1] = "• Денег мало (" .. Util.money(money) .. ") — подумайте об эко или форс-бае."
		end
		local losing = (my.lossStreak or 0) >= 3
		if losing and (my.timeouts or 0) > 0 then
			lines[#lines + 1] = "• Серия поражений — самое время взять тайм-аут и обратиться к команде."
		end
		local low = nil
		for _, r in ipairs(my.players) do
			if r.mood and r.mood < 40 then
				low = r.nick
			end
		end
		if low then
			lines[#lines + 1] = "• У " .. low .. " упало настроение — поддержите команду на тайм-ауте."
		end
		local best, br = nil, -1
		for _, r in ipairs(board.teams[2].players) do
			if (r.rating or 0) > br then
				best, br = r.nick, r.rating or 0
			end
		end
		if best and br >= 1.3 then
			lines[#lines + 1] = "• " .. best .. " у соперника в ударе (" .. string.format("%.2f", br) .. ") — избегайте его позиции."
		end
		if #lines == 0 then
			lines[1] = "• Всё идёт по плану. «Установка» задаёт закупку и стратегию на один раунд."
		end
		tipText.Text = table.concat(lines, "\n")
	end

	---------------------------------------------------------------------
	-- Снизу: карточки игроков и экономика
	---------------------------------------------------------------------
	local cards = {}
	local CW = 106
	local function makeCard(slot, x)
		local card = UI.frame(root, UDim2.new(0, x, 0, CARDY), UDim2.new(0, CW, 0, 720 - CARDY - 4), sideColor(slot))
		UI.corner(card, 4)
		local moodDot = UI.frame(card, UDim2.new(0, 6, 0, 6), UDim2.new(0, 10, 0, 10), C.yellow)
		UI.corner(moodDot, 5)
		local avHolder = UI.frame(card, UDim2.new(0, 34, 0, 4), UDim2.new(0, 38, 0, 38))
		UI.avatar(avHolder, pid(slot), UDim2.new(), 38)
		local hpTxt = UI.text(card, "100", UDim2.new(1, -36, 0, 4), UDim2.new(0, 32, 0, 16), { Font = UI.BOLD, TextSize = 13, TextXAlignment = RIGHT })
		local gear = UI.text(card, "", UDim2.new(0, 4, 0, 22), UDim2.new(0, 30, 0, 16), { TextSize = 10 })
		local util = UI.text(card, "", UDim2.new(1, -30, 0, 22), UDim2.new(0, 26, 0, 16), { TextSize = 10, TextXAlignment = RIGHT })
		local weapon = UI.text(card, "Пистолет", UDim2.new(0, 4, 0, 44), UDim2.new(1, -8, 0, 14), { TextSize = 10, TextXAlignment = CEN, TextColor3 = Color3.fromRGB(235, 238, 242) })
		local base = UI.frame(card, UDim2.new(0, 0, 0, 60), UDim2.new(1, 0, 1, -60), Color3.fromRGB(28, 34, 44))
		base.BackgroundTransparency = 0.25
		local nickLbl = UI.text(base, nick(slot), UDim2.new(0, 4, 0, 2), UDim2.new(1, -8, 0, 16), { Font = UI.BOLD, TextSize = 12, TextXAlignment = CEN })
		local money = UI.text(base, "$800", UDim2.new(0, 4, 0, 18), UDim2.new(1, -8, 0, 14), { Font = UI.BOLD, TextSize = 11, TextXAlignment = CEN, TextColor3 = C.green })
		local kd = UI.text(base, "0 / 0 / 0", UDim2.new(0, 4, 0, 34), UDim2.new(1, -8, 0, 14), { TextSize = 10, TextXAlignment = CEN, TextColor3 = C.sub })
		local _, hpFill = UI.bar(card, 1, C.green, UDim2.new(0, 4, 0, 40), UDim2.new(0, 28, 0, 4))
		cards[slot] = { card = card, hpTxt = hpTxt, hpFill = hpFill, weapon = weapon, money = money, kd = kd, gear = gear, util = util, nick = nickLbl, moodDot = moodDot }
	end
	for pi = 1, 5 do
		makeCard(pi, 2 + (pi - 1) * (CW + 2))
		makeCard(5 + pi, 1280 - 2 - (6 - pi) * (CW + 2) + 2)
	end
	local ecoX = 2 + 5 * (CW + 2)
	local ecoW = math.floor((1280 - 2 * ecoX) / 2) - 2
	local eco = {}
	for team = 1, 2 do
		local f = UI.frame(root, UDim2.new(0, ecoX + (team - 1) * (ecoW + 4), 0, CARDY), UDim2.new(0, ecoW, 0, 720 - CARDY - 4), C.panel2)
		UI.corner(f, 4)
		local rows = {}
		for i, l in ipairs({ "БОНУС ЗА ПОРАЖЕНИЕ", "ДЕНЬГИ КОМАНДЫ", "СНАРЯЖЕНИЕ" }) do
			local y = 4 + (i - 1) * 40
			UI.text(f, l, UDim2.new(0, 4, 0, y), UDim2.new(1, -8, 0, 12), { TextSize = 8, TextColor3 = C.sub, TextXAlignment = CEN })
			rows[i] = UI.text(f, "$0", UDim2.new(0, 4, 0, y + 13), UDim2.new(1, -8, 0, 18), { TextSize = 13, Font = UI.BOLD, TextXAlignment = CEN })
		end
		eco[team] = { frame = f, rows = rows }
	end

	---------------------------------------------------------------------
	-- Эффекты на карте
	---------------------------------------------------------------------
	local function tracer(x1, y1, x2, y2, color)
		local dx, dy = (x2 - x1) * S, (y2 - y1) * S
		local len = math.sqrt(dx * dx + dy * dy)
		local line = UI.frame(fx, UDim2.new((x1 + x2) / 200, 0, (y1 + y2) / 200, 0), UDim2.new(0, len, 0, 2), color or C.yellow)
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.Rotation = math.deg(math.atan2(dy, dx))
		line.ZIndex = 19
		line.BackgroundTransparency = 0.2
		task.delay(0.35, function()
			line:Destroy()
		end)
	end
	local function bloodMark(x, y, slot)
		local b = UI.frame(marks, UDim2.new(x / 100, 0, y / 100, 0), UDim2.new(0, 18, 0, 13), Color3.fromRGB(130, 18, 18))
		b.AnchorPoint = Vector2.new(0.5, 0.5)
		b.BackgroundTransparency = 0.25
		b.ZIndex = 17
		UI.corner(b, 6)
		local b2 = UI.frame(marks, UDim2.new(x / 100, 6, y / 100, -4), UDim2.new(0, 6, 0, 6), Color3.fromRGB(150, 24, 24))
		b2.ZIndex = 17
		UI.corner(b2, 3)
		local body = UI.frame(marks, UDim2.new(x / 100, 0, y / 100, 0), UDim2.new(0, 12, 0, 12), sideColor(slot):Lerp(Color3.fromRGB(60, 60, 60), 0.55))
		body.AnchorPoint = Vector2.new(0.5, 0.5)
		body.ZIndex = 18
		UI.corner(body, 5)
		UI.text(marks, "✕", UDim2.new(x / 100, -5, y / 100, -6), UDim2.new(0, 10, 0, 12), { TextSize = 9, Font = UI.BOLD, TextColor3 = Color3.fromRGB(230, 230, 230), TextXAlignment = CEN, ZIndex = 19 })
	end
	local function smoke(x, y)
		for i = 1, 3 do
			local s = math.floor((5.5 + i) * S)
			local c = UI.frame(marks, UDim2.new(x / 100, (i - 2) * 8, y / 100, ((i % 2) * 2 - 1) * 5), UDim2.new(0, s, 0, s), Color3.fromRGB(196, 200, 206))
			c.AnchorPoint = Vector2.new(0.5, 0.5)
			c.BackgroundTransparency = 0.25 + i * 0.12
			c.ZIndex = 20
			UI.corner(c, s / 2)
		end
	end

	---------------------------------------------------------------------
	-- Обновление UI
	---------------------------------------------------------------------
	local function updateScore()
		leftScore.Text = tostring(score[1])
		rightScore.Text = tostring(score[2])
		leftName.TextColor3 = sides[1] == "T" and C.T or C.CT
		rightName.TextColor3 = sides[2] == "T" and C.T or C.CT
	end

	local function updateCard(slot)
		local c = cards[slot]
		local h = hp[slot] or 100
		c.hpTxt.Text = tostring(math.max(0, h))
		c.hpFill.Size = UDim2.new(math.clamp(h / 100, 0, 1), 0, 1, 0)
		c.hpFill.BackgroundColor3 = h > 60 and C.green or (h > 25 and C.yellow or C.red)
		c.card.BackgroundColor3 = dead[slot] and Color3.fromRGB(70, 74, 82) or sideColor(slot)
		c.nick.TextColor3 = dead[slot] and C.dim or C.text
	end

	local function applyBoard(board)
		lastBoard = board
		setProb(board.winProb)
		for team = 1, 2 do
			local total = 0
			for pi, r in ipairs(board.teams[team].players) do
				local slot = (team - 1) * 5 + pi
				local c = cards[slot]
				c.money.Text = Util.money(r.money)
				c.kd.Text = r.k .. " / " .. r.a .. " / " .. r.d
				if r.mood then
					local key = moodKey(r.mood)
					c.moodDot.BackgroundColor3 = MOOD_COLOR[key]
				end
				total = total + r.money
			end
			local streak = board.teams[team].lossStreak or 0
			local lb = streak > 0 and math.min(1400 + 500 * (streak - 1), 3400) or 1400
			eco[team].rows[1].Text = Util.money(lb)
			eco[team].rows[2].Text = Util.money(total)
			eco[team].frame.BackgroundColor3 = (board.teams[team].side == "T" and C.T or C.CT):Lerp(C.panel2, 0.6)
		end
		updateTips(board)
	end

	local function placeDot(slot, x, y)
		local d = dots[slot]
		d.x, d.y = x, y
		d.dot.Position = UDim2.new(x / 100, 0, y / 100, 0)
		d.name.Position = UDim2.new(x / 100, 0, y / 100, 10)
		d.status.Position = UDim2.new(x / 100, 0, y / 100, 22)
		d.bubble.Position = UDim2.new(x / 100, 0, y / 100, -11)
	end

	local bannerScale = UI.make("UIScale", { Parent = banner })
	local function showBanner(title, sub, color)
		banner.Visible = true
		bannerScale.Scale = 0.7
		UI.tween(bannerScale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
		banner.BackgroundColor3 = color or C.panel
		bannerTitle.Text = title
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
		UI.clear(marks)
		sides = { res.header.sides[1], res.header.sides[2] }
		carrier = res.header.carrier
		local equip = { 0, 0 }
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
			c.gear.Text = (b.armor == 2 and "🛡+" or (b.armor == 1 and "🛡" or "")) .. (b.kit and " ✚" or "")
			c.util.Text = (b.util or 0) > 0 and "💨" or ""
			local team = slot <= 5 and 1 or 2
			equip[team] = equip[team] + (WEAPON_COST[b.weapon] or 0) + (b.armor == 2 and 1000 or (b.armor == 1 and 650 or 0)) + (b.kit and 400 or 0) + ((b.util or 0) > 0 and 500 or 0)
			updateCard(slot)
		end
		eco[1].rows[3].Text = Util.money(equip[1])
		eco[2].rows[3].Text = Util.money(equip[2])
		bombIcon.Visible = false
		midLbl.Text = "РАУНД " .. res.round
		updateScore()
		local f = res.frames[1]
		for slot = 1, 10 do
			placeDot(slot, f[(slot - 1) * 2 + 1], f[(slot - 1) * 2 + 2])
		end
		local buyNames = { pistol = "пистолетный", eco = "эко", force = "форс-бай", full = "полная закупка" }
		App.matchEvent("<b>Раунд " .. res.round .. "</b> · " .. info.teams[1].short .. ": " .. (buyNames[res.header.buyType[1]] or "") .. ", " .. info.teams[2].short .. ": " .. (buyNames[res.header.buyType[2]] or ""), C.sub)
		if res.oppTimeout then
			App.matchEvent("⏳ " .. info.teams[2].name .. " взяли тайм-аут", C.yellow)
		end
		if res.round == 13 then
			showBanner("СМЕНА СТОРОН", "Вторая половина", C.panel)
			task.delay(1.2, function()
				if cur == res and not roundOver then
					banner.Visible = false
				end
			end)
		end
	end

	local function processEvent(e)
		if e.type == "kill" then
			local k, v = e.killer, e.victim
			dead[v] = true
			hp[v] = 0
			hp[k] = e.khp
			local kd, vd = dots[k], dots[v]
			tracer(kd.x, kd.y, vd.x, vd.y, sideColor(k))
			bloodMark(vd.x, vd.y, v)
			vd.dot.Visible = false
			vd.name.Visible = false
			vd.bubble.Visible = false
			vd.status.Text = ""
			updateCard(k)
			updateCard(v)
			App.matchEvent(string.format('<font color="#%s"><b>%s</b></font>  ➜ %s%s ➜  <font color="#%s"><b>%s</b></font>', sideColor(k):ToHex(), nick(k), WEAPON_SHORT[e.weapon] or e.weapon, e.hs and " ⊕" or "", sideColor(v):ToHex(), nick(v)), C.text)
			local a1, a2 = 0, 0
			for s = 1, 10 do
				if not dead[s] then
					if s <= 5 then
						a1 = a1 + 1
					else
						a2 = a2 + 1
					end
				end
			end
			if (a1 == 1 and a2 >= 2) or (a2 == 1 and a1 >= 2) then
				App.matchHighlight("Клатч 1 на " .. math.max(a1, a2))
			end
		elseif e.type == "call" then
			local d = dots[e.slot]
			d.bubble.Text = " " .. e.text .. " "
			d.bubble.Visible = showBubbles and not dead[e.slot]
			d.bubbleUntil = pt + 6
			if e.slot <= 5 then
				setIgl(e.slot, e.text)
			end
		elseif e.type == "smoke" then
			smoke(e.x, e.y)
		elseif e.type == "plant" then
			bomb = { x = e.x, y = e.y, plantedAt = e.t }
			carrier = nil
			for slot = 1, 10 do
				dots[slot].bomb.Visible = false
				dots[slot].status.Text = ""
			end
			bombIcon.Visible = true
			bombIcon.Position = UDim2.new(e.x / 100, 0, e.y / 100, 0)
			App.matchEvent("💣 Бомба заложена на плент " .. e.site, C.red)
			App.matchHighlight("Бомба заложена")
		elseif e.type == "planting" then
			dots[e.slot].status.Text = "закладывает..."
		elseif e.type == "defusing" then
			dots[e.slot].status.Text = e.kit and "разминирует (кит)" or "разминирует..."
		elseif e.type == "defuse" then
			bombIcon.Visible = false
			App.matchEvent("✂ " .. nick(e.slot) .. " обезвредил бомбу", C.CT)
		elseif e.type == "explode" then
			if bomb then
				local boom = UI.frame(fx, UDim2.new(bomb.x / 100, 0, bomb.y / 100, 0), UDim2.new(0, math.floor(S * 14), 0, math.floor(S * 14)), C.orange)
				boom.AnchorPoint = Vector2.new(0.5, 0.5)
				boom.BackgroundTransparency = 0.3
				UI.corner(boom, math.floor(S * 7))
				task.delay(0.6, function()
					boom:Destroy()
				end)
			end
			bombIcon.Visible = false
			App.matchEvent("💥 Бомба взорвалась", C.T)
		elseif e.type == "drop" then
			carrier = nil
			for slot = 1, 10 do
				dots[slot].bomb.Visible = false
			end
			bombIcon.Visible = true
			bombIcon.Position = UDim2.new(e.x / 100, 0, e.y / 100, 0)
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
		history[#history + 1] = { win = userWon, side = res.winnerSide, reason = res.reason }
		renderHistory()
		local winTeam = info.teams[res.winner]
		local mvpTxt = res.mvp and (" · MVP: " .. nick(res.mvp)) or ""
		showBanner(userWon and "РАУНД ВЫИГРАН" or "РАУНД ПРОИГРАН", (REASON[res.reason] or "") .. mvpTxt, res.winnerSide == "T" and C.T or C.CT)
		App.matchEvent("<b>Раунд " .. res.round .. "</b> — победа: " .. winTeam.name, userWon and C.green or C.red)
		if highlight and highlight.auto then
			speed = highlight.saved
			renderSpeed()
		end
		if highlight and highlight.panel then
			highlight.panel:Destroy()
		end
		highlight = nil
		if res.round == Config.ROUNDS_HALF and not res.finished then
			task.delay(0.8, function()
				if alive then
					App.matchTalk("Перерыв между половинами", true)
				end
			end)
		end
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
		while (paused or blocked()) and alive do
			task.wait(0.1)
		end
		if not alive then
			return
		end
		requesting = true
		local useCalls = calls
		if nextCall then
			useCalls = {
				t = nextCall.strat ~= "auto" and sides[1] == "T" and nextCall.strat or calls.t,
				ct = nextCall.strat ~= "auto" and sides[1] == "CT" and nextCall.strat or calls.ct,
				buy = nextCall.buy ~= "auto" and nextCall.buy or calls.buy,
			}
			nextCall = nil
		end
		local res = App.call("round", { calls = useCalls })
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
		UI.text(box, info.teams[1].name .. "  " .. board.score[1] .. " : " .. board.score[2] .. "  " .. info.teams[2].name, UDim2.new(), UDim2.new(1, 0, 0, 34), { Font = UI.BOLD, TextSize = 22, TextXAlignment = CEN, TextColor3 = userWon and C.green or C.red })
		for team = 1, 2 do
			local x = (team - 1) * 368
			UI.text(box, info.teams[team].name, UDim2.new(0, x, 0, 44), UDim2.new(0, 360, 0, 20), { Font = UI.BOLD, TextColor3 = C.sub })
			UI.text(box, "У / С / П     ADR   РЕЙТ.", UDim2.new(0, x + 150, 0, 44), UDim2.new(0, 210, 0, 20), { TextSize = 11, TextColor3 = C.dim })
			local rows = {}
			for _, r in ipairs(board.teams[team].players) do
				rows[#rows + 1] = r
			end
			table.sort(rows, function(a, b)
				return (a.rating or 0) > (b.rating or 0)
			end)
			for i, r in ipairs(rows) do
				local y = 66 + (i - 1) * 30
				UI.text(box, r.nick, UDim2.new(0, x, 0, y), UDim2.new(0, 145, 0, 26), { TextSize = 13 })
				UI.text(box, r.k .. " / " .. r.d .. " / " .. r.a, UDim2.new(0, x + 150, 0, y), UDim2.new(0, 90, 0, 26), { TextSize = 13, Font = UI.BOLD })
				UI.text(box, tostring(r.adr), UDim2.new(0, x + 244, 0, y), UDim2.new(0, 44, 0, 26), { TextSize = 13 })
				UI.text(box, string.format("%.2f", r.rating or 0), UDim2.new(0, x + 292, 0, y), UDim2.new(0, 56, 0, 26), { TextSize = 13, Font = UI.BOLD, TextColor3 = (r.rating or 0) >= 1 and C.green or C.text })
			end
		end
		local phase = res.phase
		local ss = res.seriesScore or { 0, 0 }
		UI.text(box, "Счёт серии: " .. ss[1] .. " : " .. ss[2], UDim2.new(0, 0, 0, 230), UDim2.new(1, 0, 0, 24), { TextXAlignment = CEN, Font = UI.BOLD })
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
	-- Замедление на ключевых моментах
	---------------------------------------------------------------------
	function App.matchHighlight(text)
		if not highlights or highlight or speed <= 2 or paused then
			return
		end
		highlight = { saved = speed, auto = true }
		speed = 1
		renderSpeed()
		local p = UI.frame(mapView, UDim2.new(0.5, -114, 0, 10), UDim2.new(0, 228, 0, 68), C.panel)
		p.ZIndex = 40
		UI.corner(p, 4)
		UI.stroke(p, C.line)
		UI.text(p, "ЗАМЕДЛЕНИЕ: МОМЕНТ МАТЧА", UDim2.new(0, 8, 0, 4), UDim2.new(1, -16, 0, 12), { TextSize = 9, TextColor3 = C.sub, ZIndex = 41 })
		UI.text(p, text, UDim2.new(0, 8, 0, 16), UDim2.new(1, -16, 0, 18), { TextSize = 13, Font = UI.BOLD, ZIndex = 41 })
		local b1 = UI.button(p, "Вернуть скорость", UDim2.new(0, 8, 0, 38), UDim2.new(0.5, -12, 0, 24), C.panel2, function()
			if highlight then
				speed = highlight.saved
				highlight.auto = false
				renderSpeed()
			end
			p:Destroy()
		end, { TextSize = 10 })
		local b2 = UI.button(p, "Смотреть", UDim2.new(0.5, 4, 0, 38), UDim2.new(0.5, -12, 0, 24), C.blue, function()
			if highlight then
				highlight.auto = true
			end
			p:Destroy()
		end, { TextSize = 10 })
		b1.ZIndex, b2.ZIndex = 42, 42
		highlight.panel = p
	end

	---------------------------------------------------------------------
	-- Напутствие и установка на раунд
	---------------------------------------------------------------------
	local REACT_COLOR = { fired = C.green, focused = Color3.fromRGB(120, 190, 80), neutral = C.sub, deflated = C.orange, upset = C.red }
	function App.matchTalk(title, withCall, callOnly)
		if mapDone then
			return
		end
		local pd = nil
		if not callOnly then
			local r = App.call("pepTalk", nil, true)
			pd = r and r.data
			if pd and not pd.available and not withCall then
				return
			end
		end
		local h = callOnly and 240 or (withCall and 560 or 430)
		local box, close, frame = UI.modal(title, 780, h)
		blockers[#blockers + 1] = frame
		local y0 = 0
		if pd then
			UI.text(box, "НАПУТСТВИЕ" .. (pd.available and "" or " (уже было)"), UDim2.new(0, 0, 0, 0), UDim2.new(0, 360, 0, 16), { TextSize = 11, Font = UI.BOLD, TextColor3 = C.yellow })
			UI.text(box, pd.situation, UDim2.new(0, 0, 0, 16), UDim2.new(0, 360, 0, 16), { TextSize = 11, TextColor3 = C.sub })
			local optBtns = {}
			local playersFrame = UI.frame(box, UDim2.new(0, 384, 0, 0), UDim2.new(0, 364, 0, 300))
			local function renderPlayers(data)
				UI.clear(playersFrame)
				UI.text(playersFrame, "ИГРОК", UDim2.new(0, 0, 0, 0), UDim2.new(0, 120, 0, 14), { TextSize = 9, TextColor3 = C.sub })
				UI.text(playersFrame, "НАСТРОЕНИЕ", UDim2.new(0, 130, 0, 0), UDim2.new(0, 110, 0, 14), { TextSize = 9, TextColor3 = C.sub })
				UI.text(playersFrame, "РЕАКЦИЯ", UDim2.new(0, 250, 0, 0), UDim2.new(0, 110, 0, 14), { TextSize = 9, TextColor3 = C.sub })
				for i, p in ipairs(data.players) do
					local y = 20 + (i - 1) * 34
					local row = UI.frame(playersFrame, UDim2.new(0, 0, 0, y), UDim2.new(1, 0, 0, 30), i % 2 == 0 and C.row or C.panel2)
					UI.corner(row, 3)
					UI.text(row, p.nick, UDim2.new(0, 8, 0, 0), UDim2.new(0, 120, 1, 0), { TextSize = 12, Font = UI.BOLD })
					local dot = UI.frame(row, UDim2.new(0, 130, 0, 10), UDim2.new(0, 10, 0, 10), MOOD_COLOR[p.moodKey] or C.yellow)
					UI.corner(dot, 5)
					UI.text(row, p.moodLabel, UDim2.new(0, 146, 0, 0), UDim2.new(0, 100, 1, 0), { TextSize = 12 })
					local re = p.reaction
					UI.text(row, re and (re.text .. (re.delta ~= 0 and (" (" .. (re.delta > 0 and "+" or "") .. re.delta .. ")") or "")) or "—", UDim2.new(0, 250, 0, 0), UDim2.new(0, 110, 1, 0), { TextSize = 11, Font = UI.BOLD, TextColor3 = re and REACT_COLOR[re.id] or C.dim })
				end
			end
			renderPlayers(pd)
			for i, o in ipairs(pd.options) do
				local b
				b = UI.button(box, o.text, UDim2.new(0, 0, 0, 38 + (i - 1) * 50), UDim2.new(0, 370, 0, 44), C.panel2, function()
					local r = App.call("pepTalk", { option = o.id })
					if r and r.ok then
						b.BackgroundColor3 = C.blue
						for _, ob in ipairs(optBtns) do
							UI.setEnabled(ob, false)
						end
						b.BackgroundColor3 = C.blue
						renderPlayers(r.data)
					elseif r then
						UI.toast(r.err or "Нельзя", C.red)
					end
				end, { TextSize = 12, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left })
				UI.pad(b, 10)
				optBtns[#optBtns + 1] = b
				if not pd.available then
					UI.setEnabled(b, false)
				end
			end
			y0 = 300
		end
		if withCall then
			local userSide = sides[1]
			local buyOpts = { { "auto", "Без указаний" }, { "full", "Полная закупка" }, { "force", "Форс-бай" }, { "eco", "Эко" } }
			local stratOpts = userSide == "T" and { { "auto", "Без указаний" }, { "rushA", "Раш A" }, { "rushB", "Раш B" }, { "execA", "Выход на A" }, { "execB", "Выход на B" } } or { { "auto", "Без указаний" }, { "stackA", "Стак A" }, { "stackB", "Стак B" }, { "push", "Пуш" }, { "retake", "Ретейк" } }
			local sel = { buy = nextCall and nextCall.buy or "auto", strat = nextCall and nextCall.strat or "auto" }
			UI.text(box, "УСТАНОВКА НА СЛЕДУЮЩИЙ РАУНД (" .. (userSide == "T" and "атака" or "защита") .. ")", UDim2.new(0, 0, 0, y0 + 4), UDim2.new(1, 0, 0, 16), { TextSize = 11, Font = UI.BOLD, TextColor3 = C.yellow })
			local groups = {}
			local function row(label, list, key, y)
				UI.text(box, label, UDim2.new(0, 0, 0, y), UDim2.new(0, 100, 0, 14), { TextSize = 9, TextColor3 = C.sub })
				groups[key] = {}
				local w = math.floor((748 - (#list - 1) * 6) / #list)
				for i, o in ipairs(list) do
					local b = UI.button(box, o[2], UDim2.new(0, (i - 1) * (w + 6), 0, y + 16), UDim2.new(0, w, 0, 30), sel[key] == o[1] and C.blue or C.panel2, function()
						sel[key] = o[1]
						for id, gb in pairs(groups[key]) do
							gb.BackgroundColor3 = id == o[1] and C.blue or C.panel2
						end
					end, { TextSize = 12 })
					groups[key][o[1]] = b
				end
			end
			row("ЗАКУПКА", buyOpts, "buy", y0 + 26)
			row("СТРАТЕГИЯ", stratOpts, "strat", y0 + 80)
			UI.button(box, "В БОЙ", UDim2.new(1, -180, 1, -36), UDim2.new(0, 180, 0, 34), C.green, function()
				if sel.buy ~= "auto" or sel.strat ~= "auto" then
					nextCall = { buy = sel.buy, strat = sel.strat }
					App.matchLog("Установка на раунд: " .. sel.buy .. " / " .. sel.strat, C.yellow)
				else
					nextCall = nil
				end
				close()
			end, { Font = UI.BOLD, TextSize = 14 })
		else
			UI.button(box, "В БОЙ", UDim2.new(1, -180, 1, -36), UDim2.new(0, 180, 0, 34), C.green, close, { Font = UI.BOLD, TextSize = 14 })
		end
	end

	---------------------------------------------------------------------
	-- Обзор карты
	---------------------------------------------------------------------
	local REASON_ICON = { elim = "☠", bomb = "💣", defuse = "✂", time = "⏱" }
	function App.matchOverview()
		local o = App.call("matchOverview")
		if not o then
			return
		end
		local box, close, frame = UI.modal("Обзор карты", 1180, 600)
		blockers[#blockers + 1] = frame
		local CEN = Enum.TextXAlignment.Center
		local RIGHT = Enum.TextXAlignment.Right
		-- статистика команд
		local sp = UI.frame(box, UDim2.new(0, 0, 0, 0), UDim2.new(0, 330, 0, 230), C.bg2)
		UI.corner(sp, 4)
		UI.teamBadge(sp, o.refs[1], UDim2.new(0, 120, 0, 8), 24)
		UI.teamBadge(sp, o.refs[2], UDim2.new(1, -34, 0, 8), 24)
		local stats = {
			{ "Рейтинг команды", o.teams[1].rating, o.teams[2].rating, true },
			{ "Первые убийства", o.teams[1].fk, o.teams[2].fk },
			{ "Выигранные клатчи", o.teams[1].clutches, o.teams[2].clutches },
			{ "Сейвы", o.teams[1].saves, o.teams[2].saves },
			{ "Полные закупки", o.teams[1].fullBuys, o.teams[2].fullBuys },
		}
		for i, s in ipairs(stats) do
			local y = 44 + (i - 1) * 36
			UI.text(sp, UI.upper(s[1]), UDim2.new(0, 10, 0, y), UDim2.new(0, 110, 0, 24), { TextSize = 9, TextColor3 = C.sub, TextWrapped = true, TextTruncate = Enum.TextTruncate.None })
			local a = s[4] and string.format("%.2f", s[2]) or tostring(s[2])
			local b = s[4] and string.format("%.2f", s[3]) or tostring(s[3])
			UI.text(sp, a, UDim2.new(0, 116, 0, y), UDim2.new(0, 36, 0, 24), { TextSize = 12, Font = UI.BOLD })
			local tot = s[2] + s[3]
			local frac = tot > 0 and s[2] / tot or 0.5
			UI.bar(sp, frac, C.blue, UDim2.new(0, 154, 0, y + 8), UDim2.new(0, 126, 0, 8), C.orange:Lerp(C.bg2, 0.3))
			UI.text(sp, b, UDim2.new(1, -46, 0, y), UDim2.new(0, 36, 0, 24), { TextSize = 12, Font = UI.BOLD, TextXAlignment = RIGHT })
		end
		-- карты серии
		local mp = UI.frame(box, UDim2.new(0, 0, 0, 240), UDim2.new(0, 330, 0, 262), C.bg2)
		UI.corner(mp, 4)
		UI.text(mp, "КАРТЫ СЕРИИ", UDim2.new(0, 10, 0, 6), UDim2.new(1, -20, 0, 14), { TextSize = 10, Font = UI.BOLD, TextColor3 = C.yellow })
		UI.text(mp, "КОМФОРТ ВЫ / СОПЕРНИК", UDim2.new(0, 120, 0, 24), UDim2.new(0, 200, 0, 12), { TextSize = 9, TextColor3 = C.sub, TextXAlignment = RIGHT })
		for i, sm in ipairs(o.series) do
			local y = 42 + (i - 1) * 44
			local row = UI.frame(mp, UDim2.new(0, 8, 0, y), UDim2.new(1, -16, 0, 40), sm.current and C.blue:Lerp(C.panel2, 0.5) or C.panel2)
			UI.corner(row, 3)
			UI.text(row, sm.name, UDim2.new(0, 8, 0, 2), UDim2.new(0, 150, 0, 18), { TextSize = 13, Font = UI.BOLD })
			UI.text(row, sm.user and (sm.user .. " : " .. sm.opp) or (sm.current and "идёт" or "впереди"), UDim2.new(0, 8, 0, 20), UDim2.new(0, 150, 0, 16), { TextSize = 11, TextColor3 = sm.user and (sm.user > sm.opp and C.green or C.red) or C.sub })
			UI.text(row, sm.comfort .. "% / " .. sm.oppComfort .. "%", UDim2.new(1, -130, 0, 0), UDim2.new(0, 120, 1, 0), { TextSize = 12, TextXAlignment = RIGHT })
		end
		-- центр
		local cp = UI.frame(box, UDim2.new(0, 342, 0, 0), UDim2.new(1, -342, 1, 0), C.bg2)
		UI.corner(cp, 4)
		UI.text(cp, o.tour.name .. " · " .. o.tour.stage, UDim2.new(0, 0, 0, 6), UDim2.new(1, 0, 0, 20), { TextSize = 14, Font = UI.BOLD, TextXAlignment = CEN })
		UI.text(cp, o.tour.dates .. " · " .. Util.money(o.tour.prize or 0) .. " · команд: " .. o.tour.teams .. " · " .. (o.tour.online and "Онлайн" or "LAN") .. " · зрителей: " .. o.viewers, UDim2.new(0, 0, 0, 26), UDim2.new(1, 0, 0, 16), { TextSize = 11, TextColor3 = C.sub, TextXAlignment = CEN })
		UI.text(cp, UI.upper(o.mapName) .. " · КАРТА " .. o.mapIndex .. " · " .. UI.upper(o.half), UDim2.new(0, 0, 0, 50), UDim2.new(1, 0, 0, 16), { TextSize = 11, Font = UI.BOLD, TextXAlignment = CEN })
		local p1 = o.winProb
		UI.text(cp, "#" .. tostring(o.refs[1].rank or "—") .. " " .. o.names[1], UDim2.new(0, 10, 0, 72), UDim2.new(0.5, -110, 0, 26), { TextSize = 14, Font = UI.BOLD, TextXAlignment = RIGHT })
		UI.text(cp, math.floor(p1 * 100 + 0.5) .. "%", UDim2.new(0.5, -96, 0, 72), UDim2.new(0, 44, 0, 26), { TextSize = 12, TextColor3 = p1 >= 0.5 and C.green or C.red, TextXAlignment = CEN })
		UI.text(cp, o.score[1] .. " : " .. o.score[2], UDim2.new(0.5, -50, 0, 70), UDim2.new(0, 100, 0, 30), { TextSize = 22, Font = UI.BOLD, TextXAlignment = CEN })
		UI.text(cp, math.floor((1 - p1) * 100 + 0.5) .. "%", UDim2.new(0.5, 52, 0, 72), UDim2.new(0, 44, 0, 26), { TextSize = 12, TextColor3 = p1 < 0.5 and C.green or C.red, TextXAlignment = CEN })
		UI.text(cp, o.names[2] .. " #" .. tostring(o.refs[2].rank or "—"), UDim2.new(0.5, 100, 0, 72), UDim2.new(0.5, -110, 0, 26), { TextSize = 14, Font = UI.BOLD })
		-- ход карты
		UI.text(cp, "ХОД КАРТЫ", UDim2.new(0, 14, 0, 108), UDim2.new(0, 100, 0, 14), { TextSize = 9, TextColor3 = C.sub })
		for i, r in ipairs(o.timeline) do
			local x = 14 + ((i - 1) % 30) * 26
			local yy = 126 + (r.w == 1 and 0 or 26) + math.floor((i - 1) / 30) * 54
			local chip = UI.frame(cp, UDim2.new(0, x, 0, yy), UDim2.new(0, 24, 0, 22), r.w == 1 and C.blue or C.orange)
			UI.corner(chip, 3)
			UI.text(chip, REASON_ICON[r.reason] or "•", UDim2.new(), UDim2.new(1, 0, 1, 0), { TextSize = 11, TextXAlignment = CEN })
		end
		if #o.timeline == 0 then
			UI.text(cp, "Раунды ещё не сыграны", UDim2.new(0, 14, 0, 130), UDim2.new(0, 300, 0, 16), { TextSize = 11, TextColor3 = C.dim })
		end
		-- таблицы
		local heads = { { "ИГРОК", 14, 150 }, { "У", 170, 40 }, { "П", 214, 40 }, { "С", 258, 40 }, { "ADR", 302, 50 }, { "РЕЙТ.", 356, 50 }, { "НАСТРОЕНИЕ", 410, 120 } }
		for ti = 1, 2 do
			local y = 236 + (ti - 1) * 152
			for _, hd in ipairs(heads) do
				UI.text(cp, hd[1], UDim2.new(0, hd[2], 0, y), UDim2.new(0, hd[3], 0, 14), { TextSize = 9, TextColor3 = C.sub })
			end
			for i, p in ipairs(o.teams[ti].players) do
				local yy = y + 16 + (i - 1) * 26
				local row = UI.frame(cp, UDim2.new(0, 8, 0, yy), UDim2.new(1, -16, 0, 24), i % 2 == 0 and C.row or C.panel2)
				UI.corner(row, 3)
				local vals = { p.nick, p.k, p.a, p.d, p.adr, string.format("%.2f", p.rating) }
				for j, hd in ipairs(heads) do
					if j <= 6 then
						UI.text(row, tostring(vals[j]), UDim2.new(0, hd[2] - 8, 0, 0), UDim2.new(0, hd[3], 1, 0), { TextSize = 12, Font = j == 1 and UI.BOLD or UI.FONT, TextColor3 = j == 6 and (p.rating >= 1 and C.green or C.text) or C.text })
					end
				end
				local dot = UI.frame(row, UDim2.new(0, 402, 0, 7), UDim2.new(0, 10, 0, 10), MOOD_COLOR[p.moodKey] or C.yellow)
				UI.corner(dot, 5)
				UI.text(row, p.moodLabel, UDim2.new(0, 418, 0, 0), UDim2.new(0, 100, 1, 0), { TextSize = 12 })
			end
		end
		UI.button(box, "Закрыть", UDim2.new(0, 0, 1, -34), UDim2.new(0, 330, 0, 32), C.blue, close, { Font = UI.BOLD })
	end

	---------------------------------------------------------------------
	-- Цикл воспроизведения
	---------------------------------------------------------------------
	conn = RunService.RenderStepped:Connect(function(dt)
		if not top.Parent then
			alive = false
			conn:Disconnect()
			return
		end
		if not cur or roundOver or paused or blocked() then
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
		-- камера: центр живых игроков, при заложенной бомбе — ближе к ней
		if follow then
			local sx, sy, n = 0, 0, 0
			for slot = 1, 10 do
				if not dead[slot] then
					sx, sy, n = sx + dots[slot].x, sy + dots[slot].y, n + 1
				end
			end
			if n > 0 then
				local tx, ty = sx / n, sy / n
				if bomb then
					tx, ty = (tx + bomb.x * 2) / 3, (ty + bomb.y * 2) / 3
				end
				local k = math.min(1, dt * 2.5)
				camX = camX + (tx - camX) * k
				camY = camY + (ty - camY) * k
				applyCamera()
			end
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
	camX, camY = 50, 70
	applyCamera()
	if mapDone then
		showMapEnd({ board = info.board, phase = "between", seriesScore = info.seriesScore })
	else
		if (info.board.round or 0) == 0 then
			App.matchTalk("Перед картой: " .. info.mapName, true)
		end
		task.spawn(requestRound)
	end
end

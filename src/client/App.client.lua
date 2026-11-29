-- App: клиент CLUTCH: Esports Manager
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local Client = script.Parent
local UI = require(Client:WaitForChild("UI"))
local MapRender = require(Client:WaitForChild("MapRender"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Util = require(Shared:WaitForChild("Util"))
local Maps = require(Shared:WaitForChild("Maps"))
local Api = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Api")
local ScreensFolder = Client:WaitForChild("Screens")

local C = UI.C
local Art = UI.Art

pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, false)
end)

---------------------------------------------------------------------
-- Корневой интерфейс
---------------------------------------------------------------------
-- фон на весь экран (включая системную панель Roblox)
local backGui = UI.make("ScreenGui", {
	Name = "ClutchBackdrop",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 0,
	Parent = player:WaitForChild("PlayerGui"),
})
-- основной интерфейс ниже системной панели, чтобы кнопки Roblox его не перекрывали
local gui = UI.make("ScreenGui", {
	Name = "ClutchUI",
	ResetOnSpawn = false,
	IgnoreGuiInset = false,
	DisplayOrder = 1,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = player:WaitForChild("PlayerGui"),
})

-- фон: тактическая карта под тёмной вуалью, мягкий свет сверху и виньетка
local backdrop = UI.frame(backGui, UDim2.new(), UDim2.new(1, 0, 1, 0), C.bg)
local bgMap = UI.frame(backdrop, UDim2.new(0.5, 0, 0.5, 0), UDim2.new(1.25, 0, 1.25, 0), C.bg)
bgMap.AnchorPoint = Vector2.new(0.5, 0.5)
UI.make("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Width, Parent = bgMap })
bgMap.Rotation = -8
MapRender.draw(bgMap, Maps.IDS[math.random(1, #Maps.IDS)], { labels = false, siteSize = 200, detail = false })
local veil = UI.frame(backdrop, UDim2.new(), UDim2.new(1, 0, 1, 0), C.bg)
veil.BackgroundTransparency = 0.06
veil.ZIndex = 5
UI.make("UIGradient", {
	Color = ColorSequence.new(Color3.fromRGB(30, 44, 70), Color3.fromRGB(8, 12, 20)),
	Transparency = NumberSequence.new(0.1, 0),
	Rotation = 90,
	Parent = veil,
})
-- мягкий свет сверху (как прожекторы арены)
local light = UI.frame(backdrop, UDim2.new(0.5, 0, 0, -260), UDim2.new(0, 1400, 0, 620), Color3.fromRGB(120, 170, 230))
light.AnchorPoint = Vector2.new(0.5, 0)
light.BackgroundTransparency = 0.9
light.ZIndex = 6
UI.corner(light, 600)
UI.make("UIGradient", { Transparency = NumberSequence.new(0.2, 1), Rotation = 90, Parent = light })

local stage = UI.frame(gui, UDim2.new(0.5, 0, 0.5, 0), UDim2.new(0, 1280, 0, 720))
stage.AnchorPoint = Vector2.new(0.5, 0.5)
local scale = UI.make("UIScale", { Parent = stage })

local App = {
	UI = UI,
	Util = Util,
	Shared = Shared,
	header = nil,
	current = nil,
	currentArgs = nil,
	history = {},
	stage = stage,
	settings = { speed = 4, scale = 100, bubbles = true },
	profile = nil,
}

local function rescale()
	local vs = gui.AbsoluteSize
	if vs.X < 10 or vs.Y < 10 then
		local cam = Workspace.CurrentCamera
		if not cam then
			return
		end
		vs = cam.ViewportSize
	end
	local userScale = (App.settings.scale or 100) / 100
	scale.Scale = math.max(0.3, math.min(vs.X / 1280, vs.Y / 720) * math.min(userScale, 1))
end
App.rescale = rescale
rescale()
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)

local HEAD, TABS, FOOT = 44, 30, 46
local topBar = UI.frame(stage, UDim2.new(), UDim2.new(1, 0, 0, HEAD), C.bg2)
topBar.BackgroundTransparency = 0.25
local tabsBar = UI.frame(stage, UDim2.new(0, 0, 0, HEAD), UDim2.new(1, 0, 0, TABS), C.bg2)
tabsBar.BackgroundTransparency = 0.45
local tabLine = UI.frame(stage, UDim2.new(0, 0, 0, HEAD + TABS), UDim2.new(1, 0, 0, 1), Color3.new(1, 1, 1))
tabLine.BackgroundTransparency = 0.9
local content = UI.frame(stage, UDim2.new(0, 0, 0, HEAD + TABS), UDim2.new(1, 0, 1, -HEAD - TABS - FOOT))
local bottomBar = UI.frame(stage, UDim2.new(0, 0, 1, -FOOT), UDim2.new(1, 0, 0, FOOT), C.bg2)
bottomBar.BackgroundTransparency = 0.25
local footLine = UI.frame(stage, UDim2.new(0, 0, 1, -FOOT - 1), UDim2.new(1, 0, 0, 1), Color3.new(1, 1, 1))
footLine.BackgroundTransparency = 0.9
local overlay = UI.frame(stage, UDim2.new(), UDim2.new(1, 0, 1, 0))
overlay.ZIndex = 20
UI.overlayRoot = overlay
App.content = content
App.overlay = overlay

---------------------------------------------------------------------
-- App API
---------------------------------------------------------------------
local screens = {}
local function screen(name)
	if not screens[name] then
		local mod = ScreensFolder:FindFirstChild(name)
		if mod then
			screens[name] = require(mod)
		end
	end
	return screens[name]
end

function App.call(action, args, silent)
	local ok, res = pcall(function()
		return Api:InvokeServer(action, args or {})
	end)
	if not ok then
		UI.toast("Ошибка связи с сервером", C.red)
		return nil
	end
	if not res or not res.ok then
		if not silent then
			UI.toast((res and res.err) or "Ошибка", C.red)
		end
		return nil
	end
	return res.data
end

-- вызов действия, которое возвращает {ok, err}; ошибки — во всплывающем окне
function App.act(action, args, okText, asAlert)
	local r = App.call(action, args)
	if r == nil then
		return false
	end
	if type(r) == "table" and r.ok == false then
		if asAlert then
			UI.alert(r.err or "Не удалось")
		else
			UI.toast(r.err or "Не удалось", C.red)
		end
		return false, r
	end
	if okText then
		UI.toast(okText, C.greenD)
	end
	return true, r
end

local renderTop, renderBottom

function App.refreshHeader()
	local h = App.call("header", nil, true)
	if h then
		App.header = h
		renderTop()
		renderBottom()
	end
	return h
end

local navButtons = {}

function App.go(name, args, noHistory)
	if App.current and not noHistory then
		table.insert(App.history, { App.current, App.currentArgs })
		if #App.history > 30 then
			table.remove(App.history, 1)
		end
	end
	App.current = name
	App.currentArgs = args
	UI.clear(content)
	UI.clear(overlay)
	if bottomBar.Visible and renderBottom then
		renderBottom()
	end
	local fn = screen(name)
	if fn then
		local ok, err = pcall(fn, App, content, args or {})
		if not ok then
			warn("[CLUTCH] Ошибка экрана ", name, ": ", err)
			UI.text(content, "Ошибка экрана: " .. tostring(err), UDim2.new(0, 20, 0, 20), UDim2.new(1, -40, 0, 60), { TextColor3 = C.red, TextWrapped = true })
		end
	end
	App.animateIn()
end

-- появление экрана: панели «выезжают» каскадом, поверх — тающая вуаль
function App.animateIn()
	local kids = content:GetChildren()
	local n = 0
	for _, k in ipairs(kids) do
		if k:IsA("GuiObject") and n < 14 and k.Name ~= "NoAnim" then
			n = n + 1
			UI.slideIn(k, 0, 22, (n - 1) * 0.035)
		end
	end
	local wipe = UI.frame(content, UDim2.new(), UDim2.new(1, 0, 1, 0), C.bg)
	wipe.Name = "NoAnim"
	wipe.ZIndex = 50
	wipe.BackgroundTransparency = 0.25
	UI.tween(wipe, 0.35, { BackgroundTransparency = 1 })
	task.delay(0.4, function()
		wipe:Destroy()
	end)
end

function App.back()
	local last = table.remove(App.history)
	if last then
		App.go(last[1], last[2], true)
	end
end

function App.reload()
	App.go(App.current, App.currentArgs, true)
end

function App.openPlayer(pid)
	App.go("Player", { pid = pid })
end

function App.openTeam(tid)
	App.go("Org", { teamId = tid })
end

-- полноэкранный режим (меню, матч)
function App.setChrome(visible)
	topBar.Visible = visible
	tabsBar.Visible = visible
	bottomBar.Visible = visible
	tabLine.Visible = visible
	footLine.Visible = visible
	if visible then
		content.Position = UDim2.new(0, 0, 0, HEAD + TABS)
		content.Size = UDim2.new(1, 0, 1, -HEAD - TABS - FOOT)
	else
		content.Position = UDim2.new()
		content.Size = UDim2.new(1, 0, 1, 0)
	end
end

function App.toMenu()
	local prof = App.call("toMenu")
	App.header = nil
	App.history = {}
	App.setChrome(false)
	App.go("Start", { profile = prof }, true)
end

---------------------------------------------------------------------
-- Настройки, помощь
---------------------------------------------------------------------
function App.showSettings()
	local box, close = UI.modal("Настройки", 460, 396)
	local st = App.settings
	local function row(y, label, options, current, onPick)
		UI.text(box, label, UDim2.new(0, 0, 0, y), UDim2.new(1, 0, 0, 20), { TextColor3 = C.sub, TextSize = 13 })
		local w = math.floor(420 / #options) - 4
		for i, o in ipairs(options) do
			UI.button(box, o[2], UDim2.new(0, (i - 1) * (w + 4), 0, y + 22), UDim2.new(0, w, 0, 30), o[1] == current and C.blue or C.panel2, function()
				onPick(o[1])
				close()
				App.showSettings()
			end, { TextSize = 13 })
		end
	end
	row(0, "Скорость матча по умолчанию", { { 1, "1x" }, { 2, "2x" }, { 4, "4x" }, { 8, "8x" }, { 16, "16x" } }, st.speed, function(v)
		st.speed = v
		App.call("setSettings", { speed = v }, true)
	end)
	row(66, "Размер интерфейса", { { 80, "80%" }, { 90, "90%" }, { 100, "100%" } }, st.scale, function(v)
		st.scale = v
		App.call("setSettings", { scale = v }, true)
		rescale()
	end)
	row(132, "Реплики игроков в матче", { { true, "Показывать" }, { false, "Скрыть" } }, st.bubbles, function(v)
		st.bubbles = v
		App.call("setSettings", { bubbles = v }, true)
	end)
	row(198, "Замедлять ключевые моменты матча", { { true, "Да" }, { false, "Нет" } }, st.highlights ~= false, function(v)
		st.highlights = v
		App.call("setSettings", { highlights = v }, true)
	end)
	UI.button(box, "Готово", UDim2.new(0.5, -80, 1, -36), UDim2.new(0, 160, 0, 34), C.green, close)
end

function App.showHelp()
	local box = UI.modal("Как играть", 720, 520)
	local s = UI.scroll(box, UDim2.new(), UDim2.new(1, 0, 1, 0), 8)
	local lines = {
		"• «ПРОДОЛЖИТЬ» двигает время. Игра остановится в день матча, при важных новостях или если письмо требует ответа («НУЖЕН ОТВЕТ»).",
		"• В начале каждого сезона выберите цели: обычные или высокие. Высокие дают больший бюджет, но владелец спросит строже. Следите за доверием владельца (клик по шкале вверху).",
		"• Состав: первые 5 игроков — основа. Меняйте порядок кнопками ▲▼. Следите за энергией и настроением.",
		"• Тактика: на каждой из 7 карт назначьте позиции в защите и атаке, выберите капитана и снайпера, настройте менталитет, темп, пуши, стаки и форс-баи.",
		"• Тренировки: распределите фокус между механикой, менталом, маппулом, сыгранностью и отдыхом; выберите до 3 карт.",
		"• Сыгранность растёт от тренировок; её предел зависит от общих языков, характеров и вашей дисциплины.",
		"• Турниры: принимайте приглашения или проходите онлайн-квалификации. LAN-турниры стоят денег на перелёт и утомляют игроков; пересекающиеся по датам турниры совместить нельзя.",
		"• В матче: вето карт, затем указания на раунд (выход на плент, раш, финт, стак, закупка) и тайм-ауты.",
		"• Перед картой, в перерыве и на тайм-ауте можно обратиться к команде. Удачные слова поднимают настроение, а с ним и игру; неудачные — злят игроков. Учитывайте ситуацию и характеры.",
		"• После матча приходит статья с MVP, а кнопка «Отчёт о матче» открывает подробную статистику: первые дуэли, клатчи, матрицу убийств.",
		"• Финансы: зарплаты, персонал и база стоят денег. Спонсоры, призовые и продажи игроков приносят доход.",
		"• Навыки менеджера влияют на игру: тактика — на силу команды в матче, ментал — на настроение, молодёжь — на рост юниоров, дисциплина — на конфликты, мотивация — на реакцию на результаты, оценка — на точность скаутинга.",
		"• Чем ниже стартовые навыки менеджера, тем выше множитель очков в глобальном рейтинге.",
	}
	for i, l in ipairs(lines) do
		local t = UI.text(s, l, nil, UDim2.new(1, -10, 0, 0), { TextWrapped = true, AutomaticSize = Enum.AutomaticSize.Y, TextTruncate = Enum.TextTruncate.None, LayoutOrder = i, TextYAlignment = Enum.TextYAlignment.Top })
		t.ZIndex = 32
	end
end

local function openMenu()
	local box, close = UI.modal("Меню", 380, 380)
	local y = 0
	local function item(text, color, fn)
		UI.button(box, text, UDim2.new(0, 0, 0, y), UDim2.new(1, 0, 0, 38), color or C.panel2, function()
			close()
			fn()
		end)
		y = y + 46
	end
	item("Сохранить игру", C.blue, function()
		if App.call("save") then
			UI.toast("Игра сохранена", C.greenD)
		end
	end)
	item("Мировой рейтинг команд", nil, function()
		App.go("Rankings")
	end)
	item("Глобальный рейтинг менеджеров", nil, function()
		App.go("Rankings", { tab = "managers" })
	end)
	item("Настройки", nil, App.showSettings)
	item("Как играть", nil, App.showHelp)
	item("Сохранить и выйти в меню", C.orange, App.toMenu)
end

---------------------------------------------------------------------
-- Верхняя панель
---------------------------------------------------------------------
renderTop = function()
	UI.clear(topBar)
	local h = App.header
	if not h then
		return
	end
	local function flat(btn)
		btn.BackgroundTransparency = 1
		return btn
	end
	flat(UI.button(topBar, "‹", UDim2.new(0, 8, 0, 7), UDim2.new(0, 30, 0, 30), C.panel2, function()
		App.back()
	end, { TextSize = 22, Font = UI.BOLD }))
	UI.avatar(topBar, h.manager and h.manager.avatar or "me", UDim2.new(0, 42, 0, 5), 34)
	UI.text(topBar, UI.upper(h.weekday or ""), UDim2.new(0, 84, 0, 5), UDim2.new(0, 120, 0, 16), { TextSize = 11, Font = UI.BOLD, TextColor3 = C.sub })
	UI.text(topBar, UI.upper(h.date or ""), UDim2.new(0, 84, 0, 21), UDim2.new(0, 150, 0, 18), { Font = UI.BOLD, TextSize = 13 })
	local bal = flat(UI.button(topBar, Util.money(h.balance), UDim2.new(0, 236, 0, 6), UDim2.new(0, 150, 0, 32), C.panel2, function()
		App.go("Finances")
	end, { Font = UI.BOLD, TextSize = 20, TextColor3 = UI.moneyColor(h.balance), TextXAlignment = Enum.TextXAlignment.Left }))
	-- доверие владельца
	local secCol = h.security >= 60 and C.green or (h.security >= 30 and C.yellow or C.red)
	local sec = flat(UI.button(topBar, "", UDim2.new(0, 392, 0, 6), UDim2.new(0, 186, 0, 32), C.panel2, function()
		App.go("Board")
	end))
	UI.text(sec, "ДОВЕРИЕ ВЛАДЕЛЬЦА: ", UDim2.new(0, 0, 0, 2), UDim2.new(1, -40, 0, 14), { TextSize = 10, Font = UI.BOLD, TextColor3 = C.sub })
	UI.text(sec, h.security .. "%", UDim2.new(1, -40, 0, 2), UDim2.new(0, 40, 0, 14), { TextSize = 10, Font = UI.BOLD, TextColor3 = secCol, TextXAlignment = Enum.TextXAlignment.Right })
	UI.bar(sec, h.security / 100, secCol, UDim2.new(0, 0, 0, 20), UDim2.new(1, 0, 0, 6))
	-- новости
	local news = UI.button(topBar, "✉  НОВОСТИ" .. (h.unread > 0 and (" (" .. h.unread .. ")") or ""), UDim2.new(0, 596, 0, 8), UDim2.new(0, 132, 0, 28), C.panel2, function()
		App.go("Home")
	end, { TextSize = 11, Font = UI.BOLD })
	news.BackgroundTransparency = 0.2
	UI.make("UIStroke", { Color = h.unread > 0 and C.orange or Color3.new(1, 1, 1), Thickness = 1, Transparency = h.unread > 0 and 0.35 or 0.85, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = news })
	-- рейтинг
	local rk = flat(UI.button(topBar, "", UDim2.new(0, 880, 0, 4), UDim2.new(0, 90, 0, 36), C.panel2, function()
		App.go("Rankings")
	end))
	UI.text(rk, "#" .. tostring(h.rank or "-"), UDim2.new(), UDim2.new(1, 0, 0, 22), { Font = UI.BOLD, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Right })
	UI.text(rk, "(" .. tostring(h.points or 0) .. " ОЧК.)", UDim2.new(0, 0, 0, 21), UDim2.new(1, 0, 0, 14), { TextSize = 10, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Right })
	-- следующий матч
	local nm = h.nextMatch
	if nm then
		UI.text(topBar, "СЛЕДУЮЩИЙ МАТЧ", UDim2.new(0, 982, 0, 6), UDim2.new(0, 150, 0, 14), { TextSize = 10, Font = UI.BOLD, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Right })
		UI.text(topBar, UI.upper(nm.opp), UDim2.new(0, 982, 0, 21), UDim2.new(0, 150, 0, 18), { Font = UI.BOLD, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Right })
		UI.text(topBar, tostring(nm.days), UDim2.new(0, 1140, 0, 3), UDim2.new(0, 40, 0, 24), { Font = UI.BOLD, TextSize = 20, TextXAlignment = Enum.TextXAlignment.Center })
		UI.text(topBar, "ДНЕЙ", UDim2.new(0, 1140, 0, 26), UDim2.new(0, 40, 0, 14), { TextSize = 10, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Center })
	else
		UI.text(topBar, "НЕТ МАТЧЕЙ", UDim2.new(0, 982, 0, 13), UDim2.new(0, 196, 0, 18), { TextColor3 = C.sub, TextSize = 12, Font = UI.BOLD, TextXAlignment = Enum.TextXAlignment.Right })
	end
	flat(UI.button(topBar, "?", UDim2.new(1, -84, 0, 7), UDim2.new(0, 34, 0, 30), C.panel2, App.showHelp, { TextSize = 17, Font = UI.BOLD }))
	flat(UI.button(topBar, "☰", UDim2.new(1, -44, 0, 7), UDim2.new(0, 34, 0, 30), C.panel2, openMenu, { TextSize = 19 }))
end

---------------------------------------------------------------------
-- Нижняя панель
---------------------------------------------------------------------
local NAV = {
	{ "Home", "Главная", "🏠" },
	{ "Tournaments", "Турниры", "🏆" },
	{ "Squad", "Состав", "👥" },
	{ "Tactics", "Тактика", "♟️" },
	{ "Practice", "Тренировки", "🎯" },
	{ "Staff", "Персонал", "🧑‍🏫" },
	{ "Scouting", "Скаутинг", "🔍" },
	{ "Finances", "Финансы", "💰" },
	{ "Org", "Организация", "🏢" },
	{ "Facilities", "База", "🏗️" },
}

local busy = false

local function doContinue()
	if busy then
		return
	end
	local h = App.header
	if h and h.fired then
		App.showFired()
		return
	end
	if h and h.matchToday then
		App.go("PreMatch")
		return
	end
	if h and h.mustRespond then
		App.go("Home", { pending = true })
		return
	end
	busy = true
	renderBottom()
	local r = App.call("continue")
	busy = false
	if r then
		App.header = r.header
		renderTop()
		renderBottom()
		if r.result == "match" then
			App.go("PreMatch")
		elseif r.result == "fired" then
			App.showFired()
		elseif r.result == "respond" then
			App.go("Home", { pending = true }, App.current == "Home")
		elseif r.result == "news" then
			App.go("Home", nil, App.current == "Home")
		else
			App.reload()
		end
	else
		renderBottom()
	end
end

local TIPS = {
	"Скаут показывает точные навыки и потенциал игрока.",
	"LAN-турниры дают больше очков, но требуют денег и сил на перелёт.",
	"Перед картой обратитесь к команде — удачные слова поднимают настроение.",
	"Сыгранность растёт от тренировок и общих языков игроков.",
	"Баньте карты, где соперник сильнее, — смотрите комфорт на доске вето.",
}

renderBottom = function()
	UI.clear(tabsBar)
	UI.clear(bottomBar)
	navButtons = {}
	local h = App.header
	-- вкладки сверху (как в меню консольных игр)
	local labels = {}
	local total = 0
	for i, n in ipairs(NAV) do
		labels[i] = UI.upper(n[2])
		total = total + 38 + #labels[i] * 4
	end
	local x = math.floor((1280 - total) / 2)
	local activeX, activeW = nil, nil
	for i, n in ipairs(NAV) do
		local active = App.current == n[1]
		local w = 38 + #labels[i] * 4
		local b = UI.button(tabsBar, labels[i], UDim2.new(0, x, 0, 0), UDim2.new(0, w, 1, 0), C.panel2, function()
			App.history = {}
			App.go(n[1])
		end, { TextSize = 12, Font = UI.BOLD, TextColor3 = active and C.text or C.sub })
		b.BackgroundTransparency = 1
		if active then
			activeX, activeW = x, w
		end
		local count = h and h.badges and h.badges[n[1]]
		if count and count > 0 then
			local dot = UI.frame(b, UDim2.new(1, -16, 0, 2), UDim2.new(0, 14, 0, 14), C.orange)
			UI.corner(dot, 7)
			UI.text(dot, count > 9 and "9+" or tostring(count), UDim2.new(), UDim2.new(1, 0, 1, 0), { TextSize = 9, Font = UI.BOLD, TextXAlignment = Enum.TextXAlignment.Center })
		end
		navButtons[n[1]] = b
		x = x + w
	end
	-- подчёркивание активной вкладки плавно переезжает
	if activeX then
		local ind = UI.frame(tabsBar, UDim2.new(0, App.navX or activeX, 1, -3), UDim2.new(0, App.navW or activeW, 0, 3), C.accent)
		UI.corner(ind, 2)
		UI.tween(ind, 0.3, { Position = UDim2.new(0, activeX + 8, 1, -3), Size = UDim2.new(0, activeW - 16, 0, 3) })
		App.navX, App.navW = activeX + 8, activeW - 16
	end
	-- нижняя полоса: подсказка и главная кнопка
	local tip = UI.frame(bottomBar, UDim2.new(0, 12, 0, 9), UDim2.new(0, 520, 0, 28), C.panel2)
	tip.BackgroundTransparency = 0.35
	UI.corner(tip, 6)
	UI.make("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 1, Transparency = 0.88, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = tip })
	local ti = ((h and h.day) or 0) % #TIPS + 1
	UI.text(tip, "💡  " .. TIPS[ti], UDim2.new(0, 10, 0, 0), UDim2.new(1, -20, 1, 0), { TextSize = 11, TextColor3 = C.sub })
	local label, color = "ПРОДОЛЖИТЬ  ›", C.teal
	if busy then
		label, color = "...", C.panel2
	elseif h and h.fired then
		label, color = "ВЫ УВОЛЕНЫ", C.red
	elseif h and h.matchToday then
		label, color = "К МАТЧУ  ›", C.orange
	elseif h and h.mustRespond then
		label, color = "НУЖЕН ОТВЕТ  ›", C.red
	end
	local cta = UI.cta(bottomBar, label, UDim2.new(1, -232, 0, 6), UDim2.new(0, 220, 0, 34), doContinue, color)
	if color == C.teal then
		cta.TextColor3 = Color3.fromRGB(8, 22, 28)
	end
end

function App.showFired()
	local box, close = UI.modal("Вы уволены", 460, 220)
	UI.text(box, "Владелец решил расстаться с вами. Ваши очки менеджера сохранены в глобальном рейтинге. Начните новую карьеру!", UDim2.new(), UDim2.new(1, 0, 0, 90), { TextWrapped = true, TextTruncate = Enum.TextTruncate.None })
	UI.button(box, "В главное меню", UDim2.new(0, 0, 1, -38), UDim2.new(1, 0, 0, 38), C.green, function()
		close()
		App.toMenu()
	end)
end

function App.showMatchSummary(sum)
	App.setChrome(true)
	renderTop()
	renderBottom()
	App.go("Home", nil, true)
	if not sum then
		return
	end
	local box, close = UI.modal(sum.won and "Победа!" or "Поражение", 520, 330)
	UI.text(box, sum.score[1] .. " : " .. sum.score[2], UDim2.new(), UDim2.new(1, 0, 0, 50), { Font = UI.BOLD, TextSize = 40, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = sum.won and C.green or C.red })
	UI.text(box, "против " .. sum.opp .. " · " .. sum.tour, UDim2.new(0, 0, 0, 52), UDim2.new(1, 0, 0, 20), { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.sub })
	for i, m in ipairs(sum.maps or {}) do
		UI.text(box, Maps.name(m.map) .. ":  " .. m.user .. " - " .. m.opp, UDim2.new(0, 0, 0, 80 + i * 26), UDim2.new(1, 0, 0, 24), { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = m.user > m.opp and C.green or C.red })
	end
	if sum.mvp then
		UI.text(box, "MVP матча: " .. sum.mvp, UDim2.new(0, 0, 0, 190), UDim2.new(1, 0, 0, 24), { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.yellow, Font = UI.BOLD })
	end
	if sum.reportId then
		UI.button(box, "Отчёт о матче", UDim2.new(0.5, -224, 1, -44), UDim2.new(0, 216, 0, 40), C.blue, function()
			close()
			App.go("MatchReport", { id = sum.reportId })
		end)
		UI.button(box, "Продолжить", UDim2.new(0.5, 8, 1, -44), UDim2.new(0, 216, 0, 40), C.green, close)
	else
		UI.button(box, "Продолжить", UDim2.new(0.5, -110, 1, -44), UDim2.new(0, 220, 0, 40), C.green, close)
	end
end

function App.startCareer(header)
	App.header = header
	App.history = {}
	App.setChrome(true)
	renderTop()
	renderBottom()
	App.go("Home", header and header.mustRespond and { pending = true } or nil, true)
end

---------------------------------------------------------------------
-- Запуск
---------------------------------------------------------------------
App.setChrome(false)
local loading = UI.text(content, "Загрузка...", UDim2.new(0, 0, 0.5, -20), UDim2.new(1, 0, 0, 40), { TextXAlignment = Enum.TextXAlignment.Center, TextSize = 22, Font = UI.BOLD })

local init = nil
for _ = 1, 5 do
	init = App.call("init", nil, true)
	if init then
		break
	end
	task.wait(1)
end
loading:Destroy()
if init and init.profile then
	App.profile = init.profile
	for k, v in pairs(init.profile.settings or {}) do
		App.settings[k] = v
	end
	rescale()
end
App.storeOk = init and init.storeOk
App.go("Start", { profile = init and init.profile, storeOk = init and init.storeOk }, true)

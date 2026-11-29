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

-- живой фон: тактическая карта под вуалью, неоновые пятна света и диагональные лучи
local backdrop = UI.frame(backGui, UDim2.new(), UDim2.new(1, 0, 1, 0), C.bg)
local bgMap = UI.frame(backdrop, UDim2.new(0.5, 0, 0.5, 0), UDim2.new(1.25, 0, 1.25, 0), C.bg)
bgMap.AnchorPoint = Vector2.new(0.5, 0.5)
UI.make("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Width, Parent = bgMap })
bgMap.Rotation = -8
MapRender.draw(bgMap, Maps.IDS[math.random(1, #Maps.IDS)], { labels = false, siteSize = 200, detail = false })
local veil = UI.frame(backdrop, UDim2.new(), UDim2.new(1, 0, 1, 0), C.bg)
veil.BackgroundTransparency = 0.07
veil.ZIndex = 5
UI.make("UIGradient", {
	Color = ColorSequence.new(Color3.fromRGB(40, 22, 90), Color3.fromRGB(8, 10, 26)),
	Transparency = NumberSequence.new(0.08, 0),
	Rotation = 60,
	Parent = veil,
})
local blobs = {}
for i, b in ipairs({ { 0.18, 0.25, 760, C.accent, 0.93 }, { 0.82, 0.72, 900, C.accent2, 0.93 }, { 0.6, 0.1, 620, C.blue, 0.9 }, { 0.3, 0.9, 540, C.lime, 0.96 } }) do
	local f = UI.blob(backdrop, UDim2.new(b[1], 0, b[2], 0), UDim2.new(0, b[3], 0, b[3]), b[4], b[5])
	f.ZIndex = 6
	UI.gradient(f, Color3.new(1, 1, 1), Color3.new(1, 1, 1), 45, 0.2, 1)
	blobs[i] = { f = f, x = b[1], y = b[2], ph = i * 1.7 }
end
for i = 1, 3 do
	local ray = UI.frame(backdrop, UDim2.new(0.15 + i * 0.22, 0, -0.2, 0), UDim2.new(0, 70 + i * 30, 1.6, 0), Color3.new(1, 1, 1))
	ray.Rotation = 24
	ray.BackgroundTransparency = 0.965
	ray.ZIndex = 7
end
local bgT = 0
RunService.RenderStepped:Connect(function(dt)
	bgT = bgT + dt
	for _, b in ipairs(blobs) do
		b.f.Position = UDim2.new(b.x + math.sin(bgT * 0.11 + b.ph) * 0.06, 0, b.y + math.cos(bgT * 0.09 + b.ph) * 0.05, 0)
	end
end)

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

local topBar = UI.frame(stage, UDim2.new(), UDim2.new(1, 0, 0, 50), C.bg2)
topBar.BackgroundTransparency = 0.12
UI.gradient(topBar, Color3.fromRGB(255, 255, 255), Color3.fromRGB(150, 156, 200), 90)
local content = UI.frame(stage, UDim2.new(0, 0, 0, 54), UDim2.new(1, 0, 1, -54 - 66))
local bottomBar = UI.frame(stage, UDim2.new(0, 0, 1, -62), UDim2.new(1, 0, 0, 62), C.bg2)
bottomBar.BackgroundTransparency = 0.12
UI.gradient(bottomBar, Color3.fromRGB(150, 156, 200), Color3.fromRGB(255, 255, 255), 90)
-- неоновые линии по краям панелей
local topLine = UI.frame(stage, UDim2.new(0, 0, 0, 50), UDim2.new(1, 0, 0, 2), C.accent)
UI.gradient(topLine, Color3.new(1, 1, 1), C.accent2:Lerp(Color3.new(1, 1, 1), 0.2), 0, 0.1, 0.6)
local bottomLine = UI.frame(stage, UDim2.new(0, 0, 1, -64), UDim2.new(1, 0, 0, 2), C.accent)
UI.gradient(bottomLine, C.accent2:Lerp(Color3.new(1, 1, 1), 0.2), Color3.new(1, 1, 1), 0, 0.6, 0.1)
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
	bottomBar.Visible = visible
	topLine.Visible = visible
	bottomLine.Visible = visible
	if visible then
		content.Position = UDim2.new(0, 0, 0, 54)
		content.Size = UDim2.new(1, 0, 1, -54 - 66)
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
	UI.button(topBar, "◀", UDim2.new(0, 8, 0, 10), UDim2.new(0, 30, 0, 30), C.panel, function()
		App.back()
	end)
	UI.avatar(topBar, h.manager and h.manager.avatar or "me", UDim2.new(0, 44, 0, 7), 36)
	UI.text(topBar, h.weekday, UDim2.new(0, 88, 0, 6), UDim2.new(0, 120, 0, 18), { TextSize = 12, TextColor3 = C.sub, Font = UI.LIGHT })
	UI.text(topBar, h.date, UDim2.new(0, 88, 0, 24), UDim2.new(0, 130, 0, 20), { Font = UI.BOLD, TextSize = 14 })
	local bal = UI.button(topBar, Util.money(h.balance), UDim2.new(0, 218, 0, 11), UDim2.new(0, 124, 0, 28), C.bg, function()
		App.go("Finances")
	end, { Font = UI.BOLD, TextColor3 = UI.moneyColor(h.balance) })
	UI.stroke(bal, h.balance >= 0 and C.greenD or C.red)
	-- доверие владельца (клик — экран владельца)
	local secCol = h.security >= 60 and C.green or (h.security >= 30 and C.yellow or C.red)
	local sec = UI.button(topBar, "", UDim2.new(0, 352, 0, 8), UDim2.new(0, 160, 0, 34), C.panel, function()
		App.go("Board")
	end)
	UI.text(sec, "Доверие владельца", UDim2.new(0, 8, 0, 2), UDim2.new(1, -16, 0, 14), { TextSize = 11, TextColor3 = C.sub })
	UI.bar(sec, h.security / 100, secCol, UDim2.new(0, 8, 0, 20), UDim2.new(1, -16, 0, 8))
	-- новости
	UI.button(topBar, "✉ Новости" .. (h.unread > 0 and ("  (" .. h.unread .. ")") or ""), UDim2.new(0, 522, 0, 10), UDim2.new(0, 132, 0, 30), h.unread > 0 and C.red or C.panel, function()
		App.go("Home")
	end, { TextSize = 13 })
	-- рейтинг
	local rk = UI.button(topBar, "", UDim2.new(0, 664, 0, 10), UDim2.new(0, 150, 0, 30), C.panel, function()
		App.go("Rankings")
	end)
	local badge = UI.frame(rk, UDim2.new(0, 4, 0, 4), UDim2.new(0, 52, 0, 22), C.orange)
	UI.corner(badge, 3)
	UI.text(badge, "#" .. tostring(h.rank or "-"), UDim2.new(), UDim2.new(1, 0, 1, 0), { Font = UI.BOLD, TextXAlignment = Enum.TextXAlignment.Center })
	UI.text(rk, tostring(h.points or 0) .. " очк.", UDim2.new(0, 62, 0, 0), UDim2.new(1, -66, 1, 0), { TextSize = 13 })
	-- следующий матч
	local nm = h.nextMatch
	if nm then
		UI.text(topBar, tostring(nm.days), UDim2.new(0, 826, 0, 4), UDim2.new(0, 40, 0, 22), { Font = UI.BOLD, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Center })
		UI.text(topBar, "ДНЕЙ", UDim2.new(0, 826, 0, 26), UDim2.new(0, 40, 0, 16), { TextSize = 10, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Center })
		UI.teamBadge(topBar, { short = nm.oppShort, color = nm.oppColor, emblem = nm.oppEmblem }, UDim2.new(0, 872, 0, 10), 30)
		UI.text(topBar, "СЛЕДУЮЩИЙ МАТЧ", UDim2.new(0, 908, 0, 6), UDim2.new(0, 260, 0, 14), { TextSize = 10, TextColor3 = C.sub })
		UI.text(topBar, nm.opp, UDim2.new(0, 908, 0, 22), UDim2.new(0, 260, 0, 20), { Font = UI.BOLD, TextSize = 14 })
	else
		UI.text(topBar, "Нет запланированных матчей", UDim2.new(0, 836, 0, 14), UDim2.new(0, 300, 0, 22), { TextColor3 = C.sub, TextSize = 13 })
	end
	UI.button(topBar, "?", UDim2.new(1, -84, 0, 10), UDim2.new(0, 34, 0, 30), C.panel, App.showHelp, { TextSize = 16, Font = UI.BOLD })
	UI.button(topBar, "☰", UDim2.new(1, -44, 0, 10), UDim2.new(0, 34, 0, 30), C.panel, openMenu, { TextSize = 18 })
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

renderBottom = function()
	UI.clear(bottomBar)
	navButtons = {}
	local w = 92
	local h = App.header
	local activeX = nil
	for i, n in ipairs(NAV) do
		local active = App.current == n[1]
		local b = UI.button(bottomBar, "", UDim2.new(0, 6 + (i - 1) * (w + 2), 0, 5), UDim2.new(0, w, 0, 52), active and C.panel2 or C.bg2, function()
			App.history = {}
			App.go(n[1])
		end)
		b.BackgroundTransparency = active and 0.1 or 1
		if active then
			activeX = 6 + (i - 1) * (w + 2)
		end
		UI.text(b, n[3], UDim2.new(0, 0, 0, 3), UDim2.new(1, 0, 0, 24), { TextSize = active and 20 or 18, TextXAlignment = Enum.TextXAlignment.Center })
		UI.text(b, n[2], UDim2.new(0, 0, 0, 29), UDim2.new(1, 0, 0, 18), { TextSize = 11, Font = active and UI.BOLD or UI.FONT, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = active and C.text or C.sub })
		local count = h and h.badges and h.badges[n[1]]
		if count and count > 0 then
			local dot = UI.frame(b, UDim2.new(0.5, 10, 0, 2), UDim2.new(0, 18, 0, 18), C.red)
			UI.corner(dot, 9)
			-- мягкая пульсация значка
			local ps = UI.make("UIScale", { Parent = dot })
			game:GetService("TweenService"):Create(ps, TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.15 }):Play()
			UI.text(dot, count > 9 and "9+" or tostring(count), UDim2.new(), UDim2.new(1, 0, 1, 0), { TextSize = 10, Font = UI.BOLD, TextXAlignment = Enum.TextXAlignment.Center })
		end
		navButtons[n[1]] = b
	end
	local label, color = "ПРОДОЛЖИТЬ", C.green
	if busy then
		label, color = "...", C.greenD
	elseif h and h.fired then
		label, color = "ВЫ УВОЛЕНЫ", C.red
	elseif h and h.matchToday then
		label, color = "К МАТЧУ", C.orange
	elseif h and h.mustRespond then
		label, color = "НУЖЕН ОТВЕТ", C.red
	end
	-- индикатор активного раздела плавно переезжает
	if activeX then
		local ind = UI.frame(bottomBar, UDim2.new(0, App.navX or activeX, 0, 54), UDim2.new(0, w, 0, 4), C.accent)
		UI.corner(ind, 2)
		UI.gradient(ind, Color3.new(1, 1, 1), C.accent2:Lerp(Color3.new(1, 1, 1), 0.3), 0)
		UI.tween(ind, 0.35, { Position = UDim2.new(0, activeX, 0, 54) })
		App.navX = activeX
	end
	local cta = UI.button(bottomBar, label, UDim2.new(1, -250, 0, 8), UDim2.new(0, 240, 0, 46), color, doContinue, { Font = UI.BOLD, TextSize = 18 })
	if color == C.green then
		UI.gradient(cta, Color3.fromRGB(220, 255, 170), Color3.fromRGB(120, 200, 130), 90)
		cta.BackgroundColor3 = C.lime:Lerp(C.green, 0.45)
		cta.TextColor3 = Color3.fromRGB(10, 26, 16)
	end
	if not busy then
		UI.shine(cta)
	end
	UI.make("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 1, Transparency = 0.6, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = cta })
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

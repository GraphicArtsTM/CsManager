-- App: клиент CLUTCH: Esports Manager
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local Client = script.Parent
local UI = require(Client:WaitForChild("UI"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Util = require(Shared:WaitForChild("Util"))
local Api = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Api")
local ScreensFolder = Client:WaitForChild("Screens")

local C = UI.C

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

local backdrop = UI.frame(backGui, UDim2.new(), UDim2.new(1, 0, 1, 0), C.bg)
UI.make("UIGradient", {
	Color = ColorSequence.new(Color3.fromRGB(30, 36, 46), Color3.fromRGB(16, 19, 25)),
	Rotation = 90,
	Parent = backdrop,
})

local stage = UI.frame(gui, UDim2.new(0.5, 0, 0.5, 0), UDim2.new(0, 1280, 0, 720))
stage.AnchorPoint = Vector2.new(0.5, 0.5)
local scale = UI.make("UIScale", { Parent = stage })

local function rescale()
	local vs = gui.AbsoluteSize
	if vs.X < 10 or vs.Y < 10 then
		local cam = Workspace.CurrentCamera
		if not cam then
			return
		end
		vs = cam.ViewportSize
	end
	scale.Scale = math.max(0.3, math.min(vs.X / 1280, vs.Y / 720))
end
rescale()
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)

local topBar = UI.frame(stage, UDim2.new(), UDim2.new(1, 0, 0, 50), C.bg2)
local content = UI.frame(stage, UDim2.new(0, 0, 0, 54), UDim2.new(1, 0, 1, -54 - 62))
local bottomBar = UI.frame(stage, UDim2.new(0, 0, 1, -58), UDim2.new(1, 0, 0, 58), C.bg2)
local overlay = UI.frame(stage, UDim2.new(), UDim2.new(1, 0, 1, 0))
overlay.ZIndex = 20
UI.overlayRoot = overlay

---------------------------------------------------------------------
-- App API
---------------------------------------------------------------------
local App = {
	UI = UI,
	Util = Util,
	Shared = Shared,
	header = nil,
	current = nil,
	currentArgs = nil,
	history = {},
	stage = stage,
	content = content,
	overlay = overlay,
}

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

-- вызов действия, которое возвращает {ok, err}
function App.act(action, args, okText)
	local r = App.call(action, args)
	if r == nil then
		return false
	end
	if type(r) == "table" and r.ok == false then
		UI.toast(r.err or "Не удалось", C.red)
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
	for id, b in pairs(navButtons) do
		b.BackgroundColor3 = (id == name) and C.panel2 or C.bg2
	end
	local fn = screen(name)
	if fn then
		local ok, err = pcall(fn, App, content, args or {})
		if not ok then
			warn("[CLUTCH] Ошибка экрана ", name, ": ", err)
			UI.text(content, "Ошибка экрана: " .. tostring(err), UDim2.new(0, 20, 0, 20), UDim2.new(1, -40, 0, 60), { TextColor3 = C.red, TextWrapped = true })
		end
	end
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

-- полноэкранный режим (матч)
function App.setChrome(visible)
	topBar.Visible = visible
	bottomBar.Visible = visible
	if visible then
		content.Position = UDim2.new(0, 0, 0, 54)
		content.Size = UDim2.new(1, 0, 1, -54 - 62)
	else
		content.Position = UDim2.new()
		content.Size = UDim2.new(1, 0, 1, 0)
	end
end

---------------------------------------------------------------------
-- Верхняя панель
---------------------------------------------------------------------
local function openMenu()
	local box, close = UI.modal("Меню", 380, 330)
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
	item("Как играть", nil, function()
		App.showHelp()
	end)
	item("Новая карьера", C.red, function()
		UI.confirm("Начать новую карьеру? Текущее сохранение будет удалено (очки в глобальном рейтинге сохранятся).", function()
			App.call("restartCareer")
			App.header = nil
			App.history = {}
			App.go("Start", nil, true)
			App.setChrome(false)
		end, "Начать заново")
	end)
end

function App.showHelp()
	local box = UI.modal("Как играть", 720, 520)
	local s = UI.scroll(box, UDim2.new(), UDim2.new(1, 0, 1, 0), 8)
	local lines = {
		"• Нажимайте «ПРОДОЛЖИТЬ», чтобы двигать время. Игра остановится в день матча или при важных новостях.",
		"• Состав: первые 5 игроков — основа. Меняйте порядок кнопками ▲▼. Следите за энергией и настроением.",
		"• Тактика: для каждой из 7 карт назначьте позиции в защите (якоря, ротаторы, мид) и в атаке (энтри, саппорт, люркер, клоузер). Учитывайте рейтинг игрока на позиции и его отношение к карте.",
		"• Выберите капитана (IGL) и снайпера. Капитан с высоким лидерством и видением игры усиливает всю команду.",
		"• Настройте менталитет, темп атаки, пуши и стаки в защите, частоту форс-баев.",
		"• Тренировки: распределяйте фокус между механикой, менталом, маппулом, сыгранностью и отдыхом. Выберите до 3 карт для отработки.",
		"• Сыгранность растёт от тренировок и времени вместе; её предел зависит от общих языков и характеров игроков.",
		"• Турниры: принимайте приглашения с умом — далёкие перелёты отнимают энергию.",
		"• В матче: вето карт, затем наблюдайте за раундами. Давайте указания на следующий раунд (выход на плент, раш, финт, стак, закупка) и берите тайм-ауты, чтобы сбить серию соперника.",
		"• Финансы: зарплаты, персонал и инфраструктура стоят денег. Спонсоры и призовые приносят доход. Не уходите в минус — владелец следит!",
		"• Скаутинг: отправляйте скаутов изучать игроков, чтобы узнать точные навыки и потенциал. Выкупайте контракты и ведите переговоры.",
		"• Очки менеджера (за трофеи и рейтинг) попадают в глобальную таблицу лидеров среди всех игроков Roblox.",
	}
	for i, l in ipairs(lines) do
		local t = UI.text(s, l, nil, UDim2.new(1, -10, 0, 0), { TextWrapped = true, AutomaticSize = Enum.AutomaticSize.Y, TextTruncate = Enum.TextTruncate.None, LayoutOrder = i, TextYAlignment = Enum.TextYAlignment.Top })
		t.ZIndex = 32
	end
end

renderTop = function()
	UI.clear(topBar)
	local h = App.header
	if not h then
		return
	end
	UI.button(topBar, "◀", UDim2.new(0, 8, 0, 10), UDim2.new(0, 30, 0, 30), C.panel, function()
		App.back()
	end)
	UI.text(topBar, h.weekday, UDim2.new(0, 48, 0, 6), UDim2.new(0, 150, 0, 18), { TextSize = 12, TextColor3 = C.sub, Font = UI.LIGHT })
	UI.text(topBar, h.date, UDim2.new(0, 48, 0, 24), UDim2.new(0, 160, 0, 20), { Font = UI.BOLD, TextSize = 14 })
	-- баланс
	local bal = UI.frame(topBar, UDim2.new(0, 205, 0, 11), UDim2.new(0, 130, 0, 28), C.bg)
	UI.corner(bal, 4)
	UI.stroke(bal, h.balance >= 0 and C.greenD or C.red)
	UI.text(bal, Util.money(h.balance), UDim2.new(), UDim2.new(1, 0, 1, 0), { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = UI.moneyColor(h.balance), Font = UI.BOLD })
	-- доверие владельца
	UI.text(topBar, "Доверие владельца", UDim2.new(0, 350, 0, 6), UDim2.new(0, 150, 0, 16), { TextSize = 11, TextColor3 = C.sub })
	local secCol = h.security >= 60 and C.green or (h.security >= 30 and C.yellow or C.red)
	UI.bar(topBar, h.security / 100, secCol, UDim2.new(0, 350, 0, 26), UDim2.new(0, 150, 0, 10))
	-- новости
	UI.button(topBar, "Новости" .. (h.unread > 0 and ("  (" .. h.unread .. ")") or ""), UDim2.new(0, 520, 0, 10), UDim2.new(0, 130, 0, 30), h.unread > 0 and C.red or C.panel, function()
		App.go("Home")
	end)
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
		UI.text(topBar, tostring(nm.days), UDim2.new(0, 830, 0, 4), UDim2.new(0, 40, 0, 22), { Font = UI.BOLD, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Center })
		UI.text(topBar, "ДНЕЙ", UDim2.new(0, 830, 0, 26), UDim2.new(0, 40, 0, 16), { TextSize = 10, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Center })
		UI.teamBadge(topBar, { short = nm.oppShort, color = nm.oppColor }, UDim2.new(0, 878, 0, 10), 30)
		UI.text(topBar, "СЛЕДУЮЩИЙ МАТЧ", UDim2.new(0, 914, 0, 6), UDim2.new(0, 260, 0, 14), { TextSize = 10, TextColor3 = C.sub })
		UI.text(topBar, nm.opp, UDim2.new(0, 914, 0, 22), UDim2.new(0, 260, 0, 20), { Font = UI.BOLD, TextSize = 14 })
	else
		UI.text(topBar, "Нет запланированных матчей", UDim2.new(0, 840, 0, 14), UDim2.new(0, 300, 0, 22), { TextColor3 = C.sub, TextSize = 13 })
	end
	UI.button(topBar, "☰", UDim2.new(1, -44, 0, 10), UDim2.new(0, 34, 0, 30), C.panel, openMenu, { TextSize = 18 })
end

---------------------------------------------------------------------
-- Нижняя панель
---------------------------------------------------------------------
local NAV = {
	{ "Home", "Главная" },
	{ "Tournaments", "Турниры" },
	{ "Squad", "Состав" },
	{ "Tactics", "Тактика" },
	{ "Practice", "Тренировки" },
	{ "Staff", "Персонал" },
	{ "Scouting", "Скаутинг" },
	{ "Finances", "Финансы" },
	{ "Org", "Организация" },
	{ "Facilities", "База" },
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
	for i, n in ipairs(NAV) do
		local b = UI.button(bottomBar, n[2], UDim2.new(0, 6 + (i - 1) * (w + 2), 0, 6), UDim2.new(0, w, 0, 46), (App.current == n[1]) and C.panel2 or C.bg2, function()
			App.history = {}
			App.go(n[1])
		end, { TextSize = 12 })
		navButtons[n[1]] = b
	end
	local h = App.header
	local label, color = "ПРОДОЛЖИТЬ", C.green
	if busy then
		label, color = "...", C.greenD
	elseif h and h.matchToday then
		label, color = "К МАТЧУ", C.orange
	elseif h and h.fired then
		label, color = "ВЫ УВОЛЕНЫ", C.red
	end
	UI.button(bottomBar, label, UDim2.new(1, -250, 0, 6), UDim2.new(0, 240, 0, 46), color, doContinue, { Font = UI.BOLD, TextSize = 18 })
end

function App.showFired()
	local box, close = UI.modal("Вы уволены", 460, 220)
	UI.text(box, "Владелец решил расстаться с вами. Ваши очки менеджера сохранены в глобальном рейтинге. Начните новую карьеру!", UDim2.new(), UDim2.new(1, 0, 0, 90), { TextWrapped = true, TextTruncate = Enum.TextTruncate.None })
	UI.button(box, "Новая карьера", UDim2.new(0, 0, 1, -38), UDim2.new(1, 0, 0, 38), C.green, function()
		close()
		App.call("restartCareer")
		App.header = nil
		App.history = {}
		App.setChrome(false)
		App.go("Start", nil, true)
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
	UI.text(box, "против " .. sum.opp .. " · " .. sum.tour, UDim2.new(), UDim2.new(1, 0, 0, 20), { Position = UDim2.new(0, 0, 0, 52), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.sub })
	local Maps = require(Shared:WaitForChild("Maps"))
	for i, m in ipairs(sum.maps or {}) do
		UI.text(box, Maps.name(m.map) .. ":  " .. m.user .. " - " .. m.opp, UDim2.new(0, 0, 0, 80 + i * 26), UDim2.new(1, 0, 0, 24), { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = m.user > m.opp and C.green or C.red })
	end
	if sum.mvp then
		UI.text(box, "MVP матча: " .. sum.mvp, UDim2.new(0, 0, 0, 190), UDim2.new(1, 0, 0, 24), { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.yellow, Font = UI.BOLD })
	end
	UI.button(box, "Продолжить", UDim2.new(0.5, -110, 1, -44), UDim2.new(0, 220, 0, 40), C.green, close)
end

function App.startCareer(header)
	App.header = header
	App.history = {}
	App.setChrome(true)
	renderTop()
	renderBottom()
	App.go("Home", nil, true)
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
if init and init.hasSave and init.header then
	App.startCareer(init.header)
else
	App.go("Start", { storeOk = init and init.storeOk }, true)
end

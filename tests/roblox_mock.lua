-- Мини-эмуляция Roblox API для смоук-тестов клиента и сервера под Lua 5.1
local Mock = {}
Mock.errors = {}
Mock.delays = {}
Mock.renderStepped = {}

-- полифиллы Luau
table.find = table.find or function(t, v)
	for i = 1, #t do
		if t[i] == v then
			return i
		end
	end
	return nil
end
table.clone = table.clone or function(t)
	local r = {}
	for k, v in pairs(t) do
		r[k] = v
	end
	return r
end
math.clamp = math.clamp or function(x, a, b)
	if x < a then
		return a
	end
	if x > b then
		return b
	end
	return x
end

warn = function(...)
	local parts = {}
	for i = 1, select("#", ...) do
		parts[#parts + 1] = tostring((select(i, ...)))
	end
	local msg = table.concat(parts, "")
	if msg:find("DataStore") then
		return
	end
	Mock.errors[#Mock.errors + 1] = msg
	print("WARN: " .. msg)
end

---------------------------------------------------------------------
-- Типы данных
---------------------------------------------------------------------
local UDim2mt = {}
UDim2mt.__index = function(t, k)
	if k == "X" then
		return { Scale = rawget(t, "xs"), Offset = rawget(t, "xo") }
	elseif k == "Y" then
		return { Scale = rawget(t, "ys"), Offset = rawget(t, "yo") }
	end
	return rawget(UDim2mt, k)
end
UDim2mt.__add = function(a, b)
	return setmetatable({ xs = a.xs + b.xs, xo = a.xo + b.xo, ys = a.ys + b.ys, yo = a.yo + b.yo, __type = "UDim2" }, UDim2mt)
end
UDim2 = {
	new = function(xs, xo, ys, yo)
		return setmetatable({ xs = xs or 0, xo = xo or 0, ys = ys or 0, yo = yo or 0, __type = "UDim2" }, UDim2mt)
	end,
	fromScale = function(x, y)
		return UDim2.new(x, 0, y, 0)
	end,
	fromOffset = function(x, y)
		return UDim2.new(0, x, 0, y)
	end,
}
UDim = { new = function(s, o)
	return { Scale = s, Offset = o, __type = "UDim" }
end }
Vector2 = { new = function(x, y)
	return { X = x or 0, Y = y or 0, __type = "Vector2" }
end }
local V2mt = { __sub = function(a, b)
	return Vector2.new(a.X - b.X, a.Y - b.Y)
end }
local origV2 = Vector2.new
Vector2.new = function(x, y)
	return setmetatable(origV2(x, y), V2mt)
end

local C3mt = {}
C3mt.__index = C3mt
function C3mt:Lerp(o, t)
	return Color3.new(self.R + (o.R - self.R) * t, self.G + (o.G - self.G) * t, self.B + (o.B - self.B) * t)
end
function C3mt:ToHex()
	return string.format("%02x%02x%02x", math.floor(self.R * 255), math.floor(self.G * 255), math.floor(self.B * 255))
end
Color3 = {
	new = function(r, g, b)
		return setmetatable({ R = r or 0, G = g or 0, B = b or 0, __type = "Color3" }, C3mt)
	end,
}
Color3.fromRGB = function(r, g, b)
	return Color3.new((r or 0) / 255, (g or 0) / 255, (b or 0) / 255)
end
Color3.fromHSV = function(h, s, v)
	return Color3.new(v, v * (1 - s), v * (1 - s * h))
end
-- последовательности хранят крайние значения (для рендера градиентов)
ColorSequence = { new = function(a, b)
	if type(a) == "table" and a[1] then
		return { __type = "ColorSequence", c0 = a[1].Value, c1 = a[#a].Value }
	end
	return { __type = "ColorSequence", c0 = a, c1 = b or a }
end }
ColorSequenceKeypoint = { new = function(t, v)
	return { __type = "ColorSequenceKeypoint", Time = t, Value = v }
end }
NumberSequence = { new = function(a, b)
	if type(a) == "table" and a[1] then
		-- для рендера: «крайние» значения; блик (непрозрачная середина) считаем почти прозрачным
		return { __type = "NumberSequence", n0 = a[1].Value, n1 = a[#a].Value }
	end
	return { __type = "NumberSequence", n0 = a or 0, n1 = b or a or 0 }
end }
NumberSequenceKeypoint = { new = function(t, v)
	return { __type = "NumberSequenceKeypoint", Time = t, Value = v }
end }
TweenInfo = { new = function(...)
	return { __type = "TweenInfo" }
end }

typeof = function(v)
	if type(v) == "table" and rawget(v, "__type") then
		return v.__type
	end
	if type(v) == "table" and getmetatable(v) and getmetatable(v).__class then
		return "Instance"
	end
	return type(v)
end

-- Enum: любые пути
local enumCache = {}
local function enumProxy(path)
	if enumCache[path] then
		return enumCache[path]
	end
	local e
	e = setmetatable({ __path = path }, {
		__index = function(t, k)
			return enumProxy(path .. "." .. k)
		end,
		__tostring = function()
			return path
		end,
	})
	enumCache[path] = e
	return e
end
Enum = enumProxy("Enum")

---------------------------------------------------------------------
-- События
---------------------------------------------------------------------
local function newEvent()
	local ev = { handlers = {} }
	function ev:Connect(fn)
		local h = { fn = fn, connected = true }
		table.insert(self.handlers, h)
		return {
			Disconnect = function()
				h.connected = false
			end,
		}
	end
	function ev:Fire(...)
		for _, h in ipairs(self.handlers) do
			if h.connected then
				h.fn(...)
			end
		end
	end
	function ev:Wait() end
	return ev
end
Mock.newEvent = newEvent

---------------------------------------------------------------------
-- Instance
---------------------------------------------------------------------
local EVENT_NAMES = {
	MouseButton1Click = true,
	FocusLost = true,
	DescendantAdded = true,
	Changed = true,
	Completed = true,
	PlayerRemoving = true,
	PlayerAdded = true,
	InputBegan = true,
	InputEnded = true,
	InputChanged = true,
	AncestryChanged = true,
	MouseEnter = true,
	MouseLeave = true,
	MouseButton1Down = true,
	MouseButton1Up = true,
}

local InstanceMT = { __class = true }
local allInstances = {}

local function isA(self, cls)
	local c = rawget(self, "ClassName")
	if c == cls then
		return true
	end
	if cls == "GuiObject" then
		return c == "Frame" or c == "TextLabel" or c == "TextButton" or c == "TextBox" or c == "ScrollingFrame" or c == "ImageLabel"
	end
	if cls == "GuiButton" then
		return c == "TextButton"
	end
	return false
end

local methods = {}
function methods:GetChildren()
	local r = {}
	for _, c in ipairs(rawget(self, "_children")) do
		r[#r + 1] = c
	end
	return r
end
function methods:GetDescendants()
	local r = {}
	local function walk(o)
		for _, c in ipairs(rawget(o, "_children")) do
			r[#r + 1] = c
			walk(c)
		end
	end
	walk(self)
	return r
end
function methods:FindFirstChild(name)
	for _, c in ipairs(rawget(self, "_children")) do
		if c.Name == name then
			return c
		end
	end
	return nil
end
function methods:WaitForChild(name)
	local c = methods.FindFirstChild(self, name)
	if not c then
		error("WaitForChild would hang: " .. tostring(name) .. " in " .. tostring(self.Name))
	end
	return c
end
function methods:Destroy()
	self.Parent = nil
	rawset(self, "_destroyed", true)
	for _, c in ipairs(methods.GetChildren(self)) do
		c:Destroy()
	end
end
function methods:IsA(cls)
	return isA(self, cls)
end
function methods:IsDescendantOf(o)
	local p = self.Parent
	while p do
		if p == o then
			return true
		end
		p = p.Parent
	end
	return false
end
function methods:GetPropertyChangedSignal()
	return newEvent()
end
function methods:InvokeServer(action, args)
	local fn = rawget(self, "_props").OnServerInvoke
	return fn(Mock.player, action, args)
end
function methods:Play() end
function methods:ClearAllChildren()
	for _, c in ipairs(methods.GetChildren(self)) do
		c:Destroy()
	end
end

InstanceMT.__index = function(self, k)
	if methods[k] then
		return methods[k]
	end
	local props = rawget(self, "_props")
	local v = props[k]
	if v ~= nil then
		return v
	end
	if EVENT_NAMES[k] then
		local ev = newEvent()
		props[k] = ev
		return ev
	end
	if k == "AbsolutePosition" then
		return Vector2.new(0, 0)
	end
	if k == "AbsoluteSize" then
		return Vector2.new(1280, 720)
	end
	if k == "Parent" then
		return nil
	end
	if k == "Text" then
		return ""
	end
	if k == "Visible" or k == "Active" then
		return true
	end
	if k == "LayoutOrder" or k == "ZIndex" or k == "BackgroundTransparency" or k == "TextTransparency" or k == "Rotation" then
		return 0
	end
	return nil
end
InstanceMT.__newindex = function(self, k, v)
	local props = rawget(self, "_props")
	if k == "Parent" then
		local old = props.Parent
		if old then
			local ch = rawget(old, "_children")
			for i = #ch, 1, -1 do
				if ch[i] == self then
					table.remove(ch, i)
				end
			end
		end
		props.Parent = v
		if v then
			table.insert(rawget(v, "_children"), self)
			local p = v
			while p do
				local ev = rawget(rawget(p, "_props"), "DescendantAdded")
				if ev then
					ev:Fire(self)
				end
				p = rawget(rawget(p, "_props"), "Parent")
			end
		end
		return
	end
	props[k] = v
end
InstanceMT.__tostring = function(self)
	return "Instance(" .. tostring(rawget(self, "ClassName")) .. ":" .. tostring(rawget(self, "_props").Name) .. ")"
end

local function newInstance(cls, name)
	local o = setmetatable({ ClassName = cls, _props = { Name = name or cls }, _children = {} }, InstanceMT)
	allInstances[#allInstances + 1] = o
	return o
end
Mock.newInstance = newInstance

Instance = { new = function(cls)
	return newInstance(cls)
end }

---------------------------------------------------------------------
-- Сервисы
---------------------------------------------------------------------
local ReplicatedStorage = newInstance("ReplicatedStorage", "ReplicatedStorage")
local sharedProxy = script.Parent -- proxy из харнесса (модули)
local rsWait = methods.WaitForChild
local rsFind = methods.FindFirstChild
rawget(ReplicatedStorage, "_props").__dummy = true
local RSmt = {}
for k, v in pairs(InstanceMT) do
	RSmt[k] = v
end
RSmt.__index = function(self, k)
	if k == "WaitForChild" or k == "FindFirstChild" then
		return function(_, name)
			if name == "Shared" then
				return Mock.moduleProxy("Shared")
			end
			return (k == "WaitForChild" and rsWait or rsFind)(self, name)
		end
	end
	return InstanceMT.__index(self, k)
end
setmetatable(ReplicatedStorage, RSmt)

local PlayerGui = newInstance("PlayerGui", "PlayerGui")
local player = newInstance("Player", "TestPlayer")
rawget(player, "_props").UserId = 424242
PlayerGui.Parent = player
Mock.player = player
Mock.playerGui = PlayerGui

local Players = newInstance("Players", "Players")
rawget(Players, "_props").LocalPlayer = player
rawget(Players, "_props").GetNameFromUserIdAsync = function(_, id)
	return "User" .. tostring(id)
end

local memStore = {}
local function dataStore(name)
	local ds = {}
	function ds:GetAsync(key)
		return memStore[name .. "/" .. key]
	end
	function ds:SetAsync(key, value)
		memStore[name .. "/" .. key] = value
	end
	function ds:RemoveAsync(key)
		memStore[name .. "/" .. key] = nil
	end
	function ds:GetSortedAsync()
		local rows = {}
		for k, v in pairs(memStore) do
			if k:sub(1, #name + 1) == name .. "/" then
				rows[#rows + 1] = { key = k:sub(#name + 2), value = v }
			end
		end
		table.sort(rows, function(a, b)
			return a.value > b.value
		end)
		return { GetCurrentPage = function()
			return rows
		end }
	end
	return ds
end
Mock.memStore = memStore

utf8 = utf8 or {
	len = function(str)
		local n = 0
		for i = 1, #str do
			local b = str:byte(i)
			if b < 128 or b >= 192 then
				n = n + 1
			end
		end
		return n
	end,
	offset = function(str, n)
		local count = 0
		for i = 1, #str do
			local b = str:byte(i)
			if b < 128 or b >= 192 then
				count = count + 1
				if count == n then
					return i
				end
			end
		end
		return #str + 1
	end,
}

local services = {
	TextService = { FilterStringAsync = function(_, text)
		return { GetNonChatStringForBroadcastAsync = function()
			return text
		end }
	end },
	ReplicatedStorage = ReplicatedStorage,
	Players = Players,
	DataStoreService = {
		GetDataStore = function(_, n)
			return dataStore(n)
		end,
		GetOrderedDataStore = function(_, n)
			return dataStore(n)
		end,
	},
	RunService = {
		RenderStepped = { Connect = function(_, fn)
			local h = { fn = fn, connected = true }
			table.insert(Mock.renderStepped, h)
			return { Disconnect = function()
				h.connected = false
			end }
		end },
		Heartbeat = newEvent(),
	},
	-- твины в эмуляторе применяют конечные значения сразу (скриншоты и тесты видят итог)
	TweenService = { Create = function(_, inst, info, props)
		local tw = { Completed = newEvent() }
		function tw:Play()
			for k, v in pairs(props or {}) do
				inst[k] = v
			end
			self.Completed:Fire(Enum.PlaybackState.Completed)
		end
		function tw:Cancel() end
		function tw:Pause() end
		return tw
	end },
	UserInputService = { TouchEnabled = false, KeyboardEnabled = true, InputChanged = newEvent(), InputEnded = newEvent(), InputBegan = newEvent() },
	StarterGui = { SetCoreGuiEnabled = function() end },
	Workspace = { CurrentCamera = { ViewportSize = Vector2.new(1280, 720), GetPropertyChangedSignal = function()
		return newEvent()
	end } },
}

Mock.uis = services.UserInputService

game = {
	GetService = function(_, name)
		return services[name] or error("no service " .. name)
	end,
	BindToClose = function(_, fn)
		Mock.bindToClose = fn
	end,
}
workspace = services.Workspace

---------------------------------------------------------------------
-- task
---------------------------------------------------------------------
task = {
	spawn = function(fn, ...)
		local co = coroutine.create(fn)
		local ok, err = coroutine.resume(co, ...)
		if not ok then
			Mock.errors[#Mock.errors + 1] = tostring(err)
			print("TASK ERROR: " .. tostring(err))
		end
	end,
	wait = function(t)
		local co = coroutine.running()
		if co then
			-- возобновится на следующем Mock.step
			Mock.waiting = Mock.waiting or {}
			table.insert(Mock.waiting, co)
			coroutine.yield()
		end
		return t or 0
	end,
	delay = function(t, fn, ...)
		table.insert(Mock.delays, { fn = fn, args = { ... } })
	end,
}

function Mock.flushDelays()
	local list = Mock.delays
	Mock.delays = {}
	for _, d in ipairs(list) do
		local co = coroutine.create(d.fn)
		local ok, err = coroutine.resume(co, unpack(d.args))
		if not ok then
			Mock.errors[#Mock.errors + 1] = tostring(err)
			print("DELAY ERROR: " .. tostring(err))
		end
	end
end

function Mock.step(dt, n)
	for _ = 1, n or 1 do
		local waiting = Mock.waiting or {}
		Mock.waiting = {}
		for _, co in ipairs(waiting) do
			if coroutine.status(co) == "suspended" then
				local ok, err = coroutine.resume(co)
				if not ok then
					Mock.errors[#Mock.errors + 1] = tostring(err)
					print("TASK ERROR: " .. tostring(err))
				end
			end
		end
		for _, h in ipairs(Mock.renderStepped) do
			if h.connected then
				local ok, err = pcall(h.fn, dt)
				if not ok then
					Mock.errors[#Mock.errors + 1] = tostring(err)
					print("RENDER ERROR: " .. tostring(err))
					h.connected = false
				end
			end
		end
	end
end

---------------------------------------------------------------------
-- Поиск и клики по UI
---------------------------------------------------------------------
local function textOf(o)
	local t = rawget(o, "_props").Text
	return t or ""
end

local function alive(o)
	local p = o
	while p do
		if rawget(p, "_destroyed") then
			return false
		end
		if p == PlayerGui then
			return true
		end
		p = rawget(p, "_props").Parent
	end
	return false
end

function Mock.findButtons(pattern, plain)
	local found = {}
	for _, o in ipairs(PlayerGui:GetDescendants()) do
		if rawget(o, "ClassName") == "TextButton" and alive(o) then
			local t = textOf(o)
			local match = t:find(pattern, 1, plain ~= false)
			-- затемнение модального окна — не кнопка с текстом окна
			if not match and rawget(o, "_props").Name ~= "ModalShade" then
				for _, d in ipairs(o:GetDescendants()) do
					if rawget(d, "ClassName") == "TextLabel" and textOf(d):find(pattern, 1, plain ~= false) then
						match = true
						break
					end
				end
			end
			if match then
				found[#found + 1] = o
			end
		end
	end
	return found
end

function Mock.click(pattern, index)
	local list = Mock.findButtons(pattern)
	if index == -1 then
		index = #list
	end
	local b = list[index or 1]
	if not b then
		error("button not found: " .. pattern)
	end
	local ev = rawget(b, "_props").MouseButton1Click
	if ev then
		ev:Fire()
	end
	return b
end

function Mock.hasText(pattern)
	for _, o in ipairs(PlayerGui:GetDescendants()) do
		local c = rawget(o, "ClassName")
		if (c == "TextLabel" or c == "TextButton") and alive(o) and textOf(o):find(pattern, 1, true) then
			return true
		end
	end
	return false
end

function Mock.countInstances()
	return #PlayerGui:GetDescendants()
end

function Mock.moduleProxy(name)
	return setmetatable({ __name = name }, { __index = function(t, k)
		if k == "WaitForChild" or k == "FindFirstChild" then
			return function(_, n)
				return Mock.moduleProxy(n)
			end
		end
		if k == "Parent" then
			return Mock.moduleProxy("Parent")
		end
		return Mock.moduleProxy(k)
	end })
end

-- сериализация дерева UI для рендера
local KEEP = {
	Size = true, Position = true, AnchorPoint = true, BackgroundColor3 = true, BackgroundTransparency = true,
	Text = true, TextColor3 = true, TextSize = true, Font = true, TextXAlignment = true, TextYAlignment = true,
	TextWrapped = true, Visible = true, ZIndex = true, LayoutOrder = true, ClipsDescendants = true, RichText = true,
	Padding = true, FillDirection = true, HorizontalAlignment = true, AutomaticSize = true, TextTransparency = true,
	PaddingLeft = true, PaddingRight = true, PaddingTop = true, PaddingBottom = true, Rotation = true,
	CornerRadius = true, ApplyStrokeMode = true, TextScaled = true, MaxTextSize = true, Color = true, Thickness = true, Transparency = true, Enabled = true,
}
function Mock.dumpTree(o, idx)
	local node = { class = rawget(o, "ClassName"), props = {}, children = {}, idx = idx or 0 }
	for k, v in pairs(rawget(o, "_props")) do
		if KEEP[k] then
			if type(v) == "table" and rawget(v, "__path") then
				node.props[k] = tostring(v)
			else
				node.props[k] = v
			end
		end
	end
	for i, c in ipairs(rawget(o, "_children")) do
		node.children[i] = Mock.dumpTree(c, i)
	end
	return node
end

function Mock.snap(name)
	if render_png then
		render_png(Mock.dumpTree(Mock.playerGui), name)
	end
end

return Mock

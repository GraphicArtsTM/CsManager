-- UI: компоненты интерфейса (тёмная тема менеджера)
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local UI = {}

-- палитра «AAA Slate»: тёмный сине-графитовый, стеклянные панели, бирюзовый акцент, оранжевое действие
UI.C = {
	bg = Color3.fromRGB(10, 15, 24),
	bg2 = Color3.fromRGB(15, 21, 32),
	panel = Color3.fromRGB(21, 29, 43),
	panel2 = Color3.fromRGB(33, 43, 60),
	row = Color3.fromRGB(28, 37, 53),
	rowAlt = Color3.fromRGB(23, 31, 46),
	hover = Color3.fromRGB(44, 56, 76),
	line = Color3.fromRGB(58, 70, 92),
	text = Color3.fromRGB(240, 243, 248),
	sub = Color3.fromRGB(148, 160, 182),
	dim = Color3.fromRGB(100, 112, 134),
	green = Color3.fromRGB(46, 196, 120),
	greenD = Color3.fromRGB(30, 128, 84),
	blue = Color3.fromRGB(46, 112, 206),
	blueL = Color3.fromRGB(110, 170, 240),
	orange = Color3.fromRGB(240, 132, 46),
	red = Color3.fromRGB(226, 70, 70),
	yellow = Color3.fromRGB(246, 196, 64),
	teal = Color3.fromRGB(64, 206, 214),
	star = Color3.fromRGB(250, 200, 50),
	starPot = Color3.fromRGB(64, 206, 170),
	T = Color3.fromRGB(240, 150, 46),
	CT = Color3.fromRGB(76, 140, 240),
	accent = Color3.fromRGB(78, 214, 226),
	accent2 = Color3.fromRGB(240, 132, 46),
	lime = Color3.fromRGB(78, 214, 226),
	glass = Color3.fromRGB(19, 27, 41),
	gold = Color3.fromRGB(246, 196, 64),
}
local C = UI.C

-- верхний регистр с поддержкой кириллицы (string.upper меняет только латиницу)
function UI.upper(s)
	s = string.upper(tostring(s or ""))
	s = s:gsub("\208([\176-\191])", function(c)
		return "\208" .. string.char(c:byte() - 32)
	end)
	s = s:gsub("\209([\128-\143])", function(c)
		return "\208" .. string.char(c:byte() + 32)
	end)
	s = s:gsub("\209\145", "\208\129")
	return s
end

UI.FONT = Enum.Font.GothamMedium
UI.BOLD = Enum.Font.GothamBold
UI.LIGHT = Enum.Font.Gotham

function UI.rgb(t)
	if typeof(t) == "Color3" then
		return t
	end
	if type(t) == "table" then
		return Color3.fromRGB(t[1] or 128, t[2] or 128, t[3] or 128)
	end
	return C.sub
end

function UI.make(class, props, children)
	local inst = Instance.new(class)
	local parent = nil
	for k, v in pairs(props or {}) do
		if k == "Parent" then
			parent = v
		else
			inst[k] = v
		end
	end
	for _, c in ipairs(children or {}) do
		c.Parent = inst
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end
local make = UI.make

function UI.corner(inst, r)
	make("UICorner", { CornerRadius = UDim.new(0, r or 6), Parent = inst })
	return inst
end

function UI.stroke(inst, color, th)
	make("UIStroke", { Color = color or C.line, Thickness = th or 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = inst })
	return inst
end

---------------------------------------------------------------------
-- Анимации и эффекты
---------------------------------------------------------------------
local EASE = Enum.EasingStyle
local DIR = Enum.EasingDirection
function UI.tween(inst, t, props, style, dir)
	local tw = TweenService:Create(inst, TweenInfo.new(t or 0.25, style or EASE.Quint, dir or DIR.Out), props)
	tw:Play()
	return tw
end

function UI.gradient(inst, c0, c1, rot, t0, t1)
	return make("UIGradient", {
		Color = ColorSequence.new(c0 or Color3.new(1, 1, 1), c1 or Color3.fromRGB(200, 200, 210)),
		Transparency = (t0 or t1) and NumberSequence.new(t0 or 0, t1 or 0) or nil,
		Rotation = rot or 90,
		Parent = inst,
	})
end

-- подсветка при наведении и «нажатие» (масштаб) для любых кнопок
function UI.hoverFx(b, radius)
	local glow = make("Frame", {
		Name = "Hover",
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = b.ZIndex,
		Parent = b,
	})
	make("UICorner", { CornerRadius = UDim.new(0, radius or 6), Parent = glow })
	local sc = make("UIScale", { Parent = b })
	b.MouseEnter:Connect(function()
		if b.Active then
			UI.tween(glow, 0.15, { BackgroundTransparency = 0.92 })
			UI.tween(sc, 0.18, { Scale = 1.015 })
		end
	end)
	b.MouseLeave:Connect(function()
		UI.tween(glow, 0.2, { BackgroundTransparency = 1 })
		UI.tween(sc, 0.2, { Scale = 1 })
	end)
	b.MouseButton1Down:Connect(function()
		if b.Active then
			UI.tween(sc, 0.08, { Scale = 0.98 })
		end
	end)
	b.MouseButton1Up:Connect(function()
		UI.tween(sc, 0.18, { Scale = 1 }, EASE.Back)
	end)
	return b
end

-- бегущий блик по кнопке (для главных действий)
function UI.shine(b)
	local f = make("Frame", {
		Name = "Shine",
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		ZIndex = b.ZIndex,
		ClipsDescendants = true,
		Parent = b,
	})
	make("UICorner", { CornerRadius = UDim.new(0, 6), Parent = f })
	local g = make("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.42, 1),
			NumberSequenceKeypoint.new(0.5, 0.7),
			NumberSequenceKeypoint.new(0.58, 1),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Rotation = 20,
		Offset = Vector2.new(-1, 0),
		Parent = f,
	})
	TweenService:Create(g, TweenInfo.new(1.4, EASE.Sine, DIR.InOut, -1, false, 1.6), { Offset = Vector2.new(1, 0) }):Play()
	return f
end

-- появление: сдвиг + проявление (через вуаль поверх)
function UI.slideIn(inst, dx, dy, delay)
	local base = inst.Position
	inst.Position = UDim2.new(base.X.Scale, base.X.Offset + (dx or 0), base.Y.Scale, base.Y.Offset + (dy or 16))
	-- задержка встроена в твин: элемент ждёт на месте сдвига, затем выезжает
	TweenService:Create(inst, TweenInfo.new(0.42, EASE.Quint, DIR.Out, 0, false, delay or 0), { Position = base }):Play()
end

-- мягкое свечение-пятно (для фонов)
function UI.blob(parent, pos, size, color, transparency)
	local f = make("Frame", {
		Position = pos,
		Size = size,
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = color,
		BackgroundTransparency = transparency or 0.82,
		BorderSizePixel = 0,
		Parent = parent,
	})
	make("UICorner", { CornerRadius = UDim.new(1, 0), Parent = f })
	return f
end

function UI.pad(inst, p)
	make("UIPadding", { PaddingLeft = UDim.new(0, p), PaddingRight = UDim.new(0, p), PaddingTop = UDim.new(0, p), PaddingBottom = UDim.new(0, p), Parent = inst })
	return inst
end

function UI.clear(inst)
	for _, c in ipairs(inst:GetChildren()) do
		c:Destroy()
	end
end

function UI.frame(parent, pos, size, color, props)
	local f = make("Frame", {
		Position = pos or UDim2.new(),
		Size = size or UDim2.new(1, 0, 1, 0),
		BackgroundColor3 = color or C.panel,
		BackgroundTransparency = color and 0 or 1,
		BorderSizePixel = 0,
		Parent = parent,
	})
	if props then
		for k, v in pairs(props) do
			f[k] = v
		end
	end
	return f
end

function UI.text(parent, text, pos, size, props)
	local t = make("TextLabel", {
		Position = pos or UDim2.new(),
		Size = size or UDim2.new(1, 0, 0, 20),
		BackgroundTransparency = 1,
		Text = tostring(text or ""),
		TextColor3 = C.text,
		Font = UI.FONT,
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = parent,
	})
	if props then
		for k, v in pairs(props) do
			t[k] = v
		end
	end
	return t
end

function UI.title(parent, text, pos, size)
	return UI.text(parent, UI.upper(text), pos, size or UDim2.new(1, 0, 0, 18), { Font = UI.BOLD, TextSize = 12, TextColor3 = C.text })
end

-- кнопка
function UI.button(parent, text, pos, size, color, onClick, props)
	local b = make("TextButton", {
		Position = pos or UDim2.new(),
		Size = size or UDim2.new(0, 120, 0, 30),
		BackgroundColor3 = color or C.blue,
		BorderSizePixel = 0,
		AutoButtonColor = true,
		Text = text or "",
		TextColor3 = C.text,
		Font = UI.FONT,
		TextSize = 14,
		Parent = parent,
	})
	UI.corner(b, 8)
	UI.gradient(b, Color3.new(1, 1, 1), Color3.fromRGB(206, 212, 226), 90)
	b.AutoButtonColor = false
	if props then
		for k, v in pairs(props) do
			b[k] = v
		end
	end
	UI.hoverFx(b, 8)
	if onClick then
		b.MouseButton1Click:Connect(function()
			if b.Active then
				onClick(b)
			end
		end)
	end
	return b
end

local function childOf(inst, cls)
	for _, c in ipairs(inst:GetChildren()) do
		if c:IsA(cls) then
			return c
		end
	end
	return nil
end

-- белая кнопка-«таблетка» (как «Начать карьеру ›»)
function UI.pill(parent, text, pos, size, onClick)
	local b = UI.button(parent, text, pos, size, Color3.fromRGB(244, 246, 250), onClick, { Font = UI.BOLD, TextSize = 15, TextColor3 = Color3.fromRGB(14, 18, 28) })
	childOf(b, "UICorner").CornerRadius = UDim.new(1, 0)
	return b
end

-- главное действие: оранжевый градиент со светлой кромкой
function UI.cta(parent, text, pos, size, onClick, color)
	local b = UI.button(parent, text, pos, size, color or C.orange, onClick, { Font = UI.BOLD, TextSize = 16 })
	local g = childOf(b, "UIGradient")
	if g then
		g.Color = ColorSequence.new(Color3.fromRGB(255, 236, 200), Color3.fromRGB(214, 150, 120))
	end
	make("UIStroke", { Color = Color3.fromRGB(255, 214, 170), Thickness = 1, Transparency = 0.45, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = b })
	return b
end

function UI.setEnabled(btn, on)
	btn.Active = on
	btn.AutoButtonColor = on
	btn.TextTransparency = on and 0 or 0.5
	btn.BackgroundTransparency = on and 0 or 0.5
end

function UI.panel(parent, pos, size, titleText)
	local p = UI.frame(parent, pos, size, C.glass)
	p.BackgroundTransparency = 0.1
	UI.corner(p, 10)
	UI.gradient(p, Color3.fromRGB(255, 255, 255), Color3.fromRGB(214, 220, 232), 90)
	make("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 1, Transparency = 0.9, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = p })
	local content = p
	if titleText then
		UI.title(p, titleText, UDim2.new(0, 14, 0, 6), UDim2.new(1, -28, 0, 18))
		content = UI.frame(p, UDim2.new(0, 0, 0, 28), UDim2.new(1, 0, 1, -28))
	end
	return p, content
end

-- полоса
function UI.bar(parent, frac, color, pos, size, bg)
	local b = UI.frame(parent, pos, size or UDim2.new(1, 0, 0, 6), bg or C.bg2)
	UI.corner(b, 3)
	local fill = UI.frame(b, UDim2.new(), UDim2.new(math.clamp(frac or 0, 0, 1), 0, 1, 0), color or C.green)
	UI.corner(fill, 3)
	return b, fill
end

-- звёзды
function UI.stars(parent, value, pos, size, color, dimColor)
	size = size or 14
	local holder = UI.frame(parent, pos, UDim2.new(0, size * 5, 0, size))
	value = math.clamp(value or 0, 0, 5)
	for i = 1, 5 do
		local base = UI.text(holder, "★", UDim2.new(0, (i - 1) * size, 0, 0), UDim2.new(0, size, 0, size), {
			TextColor3 = dimColor or C.line,
			TextSize = size,
			TextXAlignment = Enum.TextXAlignment.Center,
			Font = UI.LIGHT,
		})
		local fillFrac = math.clamp(value - (i - 1), 0, 1)
		if fillFrac > 0 then
			local clip = UI.frame(holder, UDim2.new(0, (i - 1) * size, 0, 0), UDim2.new(0, size * fillFrac, 0, size))
			clip.ClipsDescendants = true
			UI.text(clip, "★", UDim2.new(), UDim2.new(0, size, 0, size), {
				TextColor3 = color or C.star,
				TextSize = size,
				TextXAlignment = Enum.TextXAlignment.Center,
				Font = UI.LIGHT,
			})
		end
		base.ZIndex = holder.ZIndex
	end
	return holder
end

-- диапазон звёзд {lo, hi}
function UI.starRange(parent, r, pos, size, color)
	size = size or 14
	if type(r) == "number" then
		r = { lo = r, hi = r }
	end
	r = r or { lo = 0, hi = 0 }
	local holder = UI.frame(parent, pos, UDim2.new(0, size * 5, 0, size))
	if r.hi > r.lo then
		local base = color or C.star
		UI.stars(holder, r.hi, UDim2.new(), size, base:Lerp(C.panel, 0.6))
	end
	local s = UI.stars(holder, r.lo, UDim2.new(), size, color or C.star, C.line)
	s.BackgroundTransparency = 1
	if r.hi > r.lo then
		for _, ch in ipairs(s:GetChildren()) do
			if ch:IsA("TextLabel") then
				ch.TextTransparency = 1
			end
		end
	end
	return holder
end

-- значок страны и эмблема команды
local Art = require(script.Parent:WaitForChild("Art"))
UI.Art = Art
function UI.flag(parent, code, pos, w, h)
	return Art.flag(parent, code, pos, w or 24, h or 16)
end

function UI.teamBadge(parent, team, pos, size)
	return Art.emblem(parent, team, pos, size)
end

function UI.avatar(parent, params, pos, size, bg)
	return Art.avatar(parent, params, pos, size, bg)
end

-- прокручиваемый список
function UI.scroll(parent, pos, size, padding)
	local s = make("ScrollingFrame", {
		Position = pos or UDim2.new(),
		Size = size or UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = C.line,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Parent = parent,
	})
	make("UIListLayout", { Padding = UDim.new(0, padding or 2), SortOrder = Enum.SortOrder.LayoutOrder, Parent = s })
	return s
end

-- таблица: columns = { {name, w, key|fn, align, kind} }, rows = массив
function UI.table(parent, pos, size, columns, rows, opts)
	opts = opts or {}
	local rh = opts.rowHeight or 26
	local holder = UI.frame(parent, pos, size)
	local header = UI.frame(holder, UDim2.new(), UDim2.new(1, 0, 0, 24))
	local x = 8
	for _, col in ipairs(columns) do
		UI.text(header, UI.upper(col.name or ""), UDim2.new(0, x, 0, 0), UDim2.new(0, col.w - 4, 1, 0), {
			TextSize = 11,
			Font = UI.BOLD,
			TextColor3 = C.sub,
			TextXAlignment = col.align == "c" and Enum.TextXAlignment.Center or (col.align == "r" and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left),
		})
		x = x + col.w
	end
	local list = UI.scroll(holder, UDim2.new(0, 0, 0, 26), UDim2.new(1, 0, 1, -26), 1)
	for i, row in ipairs(rows) do
		local r = make("TextButton", {
			Size = UDim2.new(1, -8, 0, rh),
			BackgroundColor3 = (row._highlight and C.blue:Lerp(C.row, 0.55)) or ((i % 2 == 0) and C.rowAlt or C.row),
			BorderSizePixel = 0,
			AutoButtonColor = opts.onClick ~= nil,
			Text = "",
			LayoutOrder = i,
			Parent = list,
		})
		UI.corner(r, 4)
		if opts.onClick then
			r.AutoButtonColor = false
			UI.hoverFx(r, 4)
		end
		local cx = 8
		for _, col in ipairs(columns) do
			local cell = UI.frame(r, UDim2.new(0, cx, 0, 0), UDim2.new(0, col.w - 4, 1, 0))
			if col.render then
				col.render(cell, row, i)
			else
				local v
				if type(col.key) == "function" then
					v = col.key(row, i)
				else
					v = row[col.key]
				end
				UI.text(cell, v == nil and "-" or tostring(v), UDim2.new(), UDim2.new(1, 0, 1, 0), {
					TextSize = 13,
					TextColor3 = col.color and col.color(row) or C.text,
					TextXAlignment = col.align == "c" and Enum.TextXAlignment.Center or (col.align == "r" and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left),
				})
			end
			cx = cx + col.w
		end
		if opts.onClick then
			r.MouseButton1Click:Connect(function()
				opts.onClick(row, i)
			end)
		end
	end
	if #rows == 0 then
		UI.text(list, opts.empty or "Нет данных", nil, UDim2.new(1, 0, 0, 40), { TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Center })
	end
	return holder, list
end

---------------------------------------------------------------------
-- Всплывающие элементы (модалки, выпадающие списки, тосты)
---------------------------------------------------------------------
UI.overlayRoot = nil -- задаётся App

function UI.dropdown(parent, options, current, onChange, pos, size, props)
	local function nameOf(id)
		for _, o in ipairs(options) do
			if o.id == id then
				return o.name
			end
		end
		return tostring(id)
	end
	local btn = UI.button(parent, nameOf(current) .. "  ▾", pos, size or UDim2.new(0, 160, 0, 26), C.panel2, nil, { TextSize = 13 })
	if props then
		for k, v in pairs(props) do
			btn[k] = v
		end
	end
	btn.MouseButton1Click:Connect(function()
		local root = UI.overlayRoot
		local blocker = make("TextButton", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = "", ZIndex = 50, Parent = root })
		local abs = btn.AbsolutePosition - root.AbsolutePosition
		local scale = root.AbsoluteSize.X / 1280
		local h = math.min(#options * 26 + 4, 300)
		local list = make("ScrollingFrame", {
			Position = UDim2.new(0, abs.X / scale, 0, (abs.Y + btn.AbsoluteSize.Y) / scale + 2),
			Size = UDim2.new(0, math.max(btn.AbsoluteSize.X / scale, 160), 0, h),
			BackgroundColor3 = C.panel2,
			BorderSizePixel = 0,
			ScrollBarThickness = 4,
			CanvasSize = UDim2.new(0, 0, 0, #options * 26 + 4),
			ZIndex = 51,
			Parent = root,
		})
		if list.AbsolutePosition.Y + list.AbsoluteSize.Y > root.AbsolutePosition.Y + root.AbsoluteSize.Y then
			list.Position = UDim2.new(0, abs.X / scale, 0, abs.Y / scale - h - 2)
		end
		UI.stroke(list, C.line)
		make("UIListLayout", { Parent = list })
		for _, o in ipairs(options) do
			local it = make("TextButton", {
				Size = UDim2.new(1, 0, 0, 26),
				BackgroundColor3 = o.id == current and C.blue or C.panel2,
				BorderSizePixel = 0,
				Text = "  " .. o.name,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = C.text,
				Font = UI.FONT,
				TextSize = 13,
				ZIndex = 52,
				Parent = list,
			})
			it.MouseButton1Click:Connect(function()
				blocker:Destroy()
				list:Destroy()
				current = o.id
				btn.Text = o.name .. "  ▾"
				if onChange then
					onChange(o.id)
				end
			end)
		end
		blocker.MouseButton1Click:Connect(function()
			blocker:Destroy()
			list:Destroy()
		end)
	end)
	return btn
end

function UI.modal(titleText, w, h)
	local root = UI.overlayRoot
	local shade = make("TextButton", {
		Name = "ModalShade",
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundColor3 = Color3.fromRGB(4, 5, 14),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
		ZIndex = 30,
		Parent = root,
	})
	UI.tween(shade, 0.25, { BackgroundTransparency = 0.35 })
	local box = UI.frame(shade, UDim2.new(0.5, -w / 2, 0.5, -h / 2), UDim2.new(0, w, 0, h), C.panel)
	box.ZIndex = 31
	UI.corner(box, 12)
	UI.gradient(box, Color3.new(1, 1, 1), Color3.fromRGB(206, 212, 226), 90)
	make("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 1, Transparency = 0.86, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = box })
	local headLine = UI.frame(box, UDim2.new(0, 16, 0, 40), UDim2.new(1, -32, 0, 1), Color3.new(1, 1, 1))
	headLine.BackgroundTransparency = 0.88
	headLine.ZIndex = 32
	UI.text(box, UI.upper(titleText or ""), UDim2.new(0, 16, 0, 8), UDim2.new(1, -60, 0, 26), { Font = UI.BOLD, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, -32, 0, 26), ZIndex = 32 })
	local pop = make("UIScale", { Scale = 0.94, Parent = box })
	UI.tween(pop, 0.28, { Scale = 1 })
	local close = function()
		shade:Destroy()
	end
	local x = UI.button(box, "✕", UDim2.new(1, -36, 0, 8), UDim2.new(0, 26, 0, 26), C.panel2, close)
	x.ZIndex = 32
	local content = UI.frame(box, UDim2.new(0, 16, 0, 50), UDim2.new(1, -32, 1, -62))
	-- поднять ZIndex всех потомков
	content.DescendantAdded:Connect(function(d)
		if d:IsA("GuiObject") then
			d.ZIndex = math.max(d.ZIndex, 32)
		end
	end)
	content.ZIndex = 32
	return content, close, box
end

local SharedUtil = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Util"))
function UI.money(n)
	return SharedUtil.money(n)
end

-- флажок: возвращает кнопку; onChange(newValue)
function UI.checkbox(parent, label, value, onChange, pos, width)
	local b = make("TextButton", {
		Position = pos or UDim2.new(),
		Size = UDim2.new(0, width or 180, 0, 22),
		BackgroundTransparency = 1,
		Text = "",
		Parent = parent,
	})
	local box = UI.frame(b, UDim2.new(0, 0, 0, 3), UDim2.new(0, 16, 0, 16), value and C.blue or C.bg2)
	UI.corner(box, 3)
	UI.stroke(box, C.line)
	local mark = UI.text(box, value and "✓" or "", UDim2.new(), UDim2.new(1, 0, 1, 0), { TextSize = 12, Font = UI.BOLD, TextXAlignment = Enum.TextXAlignment.Center })
	UI.text(b, label, UDim2.new(0, 24, 0, 0), UDim2.new(1, -24, 1, 0), { TextSize = 12 })
	b.MouseButton1Click:Connect(function()
		value = not value
		box.BackgroundColor3 = value and C.blue or C.bg2
		mark.Text = value and "✓" or ""
		if onChange then
			onChange(value)
		end
	end)
	return b
end

-- итог сделки: { title, rows = {{label, amount}}, total, balance }
function UI.dealSummary(sum, onClose)
	local content, close = UI.modal("Сделка заключена", 460, 300)
	UI.text(content, sum.title or "", UDim2.new(), UDim2.new(1, 0, 0, 28), { Font = UI.BOLD, TextSize = 17, TextXAlignment = Enum.TextXAlignment.Center })
	local y = 44
	for _, r in ipairs(sum.rows or {}) do
		UI.text(content, UI.upper(r[1]), UDim2.new(0, 20, 0, y), UDim2.new(0.6, 0, 0, 18), { TextSize = 11, TextColor3 = C.sub })
		UI.text(content, (r[2] > 0 and "+" or "") .. UI.money(r[2]), UDim2.new(0.6, 0, 0, y), UDim2.new(0.4, -20, 0, 18), { TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = r[2] < 0 and C.red or C.green })
		y = y + 24
	end
	UI.text(content, "ИТОГО", UDim2.new(0, 0, 0, y + 10), UDim2.new(1, 0, 0, 16), { TextSize = 11, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Center })
	UI.text(content, UI.money(sum.total or 0), UDim2.new(0, 0, 0, y + 26), UDim2.new(1, 0, 0, 20), { TextSize = 14, Font = UI.BOLD, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = (sum.total or 0) < 0 and C.red or C.green })
	UI.text(content, "НОВЫЙ БАЛАНС", UDim2.new(0, 0, 0, y + 54), UDim2.new(1, 0, 0, 16), { TextSize = 11, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Center })
	UI.text(content, UI.money(sum.balance or 0), UDim2.new(0, 0, 0, y + 70), UDim2.new(1, 0, 0, 22), { TextSize = 16, Font = UI.BOLD, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = (sum.balance or 0) >= 0 and C.green or C.red })
	UI.button(content, "Продолжить", UDim2.new(0, 0, 1, -34), UDim2.new(1, 0, 0, 32), C.blue, function()
		close()
		if onClose then
			onClose()
		end
	end)
end

function UI.alert(text, title)
	local content, close = UI.modal(title or "Внимание", 460, 180)
	UI.text(content, text, UDim2.new(), UDim2.new(1, 0, 0, 80), { TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, TextTruncate = Enum.TextTruncate.None })
	UI.button(content, "Понятно", UDim2.new(0.5, -80, 1, -34), UDim2.new(0, 160, 0, 34), C.green, close)
end

function UI.confirm(text, onYes, yesText)
	local content, close = UI.modal("Подтверждение", 440, 190)
	UI.text(content, text, UDim2.new(), UDim2.new(1, 0, 0, 80), { TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, TextTruncate = Enum.TextTruncate.None })
	UI.button(content, "Отмена", UDim2.new(0, 0, 1, -34), UDim2.new(0.48, 0, 0, 34), C.panel2, close)
	UI.button(content, yesText or "Да", UDim2.new(0.52, 0, 1, -34), UDim2.new(0.48, 0, 0, 34), C.green, function()
		close()
		onYes()
	end)
end

function UI.toast(text, color)
	local root = UI.overlayRoot
	if not root then
		return
	end
	local t = UI.frame(root, UDim2.new(0.5, -260, 0, 64), UDim2.new(0, 520, 0, 42), color or C.panel2)
	t.ZIndex = 80
	UI.corner(t, 10)
	UI.gradient(t, Color3.new(1, 1, 1), Color3.fromRGB(206, 212, 226), 90)
	make("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 1, Transparency = 0.85, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = t })
	local edge = UI.frame(t, UDim2.new(0, 0, 0, 0), UDim2.new(0, 5, 1, 0), C.accent)
	edge.ZIndex = 81
	UI.corner(edge, 3)
	UI.slideIn(t, 0, -24)
	local lbl = UI.text(t, text, UDim2.new(0, 14, 0, 0), UDim2.new(1, -26, 1, 0), { TextXAlignment = Enum.TextXAlignment.Center, TextWrapped = true, ZIndex = 81, Font = UI.BOLD })
	lbl.TextTruncate = Enum.TextTruncate.None
	task.delay(2.6, function()
		if t.Parent then
			local tw = TweenService:Create(t, TweenInfo.new(0.3), { BackgroundTransparency = 1 })
			TweenService:Create(lbl, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
			tw:Play()
			tw.Completed:Wait()
			t:Destroy()
		end
	end)
end

function UI.input(parent, placeholder, pos, size, text)
	local box = make("TextBox", {
		Position = pos,
		Size = size or UDim2.new(0, 200, 0, 28),
		BackgroundColor3 = C.bg2,
		BorderSizePixel = 0,
		PlaceholderText = placeholder or "",
		PlaceholderColor3 = C.dim,
		Text = text or "",
		TextColor3 = C.text,
		Font = UI.FONT,
		TextSize = 14,
		ClearTextOnFocus = false,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = parent,
	})
	UI.corner(box, 4)
	UI.pad(box, 6)
	return box
end

-- значение навыка с цветом (диапазон lo-hi)
function UI.skillBox(parent, r, pos, size)
	local v = (r.lo + r.hi) / 2
	local col
	if v >= 16 then
		col = Color3.fromRGB(40, 150, 110)
	elseif v >= 12 then
		col = Color3.fromRGB(46, 120, 140)
	elseif v >= 8 then
		col = Color3.fromRGB(60, 90, 140)
	elseif v >= 5 then
		col = Color3.fromRGB(110, 110, 120)
	else
		col = Color3.fromRGB(200, 90, 40)
	end
	local f = UI.frame(parent, pos, size or UDim2.new(0, 90, 0, 22), col)
	UI.corner(f, 3)
	UI.text(f, r.lo == r.hi and tostring(r.lo) or (r.lo .. " - " .. r.hi), UDim2.new(0, 8, 0, 0), UDim2.new(1, -16, 1, 0), { TextSize = 13, Font = UI.BOLD })
	return f
end

function UI.moneyColor(n)
	return (n or 0) >= 0 and C.green or C.red
end

function UI.isTouch()
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

return UI

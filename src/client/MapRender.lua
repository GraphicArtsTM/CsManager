-- MapRender: отрисовка карты (вид сверху) в Frame с координатами 0..100
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Maps = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Maps"))

local MapRender = {}

local function rgb(t, mul)
	mul = mul or 1
	return Color3.fromRGB(math.clamp(t[1] * mul, 0, 255), math.clamp(t[2] * mul, 0, 255), math.clamp(t[3] * mul, 0, 255))
end

local function rect(parent, r, color, z, transparency)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color
	f.BackgroundTransparency = transparency or 0
	f.Position = UDim2.new(r.x1 / 100, 0, r.y1 / 100, 0)
	f.Size = UDim2.new((r.x2 - r.x1) / 100, 0, (r.y2 - r.y1) / 100, 0)
	f.ZIndex = z or 1
	f.Parent = parent
	return f
end

-- opts: { labels = bool, labelSize = number, baseZ = number }
function MapRender.draw(frame, mapId, opts)
	opts = opts or {}
	local z = opts.baseZ or 1
	local m = Maps.get(mapId)
	frame.BackgroundColor3 = rgb(m.wall)
	frame.BackgroundTransparency = 0
	frame.ClipsDescendants = true
	-- тени стен
	for _, r in ipairs(m.corridors) do
		rect(frame, { x1 = r.x1 + 0.6, y1 = r.y1 + 0.8, x2 = r.x2 + 0.6, y2 = r.y2 + 0.8 }, rgb(m.wall, 0.75), z)
	end
	for _, r in ipairs(m.rooms) do
		rect(frame, { x1 = r.x1 + 0.6, y1 = r.y1 + 0.8, x2 = r.x2 + 0.6, y2 = r.y2 + 0.8 }, rgb(m.wall, 0.75), z)
	end
	for _, r in ipairs(m.corridors) do
		rect(frame, r, rgb(m.floor, 0.94), z + 1)
	end
	for _, r in ipairs(m.rooms) do
		local col = rgb(m.floor)
		if r.id == "TS" then
			col = rgb(m.floor, 1.0):Lerp(Color3.fromRGB(232, 150, 40), 0.12)
		elseif r.id == "CTS" then
			col = rgb(m.floor, 1.0):Lerp(Color3.fromRGB(70, 130, 220), 0.12)
		end
		local f = rect(frame, r, col, z + 2)
		if r.site then
			local inner = rect(frame, { x1 = r.x1 + 1, y1 = r.y1 + 1, x2 = r.x2 - 1, y2 = r.y2 - 1 }, rgb(m.siteColor), z + 2, 0.82)
			local lbl = Instance.new("TextLabel")
			lbl.BackgroundTransparency = 1
			lbl.Size = UDim2.new(1, 0, 1, 0)
			lbl.Text = r.site
			lbl.Font = Enum.Font.GothamBold
			lbl.TextScaled = true
			lbl.TextColor3 = rgb(m.siteColor)
			lbl.TextTransparency = 0.35
			lbl.ZIndex = z + 3
			lbl.Parent = inner
			local c = Instance.new("UITextSizeConstraint")
			c.MaxTextSize = opts.siteSize or 48
			c.Parent = lbl
		end
		if opts.labels and not r.site then
			local lbl = Instance.new("TextLabel")
			lbl.BackgroundTransparency = 1
			lbl.Size = UDim2.new(1, 0, 1, 0)
			lbl.Text = r.label or ""
			lbl.Font = Enum.Font.Gotham
			lbl.TextSize = opts.labelSize or 10
			lbl.TextColor3 = rgb(m.wall, 0.9)
			lbl.TextTransparency = 0.3
			lbl.TextWrapped = true
			lbl.ZIndex = z + 3
			lbl.Parent = f
		end
	end
	return m
end

function MapRender.node(mapId, id)
	local m = Maps.get(mapId)
	return m.nodes[id]
end

return MapRender

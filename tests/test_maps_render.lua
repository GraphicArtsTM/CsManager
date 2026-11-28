-- Предпросмотр карт: общий лист и каждая карта крупно (через render_harness.py)
local Mock = dofile(ROOT .. "/tests/roblox_mock.lua")
local MapRender = assert(loadfile(ROOT .. "/src/client/MapRender.lua"))()
local Maps = assert(loadfile(ROOT .. "/src/shared/Maps.lua"))()
local gui = Instance.new("ScreenGui")
gui.Parent = Mock.playerGui
local function newRoot()
	for _, c in ipairs(gui:GetChildren()) do
		c:Destroy()
	end
	local root = Instance.new("Frame")
	root.Size = UDim2.new(0, 1280, 0, 720)
	root.BackgroundColor3 = Color3.fromRGB(20, 24, 30)
	root.Parent = gui
	return root
end
local function label(parent, text, x, y, w)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Position = UDim2.new(0, x, 0, y)
	t.Size = UDim2.new(0, w, 0, 20)
	t.Text = text
	t.TextColor3 = Color3.fromRGB(230, 234, 240)
	t.TextSize = 14
	t.Font = Enum.Font.GothamBold
	t.Parent = parent
end
-- лист всех карт
local root = newRoot()
for i, id in ipairs(Maps.IDS) do
	local col, row = (i - 1) % 4, math.floor((i - 1) / 4)
	local f = Instance.new("Frame")
	f.Position = UDim2.new(0, 10 + col * 318, 0, 26 + row * 350)
	f.Size = UDim2.new(0, 310, 0, 310)
	f.Parent = root
	MapRender.draw(f, id, { labels = false, siteSize = 30 })
	label(root, Maps.name(id), 10 + col * 318, 4 + row * 350, 310)
end
Mock.snap("maps_all.png")
for _, id in ipairs(Maps.IDS) do
	local r = newRoot()
	local f = Instance.new("Frame")
	f.Position = UDim2.new(0, 290, 0, 10)
	f.Size = UDim2.new(0, 700, 0, 700)
	f.Parent = r
	MapRender.draw(f, id, { labels = true, labelSize = 11, siteSize = 70 })
	label(r, Maps.name(id), 10, 10, 270)
	label(r, Maps.get(id).theme or "", 10, 34, 270)
	Mock.snap("map_" .. id .. ".png")
end
print("maps done")

-- Проверка карт: обязательные узлы, связность, позиции защиты, пол и прямая видимость
local Maps = require(script.Parent.Maps)
local REQUIRED = { "TS", "CTS", "A", "B", "AApp", "BApp", "MidT", "MidCT" }
local problems = 0
local function fail(msg)
	problems = problems + 1
	print("MAP PROBLEM:", msg)
end
assert(#Maps.IDS == 7, "в пуле должно быть 7 карт")
for _, id in ipairs(Maps.IDS) do
	local m = Maps.get(id)
	for _, n in ipairs(REQUIRED) do
		if not m.nodes[n] then
			fail(id .. ": нет узла " .. n)
		end
	end
	for slot, node in pairs(m.def) do
		if not m.nodes[node] then
			fail(id .. ": позиция " .. slot .. " ссылается на несуществующий узел " .. node)
		end
	end
	local count = 0
	for nid, n in pairs(m.nodes) do
		count = count + 1
		if n.x - n.w / 2 < 0 or n.x + n.w / 2 > 100 or n.y - n.h / 2 < 0 or n.y + n.h / 2 > 100 then
			fail(id .. ": узел " .. nid .. " выходит за границы карты")
		end
		if not Maps.onFloor(m, n.x, n.y) then
			fail(id .. ": центр узла " .. nid .. " не на полу")
		end
		-- достижимость из обоих спавнов
		for _, from in ipairs({ "TS", "CTS" }) do
			local path, len = Maps.path(m, from, nid)
			if nid ~= from and (not len or len == math.huge) then
				fail(id .. ": узел " .. nid .. " недостижим из " .. from)
			end
		end
	end
	if count < 14 then
		fail(id .. ": слишком простая карта (" .. count .. " узлов)")
	end
	-- у каждого плента минимум 3 входа
	for _, site in ipairs({ "A", "B" }) do
		if #m.adj[site] < 3 then
			fail(id .. ": у плента " .. site .. " меньше 3 входов")
		end
	end
	-- путь по полилинии целиком лежит на полу
	for _, pair in ipairs({ { "TS", "A" }, { "TS", "B" }, { "CTS", "A" }, { "CTS", "B" }, { "TS", "MidCT" } }) do
		local pts = Maps.polyline(m, (Maps.path(m, pair[1], pair[2])))
		for i = 1, #pts - 1 do
			local a, b = pts[i], pts[i + 1]
			for k = 0, 10 do
				local x, y = a[1] + (b[1] - a[1]) * k / 10, a[2] + (b[2] - a[2]) * k / 10
				if not Maps.onFloor(m, x, y) then
					fail(id .. ": путь " .. pair[1] .. "→" .. pair[2] .. " выходит из пола")
					break
				end
			end
		end
	end
	print(id, Maps.name(id), "узлов", count, "декора", #m.props, "баланс", m.tBias)
end
assert(problems == 0, "проблем с картами: " .. problems)
print("КАРТЫ В ПОРЯДКЕ")

-- Util: общие вспомогательные функции (совместимо с Lua 5.1 / Luau)
local Util = {}

local floor = math.floor
local exp = math.exp
local unpackf = unpack or table.unpack

Util.unpack = unpackf

---------------------------------------------------------------------
-- Детерминированный генератор случайных чисел (Park–Miller LCG)
---------------------------------------------------------------------
local RNG = {}
RNG.__index = RNG

function Util.newRng(seed)
	seed = floor(tonumber(seed) or 1) % 2147483647
	if seed <= 0 then
		seed = seed + 2147483646
	end
	return setmetatable({ s = seed }, RNG)
end

function RNG:next()
	self.s = (self.s * 16807) % 2147483647
	return self.s
end

-- [0,1)
function RNG:float()
	return (self:next() - 1) / 2147483646
end

-- целое в [a,b]
function RNG:int(a, b)
	if b < a then
		a, b = b, a
	end
	return a + floor(self:float() * (b - a + 1))
end

function RNG:range(a, b)
	return a + self:float() * (b - a)
end

function RNG:chance(p)
	return self:float() < p
end

-- нормальное распределение (Box–Muller)
function RNG:normal(mean, sd)
	local u1 = math.max(self:float(), 1e-9)
	local u2 = self:float()
	local z = math.sqrt(-2 * math.log(u1)) * math.cos(2 * math.pi * u2)
	return (mean or 0) + z * (sd or 1)
end

function RNG:pick(list)
	if #list == 0 then
		return nil
	end
	return list[self:int(1, #list)]
end

-- выбор по весам: list = { {item, weight}, ... } или weights отдельным массивом
function RNG:weighted(items, weights)
	local total = 0
	for i = 1, #items do
		total = total + (weights[i] or 0)
	end
	if total <= 0 then
		return items[self:int(1, #items)], 1
	end
	local r = self:float() * total
	for i = 1, #items do
		r = r - (weights[i] or 0)
		if r <= 0 then
			return items[i], i
		end
	end
	return items[#items], #items
end

function RNG:shuffle(list)
	for i = #list, 2, -1 do
		local j = self:int(1, i)
		list[i], list[j] = list[j], list[i]
	end
	return list
end

---------------------------------------------------------------------
-- Математика
---------------------------------------------------------------------
function Util.clamp(x, a, b)
	if x < a then
		return a
	end
	if x > b then
		return b
	end
	return x
end

function Util.round(x, step)
	step = step or 1
	return floor(x / step + 0.5) * step
end

function Util.lerp(a, b, t)
	return a + (b - a) * t
end

function Util.logistic(x)
	return 1 / (1 + exp(-x))
end

function Util.dist(x1, y1, x2, y2)
	local dx, dy = x2 - x1, y2 - y1
	return math.sqrt(dx * dx + dy * dy)
end

---------------------------------------------------------------------
-- Таблицы
---------------------------------------------------------------------
function Util.find(list, value)
	for i = 1, #list do
		if list[i] == value then
			return i
		end
	end
	return nil
end

function Util.removeValue(list, value)
	local i = Util.find(list, value)
	if i then
		table.remove(list, i)
		return true
	end
	return false
end

function Util.copy(t)
	local r = {}
	for k, v in pairs(t) do
		r[k] = v
	end
	return r
end

function Util.deepCopy(t)
	if type(t) ~= "table" then
		return t
	end
	local r = {}
	for k, v in pairs(t) do
		r[k] = Util.deepCopy(v)
	end
	return r
end

function Util.keys(t)
	local r = {}
	for k in pairs(t) do
		r[#r + 1] = k
	end
	table.sort(r, function(a, b)
		return tostring(a) < tostring(b)
	end)
	return r
end

function Util.count(t)
	local n = 0
	for _ in pairs(t) do
		n = n + 1
	end
	return n
end

function Util.map(list, fn)
	local r = {}
	for i = 1, #list do
		r[i] = fn(list[i], i)
	end
	return r
end

function Util.filter(list, fn)
	local r = {}
	for i = 1, #list do
		if fn(list[i], i) then
			r[#r + 1] = list[i]
		end
	end
	return r
end

function Util.sum(list, fn)
	local s = 0
	for i = 1, #list do
		s = s + (fn and fn(list[i]) or list[i])
	end
	return s
end

function Util.avg(list, fn)
	if #list == 0 then
		return 0
	end
	return Util.sum(list, fn) / #list
end

function Util.sortBy(list, fn, desc)
	table.sort(list, function(a, b)
		local va, vb = fn(a), fn(b)
		if desc then
			return va > vb
		end
		return va < vb
	end)
	return list
end

function Util.slice(list, a, b)
	local r = {}
	b = math.min(b or #list, #list)
	for i = a, b do
		r[#r + 1] = list[i]
	end
	return r
end

function Util.split(s, sep)
	local r = {}
	local pattern = "([^" .. sep .. "]+)"
	for part in string.gmatch(s, pattern) do
		r[#r + 1] = part
	end
	return r
end

---------------------------------------------------------------------
-- Форматирование
---------------------------------------------------------------------
function Util.money(n)
	n = floor((n or 0) + 0.5)
	local neg = n < 0
	if neg then
		n = -n
	end
	local s = tostring(n)
	local out = ""
	while #s > 3 do
		out = "," .. string.sub(s, -3) .. out
		s = string.sub(s, 1, -4)
	end
	out = "$" .. s .. out
	if neg then
		out = "-" .. out
	end
	return out
end

function Util.shortMoney(n)
	local a = math.abs(n)
	local sign = n < 0 and "-" or ""
	if a >= 1000000 then
		return sign .. "$" .. string.format("%.1fM", a / 1000000)
	elseif a >= 1000 then
		return sign .. "$" .. string.format("%.0fK", a / 1000)
	end
	return sign .. "$" .. tostring(floor(a))
end

function Util.stars(value)
	-- value 0..5 с шагом 0.5 -> строка
	value = Util.clamp(Util.round(value or 0, 0.5), 0, 5)
	local full = floor(value)
	local half = (value - full) >= 0.5
	local s = string.rep("★", full)
	if half then
		s = s .. "½"
	end
	return s
end

return Util

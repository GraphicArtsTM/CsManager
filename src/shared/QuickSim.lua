-- QuickSim: быстрая статистическая симуляция матчей ИИ против ИИ
local Util = require(script.Parent.Util)

local QuickSim = {}

-- strength ~ 0..100. Возвращает счёт карты.
function QuickSim.map(rng, sA, sB)
	local a, b = 0, 0
	local streakA, streakB = 0, 0
	local diff = (sA - sB) / 9
	local round = 0
	local otBlock = 0
	while true do
		round = round + 1
		local mom = (math.min(streakA, 4) - math.min(streakB, 4)) * 0.06
		local p = Util.logistic(diff + mom + rng:normal(0, 0.25))
		if rng:float() < p then
			a = a + 1
			streakA = streakA + 1
			streakB = 0
		else
			b = b + 1
			streakB = streakB + 1
			streakA = 0
		end
		if round <= 24 then
			if a >= 13 or b >= 13 then
				break
			end
		else
			local base = 12 + 3 * otBlock
			if a >= base + 4 or b >= base + 4 then
				break
			end
			if a == base + 3 and b == base + 3 then
				otBlock = otBlock + 1
			end
		end
		if round > 90 then
			break
		end
	end
	return a, b
end

-- вероятность выиграть раунд при данной разнице сил (для прогнозов: делитель больше,
-- чем в симуляции, — учитывает разброс формы, тактики и случайность движка)
function QuickSim.roundProb(sA, sB)
	return Util.logistic((sA - sB) / 16)
end

-- вероятность выиграть карту с текущего счёта (a:b); овертайм — как серия раундов
function QuickSim.mapWinProb(sA, sB, a, b)
	local p = QuickSim.roundProb(sA, sB)
	a, b = a or 0, b or 0
	local ot = (p * p) / (p * p + (1 - p) * (1 - p))
	if a >= 12 and b >= 12 then
		if a > b then
			return p + (1 - p) * ot
		elseif b > a then
			return p * ot
		end
		return ot
	end
	local memo = {}
	local function f(x, y)
		if x >= 13 then
			return 1
		elseif y >= 13 then
			return 0
		elseif x == 12 and y == 12 then
			return ot
		end
		local key = x * 32 + y
		if memo[key] then
			return memo[key]
		end
		local v = p * f(x + 1, y) + (1 - p) * f(x, y + 1)
		memo[key] = v
		return v
	end
	return f(a, b)
end

-- вероятность выиграть серию: probs — вероятности по картам по порядку, won/lost — уже сыграно
function QuickSim.seriesWinProb(probs, need, won, lost)
	won, lost = won or 0, lost or 0
	local function f(i, w, l)
		if w >= need then
			return 1
		elseif l >= need then
			return 0
		end
		local q = probs[i] or 0.5
		return q * f(i + 1, w + 1, l) + (1 - q) * f(i + 1, w, l + 1)
	end
	return f(won + lost + 1, won, lost)
end

return QuickSim

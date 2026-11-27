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

return QuickSim

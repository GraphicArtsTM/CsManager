-- Ledger: годовой журнал переменных доходов и расходов организации пользователя
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Calendar = require(Shared.Calendar)

local Ledger = {}

Ledger.KEYS_IN = { { "prize", "Призовые" }, { "sponsorBonus", "Бонусы спонсоров" }, { "buyoutIn", "Продажа игроков" } }
Ledger.KEYS_OUT = { { "travel", "Перелёты" }, { "fees", "Взносы за участие" }, { "buyoutOut", "Выкупы игроков" }, { "signOn", "Бонусы за подпись" }, { "facilities", "Улучшение базы" } }

function Ledger.add(save, key, amount)
	if not amount or amount == 0 then
		return
	end
	save.ledger = save.ledger or {}
	local y = tostring(Calendar.yearOf(save.day))
	local L = save.ledger[y]
	if not L then
		L = { prize = 0, sponsorBonus = 0, buyoutIn = 0, travel = 0, fees = 0, buyoutOut = 0, signOn = 0, facilities = 0 }
		save.ledger[y] = L
	end
	L[key] = (L[key] or 0) + amount
end

function Ledger.year(save, year)
	save.ledger = save.ledger or {}
	return save.ledger[tostring(year or Calendar.yearOf(save.day))] or { prize = 0, sponsorBonus = 0, buyoutIn = 0, travel = 0, fees = 0, buyoutOut = 0, signOn = 0, facilities = 0 }
end

return Ledger

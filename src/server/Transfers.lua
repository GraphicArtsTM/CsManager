-- Transfers: переговоры по контрактам, выкупы, персонал
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Util = require(Shared.Util)
local Config = require(Shared.Config)
local Calendar = require(Shared.Calendar)
local Gen = require(script.Parent.Gen)
local News = require(script.Parent.News)
local Career = require(script.Parent.Career)

local Transfers = {}

local function userTeam(save)
	return save.teams[save.userTeamId]
end

local function countStars(save, team, exceptId)
	local n = 0
	for _, pid in ipairs(team.roster) do
		local p = save.players[pid]
		if pid ~= exceptId and p.contract and p.contract.status == "Star" then
			n = n + 1
		end
	end
	return n
end

---------------------------------------------------------------------
-- Интерес игрока к команде пользователя
---------------------------------------------------------------------
function Transfers.interest(save, p)
	local team = userTeam(save)
	local reasons = {}
	local score = 50
	local own = p.teamId == team.id
	if own then
		local m = (p.mood or 60) - 50
		score = 60 + m * 0.6
		reasons[#reasons + 1] = { text = "Настроение игрока: " .. math.floor(p.mood or 60), good = (p.mood or 60) >= 50 }
	else
		local repDiff = (team.rep or 0) - (p.rep or 0)
		score = score + repDiff * 12
		reasons[#reasons + 1] = { text = repDiff >= 0 and "Репутация команды выше его" or "Репутация команды ниже его уровня", good = repDiff >= 0 }
		local fin = (team.balance or 0) > 200000
		score = score + (fin and 6 or -6)
		reasons[#reasons + 1] = { text = fin and ("Финансовое положение " .. team.name) or "Слабые финансы команды", good = fin }
		local fac = 0
		for _, f in ipairs(Config.FACILITIES) do
			fac = fac + (team.facilities[f.id] or 0)
		end
		score = score + (fac - 6) * 1.5
		reasons[#reasons + 1] = { text = fac >= 6 and "Хорошая инфраструктура" or "Слабая инфраструктура", good = fac >= 6 }
		-- язык
		local shared = false
		for _, pid in ipairs(team.roster) do
			local o = save.players[pid]
			for l, v in pairs(p.langs) do
				if v >= 50 and (o.langs[l] or 0) >= 50 then
					shared = true
				end
			end
		end
		score = score + (shared and 6 or -10)
		reasons[#reasons + 1] = { text = shared and "Есть общий язык с командой" or "Нет общего языка с командой", good = shared }
		if not p.teamId then
			score = score + 10
			reasons[#reasons + 1] = { text = p.nick .. " сейчас без команды", good = true }
		else
			local cur = save.teams[p.teamId]
			if cur and (cur.rank or 999) < (team.rank or 999) then
				score = score - 12
				reasons[#reasons + 1] = { text = "Текущая команда сильнее в рейтинге", good = false }
			end
		end
		local amb = p.personality.ambition or 10
		if amb > 14 and (team.rank or 999) > 40 then
			score = score - 8
			reasons[#reasons + 1] = { text = "Амбициозен, хочет в топ-команду", good = false }
		end
	end
	return Util.clamp(math.floor(score), 0, 100), reasons
end

---------------------------------------------------------------------
-- Требования
---------------------------------------------------------------------
function Transfers.demands(save, p)
	local team = userTeam(save)
	local score = Gen.abilityScore(p)
	local interest = Transfers.interest(save, p)
	local salary = Gen.salaryFor(score, p.rep) * (1 + (p.personality.loyalty or 10) / 60) * (1.25 - interest / 200)
	if p.contract and p.teamId == team.id then
		salary = math.max(salary, p.contract.salary * 1.05)
	end
	-- статус: сравнение с составом
	local better = 0
	for _, pid in ipairs(team.roster) do
		if pid ~= p.id and Gen.abilityScore(save.players[pid]) > score then
			better = better + 1
		end
	end
	local status = "Regular"
	if better == 0 and score >= 9 then
		status = "Star"
	elseif better >= 5 then
		status = "Rotation"
	end
	local years = p.age <= 22 and 2 or (p.age >= 29 and 3 or 2)
	return {
		status = status,
		salary = Util.round(salary, 1000),
		years = years,
		igl = p.iglPref,
		sniper = p.sniperPref,
		bonus = Util.round(salary * 0.08 * (1 + (p.personality.loyalty or 10) / 20), 1000),
	}
end

local STATUS_RANK = { Rotation = 1, Regular = 2, Star = 3 }
local PREF_RANK = { none = 0, secondary = 1, primary = 2 }

-- оценка предложения: возвращает feedback по каждому пункту и итог
function Transfers.evaluate(save, p, offer)
	local d = Transfers.demands(save, p)
	local fb = {}
	local ok = true
	local tolerance = 0.95
	-- статус
	if STATUS_RANK[offer.status] < STATUS_RANK[d.status] then
		fb.status = { ok = false, text = "Хочу статус «" .. Config.STATUS_NAME[d.status] .. "»" }
		ok = false
	else
		fb.status = { ok = true, text = "Устраивает" }
	end
	local team = userTeam(save)
	if offer.status == "Star" and countStars(save, team, p.id) >= Config.MAX_STARS then
		fb.status = { ok = false, text = "В команде уже " .. Config.MAX_STARS .. " звезды" }
		ok = false
	end
	if offer.salary < d.salary * tolerance then
		fb.salary = { ok = false, text = "Хочу около " .. Util.money(d.salary) }
		ok = false
	else
		fb.salary = { ok = true, text = "Устраивает" }
	end
	local years = math.floor(((offer.expiry or save.day) - save.day) / 365 + 0.5)
	if math.abs(years - d.years) > 1 or years < 1 then
		fb.expiry = { ok = false, text = "Хочу контракт на " .. d.years .. " г." }
		ok = false
	else
		fb.expiry = { ok = true, text = "Устраивает" }
	end
	if PREF_RANK[offer.igl or "none"] < PREF_RANK[d.igl] and d.igl == "primary" then
		fb.igl = { ok = false, text = "Хочу быть капитаном (IGL)" }
		ok = false
	else
		fb.igl = { ok = true, text = "Устраивает" }
	end
	if PREF_RANK[offer.sniper or "none"] < PREF_RANK[d.sniper] and d.sniper == "primary" then
		fb.sniper = { ok = false, text = "Хочу быть основным снайпером" }
		ok = false
	else
		fb.sniper = { ok = true, text = "Устраивает" }
	end
	if offer.bonus < d.bonus * 0.8 then
		fb.bonus = { ok = false, text = "Хочу бонус " .. Util.money(d.bonus) }
		-- бонус можно компенсировать зарплатой
		if offer.salary >= d.salary * 1.1 then
			fb.bonus = { ok = true, text = "Компенсировано зарплатой" }
		else
			ok = false
		end
	else
		fb.bonus = { ok = true, text = "Устраивает" }
	end
	local interest = Transfers.interest(save, p)
	if interest < 15 and p.teamId ~= team.id then
		ok = false
		fb.general = "Не заинтересован в переходе"
	end
	return ok, fb, d
end

---------------------------------------------------------------------
-- Переговоры
---------------------------------------------------------------------
function Transfers.start(save, pid)
	local p = save.players[pid]
	local team = userTeam(save)
	if not p or p.retired then
		return false, "Игрок не найден"
	end
	if p.academy then
		return false, "Игрок в академии"
	end
	local neg = save.negotiations[pid]
	if neg and neg.blockedUntil and neg.blockedUntil > save.day then
		return false, p.nick .. " не хочет вести переговоры до " .. Calendar.format(neg.blockedUntil)
	end
	if p.teamId and p.teamId ~= team.id then
		local b = save.buyouts and save.buyouts[pid]
		if not b or b.teamId ~= p.teamId then
			return false, "Сначала договоритесь о выкупе контракта с " .. save.teams[p.teamId].name
		end
	end
	if p.teamId ~= team.id and #team.roster >= Config.MAX_ROSTER then
		return false, "Состав заполнен (макс. " .. Config.MAX_ROSTER .. ")"
	end
	local interest = Transfers.interest(save, p)
	if interest < 15 and p.teamId ~= team.id then
		return false, p.nick .. " не заинтересован в переходе"
	end
	local d = Transfers.demands(save, p)
	neg = {
		pid = pid,
		patience = 3 + math.floor((20 - (p.personality.temper or 10)) / 8),
		agreed = false,
		offer = {
			status = d.status,
			salary = Util.round(d.salary * 0.85, 1000),
			expiry = save.day + 365 * d.years,
			igl = d.igl == "primary" and "primary" or "none",
			sniper = d.sniper == "primary" and "primary" or "none",
			bonus = Util.round(d.bonus * 0.5, 1000),
		},
		feedback = nil,
		message = "Я готов обсудить контракт с вами",
	}
	save.negotiations[pid] = neg
	return true, neg
end

function Transfers.suggest(save, pid, offer)
	local neg = save.negotiations[pid]
	local p = save.players[pid]
	if not neg or not p then
		return false, "Переговоры не начаты"
	end
	if neg.blockedUntil then
		return false, "Переговоры прекращены"
	end
	if neg.pendingDay then
		return false, "Игрок уже обдумывает согласованные условия"
	end
	-- нормализация
	offer.salary = math.max(0, math.floor(tonumber(offer.salary) or 0))
	offer.bonus = math.max(0, math.floor(tonumber(offer.bonus) or 0))
	offer.expiry = math.floor(tonumber(offer.expiry) or save.day)
	if not STATUS_RANK[offer.status] then
		offer.status = "Regular"
	end
	if not PREF_RANK[offer.igl or ""] then
		offer.igl = "none"
	end
	if not PREF_RANK[offer.sniper or ""] then
		offer.sniper = "none"
	end
	neg.offer = offer
	local ok, fb = Transfers.evaluate(save, p, offer)
	neg.feedback = fb
	if ok then
		neg.agreed = true
		neg.message = "Меня устраивают эти условия. Подтвердите контракт."
	else
		neg.agreed = false
		neg.patience = neg.patience - 1
		if neg.patience <= 0 then
			neg.blockedUntil = save.day + 30
			neg.message = "Мы не договорились. Я больше не хочу это обсуждать."
		else
			neg.message = "Мне нужно больше. Посмотрите мои замечания."
		end
	end
	return true, neg
end

-- журнал движений: мир и команда (в News, чтобы им пользовалась и Career)
Transfers.logMove = News.logMove

local function rngOf(save)
	return Util.newRng(save.rngState or 1)
end

-- согласованные условия: игрок даст окончательный ответ через 1–3 дня
function Transfers.confirm(save, pid)
	local neg = save.negotiations[pid]
	local p = save.players[pid]
	local team = userTeam(save)
	if not neg or not neg.agreed then
		return false, "Условия не согласованы"
	end
	local fee = 0
	if p.teamId and p.teamId ~= team.id then
		local b = save.buyouts and save.buyouts[pid]
		fee = b and b.amount or 0
	end
	if team.balance < fee + neg.offer.bonus then
		return false, "Недостаточно средств: нужно " .. Util.money(fee + neg.offer.bonus)
	end
	if neg.offer.status == "Star" and countStars(save, team, p.id) >= Config.MAX_STARS then
		return false, "Лимит звёзд в команде"
	end
	local rng = rngOf(save)
	neg.pendingDay = save.day + rng:int(1, 3)
	save.rngState = rng.s
	neg.message = "Это выглядит приемлемо. Я обдумаю условия и дам окончательный ответ через несколько дней."
	return true
end

-- окончательное подписание игрока; возвращает сводку сделки
function Transfers.finalizePlayer(save, pid)
	local neg = save.negotiations[pid]
	local p = save.players[pid]
	local team = userTeam(save)
	if not neg or not neg.agreed or not p then
		return false, "Переговоры не найдены"
	end
	local offer = neg.offer
	local fee = 0
	if p.teamId and p.teamId ~= team.id then
		local b = save.buyouts and save.buyouts[pid]
		fee = b and b.amount or 0
	end
	local total = fee + offer.bonus
	if team.balance < total then
		return false, "Недостаточно средств: нужно " .. Util.money(total)
	end
	if offer.status == "Star" and countStars(save, team, p.id) >= Config.MAX_STARS then
		return false, "Лимит звёзд в команде"
	end
	if p.teamId ~= team.id and #team.roster >= Config.MAX_ROSTER then
		return false, "Состав заполнен (макс. " .. Config.MAX_ROSTER .. ")"
	end
	team.balance = team.balance - total
	local Ledger = require(script.Parent.Ledger)
	Ledger.add(save, "buyoutOut", fee)
	Ledger.add(save, "signOn", offer.bonus)
	local isNew = p.teamId ~= team.id
	if isNew then
		if p.teamId then
			local old = save.teams[p.teamId]
			old.balance = (old.balance or 0) + fee
			Career.releaseToFree(save, p, old)
			-- ИИ найдёт замену в понедельник
		end
		local fromName = p.teamId and save.teams[p.teamId] and save.teams[p.teamId].name or nil
		Gen.signContract(save, p, team, { salary = offer.salary, expiry = offer.expiry, status = offer.status, bonus = offer.bonus })
		team.cohesion = team.cohesion * 0.8
		save.known[pid] = 100
		Transfers.logMove(save, team, team.name .. " подписывает " .. p.nick .. (fromName and (" из " .. fromName) or " (свободный агент)") .. (fee > 0 and (" за " .. Util.money(fee)) or ""))
		News.add(save, "Новичок: " .. p.nick, p.nick .. " подписал контракт до " .. Calendar.format(offer.expiry) .. (fee > 0 and (". Выкуп: " .. Util.money(fee)) or "") .. ".", { kind = "transfer" })
	else
		p.contract.salary = offer.salary
		p.contract.expiry = offer.expiry
		p.contract.status = offer.status
		p.contract.bonus = offer.bonus
		p.mood = Util.clamp((p.mood or 60) + 10, 0, 100)
		News.add(save, "Контракт продлён: " .. p.nick, "Новый контракт до " .. Calendar.format(offer.expiry) .. ".", { kind = "transfer" })
	end
	-- роли
	if offer.igl == "primary" then
		team.tactics.igl = p.id
	end
	if offer.sniper == "primary" then
		team.tactics.sniper = p.id
	end
	save.negotiations[pid] = nil
	if save.buyouts then
		save.buyouts[pid] = nil
	end
	return true, {
		title = team.name .. (isNew and " подписывает " or " продлевает контракт с ") .. p.nick,
		rows = { { "Выкуп оплачен", -fee }, { "Бонус за подпись", -offer.bonus } },
		total = -total,
		balance = team.balance,
	}
end

---------------------------------------------------------------------
-- Переговоры с персоналом
---------------------------------------------------------------------
local STAFF_TERMS_YEARS = { 1, 2, 3, 4 }

function Transfers.staffDemands(save, s)
	local team = userTeam(save)
	local best, bv = nil, -1
	for _, r in ipairs(Config.STAFF_ROLES) do
		local v = s.interest[r.id] or 0
		if v > bv then
			best, bv = r.id, v
		end
	end
	local tmp = { skills = s.skills, role = best }
	local salary = Gen.staffSalary(tmp) * (1 + math.max(0, (s.rep or 0) - (team.rep or 0)) * 0.1)
	local years = (s.age or 40) >= 48 and 2 or 3
	return { role = best, salary = Util.round(salary, 1000), years = years }
end

function Transfers.staffEvaluate(save, s, offer)
	local d = Transfers.staffDemands(save, s)
	local fb, ok = {}, true
	local interest = s.interest[offer.role] or 0
	local salaryNeed = d.salary
	if offer.role == d.role or interest >= 70 then
		fb.role = { ok = true, text = "Меня устраивает эта должность" }
	elseif interest >= 45 then
		fb.role = { ok = true, text = "Соглашусь, но за прибавку" }
		salaryNeed = salaryNeed * 1.2
	else
		fb.role = { ok = false, text = "Эта должность мне не интересна" }
		ok = false
	end
	if offer.salary >= salaryNeed * 0.95 then
		fb.salary = { ok = true, text = "Зарплата меня устраивает" }
	elseif offer.salary >= salaryNeed * 0.8 then
		fb.salary = { ok = false, text = "Предложенной зарплаты недостаточно" }
		ok = false
	else
		fb.salary = { ok = false, text = "Предложенная зарплата смехотворна" }
		ok = false
	end
	local years = math.floor((offer.expiry - save.day) / 365 + 0.5)
	if math.abs(years - d.years) <= 1 and years >= 1 then
		fb.expiry = { ok = true, text = "Срок контракта меня устраивает" }
	else
		fb.expiry = { ok = false, text = "Срок контракта стоит изменить" }
		ok = false
	end
	return ok, fb, d
end

function Transfers.staffStart(save, sid)
	local s = save.staff[sid]
	local team = userTeam(save)
	if not s then
		return false, "Специалист не найден"
	end
	if s.teamId == team.id then
		return false, "Специалист уже работает у вас"
	end
	if s.teamId then
		return false, "Специалист работает в другой команде"
	end
	if (s.rep or 0) - (team.rep or 0) > 1.8 then
		return false, s.nick .. " считает вашу команду недостаточно престижной"
	end
	save.staffNegs = save.staffNegs or {}
	local neg = save.staffNegs[sid]
	if neg and neg.blockedUntil and neg.blockedUntil > save.day then
		return false, s.nick .. " не хочет вести переговоры до " .. Calendar.format(neg.blockedUntil)
	end
	local d = Transfers.staffDemands(save, s)
	neg = {
		sid = sid,
		patience = 3,
		agreed = false,
		offer = { role = d.role, salary = Util.round(d.salary * 0.85, 1000), expiry = save.day + 365 * d.years },
		message = "Привет! С нетерпением жду вашего предложения.",
	}
	save.staffNegs[sid] = neg
	return true, neg
end

function Transfers.staffSuggest(save, sid, offer)
	local neg = save.staffNegs and save.staffNegs[sid]
	local s = save.staff[sid]
	if not neg or not s then
		return false, "Переговоры не начаты"
	end
	if neg.blockedUntil or neg.pendingDay then
		return false, "Сейчас нельзя изменить предложение"
	end
	offer.salary = math.max(0, math.floor(tonumber(offer.salary) or 0))
	offer.expiry = math.floor(tonumber(offer.expiry) or save.day)
	if not Config.STAFF_ROLE_BY_ID[offer.role or ""] then
		offer.role = neg.offer.role
	end
	neg.offer = offer
	local ok, fb = Transfers.staffEvaluate(save, s, offer)
	neg.feedback = fb
	if ok then
		neg.agreed = true
		neg.message = "Это приемлемо. Подтвердите — и я дам окончательный ответ через несколько дней."
	else
		neg.agreed = false
		neg.patience = neg.patience - 1
		if neg.patience <= 0 then
			neg.blockedUntil = save.day + 30
			neg.message = "Мы не договорились. Давайте вернёмся к разговору позже."
		else
			neg.message = "Мне нужно другое предложение. Посмотрите мои замечания."
		end
	end
	return true, neg
end

function Transfers.staffConfirm(save, sid)
	local neg = save.staffNegs and save.staffNegs[sid]
	if not neg or not neg.agreed then
		return false, "Условия не согласованы"
	end
	local rng = rngOf(save)
	neg.pendingDay = save.day + rng:int(1, 3)
	save.rngState = rng.s
	neg.message = "Это выглядит приемлемо. Я обдумаю условия и дам окончательный ответ через несколько дней."
	return true
end

function Transfers.staffWithdraw(save, sid)
	if save.staffNegs and save.staffNegs[sid] and not save.staffNegs[sid].blockedUntil then
		save.staffNegs[sid] = nil
	end
	return true
end

function Transfers.finalizeStaff(save, sid)
	local neg = save.staffNegs and save.staffNegs[sid]
	local s = save.staff[sid]
	local team = userTeam(save)
	if not neg or not s or s.teamId then
		return false, "Специалист недоступен"
	end
	local role = neg.offer.role
	local comp = 0
	local prev = team.staff[role]
	if prev then
		local old = save.staff[prev]
		if old then
			comp = Util.round(old.contract.salary * 0.25, 1000)
			team.balance = team.balance - comp
			old.teamId = nil
			old.role = nil
			old.contract = nil
			News.add(save, old.nick .. " уволен, чтобы освободить место для " .. s.nick, "Прежний сотрудник покинул должность «" .. Config.STAFF_ROLE_BY_ID[role].name .. "». Компенсация: " .. Util.money(comp) .. ".", { kind = "transfer", sender = team.name })
		end
	end
	Gen.hireStaff(save, s, team, role, { salary = neg.offer.salary, expiry = neg.offer.expiry })
	save.staffNegs[sid] = nil
	Transfers.logMove(save, team, team.name .. " нанимает " .. s.nick .. " (" .. Config.STAFF_ROLE_BY_ID[role].name .. ")")
	return true, {
		title = team.name .. " подписывает " .. s.nick,
		rows = { { "Компенсация уволенному", -comp } },
		total = -comp,
		balance = team.balance,
	}
end

---------------------------------------------------------------------
-- Ежедневно: окончательные ответы по согласованным контрактам
-- (регистрируется хуком в Career, чтобы избежать циклической зависимости)
---------------------------------------------------------------------
function Transfers.daily(save)
	for pid, neg in pairs(save.negotiations or {}) do
		if neg.pendingDay and not neg.awaiting and save.day >= neg.pendingDay then
			local p = save.players[pid]
			if p then
				neg.awaiting = true
				local o = neg.offer
				News.add(save, p.nick .. " готов подписать контракт", "Здравствуйте!\n\nЯ решил принять ваше предложение и готов подписать согласованный контракт. Что скажете?\n\nСтатус: " .. (Config.STATUS_NAME[o.status] or o.status) .. "\nЗарплата в год: " .. Util.money(o.salary) .. "\nКонтракт до: " .. Calendar.format(o.expiry) .. "\nБонус за подпись: " .. Util.money(o.bonus), { kind = "transfer", sender = p.nick, action = { type = "sign", kind = "player", id = pid }, mustRespond = true, important = true })
			end
		end
	end
	for sid, neg in pairs(save.staffNegs or {}) do
		if neg.pendingDay and not neg.awaiting and save.day >= neg.pendingDay then
			local s = save.staff[sid]
			if s then
				neg.awaiting = true
				local o = neg.offer
				News.add(save, s.nick .. " готов подписать контракт", "Здравствуйте!\n\nЯ решил принять ваше предложение и готов приступить к работе сразу после подписания. Что скажете?\n\nДолжность: " .. Config.STAFF_ROLE_BY_ID[o.role].name .. "\nЗарплата в год: " .. Util.money(o.salary) .. "\nКонтракт до: " .. Calendar.format(o.expiry), { kind = "transfer", sender = s.nick, action = { type = "sign", kind = "staff", id = sid }, mustRespond = true, important = true })
			end
		end
	end
end

-- ответ на письмо «готов подписать»
function Transfers.respondSign(save, kind, id, accept)
	local ok, res
	if accept then
		if kind == "staff" then
			ok, res = Transfers.finalizeStaff(save, id)
		else
			ok, res = Transfers.finalizePlayer(save, id)
		end
		if not ok then
			return false, res
		end
	else
		if kind == "staff" then
			if save.staffNegs then
				save.staffNegs[id] = nil
			end
		else
			save.negotiations[id] = nil
		end
	end
	for _, it in ipairs(save.inbox) do
		if it.action and it.action.type == "sign" and it.action.id == id then
			it.done = true
			it.read = true
		end
	end
	return true, res
end

function Transfers.withdraw(save, pid)
	local neg = save.negotiations[pid]
	if neg and not neg.blockedUntil then
		save.negotiations[pid] = nil
	end
	return true
end

---------------------------------------------------------------------
-- Выкуп
---------------------------------------------------------------------
function Transfers.askingPrice(save, p)
	local team = save.teams[p.teamId]
	local v = Gen.marketValue(p)
	local idx = Util.find(team.roster, p.id) or 5
	local key = idx <= 5 and 0.35 or 0
	local left = p.contract and (p.contract.expiry - save.day) or 0
	local contractMul = Util.clamp(left / 365, 0.3, 1.5)
	return Util.round(v * (1.0 + key) * contractMul, 1000)
end

function Transfers.offerBuyout(save, pid, amount)
	local p = save.players[pid]
	local team = userTeam(save)
	if not p or not p.teamId or p.teamId == team.id then
		return false, "Игрок не под контрактом с другой командой"
	end
	amount = math.floor(tonumber(amount) or 0)
	if amount > team.balance then
		return false, "Недостаточно средств"
	end
	local ask = Transfers.askingPrice(save, p)
	if amount >= ask then
		save.buyouts = save.buyouts or {}
		save.buyouts[pid] = { teamId = p.teamId, amount = amount, day = save.day }
		return true, { accepted = true, message = save.teams[p.teamId].name .. " принимает предложение. Теперь договоритесь с игроком." }
	end
	return true, { accepted = false, ask = ask, message = save.teams[p.teamId].name .. " отклоняет предложение. Они хотят не меньше " .. Util.money(ask) .. "." }
end

function Transfers.release(save, pid)
	local team = userTeam(save)
	local p = save.players[pid]
	if not p or p.teamId ~= team.id then
		return false, "Игрок не в вашей команде"
	end
	local left = math.max(0, p.contract.expiry - save.day)
	local comp = Util.round(p.contract.salary * left / 365 * 0.5, 1000)
	if team.balance < comp then
		return false, "Нужно " .. Util.money(comp) .. " на компенсацию"
	end
	team.balance = team.balance - comp
	Career.releaseToFree(save, p, team)
	team.cohesion = team.cohesion * 0.9
	News.add(save, p.nick .. " отчислен", "Контракт расторгнут. Компенсация: " .. Util.money(comp) .. ".", { kind = "transfer" })
	return true
end

function Transfers.setStatus(save, pid, status)
	local team = userTeam(save)
	local p = save.players[pid]
	if not p or p.teamId ~= team.id or not STATUS_RANK[status] then
		return false
	end
	local before = p.contract.status
	if status == "Star" and countStars(save, team, pid) >= Config.MAX_STARS then
		return false, "Лимит звёзд"
	end
	p.contract.status = status
	if STATUS_RANK[status] < STATUS_RANK[before] then
		p.mood = Util.clamp((p.mood or 60) - 15, 0, 100)
	end
	return true
end

---------------------------------------------------------------------
-- Персонал
---------------------------------------------------------------------
function Transfers.hireStaff(save, sid, role)
	local team = userTeam(save)
	local s = save.staff[sid]
	if not s or s.teamId then
		return false, "Специалист недоступен"
	end
	if not Config.STAFF_ROLE_BY_ID[role] then
		return false, "Неизвестная роль"
	end
	if (s.rep or 0) - (team.rep or 0) > 1.8 then
		return false, s.nick .. " считает вашу команду недостаточно престижной"
	end
	local prev = team.staff[role]
	s.role = role
	local salary = Gen.staffSalary(s)
	if team.balance < salary / 4 then
		return false, "Недостаточно средств"
	end
	if prev then
		local old = save.staff[prev]
		if old then
			local comp = Util.round(old.contract.salary * 0.25, 1000)
			team.balance = team.balance - comp
			old.teamId = nil
			old.role = nil
			old.contract = nil
		end
	end
	Gen.hireStaff(save, s, team, role, { salary = salary })
	News.add(save, "Новый сотрудник: " .. s.nick, s.nick .. " назначен на должность «" .. Config.STAFF_ROLE_BY_ID[role].name .. "». Зарплата: " .. Util.money(salary) .. "/год.", { kind = "transfer" })
	return true
end

function Transfers.fireStaff(save, sid)
	local team = userTeam(save)
	local s = save.staff[sid]
	if not s or s.teamId ~= team.id then
		return false, "Не ваш сотрудник"
	end
	local comp = Util.round(s.contract.salary * 0.25, 1000)
	team.balance = team.balance - comp
	team.staff[s.role] = nil
	s.teamId = nil
	s.role = nil
	s.contract = nil
	return true
end

Career.dailyHooks = Career.dailyHooks or {}
table.insert(Career.dailyHooks, Transfers.daily)

return Transfers

-- Career: ход времени, тренировки, финансы, спонсоры, владелец, академия, ИИ-трансферы
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Util = require(Shared.Util)
local Config = require(Shared.Config)
local Maps = require(Shared.Maps)
local Calendar = require(Shared.Calendar)
local Gen = require(script.Parent.Gen)
local News = require(script.Parent.News)
local Tournaments = require(script.Parent.Tournaments)
local Names = require(script.Parent.Names)
local Board = require(script.Parent.Board)
local Squad = require(script.Parent.Squad)

local Career = {}

local MECH = { "aim", "spray", "reactions", "crosshair", "flicks", "movement", "pistols", "smgs", "rifles", "snipers", "utility" }
local MENTAL = { "gamesense", "decisions", "composure", "consistency", "teamwork", "leadership" }

local function rngOf(save)
	return Util.newRng(save.rngState or 1)
end
local function storeRng(save, rng)
	save.rngState = rng.s
end

function Career.userTeam(save)
	return save.userTeamId and save.teams[save.userTeamId]
end

-- годовой журнал переменных доходов/расходов
local Ledger = require(script.Parent.Ledger)
function Career.ledger(save, key, amount)
	Ledger.add(save, key, amount)
end

-- навык менеджера (1..20)
function Career.mskill(save, id)
	local m = save.manager
	return (m and m.skills and m.skills[id]) or 10
end

---------------------------------------------------------------------
-- Знание об игроках (скаутинг)
---------------------------------------------------------------------
function Career.knowledge(save, p)
	if p.teamId and p.teamId == save.userTeamId then
		return 100
	end
	local k = save.known[p.id]
	if k then
		return k
	end
	local team = p.teamId and save.teams[p.teamId]
	local bonus = math.floor((Career.mskill(save, "judgingAbility") - 10) * 2)
	if team and team.rank and team.rank <= 30 then
		return Util.clamp(70 + bonus, 0, 95)
	end
	return Util.clamp(35 + bonus, 0, 95)
end

---------------------------------------------------------------------
-- Сыгранность
---------------------------------------------------------------------
function Career.chemistry(save, team)
	local lineup = Gen.lineup(save, team)
	local pairs_, langSum, conflicts = 0, 0, {}
	for i = 1, #lineup do
		for j = i + 1, #lineup do
			local a, b = lineup[i], lineup[j]
			local best = 0
			for l, v in pairs(a.langs) do
				local w = b.langs[l]
				if w then
					best = math.max(best, math.min(v, w))
				end
			end
			langSum = langSum + best
			pairs_ = pairs_ + 1
			local pa, pb = a.personality, b.personality
			if (pa.temper > 15 and pb.temper > 15) or ((pa.kindness > 17 or pb.kindness > 17) and (pa.temper + pb.temper > 28)) then
				conflicts[#conflicts + 1] = { a.nick, b.nick }
			end
		end
	end
	local lang = pairs_ > 0 and langSum / pairs_ or 0
	-- выбранный язык команды: средняя беглость состава
	if team.language then
		lang = Squad.teamLanguage(save, team).fluency
	end
	local iglId = team.tactics and team.tactics.igl
	local igl = iglId and save.players[iglId]
	local lead = igl and igl.skills.leadership or 8
	local igl2 = team.tactics and team.tactics.igl2 and save.players[team.tactics.igl2]
	if igl2 then
		lead = lead + math.max(0, igl2.skills.leadership - 8) * 0.25
	end
	local penalty = 5
	if team.id == save.userTeamId then
		penalty = Util.clamp(5 - (Career.mskill(save, "discipline") - 10) * 0.25, 2, 8)
	end
	local cap = Util.clamp(math.floor(50 + lang * 0.35 + lead * 0.6 - #conflicts * penalty), 35, 100)
	return { cap = cap, lang = math.floor(lang), conflicts = conflicts }
end

---------------------------------------------------------------------
-- Тренировки
---------------------------------------------------------------------
local INTENSITY = { Low = 0.7, Normal = 1.0, High = 1.3 }

local function ageMul(age)
	if age <= 19 then
		return 1.5
	elseif age <= 22 then
		return 1.2
	elseif age <= 25 then
		return 0.9
	elseif age <= 28 then
		return 0.5
	elseif age <= 31 then
		return 0.2
	end
	return 0.05
end

local function growSkills(rng, p, list, amount)
	if amount <= 0 then
		return
	end
	local score = Gen.abilityScore(p)
	if score >= (p.pot or score) then
		amount = amount * 0.08
	end
	local n = 3
	for _ = 1, n do
		local id = rng:pick(list)
		p.skills[id] = Util.round(Util.clamp(p.skills[id] + amount / n * rng:range(0.5, 1.5), 1, 20), 0.01)
	end
end

local function decline(rng, p, amount)
	if p.age <= 29 then
		return
	end
	local id = rng:pick(MECH)
	p.skills[id] = Util.round(Util.clamp(p.skills[id] - amount * (p.age - 29), 1, 20), 0.01)
end

function Career.facilityMul(team, id)
	local f = Config.FACILITY_BY_ID[id]
	return 1 + (team.facilities[id] or 0) * f.per
end

-- mul = { youth, mechanics, mental, maps } — множители качества практики
local function trainPlayer(save, rng, team, p, practice, shares, mul, isMatchDay)
	local inten = INTENSITY[practice.intensity] or 1
	if isMatchDay then
		inten = inten * 0.4
	end
	local gap = Util.clamp(((p.pot or 10) - Gen.abilityScore(p)) / 4, 0, 1.5)
	local base = 0.075 * ageMul(p.age) * inten * (0.35 + gap) * (mul.youth or 1)
	-- усталость снижает эффективность
	local energyMul = Util.clamp((p.energy or 80) / 80, 0.3, 1.1)
	base = base * energyMul
	growSkills(rng, p, MECH, base * shares.mechanics * (mul.mechanics or 1) * 3)
	growSkills(rng, p, MENTAL, base * shares.mental * (mul.mental or 1) * 3)
	decline(rng, p, 0.0035)
	-- карты
	local focus = practice.maps or {}
	for _, mid in ipairs(Maps.IDS) do
		local f = p.fam[mid] or 50
		if Util.find(focus, mid) then
			f = f + 0.9 * shares.maps * #Maps.IDS / math.max(1, #focus) * 0.35 * inten * (mul.maps or 1)
		else
			f = f - 0.03
		end
		p.fam[mid] = Util.round(Util.clamp(f, 1, 100), 0.01)
	end
	-- энергия и настроение
	local drain = 2.4 * inten * (1 - shares.rest)
	local pcId = team.staff.PerformanceCoach
	local pc = pcId and save.staff[pcId]
	local recover = 3.2 + shares.rest * 7 + (pc and (pc.skills.mental - 8) * 0.08 or 0)
	p.energy = Util.clamp((p.energy or 80) - drain + recover, 3, 100)
	p.mood = Util.clamp((p.mood or 60) + shares.rest * 0.8 - (p.energy < 30 and 0.6 or 0) + ((60 - p.mood) * 0.01), 3, 100)
end

-- расписание по умолчанию
function Career.ensureSchedule(practice)
	if not practice.schedule or #practice.schedule ~= 7 then
		practice.schedule = Util.deepCopy(Config.PRACTICE_PRESET_BY_ID.balanced.week)
	end
	return practice.schedule
end

-- доли занятий в конкретный день недели
function Career.dayShares(practice, wd)
	local sched = Career.ensureSchedule(practice)
	local day = sched[wd] or {}
	local shares = { mechanics = 0, mental = 0, maps = 0, cohesion = 0, rest = 0 }
	for _, s in ipairs(day) do
		if shares[s] ~= nil then
			shares[s] = shares[s] + 1 / math.max(1, #day)
		end
	end
	return shares
end

-- качество практики: вклад персонала, менеджера и базы (в процентах)
function Career.practiceQuality(save, team)
	local areas = { "mechanics", "mental", "maps", "cohesion" }
	local rows = {}
	local totals = { mechanics = 0, mental = 0, maps = 0, cohesion = 0 }
	local function add(row)
		for _, a in ipairs(areas) do
			if row.values[a] then
				row.values[a] = Util.round(row.values[a], 0.1)
				totals[a] = totals[a] + row.values[a]
			end
		end
		rows[#rows + 1] = row
	end
	local function staffRow(role, skill, affects, k)
		local sid = team.staff[role]
		local s = sid and save.staff[sid]
		if not s then
			return
		end
		local v = (s.skills[skill] - 5) * k
		local vals = {}
		for _, a in ipairs(affects) do
			vals[a] = v
		end
		add({ kind = "staff", id = s.id, nick = s.nick, roleName = Config.STAFF_ROLE_BY_ID[role].name, values = vals })
	end
	staffRow("HeadCoach", "tactical", areas, 1.2)
	staffRow("AssistantCoach", "mental", { "mechanics", "mental", "cohesion" }, 0.8)
	staffRow("Analyst", "tactical", { "mechanics", "maps" }, 0.8)
	staffRow("PerformanceCoach", "mental", { "mental", "cohesion" }, 0.8)
	add({
		kind = "manager",
		nick = (save.manager and save.manager.name) or "Менеджер",
		roleName = "Менеджер",
		values = {
			mechanics = (Career.mskill(save, "tactical") - 10) * 0.6,
			maps = (Career.mskill(save, "tactical") - 10) * 0.6,
			mental = (Career.mskill(save, "mental") - 10) * 0.6,
			cohesion = (Career.mskill(save, "discipline") - 10) * 0.6,
		},
	})
	local f = team.facilities
	add({
		kind = "facilities",
		nick = "База",
		roleName = "Инфраструктура",
		values = { mechanics = (f.fiber or 0) * 5, mental = (f.coffee or 0) * 4, maps = (f.ventilation or 0) * 5, cohesion = (f.recreation or 0) * 5 },
	})
	local mul = {}
	for _, a in ipairs(areas) do
		mul[a] = Util.clamp(0.75 + totals[a] / 100, 0.5, 1.8)
	end
	return { rows = rows, totals = totals, mul = mul }
end

local function practiceShares(practice)
	local f = practice.focus or {}
	local total = 0
	for _, pr in ipairs(Config.PRACTICE) do
		total = total + (f[pr.id] or 0)
	end
	local shares = {}
	for _, pr in ipairs(Config.PRACTICE) do
		shares[pr.id] = total > 0 and (f[pr.id] or 0) / total or 0.2
	end
	return shares
end
Career.practiceShares = practiceShares

local function dailyUserTraining(save, rng, isMatchDay)
	local team = Career.userTeam(save)
	if not team then
		return
	end
	local practice = save.practice
	local wd = Calendar.toDate(save.day).wd
	local shares = Career.dayShares(practice, wd)
	local q = Career.practiceQuality(save, team)
	local youthMul = 1 + (Career.mskill(save, "youngsters") - 10) * 0.03
	local moodBonus = (Career.mskill(save, "mental") - 10) * 0.03
	for _, pid in ipairs(team.roster) do
		local p = save.players[pid]
		local mul = { mechanics = q.mul.mechanics, mental = q.mul.mental, maps = q.mul.maps, youth = (p.age <= 21) and youthMul or 1 }
		trainPlayer(save, rng, team, p, practice, shares, mul, isMatchDay)
		p.mood = Util.clamp(p.mood + moodBonus, 3, 100)
	end
	Squad.dailyMood(save, team)
	-- академия
	local head = team.staff.AcademyHead and save.staff[team.staff.AcademyHead]
	local acMul = 0.7 + (head and head.skills.youngsters * 0.03 or 0) + (team.facilities.academy or 0) * 0.1
	for _, pid in ipairs(team.academy or {}) do
		local p = save.players[pid]
		if p then
			trainPlayer(save, rng, team, p, { intensity = "Normal", maps = practice.maps }, { mechanics = 0.4, mental = 0.2, maps = 0.2, cohesion = 0, rest = 0.2 }, { youth = acMul, mechanics = 1, mental = 1, maps = 1 }, false)
		end
	end
	-- сыгранность
	local chem = Career.chemistry(save, team)
	local inten = INTENSITY[practice.intensity] or 1
	local delta = 0.55 * shares.cohesion * q.mul.cohesion * inten + 0.05
	if team.cohesion > chem.cap then
		delta = -0.3
	end
	team.cohesion = Util.clamp(team.cohesion + delta, 5, chem.cap + 0.5)
end

-- ИИ: ежемесячное развитие
local function monthlyAiGrowth(save, rng)
	for _, tid in ipairs(save.teamOrder) do
		local team = save.teams[tid]
		if tid ~= save.userTeamId then
			for _, pid in ipairs(team.roster) do
				local p = save.players[pid]
				local gap = Util.clamp(((p.pot or 10) - Gen.abilityScore(p)) / 4, 0, 1.5)
				local amt = 30 * 0.075 * ageMul(p.age) * (0.35 + gap) * 0.85
				growSkills(rng, p, MECH, amt * 0.45 * 3)
				growSkills(rng, p, MENTAL, amt * 0.25 * 3)
				decline(rng, p, 0.0035 * 30)
				p.energy = Util.clamp((p.energy or 80) + 25, 5, 100)
				p.mood = Util.clamp((p.mood or 60) + (65 - (p.mood or 60)) * 0.3, 5, 100)
			end
			team.cohesion = Util.clamp(team.cohesion + rng:range(-1, 3), 20, 92)
		end
	end
	-- свободные агенты тоже немного растут/теряют форму
	for _, p in pairs(save.players) do
		if not p.teamId and not p.retired then
			local gap = Util.clamp(((p.pot or 10) - Gen.abilityScore(p)) / 4, 0, 1.5)
			growSkills(rng, p, MECH, 30 * 0.03 * ageMul(p.age) * (0.35 + gap))
			p.energy = 100
		end
	end
end

---------------------------------------------------------------------
-- Финансы
---------------------------------------------------------------------
function Career.monthlyBreakdown(save, team)
	local income, expenses = {}, {}
	income.owner = team.ownerMonthly or 0
	local sp = 0
	for _, s in ipairs(team.sponsors or {}) do
		sp = sp + s.monthly
	end
	income.sponsors = sp
	income.merch = math.floor((team.fans or 0) * 0.25)
	local sal = 0
	for _, pid in ipairs(team.roster) do
		local p = save.players[pid]
		sal = sal + ((p.contract and p.contract.salary) or 0) / 12
	end
	for _, pid in ipairs(team.academy or {}) do
		local p = save.players[pid]
		if p and p.contract then
			sal = sal + p.contract.salary / 12
		end
	end
	expenses.salaries = math.floor(sal)
	local st = 0
	for _, sid in pairs(team.staff) do
		local s = save.staff[sid]
		if s and s.contract then
			st = st + s.contract.salary / 12
		end
	end
	expenses.staff = math.floor(st)
	local up = 0
	for _, f in ipairs(Config.FACILITIES) do
		up = up + (team.facilities[f.id] or 0) * f.upkeep
	end
	expenses.facilities = up
	local ti = income.owner + income.sponsors + income.merch
	local te = expenses.salaries + expenses.staff + expenses.facilities
	return { income = income, expenses = expenses, totalIn = ti, totalOut = te, net = ti - te }
end

local function monthlyFinances(save)
	local team = Career.userTeam(save)
	if not team then
		return
	end
	local b = Career.monthlyBreakdown(save, team)
	team.balance = team.balance + b.net
	save.finHistory = save.finHistory or {}
	table.insert(save.finHistory, 1, { day = save.day, net = b.net, balance = team.balance })
	while #save.finHistory > 12 do
		table.remove(save.finHistory)
	end
	-- спонсоры: срок
	local keep = {}
	for _, s in ipairs(team.sponsors) do
		if s.endDay > save.day then
			keep[#keep + 1] = s
		else
			News.add(save, "Контракт со спонсором истёк", "Сотрудничество со спонсором «" .. s.name .. "» завершено.", { kind = "finance" })
		end
	end
	team.sponsors = keep
	if team.balance < 0 then
		save.board.security = Util.clamp(save.board.security - 8, 0, 100)
		News.add(save, "Владелец обеспокоен финансами", "Баланс организации ушёл в минус (" .. Util.money(team.balance) .. "). Сократите расходы, иначе вас могут уволить.", { kind = "board", important = true })
	end
end

-- для ИИ-команд: простой баланс
local function monthlyAiFinances(save)
	for _, tid in ipairs(save.teamOrder) do
		if tid ~= save.userTeamId then
			local team = save.teams[tid]
			local sal = 0
			for _, pid in ipairs(team.roster) do
				local p = save.players[pid]
				sal = sal + ((p.contract and p.contract.salary) or 0) / 12
			end
			team.balance = (team.balance or 0) + (team.ownerMonthly or 0) * 1.6 + (team.fans or 0) * 0.25 - sal
			if team.balance < 0 then
				team.balance = math.floor(team.ownerMonthly * 2)
			end
		end
	end
end

---------------------------------------------------------------------
-- Спонсоры
---------------------------------------------------------------------
function Career.maxSponsors(team)
	return 1 + math.floor((team.facilities.branding or 0) / 3)
end

function Career.maxSponsorStars(team)
	return Util.clamp(1 + (team.facilities.branding or 0) * 0.5 + (team.rep or 0) * 0.3, 1, 5)
end

local function genSponsorOffer(save, rng, team)
	local maxStars = Career.maxSponsorStars(team)
	local stars = Util.clamp(Util.round(rng:range(0.5, maxStars), 0.5), 0.5, 5)
	local monthly = Util.round(400 * (2.3 ^ stars) * (1 + (team.rep or 0) * 0.25), 50)
	local bonus = Util.round(monthly * rng:range(3, 7), 100)
	-- условие бонуса
	local cond
	local candidates = {}
	for _, id in ipairs(save.tourOrder) do
		local tour = save.tours[id]
		if tour.status ~= "finished" and (Util.find(tour.teams, team.id) or tour.invites[team.id]) then
			candidates[#candidates + 1] = tour
		end
	end
	local tour = rng:pick(candidates)
	if tour then
		if rng:chance(0.5) then
			cond = { type = "place", tourId = tour.id, place = 4, text = "Выйти в топ-4 на «" .. tour.name .. "»" }
		else
			cond = { type = "place", tourId = tour.id, place = 1, text = "Выиграть «" .. tour.name .. "»" }
			bonus = bonus * 2
		end
	else
		local target = math.max(1, (team.rank or 100) - rng:int(3, 15))
		cond = { type = "rank", value = target, text = "Подняться в топ-" .. target .. " мирового рейтинга" }
	end
	return {
		id = Gen.newId(save, "sp"),
		name = Names.sponsor(rng),
		stars = stars,
		monthly = monthly,
		bonus = bonus,
		cond = cond,
		months = rng:int(3, 12),
		expires = save.day + rng:int(7, 15),
	}
end

local function sponsorOffers(save, rng)
	local team = Career.userTeam(save)
	save.sponsorOffers = save.sponsorOffers or {}
	local keep = {}
	for _, o in ipairs(save.sponsorOffers) do
		if o.expires > save.day then
			keep[#keep + 1] = o
		end
	end
	save.sponsorOffers = keep
	local n = rng:int(2, 3)
	for _ = 1, n do
		if #save.sponsorOffers < 5 then
			table.insert(save.sponsorOffers, genSponsorOffer(save, rng, team))
		end
	end
	News.add(save, "Новые предложения спонсоров", "Появились новые спонсорские предложения. Загляните в раздел «Финансы».", { kind = "finance" })
end

function Career.acceptSponsor(save, offerId)
	local team = Career.userTeam(save)
	if #team.sponsors >= Career.maxSponsors(team) then
		return false, "Нет свободных слотов (улучшите брендинг-центр)"
	end
	for i, o in ipairs(save.sponsorOffers or {}) do
		if o.id == offerId then
			table.remove(save.sponsorOffers, i)
			o.endDay = save.day + o.months * 30
			team.sponsors[#team.sponsors + 1] = o
			News.add(save, "Новый спонсор: " .. o.name, "Подписан контракт на " .. o.months .. " мес. Ежемесячно: " .. Util.money(o.monthly) .. ".", { kind = "finance" })
			return true
		end
	end
	return false, "Предложение не найдено"
end

function Career.declineSponsor(save, offerId)
	for i, o in ipairs(save.sponsorOffers or {}) do
		if o.id == offerId then
			table.remove(save.sponsorOffers, i)
			return true
		end
	end
	return false
end

local function checkSponsorBonuses(save)
	local team = Career.userTeam(save)
	if not team then
		return
	end
	local events = save.events or {}
	save.events = {}
	for _, s in ipairs(team.sponsors) do
		if not s.paid and s.cond then
			local ok = false
			if s.cond.type == "place" then
				for _, e in ipairs(events) do
					if e.tourId == s.cond.tourId and e.place <= s.cond.place then
						ok = true
					end
				end
			elseif s.cond.type == "rank" then
				ok = (team.rank or 999) <= s.cond.value
			end
			if ok then
				s.paid = true
				team.balance = team.balance + s.bonus
				Career.ledger(save, "sponsorBonus", s.bonus)
				News.add(save, "Бонус спонсора", "«" .. s.name .. "» выплатил бонус " .. Util.money(s.bonus) .. ": " .. s.cond.text .. ".", { kind = "finance" })
			end
		end
	end
	-- влияние на владельца
	for _, e in ipairs(events) do
		if e.place == 1 then
			local gain = (e.kind == "major") and 30 or (e.tier == 1 and 20 or (e.tier == 2 and 12 or 6))
			save.board.security = Util.clamp(save.board.security + math.floor(gain / 2), 0, 100)
			team.rep = Util.clamp((team.rep or 0) + gain / 60, 0, 5)
		end
	end
end

---------------------------------------------------------------------
-- Владелец
---------------------------------------------------------------------
local function monthlyManager(save, rng)
	local m = save.manager
	if not m.skills then
		return
	end
	local ids = { "tactical", "mental", "youngsters", "discipline", "motivation", "judgingAbility", "judgingPotential" }
	local id = rng:pick(ids)
	m.skills[id] = Util.round(math.min(20, m.skills[id] + 0.2), 0.1)
end

---------------------------------------------------------------------
-- Контракты, ИИ-трансферы, старение
---------------------------------------------------------------------
local function freeAgents(save)
	local r = {}
	for _, p in pairs(save.players) do
		if not p.teamId and not p.retired and not p.academy then
			r[#r + 1] = p
		end
	end
	return r
end
Career.freeAgents = freeAgents

function Career.releaseToFree(save, p, team)
	if team then
		Util.removeValue(team.roster, p.id)
		if team.tactics then
			if team.tactics.igl == p.id then
				team.tactics.igl = nil
			end
			if team.tactics.sniper == p.id then
				team.tactics.sniper = nil
			end
		end
	end
	p.history = p.history or {}
	if team then
		p.history[#p.history + 1] = { day = save.day, team = team.name }
	end
	p.teamId = nil
	p.contract = nil
end

local function dailyContracts(save, rng)
	for _, p in pairs(save.players) do
		if p.contract and p.teamId then
			local team = save.teams[p.teamId]
			local left = p.contract.expiry - save.day
			if p.teamId == save.userTeamId then
				if left == 60 then
					News.add(save, "Истекает контракт: " .. p.nick, "Контракт игрока " .. p.nick .. " истекает через 60 дней. Продлите его в профиле игрока.", { kind = "transfer", important = true })
				elseif left <= 0 then
					Career.releaseToFree(save, p, team)
					News.add(save, p.nick .. " покинул команду", "Контракт игрока истёк, и он стал свободным агентом.", { kind = "transfer", important = true })
				end
			elseif left <= 0 then
				if rng:chance(0.7) and #team.roster <= 6 then
					p.contract.expiry = save.day + 365 * rng:int(1, 3)
					p.contract.salary = Gen.salaryFor(Gen.abilityScore(p), p.rep)
				else
					Career.releaseToFree(save, p, team)
				end
			end
		end
	end
end

local function aiSign(save, rng, team, pool)
	-- лучший доступный свободный агент около уровня команды
	local best, bv = nil, -math.huge
	for _, p in ipairs(pool) do
		if not p.teamId then
			local sc = Gen.abilityScore(p)
			local v = -math.abs(sc - team.quality) + (sc > team.quality and 0.5 or 0) + rng:range(0, 1)
			if v > bv then
				best, bv = p, v
			end
		end
	end
	if best then
		Gen.signContract(save, best, team, { years = rng:int(1, 3) })
		News.logMove(save, team, team.name .. " подписывает свободного агента " .. best.nick)
		team.cohesion = team.cohesion * 0.85
		if save.known[best.id] == nil then
			save.known[best.id] = nil
		end
		return best
	end
end

local function weeklyAiTransfers(save, rng)
	local pool = freeAgents(save)
	for _, tid in ipairs(save.teamOrder) do
		local team = save.teams[tid]
		if tid ~= save.userTeamId then
			while #team.roster < 5 do
				if not aiSign(save, rng, team, pool) then
					break
				end
			end
			-- иногда меняют слабейшего
			if rng:chance(0.015) and #team.roster >= 5 then
				local worst, wv = nil, math.huge
				for _, pid in ipairs(team.roster) do
					local s = Gen.abilityScore(save.players[pid])
					if s < wv then
						worst, wv = save.players[pid], s
					end
				end
				local cand, cv = nil, wv + 0.8
				for _, p in ipairs(pool) do
					if not p.teamId then
						local s = Gen.abilityScore(p)
						if s > cv and s < team.quality + 2 then
							cand, cv = p, s
						end
					end
				end
				if cand and worst then
					Career.releaseToFree(save, worst, team)
					Gen.signContract(save, cand, team, { years = 2 })
					News.logMove(save, team, team.name .. " меняет " .. worst.nick .. " на " .. cand.nick)
					team.cohesion = team.cohesion * 0.85
				end
			end
		end
	end
end

-- предложения ИИ по игрокам пользователя
local function aiBids(save, rng)
	local team = Career.userTeam(save)
	if not team or #team.roster < 2 or not rng:chance(0.3) then
		return
	end
	local p = save.players[rng:pick(team.roster)]
	local sc = Gen.abilityScore(p)
	local buyer = nil
	for _, tid in ipairs(save.rankingOrder or save.teamOrder) do
		local t = save.teams[tid]
		if tid ~= team.id and t.quality >= sc - 0.5 and t.quality <= sc + 2.5 and (t.rank or 999) < (team.rank or 999) then
			buyer = t
			if rng:chance(0.3) then
				break
			end
		end
	end
	if not buyer then
		return
	end
	local amount = Util.round(Gen.marketValue(p) * rng:range(0.9, 1.4), 1000)
	save.bids = save.bids or {}
	local bid = { id = Gen.newId(save, "b"), pid = p.id, teamId = buyer.id, amount = amount, expires = save.day + 7 }
	save.bids[#save.bids + 1] = bid
	News.add(save, "Предложение по игроку " .. p.nick, buyer.name .. " предлагает " .. Util.money(amount) .. " за выкуп контракта " .. p.nick .. ".", { kind = "transfer", action = { type = "bid", bidId = bid.id }, important = true, mustRespond = true, sender = buyer.name })
end

function Career.respondBid(save, bidId, accept)
	save.bids = save.bids or {}
	for i, b in ipairs(save.bids) do
		if b.id == bidId then
			table.remove(save.bids, i)
			if b.expires < save.day then
				return false, "Предложение истекло"
			end
			if accept then
				local team = Career.userTeam(save)
				local p = save.players[b.pid]
				if not p or p.teamId ~= team.id then
					return false, "Игрок уже не в команде"
				end
				local buyer = save.teams[b.teamId]
				News.logMove(save, buyer, buyer.name .. " выкупает " .. p.nick .. " у " .. team.name .. " за " .. Util.money(b.amount))
				News.logMove(save, team, p.nick .. " продан в " .. buyer.name)
				Career.releaseToFree(save, p, team)
				Gen.signContract(save, p, buyer, { years = 3, salary = Util.round(((p.contract and p.contract.salary) or Gen.salaryFor(Gen.abilityScore(p), p.rep)) * 1.2, 1000) })
				team.balance = team.balance + b.amount
				Career.ledger(save, "buyoutIn", b.amount)
				News.add(save, p.nick .. " продан", "Игрок перешёл в " .. buyer.name .. ". Получено " .. Util.money(b.amount) .. ".", { kind = "transfer" })
			end
			return true
		end
	end
	return false, "Предложение не найдено"
end

local function yearly(save, rng)
	local retired = 0
	for _, p in pairs(save.players) do
		if not p.retired then
			p.age = p.age + 1
			local retireP = 0
			if p.age >= 36 then
				retireP = 0.7
			elseif p.age >= 33 then
				retireP = 0.25
			elseif p.age >= 30 and not p.teamId then
				retireP = 0.1
			end
			if p.teamId == save.userTeamId then
				retireP = retireP * 0.3
			end
			if rng:chance(retireP) then
				local team = p.teamId and save.teams[p.teamId]
				if team then
					Career.releaseToFree(save, p, team)
					if team.id == save.userTeamId then
						News.add(save, p.nick .. " завершил карьеру", "Игрок объявил о завершении карьеры.", { kind = "transfer", important = true })
					end
				end
				p.retired = true
				retired = retired + 1
			end
		end
	end
	-- удалить давно ушедших (экономия места)
	for id, p in pairs(save.players) do
		if p.retired and not p.teamId then
			save.players[id] = nil
		end
	end
	-- новые молодые таланты
	for _ = 1, retired + 25 do
		Gen.player(save, rng, { level = Util.clamp(rng:normal(8.5, 2.2), 5, 14), age = rng:int(16, 19) })
	end
end

local function academyIntake(save, rng)
	local team = Career.userTeam(save)
	if not team then
		return
	end
	local lvl = team.facilities.academy or 0
	if lvl <= 0 then
		return
	end
	local head = team.staff.AcademyHead and save.staff[team.staff.AcademyHead]
	local q = 6.5 + lvl * 0.6 + (head and (head.skills.youngsters - 10) * 0.08 or 0)
	local n = 2 + lvl
	team.academy = team.academy or {}
	local names = {}
	for _ = 1, n do
		local p = Gen.player(save, rng, { level = q + rng:normal(0, 1), age = rng:int(16, 17), region = team.region })
		p.pot = Util.round(Util.clamp(Gen.abilityScore(p) + rng:range(2, 6 + lvl), 6, 19.6), 0.1)
		p.academy = true
		p.teamId = nil
		p.academyOf = team.id
		p.contract = { salary = 6000, expiry = save.day + 365, status = "Rotation", bonus = 0 }
		team.academy[#team.academy + 1] = p.id
		save.known[p.id] = 100
		names[#names + 1] = p.nick
	end
	News.add(save, "Набор в академию", "В академию пришли новые игроки: " .. table.concat(names, ", ") .. ".", { kind = "info", important = true })
end

function Career.promoteAcademy(save, pid)
	local team = Career.userTeam(save)
	if #team.roster >= Config.MAX_ROSTER then
		return false, "Основной состав заполнен (макс. " .. Config.MAX_ROSTER .. ")"
	end
	if not Util.find(team.academy, pid) then
		return false, "Игрок не в академии"
	end
	local p = save.players[pid]
	Util.removeValue(team.academy, pid)
	p.academy = nil
	p.academyOf = nil
	Gen.signContract(save, p, team, { years = 2, salary = math.max(15000, Gen.salaryFor(Gen.abilityScore(p), p.rep) * 0.7), status = "Rotation" })
	News.add(save, p.nick .. " переведён в основу", "Воспитанник академии подписал профессиональный контракт.", { kind = "transfer" })
	return true
end

function Career.releaseAcademy(save, pid)
	local team = Career.userTeam(save)
	if not Util.find(team.academy, pid) then
		return false, "Игрок не в академии"
	end
	local p = save.players[pid]
	Util.removeValue(team.academy, pid)
	p.academy = nil
	p.academyOf = nil
	p.contract = nil
	return true
end

---------------------------------------------------------------------
-- Скаутинг
---------------------------------------------------------------------
function Career.scoutSlots(save)
	local team = Career.userTeam(save)
	return team.staff.Scout and 5 or 2
end

function Career.scoutDuration(save)
	local team = Career.userTeam(save)
	local s = team.staff.Scout and save.staff[team.staff.Scout]
	if s then
		return math.max(5, 16 - math.floor(s.skills.judgingAbility / 2))
	end
	return 18
end

function Career.startScouting(save, pid)
	if #save.scouting >= Career.scoutSlots(save) then
		return false, "Все скауты заняты"
	end
	for _, a in ipairs(save.scouting) do
		if a.pid == pid then
			return false, "Уже изучается"
		end
	end
	if not save.players[pid] then
		return false, "Игрок не найден"
	end
	save.scouting[#save.scouting + 1] = { pid = pid, endDay = save.day + Career.scoutDuration(save), startDay = save.day }
	return true
end

function Career.cancelScouting(save, pid)
	for i, a in ipairs(save.scouting) do
		if a.pid == pid then
			table.remove(save.scouting, i)
			return true
		end
	end
	return false
end

local function dailyScouting(save)
	local keep = {}
	for _, a in ipairs(save.scouting) do
		local p = save.players[a.pid]
		if p and save.day >= a.endDay then
			save.known[a.pid] = 100
			local team = Career.userTeam(save)
			local scout = team and team.staff.Scout and save.staff[team.staff.Scout]
			local cur = p.teamId and save.teams[p.teamId]
			local status = cur and ("Сейчас он выступает за " .. cur.name .. (p.contract and (", контракт до " .. Calendar.format(p.contract.expiry)) or "") .. ".") or "Сейчас у него нет команды, и он может подписать контракт с кем угодно."
			News.add(save, "Отчёт скаута: " .. p.nick, "Отчёт по игроку " .. p.nick .. " готов. " .. status, { kind = "transfer", sender = scout and scout.nick or "Скаутинг", attach = { type = "player", pid = p.id } })
		elseif p then
			keep[#keep + 1] = a
		end
	end
	save.scouting = keep
end

---------------------------------------------------------------------
-- Инфраструктура
---------------------------------------------------------------------
function Career.upgradeCost(team, id)
	local f = Config.FACILITY_BY_ID[id]
	local lvl = team.facilities[id] or 0
	return Util.round(f.cost * (1.6 ^ lvl), 1000)
end

function Career.upgradeFacility(save, id)
	local team = Career.userTeam(save)
	local f = Config.FACILITY_BY_ID[id]
	if not f then
		return false, "Неизвестный объект"
	end
	local lvl = team.facilities[id] or 0
	if lvl >= f.maxLevel then
		return false, "Максимальный уровень"
	end
	local cost = Career.upgradeCost(team, id)
	if team.balance < cost then
		return false, "Недостаточно средств (" .. Util.money(cost) .. ")"
	end
	team.balance = team.balance - cost
	Career.ledger(save, "facilities", cost)
	team.facilities[id] = lvl + 1
	News.add(save, f.name .. ": уровень " .. (lvl + 1), "Улучшение завершено за " .. Util.money(cost) .. ".", { kind = "finance" })
	return true
end

function Career.downgradeFacility(save, id)
	local team = Career.userTeam(save)
	local lvl = team.facilities[id] or 0
	if lvl <= 0 then
		return false, "Уже минимальный уровень"
	end
	team.facilities[id] = lvl - 1
	return true
end

---------------------------------------------------------------------
-- Новая карьера
---------------------------------------------------------------------
function Career.defaultPractice(save)
	return {
		intensity = "Normal",
		focus = { mechanics = 2, mental = 1, maps = 2, cohesion = 2, rest = 1 },
		maps = { Maps.IDS[1], Maps.IDS[2], Maps.IDS[3] },
	}
end

function Career.newCareer(seed, opts)
	local save = Gen.createWorld(seed)
	local rng = rngOf(save)
	local team
	if opts.mode == "custom" then
		team = Gen.createCustomTeam(save, rng, opts.name or "My Team", opts.short, opts.country or "RU", opts.emblem)
	else
		team = save.teams[opts.teamId]
		if not team then
			-- выбор по индексу в рейтинге
			Tournaments.updateRanking(save)
			team = save.teams[save.rankingOrder[opts.rankIndex or 50] or save.teamOrder[1]]
		end
	end
	storeRng(save, rng)
	save.userTeamId = team.id
	team.isUser = true
	save.practice = Career.defaultPractice(save)
	Career.ensureSchedule(save.practice)
	save.board = { security = 65 }
	-- профиль менеджера
	local mgr = opts.manager or {}
	local presetMul = { great = 0.7, good = 0.85, average = 1.0, poor = 1.25, bad = 1.5 }
	local skills = {}
	for _, sk in ipairs(Config.STAFF_SKILLS) do
		local v = mgr.skills and tonumber(mgr.skills[sk.id]) or 10
		skills[sk.id] = Util.clamp(math.floor(v), 1, 20)
	end
	save.manager.name = mgr.name or "Менеджер"
	save.manager.nation = mgr.nation or team.country
	save.manager.avatar = mgr.avatar or { skin = 2, hair = 1, hairColor = 2, eyes = 1, nose = 1, mouth = 1, beard = 0 }
	save.manager.skills = skills
	save.manager.preset = mgr.preset or "average"
	save.manager.scoreMul = presetMul[save.manager.preset] or 1
	save.manager.joinedDay = 0
	Tournaments.updateRanking(save)
	-- стартовые предпочтения карт для практики
	local famSum = {}
	for _, mid in ipairs(Maps.IDS) do
		famSum[#famSum + 1] = { id = mid, v = 0 }
		for _, pid in ipairs(team.roster) do
			famSum[#famSum].v = famSum[#famSum].v + (save.players[pid].fam[mid] or 50)
		end
	end
	table.sort(famSum, function(a, b)
		return a.v > b.v
	end)
	save.practice.maps = { famSum[1].id, famSum[2].id, famSum[3].id }
	for _, mid in ipairs(Maps.IDS) do
		Gen.ensureMapTactics(save, team, mid)
	end
	team.cohesion = math.min(team.cohesion, Career.chemistry(save, team).cap)
	Career.weeklyPractice(save)
	local r2 = rngOf(save)
	sponsorOffers(save, r2)
	storeRng(save, r2)
	Tournaments.daily(save)
	News.add(save, "Добро пожаловать в " .. team.name .. "!", "Здравствуйте, " .. save.manager.name .. "!\n\nЯ " .. Board.ownerName(save) .. ", владелец " .. team.name .. ". Перейдём сразу к делу: изучите состав и тактику, посмотрите турниры, в которых мы участвуем, и закройте вакансии в персонале. Не забудьте про финансы и скаутинг.\n\nЯ возлагаю на вас большие надежды. Работайте хорошо — и всё будет отлично. Иначе вас уволят, без обид!", { kind = "board", sender = Board.ownerName(save) })
	Board.makeOffer(save)
	return save
end

-- отчёт аналитика перед матчем (за день до игры)
function Career.prematchReports(save)
	local team = Career.userTeam(save)
	if not team then
		return
	end
	local author = (team.staff.Analyst and save.staff[team.staff.Analyst]) or (team.staff.HeadCoach and save.staff[team.staff.HeadCoach])
	if not author then
		return
	end
	for _, id in ipairs(save.tourOrder) do
		local tour = save.tours[id]
		if tour.status == "running" or tour.status == "upcoming" then
			for _, m in ipairs(tour.matches) do
				if not m.done and not m.reported and m.a and m.b and (m.a == team.id or m.b == team.id) and m.day - save.day <= 1 and m.day >= save.day then
					m.reported = true
					local oppId = m.a == team.id and m.b or m.a
					local opp = save.teams[oppId]
					News.add(save, "Отчёт перед матчем: " .. opp.name, "Я подготовил отчёт к матчу против " .. opp.name .. ". Он во вложении ниже.", { kind = "match", sender = author.nick, attach = { type = "prematch", tourId = tour.id, matchId = m.id } })
				end
			end
		end
	end
end

-- понедельник: авто-расписание и снимки для недельной динамики
function Career.weeklyPractice(save)
	local team = Career.userTeam(save)
	local pr = save.practice
	if not team or not pr then
		return
	end
	if pr.auto then
		local e, n = 0, 0
		for _, pid in ipairs(team.roster) do
			e = e + (save.players[pid].energy or 80)
			n = n + 1
		end
		local avg = n > 0 and e / n or 80
		local preset = avg < 55 and "recovery" or (team.cohesion < 50 and "cohesion" or "balanced")
		pr.schedule = Util.deepCopy(Config.PRACTICE_PRESET_BY_ID[preset].week)
		pr.autoPreset = preset
	end
	pr.famSnap = {}
	local lineup = Gen.lineup(save, team)
	for _, mid in ipairs(Maps.IDS) do
		local s = 0
		for _, p in ipairs(lineup) do
			s = s + (p.fam[mid] or 0)
		end
		pr.famSnap[mid] = #lineup > 0 and Util.round(s / #lineup, 0.01) or 0
	end
	pr.abSnap = {}
	for _, pid in ipairs(team.roster) do
		pr.abSnap[pid] = Util.round(Gen.abilityScore(save.players[pid]), 0.01)
	end
end

---------------------------------------------------------------------
-- Ход дня
---------------------------------------------------------------------
function Career.advanceDay(save)
	save.day = save.day + 1
	local rng = rngOf(save)
	local d = Calendar.toDate(save.day)
	local _, todays = Tournaments.userMatchToday(save)
	dailyUserTraining(save, rng, todays ~= nil)
	dailyContracts(save, rng)
	dailyScouting(save)
	for _, hook in ipairs(Career.dailyHooks or {}) do
		hook(save)
	end
	if d.wd == 1 then
		weeklyAiTransfers(save, rng)
		Career.weeklyPractice(save)
	end
	-- истёкшие ставки
	if save.bids then
		local keep = {}
		for _, b in ipairs(save.bids) do
			if b.expires >= save.day then
				keep[#keep + 1] = b
			else
				for _, it in ipairs(save.inbox) do
					if it.action and it.action.bidId == b.id then
						it.done = true
					end
				end
			end
		end
		save.bids = keep
	end
	if d.m == 1 and d.d == 1 then
		yearly(save, rng)
	end
	if d.m == 3 and d.d == 1 then
		academyIntake(save, rng)
	end
	if d.d == 1 then
		monthlyAiGrowth(save, rng)
		monthlyAiFinances(save)
		monthlyFinances(save)
		sponsorOffers(save, rng)
		aiBids(save, rng)
		monthlyManager(save, rng)
		local team = Career.userTeam(save)
		if team then
			team.rankHistory = team.rankHistory or {}
			team.rankHistory[#team.rankHistory + 1] = { day = save.day, rank = team.rank or 999 }
			while #team.rankHistory > 24 do
				table.remove(team.rankHistory, 1)
			end
		end
	end
	storeRng(save, rng)
	Tournaments.daily(save)
	checkSponsorBonuses(save)
	Career.prematchReports(save)
	if d.d == 1 then
		if (d.m == 1 or d.m == 7) and save.day > 10 then
			Board.seasonEnd(save)
		end
		Board.monthly(save)
		Board.checkFired(save)
	end
end

-- «Продолжить»: идём до события (макс. 7 дней)
function Career.continue(save)
	if save.manager.fired then
		return "fired"
	end
	if Tournaments.userMatchToday(save) then
		return "match"
	end
	if News.pending(save) then
		return "respond"
	end
	save.stopFlag = false
	for _ = 1, 7 do
		Career.advanceDay(save)
		if save.manager.fired then
			return "fired"
		end
		if Tournaments.userMatchToday(save) then
			return "match"
		end
		if News.pending(save) then
			return "respond"
		end
		if save.stopFlag then
			return "news"
		end
	end
	return "ok"
end

Career.Board = Board

-- после матча пользователя
function Career.afterUserMatch(save)
	Tournaments.progress(save)
	checkSponsorBonuses(save)
end

return Career

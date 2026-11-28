-- Gen: генерация мира, игроков, персонала + общие расчёты (сила, зарплаты, стоимость)
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Util = require(Shared.Util)
local Config = require(Shared.Config)
local Maps = require(Shared.Maps)
local Names = require(script.Parent.Names)

local Gen = {}

---------------------------------------------------------------------
-- Расчёты
---------------------------------------------------------------------
function Gen.abilityScore(p)
	local s, w = 0, 0
	for id, wt in pairs(Config.ABILITY_WEIGHTS) do
		if wt > 0 then
			s = s + (p.skills[id] or 10) * wt
			w = w + wt
		end
	end
	return s / w
end

function Gen.toStars(score)
	return Util.clamp(Util.round((score - 5) / 2.8, 0.5), 0.5, 5)
end

function Gen.stars(p)
	return Gen.toStars(Gen.abilityScore(p))
end

function Gen.potStars(p)
	return Gen.toStars(math.max(p.pot or 10, Gen.abilityScore(p)))
end

function Gen.salaryFor(score, rep)
	return Util.round(12000 * math.exp(0.33 * (score - 6)) * (0.85 + (rep or 1) * 0.08), 1000)
end

function Gen.marketValue(p)
	local score = Gen.abilityScore(p)
	local pot = math.max(p.pot or score, score)
	local youth = math.max(0, 24 - (p.age or 24)) * 0.12
	local v = Gen.salaryFor(score, p.rep) * (2.2 + youth) + Gen.salaryFor(pot, p.rep) * youth
	if p.age and p.age > 29 then
		v = v * (1 - (p.age - 29) * 0.1)
	end
	return Util.round(math.max(v, 5000), 1000)
end

function Gen.staffScore(s)
	local role = Config.STAFF_ROLE_BY_ID[s.role or s.bestRole or "HeadCoach"]
	local total = 0
	for _, k in ipairs(role.key) do
		total = total + (s.skills[k] or 10)
	end
	return total / #role.key
end

function Gen.staffStars(s)
	return Gen.toStars(Gen.staffScore(s))
end

function Gen.staffSalary(s)
	return Util.round(8000 * math.exp(0.25 * (Gen.staffScore(s) - 6)), 1000)
end

-- рейтинг позиции по навыкам
local POS_WEIGHTS = {
	Anchor = { composure = 1, crosshair = 1, utility = 0.8, consistency = 0.7 },
	Rotator = { gamesense = 1, decisions = 1, movement = 0.6, teamwork = 0.6 },
	Mid = { aim = 1, reactions = 1, gamesense = 0.8, flicks = 0.6 },
	Entry = { reactions = 1, flicks = 0.8, movement = 0.8, aim = 0.8 },
	Support = { utility = 1.2, teamwork = 1, spray = 0.6 },
	Lurker = { gamesense = 1, composure = 1, decisions = 0.7, movement = 0.5 },
	Closer = { composure = 1, consistency = 1, decisions = 0.8, spray = 0.6 },
}

local function posFromSkills(p, pos)
	local s, w = 0, 0
	for k, wt in pairs(POS_WEIGHTS[pos]) do
		s = s + (p.skills[k] or 10) * wt
		w = w + wt
	end
	return s / w
end

---------------------------------------------------------------------
-- Игроки
---------------------------------------------------------------------
local ARCHETYPES = {
	rifler = { aim = 1.5, spray = 1.5, rifles = 1.5, crosshair = 1 },
	awper = { snipers = 4, flicks = 2, reactions = 1, rifles = -1, spray = -1 },
	igl = { leadership = 6, gamesense = 2, decisions = 2, aim = -1.5, reactions = -1 },
	entry = { reactions = 2, movement = 2, flicks = 1, aggression = 4, composure = -1 },
	support = { utility = 3, teamwork = 3, spray = 1, aggression = -2 },
	lurker = { gamesense = 2, composure = 2, decisions = 1, aggression = -3 },
}
local ARCH_LIST = { "rifler", "rifler", "awper", "igl", "entry", "support", "lurker" }
local ARCH_POS = {
	rifler = { Rotator = 0.3, Mid = 0.4, Closer = 0.3 },
	awper = { Mid = 0.5, Anchor = 0.3, Lurker = 0.4, Entry = -0.3 },
	igl = { Rotator = 0.5, Support = 0.6, Entry = -0.4 },
	entry = { Entry = 1.0, Mid = 0.3, Anchor = -0.4, Lurker = -0.4 },
	support = { Support = 1.0, Anchor = 0.5 },
	lurker = { Lurker = 1.0, Rotator = 0.3, Entry = -0.4 },
}

function Gen.pickCountry(rng, region)
	local list, weights = {}, {}
	for _, c in ipairs(Config.COUNTRIES) do
		if not region or c.region == region then
			list[#list + 1] = c
			weights[#weights + 1] = c.w
		end
	end
	return (rng:weighted(list, weights))
end

local function langsFor(rng, country, age, level)
	local langs = {}
	for i, l in ipairs(country.langs) do
		langs[l] = i == 1 and 100 or rng:int(60, 100)
	end
	if not langs.en then
		local lvl = level or 10
		local p = Util.clamp(0.4 + (lvl - 8) * 0.08 + (age - 16) * 0.01, 0.3, 0.97)
		if rng:chance(p) then
			langs.en = lvl >= 12 and rng:int(50, 95) or rng:int(25, 85)
		end
	end
	if country.region == "CIS" and not langs.ru then
		langs.ru = rng:int(50, 100)
	end
	if rng:chance(0.06) then
		local others = Util.keys(Config.LANGUAGES)
		local l = rng:pick(others)
		if not langs[l] then
			langs[l] = rng:int(20, 70)
		end
	end
	return langs
end

function Gen.newId(save, prefix)
	save.nextId = (save.nextId or 1000) + 1
	return prefix .. tostring(save.nextId)
end

-- opts: level (средний навык), age, country, region, pot
function Gen.player(save, rng, opts)
	opts = opts or {}
	local country = opts.country and Config.COUNTRY_BY_CODE[opts.country] or Gen.pickCountry(rng, opts.region)
	local age = opts.age or rng:int(17, 31)
	local level = opts.level or 10
	-- кривая возраста: молодые чуть слабее
	local agePenalty = 0
	if age < 21 then
		agePenalty = (21 - age) * 0.45
	elseif age > 29 then
		agePenalty = (age - 29) * 0.35
	end
	local cur = level - agePenalty
	local arch = opts.arch or rng:pick(ARCH_LIST)
	local bias = ARCHETYPES[arch]
	local p = {
		id = Gen.newId(save, "p"),
		nick = Names.nick(rng, save.usedNicks),
		country = country.code,
		age = age,
		langs = langsFor(rng, country, age, level),
		arch = arch,
		skills = {},
		personality = {},
		mood = rng:int(55, 75),
		energy = rng:int(80, 100),
		stats = { m = 0, k = 0, d = 0, rs = 0, mvp = 0, w = 0 },
		trophies = 0,
		history = {},
	}
	for _, id in ipairs(Config.SKILLS) do
		local v = cur + (bias[id] or 0) + rng:normal(0, 1.6)
		if id == "aggression" then
			v = 10 + (bias[id] or 0) + rng:normal(0, 3.5)
		elseif id == "leadership" and not bias[id] then
			v = cur - 3 + rng:normal(0, 2.5)
		end
		p.skills[id] = Util.round(Util.clamp(v, 1, 20), 0.1)
	end
	-- потенциал
	local score = Gen.abilityScore(p)
	local growth = 0
	if age < 25 then
		growth = (25 - age) * rng:range(0.15, 0.7)
	end
	p.pot = Util.round(Util.clamp(opts.pot or (score + growth + rng:range(0, 0.8)), score, 19.6), 0.1)
	for _, tr in ipairs(Config.PERSONALITY) do
		p.personality[tr.id] = rng:int(2, 19)
	end
	p.iglPref = arch == "igl" and "primary" or (rng:chance(0.15) and "secondary" or "none")
	p.sniperPref = arch == "awper" and "primary" or (rng:chance(0.12) and "secondary" or "none")
	-- позиции
	p.posR, p.posLike = {}, {}
	local posBias = ARCH_POS[arch] or {}
	local avgSkill = score
	for _, pos in ipairs(Config.DEF_POSITIONS) do
		local r = 3 + (posFromSkills(p, pos) - avgSkill) / 1.6 + (avgSkill - 11) * 0.12 + (posBias[pos] or 0) + rng:normal(0, 0.45)
		p.posR[pos] = Util.clamp(Util.round(r, 0.5), 1, 5)
		p.posLike[pos] = rng:chance(0.2) and 1 or (rng:chance(0.12) and -1 or 0)
	end
	for _, pos in ipairs(Config.ATT_POSITIONS) do
		local r = 3 + (posFromSkills(p, pos) - avgSkill) / 1.6 + (avgSkill - 11) * 0.12 + (posBias[pos] or 0) + rng:normal(0, 0.45)
		p.posR[pos] = Util.clamp(Util.round(r, 0.5), 1, 5)
		p.posLike[pos] = rng:chance(0.2) and 1 or (rng:chance(0.12) and -1 or 0)
	end
	-- карты
	p.fam, p.mapLike = {}, {}
	local baseFam = Util.clamp(35 + (level - 8) * 3.5, 20, 75)
	for _, mid in ipairs(Maps.IDS) do
		p.fam[mid] = Util.clamp(math.floor(baseFam + rng:normal(0, 10)), 5, 95)
		p.mapLike[mid] = 0
	end
	local ids = Util.copy(Maps.IDS)
	rng:shuffle(ids)
	p.mapLike[ids[1]] = 1
	p.fam[ids[1]] = math.min(98, p.fam[ids[1]] + 15)
	if rng:chance(0.6) then
		p.mapLike[ids[2]] = 1
		p.fam[ids[2]] = math.min(98, p.fam[ids[2]] + 8)
	end
	p.mapLike[ids[7]] = -1
	p.fam[ids[7]] = math.max(5, p.fam[ids[7]] - 12)
	p.rep = Util.clamp(Util.round((score - 6) / 2.4 + rng:range(-0.4, 0.4), 0.1), 0, 5)
	save.players[p.id] = p
	return p
end

function Gen.signContract(save, p, team, opts)
	opts = opts or {}
	local score = Gen.abilityScore(p)
	p.teamId = team and team.id or nil
	p.contract = team and {
		salary = opts.salary or Gen.salaryFor(score, p.rep),
		expiry = opts.expiry or (save.day + 365 * (opts.years or 2)),
		status = opts.status or "Regular",
		bonus = opts.bonus or 0,
	} or nil
	if team then
		if not Util.find(team.roster, p.id) then
			team.roster[#team.roster + 1] = p.id
		end
	end
end

---------------------------------------------------------------------
-- Персонал
---------------------------------------------------------------------
function Gen.staff(save, rng, opts)
	opts = opts or {}
	local country = Gen.pickCountry(rng, opts.region)
	local level = opts.level or 10
	local s = {
		id = Gen.newId(save, "s"),
		nick = Names.nick(rng, save.usedNicks),
		country = country.code,
		age = rng:int(24, 52),
		langs = langsFor(rng, country, 30, level),
		skills = {},
		interest = {},
	}
	for _, sk in ipairs(Config.STAFF_SKILLS) do
		s.skills[sk.id] = Util.round(Util.clamp(level + rng:normal(0, 2.5), 1, 20), 0.1)
	end
	local best, bv = nil, -1
	for _, r in ipairs(Config.STAFF_ROLES) do
		local v = 0
		for _, k in ipairs(r.key) do
			v = v + s.skills[k]
		end
		v = v / #r.key + rng:normal(0, 1)
		s.interest[r.id] = Util.clamp(math.floor(v * 5), 5, 100)
		if v > bv then
			best, bv = r.id, v
		end
	end
	s.bestRole = opts.role or best
	s.rep = Util.clamp(Util.round((level - 6) / 2.6, 0.1), 0, 5)
	save.staff[s.id] = s
	return s
end

function Gen.hireStaff(save, s, team, role, opts)
	opts = opts or {}
	s.teamId = team.id
	s.role = role
	s.contract = { salary = opts.salary or Gen.staffSalary(s), expiry = opts.expiry or (save.day + 365 * 2) }
	team.staff[role] = s.id
end

---------------------------------------------------------------------
-- Тактика по умолчанию (ИИ и стартовая у пользователя)
---------------------------------------------------------------------
local PERMS = nil
local function permutations()
	if PERMS then
		return PERMS
	end
	PERMS = {}
	local function permute(arr, n)
		if n == 1 then
			PERMS[#PERMS + 1] = Util.copy(arr)
			return
		end
		for i = 1, n do
			arr[i], arr[n] = arr[n], arr[i]
			permute(arr, n - 1)
			arr[i], arr[n] = arr[n], arr[i]
		end
	end
	permute({ 1, 2, 3, 4, 5 }, 5)
	return PERMS
end

-- лучшая расстановка 5 игроков по слотам
function Gen.bestAssignment(players, slots, mapId)
	local best, bv = nil, -math.huge
	for _, perm in ipairs(permutations()) do
		local v = 0
		for si = 1, 5 do
			local p = players[perm[si]]
			if p then
				local pos = slots[si].pos
				v = v + (p.posR[pos] or 2) + (p.posLike[pos] or 0) * 0.3
			end
		end
		if v > bv then
			best, bv = perm, v
		end
	end
	local out = {}
	for si = 1, 5 do
		local p = players[best[si]]
		out[slots[si].id] = p and p.id or nil
	end
	return out
end

function Gen.lineup(save, team)
	local r = {}
	for i = 1, math.min(5, #team.roster) do
		r[i] = save.players[team.roster[i]]
	end
	return r
end

function Gen.defaultTactics()
	return {
		mentality = "Balanced",
		defense = { pushing = "Sometimes", stack = "Sometimes", forceBuy = "Sometimes" },
		attack = { pace = "Balanced", forceBuy = "Sometimes" },
		maps = {},
		igl = nil,
		sniper = nil,
		mapPriority = {},
	}
end

-- гарантирует наличие расстановки на карте
function Gen.ensureMapTactics(save, team, mapId)
	team.tactics = team.tactics or Gen.defaultTactics()
	local t = team.tactics
	t.maps = t.maps or {}
	local lineup = Gen.lineup(save, team)
	local mt = t.maps[mapId]
	local valid = mt ~= nil
	if mt then
		local seen = {}
		for _, slot in ipairs(Config.DEF_SLOTS) do
			local pid = mt.def[slot.id]
			if not pid or seen[pid] or not Util.find(team.roster, pid) or Util.find(team.roster, pid) > 5 then
				valid = false
			end
			if pid then
				seen[pid] = true
			end
		end
		local seenA = {}
		for _, slot in ipairs(Config.ATT_SLOTS) do
			local pid = mt.att[slot.id]
			if not pid or seenA[pid] or not Util.find(team.roster, pid) or Util.find(team.roster, pid) > 5 then
				valid = false
			end
			if pid then
				seenA[pid] = true
			end
		end
	end
	if not valid then
		mt = {
			def = Gen.bestAssignment(lineup, Config.DEF_SLOTS, mapId),
			att = Gen.bestAssignment(lineup, Config.ATT_SLOTS, mapId),
			sitePref = (mt and mt.sitePref) or "Balanced",
			defSpots = mt and mt.defSpots or nil,
			attSpots = mt and mt.attSpots or nil,
			strats = mt and mt.strats or nil,
		}
		t.maps[mapId] = mt
	end
	-- IGL / снайпер
	local function inLineup(pid)
		local i = pid and Util.find(team.roster, pid)
		return i and i <= 5
	end
	if t.igl2 and (not inLineup(t.igl2) or t.igl2 == t.igl) then
		t.igl2 = nil
	end
	if t.sniper2 and (not inLineup(t.sniper2) or t.sniper2 == t.sniper) then
		t.sniper2 = nil
	end
	if not inLineup(t.igl) then
		local best, bv = nil, -1
		for _, p in ipairs(lineup) do
			local v = p.skills.leadership + p.skills.gamesense * 0.5 + (p.iglPref == "primary" and 4 or (p.iglPref == "secondary" and 2 or 0))
			if v > bv then
				best, bv = p, v
			end
		end
		t.igl = best and best.id
	end
	if not inLineup(t.sniper) then
		local best, bv = nil, -1
		for _, p in ipairs(lineup) do
			if p.id ~= t.igl or #lineup < 2 then
				local v = p.skills.snipers + (p.sniperPref == "primary" and 4 or (p.sniperPref == "secondary" and 2 or 0))
				if v > bv then
					best, bv = p, v
				end
			end
		end
		t.sniper = best and best.id
	end
	return mt
end

-- сила команды на карте (для быстрой симуляции), ~ 0..100
function Gen.teamStrength(save, team, mapId)
	local lineup = Gen.lineup(save, team)
	if #lineup == 0 then
		return 10
	end
	local s = 0
	for _, p in ipairs(lineup) do
		local sc = Gen.abilityScore(p)
		local fam = mapId and (p.fam[mapId] or 50) or 50
		local en = p.energy or 80
		s = s + sc * 5 + (fam - 50) * 0.08 + (en - 70) * 0.05 + ((p.mood or 60) - 60) * 0.03
	end
	s = s / #lineup
	if #lineup < 5 then
		s = s - (5 - #lineup) * 8
	end
	s = s + ((team.cohesion or 50) - 50) * 0.08
	local coachId = team.staff and team.staff.HeadCoach
	local coach = coachId and save.staff[coachId]
	if coach then
		s = s + (coach.skills.tactical - 10) * 0.08
	end
	return s
end

---------------------------------------------------------------------
-- Создание мира
---------------------------------------------------------------------
local REGION_TOP = { EU = 17.6, CIS = 17.2, NA = 15.6, SA = 16.2, AS = 15.4, OC = 13.8 }
local REGION_BOTTOM = { EU = 6.5, CIS = 6.5, NA = 6.0, SA = 6.0, AS = 6.0, OC = 6.0 }

local TEAM_COLORS = {
	{ 230, 80, 60 }, { 60, 130, 230 }, { 250, 190, 40 }, { 60, 190, 110 }, { 170, 90, 230 }, { 240, 120, 30 },
	{ 30, 190, 200 }, { 220, 60, 140 }, { 120, 200, 60 }, { 200, 200, 210 }, { 120, 80, 50 }, { 255, 90, 90 },
}

function Gen.newTeam(save, rng, region, quality, name)
	local countryWeights = Gen.pickCountry(rng, region)
	local team = {
		id = Gen.newId(save, "t"),
		name = name or Names.team(rng, save.usedTeamNames),
		country = countryWeights.code,
		region = region,
		color = rng:pick(TEAM_COLORS),
		quality = quality,
		rep = Util.clamp(Util.round((quality - 6) / 2.3, 0.1), 0, 5),
		roster = {},
		staff = {},
		facilities = {},
		tactics = Gen.defaultTactics(),
		cohesion = Util.clamp(math.floor(40 + (quality - 6) * 3 + rng:range(-10, 10)), 20, 90),
		results = {},
		recent = {},
		trophies = {},
		sponsors = {},
		academy = {},
		rankHistory = {},
		fans = math.floor(500 * math.exp((quality - 6) * 0.45)),
	}
	-- у каждой команды свой тактический стиль
	local FREQ = { "Never", "Sometimes", "Often" }
	team.tactics.mentality = rng:pick({ "Defensive", "Balanced", "Balanced", "Aggressive" })
	team.tactics.defense = { pushing = rng:pick(FREQ), stack = rng:pick(FREQ), forceBuy = rng:pick(FREQ) }
	team.tactics.attack = { pace = rng:pick({ "Slow", "Balanced", "Balanced", "Fast" }), forceBuy = rng:pick(FREQ), spread = rng:pick({ "Grouped", "Balanced", "Spread" }) }
	team.short = Names.short(team.name)
	team.emblem = Names.emblem(team.name)
	local fl = Util.clamp(math.floor((quality - 6) / 3), 0, 4)
	for _, f in ipairs(Config.FACILITIES) do
		team.facilities[f.id] = Util.clamp(fl + rng:int(-1, 1), 0, f.maxLevel)
	end
	team.facilities.branding = Util.clamp(math.floor((quality - 6) / 1.5), 0, 9)
	save.teams[team.id] = team
	save.teamOrder[#save.teamOrder + 1] = team.id
	return team
end

local function fillRoster(save, rng, team, count)
	local q = team.quality
	local archs = { "igl", "awper", "entry", "rifler", "support", "lurker", "rifler" }
	for i = 1, count do
		local region = rng:chance(0.82) and team.region or nil
		local lvl = q + rng:normal(0, 0.9)
		if i > 5 then
			lvl = lvl - 1.2
		end
		local p = Gen.player(save, rng, { level = lvl, region = region, arch = archs[i] })
		local status = "Regular"
		if i <= 2 and lvl > q + 0.5 then
			status = "Star"
		elseif i > 5 then
			status = "Rotation"
		end
		Gen.signContract(save, p, team, { years = rng:int(1, 3), status = status, expiry = save.day + rng:int(120, 900) })
	end
end

local function finances(team, rng)
	local q = team.quality
	team.balance = Util.round(40000 * math.exp((q - 6) * 0.42) * rng:range(0.8, 1.3), 1000)
	team.ownerMonthly = Util.round(4000 * math.exp((q - 6) * 0.40) * rng:range(0.85, 1.2), 500)
end

function Gen.createWorld(seed)
	local rng = Util.newRng(seed)
	local save = {
		version = Config.SAVE_VERSION,
		seed = seed,
		day = 0,
		nextId = 1000,
		teams = {},
		teamOrder = {},
		players = {},
		staff = {},
		tours = {},
		tourOrder = {},
		inbox = {},
		known = {},
		shortlist = {},
		scouting = {},
		negotiations = {},
		usedNicks = {},
		usedTeamNames = {},
		manager = { score = 0, trophies = 0, seasons = 0 },
		rngState = seed,
	}
	for _, reg in ipairs(Config.REGIONS) do
		local top, bottom = REGION_TOP[reg.id], REGION_BOTTOM[reg.id]
		for i = 1, reg.teams do
			local t = (i - 1) / math.max(1, reg.teams - 1)
			local q = top - (top - bottom) * (t ^ 0.75) + rng:normal(0, 0.35)
			local team = Gen.newTeam(save, rng, reg.id, q)
			fillRoster(save, rng, team, (q > 12 and rng:chance(0.6)) and 6 or 5)
			finances(team, rng)
			-- персонал
			local coach = Gen.staff(save, rng, { level = q - 1 + rng:normal(0, 1.5), region = reg.id, role = "HeadCoach" })
			Gen.hireStaff(save, coach, team, "HeadCoach")
			if q > 10 then
				local an = Gen.staff(save, rng, { level = q - 2, region = reg.id, role = "Analyst" })
				Gen.hireStaff(save, an, team, "Analyst")
			end
			if q > 13 then
				local sc = Gen.staff(save, rng, { level = q - 2, region = reg.id, role = "Scout" })
				Gen.hireStaff(save, sc, team, "Scout")
				local pc = Gen.staff(save, rng, { level = q - 2, region = reg.id, role = "PerformanceCoach" })
				Gen.hireStaff(save, pc, team, "PerformanceCoach")
			end
			-- владелец покрывает текущие расходы
			local monthly = 0
			for _, pid in ipairs(team.roster) do
				monthly = monthly + save.players[pid].contract.salary / 12
			end
			for _, sid in pairs(team.staff) do
				monthly = monthly + save.staff[sid].contract.salary / 12
			end
			for _, f in ipairs(Config.FACILITIES) do
				monthly = monthly + (team.facilities[f.id] or 0) * f.upkeep
			end
			team.ownerMonthly = Util.round(monthly * rng:range(0.92, 1.08), 500)
			-- стартовые очки рейтинга (история прошлого сезона)
			local pts = math.floor(math.max(0, (q - 6.5)) ^ 2.3 * 6 * rng:range(0.75, 1.25))
			team.results[#team.results + 1] = { day = -60, pts = pts, src = "Прошлый сезон" }
		end
	end
	-- свободные агенты
	for _ = 1, 170 do
		local lvl = Util.clamp(rng:normal(9.5, 2.6), 5, 16.5)
		Gen.player(save, rng, { level = lvl, age = rng:int(16, 33) })
	end
	-- свободный персонал
	for _ = 1, 70 do
		Gen.staff(save, rng, { level = Util.clamp(rng:normal(10, 3), 4, 18) })
	end
	save.rngState = rng.s
	return save
end

-- Своя организация пользователя
function Gen.createCustomTeam(save, rng, name, short, countryCode, emblem)
	local country = Config.COUNTRY_BY_CODE[countryCode] or Config.COUNTRIES[1]
	local team = Gen.newTeam(save, rng, country.region, 7.2, name)
	team.short = (short and #short > 0) and short:upper():sub(1, 4) or team.short
	if emblem and Util.find(Names.EMBLEM_CHOICES, emblem) then
		team.emblem = emblem
	end
	team.country = country.code
	team.rep = 0.3
	team.cohesion = 35
	for i = 1, 5 do
		local p = Gen.player(save, rng, { level = 7.6 + rng:normal(0, 0.7), country = rng:chance(0.7) and country.code or nil, region = country.region, age = rng:int(17, 23) })
		Gen.signContract(save, p, team, { years = 1, status = i == 1 and "Star" or "Regular" })
	end
	team.balance = 75000
	team.ownerMonthly = 11500
	for _, f in ipairs(Config.FACILITIES) do
		team.facilities[f.id] = 0
	end
	local coach = Gen.staff(save, rng, { level = 8, region = country.region, role = "HeadCoach" })
	Gen.hireStaff(save, coach, team, "HeadCoach")
	team.results[#team.results + 1] = { day = -60, pts = 0, src = "Основание" }
	return team
end

return Gen

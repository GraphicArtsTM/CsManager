-- Tournaments: лиги, кубки, мейджоры, рейтинг
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Util = require(Shared.Util)
local Config = require(Shared.Config)
local Maps = require(Shared.Maps)
local Calendar = require(Shared.Calendar)
local QuickSim = require(Shared.QuickSim)
local Gen = require(script.Parent.Gen)
local News = require(script.Parent.News)
local Ledger = require(script.Parent.Ledger)

local T = {}

local REGION_WEIGHT = { EU = 1.0, CIS = 0.95, NA = 0.8, SA = 0.8, AS = 0.75, OC = 0.55 }
local PLACE_SHARE = { [1] = 0.40, [2] = 0.20, [3] = 0.09, [5] = 0.035, [9] = 0.0125 }
local CUP_PTS = { [1] = 400, [2] = 280, [3] = 180, [5] = 100, [9] = 50 }
local LEAGUE_PTS = { [1] = 160, [2] = 110, [3] = 80, [5] = 40 }

local CUP_TIERS = {
	{ tier = 1, name = "Elite Masters", band = { 1, 16 }, prize = 400000, ptsMul = 1.0, bo = 3 },
	{ tier = 2, name = "Pro Series", band = { 17, 40 }, prize = 120000, ptsMul = 0.45, bo = 3 },
	{ tier = 3, name = "Challenger Cup", band = { 41, 80 }, prize = 40000, ptsMul = 0.2, bo = 3 },
	{ tier = 4, name = "Open Cup", band = { 81, 999 }, prize = 12000, ptsMul = 0.08, bo = 1 },
}
T.CUP_TIERS = CUP_TIERS

local HOSTS = { "EU", "NA", "CIS", "AS", "SA", "EU", "OC", "NA" }

local function placeKey(place)
	if place == 1 then
		return 1
	elseif place == 2 then
		return 2
	elseif place <= 4 then
		return 3
	elseif place <= 8 then
		return 5
	end
	return 9
end

local function rngOf(save)
	local rng = Util.newRng(save.rngState or 1)
	return rng
end

local function storeRng(save, rng)
	save.rngState = rng.s
end

---------------------------------------------------------------------
-- Площадки, перелёты, взносы, репутация
---------------------------------------------------------------------
local QUAL_FEE = { 2500, 1000, 500 }

function T.isOnline(tour)
	return tour.kind == "league" or tour.kind == "qual" or tour.tier == 4
end

function T.travelCost(save, tour, teamId)
	if T.isOnline(tour) then
		return 0
	end
	local team = save.teams[teamId or save.userTeamId]
	local dist = Config.TRAVEL[team.region][tour.region] or 0
	local staffN = 0
	for _ in pairs(team.staff or {}) do
		staffN = staffN + 1
	end
	local base = dist == 0 and 2500 or dist * 6500
	return Util.round(base * (1 + (#team.roster + staffN) * 0.08), 100)
end

function T.entryFee(tour)
	if tour.kind == "qual" then
		return QUAL_FEE[tour.tier] or 0
	elseif tour.tier == 4 and tour.kind == "cup" then
		return 300
	end
	return 0
end

function T.reputation(tour)
	if tour.kind == "major" then
		return 5
	elseif tour.kind == "league" then
		return Util.clamp(Util.round(3.5 * (tour.ptsMul or 0.5) + 0.5, 0.5), 0.5, 4)
	elseif tour.kind == "qual" then
		return ({ 3, 2, 1.5 })[tour.tier] or 1
	end
	return ({ 4.5, 3.5, 2.5, 1.5 })[tour.tier] or 1
end

local function datesOverlap(a, b)
	return a.startDay <= (b.endDay or b.startDay) and (a.endDay or a.startDay) >= b.startDay
end

-- турнир, с которым пересекается участие пользователя
function T.conflictFor(save, tour)
	local uid = save.userTeamId
	if tour.kind == "league" then
		return nil
	end
	for _, id in ipairs(save.tourOrder) do
		local o = save.tours[id]
		if o ~= tour and o.kind ~= "league" and o.status ~= "finished" then
			local mine = Util.find(o.teams, uid) ~= nil or o.invites[uid] == "accepted"
			if mine and datesOverlap(o, tour) then
				return o
			end
		end
	end
	return nil
end

---------------------------------------------------------------------
-- Рейтинг
---------------------------------------------------------------------
-- очки рейтинга за матч: победа над сильным соперником ценится выше, поражение немного отнимает
function T.matchPoints(save, tour, winnerId, loserId)
	local w, l = save.teams[winnerId], save.teams[loserId]
	local f = Util.clamp(((l.points or 0) + 60) / ((w.points or 0) + 60), 0.5, 2)
	local win = math.max(1, math.floor((2 + 12 * (tour.ptsMul or 0.3)) * f + 0.5))
	local loss = math.floor(win * 0.4 + 0.5)
	return win, loss
end

-- прогноз места в рейтинге, если очки команды изменятся на delta
function T.forecast(save, teamId, delta)
	local team = save.teams[teamId]
	local pts = math.max(0, (team.points or 0) + delta)
	local rank = 1
	for _, id in ipairs(save.rankingOrder or save.teamOrder) do
		if id ~= teamId and (save.teams[id].points or 0) > pts then
			rank = rank + 1
		end
	end
	return rank, pts
end

function T.updateRanking(save)
	local day = save.day
	local list = {}
	for _, id in ipairs(save.teamOrder) do
		local team = save.teams[id]
		local pts = 0
		local keep = {}
		for _, r in ipairs(team.results) do
			local age = day - r.day
			if age < 365 then
				pts = pts + r.pts * (1 - age / 365 * 0.6)
				keep[#keep + 1] = r
			end
		end
		team.results = keep
		team.points = math.max(0, math.floor(pts + 0.5))
		list[#list + 1] = team
	end
	table.sort(list, function(a, b)
		if a.points == b.points then
			return a.quality > b.quality
		end
		return a.points > b.points
	end)
	for i, team in ipairs(list) do
		team.rank = i
	end
	save.rankingOrder = Util.map(list, function(t)
		return t.id
	end)
end

---------------------------------------------------------------------
-- Создание турниров
---------------------------------------------------------------------
local function newTour(save, fields)
	save.tourSeq = (save.tourSeq or 0) + 1
	local tour = {
		id = "tr" .. save.tourSeq,
		status = "upcoming",
		matches = {},
		teams = {},
		table = {},
		placements = {},
		invites = {},
		stage = 0,
	}
	for k, v in pairs(fields) do
		tour[k] = v
	end
	save.tours[tour.id] = tour
	save.tourOrder[#save.tourOrder + 1] = tour.id
	return tour
end

local function addMatch(save, tour, day, a, b, bo, stage, label)
	save.matchSeq = (save.matchSeq or 0) + 1
	local m = { id = "m" .. save.matchSeq, day = day, a = a, b = b, bo = bo, stage = stage, label = label, done = false }
	tour.matches[#tour.matches + 1] = m
	return m
end

-- круговой турнир (метод круга)
local function roundRobin(ids)
	local list = Util.copy(ids)
	if #list % 2 == 1 then
		list[#list + 1] = "BYE"
	end
	local n = #list
	local rounds = {}
	for r = 1, n - 1 do
		local pairsR = {}
		for i = 1, n / 2 do
			local a, b = list[i], list[n - i + 1]
			if a ~= "BYE" and b ~= "BYE" then
				if r % 2 == 0 then
					a, b = b, a
				end
				pairsR[#pairsR + 1] = { a, b }
			end
		end
		rounds[#rounds + 1] = pairsR
		-- вращение (первый фиксирован)
		local last = table.remove(list)
		table.insert(list, 2, last)
	end
	return rounds
end

local function nextWeekday(day, wd)
	local d = day
	while Calendar.toDate(d).wd ~= wd do
		d = d + 1
	end
	return d
end

function T.createLeagues(save, seasonStart)
	local rng = rngOf(save)
	T.updateRanking(save)
	local firstWed = nextWeekday(seasonStart + 3, 3)
	local t = Calendar.toDate(seasonStart)
	local seasonName = (t.m <= 6) and ("Весна " .. t.y) or ("Осень " .. t.y)
	for _, reg in ipairs(Config.REGIONS) do
		local teams = {}
		for _, id in ipairs(save.teamOrder) do
			local team = save.teams[id]
			if team.region == reg.id then
				teams[#teams + 1] = team
			end
		end
		table.sort(teams, function(a, b)
			return (a.rank or 999) < (b.rank or 999)
		end)
		local divs = {}
		local i = 1
		while i <= #teams do
			local chunk = Util.slice(teams, i, i + 7)
			i = i + 8
			if #chunk < 4 and #divs > 0 then
				for _, tm in ipairs(chunk) do
					table.insert(divs[#divs], tm)
				end
			else
				divs[#divs + 1] = chunk
			end
		end
		for d, chunk in ipairs(divs) do
			local ids = Util.map(chunk, function(x)
				return x.id
			end)
			local rw = REGION_WEIGHT[reg.id] * (0.5 ^ (d - 1))
			local tour = newTour(save, {
				name = reg.name .. " Лига " .. (d == 1 and "Премьер" or ("Див. " .. d)) .. " — " .. seasonName,
				short = reg.id .. " D" .. d,
				kind = "league",
				tier = math.min(4, d + (reg.id == "OC" and 1 or 0)),
				region = reg.id,
				div = d,
				teams = ids,
				startDay = firstWed,
				prize = Util.round(150000 * rw, 1000),
				ptsMul = rw,
				bo = 1,
			})
			for _, id in ipairs(ids) do
				tour.table[id] = { w = 0, l = 0, rd = 0, p = 0 }
			end
			local rounds = roundRobin(ids)
			rng:shuffle(rounds)
			for r, pr in ipairs(rounds) do
				for _, m in ipairs(pr) do
					addMatch(save, tour, firstWed + (r - 1) * 7, m[1], m[2], 1, "group", "Тур " .. r)
				end
			end
			tour.groupEnd = firstWed + (#rounds - 1) * 7
			tour.endDay = tour.groupEnd + 10
		end
	end
	storeRng(save, rng)
end

local function cupHost(save, idx)
	return HOSTS[(idx % #HOSTS) + 1]
end

function T.createCups(save, startDay)
	save.cupSeq = (save.cupSeq or 0) + 1
	local idx = save.cupSeq
	local d = Calendar.toDate(startDay)
	local halfKey = d.y .. "-" .. ((d.m <= 6) and 1 or 2)
	save.majors = save.majors or {}
	local isMajor = (d.m == 6 or d.m == 11) and not save.majors[halfKey]
	if isMajor then
		save.majors[halfKey] = true
	end
	local host = cupHost(save, idx)
	for _, ct in ipairs(CUP_TIERS) do
		local name = ct.name
		local prize = ct.prize
		local ptsMul = ct.ptsMul
		local kind = "cup"
		if ct.tier == 1 and isMajor then
			name = "CLUTCH Major"
			prize = 1000000
			ptsMul = 1.7
			kind = "major"
		end
		local tour = newTour(save, {
			name = name .. " " .. Config.MONTHS_SHORT[d.m] .. " " .. d.y,
			short = name,
			kind = kind,
			tier = ct.tier,
			region = (ct.tier == 4) and host or host,
			startDay = startDay,
			endDay = startDay + 3,
			prize = prize,
			ptsMul = ptsMul,
			bo = ct.bo,
			band = ct.band,
			status = "invite",
			deadline = startDay - 3,
		})
		-- онлайн-квалификация (2 места в основной сетке)
		if ct.tier <= 3 then
			local qual = newTour(save, {
				name = "Квалификация " .. tour.name,
				short = "Квал. " .. name,
				kind = "qual",
				tier = ct.tier,
				region = host,
				startDay = startDay - 8,
				endDay = startDay - 6,
				prize = 0,
				ptsMul = ptsMul * 0.08,
				bo = 1,
				band = { ct.band[2] + 1, ct.band[2] + 48 },
				status = "invite",
				deadline = startDay - 9,
				qualOf = tour.id,
			})
			tour.qualId = qual.id
		end
		-- приглашение пользователю
		local user = save.userTeamId and save.teams[save.userTeamId]
		if user and user.rank and user.rank >= ct.band[1] and user.rank <= ct.band[2] then
			tour.invites[user.id] = "pending"
			local venue = T.isOnline(tour) and "онлайн" or ("LAN, " .. Config.REGION_BY_ID[tour.region].name)
			News.add(save, "Приглашение: " .. tour.name, "Здравствуйте!\n\nПриглашаем вашу команду в основной этап турнира «" .. tour.name .. "» (" .. venue .. ").\nСтарт: " .. Calendar.format(startDay) .. "\nПризовой фонд: " .. Util.money(prize) .. "\nРасходы на перелёт: " .. Util.money(T.travelCost(save, tour)) .. "\n\nОтветьте до " .. Calendar.format(tour.deadline) .. ".", { kind = "invite", sender = name, action = { type = "invite", tourId = tour.id }, important = true })
		end
	end
end

-- пользователь отвечает на приглашение / регистрируется
function T.respondInvite(save, tourId, accept)
	local tour = save.tours[tourId]
	if not tour or tour.status ~= "invite" then
		return false, "Регистрация закрыта"
	end
	local uid = save.userTeamId
	local user = save.teams[uid]
	if tour.invites[uid] == nil and accept then
		if tour.kind == "qual" then
			local main = save.tours[tour.qualOf]
			if main and main.invites[uid] ~= nil then
				return false, "Вы уже приглашены в основной этап этого турнира"
			end
			if not user.rank or user.rank < tour.band[1] or user.rank > tour.band[2] then
				return false, "Квалификация доступна командам с рейтингом #" .. tour.band[1] .. "–#" .. tour.band[2]
			end
		elseif tour.tier ~= 4 then
			return false, "Нет приглашения — попробуйте пройти квалификацию"
		end
	end
	if accept then
		local c = T.conflictFor(save, tour)
		if c then
			return false, "Нельзя записаться: «" .. tour.name .. "» пересекается по датам с «" .. c.name .. "», где вы уже участвуете"
		end
		local fee = T.entryFee(tour)
		if fee > 0 and user.balance < fee then
			return false, "Недостаточно средств для взноса " .. Util.money(fee)
		end
	end
	tour.invites[uid] = accept and "accepted" or "declined"
	if accept then
		News.add(save, "Заявка принята: " .. tour.name, "Мы получили вашу заявку на «" .. tour.name .. "». Окончательный список участников и расписание будут объявлены " .. Calendar.format(tour.deadline) .. ".", { kind = "invite", sender = tour.short or tour.name })
	end
	return true
end

local function finalizeParticipants(save, tour)
	local rng = rngOf(save)
	T.updateRanking(save)
	local busy = {}
	for _, id in ipairs(save.tourOrder) do
		local other = save.tours[id]
		if other ~= tour and other.kind ~= "league" and other.status ~= "invite" and other.status ~= "finished" then
			if other.startDay <= tour.endDay and other.endDay >= tour.startDay then
				for _, tid in ipairs(other.teams) do
					busy[tid] = true
				end
			end
		end
	end
	local uid = save.userTeamId
	local candidates = {}
	for _, id in ipairs(save.rankingOrder) do
		local team = save.teams[id]
		if not busy[id] and team.rank >= tour.band[1] and team.rank <= tour.band[2] and #team.roster >= 5 then
			local ok = true
			if id == uid then
				local st = tour.invites[id]
				ok = (st == "accepted" or st == "pending")
			end
			if ok then
				candidates[#candidates + 1] = team
			end
		end
	end
	-- открытый кубок: пользователь мог зарегистрироваться вне диапазона
	if tour.tier == 4 and tour.invites[uid] == "accepted" and not busy[uid] then
		local found = false
		for _, c in ipairs(candidates) do
			if c.id == uid then
				found = true
			end
		end
		if not found then
			table.insert(candidates, 1, save.teams[uid])
		end
	end
	local chosen = {}
	-- прошедшие квалификацию
	local qual = tour.qualId and save.tours[tour.qualId]
	local qualified = {}
	if qual then
		for tid, place in pairs(qual.placements) do
			if place <= 2 and not busy[tid] then
				qualified[#qualified + 1] = save.teams[tid]
			end
		end
	end
	local mainSlots = 16 - #qualified
	if tour.kind == "qual" then
		mainSlots = 8
	end
	if tour.tier == 4 then
		-- случайный отбор из открытой регистрации (пользователь гарантирован)
		local pool = {}
		for _, c in ipairs(candidates) do
			if c.id == uid then
				chosen[#chosen + 1] = c
			else
				pool[#pool + 1] = c
			end
		end
		rng:shuffle(pool)
		for _, c in ipairs(pool) do
			if #chosen >= 16 then
				break
			end
			chosen[#chosen + 1] = c
		end
	else
		for _, c in ipairs(candidates) do
			if #chosen >= mainSlots then
				break
			end
			-- пользователь в квалификации гарантирован
			chosen[#chosen + 1] = c
		end
		if tour.kind == "qual" and tour.invites[uid] == "accepted" and not busy[uid] then
			local has = false
			for _, c in ipairs(chosen) do
				if c.id == uid then
					has = true
				end
			end
			if not has then
				chosen[#chosen] = save.teams[uid]
			end
		end
		for _, q in ipairs(qualified) do
			local has = false
			for _, c in ipairs(chosen) do
				if c.id == q.id then
					has = true
				end
			end
			if not has then
				chosen[#chosen + 1] = q
			end
		end
	end
	local target = tour.kind == "qual" and 8 or 16
	-- если не хватает, добираем ближайших по рейтингу
	if #chosen < target then
		local have = {}
		for _, c in ipairs(chosen) do
			have[c.id] = true
		end
		for _, id in ipairs(save.rankingOrder) do
			if #chosen >= target then
				break
			end
			local team = save.teams[id]
			local declined = id == uid and tour.invites[id] == "declined"
			if not have[id] and not busy[id] and not declined and #team.roster >= 5 and team.rank >= tour.band[1] - 10 then
				chosen[#chosen + 1] = team
				have[id] = true
			end
		end
	end
	table.sort(chosen, function(a, b)
		return a.rank < b.rank
	end)
	tour.teams = Util.map(chosen, function(t)
		return t.id
	end)
	tour.status = "upcoming"
	if uid and Util.find(tour.teams, uid) then
		local fee = T.entryFee(tour)
		if fee > 0 then
			save.teams[uid].balance = save.teams[uid].balance - fee
			Ledger.add(save, "fees", fee)
		end
		News.add(save, "Подтверждение участия: " .. tour.name, "Здравствуйте!\n\nПодтверждаем участие вашей команды в «" .. tour.name .. "». Первый матч — " .. Calendar.format(tour.startDay) .. "." .. (fee > 0 and ("\nВзнос за участие: " .. Util.money(fee) .. ".") or ""), { kind = "invite", sender = tour.short or tour.name })
	elseif uid and tour.invites[uid] == "accepted" then
		News.add(save, "Мест нет: " .. tour.name, "К сожалению, вашей команде не хватило места в «" .. tour.name .. "».", { kind = "invite", sender = tour.short or tour.name })
	end
	storeRng(save, rng)
end

-- сетка: посев 1-16, 8-9, ...
local SEED_ORDER = { 1, 16, 8, 9, 5, 12, 4, 13, 6, 11, 3, 14, 7, 10, 2, 15 }
local STAGE_NAMES = { "1/8 финала", "Четвертьфинал", "Полуфинал", "Финал" }

local function startCup(save, tour)
	tour.status = "running"
	tour.stage = 1
	local n = #tour.teams
	local order = {}
	if n == 16 then
		for _, s in ipairs(SEED_ORDER) do
			order[#order + 1] = tour.teams[s]
		end
	elseif n == 8 then
		for _, s in ipairs({ 1, 8, 4, 5, 2, 7, 3, 6 }) do
			order[#order + 1] = tour.teams[s]
		end
	else
		order = Util.copy(tour.teams)
	end
	local firstLabel = ({ [8] = "1/8 финала", [4] = "Четвертьфинал", [2] = "Полуфинал", [1] = "Финал" })[math.floor(#order / 2)] or "Плей-офф"
	for i = 1, #order - 1, 2 do
		addMatch(save, tour, tour.startDay, order[i], order[i + 1], tour.bo, 1, firstLabel)
	end
	if T.isOnline(tour) then
		return
	end
	if save.userTeamId and Util.find(tour.teams, save.userTeamId) then
		local cost = T.travelCost(save, tour)
		save.teams[save.userTeamId].balance = save.teams[save.userTeamId].balance - cost
		Ledger.add(save, "travel", cost)
		tour.travelPaid = cost
	end
	-- перелёт: усталость
	for _, tid in ipairs(tour.teams) do
		local team = save.teams[tid]
		local travel = Config.TRAVEL[team.region][tour.region] or 0
		if travel > 0 then
			local pcId = team.staff.PerformanceCoach
			local pc = pcId and save.staff[pcId]
			local reduce = pc and (pc.skills.mental / 40) or 0
			for _, pid in ipairs(team.roster) do
				local p = save.players[pid]
				local res = p.personality.resilience or 10
				local loss = travel * (7 - res * 0.15) * (1 - reduce)
				p.energy = Util.clamp((p.energy or 80) - loss, 5, 100)
			end
			if tid == save.userTeamId then
				News.add(save, "Перелёт на " .. tour.name, "Команда прибыла в регион «" .. Config.REGION_BY_ID[tour.region].name .. "». Длительный перелёт снизил энергию игроков. Расходы: " .. Util.money(tour.travelPaid or 0) .. ".", { kind = "info" })
			end
		end
	end
end

---------------------------------------------------------------------
-- Розыгрыш матчей ИИ
---------------------------------------------------------------------
local function aiVeto(save, rng, teamA, teamB, bo)
	local scores = {}
	for _, mid in ipairs(Maps.IDS) do
		local sa = Gen.teamStrength(save, teamA, mid)
		local sb = Gen.teamStrength(save, teamB, mid)
		scores[#scores + 1] = { id = mid, diff = sa - sb + rng:normal(0, 1.5) }
	end
	table.sort(scores, function(a, b)
		return a.diff > b.diff
	end)
	if bo == 1 then
		-- поочерёдные баны: остаётся середина
		return { scores[4].id }
	end
	-- A берёт лучшую, B лучшую для себя, решающая — середина
	return { scores[2].id, scores[6].id, scores[4].id }
end
T.aiVeto = aiVeto

local function applyAiPlayerStats(save, rng, team, oppStrength, won, rounds)
	for i = 1, math.min(5, #team.roster) do
		local p = save.players[team.roster[i]]
		local score = Gen.abilityScore(p)
		local rating = 1 + (score * 5 - oppStrength) * 0.012 + (won and 0.08 or -0.08) + rng:normal(0, 0.18)
		rating = Util.clamp(rating, 0.3, 2.2)
		local k = math.floor(rounds * 0.68 * rating + 0.5)
		local d = math.floor(rounds * (0.72 - (rating - 1) * 0.3) + 0.5)
		p.stats.m = p.stats.m + 1
		p.stats.k = p.stats.k + k
		p.stats.d = p.stats.d + d
		p.stats.rs = p.stats.rs + rating
		if won then
			p.stats.w = (p.stats.w or 0) + 1
		end
		p.energy = Util.clamp((p.energy or 80) - 3, 5, 100)
	end
end

function T.recordResult(save, tour, m, winnerId, maps)
	m.done = true
	m.winner = winnerId
	m.maps = maps
	local wa, wb = 0, 0
	for _, mp in ipairs(maps) do
		if mp.sa > mp.sb then
			wa = wa + 1
		else
			wb = wb + 1
		end
	end
	m.score = wa .. "-" .. wb
	-- личные встречи
	for _, side in ipairs({ { m.a, m.b }, { m.b, m.a } }) do
		local team = save.teams[side[1]]
		team.h2h = team.h2h or {}
		local h = team.h2h[side[2]] or { w = 0, l = 0 }
		if side[1] == winnerId then
			h.w = h.w + 1
		else
			h.l = h.l + 1
		end
		team.h2h[side[2]] = h
	end
	-- очки рейтинга за матч
	local loserForPts = winnerId == m.a and m.b or m.a
	local winPts, lossPts = T.matchPoints(save, tour, winnerId, loserForPts)
	local wt, lt = save.teams[winnerId], save.teams[loserForPts]
	wt.results[#wt.results + 1] = { day = save.day, pts = winPts }
	lt.results[#lt.results + 1] = { day = save.day, pts = -lossPts }
	m.pts = { winPts, lossPts }
	-- статистика команд по картам
	for _, mp in ipairs(maps) do
		for _, side in ipairs({ { m.a, mp.sa > mp.sb }, { m.b, mp.sb > mp.sa } }) do
			local team = save.teams[side[1]]
			team.mapStats = team.mapStats or {}
			local st = team.mapStats[mp.map] or { w = 0, l = 0 }
			if side[2] then
				st.w = st.w + 1
			else
				st.l = st.l + 1
			end
			team.mapStats[mp.map] = st
		end
	end
	local loserId = winnerId == m.a and m.b or m.a
	if tour.kind == "league" and m.stage == "group" then
		local rw, rl = tour.table[winnerId], tour.table[loserId]
		local mp = maps[1]
		local rdiff = math.abs(mp.sa - mp.sb)
		rw.w = rw.w + 1
		rw.p = rw.p + 3
		rw.rd = rw.rd + rdiff
		rl.l = rl.l + 1
		rl.rd = rl.rd - rdiff
	end
	-- недавние матчи
	for _, side in ipairs({ { m.a, m.b, wa, wb }, { m.b, m.a, wb, wa } }) do
		local team = save.teams[side[1]]
		table.insert(team.recent, 1, {
			day = save.day,
			opp = side[2],
			res = (side[1] == winnerId) and "W" or "L",
			score = side[3] .. "-" .. side[4],
			tour = tour.short or tour.name,
		})
		while #team.recent > 10 do
			table.remove(team.recent)
		end
		-- настроение
		local mot = 1
		if side[1] == save.userTeamId and save.manager and save.manager.skills then
			mot = 1 + (save.manager.skills.motivation - 10) * 0.04
		end
		for _, pid in ipairs(team.roster) do
			local p = save.players[pid]
			local delta = (side[1] == winnerId) and 2.5 * mot or -2.5 / mot
			p.mood = Util.clamp((p.mood or 60) + delta, 5, 100)
		end
		team.fans = math.max(100, math.floor((team.fans or 500) * ((side[1] == winnerId) and 1.01 or 0.997)))
	end
end

local function playAiMatch(save, rng, tour, m)
	local ta, tb = save.teams[m.a], save.teams[m.b]
	local maps = aiVeto(save, rng, ta, tb, m.bo)
	local wa, wb = 0, 0
	local need = math.floor(m.bo / 2) + 1
	local results = {}
	for _, mid in ipairs(maps) do
		if wa >= need or wb >= need then
			break
		end
		local sa = Gen.teamStrength(save, ta, mid)
		local sb = Gen.teamStrength(save, tb, mid)
		local a, b = QuickSim.map(rng, sa, sb)
		results[#results + 1] = { map = mid, sa = a, sb = b }
		if a > b then
			wa = wa + 1
		else
			wb = wb + 1
		end
		local rounds = a + b
		applyAiPlayerStats(save, rng, ta, sb, a > b, rounds)
		applyAiPlayerStats(save, rng, tb, sa, b > a, rounds)
	end
	T.recordResult(save, tour, m, wa > wb and m.a or m.b, results)
end

---------------------------------------------------------------------
-- Прогресс турниров
---------------------------------------------------------------------
local function award(save, tour, teamId, place)
	tour.placements[teamId] = place
	local key = placeKey(place)
	local team = save.teams[teamId]
	local prize, pts
	if tour.kind == "league" then
		prize = Util.round(tour.prize * (PLACE_SHARE[key] or 0), 100)
		pts = math.floor((LEAGUE_PTS[key] or 15) * tour.ptsMul + 0.5)
	else
		prize = Util.round(tour.prize * (PLACE_SHARE[key] or 0), 100)
		pts = math.floor((CUP_PTS[key] or 20) * tour.ptsMul + 0.5)
	end
	team.balance = (team.balance or 0) + prize
	team.results[#team.results + 1] = { day = save.day, pts = pts, src = tour.name }
	if place == 1 and tour.kind ~= "qual" then
		team.trophies[#team.trophies + 1] = { day = save.day, name = tour.name }
		for i = 1, math.min(5, #team.roster) do
			local p = save.players[team.roster[i]]
			p.trophies = (p.trophies or 0) + 1
		end
	end
	if teamId == save.userTeamId then
		save.userResults = save.userResults or {}
		table.insert(save.userResults, 1, { day = save.day, tourId = tour.id, kind = tour.kind, tier = tour.tier, place = place, name = tour.name })
		while #save.userResults > 40 do
			table.remove(save.userResults)
		end
		Ledger.add(save, "prize", prize)
		if tour.kind == "qual" then
			if place <= 2 then
				News.add(save, "Квалификация пройдена!", "Ваша команда прошла квалификацию и сыграет в основном этапе турнира «" .. (save.tours[tour.qualOf] and save.tours[tour.qualOf].name or "") .. "».", { kind = "match", important = true })
			else
				News.add(save, "Квалификация не пройдена", "В этот раз пробиться в основной этап не удалось.", { kind = "match" })
			end
			return
		end
		save.manager.score = (save.manager.score or 0) + math.floor((pts + (place == 1 and math.floor(pts * 0.5) or 0)) * (save.manager.scoreMul or 1))
		if place == 1 then
			save.manager.trophies = (save.manager.trophies or 0) + 1
		end
		save.lastPrize = prize
		local txt = (place == 1) and ("ПОБЕДА! Ваша команда выиграла «" .. tour.name .. "»!") or ("Ваша команда заняла " .. place .. " место на турнире «" .. tour.name .. "».")
		News.add(save, place == 1 and ("Трофей: " .. tour.name) or ("Итоги: " .. tour.name), txt .. " Призовые: " .. Util.money(prize) .. ", очки рейтинга: +" .. pts .. ".", { kind = "match", important = place == 1 })
		save.events = save.events or {}
		save.events[#save.events + 1] = { type = "placement", tourId = tour.id, place = place, kind = tour.kind, tier = tour.tier, name = tour.name }
	end
end

local function leagueStandings(tour)
	local rows = {}
	for _, id in ipairs(tour.teams) do
		local r = tour.table[id]
		rows[#rows + 1] = { id = id, w = r.w, l = r.l, rd = r.rd, p = r.p }
	end
	table.sort(rows, function(a, b)
		if a.p ~= b.p then
			return a.p > b.p
		end
		return a.rd > b.rd
	end)
	return rows
end
T.leagueStandings = leagueStandings

local function stageDone(tour, stage)
	local any = false
	for _, m in ipairs(tour.matches) do
		if m.stage == stage then
			any = true
			if not m.done then
				return false
			end
		end
	end
	return any
end

local function stageMatches(tour, stage)
	local r = {}
	for _, m in ipairs(tour.matches) do
		if m.stage == stage then
			r[#r + 1] = m
		end
	end
	return r
end

function T.progress(save)
	for _, id in ipairs(save.tourOrder) do
		local tour = save.tours[id]
		if tour.status == "running" then
			if tour.kind == "league" then
				if tour.stage == 0 and stageDone(tour, "group") then
					local st = leagueStandings(tour)
					tour.stage = 1
					local sfDay = nextWeekday(tour.groupEnd + 1, 6)
					tour.endDay = sfDay + 7
					if #st >= 4 then
						addMatch(save, tour, sfDay, st[1].id, st[4].id, 3, "sf", "Полуфинал")
						addMatch(save, tour, sfDay, st[2].id, st[3].id, 3, "sf", "Полуфинал")
						for i = 5, #st do
							award(save, tour, st[i].id, i)
						end
					end
				elseif tour.stage == 1 and stageDone(tour, "sf") then
					tour.stage = 2
					local sfs = stageMatches(tour, "sf")
					for _, m in ipairs(sfs) do
						local loser = m.winner == m.a and m.b or m.a
						award(save, tour, loser, 3)
					end
					addMatch(save, tour, tour.endDay, sfs[1].winner, sfs[2].winner, 3, "final", "Финал")
				elseif tour.stage == 2 and stageDone(tour, "final") then
					local f = stageMatches(tour, "final")[1]
					award(save, tour, f.winner, 1)
					award(save, tour, f.winner == f.a and f.b or f.a, 2)
					tour.status = "finished"
					tour.winner = f.winner
					T.updateRanking(save)
				end
			else
				local st = tour.stage
				if stageDone(tour, st) then
					local ms = stageMatches(tour, st)
					local placeForLosers = ({ [8] = 9, [4] = 5, [2] = 3, [1] = 2 })[#ms] or 9
					for _, m in ipairs(ms) do
						local loser = m.winner == m.a and m.b or m.a
						award(save, tour, loser, placeForLosers)
					end
					if #ms == 1 then
						award(save, tour, ms[1].winner, 1)
						tour.status = "finished"
						tour.winner = ms[1].winner
						T.updateRanking(save)
					else
						tour.stage = st + 1
						local day = save.day + 1
						for i = 1, #ms - 1, 2 do
							local bo = tour.bo
							if #ms == 2 then
								bo = 3
							end
							local nextCount = #ms / 2
							local label = ({ [8] = "1/8 финала", [4] = "Четвертьфинал", [2] = "Полуфинал", [1] = "Финал" })[nextCount] or "Плей-офф"
							addMatch(save, tour, day, ms[i].winner, ms[i + 1].winner, bo, st + 1, label)
						end
					end
				end
			end
		end
	end
end

-- матч пользователя сегодня (если есть)
function T.userMatchToday(save)
	local uid = save.userTeamId
	for _, id in ipairs(save.tourOrder) do
		local tour = save.tours[id]
		if tour.status == "running" then
			for _, m in ipairs(tour.matches) do
				if not m.done and m.day <= save.day and (m.a == uid or m.b == uid) then
					return tour, m
				end
			end
		end
	end
	return nil
end

function T.nextUserMatch(save)
	local uid = save.userTeamId
	local best, bt = nil, nil
	for _, id in ipairs(save.tourOrder) do
		local tour = save.tours[id]
		if tour.status == "running" or tour.status == "upcoming" then
			for _, m in ipairs(tour.matches) do
				if not m.done and (m.a == uid or m.b == uid) and (not best or m.day < best.day) then
					best, bt = m, tour
				end
			end
			if not best and tour.status == "upcoming" and Util.find(tour.teams, uid) then
				best = { day = tour.startDay, a = uid, b = nil, bo = tour.bo }
				bt = tour
			end
		end
	end
	return bt, best
end

-- ежедневная обработка
function T.daily(save)
	local rng = rngOf(save)
	local day = save.day
	-- новые лиги в начале сезона
	local ss = Calendar.seasonStart(day)
	save.leagueSeasons = save.leagueSeasons or {}
	if not save.leagueSeasons[tostring(ss)] then
		save.leagueSeasons[tostring(ss)] = true
		storeRng(save, rng)
		T.createLeagues(save, ss)
		rng = rngOf(save)
	end
	-- кубки: каждые 21 день, объявление за 14 дней
	save.nextCupDay = save.nextCupDay or nextWeekday(10, 5)
	while save.nextCupDay - 16 <= day do
		storeRng(save, rng)
		T.createCups(save, save.nextCupDay)
		rng = rngOf(save)
		save.nextCupDay = save.nextCupDay + 21
	end
	-- статусы
	for _, id in ipairs(save.tourOrder) do
		local tour = save.tours[id]
		if tour.status == "invite" and day >= tour.deadline then
			storeRng(save, rng)
			finalizeParticipants(save, tour)
			rng = rngOf(save)
		end
		if tour.status == "upcoming" and day >= tour.startDay then
			if tour.kind == "league" then
				tour.status = "running"
			else
				startCup(save, tour)
			end
		end
	end
	-- матчи ИИ сегодня
	local uid = save.userTeamId
	for _, id in ipairs(save.tourOrder) do
		local tour = save.tours[id]
		if tour.status == "running" then
			for _, m in ipairs(tour.matches) do
				if not m.done and m.day <= day and m.a ~= uid and m.b ~= uid then
					playAiMatch(save, rng, tour, m)
				end
			end
		end
	end
	storeRng(save, rng)
	-- прогресс (если матч пользователя не ждёт)
	local ut = T.userMatchToday(save)
	if not ut then
		T.progress(save)
	end
	-- еженедельное обновление рейтинга
	if Calendar.toDate(day).wd == 1 then
		T.updateRanking(save)
	end
	-- чистка старых турниров (храним 30 последних завершённых)
	local finished = {}
	for _, id in ipairs(save.tourOrder) do
		if save.tours[id].status == "finished" then
			finished[#finished + 1] = id
		end
	end
	if #finished > 40 then
		for i = 1, #finished - 40 do
			local fid = finished[i]
			save.tours[fid] = nil
			Util.removeValue(save.tourOrder, fid)
		end
	end
end

-- случайный ИИ-противник: доступ к rng
function T.rng(save)
	return rngOf(save)
end
T.storeRng = storeRng

return T

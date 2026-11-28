-- LiveMatch: матч пользователя (вето, раунды в реальном времени, итог серии)
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Util = require(Shared.Util)
local Config = require(Shared.Config)
local Maps = require(Shared.Maps)
local Engine = require(Shared.MatchEngine)
local QuickSim = require(Shared.QuickSim)
local Calendar = require(Shared.Calendar)
local Gen = require(script.Parent.Gen)
local News = require(script.Parent.News)
local Tournaments = require(script.Parent.Tournaments)
local Career = require(script.Parent.Career)

local Live = {}

local VETO_BO1 = { "ban", "ban", "ban", "ban", "ban", "ban" }
local VETO_BO3 = { "ban", "ban", "pick", "pick", "ban", "ban" }

local function teamCtx(save, team, mapId)
	Gen.ensureMapTactics(save, team, mapId)
	local tac = team.tactics
	local mt = tac.maps[mapId]
	local lineup = Gen.lineup(save, team)
	local defOf, attOf = {}, {}
	for slotId, pid in pairs(mt.def) do
		defOf[pid] = slotId
	end
	for slotId, pid in pairs(mt.att) do
		attOf[pid] = slotId
	end
	local players = {}
	local igl, sniper, igl2, sniper2 = 1, 0, 0, 0
	for i = 1, 5 do
		local p = lineup[i]
		if p then
			players[i] = {
				id = p.id,
				nick = p.nick,
				skills = p.skills,
				defSlot = defOf[p.id] or Config.DEF_SLOTS[i].id,
				attSlot = attOf[p.id] or Config.ATT_SLOTS[i].id,
				posR = p.posR,
				fam = p.fam[mapId] or 50,
				mood = p.mood or 60,
				energy = p.energy or 80,
			}
			if p.id == tac.igl then
				igl = i
			end
			if p.id == tac.sniper then
				sniper = i
			end
			if p.id == tac.igl2 then
				igl2 = i
			end
			if p.id == tac.sniper2 then
				sniper2 = i
			end
		else
			-- замена (стенд-ин)
			local sk = {}
			for _, id in ipairs(Config.SKILLS) do
				sk[id] = 6
			end
			players[i] = {
				id = "standin" .. i,
				nick = "standin" .. i,
				skills = sk,
				defSlot = Config.DEF_SLOTS[i].id,
				attSlot = Config.ATT_SLOTS[i].id,
				posR = {},
				fam = 30,
				mood = 40,
				energy = 70,
			}
		end
	end
	local coach = team.staff.HeadCoach and save.staff[team.staff.HeadCoach]
	local analyst = team.staff.Analyst and save.staff[team.staff.Analyst]
	local cohesion = (team.cohesion or 50) + (coach and (coach.skills.tactical - 10) * 0.6 or 0) + (analyst and (analyst.skills.tactical - 10) * 0.4 or 0)
	if team.id == save.userTeamId and save.manager and save.manager.skills then
		cohesion = cohesion + (save.manager.skills.tactical - 10) * 0.5
	end
	return {
		id = team.id,
		name = team.name,
		short = team.short,
		players = players,
		tactics = {
			mentality = tac.mentality or "Balanced",
			defense = Util.copy(tac.defense or {}),
			attack = { pace = (tac.attack or {}).pace or "Balanced", forceBuy = (tac.attack or {}).forceBuy or "Sometimes", sitePref = mt.sitePref or "Balanced", spread = (tac.attack or {}).spread or "Balanced" },
			defSpots = mt.defSpots,
			attSpots = mt.attSpots,
			strats = mt.strats,
		},
		cohesion = cohesion,
		igl = igl,
		sniper = sniper,
		igl2 = igl2,
		sniper2 = sniper2,
	}
end

local function strengthDiff(save, a, b, mapId)
	return Gen.teamStrength(save, a, mapId) - Gen.teamStrength(save, b, mapId)
end

function Live.create(save)
	local tour, m = Tournaments.userMatchToday(save)
	if not tour then
		return nil
	end
	local uid = save.userTeamId
	local live = {
		tourId = tour.id,
		matchId = m.id,
		bo = m.bo,
		userIsA = m.a == uid,
		oppId = m.a == uid and m.b or m.a,
		available = Util.copy(Maps.IDS),
		vetoLog = {},
		vetoStep = 1,
		vetoSeq = m.bo == 1 and VETO_BO1 or VETO_BO3,
		maps = {},
		picks = {},
		results = {},
		mapIndex = 0,
		phase = "veto",
		seed = (save.rngState or 1) + save.day * 7,
	}
	return live
end

-- чей ход в вето: команда A на нечётных шагах
local function vetoTurnIsUser(live)
	local aTurn = (live.vetoStep % 2) == 1
	return aTurn == live.userIsA
end

local function applyVeto(live, mapId, byUser)
	local action = live.vetoSeq[live.vetoStep]
	Util.removeValue(live.available, mapId)
	live.vetoLog[#live.vetoLog + 1] = { map = mapId, action = action, user = byUser }
	if action == "pick" then
		live.maps[#live.maps + 1] = mapId
		live.picks[mapId] = byUser and "user" or "opp"
	end
	live.vetoStep = live.vetoStep + 1
	if live.vetoStep > #live.vetoSeq then
		-- решающая карта
		local decider = live.available[1]
		live.maps[#live.maps + 1] = decider
		live.picks[decider] = "decider"
		live.vetoLog[#live.vetoLog + 1] = { map = decider, action = "decider" }
		live.phase = "ready"
	end
end

local function aiVetoStep(save, live)
	local user = save.teams[save.userTeamId]
	local opp = save.teams[live.oppId]
	local action = live.vetoSeq[live.vetoStep]
	local best, bv = nil, nil
	for _, mid in ipairs(live.available) do
		local v = strengthDiff(save, opp, user, mid) + (((#mid * 7 + live.vetoStep) % 5) - 2) * 0.3
		if action == "ban" then
			v = -v
		end
		if not bv or v > bv then
			best, bv = mid, v
		end
	end
	applyVeto(live, best, false)
end

local function runAiVeto(save, live)
	while live.phase == "veto" and not vetoTurnIsUser(live) do
		aiVetoStep(save, live)
	end
end

function Live.vetoState(save, live)
	runAiVeto(save, live)
	local user = save.teams[save.userTeamId]
	local opp = save.teams[live.oppId]
	local mapsInfo = {}
	for _, mid in ipairs(Maps.IDS) do
		mapsInfo[#mapsInfo + 1] = {
			id = mid,
			name = Maps.name(mid),
			own = math.floor(Gen.teamStrength(save, user, mid) * 10) / 10,
			opp = math.floor(Gen.teamStrength(save, opp, mid) * 10) / 10,
			available = Util.find(live.available, mid) ~= nil,
		}
	end
	return {
		phase = live.phase,
		action = live.vetoSeq[live.vetoStep],
		userTurn = live.phase == "veto" and vetoTurnIsUser(live),
		log = live.vetoLog,
		maps = mapsInfo,
		selected = live.maps,
		bo = live.bo,
	}
end

function Live.veto(save, live, mapId)
	if live.phase ~= "veto" then
		return false, "Вето завершено"
	end
	if not vetoTurnIsUser(live) then
		runAiVeto(save, live)
	end
	if live.phase ~= "veto" then
		return false, "Вето завершено"
	end
	if not Util.find(live.available, mapId) then
		return false, "Карта недоступна"
	end
	applyVeto(live, mapId, true)
	runAiVeto(save, live)
	return true
end

function Live.autoVeto(save, live)
	while live.phase == "veto" do
		if vetoTurnIsUser(live) then
			-- за пользователя: зеркально ИИ
			local user = save.teams[save.userTeamId]
			local opp = save.teams[live.oppId]
			local action = live.vetoSeq[live.vetoStep]
			local best, bv = nil, nil
			for _, mid in ipairs(live.available) do
				local v = strengthDiff(save, user, opp, mid)
				if action == "ban" then
					v = -v
				end
				if not bv or v > bv then
					best, bv = mid, v
				end
			end
			applyVeto(live, best, true)
		else
			aiVetoStep(save, live)
		end
	end
end

---------------------------------------------------------------------
-- Карта
---------------------------------------------------------------------
local function scoreboard(live)
	local st = live.engine
	local out = { teams = {} }
	for ti = 1, 2 do
		local team = st.teams[ti]
		local rows = {}
		for pi, p in ipairs(team.players) do
			rows[pi] = {
				nick = p.nick,
				k = p.stats.k,
				d = p.stats.d,
				a = p.stats.a,
				adr = math.floor(p.stats.dmg / math.max(1, p.stats.rounds) + 0.5),
				money = p.money,
				weapon = p.weapon,
				armor = p.armor,
				rating = Engine.rating(p.stats),
				mood = math.floor(p.mood),
				fk = p.stats.fk,
				fd = p.stats.fd,
			}
		end
		out.teams[ti] = { side = team.side, timeouts = team.timeouts, players = rows, lossStreak = team.lossStreak }
	end
	out.score = { st.score[1], st.score[2] }
	out.round = st.round
	out.winProb = Live.winProb(live)
	out.pep = live.pep and not live.pep.used and live.pep.context or nil
	return out
end

---------------------------------------------------------------------
-- Вероятности
---------------------------------------------------------------------
local function moodAvg(team)
	local s = 0
	for _, p in ipairs(team.players) do
		s = s + p.mood
	end
	return s / #team.players
end

-- шанс пользователя выиграть текущую карту (с учётом счёта и настроения)
function Live.winProb(live)
	local st = live.engine
	if not st or not live.str then
		return 0.5
	end
	if st.finished then
		return st.winner == 1 and 1 or 0
	end
	local sA = live.str[1] + (moodAvg(st.teams[1]) - 60) * 0.04
	local sB = live.str[2] + (moodAvg(st.teams[2]) - 60) * 0.04
	local p = QuickSim.mapWinProb(sA, sB, st.score[1], st.score[2])
	return math.floor(Util.clamp(p, 0.01, 0.99) * 100 + 0.5) / 100
end

-- шансы на карте до старта (по силе состава)
function Live.mapProb(save, live, mapId)
	local user = save.teams[save.userTeamId]
	local opp = save.teams[live.oppId]
	return QuickSim.mapWinProb(Gen.teamStrength(save, user, mapId), Gen.teamStrength(save, opp, mapId), 0, 0)
end

-- шансы на серию: выбранные карты + средняя по оставшимся
function Live.seriesProb(save, live)
	local probs = {}
	local avg, n = 0, 0
	for _, mid in ipairs(live.available) do
		avg = avg + Live.mapProb(save, live, mid)
		n = n + 1
	end
	avg = n > 0 and avg / n or 0.5
	for i = 1, live.bo do
		local mid = live.maps[i]
		probs[i] = mid and Live.mapProb(save, live, mid) or avg
	end
	local ss = Live.seriesScore(live)
	local need = math.floor(live.bo / 2) + 1
	return math.floor(QuickSim.seriesWinProb(probs, need, ss[1], ss[2]) * 100 + 0.5) / 100
end

---------------------------------------------------------------------
-- Напутствие команде
---------------------------------------------------------------------
-- тон → насколько уместен в ситуации
local FIT = {
	support = { fav = 0, even = 1, under = 1, lead = 0, tied = 1, trail = 2 },
	calm = { fav = 0, even = 1, under = 1.5, lead = 1, tied = 1, trail = 0 },
	focus = { fav = 2, even = 1, under = 0, lead = 2, tied = 1, trail = 1 },
	demand = { fav = 1, even = 0.5, under = -1, lead = 0, tied = 0.5, trail = 1 },
	angry = { fav = -1, even = -1.5, under = -2, lead = -2, tied = -1, trail = 0 },
	relax = { fav = -2, even = 0, under = 2, lead = -1, tied = 0, trail = -1 },
}
local PEP_PRE = {
	{ id = "demand", text = "Жду от вас сильной игры сегодня — не подведите" },
	{ id = "focus", text = "Мы фавориты, но не расслабляйтесь — собрались и забрали победу" },
	{ id = "support", text = "Покажите себя и не опускайте руки, если отдадим пару раундов — будет плотно" },
	{ id = "calm", text = "Будет тяжело — просто сделайте всё, что можете" },
	{ id = "relax", text = "Никакого давления, от нас ничего не ждут. Играйте и получайте удовольствие" },
}
local PEP_LEAD = {
	{ id = "support", text = "Отличная работа, продолжаем в том же духе!" },
	{ id = "focus", text = "Не расслабляемся — карта ещё не выиграна" },
	{ id = "calm", text = "Всё идёт по плану, играем своё" },
	{ id = "demand", text = "Можем играть ещё лучше — дожимайте их" },
	{ id = "angry", text = "Хватит дарить раунды! Соберитесь, пока не поздно" },
}
local PEP_TRAIL = {
	{ id = "support", text = "Несмотря на счёт, мы играем неплохо — так держать!" },
	{ id = "calm", text = "Мы в порядке, счёт не отражает того, как мы играем" },
	{ id = "focus", text = "Мы были неважны, но всё развернём, если соберёмся" },
	{ id = "demand", text = "Я жду от нас гораздо большего, эту карту нельзя отдавать" },
	{ id = "angry", text = "Что я вижу?! Это ужасно, играйте в разы лучше!" },
}
local REACTION = {
	{ min = 1.3, id = "fired", text = "Воодушевлён", mood = 9 },
	{ min = 0.4, id = "focused", text = "Собран", mood = 4 },
	{ min = -0.5, id = "neutral", text = "Без изменений", mood = 0 },
	{ min = -1.4, id = "deflated", text = "Подавлен", mood = -5 },
	{ min = -99, id = "upset", text = "Расстроен", mood = -9 },
}

function Live.moodLabel(m)
	if m >= 78 then
		return "Отлично", "great"
	elseif m >= 62 then
		return "Хорошо", "good"
	elseif m >= 45 then
		return "Средне", "avg"
	elseif m >= 30 then
		return "Плохо", "bad"
	end
	return "Ужасно", "awful"
end

local function pepSituation(save, live)
	local st = live.engine
	if not st or st.round == 0 then
		local p = Live.winProb(live)
		return p >= 0.58 and "fav" or (p <= 0.42 and "under" or "even"), PEP_PRE
	end
	local d = st.score[1] - st.score[2]
	if d >= 2 then
		return "lead", PEP_LEAD
	elseif d <= -2 then
		return "trail", PEP_TRAIL
	end
	return "tied", d >= 0 and PEP_LEAD or PEP_TRAIL
end

function Live.pepOptions(save, live)
	local st = live.engine
	if not st then
		return nil
	end
	local sit, list = pepSituation(save, live)
	local SIT_NAME = { fav = "Вы фавориты", even = "Равный матч", under = "Вы андердоги", lead = "Вы ведёте", tied = "Счёт равный", trail = "Вы уступаете" }
	local players = {}
	for pi, p in ipairs(st.teams[1].players) do
		local lbl, key = Live.moodLabel(p.mood)
		players[pi] = { nick = p.nick, mood = math.floor(p.mood), moodLabel = lbl, moodKey = key, reaction = live.reactions and live.reactions[pi] or nil }
	end
	return {
		situation = SIT_NAME[sit],
		options = list,
		available = live.pep ~= nil and not live.pep.used,
		context = live.pep and live.pep.context or "pre",
		players = players,
	}
end

function Live.pepTalk(save, live, optId)
	local st = live.engine
	if not st or st.finished then
		return false, "Нет активной карты"
	end
	if not live.pep or live.pep.used then
		return false, "Сейчас нельзя обратиться к команде"
	end
	local sit, list = pepSituation(save, live)
	local opt
	for _, o in ipairs(list) do
		if o.id == optId then
			opt = o
		end
	end
	if not opt then
		return false, "Нет такого варианта"
	end
	live.pep.used = true
	local rng = Util.newRng(live.seed + st.round * 17 + live.mapIndex * 5)
	local mot = save.manager and save.manager.skills and (save.manager.skills.motivation - 10) * 0.08 or 0
	local fit = FIT[opt.id][sit] or 0
	live.reactions = {}
	for pi, ep in ipairs(st.teams[1].players) do
		local sp = save.players[ep.id]
		local pers = sp and sp.personality or {}
		local v = fit + mot + rng:normal(0, 0.7)
		local res = (pers.resilience or 10) - 10
		local amb = (pers.ambition or 10) - 10
		local tmp = (pers.temper or 10) - 10
		if opt.id == "demand" or opt.id == "angry" then
			v = v + res * 0.08 + amb * 0.04 - (tmp > 4 and 0.4 or 0)
		elseif opt.id == "relax" or opt.id == "calm" then
			v = v - amb * 0.05 + (tmp > 4 and 0.3 or 0)
		elseif opt.id == "support" then
			v = v - res * 0.03 + 0.1
		end
		local r
		for _, rr in ipairs(REACTION) do
			if v >= rr.min then
				r = rr
				break
			end
		end
		ep.mood = Util.clamp(ep.mood + r.mood, 5, 100)
		live.reactions[pi] = { id = r.id, text = r.text, delta = r.mood }
	end
	return true, Live.pepOptions(save, live)
end

---------------------------------------------------------------------
-- Данные экрана перед матчем
---------------------------------------------------------------------
local function avgFam(save, team, mapId)
	local s, n = 0, 0
	for _, p in ipairs(Gen.lineup(save, team)) do
		s = s + (p.fam[mapId] or 50)
		n = n + 1
	end
	return n > 0 and math.floor(s / n + 0.5) or 0
end

local function teamComp(save, team)
	local lineup = {}
	local rs, rn, en, mo = 0, 0, 0, 0
	local list = Gen.lineup(save, team)
	for _, p in ipairs(list) do
		local st = p.stats or {}
		local rating = (st.m or 0) > 0 and math.floor(st.rs / st.m * 100 + 0.5) / 100 or nil
		if rating then
			rs = rs + rating
			rn = rn + 1
		end
		en = en + (p.energy or 80)
		mo = mo + (p.mood or 60)
		lineup[#lineup + 1] = { id = p.id, nick = p.nick, country = p.country, stars = Gen.stars(p), rating = rating }
	end
	local n = math.max(1, #list)
	local recent = {}
	for i, r in ipairs(team.recent or {}) do
		if i > 5 then
			break
		end
		recent[#recent + 1] = r.res
	end
	return {
		rating = rn > 0 and math.floor(rs / rn * 100 + 0.5) / 100 or nil,
		cohesion = math.floor(team.cohesion or 50),
		energy = math.floor(en / n),
		mood = math.floor(mo / n),
		recent = recent,
		lineup = lineup,
		rank = team.rank,
		points = team.points or 0,
	}
end

function Live.preData(save, live)
	local tour = save.tours[live.tourId]
	local m
	for _, mm in ipairs(tour.matches) do
		if mm.id == live.matchId then
			m = mm
		end
	end
	local uid = save.userTeamId
	local user = save.teams[uid]
	local opp = save.teams[live.oppId]
	-- прогноз рейтинга
	local winU, lossU = Tournaments.matchPoints(save, tour, uid, live.oppId)
	local winO, lossO = Tournaments.matchPoints(save, tour, live.oppId, uid)
	local function fc(tid, delta)
		local r, p = Tournaments.forecast(save, tid, delta)
		return { delta = delta, rank = r, points = p }
	end
	-- знания о сопернике (аналитик)
	local analyst = (user.staff.Analyst and save.staff[user.staff.Analyst]) or (user.staff.HeadCoach and save.staff[user.staff.HeadCoach])
	local skill = analyst and analyst.skills.tactical or 5
	local width = Util.clamp(math.floor(32 - skill * 1.5), 0, 30)
	local board = {}
	for _, mid in ipairs(Maps.IDS) do
		local us = (user.mapStats or {})[mid] or { w = 0, l = 0 }
		local os = (opp.mapStats or {})[mid] or { w = 0, l = 0 }
		local oc = avgFam(save, opp, mid)
		local h = 0
		for i = 1, #mid do
			h = h + string.byte(mid, i)
		end
		local lo = Util.clamp(oc - (h % (width + 1)), 0, 100)
		board[#board + 1] = {
			id = mid,
			name = Maps.name(mid),
			own = { w = us.w, l = us.l, comfort = avgFam(save, user, mid) },
			opp = { w = os.w, l = os.l, lo = lo, hi = Util.clamp(lo + width, 0, 100) },
			prob = math.floor(Live.mapProb(save, live, mid) * 100 + 0.5),
		}
	end
	return {
		tourInfo = {
			name = tour.name,
			stage = m and m.label or "",
			prize = tour.prize,
			teams = #tour.teams,
			online = Tournaments.isOnline(tour),
			dates = Calendar.formatShort(tour.startDay) .. " – " .. Calendar.formatShort(tour.endDay or tour.startDay),
		},
		comp = { teamComp(save, user), teamComp(save, opp) },
		winProb = Live.seriesProb(save, live),
		h2h = (user.h2h or {})[live.oppId] or { w = 0, l = 0 },
		forecast = {
			user = { win = fc(uid, winU), loss = fc(uid, -lossO) },
			opp = { win = fc(live.oppId, winO), loss = fc(live.oppId, -lossU) },
		},
		board = board,
	}
end

function Live.startMap(save, live)
	if live.phase == "veto" then
		Live.autoVeto(save, live)
	end
	if live.engine and not live.engine.finished then
		return Live.mapInfo(save, live)
	end
	if live.phase == "done" then
		return nil
	end
	if live.mapIndex == 0 then
		live.preProb = Live.seriesProb(save, live)
	end
	live.mapIndex = live.mapIndex + 1
	local mapId = live.maps[live.mapIndex]
	if not mapId then
		return nil
	end
	local user = save.teams[save.userTeamId]
	local opp = save.teams[live.oppId]
	local rng = Util.newRng(live.seed + live.mapIndex * 31)
	local userSide = rng:chance(0.5) and "CT" or "T"
	if live.picks[mapId] == "opp" then
		-- пользователь выбирает сторону на карте соперника: берём ту, где сильнее (КТ)
		userSide = "CT"
	elseif live.picks[mapId] == "user" then
		userSide = rng:chance(0.5) and "T" or "CT"
	end
	local a = teamCtx(save, user, mapId)
	a.startSide = userSide
	local b = teamCtx(save, opp, mapId)
	b.startSide = userSide == "CT" and "T" or "CT"
	live.engine = Engine.newMatch({ mapId = mapId, seed = live.seed + live.mapIndex * 1013, teams = { a, b } })
	live.phase = "map"
	live.oppLossRun = 0
	live.str = { Gen.teamStrength(save, user, mapId), Gen.teamStrength(save, opp, mapId) }
	live.pep = { context = "pre", used = false }
	live.reactions = nil
	return Live.mapInfo(save, live)
end

function Live.mapInfo(save, live)
	local st = live.engine
	local user = save.teams[save.userTeamId]
	local opp = save.teams[live.oppId]
	local players = {}
	for ti = 1, 2 do
		players[ti] = {}
		for pi, p in ipairs(st.teams[ti].players) do
			players[ti][pi] = { nick = p.nick, id = p.id, role = st.teams[ti].side == "T" and p.attSlot or p.defSlot }
		end
	end
	return {
		mapId = st.mapId,
		mapName = Maps.name(st.mapId),
		mapIndex = live.mapIndex,
		bo = live.bo,
		seriesScore = Live.seriesScore(live),
		teams = {
			{ name = user.name, short = user.short, color = user.color },
			{ name = opp.name, short = opp.short, color = opp.color },
		},
		players = players,
		board = scoreboard(live),
		finished = st.finished,
	}
end

-- Обзор карты: статистика команд, таблица, ход карты
function Live.overview(save, live)
	local st = live.engine
	if not st then
		return nil
	end
	local tour = save.tours[live.tourId]
	local m
	for _, mm in ipairs(tour.matches) do
		if mm.id == live.matchId then
			m = mm
		end
	end
	local user = save.teams[save.userTeamId]
	local opp = save.teams[live.oppId]
	local teams = {}
	for ti = 1, 2 do
		local rows = {}
		local rsum = 0
		for pi, p in ipairs(st.teams[ti].players) do
			local r = Engine.rating(p.stats)
			rsum = rsum + r
			local lbl, key = Live.moodLabel(p.mood)
			rows[pi] = {
				nick = p.nick,
				k = p.stats.k,
				a = p.stats.a,
				d = p.stats.d,
				adr = math.floor(p.stats.dmg / math.max(1, p.stats.rounds) + 0.5),
				rating = st.round > 0 and r or 0,
				moodLabel = lbl,
				moodKey = key,
			}
		end
		local ts = st.teamStats[ti]
		teams[ti] = {
			rating = st.round > 0 and math.floor(rsum / 5 * 100 + 0.5) / 100 or 0,
			fk = ts.fk,
			clutches = ts.clutches,
			saves = ts.saves,
			fullBuys = ts.fullBuys,
			players = rows,
		}
	end
	local tl = {}
	for _, h in ipairs(st.history) do
		tl[#tl + 1] = { w = h.winner, reason = h.reason }
	end
	local half = st.round < Config.ROUNDS_HALF and "Первая половина" or (st.round < 24 and "Вторая половина" or "Овертайм")
	local series = {}
	for i, mid in ipairs(live.maps) do
		local r = live.results[i]
		series[#series + 1] = { name = Maps.name(mid), comfort = avgFam(save, user, mid), oppComfort = avgFam(save, opp, mid), user = r and r.user or nil, opp = r and r.opp or nil, current = i == live.mapIndex }
	end
	local online = Tournaments.isOnline(tour)
	return {
		tour = { name = tour.name, stage = m and m.label or "", prize = tour.prize, teams = #tour.teams, online = online, dates = Calendar.formatShort(tour.startDay) .. " – " .. Calendar.formatShort(tour.endDay or tour.startDay) },
		viewers = math.floor(((user.fans or 500) + (opp.fans or 500)) / 30 * (online and 1 or 3)) + st.round * 9,
		mapName = Maps.name(st.mapId),
		mapIndex = live.mapIndex,
		half = half,
		score = { st.score[1], st.score[2] },
		winProb = Live.winProb(live),
		names = { user.name, opp.name },
		refs = { { id = user.id, name = user.name, short = user.short, color = user.color, emblem = user.emblem, rank = user.rank }, { id = opp.id, name = opp.name, short = opp.short, color = opp.color, emblem = opp.emblem, rank = opp.rank } },
		teams = teams,
		timeline = tl,
		series = series,
	}
end

function Live.seriesScore(live)
	local u, o = 0, 0
	for _, r in ipairs(live.results) do
		if r.user > r.opp then
			u = u + 1
		else
			o = o + 1
		end
	end
	return { u, o }
end

local function aiCalls(live)
	-- соперник: тайм-аут при серии поражений
	local st = live.engine
	local opp = st.teams[2]
	if opp.winStreak == 0 and st.teams[1].winStreak >= 3 and opp.timeouts > 0 and (st.round % 3 == 0) then
		Engine.takeTimeout(st, 2)
		return true
	end
	return false
end

local function finishMapIfNeeded(save, live)
	local st = live.engine
	if st.finished and not live.mapRecorded then
		live.mapRecorded = true
		local tl = {}
		for _, h in ipairs(st.history) do
			tl[#tl + 1] = (h.winner == 1 and "u" or "o") .. string.sub(h.reason or "e", 1, 1)
		end
		local km = {}
		for i = 1, 10 do
			km[i] = Util.copy(st.km[i])
		end
		live.results[#live.results + 1] = {
			map = st.mapId,
			user = st.score[1],
			opp = st.score[2],
			stats = Engine.playerStats(st),
			km = km,
			ts = Util.deepCopy(st.teamStats),
			tl = table.concat(tl),
		}
		local ss = Live.seriesScore(live)
		local need = math.floor(live.bo / 2) + 1
		if ss[1] >= need or ss[2] >= need then
			live.phase = "done"
		else
			live.phase = "between"
		end
	end
end

function Live.playRound(save, live, calls)
	local st = live.engine
	if not st or st.finished then
		return nil, "Карта завершена"
	end
	live.mapRecorded = false
	local oppTimeout = aiCalls(live)
	local userCall = {
		t = calls and calls.t or "auto",
		ct = calls and calls.ct or "auto",
		buy = calls and calls.buy or "auto",
	}
	local res = Engine.playRound(st, { userCall, { t = "auto", ct = "auto", buy = "auto" } }, true)
	-- настроение по ходу карты
	for ti = 1, 2 do
		for _, p in ipairs(st.teams[ti].players) do
			p.mood = Util.clamp(p.mood + (res.winner == ti and 0.7 or -0.7), 5, 100)
		end
	end
	if st.round == Config.ROUNDS_HALF and not st.finished then
		live.pep = { context = "half", used = false }
		live.reactions = nil
	elseif live.pep and live.pep.context == "pre" then
		live.pep.used = true
	end
	res.board = scoreboard(live)
	res.oppTimeout = oppTimeout
	finishMapIfNeeded(save, live)
	res.phase = live.phase
	res.seriesScore = Live.seriesScore(live)
	return res
end

function Live.timeout(save, live)
	local st = live.engine
	if not st or st.finished then
		return false, "Нет активной карты"
	end
	local ok = Engine.takeTimeout(st, 1)
	if not ok then
		return false, "Тайм-ауты закончились"
	end
	live.pep = { context = "timeout", used = false }
	live.reactions = nil
	return true, st.teams[1].timeouts
end

function Live.simMap(save, live)
	local st = live.engine
	if not st then
		return nil
	end
	live.mapRecorded = false
	Engine.simulateRest(st)
	finishMapIfNeeded(save, live)
	return { board = scoreboard(live), phase = live.phase, seriesScore = Live.seriesScore(live), score = { st.score[1], st.score[2] } }
end

-- Отчёт о матче (сохраняется, последние 6) и статья в почту
local function headline(winName, loseName, prob, close, upset)
	if upset then
		return "Сенсация: " .. winName .. " обыгрывает " .. loseName
	elseif close then
		return winName .. " побеждает " .. loseName .. " в упорной борьбе"
	elseif prob >= 0.6 then
		return winName .. " уверенно разбирается с " .. loseName
	end
	return winName .. " берёт верх над " .. loseName
end

function Live.buildReport(save, live, tour, m, info)
	local user = save.teams[save.userTeamId]
	local opp = save.teams[live.oppId]
	save.reportSeq = (save.reportSeq or 0) + 1
	local maps = {}
	local closest, closestDiff = nil, 99
	for _, r in ipairs(live.results) do
		local players = {}
		for ti = 1, 2 do
			players[ti] = {}
			for pi, ps in ipairs(r.stats[ti]) do
				players[ti][pi] = { id = ps.id, nick = ps.nick, k = ps.k, a = ps.a, d = ps.d, adr = ps.adr, fk = ps.fk, fd = ps.fd, r = ps.rating, n = ps.rounds }
			end
		end
		-- матрица убийств 5×5: игроки пользователя по строкам
		local ku, ko = {}, {}
		for i = 1, 5 do
			ku[i], ko[i] = {}, {}
			for j = 1, 5 do
				ku[i][j] = r.km and r.km[i][5 + j] or 0
				ko[i][j] = r.km and r.km[5 + j][i] or 0
			end
		end
		maps[#maps + 1] = { map = r.map, s = { r.user, r.opp }, p = players, ts = r.ts or { {}, {} }, ku = ku, ko = ko, tl = r.tl or "" }
		local diff = math.abs(r.user - r.opp)
		if diff < closestDiff then
			closest, closestDiff = r, diff
		end
	end
	local ss = Live.seriesScore(live)
	local winName = info.userWon and user.name or opp.name
	local loseName = info.userWon and opp.name or user.name
	local winProb = info.userWon and info.preProb or (1 - info.preProb)
	local close = closestDiff <= 3 or (live.bo > 1 and math.abs(ss[1] - ss[2]) == 1)
	local upset = winProb < 0.38
	local title = headline(winName, loseName, winProb, close, upset)
	local expect
	if winProb >= 0.62 then
		expect = winName .. " считались фаворитами и оправдали ожидания."
	elseif winProb <= 0.38 then
		expect = "Мало кто ставил на " .. winName .. ", но команда опровергла прогнозы."
	else
		expect = "Перед игрой команды считались примерно равными."
	end
	local body = "В матче «" .. (m.label or "") .. "» турнира " .. tour.name .. " " .. winName .. " одолели " .. loseName .. " со счётом " .. math.max(ss[1], ss[2]) .. ":" .. math.min(ss[1], ss[2]) .. ". " .. expect
	if closest and #live.results > 1 then
		body = body .. " Самой упорной вышла карта " .. Maps.name(closest.map) .. " (" .. closest.user .. "–" .. closest.opp .. ")."
	end
	if info.mvp then
		body = body .. " " .. info.mvp.nick .. " провёл выдающийся матч с рейтингом " .. string.format("%.2f", info.mvpR) .. "."
	end
	local report = {
		id = "r" .. save.reportSeq,
		day = save.day,
		tourId = tour.id,
		tour = tour.name,
		label = m.label or "",
		bo = live.bo,
		oppId = live.oppId,
		won = info.userWon,
		score = { ss[1], ss[2] },
		maps = maps,
		before = info.before,
		after = info.after,
		delta = info.delta,
		preProb = info.preProb,
		mvp = info.mvp and info.mvp.id or nil,
		title = title,
		text = body,
	}
	save.matchReports = save.matchReports or {}
	table.insert(save.matchReports, 1, report)
	while #save.matchReports > 6 do
		table.remove(save.matchReports)
	end
	local author = (user.staff.Analyst and save.staff[user.staff.Analyst]) or (user.staff.HeadCoach and save.staff[user.staff.HeadCoach])
	News.add(save, "Статья после матча: " .. opp.name, "Привет! Переслал статью о нашем матче против " .. opp.name .. ".", { kind = "match", sender = author and author.nick or "Пресс-служба", attach = { type = "article", reportId = report.id } })
	return report
end

-- Итог серии и запись результата
function Live.finalize(save, live)
	if live.finalized then
		return live.summary
	end
	-- доиграть всё, если пользователь вышел
	local guard = 0
	while live.phase ~= "done" and guard < 6 do
		guard = guard + 1
		if live.phase == "veto" then
			Live.autoVeto(save, live)
		end
		if live.phase == "ready" or live.phase == "between" then
			Live.startMap(save, live)
		end
		if live.phase == "map" then
			Live.simMap(save, live)
		end
	end
	live.finalized = true
	local tour = save.tours[live.tourId]
	local m
	for _, mm in ipairs(tour.matches) do
		if mm.id == live.matchId then
			m = mm
		end
	end
	local uid = save.userTeamId
	local maps = {}
	for _, r in ipairs(live.results) do
		if live.userIsA then
			maps[#maps + 1] = { map = r.map, sa = r.user, sb = r.opp }
		else
			maps[#maps + 1] = { map = r.map, sa = r.opp, sb = r.user }
		end
	end
	local ss = Live.seriesScore(live)
	local userWon = ss[1] > ss[2]
	local winnerId = userWon and uid or live.oppId
	-- статистика игроков
	local mvp, mvpR = nil, -1
	for _, r in ipairs(live.results) do
		for ti = 1, 2 do
			for _, ps in ipairs(r.stats[ti]) do
				local p = save.players[ps.id]
				if p then
					p.stats.m = p.stats.m + 1
					p.stats.k = p.stats.k + ps.k
					p.stats.d = p.stats.d + ps.d
					p.stats.rs = p.stats.rs + ps.rating
					if (ti == 1 and userWon) or (ti == 2 and not userWon) then
						p.stats.w = (p.stats.w or 0) + 1
					end
					p.energy = Util.clamp((p.energy or 80) - 6, 3, 100)
					p.fam[r.map] = Util.clamp((p.fam[r.map] or 50) + 1.2, 0, 100)
					if ps.rating > mvpR then
						mvp, mvpR = p, ps.rating
					end
				end
			end
		end
	end
	if mvp then
		mvp.stats.mvp = (mvp.stats.mvp or 0) + 1
	end
	local user = save.teams[uid]
	local oppT = save.teams[live.oppId]
	local before = { user.rank or 0, user.points or 0, oppT.rank or 0, oppT.points or 0 }
	local preProb = live.preProb or 0.5
	Tournaments.recordResult(save, tour, m, winnerId, maps)
	local wp, lp = (m.pts or { 0, 0 })[1], (m.pts or { 0, 0 })[2]
	local dU, dO = userWon and wp or -lp, userWon and -lp or wp
	local rU, pU = Tournaments.forecast(save, uid, dU)
	local rO, pO = Tournaments.forecast(save, live.oppId, dO)
	if userWon then
		save.manager.score = (save.manager.score or 0) + 2
	end
	local opp = save.teams[live.oppId]
	local scoreText = ss[1] .. ":" .. ss[2]
	local mapsText = {}
	for _, r in ipairs(live.results) do
		mapsText[#mapsText + 1] = Maps.name(r.map) .. " " .. r.user .. "-" .. r.opp
	end
	News.add(save, (userWon and "Победа" or "Поражение") .. " против " .. opp.name .. " (" .. scoreText .. ")", tour.name .. ", " .. (m.label or "") .. ". " .. table.concat(mapsText, ", ") .. (mvp and (". MVP: " .. mvp.nick .. " (" .. string.format("%.2f", mvpR) .. ")") or "") .. ".", { kind = "match" })
	Career.afterUserMatch(save)
	-- отчёт о матче и статья
	local report = Live.buildReport(save, live, tour, m, {
		userWon = userWon,
		before = before,
		after = { rU, pU, rO, pO },
		delta = { dU, dO },
		preProb = preProb,
		mvp = mvp,
		mvpR = mvpR,
	})
	live.summary = {
		won = userWon,
		score = ss,
		maps = live.results,
		opp = opp.name,
		tour = tour.name,
		mvp = mvp and mvp.nick or nil,
		reportId = report and report.id or nil,
	}
	return live.summary
end

return Live

-- LiveMatch: матч пользователя (вето, раунды в реальном времени, итог серии)
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Util = require(Shared.Util)
local Config = require(Shared.Config)
local Maps = require(Shared.Maps)
local Engine = require(Shared.MatchEngine)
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
			}
		end
		out.teams[ti] = { side = team.side, timeouts = team.timeouts, players = rows, lossStreak = team.lossStreak }
	end
	out.score = { st.score[1], st.score[2] }
	out.round = st.round
	return out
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
		live.results[#live.results + 1] = {
			map = st.mapId,
			user = st.score[1],
			opp = st.score[2],
			stats = Engine.playerStats(st),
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
	Tournaments.recordResult(save, tour, m, winnerId, maps)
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
	live.summary = {
		won = userWon,
		score = ss,
		maps = live.results,
		opp = opp.name,
		tour = tour.name,
		mvp = mvp and mvp.nick or nil,
	}
	return live.summary
end

return Live

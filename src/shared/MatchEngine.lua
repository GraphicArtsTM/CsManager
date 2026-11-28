-- MatchEngine: тактический движок матча (раунд за раундом, вид сверху)
local Util = require(script.Parent.Util)
local Config = require(script.Parent.Config)
local Maps = require(script.Parent.Maps)

local Engine = {}

local DT = 0.5
local W = Config.WEAPONS
local E = Config.ECON

local FREQ_P = { Never = 0.05, Sometimes = 0.35, Often = 0.7 }

---------------------------------------------------------------------
-- Создание матча (одной карты)
---------------------------------------------------------------------
-- setup = { mapId, seed, teams = { teamSetup, teamSetup } }
-- teamSetup = { id, name, short, startSide = "T"/"CT", players = { pctx x5 }, tactics, cohesion, igl, sniper }
-- pctx = { id, nick, skills, defSlot, attSlot, posR = {Anchor=3,...}, fam = 0..100, mood, energy }
function Engine.newMatch(setup)
	local state = {
		mapId = setup.mapId,
		rng = Util.newRng(setup.seed or 12345),
		round = 0,
		score = { 0, 0 },
		teams = {},
		history = {},
		finished = false,
		winner = nil,
		otBlock = 0,
		halfScore = nil,
		km = {},
		teamStats = {},
	}
	-- матрица убийств: km[убийца][жертва] по слотам 1..10
	for i = 1, 10 do
		local row = {}
		for j = 1, 10 do
			row[j] = 0
		end
		state.km[i] = row
	end
	for ti = 1, 2 do
		state.teamStats[ti] = { fullBuys = 0, saves = 0, clutches = 0, fk = 0 }
	end
	for ti = 1, 2 do
		local ts = setup.teams[ti]
		local team = {
			id = ts.id,
			name = ts.name,
			short = ts.short,
			side = ts.startSide or (ti == 1 and "CT" or "T"),
			players = {},
			tactics = ts.tactics or Engine.defaultTactics(),
			cohesion = ts.cohesion or 50,
			igl = ts.igl or 1,
			sniper = ts.sniper or 0,
			igl2 = ts.igl2 or 0,
			sniper2 = ts.sniper2 or 0,
			lossStreak = 0,
			winStreak = 0,
			timeouts = Config.TIMEOUTS,
			boostRounds = 0,
			siteFails = { A = 0, B = 0 },
			tSites = { A = 0, B = 0 },
		}
		for pi = 1, 5 do
			local pc = ts.players[pi]
			team.players[pi] = {
				id = pc.id,
				nick = pc.nick,
				skills = pc.skills,
				defSlot = pc.defSlot,
				attSlot = pc.attSlot,
				posR = pc.posR or {},
				fam = pc.fam or 50,
				mood = pc.mood or 60,
				energy = pc.energy or 80,
				money = E.startMoney,
				weapon = "pistol",
				armor = 0,
				util = 0,
				kit = false,
				stats = { k = 0, d = 0, a = 0, dmg = 0, fk = 0, fd = 0, clutch = 0, mk = 0, rounds = 0, kast = 0 },
			}
		end
		state.teams[ti] = team
	end
	return state
end

function Engine.defaultTactics()
	return {
		mentality = "Balanced",
		defense = { pushing = "Sometimes", stack = "Sometimes", forceBuy = "Sometimes" },
		attack = { pace = "Balanced", forceBuy = "Sometimes", sitePref = "Balanced" },
	}
end

---------------------------------------------------------------------
-- Экономика
---------------------------------------------------------------------
local function lossBonus(streak)
	if streak <= 0 then
		return E.lossBase
	end
	return math.min(E.lossBase + E.lossStep * (streak - 1), E.lossMax)
end

local function resetEquipment(team, money)
	for _, p in ipairs(team.players) do
		p.money = money
		p.weapon = "pistol"
		p.armor = 0
		p.util = 0
		p.kit = false
	end
end

local function isPistolRound(state)
	return state.round == 1 or state.round == Config.ROUNDS_HALF + 1
end

local function rifleFor(side)
	return side == "T" and "rifleT" or "rifleCT"
end

local function hasPrimary(p)
	return p.weapon == "rifleT" or p.weapon == "rifleCT" or p.weapon == "sniper"
end

local function matchPointFor(state)
	local s1, s2 = state.score[1], state.score[2]
	if state.round <= 24 then
		return s1 == 12 or s2 == 12
	end
	local base = 12 + 3 * state.otBlock
	return s1 == base + 3 or s2 == base + 3
end

local function decideBuyType(state, team, call)
	if isPistolRound(state) and state.round <= 24 then
		return "pistol"
	end
	if call == "eco" or call == "force" or call == "full" then
		return call
	end
	local side = team.side
	local need = (side == "T" and W.rifleT.cost or W.rifleCT.cost) + E.helmet + E.utility
	local total, armed = 0, 0
	for _, p in ipairs(team.players) do
		total = total + p.money
		if hasPrimary(p) then
			armed = armed + 1
		end
	end
	local avg = total / 5
	local canFull = 0
	for _, p in ipairs(team.players) do
		if hasPrimary(p) or p.money >= need - 300 then
			canFull = canFull + 1
		end
	end
	if canFull >= 4 or (total >= need * 5 * 0.95) then
		return "full"
	end
	local nextAvg = avg + lossBonus(team.lossStreak + 1)
	local forceP = FREQ_P[(side == "T" and team.tactics.attack.forceBuy or team.tactics.defense.forceBuy)] or 0.35
	if matchPointFor(state) then
		return "force"
	end
	if nextAvg >= need and armed < 3 then
		if state.rng:chance(forceP * 0.35) then
			return "force"
		end
		return "eco"
	end
	if state.rng:chance(forceP) then
		return "force"
	end
	return "eco"
end

local function buyFor(p, side, kind, isSniper, kitsTaken)
	local rifle = rifleFor(side)
	if kind == "pistol" then
		if p.money >= E.armor then
			p.money = p.money - E.armor
			p.armor = 1
		end
		return
	end
	if kind == "eco" then
		return
	end
	-- основное оружие
	if not hasPrimary(p) then
		if kind == "full" and isSniper and p.money >= W.sniper.cost + E.armor then
			p.weapon = "sniper"
			p.money = p.money - W.sniper.cost
		elseif p.money >= W[rifle].cost + E.armor then
			p.weapon = rifle
			p.money = p.money - W[rifle].cost
		elseif kind == "force" then
			if p.money >= W[rifle].cost then
				p.weapon = rifle
				p.money = p.money - W[rifle].cost
			elseif p.money >= W.smg.cost + E.armor then
				p.weapon = "smg"
				p.money = p.money - W.smg.cost
			elseif p.money >= W.deagle.cost + E.armor then
				p.weapon = "deagle"
				p.money = p.money - W.deagle.cost
			elseif p.money >= W.deagle.cost then
				p.weapon = "deagle"
				p.money = p.money - W.deagle.cost
			end
		elseif p.money >= W.smg.cost + E.armor then
			p.weapon = "smg"
			p.money = p.money - W.smg.cost
		end
	end
	-- броня
	if p.armor < 2 and p.money >= E.helmet then
		p.money = p.money - E.helmet
		p.armor = 2
	elseif p.armor < 1 and p.money >= E.armor then
		p.money = p.money - E.armor
		p.armor = 1
	end
	if p.util == 0 and p.money >= E.utility then
		p.money = p.money - E.utility
		p.util = 1
	end
	if side == "CT" and not p.kit and kitsTaken < 3 and p.money >= E.kit then
		p.money = p.money - E.kit
		p.kit = true
	end
end

local function buyPhase(state, team, call)
	local kind = decideBuyType(state, team, call)
	local kits = 0
	for _, p in ipairs(team.players) do
		if p.kit then
			kits = kits + 1
		end
	end
	for pi, p in ipairs(team.players) do
		local isSniper = pi == team.sniper
		-- второй снайпер берёт винтовку, если основной не может
		if not isSniper and pi == team.sniper2 then
			local main = team.players[team.sniper]
			isSniper = (not main) or (main.weapon ~= "sniper" and main.money < W.sniper.cost + E.armor)
		end
		buyFor(p, team.side, kind, isSniper, kits)
		if p.kit then
			kits = kits + 1
		end
	end
	-- дропы: богатые покупают винтовку бедным
	if kind == "full" or kind == "force" then
		local rifle = rifleFor(team.side)
		for _, poor in ipairs(team.players) do
			if not hasPrimary(poor) then
				local richest = nil
				for _, r in ipairs(team.players) do
					if r ~= poor and r.money >= W[rifle].cost and (not richest or r.money > richest.money) then
						richest = r
					end
				end
				if richest then
					richest.money = richest.money - W[rifle].cost
					poor.weapon = rifle
					if poor.armor == 0 and poor.money >= E.armor then
						poor.money = poor.money - E.armor
						poor.armor = 1
					end
				end
			end
		end
	end
	team.buyType = kind
	return kind
end

---------------------------------------------------------------------
-- Вспомогательные функции симуляции
---------------------------------------------------------------------
local function aimScore(sk)
	return sk.aim * 0.22 + sk.crosshair * 0.24 + sk.reactions * 0.22 + sk.spray * 0.17 + sk.flicks * 0.15
end

local function jitterPoint(rng, node, margin)
	margin = margin or 1.8
	local hw = math.max(0, node.w / 2 - margin)
	local hh = math.max(0, node.h / 2 - margin)
	-- точка только на полу (в области могут стоять ящики и колонны)
	for _ = 1, 6 do
		local x, y = node.x + rng:range(-hw, hw), node.y + rng:range(-hh, hh)
		if not node.map or Maps.onFloor(node.map, x, y) then
			return x, y
		end
	end
	return node.x, node.y
end

-- задать маршрут к узлу (с финальной точкой)
local function setDest(rs, u, nodeId, fx, fy)
	local m = rs.map
	local wps = {}
	local startNode
	-- ищем следующий узел на текущем маршруте
	if u.wps then
		for i = u.wpi, #u.wps do
			local w = u.wps[i]
			wps[#wps + 1] = w
			if w.node then
				startNode = w.node
				break
			end
		end
	end
	if not startNode then
		wps = {}
		startNode = u.atNode
		local n = m.nodes[startNode]
		if Util.dist(u.x, u.y, n.x, n.y) > 0.5 then
			wps[#wps + 1] = { x = n.x, y = n.y, node = startNode }
		end
	end
	local path = Maps.path(m, startNode, nodeId)
	local poly = Maps.polyline(m, path)
	-- polyline[1] = startNode; точки узлов совпадают с path
	local pi = 1
	for i = 2, #poly do
		local pt = poly[i]
		local node = nil
		local cand = m.nodes[path[pi + 1]]
		if cand and cand.x == pt[1] and cand.y == pt[2] then
			node = cand.id
			pi = pi + 1
		end
		wps[#wps + 1] = { x = pt[1], y = pt[2], node = node }
	end
	if fx then
		wps[#wps + 1] = { x = fx, y = fy }
	end
	u.wps = wps
	u.wpi = 1
	u.destNode = nodeId
end

local function goTo(rs, u, nodeId, jitter)
	local n = rs.map.nodes[nodeId]
	if jitter == false then
		setDest(rs, u, nodeId)
	else
		local x, y = jitterPoint(rs.rng, n)
		setDest(rs, u, nodeId, x, y)
	end
end

local function goToPoint(rs, u, x, y)
	local n = Maps.nearestNode(rs.map, x, y)
	setDest(rs, u, n.id, x, y)
end

local function stop(u)
	u.wps = nil
	u.wpi = 1
end

local function isMoving(u)
	return u.wps ~= nil and u.wpi <= #u.wps
end

local function moveUnit(u, dt)
	if not isMoving(u) then
		return
	end
	local budget = u.speed * dt
	while budget > 0 and u.wpi <= #u.wps do
		local w = u.wps[u.wpi]
		local d = Util.dist(u.x, u.y, w.x, w.y)
		if d <= budget then
			u.x, u.y = w.x, w.y
			budget = budget - d
			if w.node then
				u.atNode = w.node
			end
			u.wpi = u.wpi + 1
		else
			local t = budget / d
			u.x = u.x + (w.x - u.x) * t
			u.y = u.y + (w.y - u.y) * t
			budget = 0
		end
	end
end

local function speedFor(u)
	local base = 4.1
	if u.weapon == "sniper" then
		base = 3.5
	elseif u.weapon == "pistol" or u.weapon == "deagle" or u.weapon == "smg" then
		base = 4.4
	end
	return base + (u.skills.movement - 10) * 0.02
end

local function aliveList(rs, side)
	local r = {}
	for _, u in ipairs(rs.units) do
		if u.alive and u.side == side then
			r[#r + 1] = u
		end
	end
	return r
end

local function addEvent(rs, ev)
	ev.t = rs.t
	rs.events[#rs.events + 1] = ev
end

local function call(rs, u, text)
	addEvent(rs, { type = "call", slot = u.slot, text = text })
end

---------------------------------------------------------------------
-- Планы
---------------------------------------------------------------------
local function chooseTPlan(rs, team, callId)
	local rng = rs.rng
	local tac = team.tactics
	local igl = team.players[team.igl] or team.players[1]
	local sense = igl.skills.gamesense
	local site, style
	if callId == "execA" then
		site, style = "A", "exec"
	elseif callId == "execB" then
		site, style = "B", "exec"
	elseif callId == "rushA" then
		site, style = "A", "rush"
	elseif callId == "rushB" then
		site, style = "B", "rush"
	elseif callId == "fakeA" then
		site, style = "B", "fake"
	elseif callId == "fakeB" then
		site, style = "A", "fake"
	elseif callId == "slow" then
		style = "slow"
	end
	-- пользовательские стратегии на карте (с весами)
	local strats = tac.strats and tac.strats.t
	if callId == "auto" and strats and #strats > 0 and rng:chance(0.75) then
		local w = {}
		for i, st in ipairs(strats) do
			w[i] = st.weight or 1
		end
		local st = rng:weighted(strats, w)
		site, style = st.site, st.style
		if style == "fake" then
			site = st.site
		end
	end
	if not site then
		local wa = tac.attack.sitePref == "A" and 0.68 or (tac.attack.sitePref == "B" and 0.32 or 0.5)
		-- адаптация: умный IGL избегает плентов, где проигрывали
		local adapt = 0.05 + sense * 0.006
		wa = wa - team.siteFails.A * adapt + team.siteFails.B * adapt
		wa = Util.clamp(wa, 0.12, 0.88)
		site = rng:chance(wa) and "A" or "B"
	end
	if not style then
		local rushP = 0.07
		if tac.attack.pace == "Fast" then
			rushP = rushP + 0.12
		end
		if tac.mentality == "Aggressive" then
			rushP = rushP + 0.08
		elseif tac.mentality == "Defensive" then
			rushP = rushP - 0.04
		end
		if team.buyType == "eco" then
			rushP = rushP + 0.3
		end
		local fakeP = 0.04 + sense * 0.006
		local slowP = tac.attack.pace == "Slow" and 0.3 or 0.08
		local r = rng:float()
		if r < rushP then
			style = "rush"
		elseif r < rushP + fakeP then
			style = "fake"
		elseif r < rushP + fakeP + slowP then
			style = "slow"
		else
			style = "exec"
		end
	end
	local execAt
	if style == "rush" then
		execAt = 0
	elseif style == "slow" then
		execAt = rng:range(55, 72)
	else
		local base = tac.attack.pace == "Fast" and 22 or (tac.attack.pace == "Slow" and 48 or 34)
		execAt = base + rng:range(-6, 8)
	end
	return { site = site, style = style, execAt = execAt, viaMid = tac.attack.sitePref == "Mid", spread = tac.attack.spread or "Balanced" }
end

local T_TEXT = {
	exec = "Выходим на %s",
	rush = "Раш %s! Все вместе!",
	fake = "Финт, заходим на %s",
	slow = "Играем медленно, ищем информацию",
}

local function chooseCTPlan(rs, team, callId, oppTeam)
	local rng = rs.rng
	local tac = team.tactics
	local plan = { stack = nil, push = false, retake = false }
	if callId == "stackA" then
		plan.stack = "A"
	elseif callId == "stackB" then
		plan.stack = "B"
	elseif callId == "push" then
		plan.push = true
	elseif callId == "retake" then
		plan.retake = true
	end
	local cts = tac.strats and tac.strats.ct
	if callId == "auto" and cts and #cts > 0 and rng:chance(0.75) then
		local w = {}
		for i, st in ipairs(cts) do
			w[i] = st.weight or 1
		end
		local st = rng:weighted(cts, w)
		if st.setup == "stackA" then
			plan.stack = "A"
		elseif st.setup == "stackB" then
			plan.stack = "B"
		elseif st.setup == "push" then
			plan.push = true
		elseif st.setup == "retake" then
			plan.retake = true
		end
		return plan
	end
	if callId ~= "auto" and callId ~= nil then
		return plan
	else
		local stackP = FREQ_P[tac.defense.stack] or 0.35
		local pushP = FREQ_P[tac.defense.pushing] or 0.35
		if tac.mentality == "Aggressive" then
			pushP = pushP + 0.1
		end
		if rng:chance(stackP * 0.6) then
			-- стак туда, куда чаще ходит соперник
			local a, b = oppTeam.tSites.A, oppTeam.tSites.B
			if a + b >= 3 then
				plan.stack = (a >= b) and "A" or "B"
			else
				plan.stack = rng:chance(0.5) and "A" or "B"
			end
		end
		if rng:chance(pushP * 0.7) then
			plan.push = true
		end
		if team.buyType == "eco" and rng:chance(0.3) then
			plan.retake = true
		end
	end
	return plan
end

---------------------------------------------------------------------
-- Расчёт дуэли
---------------------------------------------------------------------
local function rangeMod(weapon, d)
	local w = W[weapon]
	local m = 0
	if d > w.range then
		m = m - (d - w.range) * 0.22
	end
	if weapon == "sniper" and d > 22 then
		m = m + 1.4
	elseif weapon == "sniper" and d < 10 then
		m = m - 1.2
	end
	if (weapon == "smg" or weapon == "pistol" or weapon == "deagle") and d < 10 then
		m = m + 0.8
	end
	return m
end

local function duelScore(rs, u, enemy, d, crossfire)
	local sk = u.skills
	local w = W[u.weapon]
	local base = aimScore(sk) * 0.62 + sk[w.class] * 0.38
	local s = base * w.power
	-- позиция и карта
	s = s + ((u.posFit or 3) - 3) * 0.6
	s = s + (u.fam - 50) / 30
	s = s + (u.mood - 50) / 45 + (u.energy - 65) / 40
	s = s + u.teamMod
	if u.side == "T" then
		s = s + (rs.map.tBias or 0) -- поправка баланса карты
	end
	s = s + (sk.gamesense - 10) * 0.08
	if u.isIgl then
		s = s - 0.5
	end
	-- удержание угла
	local moving = isMoving(u)
	local enemyMoving = isMoving(enemy)
	if not moving and enemyMoving then
		s = s + 1.7
	end
	if moving then
		s = s + (sk.aggression - 10) * 0.07
	else
		s = s + (10 - sk.aggression) * 0.04
	end
	if u.planting or u.defusing then
		s = s - 3
	end
	if u.hp < 40 then
		s = s - 2
	elseif u.hp < 75 then
		s = s - 0.7
	end
	local ew = enemy.weapon
	if u.armor == 0 and (ew ~= "pistol") then
		s = s - 1.3
	elseif u.armor == 1 then
		s = s - 0.4
	end
	if u.util > 0 and u.executing then
		s = s + 1.0
	end
	-- клатч
	local mates = 0
	for _, o in ipairs(rs.units) do
		if o.alive and o.side == u.side and o ~= u then
			mates = mates + 1
		end
	end
	if mates == 0 then
		s = s + (sk.composure - 10) * 0.2
	end
	s = s + rangeMod(u.weapon, d)
	if crossfire then
		s = s - 1.8
	end
	local sd = math.max(0.9, 2.7 - sk.consistency * 0.08)
	s = s + rs.rng:normal(0, sd)
	return s
end

---------------------------------------------------------------------
-- Розыгрыш раунда
---------------------------------------------------------------------
local function buildUnits(rs, state)
	local m = rs.map
	rs.units = {}
	local slot = 0
	for ti = 1, 2 do
		local team = state.teams[ti]
		local cohesionMod = (team.cohesion - 50) / 30
		local igl = team.players[team.igl] or team.players[1]
		local iglMod = (igl.skills.leadership + igl.skills.gamesense - 20) / 14
		local igl2 = team.players[team.igl2]
		if igl2 and igl2 ~= igl then
			iglMod = iglMod + math.max(0, igl2.skills.leadership - 10) / 40
		end
		local streakMod = math.min(team.winStreak, 4) * 0.18
		local boost = team.boostRounds > 0 and 0.8 or 0
		local mentality = team.tactics.mentality == "Aggressive" and 0.15 or 0
		for pi, p in ipairs(team.players) do
			slot = slot + 1
			local spawn = team.side == "T" and m.nodes.TS or m.nodes.CTS
			local x, y = jitterPoint(rs.rng, spawn, 2)
			local posType
			if team.side == "T" then
				for _, s in ipairs(Config.ATT_SLOTS) do
					if s.id == p.attSlot then
						posType = s.pos
					end
				end
			else
				for _, s in ipairs(Config.DEF_SLOTS) do
					if s.id == p.defSlot then
						posType = s.pos
					end
				end
			end
			local u = {
				slot = slot,
				team = ti,
				pi = pi,
				side = team.side,
				p = p,
				nick = p.nick,
				skills = p.skills,
				weapon = p.weapon,
				armor = p.armor,
				util = p.util,
				kit = p.kit,
				hp = 100,
				alive = true,
				x = x,
				y = y,
				atNode = spawn.id,
				fam = p.fam,
				mood = p.mood,
				energy = p.energy,
				posFit = posType and p.posR[posType] or 3,
				teamMod = cohesionMod + iglMod + streakMod + boost + mentality,
				isIgl = (pi == team.igl),
				kills = 0,
				dmgBy = {},
				role = team.side == "T" and p.attSlot or p.defSlot,
			}
			u.speed = speedFor(u)
			rs.units[slot] = u
		end
	end
end

local function unitsOf(rs, ti)
	local r = {}
	for _, u in ipairs(rs.units) do
		if u.team == ti then
			r[#r + 1] = u
		end
	end
	return r
end

local function setupT(rs, team, ti, plan)
	local m = rs.map
	local site = plan.site
	local other = site == "A" and "B" or "A"
	local appSite = site .. "App"
	local appOther = other .. "App"
	local carrier = nil
	for _, u in ipairs(unitsOf(rs, ti)) do
		local role = u.role
		u.task = { role = role }
		if plan.style == "rush" then
			goTo(rs, u, appSite, false)
			u.task.phase = "exec"
			u.executing = true
			if role == "Lurker" and rs.rng:chance(0.5) then
				goTo(rs, u, "MidT")
			end
		elseif plan.style == "fake" then
			if role == "Entry2" or role == "Lurker" then
				goTo(rs, u, appOther)
				u.task.fake = true
			elseif role == "Closer" then
				goTo(rs, u, "MidT")
			else
				goTo(rs, u, appSite)
			end
			u.task.phase = "setup"
		elseif plan.style == "slow" then
			if role == "Entry1" then
				goTo(rs, u, appSite)
			elseif role == "Entry2" then
				goTo(rs, u, appOther)
			elseif role == "Lurker" then
				goTo(rs, u, appOther)
			elseif role == "Closer" then
				goTo(rs, u, "MidT")
			else
				goTo(rs, u, rs.rng:chance(0.5) and "MidT" or appSite)
			end
			u.task.phase = "setup"
		else
			local dest = appSite
			if role == "Lurker" then
				dest = plan.spread == "Grouped" and appSite or appOther
			elseif role == "Closer" then
				dest = plan.spread == "Spread" and appOther or "MidT"
			elseif plan.viaMid and (role == "Entry2" or role == "Support") then
				dest = "MidT"
			end
			goTo(rs, u, dest)
			u.task.phase = "setup"
		end
		-- пользовательская точка ожидания для роли
		local spots = team.tactics.attSpots
		if plan.style ~= "rush" and spots and spots[role] and m.nodes[spots[role]] then
			goTo(rs, u, spots[role])
		end
		if role == "Support" then
			carrier = u
		end
		if plan.style ~= "rush" then
			u.speed = u.speed * 0.85
		end
	end
	if not carrier then
		carrier = unitsOf(rs, ti)[1]
	end
	rs.bomb = { carrier = carrier, planted = false, x = carrier.x, y = carrier.y }
	rs.tPlan = plan
end

local function setupCT(rs, team, ti, plan)
	local m = rs.map
	local def = m.def
	for _, u in ipairs(unitsOf(rs, ti)) do
		local slotId = u.role or "Mid"
		local custom = team.tactics.defSpots and team.tactics.defSpots[slotId]
		local spot = (custom and m.nodes[custom] and custom) or def[slotId] or "MidCT"
		u.task = { role = slotId, home = spot }
		if plan.stack then
			local s = plan.stack
			if (slotId == "Mid") or (s == "A" and slotId == "BRotator") or (s == "B" and slotId == "ARotator") then
				spot = s
				u.task.home = s
			end
		end
		if plan.retake then
			if slotId == "AAnchor" or slotId == "ARotator" then
				spot = m.nodes.ACon and "ACon" or "CTS"
			elseif slotId == "BAnchor" or slotId == "BRotator" then
				spot = m.nodes.BCon and "BCon" or "CTS"
			end
			u.task.home = spot
		end
		if plan.push and (slotId == "Mid" or slotId == "ARotator" or slotId == "BRotator") then
			local pushSpot = slotId == "Mid" and "MidT" or (slotId == "ARotator" and "AApp" or "BApp")
			if rs.rng:chance(slotId == "Mid" and 0.8 or 0.45) then
				u.task.push = pushSpot
				u.task.pushUntil = rs.rng:range(14, 22)
				goTo(rs, u, pushSpot)
			else
				goTo(rs, u, spot)
			end
		else
			goTo(rs, u, spot)
		end
	end
	rs.ctPlan = plan
end

local function nearestAlive(rs, side, x, y, filter)
	local best, bd = nil, math.huge
	for _, u in ipairs(rs.units) do
		if u.alive and u.side == side and (not filter or filter(u)) then
			local d = Util.dist(u.x, u.y, x, y)
			if d < bd then
				best, bd = u, d
			end
		end
	end
	return best, bd
end

local function siteNode(rs, site)
	return rs.map.nodes[site]
end

-- ИИ стороны атаки
local function thinkT(rs)
	local plan = rs.tPlan
	local site = plan.site
	local t = rs.t
	local bomb = rs.bomb
	for _, u in ipairs(aliveList(rs, "T")) do
		local task = u.task
		if bomb.planted then
			if task.phase ~= "post" then
				task.phase = "post"
				u.executing = false
				local n = siteNode(rs, bomb.site)
				local x, y = jitterPoint(rs.rng, n, 1.2)
				goToPoint(rs, u, x, y)
			end
		elseif rs.tSave then
			if task.phase ~= "save" then
				task.phase = "save"
				goTo(rs, u, "TS")
			end
		else
			if task.phase == "setup" and t >= plan.execAt + (task.role == "Support" and 2 or 0) + (task.role == "Entry2" and 1 or 0) then
				if task.role == "Lurker" and plan.style ~= "fake" then
					task.phase = "lurk"
					task.lurkAt = plan.execAt + rs.rng:range(4, 10)
				else
					task.phase = "exec"
					u.executing = true
					u.speed = speedFor(u)
					-- дым на подходе к пленту (для просмотра; на дуэли влияет через util)
					if u.util > 0 and not rs.smoked then
						rs.smoked = true
						local sn = siteNode(rs, site)
						local con = rs.map.nodes[site .. "Con"] or rs.map.nodes.CTS
						local mid = rs.map.nodes.MidCT
						addEvent(rs, { type = "smoke", x = Util.round(sn.x + (con.x - sn.x) * 0.45, 0.1), y = Util.round(sn.y + (con.y - sn.y) * 0.45, 0.1) })
						addEvent(rs, { type = "smoke", x = Util.round(sn.x + (mid.x - sn.x) * 0.4, 0.1), y = Util.round(sn.y + (mid.y - sn.y) * 0.4, 0.1) })
					end
					if bomb.carrier == u then
						goToPoint(rs, u, siteNode(rs, site).x, siteNode(rs, site).y)
					else
						goTo(rs, u, site)
					end
				end
			elseif task.phase == "lurk" and t >= task.lurkAt then
				task.phase = "exec"
				u.speed = speedFor(u)
				goTo(rs, u, site)
			elseif task.phase == "exec" and not isMoving(u) and bomb.carrier == u then
				-- на плент
				local n = siteNode(rs, site)
				if Util.dist(u.x, u.y, n.x, n.y) > 3 then
					goToPoint(rs, u, n.x, n.y)
				end
			elseif task.phase == "exec" and plan.style == "rush" and not isMoving(u) and u.atNode == site .. "App" then
				if bomb.carrier == u then
					goToPoint(rs, u, siteNode(rs, site).x, siteNode(rs, site).y)
				else
					goTo(rs, u, site)
				end
			end
			-- подобрать бомбу
			if not bomb.carrier and not bomb.planted and rs.bombPicker == u and not task.picking then
				task.picking = true
				goToPoint(rs, u, bomb.x, bomb.y)
			end
		end
		-- поздний раунд: идти на плент, если время уходит
		if not bomb.planted and not rs.tSave and t > Config.ROUND_TIME - 30 and task.phase ~= "exec" and task.phase ~= "save" then
			task.phase = "exec"
			u.speed = speedFor(u)
			goTo(rs, u, site)
		end
	end
	-- решение о сейве
	if not bomb.planted and not rs.tSave then
		local ta, ca = #aliveList(rs, "T"), #aliveList(rs, "CT")
		if ta > 0 and ((ta == 1 and ca >= 3) or (ta == 2 and ca >= 5)) and t > 45 and rs.rng:chance(0.04) then
			rs.tSave = true
			call(rs, aliveList(rs, "T")[1], "Сейвимся!")
		end
	end
end

-- ИИ стороны защиты
local function thinkCT(rs)
	local t = rs.t
	local bomb = rs.bomb
	local cts = aliveList(rs, "CT")
	for _, u in ipairs(cts) do
		local task = u.task
		if bomb.planted then
			if task.phase ~= "retake" and task.phase ~= "save" then
				-- оценка шансов на ретейк
				local n = siteNode(rs, bomb.site)
				local _, len = Maps.path(rs.map, u.atNode, bomb.site)
				local travel = (len or 60) / u.speed
				local defuseTime = u.kit and Config.DEFUSE_KIT or Config.DEFUSE_NOKIT
				local left = Config.BOMB_TIME - (t - bomb.plantedAt)
				local ta = #aliveList(rs, "T")
				if travel + defuseTime > left + 2 or (#cts == 1 and ta >= 3 and u.weapon ~= "pistol") then
					task.phase = "save"
					goTo(rs, u, "CTS")
					call(rs, u, "Не успеваю, сейв")
				else
					task.phase = "retake"
					u.executing = true
					goTo(rs, u, bomb.site)
				end
			end
		else
			if task.push and t >= task.pushUntil and task.phase ~= "rotate" then
				task.push = nil
				goTo(rs, u, task.home)
			end
			if rs.alert and task.phase ~= "rotate" and task.phase ~= "hold" then
				local zone = rs.alert.zone
				local role = task.role
				local delay = 3.5 - (u.skills.gamesense + u.skills.decisions) * 0.07
				local mySite = role == "AAnchor" and "A" or (role == "BAnchor" and "B" or nil)
				if t >= rs.alert.t + delay then
					if mySite == zone then
						task.phase = "hold"
					elseif mySite and mySite ~= zone then
						-- якорь другого плента остаётся, если соперник не показал 3+
						if rs.alert.count >= 3 then
							task.phase = "rotate"
							goTo(rs, u, zone)
						else
							task.phase = "hold"
						end
					else
						task.phase = "rotate"
						goTo(rs, u, zone)
					end
				end
			end
		end
	end
end

-- информация о противнике для КТ
local function updateInfo(rs)
	if rs.bomb.planted then
		return
	end
	local counts = { A = 0, B = 0 }
	for _, tU in ipairs(aliveList(rs, "T")) do
		local z = Maps.zoneAt(rs.map, tU.x, tU.y)
		if not z then
			if tU.atNode == "AApp" then
				z = "A"
			elseif tU.atNode == "BApp" then
				z = "B"
			end
		end
		if z then
			for _, c in ipairs(aliveList(rs, "CT")) do
				if Util.dist(c.x, c.y, tU.x, tU.y) < 45 and Maps.lineOfSight(rs.map, c.x, c.y, tU.x, tU.y) then
					counts[z] = counts[z] + 1
					break
				end
			end
		end
	end
	for _, z in ipairs({ "A", "B" }) do
		if counts[z] >= 2 and (not rs.alert or rs.alert.zone ~= z or counts[z] > rs.alert.count) then
			if not rs.alert or rs.alert.zone ~= z then
				local spotter = nearestAlive(rs, "CT", rs.map.nodes[z].x, rs.map.nodes[z].y)
				if spotter then
					call(rs, spotter, "Вижу " .. counts[z] .. " на " .. z .. "!")
				end
				-- сбросить состояния ротации
				for _, c in ipairs(aliveList(rs, "CT")) do
					if c.task.phase == "rotate" or c.task.phase == "hold" then
						c.task.phase = nil
					end
				end
			end
			rs.alert = { zone = z, t = rs.t, count = counts[z] }
		end
	end
end

local function killUnit(rs, killer, victim, state)
	victim.alive = false
	victim.hp = 0
	local hs = rs.rng:chance(0.22 + killer.skills.crosshair * 0.017)
	addEvent(rs, { type = "kill", killer = killer.slot, victim = victim.slot, weapon = killer.weapon, hs = hs, khp = killer.hp })
	killer.kills = killer.kills + 1
	killer.p.stats.k = killer.p.stats.k + 1
	victim.p.stats.d = victim.p.stats.d + 1
	if state and state.km and state.km[killer.slot] then
		state.km[killer.slot][victim.slot] = state.km[killer.slot][victim.slot] + 1
	end
	killer.p.money = math.min(E.maxMoney, killer.p.money + W[killer.weapon].reward)
	if not rs.firstKill then
		rs.firstKill = true
		killer.p.stats.fk = killer.p.stats.fk + 1
		victim.p.stats.fd = victim.p.stats.fd + 1
		if state and state.teamStats then
			state.teamStats[killer.team].fk = state.teamStats[killer.team].fk + 1
		end
		rs.firstKillTeam = killer.team
	end
	rs.kastSet[killer.slot] = true
	-- ассисты
	for slot, dmg in pairs(victim.dmgBy) do
		if slot ~= killer.slot and dmg >= 40 then
			local a = rs.units[slot]
			a.p.stats.a = a.p.stats.a + 1
			rs.kastSet[slot] = true
		end
	end
	-- размен: союзник жертвы рядом убил убийцу — отметим trade для KAST
	victim.deathT = rs.t
	victim.killedBy = killer.slot
	for _, o in ipairs(rs.units) do
		if not o.alive and o.killedBy == victim.slot and o.deathT and rs.t - o.deathT <= 4 then
			rs.kastSet[o.slot] = true
		end
	end
	-- бомба
	if rs.bomb.carrier == victim then
		rs.bomb.carrier = nil
		rs.bomb.x, rs.bomb.y = victim.x, victim.y
		addEvent(rs, { type = "drop", x = Util.round(victim.x, 0.1), y = Util.round(victim.y, 0.1) })
		rs.bombPicker = nearestAlive(rs, "T", victim.x, victim.y)
	end
	if victim.planting then
		victim.planting = nil
	end
	if victim.defusing then
		victim.defusing = nil
	end
end

local function resolveFights(rs, state)
	local ts = aliveList(rs, "T")
	local cts = aliveList(rs, "CT")
	local pairsList = {}
	for _, a in ipairs(ts) do
		for _, b in ipairs(cts) do
			local d = Util.dist(a.x, a.y, b.x, b.y)
			local maxR = math.max(W[a.weapon].range, W[b.weapon].range) + 6
			if d <= maxR and Maps.lineOfSight(rs.map, a.x, a.y, b.x, b.y) then
				pairsList[#pairsList + 1] = { a, b, d }
			end
		end
	end
	if #pairsList == 0 then
		return
	end
	rs.rng:shuffle(pairsList)
	local engaged = {}
	for _, pr in ipairs(pairsList) do
		local a, b, d = pr[1], pr[2], pr[3]
		if a.alive and b.alive then
			local both = isMoving(a) or isMoving(b)
			local pEng = both and 0.85 or 0.45
			if rs.rng:chance(pEng) then
				local sa = duelScore(rs, a, b, d, engaged[a.slot])
				local sb = duelScore(rs, b, a, d, engaged[b.slot])
				engaged[a.slot] = true
				engaged[b.slot] = true
				local pa = Util.logistic((sa - sb) / 3)
				local winner, loser, pw
				if rs.rng:chance(pa) then
					winner, loser, pw = a, b, pa
				else
					winner, loser, pw = b, a, 1 - pa
				end
				-- урон
				local dmgToLoser = loser.hp
				winner.p.stats.dmg = winner.p.stats.dmg + dmgToLoser
				loser.dmgBy[winner.slot] = (loser.dmgBy[winner.slot] or 0) + dmgToLoser
				local back = 0
				if rs.rng:chance(0.55) then
					back = math.floor(rs.rng:range(10, 95) * (1.15 - pw))
				end
				if back > 0 then
					back = math.min(back, winner.hp)
					winner.hp = winner.hp - back
					loser.p.stats.dmg = loser.p.stats.dmg + back
					winner.dmgBy[loser.slot] = (winner.dmgBy[loser.slot] or 0) + back
				end
				killUnit(rs, winner, loser, state)
				if winner.hp <= 0 then
					killUnit(rs, loser, winner, state)
				end
				-- прерывание движения у проигравшей стороны: союзники рядом останавливаются удерживать
			end
		end
	end
end

local function updateBomb(rs)
	local bomb = rs.bomb
	local t = rs.t
	if bomb.planted then
		-- дефьюз
		for _, u in ipairs(aliveList(rs, "CT")) do
			if u.defusing then
				if t >= u.defusing then
					rs.defused = true
					addEvent(rs, { type = "defuse", slot = u.slot })
					return
				end
			elseif Util.dist(u.x, u.y, bomb.x, bomb.y) < 3.5 then
				local seen = false
				for _, tU in ipairs(aliveList(rs, "T")) do
					if Util.dist(tU.x, tU.y, u.x, u.y) < 40 and Maps.lineOfSight(rs.map, tU.x, tU.y, u.x, u.y) then
						seen = true
					end
				end
				local left = Config.BOMB_TIME - (t - bomb.plantedAt)
				local need = u.kit and Config.DEFUSE_KIT or Config.DEFUSE_NOKIT
				if not seen or left < need + 1.5 then
					u.defusing = t + need
					stop(u)
					addEvent(rs, { type = "defusing", slot = u.slot, kit = u.kit })
				end
			end
		end
		-- ретейкеры: ближайший подходит к бомбе
		local def = nearestAlive(rs, "CT", bomb.x, bomb.y, function(c)
			return c.task.phase == "retake"
		end)
		if def and not def.defusing and not def.headingBomb and Util.dist(def.x, def.y, bomb.x, bomb.y) < 22 then
			def.headingBomb = true
			goToPoint(rs, def, bomb.x, bomb.y)
		end
		return
	end
	-- подбор
	if not bomb.carrier then
		for _, u in ipairs(aliveList(rs, "T")) do
			if Util.dist(u.x, u.y, bomb.x, bomb.y) < 2.5 then
				bomb.carrier = u
				u.task.picking = nil
				addEvent(rs, { type = "pickup", slot = u.slot })
				rs.bombPicker = nil
				local s = rs.tPlan.site
				goToPoint(rs, u, siteNode(rs, s).x, siteNode(rs, s).y)
				break
			end
		end
		if not bomb.carrier and (not rs.bombPicker or not rs.bombPicker.alive) then
			rs.bombPicker = nearestAlive(rs, "T", bomb.x, bomb.y)
			if rs.bombPicker then
				rs.bombPicker.task.picking = nil
			end
		end
		return
	end
	local c = bomb.carrier
	bomb.x, bomb.y = c.x, c.y
	if c.planting then
		if t >= c.planting then
			c.planting = nil
			bomb.planted = true
			bomb.plantedAt = t
			bomb.site = Maps.zoneAt(rs.map, c.x, c.y) or rs.tPlan.site
			bomb.carrier = nil
			addEvent(rs, { type = "plant", slot = c.slot, site = bomb.site, x = Util.round(c.x, 0.1), y = Util.round(c.y, 0.1) })
			call(rs, c, "Бомба на " .. bomb.site .. "!")
		end
		return
	end
	local zone = Maps.zoneAt(rs.map, c.x, c.y)
	local n = rs.map.nodes[zone or "TS"]
	if zone and Util.dist(c.x, c.y, n.x, n.y) < math.max(n.w, n.h) / 2 and (not isMoving(c) or Util.dist(c.x, c.y, n.x, n.y) < 4) then
		c.planting = t + Config.PLANT_TIME
		stop(c)
		addEvent(rs, { type = "planting", slot = c.slot })
	end
end

local function checkEnd(rs)
	local ta = #aliveList(rs, "T")
	local ca = #aliveList(rs, "CT")
	local bomb = rs.bomb
	if rs.defused then
		return "CT", "defuse"
	end
	if bomb.planted then
		if Config.BOMB_TIME - (rs.t - bomb.plantedAt) <= 0 then
			addEvent(rs, { type = "explode" })
			return "T", "bomb"
		end
		if ca == 0 then
			return "T", "elim"
		end
		return nil
	end
	if ta == 0 then
		return "CT", "elim"
	end
	if ca == 0 then
		return "T", "elim"
	end
	if rs.t >= Config.ROUND_TIME then
		return "CT", "time"
	end
	return nil
end

local function snapshot(rs)
	local f = {}
	for i, u in ipairs(rs.units) do
		f[(i - 1) * 2 + 1] = math.floor(u.x * 10 + 0.5) / 10
		f[(i - 1) * 2 + 2] = math.floor(u.y * 10 + 0.5) / 10
	end
	return f
end

-- calls = { [1] = {t="auto", ct="auto", buy="auto"}, [2] = {...} }
function Engine.playRound(state, calls, record)
	if state.finished then
		return nil
	end
	calls = calls or {}
	state.round = state.round + 1
	local rng = state.rng
	-- смена сторон / овертайм
	if state.round == Config.ROUNDS_HALF + 1 then
		for _, team in ipairs(state.teams) do
			team.side = team.side == "T" and "CT" or "T"
			resetEquipment(team, E.startMoney)
			team.lossStreak = 0
			team.winStreak = 0
			team.siteFails = { A = 0, B = 0 }
		end
		state.halfScore = { state.score[1], state.score[2] }
	elseif state.round > 24 then
		local r = (state.round - 25) % 6
		if r == 0 then
			for _, team in ipairs(state.teams) do
				team.side = team.side == "T" and "CT" or "T"
				resetEquipment(team, E.otMoney)
				team.lossStreak = 0
			end
		elseif r == 3 then
			for _, team in ipairs(state.teams) do
				team.side = team.side == "T" and "CT" or "T"
				resetEquipment(team, E.otMoney)
				team.lossStreak = 0
			end
		end
	end
	local rs = {
		map = Maps.get(state.mapId),
		rng = rng,
		t = 0,
		events = {},
		frames = {},
		kastSet = {},
	}
	local tIdx = state.teams[1].side == "T" and 1 or 2
	local ctIdx = 3 - tIdx
	local tTeam, ctTeam = state.teams[tIdx], state.teams[ctIdx]
	local tCall = calls[tIdx] or {}
	local ctCall = calls[ctIdx] or {}
	-- закупка
	buyPhase(state, tTeam, tCall.buy)
	buyPhase(state, ctTeam, ctCall.buy)
	for ti = 1, 2 do
		if state.teams[ti].buyType == "full" then
			state.teamStats[ti].fullBuys = state.teamStats[ti].fullBuys + 1
		end
	end
	buildUnits(rs, state)
	local header = { buys = {}, sides = { state.teams[1].side, state.teams[2].side }, buyType = { state.teams[1].buyType, state.teams[2].buyType } }
	for i, u in ipairs(rs.units) do
		header.buys[i] = { weapon = u.weapon, armor = u.armor, util = u.util, kit = u.kit, money = u.p.money, nick = u.nick }
	end
	-- планы
	local tPlan = chooseTPlan(rs, tTeam, tCall.t or "auto")
	local ctPlan = chooseCTPlan(rs, ctTeam, ctCall.ct or "auto", tTeam)
	setupT(rs, tTeam, tIdx, tPlan)
	setupCT(rs, ctTeam, ctIdx, ctPlan)
	header.carrier = rs.bomb.carrier.slot
	header.tPlan = tPlan
	header.ctPlan = ctPlan
	local igl = nil
	for _, u in ipairs(rs.units) do
		if u.team == tIdx and u.isIgl then
			igl = u
		end
	end
	igl = igl or rs.bomb.carrier
	local txt = T_TEXT[tPlan.style]
	call(rs, igl, string.format(txt, tPlan.site))
	if ctPlan.stack then
		for _, u in ipairs(rs.units) do
			if u.team == ctIdx and u.isIgl then
				call(rs, u, "Стакаемся на " .. ctPlan.stack)
			end
		end
	end
	-- основной цикл
	if record then
		rs.frames[1] = snapshot(rs)
	end
	local winnerSide, reason
	local guard = 0
	while true do
		guard = guard + 1
		rs.t = rs.t + DT
		for _, u in ipairs(rs.units) do
			if u.alive and not u.planting and not u.defusing then
				moveUnit(u, DT)
			end
		end
		updateInfo(rs)
		thinkT(rs)
		thinkCT(rs)
		resolveFights(rs, state)
		updateBomb(rs)
		if record then
			rs.frames[#rs.frames + 1] = snapshot(rs)
		end
		winnerSide, reason = checkEnd(rs)
		if winnerSide or guard > 400 then
			break
		end
	end
	if not winnerSide then
		winnerSide, reason = "CT", "time"
	end
	local winnerIdx = (winnerSide == "T") and tIdx or ctIdx
	local loserIdx = 3 - winnerIdx
	local winTeam, loseTeam = state.teams[winnerIdx], state.teams[loserIdx]
	state.score[winnerIdx] = state.score[winnerIdx] + 1
	-- экономика
	local winReward = (reason == "bomb" and E.winBomb) or (reason == "defuse" and E.winDefuse) or (reason == "time" and E.winTime) or E.winElim
	loseTeam.lossStreak = math.min(loseTeam.lossStreak + 1, 5)
	winTeam.lossStreak = math.max(winTeam.lossStreak - 1, 0)
	winTeam.winStreak = winTeam.winStreak + 1
	loseTeam.winStreak = 0
	local lb = lossBonus(loseTeam.lossStreak)
	for _, p in ipairs(winTeam.players) do
		p.money = math.min(E.maxMoney, p.money + winReward)
	end
	for _, p in ipairs(loseTeam.players) do
		local add = lb
		if loseTeam.side == "T" and rs.bomb.planted then
			add = add + E.plantBonus
		end
		p.money = math.min(E.maxMoney, p.money + add)
	end
	-- снаряжение выживших
	for _, u in ipairs(rs.units) do
		local p = u.p
		p.stats.rounds = p.stats.rounds + 1
		if u.alive then
			p.weapon = u.weapon
			p.armor = (u.armor > 0 and u.hp < 100) and math.max(1, u.armor - (u.hp < 60 and 1 or 0)) or u.armor
			p.util = 0
			p.kit = u.kit
			rs.kastSet[u.slot] = true
		else
			p.weapon = "pistol"
			p.armor = 0
			p.util = 0
			p.kit = false
		end
		if rs.kastSet[u.slot] then
			p.stats.kast = p.stats.kast + 1
		end
		if u.kills >= 3 then
			p.stats.mk = p.stats.mk + 1
		end
	end
	-- клатч: последний выживший победившей стороны против 2+
	local aliveWin = 0
	local lastWin = nil
	for _, u in ipairs(rs.units) do
		if u.team == winnerIdx and u.alive then
			aliveWin = aliveWin + 1
			lastWin = u
		end
	end
	if aliveWin == 1 and lastWin and lastWin.kills >= 2 then
		lastWin.p.stats.clutch = lastWin.p.stats.clutch + 1
		state.teamStats[winnerIdx].clutches = state.teamStats[winnerIdx].clutches + 1
	end
	-- сейвы: выжившие в проигранном раунде
	for _, u in ipairs(rs.units) do
		if u.team == loserIdx and u.alive then
			state.teamStats[loserIdx].saves = state.teamStats[loserIdx].saves + 1
		end
	end
	-- статистика по плентам для ИИ
	tTeam.tSites[tPlan.site] = (tTeam.tSites[tPlan.site] or 0) + 1
	if winnerSide == "CT" then
		tTeam.siteFails[tPlan.site] = tTeam.siteFails[tPlan.site] + 1
	else
		tTeam.siteFails[tPlan.site] = math.max(0, tTeam.siteFails[tPlan.site] - 1)
	end
	for _, team in ipairs(state.teams) do
		if team.boostRounds > 0 then
			team.boostRounds = team.boostRounds - 1
		end
	end
	-- MVP раунда
	local mvp, mk = nil, -1
	for _, u in ipairs(rs.units) do
		if u.team == winnerIdx and u.kills > mk then
			mvp, mk = u, u.kills
		end
	end
	state.history[#state.history + 1] = { winner = winnerIdx, side = winnerSide, reason = reason, fk = rs.firstKillTeam }
	-- конец матча
	local s1, s2 = state.score[1], state.score[2]
	if state.round <= 24 then
		if s1 >= Config.ROUNDS_WIN or s2 >= Config.ROUNDS_WIN then
			state.finished = true
			state.winner = s1 > s2 and 1 or 2
		end
	else
		local base = 12 + 3 * state.otBlock
		if s1 >= base + 4 or s2 >= base + 4 then
			state.finished = true
			state.winner = s1 > s2 and 1 or 2
		elseif s1 == base + 3 and s2 == base + 3 then
			state.otBlock = state.otBlock + 1
		end
	end
	local result = {
		round = state.round,
		winner = winnerIdx,
		winnerSide = winnerSide,
		reason = reason,
		score = { s1, s2 },
		header = header,
		events = rs.events,
		frames = record and rs.frames or nil,
		dt = DT,
		duration = rs.t,
		mvp = mvp and mvp.slot or nil,
		finished = state.finished,
		matchWinner = state.winner,
		money = {},
		alive = {},
	}
	for i, u in ipairs(rs.units) do
		result.money[i] = u.p.money
		result.alive[i] = u.alive
	end
	return result
end

function Engine.takeTimeout(state, ti)
	local team = state.teams[ti]
	if team.timeouts <= 0 then
		return false
	end
	team.timeouts = team.timeouts - 1
	team.boostRounds = 2
	local opp = state.teams[3 - ti]
	opp.winStreak = 0
	return true
end

-- Быстро доиграть карту (без записи кадров)
function Engine.simulateRest(state, callsFn)
	local guard = 0
	while not state.finished and guard < 80 do
		guard = guard + 1
		local calls = callsFn and callsFn(state) or nil
		Engine.playRound(state, calls, false)
	end
	return state
end

-- Рейтинг игрока (упрощённая формула 1.0)
function Engine.rating(st)
	local r = math.max(1, st.rounds)
	local kpr = st.k / r
	local dpr = st.d / r
	local adr = st.dmg / r
	local kast = st.kast / r
	local impact = 2.13 * kpr + 0.42 * (st.a / r) - 0.41
	local rating = 0.0073 * kast * 100 + 0.3591 * kpr - 0.5329 * dpr + 0.2372 * impact + 0.0032 * adr + 0.1587
	return math.max(0, math.floor(rating * 100 + 0.5) / 100)
end

function Engine.playerStats(state)
	local out = {}
	for ti = 1, 2 do
		out[ti] = {}
		for pi, p in ipairs(state.teams[ti].players) do
			local st = p.stats
			out[ti][pi] = {
				id = p.id,
				nick = p.nick,
				k = st.k,
				d = st.d,
				a = st.a,
				adr = math.floor(st.dmg / math.max(1, st.rounds) + 0.5),
				fk = st.fk,
				rating = Engine.rating(st),
				rounds = st.rounds,
				clutch = st.clutch,
				fd = st.fd,
				dmg = st.dmg,
				kast = st.kast,
				mk = st.mk,
			}
		end
	end
	return out
end

return Engine

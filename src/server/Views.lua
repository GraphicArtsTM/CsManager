-- Views: данные для экранов клиента
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Util = require(Shared.Util)
local Config = require(Shared.Config)
local Maps = require(Shared.Maps)
local Calendar = require(Shared.Calendar)
local Gen = require(script.Parent.Gen)
local News = require(script.Parent.News)
local Career = require(script.Parent.Career)
local Tournaments = require(script.Parent.Tournaments)
local Transfers = require(script.Parent.Transfers)
local Ledger = require(script.Parent.Ledger)
local Squad = require(script.Parent.Squad)

local Views = {}

local function userTeam(save)
	return save.teams[save.userTeamId]
end

local function hash(str)
	local h = 7
	for i = 1, #str do
		h = (h * 31 + string.byte(str, i)) % 1000003
	end
	return h
end

-- диапазон значения с учётом знаний
local function rangeOf(save, p, key, value, maxV, kn)
	kn = kn or Career.knowledge(save, p)
	local v = math.floor(value)
	if kn >= 100 then
		return { lo = v, hi = v }
	end
	local w = math.floor((100 - kn) / 100 * (maxV > 6 and 5 or 2) + 0.5)
	if w <= 0 then
		return { lo = v, hi = v }
	end
	local off = hash(p.id .. key) % (w + 1)
	local lo = Util.clamp(v - off, 1, maxV)
	local hi = Util.clamp(lo + w, 1, maxV)
	return { lo = lo, hi = hi }
end

local function starRange(save, p, stars, kn)
	kn = kn or Career.knowledge(save, p)
	if kn >= 100 then
		return { lo = stars, hi = stars }
	end
	local w = Util.round((100 - kn) / 100 * 2, 0.5)
	local off = (hash(p.id .. "st") % (math.floor(w * 2) + 1)) / 2
	local lo = Util.clamp(stars - off, 0.5, 5)
	return { lo = lo, hi = Util.clamp(lo + w, 0.5, 5) }
end

function Views.teamRef(save, tid)
	local t = tid and save.teams[tid]
	if not t then
		return nil
	end
	return { id = t.id, name = t.name, short = t.short, color = t.color, emblem = t.emblem, rank = t.rank, country = t.country, region = t.region }
end

local function avgRating(p)
	if not p.stats or p.stats.m == 0 then
		return nil
	end
	return math.floor(p.stats.rs / p.stats.m * 100 + 0.5) / 100
end

function Views.playerRow(save, p)
	local kn = Career.knowledge(save, p)
	local stars = Gen.stars(p)
	local pot = Gen.potStars(p)
	local team = p.teamId and save.teams[p.teamId]
	local ut = userTeam(save)
	return {
		id = p.id,
		nick = p.nick,
		country = p.country,
		age = p.age,
		stars = starRange(save, p, stars, kn),
		pot = starRange(save, p, pot, math.max(0, kn - 15)),
		team = team and team.name or nil,
		teamShort = team and team.short or nil,
		teamId = p.teamId,
		rep = Config.reputationName(p.rep),
		value = Gen.marketValue(p),
		salary = p.contract and p.contract.salary or nil,
		expiry = p.contract and Calendar.format(p.contract.expiry) or nil,
		status = p.contract and p.contract.status or nil,
		mood = math.floor(p.mood or 60),
		energy = math.floor(p.energy or 80),
		rating = avgRating(p),
		matches = p.stats and p.stats.m or 0,
		igl = ut and ut.tactics and ut.tactics.igl == p.id,
		sniper = ut and ut.tactics and ut.tactics.sniper == p.id,
		iglPref = p.iglPref,
		sniperPref = p.sniperPref,
		shortlisted = save.shortlist[p.id] == true,
		scouting = (function()
			for _, a in ipairs(save.scouting) do
				if a.pid == p.id then
					return math.max(0, a.endDay - save.day)
				end
			end
			return nil
		end)(),
		known = kn,
	}
end

---------------------------------------------------------------------
function Views.header(save)
	local team = userTeam(save)
	local tour, m = Tournaments.nextUserMatch(save)
	local nm = nil
	if m then
		local oppId = m.a == team.id and m.b or m.a
		local opp = oppId and save.teams[oppId]
		nm = {
			days = math.max(0, m.day - save.day),
			opp = opp and opp.name or "Будет определён",
			oppShort = opp and opp.short or "?",
			oppColor = opp and opp.color or { 120, 120, 120 },
			oppEmblem = opp and opp.emblem or nil,
			tour = tour.name,
			bo = m.bo,
			date = Calendar.format(m.day),
			stage = m.label,
		}
	end
	return {
		day = save.day,
		date = Calendar.format(save.day),
		weekday = Calendar.weekdayName(save.day),
		balance = team.balance,
		security = math.floor(save.board.security or 50),
		rank = team.rank,
		points = team.points,
		team = Views.teamRef(save, team.id),
		nextMatch = nm,
		matchToday = Tournaments.userMatchToday(save) ~= nil,
		unread = News.unread(save),
		fired = save.manager.fired == true,
		managerScore = save.manager.score or 0,
		mustRespond = News.pending(save) ~= nil,
		manager = { name = save.manager.name or "Менеджер", avatar = save.manager.avatar, nation = save.manager.nation },
		badges = (function()
			local invites = 0
			for _, id in ipairs(save.tourOrder) do
				local t = save.tours[id]
				if t.status == "invite" and t.invites[team.id] == "pending" then
					invites = invites + 1
				end
			end
			return { Home = News.unread(save), Finances = #(save.sponsorOffers or {}), Tournaments = invites, Scouting = #save.scouting }
		end)(),
	}
end

-- календарь на 7 дней: тренировки, матчи, турниры
function Views.calendar(save, team)
	local pr = save.practice
	Career.ensureSchedule(pr)
	local days = {}
	local matches, events = {}, {}
	for _, id in ipairs(save.tourOrder) do
		local tour = save.tours[id]
		if tour.status ~= "finished" then
			for _, m in ipairs(tour.matches) do
				if not m.done and (m.a == team.id or m.b == team.id) then
					local oppId = m.a == team.id and m.b or m.a
					matches[tostring(m.day)] = { opp = Views.teamRef(save, oppId), tour = tour.short or tour.name, bo = m.bo }
				end
			end
			if Util.find(tour.teams, team.id) or tour.invites[team.id] == "accepted" then
				local k = tostring(tour.startDay)
				events[k] = events[k] or {}
				table.insert(events[k], "Старт: " .. (tour.short or tour.name))
			end
			if tour.status == "invite" and tour.deadline and (tour.invites[team.id] == "pending") then
				local k = tostring(tour.deadline)
				events[k] = events[k] or {}
				table.insert(events[k], "Дедлайн: " .. (tour.short or tour.name))
			end
		end
	end
	for i = 0, 6 do
		local day = save.day + i
		local t = Calendar.toDate(day)
		local sessions = pr.schedule[t.wd] or {}
		days[#days + 1] = {
			weekday = Config.WEEKDAYS[t.wd],
			date = Calendar.formatShort(day),
			today = i == 0,
			sessions = sessions,
			match = matches[tostring(day)],
			events = events[tostring(day)] or {},
		}
	end
	return days
end

local TIPS = {
	"Очки мирового рейтинга за турниры постепенно обесцениваются в течение года.",
	"Усталые игроки хуже стреляют: планируйте отдых перед важными матчами.",
	"Общий язык команды повышает предел сыгранности.",
	"Вторая роль капитана помогает, если лидерства основного IGL не хватает.",
	"Стратегии на карте выбираются капитаном в 75% раундов «на усмотрение».",
	"LAN-турниры дают больше очков, но требуют денег и сил на перелёт.",
	"Скаут показывает точные навыки и потенциал игрока.",
	"Высокие цели сезона увеличивают бюджет, но владелец спросит строже.",
}
function Views.tip(save)
	return TIPS[(save.day % #TIPS) + 1]
end

-- отчёт о сыгранном матче (статья + подробная статистика)
local function aggMaps(list)
	local players = { {}, {} }
	local ts = { { fullBuys = 0, saves = 0, clutches = 0, fk = 0 }, { fullBuys = 0, saves = 0, clutches = 0, fk = 0 } }
	local ku, ko = {}, {}
	for i = 1, 5 do
		ku[i], ko[i] = { 0, 0, 0, 0, 0 }, { 0, 0, 0, 0, 0 }
	end
	for _, mp in ipairs(list) do
		for ti = 1, 2 do
			for pi, ps in ipairs(mp.p[ti]) do
				local a = players[ti][pi]
				if not a then
					a = { id = ps.id, nick = ps.nick, k = 0, a = 0, d = 0, dmg = 0, fk = 0, fd = 0, rr = 0, n = 0 }
					players[ti][pi] = a
				end
				local n = ps.n or 1
				a.k = a.k + ps.k
				a.a = a.a + ps.a
				a.d = a.d + ps.d
				a.fk = a.fk + (ps.fk or 0)
				a.fd = a.fd + (ps.fd or 0)
				a.dmg = a.dmg + ps.adr * n
				a.rr = a.rr + ps.r * n
				a.n = a.n + n
			end
			local t = mp.ts[ti] or {}
			for k, v in pairs(ts[ti]) do
				ts[ti][k] = v + (t[k] or 0)
			end
		end
		for i = 1, 5 do
			for j = 1, 5 do
				ku[i][j] = ku[i][j] + ((mp.ku[i] or {})[j] or 0)
				ko[i][j] = ko[i][j] + ((mp.ko[i] or {})[j] or 0)
			end
		end
	end
	local rating = {}
	for ti = 1, 2 do
		local sum = 0
		for _, a in ipairs(players[ti]) do
			local n = math.max(1, a.n)
			a.adr = math.floor(a.dmg / n + 0.5)
			a.rating = math.floor(a.rr / n * 100 + 0.5) / 100
			a.oa = math.floor((a.fk + a.fd) / n * 100 + 0.5)
			a.os = (a.fk + a.fd) > 0 and math.floor(a.fk / (a.fk + a.fd) * 100 + 0.5) or 0
			a.dmg, a.rr = nil, nil
			sum = sum + a.rating
		end
		rating[ti] = #players[ti] > 0 and math.floor(sum / #players[ti] * 100 + 0.5) / 100 or 0
	end
	return { players = players, ts = ts, rating = rating, ku = ku, ko = ko }
end

function Views.matchReport(save, id)
	local list = save.matchReports or {}
	local rep = nil
	for _, r in ipairs(list) do
		if r.id == id or (id == nil and rep == nil) then
			rep = r
		end
	end
	if not rep then
		return nil
	end
	local team = userTeam(save)
	local views = { { name = "Все карты", data = aggMaps(rep.maps) } }
	for _, mp in ipairs(rep.maps) do
		local v = aggMaps({ mp })
		v.timeline = mp.tl
		views[#views + 1] = { name = Maps.name(mp.map), mapId = mp.map, score = mp.s, data = v }
	end
	-- MVP
	local mvp = nil
	local all = views[1].data
	for ti = 1, 2 do
		for _, a in ipairs(all.players[ti]) do
			if a.id == rep.mvp then
				local p = save.players[a.id]
				local bp = p and Squad.bestPositions(p)
				mvp = { id = a.id, nick = a.nick, rating = a.rating, k = a.k, a = a.a, d = a.d, team = ti, def = bp and bp.defName, att = bp and bp.attName }
			end
		end
	end
	local recent = {}
	for _, r in ipairs(list) do
		recent[#recent + 1] = { id = r.id, title = r.title, date = Calendar.formatShort(r.day), won = r.won, score = r.score }
	end
	return {
		id = rep.id,
		title = rep.title,
		text = rep.text,
		tour = rep.tour,
		label = rep.label,
		date = Calendar.format(rep.day),
		bo = rep.bo,
		won = rep.won,
		score = rep.score,
		user = Views.teamRef(save, team.id),
		opp = Views.teamRef(save, rep.oppId),
		before = rep.before,
		after = rep.after,
		delta = rep.delta,
		preProb = rep.preProb,
		mvp = mvp,
		views = views,
		recent = recent,
	}
end

-- отчёт аналитика перед матчем
function Views.prematchReport(save, tourId, matchId)
	local tour = save.tours[tourId]
	if not tour then
		return nil
	end
	local m
	for _, mm in ipairs(tour.matches) do
		if mm.id == matchId then
			m = mm
		end
	end
	if not m then
		return nil
	end
	local team = userTeam(save)
	local oppId = m.a == team.id and m.b or m.a
	local opp = save.teams[oppId]
	if not opp then
		return nil
	end
	-- точность зависит от аналитика (или главного тренера)
	local analyst = (team.staff.Analyst and save.staff[team.staff.Analyst]) or (team.staff.HeadCoach and save.staff[team.staff.HeadCoach])
	local skill = analyst and analyst.skills.tactical or 6
	local knowledge = Util.clamp(math.floor(40 + skill * 3), 30, 100)
	local lineup = {}
	local burnSum = 0
	for _, p in ipairs(Gen.lineup(save, opp)) do
		local bp = Squad.bestPositions(p)
		local b = Squad.burnout(p)
		burnSum = burnSum + (p.energy or 80)
		lineup[#lineup + 1] = {
			id = p.id,
			nick = p.nick,
			country = p.country,
			stars = starRange(save, p, Gen.stars(p), math.max(Career.knowledge(save, p), knowledge)),
			bestDef = bp.defShort,
			bestAtt = bp.attShort,
			roles = Squad.roleOf(opp, p.id),
			burnout = b,
			mood = math.floor(p.mood or 60),
		}
	end
	local avgEnergy = #lineup > 0 and burnSum / #lineup or 80
	local tac = opp.tactics or {}
	-- слабый аналитик угадывает не всё
	local hidden = {}
	if skill < 14 then
		local keys = { "pushing", "stack", "defForce", "pace", "spread", "attForce", "mentality" }
		local h = 0
		for i = 1, #oppId do
			h = h + string.byte(oppId, i)
		end
		local nHide = skill < 8 and 4 or (skill < 11 and 2 or 1)
		for k = 1, nHide do
			hidden[keys[((h + k * 3) % #keys) + 1]] = true
		end
	end
	local function val(key, v, names)
		if hidden[key] then
			return "Неизвестно"
		end
		return names[v] or "—"
	end
	local h2h = (team.h2h or {})[oppId] or { w = 0, l = 0 }
	local stage = m.label or ""
	return {
		tour = { name = tour.name, stage = stage, prize = tour.prize, teams = #tour.teams, dates = Calendar.formatShort(tour.startDay) .. " – " .. Calendar.formatShort(tour.endDay or tour.startDay), online = Tournaments.isOnline(tour), bo = m.bo, date = Calendar.format(m.day) },
		opp = Views.teamRef(save, oppId),
		oppPoints = opp.points,
		countryName = Config.COUNTRY_BY_CODE[opp.country] and Config.COUNTRY_BY_CODE[opp.country].name or opp.country,
		regionName = Config.REGION_BY_ID[opp.region].name,
		cohesion = math.floor(opp.cohesion or 50),
		energy = math.floor(avgEnergy),
		lineup = lineup,
		h2h = h2h,
		recent = (function()
			local r = {}
			for i, x in ipairs(opp.recent or {}) do
				if i > 5 then
					break
				end
				r[#r + 1] = { res = x.res, score = x.score }
			end
			return r
		end)(),
		tactics = {
			mentality = val("mentality", tac.mentality, Config.MENTALITY_NAME),
			pushing = val("pushing", (tac.defense or {}).pushing, Config.FREQ_NAME),
			stack = val("stack", (tac.defense or {}).stack, Config.FREQ_NAME),
			defForce = val("defForce", (tac.defense or {}).forceBuy, Config.FREQ_NAME),
			pace = val("pace", (tac.attack or {}).pace, Config.PACE_NAME),
			spread = val("spread", (tac.attack or {}).spread or "Balanced", Config.SPREAD_NAME),
			attForce = val("attForce", (tac.attack or {}).forceBuy, Config.FREQ_NAME),
		},
		analyst = analyst and analyst.nick or nil,
		accuracy = knowledge,
	}
end

function Views.home(save)
	local team = userTeam(save)
	local inbox = {}
	for i, it in ipairs(save.inbox) do
		if i > 40 then
			break
		end
		inbox[#inbox + 1] = {
			id = it.id,
			title = it.title,
			body = it.body,
			date = Calendar.formatShort(it.day),
			kind = it.kind,
			read = it.read,
			action = it.action,
			done = it.done,
			sender = it.sender,
			mustRespond = it.mustRespond and not it.done,
			attach = it.attach,
		}
	end
	local upcoming = {}
	for _, id in ipairs(save.tourOrder) do
		local tour = save.tours[id]
		if tour.status ~= "finished" then
			for _, m in ipairs(tour.matches) do
				if not m.done and (m.a == team.id or m.b == team.id) then
					local oppId = m.a == team.id and m.b or m.a
					upcoming[#upcoming + 1] = { day = m.day, date = Calendar.formatShort(m.day), opp = Views.teamRef(save, oppId), tour = tour.name, label = m.label, bo = m.bo }
				end
			end
		end
	end
	table.sort(upcoming, function(a, b)
		return a.day < b.day
	end)
	upcoming = Util.slice(upcoming, 1, 6)
	local recent = {}
	for _, r in ipairs(team.recent) do
		recent[#recent + 1] = { date = Calendar.formatShort(r.day), opp = Views.teamRef(save, r.opp), res = r.res, score = r.score, tour = r.tour }
	end
	local chem = Career.chemistry(save, team)
	return {
		inbox = inbox,
		upcoming = upcoming,
		recent = recent,
		board = { target = save.board.goals and save.board.goals.points or nil, level = save.board.goals and save.board.goals.level or nil, security = math.floor(save.board.security) },
		offer = save.board.offer,
		manager = { name = save.manager.name, avatar = save.manager.avatar },
		owner = Career.Board.ownerName(save),
		cohesion = math.floor(team.cohesion),
		chemCap = chem.cap,
		rank = team.rank,
		points = team.points,
		balance = team.balance,
		managerScore = save.manager.score or 0,
		trophies = #team.trophies,
		calendar = Views.calendar(save, team),
		worldMoves = (function()
			local r = {}
			for i, mv in ipairs(save.worldMoves or {}) do
				if i > 12 then
					break
				end
				r[#r + 1] = { date = Calendar.formatShort(mv.day), text = mv.text, team = mv.teamId and Views.teamRef(save, mv.teamId) or nil }
			end
			return r
		end)(),
		tip = Views.tip(save),
	}
end

function Views.squad(save)
	local team = userTeam(save)
	local rows = {}
	for i, pid in ipairs(team.roster) do
		local row = Views.playerRow(save, save.players[pid])
		row.starter = i <= 5
		row.idx = i
		rows[#rows + 1] = row
	end
	local staff = {}
	for _, r in ipairs(Config.STAFF_ROLES) do
		local s = team.staff[r.id] and save.staff[team.staff[r.id]]
		staff[#staff + 1] = { role = r.id, roleName = r.name, name = s and s.nick or nil, stars = s and Gen.staffStars(s) or nil, id = s and s.id or nil }
	end
	local academy = {}
	for _, pid in ipairs(team.academy or {}) do
		local p = save.players[pid]
		if p then
			academy[#academy + 1] = Views.playerRow(save, p)
		end
	end
	local chem = Career.chemistry(save, team)
	-- расширенные поля строк
	local stars = 0
	for i, pid in ipairs(team.roster) do
		local p = save.players[pid]
		local row = rows[i]
		local bp = Squad.bestPositions(p)
		row.bestDef, row.bestAtt = bp.defShort, bp.attShort
		row.bestDefName, row.bestAttName = bp.defName, bp.attName
		row.burnout = Squad.burnout(p)
		local op = Squad.opinions(save, team, p)
		row.opMaps, row.opMapsV = op.maps, op.mapsV
		row.opPos, row.opPosV = op.positions, op.positionsV
		row.opRoles, row.opRolesV = op.roles, op.rolesV
		row.roles = Squad.roleOf(team, pid)
		row.leadership = math.floor(p.skills.leadership)
		row.snipers = math.floor(p.skills.snipers)
		row.prefMentality = Config.MENTALITY_NAME[Squad.prefMentality(p)]
		if p.contract and p.contract.status == "Star" then
			stars = stars + 1
		end
	end
	local t = team.tactics or {}
	local function roleRef(pid)
		local p = pid and save.players[pid]
		return p and { id = p.id, nick = p.nick } or nil
	end
	local lang = Squad.teamLanguage(save, team)
	return {
		players = rows,
		staff = staff,
		academy = academy,
		cohesion = math.floor(team.cohesion),
		chem = chem,
		maxRoster = Config.MAX_ROSTER,
		stars = stars,
		maxStars = Config.MAX_STARS,
		roles = { igl = roleRef(t.igl), igl2 = roleRef(t.igl2), sniper = roleRef(t.sniper), sniper2 = roleRef(t.sniper2) },
		language = lang,
		languageAuto = team.language == nil,
		languages = Squad.languages(save, team),
		factors = Squad.factors(save, team, chem),
		issues = Squad.issues(save, team, chem),
		transfers = Squad.transfers(save, team),
	}
end

function Views.player(save, pid)
	local p = save.players[pid]
	if not p then
		return nil
	end
	local team = userTeam(save)
	local kn = Career.knowledge(save, p)
	local row = Views.playerRow(save, p)
	local skills = {}
	for _, g in ipairs(Config.SKILL_GROUPS) do
		local list = {}
		for _, s in ipairs(g.skills) do
			list[#list + 1] = { id = s.id, name = s.name, r = rangeOf(save, p, s.id, p.skills[s.id], 20, kn) }
		end
		skills[#skills + 1] = { name = g.name, skills = list }
	end
	local pos = {}
	for _, id in ipairs(Config.DEF_POSITIONS) do
		pos[#pos + 1] = { id = id, name = Config.POSITION_NAME[id], side = "def", r = p.posR[id], like = p.posLike[id] }
	end
	for _, id in ipairs(Config.ATT_POSITIONS) do
		pos[#pos + 1] = { id = id, name = Config.POSITION_NAME[id], side = "att", r = p.posR[id], like = p.posLike[id] }
	end
	local maps = {}
	for _, mid in ipairs(Maps.IDS) do
		maps[#maps + 1] = { id = mid, name = Maps.name(mid), fam = math.floor(p.fam[mid] or 0), like = p.mapLike[mid] }
	end
	local pers = {}
	for _, tr in ipairs(Config.PERSONALITY) do
		pers[#pers + 1] = { left = tr.left, right = tr.right, v = rangeOf(save, p, tr.id, p.personality[tr.id], 20, math.max(kn, 50)) }
	end
	local langs = {}
	for l, v in pairs(p.langs) do
		langs[#langs + 1] = { name = Config.LANGUAGES[l] or l, v = v }
	end
	table.sort(langs, function(a, b)
		return a.v > b.v
	end)
	local isOwn = p.teamId == team.id
	local interest, reasons = nil, nil
	if not isOwn then
		interest, reasons = Transfers.interest(save, p)
	end
	local asking = nil
	if p.teamId and not isOwn then
		asking = Transfers.askingPrice(save, p)
	end
	local neg = save.negotiations[pid]
	local st = p.stats or {}
	return {
		row = row,
		skills = skills,
		positions = pos,
		maps = maps,
		personality = pers,
		langs = langs,
		isOwn = isOwn,
		isAcademy = p.academy == true,
		interest = interest,
		reasons = reasons,
		asking = asking,
		buyoutAgreed = save.buyouts and save.buyouts[pid] ~= nil,
		negotiating = neg ~= nil and not neg.blockedUntil,
		blocked = neg and neg.blockedUntil and neg.blockedUntil > save.day,
		career = {
			m = st.m or 0,
			w = st.w or 0,
			k = st.k or 0,
			d = st.d or 0,
			rating = avgRating(p),
			mvp = st.mvp or 0,
			trophies = p.trophies or 0,
		},
		history = p.history or {},
		status = p.contract and p.contract.status,
		statusName = p.contract and Config.STATUS_NAME[p.contract.status],
		iglPrefName = Config.ROLE_PREF_NAME[p.iglPref],
		prefMentality = Config.MENTALITY_NAME[Squad.prefMentality(p)],
		burnout = Squad.burnout(p),
		bestPos = Squad.bestPositions(p),
		sniperPrefName = Config.ROLE_PREF_NAME[p.sniperPref],
	}
end

function Views.tactics(save, mapId)
	local team = userTeam(save)
	mapId = mapId or Maps.IDS[1]
	local mt = Gen.ensureMapTactics(save, team, mapId)
	local tac = team.tactics
	local lineup = Gen.lineup(save, team)
	local byId = {}
	for _, p in ipairs(lineup) do
		byId[p.id] = p
	end
	local function slotRows(slots, assign)
		local r = {}
		for _, s in ipairs(slots) do
			local p = byId[assign[s.id]]
			r[#r + 1] = {
				slot = s.id,
				name = s.name,
				pos = s.pos,
				posName = Config.POSITION_NAME[s.pos],
				pid = p and p.id,
				nick = p and p.nick,
				rating = p and p.posR[s.pos],
				like = p and p.posLike[s.pos],
				mapLike = p and p.mapLike[mapId],
				fam = p and math.floor(p.fam[mapId] or 0),
			}
		end
		return r
	end
	local mapsInfo = {}
	for _, mid in ipairs(Maps.IDS) do
		local fam = 0
		for _, p in ipairs(lineup) do
			fam = fam + (p.fam[mid] or 0)
		end
		local ms = (team.mapStats or {})[mid] or { w = 0, l = 0 }
		mapsInfo[#mapsInfo + 1] = {
			w = ms.w,
			l = ms.l,
			id = mid,
			name = Maps.name(mid),
			comfort = #lineup > 0 and math.floor(fam / #lineup) or 0,
			strength = math.floor(Gen.teamStrength(save, team, mid) * 10) / 10,
			focus = Util.find(save.practice.maps or {}, mid) ~= nil,
		}
	end
	local players = {}
	for _, p in ipairs(lineup) do
		players[#players + 1] = { id = p.id, nick = p.nick, stars = Gen.stars(p), iglPref = p.iglPref, sniperPref = p.sniperPref, leadership = math.floor(p.skills.leadership), snipers = math.floor(p.skills.snipers) }
	end
	-- ближайший соперник
	local tour, m = Tournaments.nextUserMatch(save)
	local opp = nil
	if m then
		local oppId = m.a == team.id and m.b or m.a
		local ot = oppId and save.teams[oppId]
		if ot then
			local olu = Gen.lineup(save, ot)
			local ofam = 0
			for _, p in ipairs(olu) do
				ofam = ofam + (p.fam[mapId] or 0)
			end
			opp = { name = ot.name, short = ot.short, color = ot.color, emblem = ot.emblem, strength = math.floor(Gen.teamStrength(save, ot, mapId) * 10) / 10, comfort = #olu > 0 and math.floor(ofam / #olu) or 0 }
		end
	end
	-- сила обороны зон
	local function zone(slots)
		local s, n = 0, 0
		for _, sid in ipairs(slots) do
			local p = byId[mt.def[sid]]
			if p then
				local pos = sid == "Mid" and "Mid" or ((sid == "AAnchor" or sid == "BAnchor") and "Anchor" or "Rotator")
				s = s + (p.posR[pos] or 2) * 0.6 + Gen.stars(p) * 0.4 + (p.posLike[pos] or 0) * 0.3
				n = n + 1
			end
		end
		local v = n > 0 and s / n or 0
		if v >= 3.8 then
			return { text = "Сильная", level = 3 }
		elseif v >= 2.8 then
			return { text = "Средняя", level = 2 }
		end
		return { text = "Слабая", level = 1 }
	end
	local zones = { A = zone({ "AAnchor", "ARotator" }), M = zone({ "Mid" }), B = zone({ "BAnchor", "BRotator" }) }
	return {
		mapId = mapId,
		mapName = Maps.name(mapId),
		maps = mapsInfo,
		def = slotRows(Config.DEF_SLOTS, mt.def),
		att = slotRows(Config.ATT_SLOTS, mt.att),
		sitePref = mt.sitePref or "Balanced",
		players = players,
		igl = tac.igl,
		sniper = tac.sniper,
		mentality = tac.mentality,
		defense = tac.defense,
		attack = tac.attack,
		opp = opp,
		ownStrength = math.floor(Gen.teamStrength(save, team, mapId) * 10) / 10,
		ownComfort = (function()
			for _, mi in ipairs(mapsInfo) do
				if mi.id == mapId then
					return mi.comfort
				end
			end
			return 0
		end)(),
		zones = zones,
		defSpots = mt.defSpots or {},
		attSpots = mt.attSpots or {},
		strats = mt.strats or { t = {}, ct = {} },
		team = Views.teamRef(save, team.id),
	}
end

function Views.practice(save)
	local team = userTeam(save)
	local pr = save.practice
	Career.ensureSchedule(pr)
	local lineup = Gen.lineup(save, team)
	local players = {}
	for _, pid in ipairs(team.roster) do
		local p = save.players[pid]
		local snap = pr.abSnap and pr.abSnap[pid]
		local cur = Gen.abilityScore(p)
		local trend = 0
		if snap then
			trend = (cur - snap > 0.02) and 1 or ((cur - snap < -0.02) and -1 or 0)
		end
		players[#players + 1] = { id = p.id, nick = p.nick, energy = math.floor(p.energy or 0), mood = math.floor(p.mood or 0), age = p.age, stars = Gen.stars(p), pot = Gen.potStars(p), burnout = Squad.burnout(p), trend = trend }
	end
	local maps = {}
	for _, mid in ipairs(Maps.IDS) do
		local s = 0
		for _, p in ipairs(lineup) do
			s = s + (p.fam[mid] or 0)
		end
		local comfort = #lineup > 0 and s / #lineup or 0
		local snap = pr.famSnap and pr.famSnap[mid]
		local ms = (team.mapStats or {})[mid] or { w = 0, l = 0 }
		maps[#maps + 1] = {
			id = mid,
			name = Maps.name(mid),
			focus = Util.find(pr.maps or {}, mid) ~= nil,
			comfort = math.floor(comfort),
			delta = snap and Util.round(comfort - snap, 0.01) or 0,
			w = ms.w,
			l = ms.l,
			winrate = (ms.w + ms.l) > 0 and math.floor(ms.w / (ms.w + ms.l) * 100) or nil,
		}
	end
	-- даты текущей недели (пн..вс)
	local today = save.day
	local wd = Calendar.toDate(today).wd
	local days = {}
	for i = 1, 7 do
		local dday = today - (wd - i)
		days[i] = { name = Config.WEEKDAYS[i], date = Calendar.formatShort(dday), today = i == wd }
	end
	local presets = {}
	for _, p in ipairs(Config.PRACTICE_PRESETS) do
		presets[#presets + 1] = { id = p.id, name = p.name }
	end
	local q = Career.practiceQuality(save, team)
	local chem = Career.chemistry(save, team)
	return {
		intensity = pr.intensity,
		auto = pr.auto == true,
		autoPreset = pr.autoPreset,
		schedule = pr.schedule,
		days = days,
		presets = presets,
		quality = q,
		maps = maps,
		focusMaps = pr.maps,
		players = players,
		cohesion = math.floor(team.cohesion),
		chem = chem,
	}
end

function Views.staff(save)
	local team = userTeam(save)
	local current = {}
	for _, r in ipairs(Config.STAFF_ROLES) do
		local s = team.staff[r.id] and save.staff[team.staff[r.id]]
		local entry = { role = r.id, roleName = r.name }
		if s then
			entry.staff = Views.staffRow(save, s)
		end
		current[#current + 1] = entry
	end
	local free = {}
	for _, s in pairs(save.staff) do
		if not s.teamId then
			free[#free + 1] = Views.staffRow(save, s)
		end
	end
	table.sort(free, function(a, b)
		return a.bestScore > b.bestScore
	end)
	-- сравнение с лигой по каждой роли
	local compare = {}
	for _, r in ipairs(Config.STAFF_ROLES) do
		local sum, n = 0, 0
		local best, worst = nil, nil
		for _, tid in ipairs(save.teamOrder) do
			local t = save.teams[tid]
			local sid = t.staff[r.id]
			local s = sid and save.staff[sid]
			if s then
				local v = math.floor(Gen.staffScore({ skills = s.skills, role = r.id }) * 5)
				sum = sum + v
				n = n + 1
				if not best or v > best.v then
					best = { v = v, team = Views.teamRef(save, tid) }
				end
				if not worst or v < worst.v then
					worst = { v = v, team = Views.teamRef(save, tid) }
				end
			end
		end
		local ownS = team.staff[r.id] and save.staff[team.staff[r.id]]
		compare[#compare + 1] = {
			role = r.id,
			roleName = r.name,
			own = ownS and math.floor(Gen.staffScore({ skills = ownS.skills, role = r.id }) * 5) or 0,
			avg = n > 0 and math.floor(sum / n) or 0,
			best = best,
			worst = worst,
		}
	end
	return { current = current, free = Util.slice(free, 1, 30), roles = Config.STAFF_ROLES, compare = compare, team = Views.teamRef(save, team.id) }
end

function Views.staffRow(save, s)
	local skills = {}
	for _, sk in ipairs(Config.STAFF_SKILLS) do
		skills[#skills + 1] = { name = sk.name, v = math.floor(s.skills[sk.id]) }
	end
	local role = s.role or s.bestRole
	local tmp = { skills = s.skills, role = role }
	local roleStars = {}
	for _, r in ipairs(Config.STAFF_ROLES) do
		tmp.role = r.id
		roleStars[r.id] = Gen.staffStars(tmp)
	end
	tmp.role = role
	return {
		id = s.id,
		nick = s.nick,
		country = s.country,
		age = s.age,
		role = s.role,
		bestRole = s.bestRole,
		bestRoleName = Config.STAFF_ROLE_BY_ID[s.bestRole] and Config.STAFF_ROLE_BY_ID[s.bestRole].name,
		stars = Gen.staffStars(tmp),
		pot = Gen.toStars(math.min(20, Gen.staffScore(tmp) + math.max(0, 45 - (s.age or 40)) * 0.08)),
		roleName = s.role and Config.STAFF_ROLE_BY_ID[s.role] and Config.STAFF_ROLE_BY_ID[s.role].name or nil,
		roleStars = roleStars,
		bestScore = Gen.staffScore(tmp),
		skills = skills,
		salary = s.contract and s.contract.salary or Gen.staffSalary(tmp),
		expiry = s.contract and Calendar.format(s.contract.expiry),
		rep = Config.reputationName(s.rep),
	}
end

function Views.scouting(save, f)
	f = f or {}
	local list = {}
	local minStars = tonumber(f.minStars) or 0
	local maxAge = tonumber(f.maxAge) or 99
	local q = f.query and string.lower(f.query) or nil
	local uid = save.userTeamId
	for _, p in pairs(save.players) do
		if not p.retired and not p.academy and p.teamId ~= uid then
			local ok = true
			if f.mode == "free" and p.teamId then
				ok = false
			elseif f.mode == "short" and not save.shortlist[p.id] then
				ok = false
			end
			if ok and f.region and f.region ~= "all" then
				local c = Config.COUNTRY_BY_CODE[p.country]
				ok = c and c.region == f.region
			end
			if ok and p.age > maxAge then
				ok = false
			end
			if ok and q and q ~= "" and not string.find(string.lower(p.nick), q, 1, true) then
				ok = false
			end
			-- расширенные фильтры
			if ok and type(f.nations) == "table" and #f.nations > 0 and not Util.find(f.nations, p.country) then
				ok = false
			end
			if ok and f.language and f.language ~= "all" and (p.langs[f.language] or 0) < 40 then
				ok = false
			end
			if ok and f.mentality and f.mentality ~= "all" and Squad.prefMentality(p) ~= f.mentality then
				ok = false
			end
			if ok and f.shortlisted and not save.shortlist[p.id] then
				ok = false
			end
			if ok and f.free and p.teamId then
				ok = false
			end
			if ok and f.benched then
				local t = p.teamId and save.teams[p.teamId]
				local idx = t and Util.find(t.roster, p.id)
				if not idx or idx <= 5 then
					ok = false
				end
			end
			if ok and f.interested and Transfers.interest(save, p) < 50 then
				ok = false
			end
			if ok and ((type(f.attPos) == "table" and #f.attPos > 0) or (type(f.defPos) == "table" and #f.defPos > 0)) then
				local bp = Squad.bestPositions(p)
				if type(f.attPos) == "table" and #f.attPos > 0 and not Util.find(f.attPos, bp.att) then
					ok = false
				end
				if type(f.defPos) == "table" and #f.defPos > 0 and not Util.find(f.defPos, bp.def) then
					ok = false
				end
			end
			if ok and type(f.roles) == "table" and #f.roles > 0 then
				local match = false
				for _, r in ipairs(f.roles) do
					if (r == "iglPrimary" and p.iglPref == "primary") or (r == "iglSecondary" and p.iglPref == "secondary") or (r == "iglNone" and p.iglPref == "none")
						or (r == "sniperPrimary" and p.sniperPref == "primary") or (r == "sniperSecondary" and p.sniperPref == "secondary") or (r == "sniperNone" and p.sniperPref == "none") then
						match = true
					end
				end
				ok = match
			end
			if ok then
				local st = Gen.stars(p)
				if st + 0.5 >= minStars then
					list[#list + 1] = p
				end
			end
		end
	end
	local sortKey = f.sort or "ability"
	table.sort(list, function(a, b)
		if sortKey == "potential" then
			return Gen.potStars(a) > Gen.potStars(b)
		elseif sortKey == "age" then
			return a.age < b.age
		elseif sortKey == "value" then
			return Gen.marketValue(a) > Gen.marketValue(b)
		end
		return Gen.abilityScore(a) > Gen.abilityScore(b)
	end)
	local rows = {}
	for i = 1, math.min(50, #list) do
		rows[i] = Views.playerRow(save, list[i])
	end
	local assignments = {}
	for _, a in ipairs(save.scouting) do
		local p = save.players[a.pid]
		if p then
			assignments[#assignments + 1] = { pid = a.pid, nick = p.nick, days = math.max(0, a.endDay - save.day) }
		end
	end
	return { rows = rows, total = #list, assignments = assignments, slots = Career.scoutSlots(save), nations = Views.nationList(), languages = Views.languageList() }
end

function Views.nationList()
	local r = {}
	for _, c in ipairs(Config.COUNTRIES) do
		r[#r + 1] = { code = c.code, name = c.name, region = c.region }
	end
	table.sort(r, function(a, b)
		return a.name < b.name
	end)
	return r
end

function Views.languageList()
	local r = {}
	for code, name in pairs(Config.LANGUAGES) do
		r[#r + 1] = { id = code, name = name }
	end
	table.sort(r, function(a, b)
		return a.name < b.name
	end)
	return r
end

-- поиск персонала
function Views.scoutStaff(save, f)
	f = f or {}
	local team = userTeam(save)
	local q = f.query and string.lower(f.query) or nil
	local list = {}
	save.staffShortlist = save.staffShortlist or {}
	for _, s in pairs(save.staff) do
		if s.teamId ~= team.id then
			local ok = true
			if f.free and s.teamId then
				ok = false
			end
			if ok and f.shortlisted and not save.staffShortlist[s.id] then
				ok = false
			end
			if ok and f.region and f.region ~= "all" then
				local c = Config.COUNTRY_BY_CODE[s.country]
				ok = c and c.region == f.region
			end
			if ok and type(f.nations) == "table" and #f.nations > 0 and not Util.find(f.nations, s.country) then
				ok = false
			end
			if ok and f.language and f.language ~= "all" and (s.langs[f.language] or 0) < 40 then
				ok = false
			end
			if ok and type(f.roles) == "table" and #f.roles > 0 and not Util.find(f.roles, s.bestRole) then
				ok = false
			end
			if ok and f.interested and (s.rep or 0) - (team.rep or 0) > 1.8 then
				ok = false
			end
			if ok and q and q ~= "" and not string.find(string.lower(s.nick), q, 1, true) then
				ok = false
			end
			if ok then
				list[#list + 1] = Views.staffRow(save, s)
			end
		end
	end
	table.sort(list, function(a, b)
		return a.bestScore > b.bestScore
	end)
	for _, r in ipairs(list) do
		local s = save.staff[r.id]
		r.team = s.teamId and Views.teamRef(save, s.teamId) or nil
		r.shortlisted = save.staffShortlist[r.id] == true
	end
	return { rows = Util.slice(list, 1, 40), total = #list, nations = Views.nationList(), languages = Views.languageList(), roles = Config.STAFF_ROLES }
end

-- профиль специалиста
function Views.staffProfile(save, sid)
	local s = save.staff[sid]
	if not s then
		return nil
	end
	local team = userTeam(save)
	local row = Views.staffRow(save, s)
	local interests = {}
	for _, r in ipairs(Config.STAFF_ROLES) do
		interests[#interests + 1] = { role = r.id, name = r.name, v = s.interest[r.id] or 0 }
	end
	table.sort(interests, function(a, b)
		return a.v > b.v
	end)
	local skills = {}
	for _, sk in ipairs(Config.STAFF_SKILLS) do
		skills[#skills + 1] = { name = sk.name, v = math.floor(s.skills[sk.id]) }
	end
	local langs = {}
	for l, v in pairs(s.langs) do
		langs[#langs + 1] = { name = Config.LANGUAGES[l] or l, v = v }
	end
	table.sort(langs, function(a, b)
		return a.v > b.v
	end)
	save.staffShortlist = save.staffShortlist or {}
	local neg = save.staffNegs and save.staffNegs[sid]
	return {
		row = row,
		team = s.teamId and Views.teamRef(save, s.teamId) or nil,
		isOwn = s.teamId == team.id,
		interests = interests,
		skills = skills,
		langs = langs,
		rep = Config.reputationName(s.rep),
		history = s.history or {},
		shortlisted = save.staffShortlist[sid] == true,
		negotiating = neg ~= nil and not neg.blockedUntil,
		prefMentality = (s.skills.discipline or 10) >= 13 and "Строгий" or ((s.skills.motivation or 10) >= 13 and "Свободный" or "Сбалансированный"),
	}
end

function Views.staffNegotiation(save, sid)
	local s = save.staff[sid]
	local neg = save.staffNegs and save.staffNegs[sid]
	if not s or not neg then
		return nil
	end
	local d = Transfers.staffDemands(save, s)
	local interests = {}
	for _, r in ipairs(Config.STAFF_ROLES) do
		interests[#interests + 1] = { role = r.id, name = r.name, v = s.interest[r.id] or 0 }
	end
	table.sort(interests, function(a, b)
		return a.v > b.v
	end)
	return {
		sid = sid,
		nick = s.nick,
		row = Views.staffRow(save, s),
		patience = neg.patience,
		agreed = neg.agreed,
		pending = neg.pendingDay ~= nil,
		blocked = neg.blockedUntil ~= nil,
		message = neg.message,
		offer = neg.offer,
		feedback = neg.feedback,
		preference = {
			role = "Хочу должность «" .. Config.STAFF_ROLE_BY_ID[d.role].name .. "»",
			salary = "Зарплата важна для меня",
			expiry = "Хочу контракт до " .. Calendar.format(save.day + 365 * d.years),
		},
		interests = interests,
		roles = Config.STAFF_ROLES,
		day = save.day,
	}
end

function Views.finances(save)
	local team = userTeam(save)
	local b = Career.monthlyBreakdown(save, team)
	local sponsors = {}
	for _, s in ipairs(team.sponsors) do
		sponsors[#sponsors + 1] = { name = s.name, stars = s.stars, monthly = s.monthly, bonus = s.bonus, cond = s.cond and s.cond.text, paid = s.paid, ends = Calendar.format(s.endDay) }
	end
	local offers = {}
	for _, o in ipairs(save.sponsorOffers or {}) do
		offers[#offers + 1] = { id = o.id, name = o.name, stars = o.stars, monthly = o.monthly, bonus = o.bonus, cond = o.cond and o.cond.text, months = o.months, expires = Calendar.format(o.expires) }
	end
	local hist = {}
	for _, h in ipairs(save.finHistory or {}) do
		hist[#hist + 1] = { date = Calendar.formatShort(h.day), net = h.net, balance = h.balance }
	end
	local L = Ledger.year(save)
	local yIn, yOut = {}, {}
	for _, k in ipairs(Ledger.KEYS_IN) do
		yIn[#yIn + 1] = { name = k[2], v = L[k[1]] or 0 }
	end
	for _, k in ipairs(Ledger.KEYS_OUT) do
		yOut[#yOut + 1] = { name = k[2], v = L[k[1]] or 0 }
	end
	return {
		year = Calendar.yearOf(save.day),
		yearIn = yIn,
		yearOut = yOut,
		teamRep = Util.round(team.rep or 0, 0.5),
		branding = team.facilities.branding or 0,
		team = Views.teamRef(save, team.id),
		balance = team.balance,
		breakdown = b,
		sponsors = sponsors,
		offers = offers,
		maxSponsors = Career.maxSponsors(team),
		maxStars = Career.maxSponsorStars(team),
		history = hist,
		ownerMonthly = team.ownerMonthly,
	}
end

function Views.org(save, teamId)
	local team = save.teams[teamId or save.userTeamId]
	local roster = {}
	for _, pid in ipairs(team.roster) do
		roster[#roster + 1] = Views.playerRow(save, save.players[pid])
	end
	local staff = {}
	for _, r in ipairs(Config.STAFF_ROLES) do
		local s = team.staff[r.id] and save.staff[team.staff[r.id]]
		if s then
			staff[#staff + 1] = { id = s.id, roleName = r.name, nick = s.nick, stars = Gen.staffStars(s), salary = s.contract and s.contract.salary }
		end
	end
	local fac = {}
	for _, f in ipairs(Config.FACILITIES) do
		local lvl = team.facilities[f.id] or 0
		fac[#fac + 1] = { name = f.name, level = lvl, grade = Config.FACILITY_GRADES[lvl + 1] or "?" }
	end
	local recent = {}
	for _, r in ipairs(team.recent) do
		recent[#recent + 1] = { res = r.res, score = r.score, opp = Views.teamRef(save, r.opp), tour = r.tour, date = Calendar.formatShort(r.day) }
	end
	local hist = {}
	for _, h in ipairs(team.rankHistory or {}) do
		hist[#hist + 1] = { date = Calendar.formatShort(h.day), rank = h.rank }
	end
	local trophies = {}
	for _, t in ipairs(team.trophies) do
		trophies[#trophies + 1] = { name = t.name, date = Calendar.format(t.day) }
	end
	local country = Config.COUNTRY_BY_CODE[team.country]
	local peak = team.rank or 999
	for _, h in ipairs(team.rankHistory or {}) do
		peak = math.min(peak, h.rank)
	end
	local tours = {}
	for i = #save.tourOrder, 1, -1 do
		local tour = save.tours[save.tourOrder[i]]
		if Util.find(tour.teams, team.id) or tour.invites[team.id] == "accepted" then
			tours[#tours + 1] = { name = tour.name, prize = tour.prize, date = Calendar.formatShort(tour.startDay), status = tour.status, place = tour.placements[team.id] }
			if #tours >= 6 then
				break
			end
		end
	end
	local moves = {}
	for _, mv in ipairs(team.moves or {}) do
		moves[#moves + 1] = { date = Calendar.formatShort(mv.day), text = mv.text }
	end
	return {
		peakRank = peak,
		tournaments = tours,
		moves = moves,
		team = Views.teamRef(save, team.id),
		isUser = team.id == save.userTeamId,
		countryName = country and country.name,
		regionName = Config.REGION_BY_ID[team.region].name,
		rep = Config.reputationName(team.rep),
		points = team.points,
		rank = team.rank,
		roster = roster,
		staff = staff,
		facilities = fac,
		recent = recent,
		rankHistory = hist,
		trophies = trophies,
		fans = team.fans,
		balanceClass = (team.balance or 0) > 2000000 and "Богатая" or ((team.balance or 0) > 500000 and "Обеспеченная" or ((team.balance or 0) > 100000 and "Стабильная" or "Скромная")),
	}
end

function Views.facilities(save)
	local team = userTeam(save)
	local list = {}
	for _, f in ipairs(Config.FACILITIES) do
		local lvl = team.facilities[f.id] or 0
		list[#list + 1] = {
			id = f.id,
			name = f.name,
			effect = f.effect,
			level = lvl,
			maxLevel = f.maxLevel,
			grade = Config.FACILITY_GRADES[lvl + 1] or "?",
			bonus = f.id == "branding" and ("до " .. Util.round(Career.maxSponsorStars(team), 0.5) .. "★, слотов: " .. Career.maxSponsors(team)) or (f.id == "academy" and ("набор: " .. (lvl > 0 and (2 + lvl) or 0) .. " чел./год") or ("+" .. math.floor(lvl * f.per * 100) .. "%")),
			nextBonus = lvl < f.maxLevel and (f.id == "branding" and ("слотов: " .. (1 + math.floor((lvl + 1) / 3)) .. ", до " .. Util.round(Util.clamp(1 + (lvl + 1) * 0.5 + (team.rep or 0) * 0.3, 1, 5), 0.5) .. "★") or (f.id == "academy" and ("набор: " .. (2 + lvl + 1) .. " чел./год") or ("+" .. math.floor((lvl + 1) * f.per * 100) .. "%"))) or nil,
			nextGrade = Config.FACILITY_GRADES[lvl + 2],
			nextUpkeep = lvl < f.maxLevel and (lvl + 1) * f.upkeep or nil,
			upkeep = lvl * f.upkeep,
			cost = lvl < f.maxLevel and Career.upgradeCost(team, f.id) or nil,
		}
	end
	local academy = {}
	for _, pid in ipairs(team.academy or {}) do
		local p = save.players[pid]
		if p then
			academy[#academy + 1] = Views.playerRow(save, p)
		end
	end
	local head = team.staff.AcademyHead and save.staff[team.staff.AcademyHead]
	return { list = list, academy = academy, head = head and head.nick or nil, balance = team.balance }
end

function Views.tournaments(save)
	local uid = save.userTeamId
	local list = {}
	for i = #save.tourOrder, 1, -1 do
		local tour = save.tours[save.tourOrder[i]]
		local mine = Util.find(tour.teams, uid) ~= nil
		local include = mine or (tour.kind ~= "league" and tour.kind ~= "qual") or tour.div == 1 or tour.invites[uid] ~= nil
		if tour.kind == "qual" and not mine then
			local r = save.teams[uid].rank or 999
			include = tour.invites[uid] ~= nil or (r >= tour.band[1] and r <= tour.band[2])
		end
		if include then
			local elig = "Все"
			if tour.band then
				elig = tour.band[2] >= 999 and ("#" .. tour.band[1] .. "+") or ("#" .. tour.band[1] .. "–" .. tour.band[2])
			elseif tour.kind == "league" then
				elig = "Регион"
			end
			local conflict = (tour.status == "invite" and tour.invites[uid] ~= "accepted") and Tournaments.conflictFor(save, tour) or nil
			list[#list + 1] = {
				id = tour.id,
				name = tour.name,
				kind = tour.kind,
				tier = tour.tier,
				status = tour.status,
				start = Calendar.format(tour.startDay),
				dates = Calendar.formatShort(tour.startDay) .. " – " .. Calendar.formatShort(tour.endDay or tour.startDay),
				deadline = tour.deadline and Calendar.formatShort(tour.deadline) or nil,
				rep = Tournaments.reputation(tour),
				online = Tournaments.isOnline(tour),
				regionCode = tour.region,
				teamsCount = (#tour.teams > 0) and #tour.teams or (tour.kind == "qual" and 8 or 16),
				elig = elig,
				travelCost = Tournaments.travelCost(save, tour),
				fee = Tournaments.entryFee(tour),
				conflict = conflict and conflict.name or nil,
				startDay = tour.startDay,
				region = Config.REGION_BY_ID[tour.region] and Config.REGION_BY_ID[tour.region].name or "",
				prize = tour.prize,
				mine = mine,
				invite = tour.invites[uid],
				canRegister = tour.status == "invite" and (tour.invites[uid] ~= nil or tour.tier == 4 or (tour.kind == "qual" and save.teams[uid].rank and save.teams[uid].rank >= tour.band[1] and save.teams[uid].rank <= tour.band[2] and not (save.tours[tour.qualOf] and save.tours[tour.qualOf].invites[uid] ~= nil))),
				winner = tour.winner and save.teams[tour.winner] and save.teams[tour.winner].name or nil,
				travel = Config.TRAVEL[save.teams[uid].region][tour.region] or 0,
			}
		end
	end
	table.sort(list, function(a, b)
		local order = { running = 1, invite = 2, upcoming = 3, finished = 4 }
		if order[a.status] ~= order[b.status] then
			return order[a.status] < order[b.status]
		end
		if a.mine ~= b.mine then
			return a.mine
		end
		return a.startDay < b.startDay
	end)
	return { list = Util.slice(list, 1, 60) }
end

function Views.tournament(save, tourId)
	local tour = save.tours[tourId]
	if not tour then
		return nil
	end
	local matches = {}
	for _, m in ipairs(tour.matches) do
		local maps = {}
		for _, mp in ipairs(m.maps or {}) do
			maps[#maps + 1] = Maps.name(mp.map) .. " " .. mp.sa .. ":" .. mp.sb
		end
		matches[#matches + 1] = {
			date = Calendar.formatShort(m.day),
			a = Views.teamRef(save, m.a),
			b = Views.teamRef(save, m.b),
			done = m.done,
			score = m.score,
			winner = m.winner,
			label = m.label,
			stage = tostring(m.stage),
			bo = m.bo,
			maps = table.concat(maps, ", "),
		}
	end
	local standings = nil
	if tour.kind == "league" then
		standings = {}
		for i, r in ipairs(Tournaments.leagueStandings(tour)) do
			standings[i] = { team = Views.teamRef(save, r.id), w = r.w, l = r.l, rd = r.rd, p = r.p }
		end
	end
	local teams = {}
	for _, tid in ipairs(tour.teams) do
		teams[#teams + 1] = Views.teamRef(save, tid)
	end
	local placements = {}
	for tid, place in pairs(tour.placements) do
		placements[#placements + 1] = { team = Views.teamRef(save, tid), place = place }
	end
	table.sort(placements, function(a, b)
		return a.place < b.place
	end)
	return {
		id = tour.id,
		name = tour.name,
		kind = tour.kind,
		status = tour.status,
		prize = tour.prize,
		region = Config.REGION_BY_ID[tour.region] and Config.REGION_BY_ID[tour.region].name,
		start = Calendar.format(tour.startDay),
		matches = matches,
		standings = standings,
		teams = teams,
		placements = placements,
		invite = tour.invites[save.userTeamId],
		canRegister = tour.status == "invite" and (tour.invites[save.userTeamId] ~= nil or tour.tier == 4),
	}
end

function Views.rankings(save)
	local rows = {}
	for i, tid in ipairs(save.rankingOrder or {}) do
		local t = save.teams[tid]
		local lineup = Gen.lineup(save, t)
		local avg = 0
		for _, p in ipairs(lineup) do
			avg = avg + Gen.stars(p)
		end
		rows[#rows + 1] = {
			rank = i,
			id = t.id,
			name = t.name,
			short = t.short,
			color = t.color,
			region = Config.REGION_BY_ID[t.region].name,
			points = t.points,
			stars = #lineup > 0 and Util.round(avg / #lineup, 0.5) or 0,
			repStars = Util.round(t.rep or 0, 0.5),
			emblem = t.emblem,
			country = t.country,
			countryName = Config.COUNTRY_BY_CODE[t.country] and Config.COUNTRY_BY_CODE[t.country].name or t.country,
			regionCode = t.region,
			isUser = tid == save.userTeamId,
		}
	end
	return { rows = rows }
end

function Views.negotiation(save, pid)
	local p = save.players[pid]
	local neg = save.negotiations[pid]
	if not p or not neg then
		return nil
	end
	local team = userTeam(save)
	local d = Transfers.demands(save, p)
	local interest, reasons = Transfers.interest(save, p)
	local roster = {}
	for _, id in ipairs(team.roster) do
		local o = save.players[id]
		roster[#roster + 1] = { nick = o.nick, status = o.contract and Config.STATUS_NAME[o.contract.status] or "-" }
	end
	local importance = {
		status = d.status == "Star" and "Для меня важен статус звезды" or "Статус не очень важен",
		salary = "Зарплата важна для меня",
		expiry = "Хочу контракт примерно на " .. d.years .. " г.",
		igl = d.igl == "primary" and "Хочу быть основным капитаном" or (d.igl == "secondary" and "Могу помогать капитану" or "Не хочу быть капитаном"),
		sniper = d.sniper == "primary" and "Хочу быть основным снайпером" or (d.sniper == "secondary" and "Могу брать снайперку" or "Не снайпер"),
		bonus = "Бонус за подпись приветствуется",
	}
	local buy = save.buyouts and save.buyouts[pid]
	return {
		pid = pid,
		nick = p.nick,
		row = Views.playerRow(save, p),
		patience = neg.patience,
		agreed = neg.agreed,
		pending = neg.pendingDay ~= nil,
		blocked = neg.blockedUntil ~= nil,
		message = neg.message,
		offer = neg.offer,
		offerExpiry = Calendar.format(neg.offer.expiry),
		feedback = neg.feedback,
		importance = importance,
		interest = interest,
		reasons = reasons,
		roster = roster,
		isOwn = p.teamId == team.id,
		buyout = buy and buy.amount or 0,
		day = save.day,
		maxStars = Config.MAX_STARS,
		currentContract = p.contract and { salary = p.contract.salary, expiry = Calendar.format(p.contract.expiry), status = Config.STATUS_NAME[p.contract.status] } or nil,
	}
end

return Views

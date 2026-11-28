-- Main: сервер игры CLUTCH: Esports Manager
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Util = require(Shared.Util)
local Config = require(Shared.Config)
local Maps = require(Shared.Maps)

local Server = script.Parent
local Gen = require(Server.Gen)
local Career = require(Server.Career)
local Tournaments = require(Server.Tournaments)
local Transfers = require(Server.Transfers)
local LiveMatch = require(Server.LiveMatch)
local Views = require(Server.Views)
local News = require(Server.News)

---------------------------------------------------------------------
-- Remotes
---------------------------------------------------------------------
local remotes = ReplicatedStorage:FindFirstChild("Remotes")
if not remotes then
	remotes = Instance.new("Folder")
	remotes.Name = "Remotes"
	remotes.Parent = ReplicatedStorage
end
local Api = remotes:FindFirstChild("Api") or Instance.new("RemoteFunction")
Api.Name = "Api"
Api.Parent = remotes

---------------------------------------------------------------------
-- DataStore
---------------------------------------------------------------------
local store, scoreStore
local storeOk = pcall(function()
	store = DataStoreService:GetDataStore("ClutchCareer_v1")
	scoreStore = DataStoreService:GetOrderedDataStore("ClutchManagerScore_v1")
end)
if not storeOk then
	warn("[CLUTCH] DataStore недоступен (включите API Services в Studio). Прогресс не будет сохраняться.")
end

local sessions = {}

local function stripForSave(save)
	local copy = {}
	for k, v in pairs(save) do
		if k ~= "usedNicks" and k ~= "usedTeamNames" and k ~= "stopFlag" then
			copy[k] = v
		end
	end
	return copy
end

local function rebuildCaches(save)
	save.usedNicks = {}
	save.usedTeamNames = {}
	for _, p in pairs(save.players) do
		save.usedNicks[string.lower(p.nick)] = true
	end
	for _, s in pairs(save.staff) do
		save.usedNicks[string.lower(s.nick)] = true
	end
	for _, t in pairs(save.teams) do
		save.usedTeamNames[t.name] = true
	end
	save.inbox = save.inbox or {}
	save.known = save.known or {}
	save.shortlist = save.shortlist or {}
	save.scouting = save.scouting or {}
	save.negotiations = save.negotiations or {}
	Tournaments.updateRanking(save)
end

local SLOTS = 3

local function slotKey(player, slot)
	return "u_" .. player.UserId .. "_" .. tostring(slot)
end

local function defaultProfile()
	return { slots = {}, last = nil, settings = { speed = 4, scale = 100, bubbles = true }, best = 0 }
end

local function loadProfile(player)
	if not store then
		return defaultProfile()
	end
	local ok, data = pcall(function()
		return store:GetAsync("p_" .. player.UserId)
	end)
	if ok and type(data) == "table" then
		data.slots = data.slots or {}
		data.settings = data.settings or defaultProfile().settings
		return data
	end
	local prof = defaultProfile()
	-- миграция старого единственного сохранения в слот 1
	local okL, legacy = pcall(function()
		return store:GetAsync("u_" .. player.UserId)
	end)
	if okL and type(legacy) == "table" and legacy.version == Config.SAVE_VERSION then
		pcall(function()
			store:SetAsync(slotKey(player, 1), legacy)
		end)
		local t = legacy.teams[legacy.userTeamId]
		prof.slots.s1 = { team = t and t.name or "?", day = legacy.day, manager = (legacy.manager and legacy.manager.name) or "Менеджер" }
		prof.last = 1
	end
	return prof
end

local function writeProfile(player, session)
	if not store or not session.profile then
		return
	end
	pcall(function()
		store:SetAsync("p_" .. player.UserId, session.profile)
	end)
end

local function loadSave(player, slot)
	if not store then
		return nil
	end
	local ok, data = pcall(function()
		return store:GetAsync(slotKey(player, slot))
	end)
	if ok and type(data) == "table" and data.version == Config.SAVE_VERSION then
		rebuildCaches(data)
		return data
	end
	if not ok then
		warn("[CLUTCH] Ошибка загрузки: ", data)
	end
	return nil
end

local function slotSummary(save)
	local t = save.teams[save.userTeamId]
	return {
		team = t.name,
		short = t.short,
		color = t.color,
		emblem = t.emblem,
		rank = t.rank,
		day = save.day,
		date = require(Shared.Calendar).format(save.day),
		manager = save.manager.name or "Менеджер",
		score = math.floor(save.manager.score or 0),
		fired = save.manager.fired == true,
	}
end

local function writeSave(player, session)
	if not session or not session.save then
		return
	end
	local slot = session.slot or 1
	session.profile = session.profile or defaultProfile()
	session.profile.slots["s" .. slot] = slotSummary(session.save)
	session.profile.last = slot
	local score = math.floor(session.save.manager.score or 0)
	session.profile.best = math.max(session.profile.best or 0, score)
	if not store then
		return
	end
	local data = stripForSave(session.save)
	local ok, err = pcall(function()
		store:SetAsync(slotKey(player, slot), data)
	end)
	if not ok then
		warn("[CLUTCH] Ошибка сохранения: ", err)
	else
		session.dirty = false
	end
	writeProfile(player, session)
	if scoreStore then
		local best = session.profile.best
		pcall(function()
			scoreStore:SetAsync(tostring(player.UserId), best)
		end)
	end
end

local function deleteSlot(player, session, slot)
	session.profile.slots["s" .. slot] = nil
	if session.profile.last == slot then
		session.profile.last = nil
	end
	if store then
		pcall(function()
			store:RemoveAsync(slotKey(player, slot))
		end)
	end
	writeProfile(player, session)
end

---------------------------------------------------------------------
-- Глобальный рейтинг менеджеров
---------------------------------------------------------------------
local leaderboardCache = { t = 0, rows = {} }
local nameCache = {}

local function getLeaderboard()
	if os.clock() - leaderboardCache.t < 60 and #leaderboardCache.rows > 0 then
		return leaderboardCache.rows
	end
	local rows = {}
	if scoreStore then
		local ok, pages = pcall(function()
			return scoreStore:GetSortedAsync(false, 50)
		end)
		if ok and pages then
			for i, entry in ipairs(pages:GetCurrentPage()) do
				local uid = tonumber(entry.key)
				local name = nameCache[uid]
				if not name and uid then
					local okN, n = pcall(function()
						return Players:GetNameFromUserIdAsync(uid)
					end)
					name = okN and n or ("Игрок " .. tostring(uid))
					nameCache[uid] = name
				end
				rows[#rows + 1] = { rank = i, name = name or "?", score = entry.value }
			end
		end
	end
	leaderboardCache = { t = os.clock(), rows = rows }
	return rows
end

---------------------------------------------------------------------
-- Действия
---------------------------------------------------------------------
local function getSession(player)
	local s = sessions[player]
	if not s then
		s = { dirty = false }
		sessions[player] = s
	end
	return s
end

local function requireSave(session)
	if not session.save then
		error("Нет активной карьеры")
	end
	return session.save
end

local function userTeam(save)
	return save.teams[save.userTeamId]
end

local handlers = {}
local sanitizeName
local sanitizeManager

local function profileView(session)
	local slots = {}
	for i = 1, SLOTS do
		local sm = session.profile.slots["s" .. i]
		slots[i] = { slot = i, empty = sm == nil, info = sm }
	end
	return { slots = slots, last = session.profile.last, settings = session.profile.settings, best = session.profile.best or 0 }
end

handlers.init = function(player, session)
	if not session.profile then
		session.profile = loadProfile(player)
	end
	local out = { storeOk = store ~= nil, title = Config.GAME_TITLE, profile = profileView(session) }
	if session.save then
		out.header = Views.header(session.save)
	end
	return out
end

handlers.profile = function(_, session)
	return profileView(session)
end

handlers.loadSlot = function(player, session, args)
	local slot = math.clamp(math.floor(tonumber(args.slot) or 1), 1, SLOTS)
	if session.save and session.slot then
		writeSave(player, session)
	end
	local save = loadSave(player, slot)
	if not save then
		error("Сохранение не найдено")
	end
	session.save = save
	session.slot = slot
	session.live = nil
	session.profile.last = slot
	return Views.header(save)
end

handlers.deleteSlot = function(player, session, args)
	local slot = math.clamp(math.floor(tonumber(args.slot) or 1), 1, SLOTS)
	if session.slot == slot then
		session.save = nil
		session.slot = nil
	end
	deleteSlot(player, session, slot)
	return profileView(session)
end

handlers.toMenu = function(player, session)
	if session.save then
		if session.live and not session.live.finalized then
			pcall(LiveMatch.finalize, session.save, session.live)
		end
		writeSave(player, session)
	end
	session.save = nil
	session.live = nil
	return profileView(session)
end

handlers.setSettings = function(player, session, args)
	local st = session.profile.settings
	local sp = tonumber(args.speed)
	if sp and (sp == 1 or sp == 2 or sp == 4 or sp == 8 or sp == 16) then
		st.speed = sp
	end
	local sc = tonumber(args.scale)
	if sc and sc >= 70 and sc <= 130 then
		st.scale = math.floor(sc)
	end
	if args.bubbles ~= nil then
		st.bubbles = args.bubbles == true
	end
	if args.highlights ~= nil then
		st.highlights = args.highlights == true
	end
	writeProfile(player, session)
	return st
end

-- предпросмотр мира для выбора команды
handlers.preview = function(player, session)
	if not session.preview then
		local seed = math.floor(os.time() % 1000000) + player.UserId % 1000
		session.previewSeed = seed
		session.preview = Gen.createWorld(seed)
		Tournaments.updateRanking(session.preview)
	end
	local save = session.preview
	local rows = {}
	for i, tid in ipairs(save.rankingOrder) do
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
			emblem = t.emblem,
			region = Config.REGION_BY_ID[t.region].name,
			regionId = t.region,
			country = t.country,
			stars = Util.round(avg / math.max(1, #lineup), 0.5),
			balance = t.balance,
			points = t.points,
			rep = Config.reputationName(t.rep),
			repStars = Util.round(t.rep or 0, 0.5),
			difficulty = i <= 16 and "Элита" or (i <= 40 and "Профи" or (i <= 80 and "Полупрофи" or "Любители")),
		}
	end
	local countries = {}
	for _, c in ipairs(Config.COUNTRIES) do
		countries[#countries + 1] = { code = c.code, name = c.name, region = Config.REGION_BY_ID[c.region].name }
	end
	return { teams = rows, countries = countries }
end

handlers.previewTeam = function(player, session, args)
	local save = session.preview
	if not save then
		return nil
	end
	local t = save.teams[args.teamId]
	if not t then
		return nil
	end
	local roster = {}
	for _, pid in ipairs(t.roster) do
		local p = save.players[pid]
		roster[#roster + 1] = { id = p.id, nick = p.nick, country = p.country, age = p.age, stars = Gen.stars(p), pot = Gen.potStars(p) }
	end
	local staff = {}
	for _, r in ipairs(Config.STAFF_ROLES) do
		local sid = t.staff[r.id]
		if sid then
			local st = save.staff[sid]
			staff[#staff + 1] = { nick = st.nick, role = r.name, stars = Gen.staffStars(st), id = st.id }
		end
	end
	local country = Config.COUNTRY_BY_CODE[t.country]
	local fin = t.balance > 2000000 and "Богатая" or (t.balance > 500000 and "Обеспеченная" or (t.balance > 100000 and "Стабильная" or "Скромная"))
	return {
		name = t.name,
		short = t.short,
		color = t.color,
		emblem = t.emblem,
		roster = roster,
		staff = staff,
		balance = t.balance,
		rank = t.rank,
		points = t.points,
		region = Config.REGION_BY_ID[t.region].name,
		country = t.country,
		countryName = country and country.name or t.country,
		rep = Config.reputationName(t.rep),
		finance = fin,
		status = (t.rank or 999) <= 40 and "Профессиональная" or ((t.rank or 999) <= 80 and "Полупрофессиональная" or "Любительская"),
	}
end

-- название организации: обрезка, проверка UTF-8 и фильтр Roblox
sanitizeName = function(player, raw)
	local name = tostring(raw or ""):gsub("[%c]", "")
	name = name:match("^%s*(.-)%s*$") or ""
	if utf8.len(name) == nil then
		name = name:gsub("[\128-\255]", "")
	end
	if (utf8.len(name) or 0) > 24 then
		name = name:sub(1, utf8.offset(name, 25) - 1)
	end
	if (utf8.len(name) or 0) < 2 then
		return "My Esports"
	end
	local ok, filtered = pcall(function()
		local result = TextService:FilterStringAsync(name, player.UserId)
		return result:GetNonChatStringForBroadcastAsync()
	end)
	if ok and type(filtered) == "string" and #filtered > 0 then
		return filtered
	end
	return "My Esports"
end

-- профиль менеджера: имя, нация, аватар, навыки (сумма ограничена пресетом)
local PRESET_TOTAL = { great = 105, good = 87, average = 70, poor = 52, bad = 35 }
sanitizeManager = function(player, m)
	m = type(m) == "table" and m or {}
	local preset = PRESET_TOTAL[m.preset] and m.preset or "average"
	local skills, total = {}, 0
	for _, sk in ipairs(Config.STAFF_SKILLS) do
		local v = math.clamp(math.floor(tonumber(type(m.skills) == "table" and m.skills[sk.id] or 10) or 10), 1, 20)
		skills[sk.id] = v
		total = total + v
	end
	local cap = PRESET_TOTAL[preset]
	if total > cap then
		-- урезаем пропорционально, если клиент прислал больше допустимого
		for id, v in pairs(skills) do
			skills[id] = math.max(1, math.floor(v * cap / total))
		end
	end
	local av = type(m.avatar) == "table" and m.avatar or {}
	local avatar = {}
	for _, k in ipairs({ "skin", "hair", "hairColor", "eyes", "nose", "mouth", "beard", "shirt" }) do
		avatar[k] = math.clamp(math.floor(tonumber(av[k]) or 1), 0, 8)
	end
	local name = m.name and sanitizeName(player, m.name) or player.Name
	if name == "My Esports" then
		name = player.Name
	end
	local nation = Config.COUNTRY_BY_CODE[m.nation or ""] and m.nation or nil
	return { name = name, nation = nation, avatar = avatar, skills = skills, preset = preset }
end

handlers.newCareer = function(player, session, args)
	local seed = session.previewSeed or math.floor(os.time() % 1000000)
	local opts
	if args.mode == "custom" then
		local name = sanitizeName(player, args.name)
		local short = tostring(args.short or ""):gsub("[^%w]", ""):sub(1, 4)
		if #short < 2 then
			short = "ORG"
		end
		opts = { mode = "custom", name = name, short = short, country = args.country, emblem = args.emblem }
	else
		opts = { mode = "team", teamId = args.teamId }
	end
	opts.manager = sanitizeManager(player, args.manager)
	session.slot = math.clamp(math.floor(tonumber(args.slot) or 1), 1, SLOTS)
	session.save = Career.newCareer(seed, opts)
	session.preview = nil
	session.live = nil
	session.dirty = true
	writeSave(player, session)
	return Views.header(session.save)
end

handlers.restartCareer = function(player, session)
	if session.slot then
		deleteSlot(player, session, session.slot)
	end
	session.save = nil
	session.live = nil
	session.preview = nil
	return profileView(session)
end

handlers.header = function(_, session)
	return Views.header(requireSave(session))
end
handlers.home = function(_, session)
	return Views.home(requireSave(session))
end
handlers.squad = function(_, session)
	return Views.squad(requireSave(session))
end
handlers.player = function(_, session, args)
	return Views.player(requireSave(session), args.pid)
end
handlers.tactics = function(_, session, args)
	return Views.tactics(requireSave(session), args and args.mapId)
end
handlers.practice = function(_, session)
	return Views.practice(requireSave(session))
end
handlers.staff = function(_, session)
	return Views.staff(requireSave(session))
end
handlers.scouting = function(_, session, args)
	return Views.scouting(requireSave(session), args)
end
handlers.finances = function(_, session)
	return Views.finances(requireSave(session))
end
handlers.org = function(_, session, args)
	return Views.org(requireSave(session), args and args.teamId)
end
handlers.facilities = function(_, session)
	return Views.facilities(requireSave(session))
end
handlers.tournaments = function(_, session)
	return Views.tournaments(requireSave(session))
end
handlers.tournament = function(_, session, args)
	return Views.tournament(requireSave(session), args.tourId)
end
handlers.rankings = function(_, session)
	return Views.rankings(requireSave(session))
end
handlers.leaderboard = function(player, session)
	local rows = getLeaderboard()
	local own = session.save and math.floor(session.save.manager.score or 0) or 0
	return { rows = rows, own = own, best = math.max(own, (session.profile and session.profile.best) or 0) }
end
handlers.board = function(_, session)
	return Career.Board.view(requireSave(session))
end
handlers.commitGoals = function(_, session, args)
	local ok, err = Career.Board.commit(requireSave(session), args.level == "high" and "high" or "regular")
	return { ok = ok, err = err }
end
handlers.negotiation = function(_, session, args)
	return Views.negotiation(requireSave(session), args.pid)
end

-- ход времени
handlers.continue = function(player, session)
	local save = requireSave(session)
	if session.live and not session.live.finalized then
		return { result = "match" }
	end
	local r = Career.continue(save)
	session.dirty = true
	session.daysSinceSave = (session.daysSinceSave or 0) + 1
	if session.daysSinceSave >= 14 then
		session.daysSinceSave = 0
		task.spawn(writeSave, player, session)
	end
	return { result = r, header = Views.header(save) }
end

handlers.readNews = function(_, session, args)
	local save = requireSave(session)
	for _, it in ipairs(save.inbox) do
		if it.id == args.id or args.all then
			it.read = true
		end
	end
	return true
end

handlers.invite = function(_, session, args)
	local save = requireSave(session)
	local ok, err = Tournaments.respondInvite(save, args.tourId, args.accept)
	if ok then
		for _, it in ipairs(save.inbox) do
			if it.action and it.action.tourId == args.tourId then
				it.done = true
				it.read = true
			end
		end
	end
	session.dirty = true
	return { ok = ok, err = err }
end

handlers.bid = function(_, session, args)
	local save = requireSave(session)
	local ok, err = Career.respondBid(save, args.bidId, args.accept)
	for _, it in ipairs(save.inbox) do
		if it.action and it.action.bidId == args.bidId then
			it.done = true
			it.read = true
		end
	end
	return { ok = ok, err = err }
end

-- тактика
handlers.setSlot = function(_, session, args)
	local save = requireSave(session)
	local team = userTeam(save)
	local mt = Gen.ensureMapTactics(save, team, args.mapId)
	local side = args.side == "att" and mt.att or mt.def
	local idx = Util.find(team.roster, args.pid)
	if not idx or idx > 5 then
		return false
	end
	local current = side[args.slot]
	for slotId, pid in pairs(side) do
		if pid == args.pid then
			side[slotId] = current
		end
	end
	side[args.slot] = args.pid
	return true
end

handlers.setSitePref = function(_, session, args)
	local save = requireSave(session)
	local mt = Gen.ensureMapTactics(save, userTeam(save), args.mapId)
	if Util.find(Config.SITE_PREF, args.value) then
		mt.sitePref = args.value
	end
	return true
end

handlers.setTactic = function(_, session, args)
	local save = requireSave(session)
	local tac = userTeam(save).tactics
	local key, value = args.key, args.value
	if key == "mentality" and Util.find(Config.MENTALITY, value) then
		tac.mentality = value
	elseif key == "pushing" or key == "stack" or key == "defForce" then
		if Util.find(Config.FREQ, value) then
			local k = key == "defForce" and "forceBuy" or key
			tac.defense[k] = value
		end
	elseif key == "pace" and Util.find(Config.PACE, value) then
		tac.attack.pace = value
	elseif key == "attForce" and Util.find(Config.FREQ, value) then
		tac.attack.forceBuy = value
	elseif key == "spread" and Util.find(Config.SPREAD, value) then
		tac.attack.spread = value
	end
	return true
end

-- пользовательская точка на карте для слота
handlers.setSpot = function(_, session, args)
	local save = requireSave(session)
	local team = userTeam(save)
	local mt = Gen.ensureMapTactics(save, team, args.mapId)
	local m = Maps.get(args.mapId)
	local key = args.side == "att" and "attSpots" or "defSpots"
	mt[key] = mt[key] or {}
	if args.node == nil then
		mt[key][args.slot] = nil
	elseif m and m.nodes[args.node] then
		mt[key][args.slot] = args.node
	end
	return true
end

handlers.resetSpots = function(_, session, args)
	local save = requireSave(session)
	local mt = Gen.ensureMapTactics(save, userTeam(save), args.mapId)
	mt.defSpots = nil
	mt.attSpots = nil
	return true
end

-- стратегии карты
handlers.addStrat = function(_, session, args)
	local save = requireSave(session)
	local mt = Gen.ensureMapTactics(save, userTeam(save), args.mapId)
	mt.strats = mt.strats or { t = {}, ct = {} }
	local w = tonumber(args.weight) or 2
	if w ~= 1 and w ~= 2 and w ~= 4 then
		w = 2
	end
	if args.side == "t" then
		if #mt.strats.t >= 6 then
			return { ok = false, err = "Максимум 6 стратегий в атаке" }
		end
		local site = args.site == "B" and "B" or "A"
		local okStyle = { exec = true, rush = true, fake = true, slow = true }
		local style = okStyle[args.style] and args.style or "exec"
		mt.strats.t[#mt.strats.t + 1] = { site = site, style = style, weight = w }
	else
		if #mt.strats.ct >= 6 then
			return { ok = false, err = "Максимум 6 стратегий в защите" }
		end
		local okSetup = { default = true, stackA = true, stackB = true, push = true, retake = true }
		mt.strats.ct[#mt.strats.ct + 1] = { setup = okSetup[args.setup] and args.setup or "default", weight = w }
	end
	return { ok = true }
end

handlers.removeStrat = function(_, session, args)
	local save = requireSave(session)
	local mt = Gen.ensureMapTactics(save, userTeam(save), args.mapId)
	local list = mt.strats and (args.side == "t" and mt.strats.t or mt.strats.ct)
	local i = tonumber(args.index)
	if list and i and list[i] then
		table.remove(list, i)
	end
	return { ok = true }
end

handlers.setRole = function(_, session, args)
	local save = requireSave(session)
	local team = userTeam(save)
	local idx = Util.find(team.roster, args.pid)
	if not idx or idx > 5 then
		return { ok = false, err = "Роль можно дать только игроку основного состава" }
	end
	local t = team.tactics
	if args.role == "igl" or args.role == "sniper" then
		t[args.role] = args.pid
		-- основная роль снимает игрока со второстепенной
		local sec = args.role .. "2"
		if t[sec] == args.pid then
			t[sec] = nil
		end
	elseif args.role == "igl2" or args.role == "sniper2" then
		local main = args.role == "igl2" and "igl" or "sniper"
		if t[main] == args.pid then
			return false
		end
		t[args.role] = args.pid
	end
	return true
end

handlers.clearRole = function(_, session, args)
	local team = userTeam(requireSave(session))
	if args.role == "igl2" or args.role == "sniper2" then
		team.tactics[args.role] = nil
	end
	return true
end

handlers.setLanguage = function(_, session, args)
	local team = userTeam(requireSave(session))
	if args.code == nil or args.code == "auto" then
		team.language = nil
	elseif Config.LANGUAGES[args.code] then
		team.language = args.code
	end
	return true
end

handlers.copyTactics = function(_, session, args)
	local save = requireSave(session)
	local team = userTeam(save)
	local src = Gen.ensureMapTactics(save, team, args.mapId)
	for _, mid in ipairs(Maps.IDS) do
		if mid ~= args.mapId then
			local mt = Gen.ensureMapTactics(save, team, mid)
			if args.side == "att" then
				mt.att = Util.copy(src.att)
			else
				mt.def = Util.copy(src.def)
			end
		end
	end
	return true
end

handlers.autoTactics = function(_, session, args)
	local save = requireSave(session)
	local team = userTeam(save)
	team.tactics.maps[args.mapId] = nil
	Gen.ensureMapTactics(save, team, args.mapId)
	return true
end

handlers.swapRoster = function(_, session, args)
	local save = requireSave(session)
	local team = userTeam(save)
	local i, j = tonumber(args.i), tonumber(args.j)
	if not i or not j or not team.roster[i] or not team.roster[j] or i == j then
		return false
	end
	local a, b = team.roster[i], team.roster[j]
	team.roster[i], team.roster[j] = b, a
	if (i <= 5) ~= (j <= 5) then
		local out = (i <= 5) and a or b
		local inn = (i <= 5) and b or a
		for _, mt in pairs(team.tactics.maps) do
			for slot, pid in pairs(mt.def) do
				if pid == out then
					mt.def[slot] = inn
				end
			end
			for slot, pid in pairs(mt.att) do
				if pid == out then
					mt.att[slot] = inn
				end
			end
		end
		if team.tactics.igl == out then
			team.tactics.igl = inn
		end
		if team.tactics.sniper == out then
			team.tactics.sniper = inn
		end
		team.cohesion = team.cohesion * 0.95
		local pin, pout = save.players[inn], save.players[out]
		News.add(save, pin.nick .. " переведён в основной состав", "Подтверждаю: " .. pin.nick .. " теперь в основном составе и будет играть матчи.", { kind = "info", sender = "Команда" })
		News.add(save, pout.nick .. " переведён в запас", "Подтверждаю: " .. pout.nick .. " переведён в запас и больше не играет в основе.", { kind = "info", sender = "Команда" })
	end
	return true
end

handlers.setPractice = function(_, session, args)
	local save = requireSave(session)
	local pr = save.practice
	if args.intensity and (args.intensity == "Low" or args.intensity == "Normal" or args.intensity == "High") then
		pr.intensity = args.intensity
	end
	if type(args.focus) == "table" then
		for _, p in ipairs(Config.PRACTICE) do
			local v = tonumber(args.focus[p.id])
			if v then
				pr.focus[p.id] = Util.clamp(math.floor(v), 0, 3)
			end
		end
	end
	if type(args.schedule) == "table" and #args.schedule == 7 then
		local okIds = { mechanics = true, mental = true, maps = true, cohesion = true, rest = true }
		local sched = {}
		for d = 1, 7 do
			local day = args.schedule[d]
			sched[d] = {}
			for k = 1, 3 do
				local v = type(day) == "table" and day[k] or nil
				sched[d][k] = okIds[v] and v or "rest"
			end
		end
		pr.schedule = sched
	end
	if args.preset and Config.PRACTICE_PRESET_BY_ID[args.preset] then
		pr.schedule = Util.deepCopy(Config.PRACTICE_PRESET_BY_ID[args.preset].week)
	end
	if args.auto ~= nil then
		pr.auto = args.auto == true
	end
	if type(args.maps) == "table" then
		local maps = {}
		for _, mid in ipairs(args.maps) do
			if Maps.BY_ID[mid] and not Util.find(maps, mid) and #maps < 3 then
				maps[#maps + 1] = mid
			end
		end
		pr.maps = maps
	end
	return true
end

-- персонал / скаутинг
handlers.hireStaff = function(_, session, args)
	local ok, err = Transfers.hireStaff(requireSave(session), args.sid, args.role)
	return { ok = ok, err = err }
end
handlers.fireStaff = function(_, session, args)
	local ok, err = Transfers.fireStaff(requireSave(session), args.sid)
	return { ok = ok, err = err }
end
handlers.scout = function(_, session, args)
	local ok, err = Career.startScouting(requireSave(session), args.pid)
	return { ok = ok, err = err }
end
handlers.cancelScout = function(_, session, args)
	return { ok = Career.cancelScouting(requireSave(session), args.pid) }
end
handlers.shortlist = function(_, session, args)
	local save = requireSave(session)
	if save.shortlist[args.pid] then
		save.shortlist[args.pid] = nil
	else
		save.shortlist[args.pid] = true
	end
	return { ok = true, on = save.shortlist[args.pid] == true }
end

-- переговоры
handlers.negStart = function(_, session, args)
	local ok, res = Transfers.start(requireSave(session), args.pid)
	if not ok then
		return { ok = false, err = res }
	end
	return { ok = true }
end
handlers.negSuggest = function(_, session, args)
	local save = requireSave(session)
	local ok, err = Transfers.suggest(save, args.pid, args.offer or {})
	if not ok then
		return { ok = false, err = err }
	end
	return { ok = true, view = Views.negotiation(save, args.pid) }
end
handlers.negConfirm = function(_, session, args)
	local ok, err = Transfers.confirm(requireSave(session), args.pid)
	session.dirty = true
	return { ok = ok, err = err }
end
handlers.sign = function(_, session, args)
	local ok, res = Transfers.respondSign(requireSave(session), args.kind == "staff" and "staff" or "player", args.id, args.accept == true)
	session.dirty = true
	if not ok then
		return { ok = false, err = res }
	end
	return { ok = true, summary = res }
end
handlers.prematchReport = function(_, session, args)
	return Views.prematchReport(requireSave(session), args.tourId, args.matchId)
end
handlers.scoutStaff = function(_, session, args)
	return Views.scoutStaff(requireSave(session), args)
end
handlers.staffProfile = function(_, session, args)
	return Views.staffProfile(requireSave(session), args.sid)
end
handlers.staffNegotiation = function(_, session, args)
	return Views.staffNegotiation(requireSave(session), args.sid)
end
handlers.staffShortlist = function(_, session, args)
	local save = requireSave(session)
	save.staffShortlist = save.staffShortlist or {}
	if save.staffShortlist[args.sid] then
		save.staffShortlist[args.sid] = nil
	else
		save.staffShortlist[args.sid] = true
	end
	return { ok = true, on = save.staffShortlist[args.sid] == true }
end
handlers.staffNegStart = function(_, session, args)
	local ok, res = Transfers.staffStart(requireSave(session), args.sid)
	return { ok = ok, err = not ok and res or nil }
end
handlers.staffNegSuggest = function(_, session, args)
	local save = requireSave(session)
	local ok, err = Transfers.staffSuggest(save, args.sid, args.offer or {})
	if not ok then
		return { ok = false, err = err }
	end
	return { ok = true }
end
handlers.staffNegConfirm = function(_, session, args)
	local ok, err = Transfers.staffConfirm(requireSave(session), args.sid)
	return { ok = ok, err = err }
end
handlers.staffNegWithdraw = function(_, session, args)
	Transfers.staffWithdraw(requireSave(session), args.sid)
	return { ok = true }
end
handlers.negWithdraw = function(_, session, args)
	Transfers.withdraw(requireSave(session), args.pid)
	return { ok = true }
end
handlers.buyout = function(_, session, args)
	local ok, res = Transfers.offerBuyout(requireSave(session), args.pid, args.amount)
	if not ok then
		return { ok = false, err = res }
	end
	return { ok = true, accepted = res.accepted, message = res.message, ask = res.ask }
end
handlers.release = function(_, session, args)
	local ok, err = Transfers.release(requireSave(session), args.pid)
	return { ok = ok, err = err }
end
handlers.setStatus = function(_, session, args)
	local ok, err = Transfers.setStatus(requireSave(session), args.pid, args.status)
	return { ok = ok, err = err }
end

-- финансы / инфраструктура
handlers.sponsorAccept = function(_, session, args)
	local ok, err = Career.acceptSponsor(requireSave(session), args.id)
	return { ok = ok, err = err }
end
handlers.sponsorDecline = function(_, session, args)
	return { ok = Career.declineSponsor(requireSave(session), args.id) }
end
handlers.upgrade = function(_, session, args)
	local ok, err = Career.upgradeFacility(requireSave(session), args.id)
	return { ok = ok, err = err }
end
handlers.downgrade = function(_, session, args)
	local ok, err = Career.downgradeFacility(requireSave(session), args.id)
	return { ok = ok, err = err }
end
handlers.academyPromote = function(_, session, args)
	local ok, err = Career.promoteAcademy(requireSave(session), args.pid)
	return { ok = ok, err = err }
end
handlers.academyRelease = function(_, session, args)
	local ok, err = Career.releaseAcademy(requireSave(session), args.pid)
	return { ok = ok, err = err }
end

-- матч
local function preMatch(save, live)
	local tour = save.tours[live.tourId]
	local m
	for _, mm in ipairs(tour.matches) do
		if mm.id == live.matchId then
			m = mm
		end
	end
	local user = userTeam(save)
	local opp = save.teams[live.oppId]
	local function lineupView(team)
		local r = {}
		for _, p in ipairs(Gen.lineup(save, team)) do
			r[#r + 1] = { nick = p.nick, stars = Gen.stars(p), energy = math.floor(p.energy or 0), country = p.country }
		end
		return r
	end
	local pd = LiveMatch.preData(save, live)
	return {
		pre = pd,
		tour = tour.name,
		label = m and m.label or "",
		bo = live.bo,
		user = Views.teamRef(save, user.id),
		opp = Views.teamRef(save, opp.id),
		userLineup = lineupView(user),
		oppLineup = lineupView(opp),
		veto = LiveMatch.vetoState(save, live),
		phase = live.phase,
		seriesScore = LiveMatch.seriesScore(live),
		results = Util.map(live.results, function(r)
			return { map = r.map, mapName = Maps.name(r.map), user = r.user, opp = r.opp }
		end),
	}
end

handlers.matchStart = function(_, session)
	local save = requireSave(session)
	if not session.live or session.live.finalized then
		session.live = LiveMatch.create(save)
	end
	if not session.live then
		return nil
	end
	return preMatch(save, session.live)
end

handlers.veto = function(_, session, args)
	local save = requireSave(session)
	if not session.live then
		return { ok = false, err = "Нет матча" }
	end
	local ok, err = LiveMatch.veto(save, session.live, args.mapId)
	return { ok = ok, err = err, pre = preMatch(save, session.live) }
end

handlers.mapStart = function(_, session)
	local save = requireSave(session)
	if not session.live then
		return nil
	end
	return LiveMatch.startMap(save, session.live)
end

handlers.round = function(_, session, args)
	local save = requireSave(session)
	if not session.live then
		return nil
	end
	return LiveMatch.playRound(save, session.live, args and args.calls)
end

handlers.timeout = function(_, session)
	local save = requireSave(session)
	if not session.live then
		return { ok = false }
	end
	local ok, res = LiveMatch.timeout(save, session.live)
	return { ok = ok, left = ok and res or nil, err = not ok and res or nil }
end

handlers.pepTalk = function(_, session, args)
	local save = requireSave(session)
	if not session.live then
		return nil
	end
	if args and args.option then
		local ok, res = LiveMatch.pepTalk(save, session.live, args.option)
		return { ok = ok, err = not ok and res or nil, data = ok and res or LiveMatch.pepOptions(save, session.live) }
	end
	return { ok = true, data = LiveMatch.pepOptions(save, session.live) }
end
handlers.matchOverview = function(_, session)
	local save = requireSave(session)
	if not session.live then
		return nil
	end
	return LiveMatch.overview(save, session.live)
end
handlers.matchReport = function(_, session, args)
	return Views.matchReport(requireSave(session), args and args.id)
end
handlers.simMap = function(_, session)
	local save = requireSave(session)
	if not session.live then
		return nil
	end
	return LiveMatch.simMap(save, session.live)
end

handlers.matchPre = function(_, session)
	local save = requireSave(session)
	if not session.live then
		return nil
	end
	return preMatch(save, session.live)
end

handlers.matchFinish = function(player, session)
	local save = requireSave(session)
	if not session.live then
		return nil
	end
	local summary = LiveMatch.finalize(save, session.live)
	session.live = nil
	session.dirty = true
	task.spawn(writeSave, player, session)
	return { summary = summary, header = Views.header(save) }
end

handlers.save = function(player, session)
	writeSave(player, session)
	return true
end

Api.OnServerInvoke = function(player, action, args)
	local session = getSession(player)
	if not session.profile and action ~= "init" then
		session.profile = loadProfile(player)
	end
	local h = handlers[action]
	if not h then
		return { ok = false, err = "Неизвестное действие: " .. tostring(action) }
	end
	if type(args) ~= "table" then
		args = {}
	end
	local ok, res = pcall(h, player, session, args)
	if not ok then
		warn("[CLUTCH] Ошибка в действии ", action, ": ", res)
		return { ok = false, err = tostring(res) }
	end
	return { ok = true, data = res }
end

---------------------------------------------------------------------
-- Жизненный цикл
---------------------------------------------------------------------
Players.PlayerRemoving:Connect(function(player)
	local session = sessions[player]
	if session and session.save then
		if session.live and not session.live.finalized then
			pcall(LiveMatch.finalize, session.save, session.live)
		end
		writeSave(player, session)
	end
	sessions[player] = nil
end)

game:BindToClose(function()
	for player, session in pairs(sessions) do
		if session.save then
			if session.live and not session.live.finalized then
				pcall(LiveMatch.finalize, session.save, session.live)
			end
			writeSave(player, session)
		end
	end
end)

-- автосохранение
task.spawn(function()
	while true do
		task.wait(180)
		for player, session in pairs(sessions) do
			if session.dirty and session.save then
				writeSave(player, session)
			end
		end
	end
end)

print("[CLUTCH] Сервер запущен")

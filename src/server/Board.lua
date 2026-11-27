-- Board: цели владельца на сезон (обычные / высокие), оценка работы, доверие
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Util = require(Shared.Util)
local Config = require(Shared.Config)
local Calendar = require(Shared.Calendar)
local Gen = require(script.Parent.Gen)
local News = require(script.Parent.News)

local Board = {}

local GRADE_SCORE = { A = 100, B = 80, C = 60, D = 40, F = 15 }
local WEIGHTS = { league = 3, cups = 2, points = 2, budget = 2, squad = 1, previous = 2, longevity = 0.5 }

local function userTeam(save)
	return save.teams[save.userTeamId]
end

local function seasonName(day)
	local t = Calendar.toDate(day)
	return ((t.m <= 6) and "Весна " or "Осень ") .. t.y
end

-- лига пользователя в текущем сезоне
function Board.userLeague(save)
	local ss = Calendar.seasonStart(save.day)
	local uid = save.userTeamId
	local best = nil
	for _, id in ipairs(save.tourOrder) do
		local t = save.tours[id]
		if t.kind == "league" and t.startDay >= ss and Util.find(t.teams, uid) then
			best = t
		end
	end
	return best
end

local function cupTierForRank(rank)
	if rank <= 16 then
		return 1
	elseif rank <= 40 then
		return 2
	elseif rank <= 80 then
		return 3
	end
	return 4
end

local TIER_NAME = { "Elite Masters / мейджор", "Pro Series", "Challenger Cup", "Open Cup" }

function Board.makeOffer(save)
	local team = userTeam(save)
	local rank = team.rank or 100
	local pts = team.points or 0
	local league = Board.userLeague(save)
	local tier = cupTierForRank(rank)
	local budget = team.ownerMonthly or 10000
	local leagueName = league and league.name or "региональной лиги"
	local function goals(level)
		local high = level == "high"
		return {
			level = level,
			leagueId = league and league.id or nil,
			leagueNeed = high and 1 or 4,
			leagueText = high and ("Выиграть «" .. leagueName .. "»") or ("Выйти в плей-офф «" .. leagueName .. "»"),
			cupTier = tier,
			cupNeed = high and 1 or 4,
			cupText = high and ("Выиграть турнир уровня " .. TIER_NAME[tier] .. " или выше") or ("Дойти до полуфинала турнира уровня " .. TIER_NAME[tier] .. " или выше"),
			points = high and math.floor(pts * 1.25 + 60) or math.floor(math.max(pts * 0.95, pts - 40)),
			budget = Util.round(high and budget * 1.2 or budget, 500),
			startDay = save.day,
			season = seasonName(save.day),
		}
	end
	save.board = save.board or { security = 65 }
	save.board.offer = { regular = goals("regular"), high = goals("high") }
	save.board.goals = nil
	local o = save.board.offer
	local body = "Пора согласовать цели на сезон «" .. o.regular.season .. "». Если уверены в себе — выбирайте высокие цели: бюджет будет больше, но и спрос строже.\n\n"
		.. "ОБЫЧНЫЕ ЦЕЛИ\n• Лига: " .. o.regular.leagueText .. "\n• Турниры: " .. o.regular.cupText .. "\n• Рейтинг: удержать " .. o.regular.points .. " очков\n• Бюджет: " .. Util.money(o.regular.budget) .. " в месяц\n\n"
		.. "ВЫСОКИЕ ЦЕЛИ\n• Лига: " .. o.high.leagueText .. "\n• Турниры: " .. o.high.cupText .. "\n• Рейтинг: удержать " .. o.high.points .. " очков\n• Бюджет: " .. Util.money(o.high.budget) .. " в месяц"
	News.add(save, "Цели на сезон", body, { kind = "board", sender = Board.ownerName(save), action = { type = "goals" }, mustRespond = true, important = true })
end

function Board.ownerName(save)
	local team = userTeam(save)
	if not team.ownerName then
		local names = { "Эдгар", "Марта", "Виктор", "Ингрид", "Рауль", "Хельга", "Борис", "Самира", "Лукас", "Нора" }
		local h = 0
		for i = 1, #team.name do
			h = h + string.byte(team.name, i)
		end
		team.ownerName = names[(h % #names) + 1]
	end
	return team.ownerName
end

function Board.commit(save, level)
	local b = save.board
	if not b or not b.offer or not b.offer[level] then
		return false, "Нет предложения"
	end
	b.goals = b.offer[level]
	b.offer = nil
	userTeam(save).ownerMonthly = b.goals.budget
	for _, it in ipairs(save.inbox) do
		if it.action and it.action.type == "goals" then
			it.done = true
			it.read = true
		end
	end
	News.add(save, level == "high" and "Высокие цели приняты" or "Цели согласованы", "Договорились. Бюджет на сезон: " .. Util.money(b.goals.budget) .. " в месяц. Жду результатов.", { kind = "board", sender = Board.ownerName(save) })
	return true
end

---------------------------------------------------------------------
-- Оценка
---------------------------------------------------------------------
local function gradeByRatio(r)
	if r >= 1 then
		return "A"
	elseif r >= 0.9 then
		return "B"
	elseif r >= 0.75 then
		return "C"
	elseif r >= 0.6 then
		return "D"
	end
	return "F"
end

local function seasonResults(save, fromDay)
	local r = {}
	for _, e in ipairs(save.userResults or {}) do
		if e.day >= fromDay then
			r[#r + 1] = e
		end
	end
	return r
end

function Board.breakdown(save, final)
	local team = userTeam(save)
	local b = save.board or {}
	local g = b.goals
	local items = {}
	local function add(id, name, grade, text)
		items[#items + 1] = { id = id, name = name, grade = grade, text = text }
	end
	if not g then
		add("league", "Лига", "?", "Цели ещё не согласованы")
		add("cups", "Турниры", "?", "Цели ещё не согласованы")
		add("points", "Очки рейтинга", "?", "Цели ещё не согласованы")
	else
		-- лига
		local lt = g.leagueId and save.tours[g.leagueId]
		if not lt then
			add("league", "Лига", "?", g.leagueText)
		elseif lt.status == "finished" or lt.placements[team.id] then
			local place = lt.placements[team.id] or 99
			local grade = place <= g.leagueNeed and "A" or (place <= g.leagueNeed + 2 and "C" or "F")
			add("league", "Лига", grade, g.leagueText .. " — итог: " .. place .. " место")
		else
			local pos = nil
			if lt.table and lt.table[team.id] then
				local rows = {}
				for _, id in ipairs(lt.teams) do
					rows[#rows + 1] = { id = id, p = lt.table[id].p, rd = lt.table[id].rd }
				end
				table.sort(rows, function(a, c)
					if a.p ~= c.p then
						return a.p > c.p
					end
					return a.rd > c.rd
				end)
				for i, r in ipairs(rows) do
					if r.id == team.id then
						pos = i
					end
				end
			end
			add("league", "Лига", final and "F" or "?", g.leagueText .. (pos and (" — сейчас " .. pos .. " место") or " — в ожидании"))
		end
		-- турниры
		local ok = false
		local best = nil
		for _, e in ipairs(seasonResults(save, g.startDay)) do
			if e.kind ~= "league" and e.kind ~= "qual" and (e.tier or 4) <= g.cupTier then
				if not best or e.place < best then
					best = e.place
				end
				if e.place <= g.cupNeed then
					ok = true
				end
			end
		end
		if ok then
			add("cups", "Турниры", "A", g.cupText .. " — выполнено")
		elseif final then
			add("cups", "Турниры", (best and best <= g.cupNeed * 2) and "C" or "F", g.cupText .. " — не выполнено")
		else
			add("cups", "Турниры", "?", g.cupText .. (best and (" — лучший результат: " .. best .. " место") or " — в ожидании"))
		end
		-- рейтинг
		local ratio = (team.points or 0) / math.max(1, g.points)
		add("points", "Очки рейтинга", gradeByRatio(ratio), "Удержать " .. g.points .. " очков — сейчас " .. tostring(team.points or 0))
	end
	-- бюджет
	local hist = save.finHistory or {}
	local net = 0
	for i = 1, math.min(3, #hist) do
		net = net + hist[i].net
	end
	net = #hist > 0 and net / math.min(3, #hist) or 0
	local owner = math.max(1, team.ownerMonthly or 1)
	local bg
	if team.balance < 0 then
		bg = "F"
	elseif net >= 0 then
		bg = "A"
	elseif net >= -owner * 0.1 then
		bg = "B"
	elseif net >= -owner * 0.25 then
		bg = "C"
	else
		bg = "D"
	end
	add("budget", "Бюджет", #hist == 0 and "?" or bg, #hist == 0 and "Оценка после первого месяца" or ("Средний месячный итог: " .. Util.money(math.floor(net))))
	-- состав
	local lineup = Gen.lineup(save, team)
	local avg = 0
	for _, p in ipairs(lineup) do
		avg = avg + Gen.stars(p)
	end
	avg = #lineup > 0 and avg / #lineup or 0
	local expected = 1 + (team.rep or 0) * 0.75
	local d = avg - expected
	local sg = d >= 0.25 and "A" or (d >= -0.25 and "B" or (d >= -0.75 and "C" or (d >= -1.25 and "D" or "F")))
	add("squad", "Состав", sg, string.format("Средний уровень основы: %.1f★ (ожидается %.1f★)", avg, expected))
	-- прошлый сезон
	add("previous", "Прошлый сезон", b.prev or "?", b.prev and ("Итог прошлого сезона: " .. b.prev) or "Это ваш первый сезон в команде")
	-- стаж
	local days = save.day - (save.manager.joinedDay or 0)
	local lg = days < 120 and "D" or (days < 365 and "C" or (days < 730 and "B" or "A"))
	add("longevity", "Стаж", lg, days < 120 and "Вы недавно в команде и ещё не стали своим" or ("В команде " .. days .. " дн."))
	return items
end

function Board.score(items)
	local s, w = 0, 0
	for _, it in ipairs(items) do
		local v = GRADE_SCORE[it.grade]
		if v then
			s = s + v * WEIGHTS[it.id]
			w = w + WEIGHTS[it.id]
		end
	end
	if w == 0 then
		return nil
	end
	return s / w
end

local function letter(score)
	if score >= 88 then
		return "A"
	elseif score >= 70 then
		return "B"
	elseif score >= 52 then
		return "C"
	elseif score >= 35 then
		return "D"
	end
	return "F"
end
Board.letter = letter

-- ежемесячный пересчёт доверия
function Board.monthly(save)
	local b = save.board
	local items = Board.breakdown(save, false)
	local sc = Board.score(items) or 65
	-- первые месяцы — нейтральнее
	local days = save.day - (save.manager.joinedDay or 0)
	if days < 90 then
		sc = sc * 0.5 + 65 * 0.5
	end
	b.security = Util.clamp(math.floor(b.security * 0.55 + sc * 0.45 + 0.5), 0, 100)
end

-- итог сезона
function Board.seasonEnd(save)
	local b = save.board
	local team = userTeam(save)
	if b.goals then
		local items = Board.breakdown(save, true)
		local sc = Board.score(items) or 50
		local l = letter(sc)
		b.prev = l
		b.history = b.history or {}
		table.insert(b.history, 1, { season = b.goals.season, grade = l, level = b.goals.level })
		local high = b.goals.level == "high"
		if sc >= 70 then
			b.security = Util.clamp(b.security + (high and 20 or 14), 0, 100)
			team.ownerMonthly = Util.round(team.ownerMonthly * (high and 1.15 or 1.08), 500)
			local bonus = high and 80 or 30
			save.manager.score = (save.manager.score or 0) + math.floor(bonus * (save.manager.scoreMul or 1))
			News.add(save, "Итоги сезона: " .. l, "Владелец доволен сезоном «" .. b.goals.season .. "». Бюджет увеличен. Очки менеджера: +" .. bonus .. ".", { kind = "board", sender = Board.ownerName(save), important = true })
		elseif sc >= 45 then
			News.add(save, "Итоги сезона: " .. l, "Сезон «" .. b.goals.season .. "» прошёл неровно. Владелец ждёт прогресса.", { kind = "board", sender = Board.ownerName(save), important = true })
		else
			b.security = Util.clamp(b.security - (high and 25 or 18), 0, 100)
			News.add(save, "Итоги сезона: " .. l, "Владелец разочарован сезоном «" .. b.goals.season .. "».", { kind = "board", sender = Board.ownerName(save), important = true })
		end
		save.manager.seasons = (save.manager.seasons or 0) + 1
	end
	Board.makeOffer(save)
end

function Board.checkFired(save)
	local b = save.board
	local days = save.day - (save.manager.joinedDay or 0)
	if not save.manager.fired and b.security < 12 and days > 150 then
		save.manager.fired = true
		News.add(save, "Вы уволены", "Владелец решил расстаться с вами. Ваши очки менеджера сохранены в глобальном рейтинге — начните новую карьеру!", { kind = "board", sender = Board.ownerName(save), important = true })
	end
end

-- данные экрана «Доверие владельца»
function Board.view(save)
	local b = save.board
	local items = Board.breakdown(save, false)
	local sec = b.security or 50
	local mood
	if not b.goals then
		mood = "Давайте сначала договоримся о целях на сезон."
	elseif save.day - (save.manager.joinedDay or 0) < 60 then
		mood = "Вы ещё новичок, я дам вам время, прежде чем судить о работе."
	elseif sec >= 70 then
		mood = "Я доволен тем, как идут дела. Продолжайте в том же духе!"
	elseif sec >= 40 then
		mood = "Есть над чем поработать. Я внимательно слежу за результатами."
	else
		mood = "Мое терпение на исходе. Нужны результаты, и срочно."
	end
	-- остальные тренеры
	local coaches = {}
	for i, tid in ipairs(save.rankingOrder or save.teamOrder) do
		if i > 60 then
			break
		end
		local t = save.teams[tid]
		local w, l = 0, 0
		for _, r in ipairs(t.recent or {}) do
			if r.res == "W" then
				w = w + 1
			else
				l = l + 1
			end
		end
		local status = (w + l == 0) and "Ожидание" or (w >= l and "Стабильно" or (l - w >= 4 and "Под угрозой" or "Неуверенно"))
		local coach = t.staff.HeadCoach and save.staff[t.staff.HeadCoach]
		if tid == save.userTeamId then
			status = sec >= 60 and "Стабильно" or (sec >= 30 and "Неуверенно" or "Под угрозой")
		end
		coaches[#coaches + 1] = {
			rank = t.rank,
			id = t.id,
			name = t.name,
			short = t.short,
			color = t.color,
			emblem = t.emblem,
			points = t.points,
			rep = t.rep,
			coach = tid == save.userTeamId and (save.manager.name or "Вы") or (coach and coach.nick or "—"),
			status = status,
			isUser = tid == save.userTeamId,
		}
	end
	return {
		owner = Board.ownerName(save),
		ownerSeed = "owner" .. tostring(userTeam(save).id),
		security = sec,
		mood = mood,
		items = items,
		goals = b.goals,
		offer = b.offer,
		history = b.history or {},
		coaches = coaches,
	}
end

return Board

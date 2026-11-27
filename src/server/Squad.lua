-- Squad: анализ состава — язык команды, выгорание, мнения игроков, проблемы, факторы сыгранности
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Util = require(Shared.Util)
local Config = require(Shared.Config)
local Calendar = require(Shared.Calendar)
local Maps = require(Shared.Maps)
local Gen = require(script.Parent.Gen)

local Squad = {}

---------------------------------------------------------------------
-- Язык команды
---------------------------------------------------------------------
function Squad.languages(save, team)
	local lineup = Gen.lineup(save, team)
	local list = {}
	for code, name in pairs(Config.LANGUAGES) do
		local sum, speakers = 0, 0
		for _, p in ipairs(lineup) do
			local v = p.langs[code] or 0
			sum = sum + v
			if v >= 40 then
				speakers = speakers + 1
			end
		end
		if speakers > 0 then
			list[#list + 1] = { code = code, name = name, fluency = #lineup > 0 and math.floor(sum / #lineup) or 0, speakers = speakers }
		end
	end
	table.sort(list, function(a, b)
		return a.fluency > b.fluency
	end)
	return list
end

function Squad.teamLanguage(save, team)
	local list = Squad.languages(save, team)
	if team.language then
		for _, l in ipairs(list) do
			if l.code == team.language then
				return l
			end
		end
		return { code = team.language, name = Config.LANGUAGES[team.language] or team.language, fluency = 0, speakers = 0 }
	end
	return list[1] or { code = "en", name = Config.LANGUAGES.en, fluency = 0, speakers = 0 }
end

---------------------------------------------------------------------
-- Состояние игрока
---------------------------------------------------------------------
function Squad.burnout(p)
	local e = p.energy or 80
	if e >= 70 then
		return { id = "fresh", text = "Свежий" }
	elseif e >= 45 then
		return { id = "tired", text = "Устал" }
	elseif e >= 25 then
		return { id = "exhausted", text = "Выдохся" }
	end
	return { id = "burnout", text = "Выгорание" }
end

function Squad.prefMentality(p)
	local a = p.skills.aggression or 10
	local d = p.skills.decisions or 10
	if a >= 13 then
		return "Aggressive"
	elseif a <= 7 or (d >= 15 and a <= 10) then
		return "Defensive"
	end
	return "Balanced"
end

local function opinionText(v)
	if v > 0 then
		return "Доволен", 1
	elseif v < 0 then
		return "Недоволен", -1
	end
	return "Нейтрально", 0
end

function Squad.roleOf(team, pid)
	local t = team.tactics or {}
	local r = {}
	if t.igl == pid then
		r[#r + 1] = "igl"
	end
	if t.igl2 == pid then
		r[#r + 1] = "igl2"
	end
	if t.sniper == pid then
		r[#r + 1] = "sniper"
	end
	if t.sniper2 == pid then
		r[#r + 1] = "sniper2"
	end
	return r
end

-- мнения игрока: карты на тренировках, позиции в тактике, роли
function Squad.opinions(save, team, p)
	-- карты
	local mv = 0
	for _, mid in ipairs((save.practice and save.practice.maps) or {}) do
		mv = mv + (p.mapLike[mid] or 0)
	end
	-- позиции
	local pv, pn = 0, 0
	for _, mt in pairs((team.tactics and team.tactics.maps) or {}) do
		for _, side in ipairs({ { mt.def, Config.DEF_SLOTS }, { mt.att, Config.ATT_SLOTS } }) do
			for _, slot in ipairs(side[2]) do
				if side[1] and side[1][slot.id] == p.id then
					pv = pv + (p.posLike[slot.pos] or 0)
					pn = pn + 1
				end
			end
		end
	end
	local posScore = pn > 0 and pv / pn or 0
	-- роли
	local t = team.tactics or {}
	local rv = 0
	if p.iglPref == "primary" then
		rv = rv + ((t.igl == p.id) and 1 or ((t.igl2 == p.id) and 0 or -1))
	elseif p.iglPref == "secondary" and (t.igl == p.id or t.igl2 == p.id) then
		rv = rv + 1
	elseif p.iglPref == "none" and t.igl == p.id then
		rv = rv - 1
	end
	if p.sniperPref == "primary" then
		rv = rv + ((t.sniper == p.id) and 1 or ((t.sniper2 == p.id) and 0 or -1))
	elseif p.sniperPref == "none" and t.sniper == p.id then
		rv = rv - 1
	end
	local m, mi = opinionText(mv)
	local ps, psi = opinionText(posScore >= 0.3 and 1 or (posScore <= -0.3 and -1 or 0))
	local r, ri = opinionText(rv)
	return { maps = m, mapsV = mi, positions = ps, positionsV = psi, roles = r, rolesV = ri }
end

-- лучшие позиции (сокращения) в защите и атаке
local SHORT = { Anchor = "Я", Rotator = "Р", Mid = "М", Entry = "Э", Support = "С", Lurker = "Л", Closer = "К" }
function Squad.bestPositions(p)
	local function best(list)
		local b, bv = nil, -1
		for _, pos in ipairs(list) do
			local v = (p.posR[pos] or 0) + (p.posLike[pos] or 0) * 0.2
			if v > bv then
				b, bv = pos, v
			end
		end
		return b
	end
	local d, a = best(Config.DEF_POSITIONS), best(Config.ATT_POSITIONS)
	return { def = d, defShort = SHORT[d], defName = Config.POSITION_NAME[d], att = a, attShort = SHORT[a], attName = Config.POSITION_NAME[a] }
end

---------------------------------------------------------------------
-- Проблемы состава и факторы сыгранности
---------------------------------------------------------------------
function Squad.issues(save, team, chem)
	local out = {}
	local lang = Squad.teamLanguage(save, team)
	for i, pid in ipairs(team.roster) do
		local p = save.players[pid]
		local left = p.contract and (p.contract.expiry - save.day) or 999
		if left <= 90 then
			out[#out + 1] = { pid = pid, nick = p.nick, text = "Контракт скоро истекает", expiry = Calendar.format(p.contract.expiry), sev = 2 }
		end
		local b = Squad.burnout(p)
		if b.id == "exhausted" or b.id == "burnout" then
			out[#out + 1] = { pid = pid, nick = p.nick, text = b.id == "burnout" and "Выгорание — нужен отдых" or "Сильная усталость", sev = b.id == "burnout" and 3 or 2 }
		end
		if (p.mood or 60) < 35 then
			out[#out + 1] = { pid = pid, nick = p.nick, text = "Плохое настроение", sev = 2 }
		end
		if i <= 5 then
			local op = Squad.opinions(save, team, p)
			if op.rolesV < 0 then
				out[#out + 1] = { pid = pid, nick = p.nick, text = "Недоволен своей ролью в команде", sev = 2 }
			end
			if op.positionsV < 0 then
				out[#out + 1] = { pid = pid, nick = p.nick, text = "Не нравятся назначенные позиции", sev = 1 }
			end
			if (p.langs[lang.code] or 0) < 40 then
				out[#out + 1] = { pid = pid, nick = p.nick, text = "Плохо говорит на языке команды (" .. lang.name .. ")", sev = 2 }
			end
		end
	end
	for _, c in ipairs((chem and chem.conflicts) or {}) do
		out[#out + 1] = { nick = c[1] .. " и " .. c[2], text = "Конфликт характеров", sev = 2 }
	end
	table.sort(out, function(a, b)
		return a.sev > b.sev
	end)
	return out
end

function Squad.factors(save, team, chem)
	local out = {}
	local lineup = Gen.lineup(save, team)
	local lang = Squad.teamLanguage(save, team)
	local fluent = 0
	for _, p in ipairs(lineup) do
		if (p.langs[lang.code] or 0) >= 60 then
			fluent = fluent + 1
		end
	end
	if fluent == #lineup and #lineup > 0 then
		out[#out + 1] = { good = true, text = "Все игроки свободно говорят на языке «" .. lang.name .. "»" }
	else
		out[#out + 1] = { good = fluent >= #lineup - 1, text = "Свободно говорят на языке «" .. lang.name .. "»: " .. fluent .. " из " .. #lineup }
	end
	-- менталитет
	local mentality = (team.tactics and team.tactics.mentality) or "Balanced"
	local comfy = {}
	for _, p in ipairs(lineup) do
		local pm = Squad.prefMentality(p)
		if pm == mentality or (pm == "Balanced") then
			comfy[#comfy + 1] = p.nick
		end
	end
	local mName = string.lower(Config.MENTALITY_NAME[mentality] or "")
	if #comfy >= 4 then
		out[#out + 1] = { good = true, text = table.concat(comfy, ", ") .. " комфортно играют в " .. mName .. " стиле" }
	else
		out[#out + 1] = { good = false, text = "Только " .. #comfy .. " игрока комфортно играют в " .. mName .. " стиле" }
	end
	-- тренировки сыгранности
	local share = 0
	local pr = save.practice
	if pr and pr.schedule then
		local n, c = 0, 0
		for _, day in ipairs(pr.schedule) do
			for _, s in ipairs(day) do
				n = n + 1
				if s == "cohesion" then
					c = c + 1
				end
			end
		end
		share = n > 0 and c / n or 0
	end
	out[#out + 1] = { good = share >= 0.1, text = share >= 0.1 and "Сыгранность растёт благодаря тренировкам" or "Мало тренировок на сыгранность" }
	-- лидерство
	local t = team.tactics or {}
	local igl = t.igl and save.players[t.igl]
	local igl2 = t.igl2 and save.players[t.igl2]
	local lead = igl and igl.skills.leadership or 0
	if lead >= 14 or (lead >= 11 and igl2) then
		out[#out + 1] = { good = true, text = "В команде хороший баланс лидерства" }
	else
		out[#out + 1] = { good = false, text = igl and "Капитану не хватает лидерства — назначьте второго капитана" or "Не выбран капитан (IGL)" }
	end
	if chem and #chem.conflicts > 0 then
		out[#out + 1] = { good = false, text = "Конфликтов характеров: " .. #chem.conflicts }
	end
	return out
end

-- переговоры, выкупы и ставки в процессе
function Squad.transfers(save, team)
	local out = {}
	for pid, neg in pairs(save.negotiations or {}) do
		local p = save.players[pid]
		if p and not neg.blockedUntil then
			out[#out + 1] = { pid = pid, nick = p.nick, kind = p.teamId == team.id and "Продление контракта" or "Переговоры о контракте", info = neg.agreed and "Условия согласованы" or ("Терпение: " .. neg.patience) }
		end
	end
	for pid, b in pairs(save.buyouts or {}) do
		local p = save.players[pid]
		if p then
			out[#out + 1] = { pid = pid, nick = p.nick, kind = "Выкуп согласован", info = Util.money(b.amount) }
		end
	end
	for _, b in ipairs(save.bids or {}) do
		local p = save.players[b.pid]
		local t = save.teams[b.teamId]
		if p and t then
			out[#out + 1] = { pid = b.pid, nick = p.nick, kind = "Предложение от " .. t.name, info = Util.money(b.amount) }
		end
	end
	return out
end

-- ежедневное влияние мнений на настроение (только команда пользователя)
function Squad.dailyMood(save, team)
	for i, pid in ipairs(team.roster) do
		if i <= 5 then
			local p = save.players[pid]
			local op = Squad.opinions(save, team, p)
			local d = (op.rolesV + op.positionsV * 0.5 + op.mapsV * 0.5) * 0.12
			p.mood = Util.clamp((p.mood or 60) + d, 3, 100)
		end
	end
end

return Squad

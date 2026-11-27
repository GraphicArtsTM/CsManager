-- Config: константы игры CLUTCH: Esports Manager
local Config = {}

Config.GAME_TITLE = "CLUTCH: Esports Manager"
Config.SAVE_VERSION = 1
Config.START_YEAR = 2026

---------------------------------------------------------------------
-- Регионы, страны, языки
---------------------------------------------------------------------
Config.REGIONS = {
	{ id = "EU", name = "Европа", teams = 40 },
	{ id = "CIS", name = "СНГ", teams = 24 },
	{ id = "NA", name = "Сев. Америка", teams = 24 },
	{ id = "SA", name = "Юж. Америка", teams = 24 },
	{ id = "AS", name = "Азия", teams = 24 },
	{ id = "OC", name = "Океания", teams = 8 },
}

Config.REGION_BY_ID = {}
for _, r in ipairs(Config.REGIONS) do
	Config.REGION_BY_ID[r.id] = r
end

Config.LANGUAGES = {
	en = "Английский",
	ru = "Русский",
	uk = "Украинский",
	de = "Немецкий",
	fr = "Французский",
	da = "Датский",
	sv = "Шведский",
	no = "Норвежский",
	fi = "Финский",
	pl = "Польский",
	es = "Испанский",
	pt = "Португальский",
	tr = "Турецкий",
	zh = "Китайский",
	ko = "Корейский",
	ja = "Японский",
	mn = "Монгольский",
	cs = "Чешский",
	nl = "Нидерландский",
}

-- code, name, region, языки (первый - родной), вес (частота появления игроков)
Config.COUNTRIES = {
	{ code = "DE", name = "Германия", region = "EU", langs = { "de" }, w = 5 },
	{ code = "FR", name = "Франция", region = "EU", langs = { "fr" }, w = 5 },
	{ code = "DK", name = "Дания", region = "EU", langs = { "da" }, w = 6 },
	{ code = "SE", name = "Швеция", region = "EU", langs = { "sv" }, w = 5 },
	{ code = "NO", name = "Норвегия", region = "EU", langs = { "no" }, w = 2 },
	{ code = "FI", name = "Финляндия", region = "EU", langs = { "fi" }, w = 3 },
	{ code = "PL", name = "Польша", region = "EU", langs = { "pl" }, w = 5 },
	{ code = "GB", name = "Великобритания", region = "EU", langs = { "en" }, w = 3 },
	{ code = "ES", name = "Испания", region = "EU", langs = { "es" }, w = 3 },
	{ code = "PT", name = "Португалия", region = "EU", langs = { "pt" }, w = 2 },
	{ code = "NL", name = "Нидерланды", region = "EU", langs = { "nl" }, w = 2 },
	{ code = "CZ", name = "Чехия", region = "EU", langs = { "cs" }, w = 2 },
	{ code = "TR", name = "Турция", region = "EU", langs = { "tr" }, w = 3 },
	{ code = "RU", name = "Россия", region = "CIS", langs = { "ru" }, w = 9 },
	{ code = "UA", name = "Украина", region = "CIS", langs = { "uk", "ru" }, w = 5 },
	{ code = "KZ", name = "Казахстан", region = "CIS", langs = { "ru" }, w = 3 },
	{ code = "BY", name = "Беларусь", region = "CIS", langs = { "ru" }, w = 2 },
	{ code = "US", name = "США", region = "NA", langs = { "en" }, w = 10 },
	{ code = "CA", name = "Канада", region = "NA", langs = { "en", "fr" }, w = 4 },
	{ code = "MX", name = "Мексика", region = "NA", langs = { "es" }, w = 2 },
	{ code = "BR", name = "Бразилия", region = "SA", langs = { "pt" }, w = 12 },
	{ code = "AR", name = "Аргентина", region = "SA", langs = { "es" }, w = 5 },
	{ code = "CL", name = "Чили", region = "SA", langs = { "es" }, w = 3 },
	{ code = "CN", name = "Китай", region = "AS", langs = { "zh" }, w = 8 },
	{ code = "MN", name = "Монголия", region = "AS", langs = { "mn" }, w = 4 },
	{ code = "KR", name = "Корея", region = "AS", langs = { "ko" }, w = 3 },
	{ code = "JP", name = "Япония", region = "AS", langs = { "ja" }, w = 3 },
	{ code = "AU", name = "Австралия", region = "OC", langs = { "en" }, w = 6 },
	{ code = "NZ", name = "Новая Зеландия", region = "OC", langs = { "en" }, w = 2 },
}

Config.COUNTRY_BY_CODE = {}
for _, c in ipairs(Config.COUNTRIES) do
	Config.COUNTRY_BY_CODE[c.code] = c
end

-- матрица "расстояний" между регионами для усталости от перелётов (0..3)
Config.TRAVEL = {
	EU = { EU = 0, CIS = 1, NA = 2, SA = 2, AS = 2, OC = 3 },
	CIS = { EU = 1, CIS = 0, NA = 3, SA = 3, AS = 2, OC = 3 },
	NA = { EU = 2, CIS = 3, NA = 0, SA = 1, AS = 3, OC = 3 },
	SA = { EU = 2, CIS = 3, NA = 1, SA = 0, AS = 3, OC = 3 },
	AS = { EU = 2, CIS = 2, NA = 3, SA = 3, AS = 0, OC = 1 },
	OC = { EU = 3, CIS = 3, NA = 3, SA = 3, AS = 1, OC = 0 },
}

---------------------------------------------------------------------
-- Навыки игроков (1..20)
---------------------------------------------------------------------
Config.SKILL_GROUPS = {
	{
		id = "mech",
		name = "Механика",
		skills = {
			{ id = "aim", name = "Наводка" },
			{ id = "spray", name = "Контроль спрея" },
			{ id = "reactions", name = "Реакция" },
			{ id = "crosshair", name = "Постановка прицела" },
			{ id = "flicks", name = "Флики" },
			{ id = "movement", name = "Мувмент" },
		},
	},
	{
		id = "mental",
		name = "Ментал",
		skills = {
			{ id = "aggression", name = "Агрессия" },
			{ id = "gamesense", name = "Видение игры" },
			{ id = "decisions", name = "Решения" },
			{ id = "composure", name = "Хладнокровие" },
			{ id = "consistency", name = "Стабильность" },
			{ id = "teamwork", name = "Командная игра" },
			{ id = "leadership", name = "Лидерство" },
		},
	},
	{
		id = "weapons",
		name = "Оружие",
		skills = {
			{ id = "pistols", name = "Пистолеты" },
			{ id = "smgs", name = "ПП" },
			{ id = "rifles", name = "Винтовки" },
			{ id = "snipers", name = "Снайперки" },
			{ id = "utility", name = "Гранаты" },
		},
	},
}

Config.SKILLS = {}
Config.SKILL_NAME = {}
for _, g in ipairs(Config.SKILL_GROUPS) do
	for _, s in ipairs(g.skills) do
		Config.SKILLS[#Config.SKILLS + 1] = s.id
		Config.SKILL_NAME[s.id] = s.name
	end
end

-- веса навыков в общей оценке (ability)
Config.ABILITY_WEIGHTS = {
	aim = 1.3,
	spray = 1.0,
	reactions = 1.2,
	crosshair = 1.3,
	flicks = 0.8,
	movement = 0.6,
	aggression = 0.0,
	gamesense = 1.1,
	decisions = 1.0,
	composure = 0.9,
	consistency = 0.9,
	teamwork = 0.7,
	leadership = 0.3,
	pistols = 0.5,
	smgs = 0.3,
	rifles = 1.1,
	snipers = 0.4,
	utility = 0.7,
}

Config.PERSONALITY = {
	{ id = "temper", left = "Спокойный", right = "Вспыльчивый" },
	{ id = "kindness", left = "Добрый", right = "Злой" },
	{ id = "loyalty", left = "Верный", right = "Меркантильный" },
	{ id = "ambition", left = "Довольный", right = "Амбициозный" },
	{ id = "resilience", left = "Ранимый", right = "Стойкий" },
}

---------------------------------------------------------------------
-- Позиции и роли
---------------------------------------------------------------------
Config.DEF_POSITIONS = { "Anchor", "Rotator", "Mid" }
Config.ATT_POSITIONS = { "Entry", "Support", "Lurker", "Closer" }
Config.POSITION_NAME = {
	Anchor = "Якорь",
	Rotator = "Ротатор",
	Mid = "Мид",
	Entry = "Энтри",
	Support = "Саппорт",
	Lurker = "Люркер",
	Closer = "Клоузер",
}

-- 5 слотов в защите (тип позиции)
Config.DEF_SLOTS = {
	{ id = "AAnchor", name = "A Якорь", pos = "Anchor", site = "A" },
	{ id = "ARotator", name = "A Ротатор", pos = "Rotator", site = "A" },
	{ id = "Mid", name = "Мид", pos = "Mid", site = "M" },
	{ id = "BRotator", name = "B Ротатор", pos = "Rotator", site = "B" },
	{ id = "BAnchor", name = "B Якорь", pos = "Anchor", site = "B" },
}

-- 5 слотов в атаке
Config.ATT_SLOTS = {
	{ id = "Entry1", name = "Энтри", pos = "Entry" },
	{ id = "Entry2", name = "Энтри 2", pos = "Entry" },
	{ id = "Support", name = "Саппорт", pos = "Support" },
	{ id = "Lurker", name = "Люркер", pos = "Lurker" },
	{ id = "Closer", name = "Клоузер", pos = "Closer" },
}

Config.ROLE_PREF = { "none", "secondary", "primary" }
Config.ROLE_PREF_NAME = { none = "Нет", secondary = "Вторичный", primary = "Основной" }

Config.STATUSES = { "Star", "Regular", "Rotation" }
Config.STATUS_NAME = { Star = "Звезда", Regular = "Основной", Rotation = "Ротация" }

Config.MAX_ROSTER = 7
Config.MAX_STARS = 3

---------------------------------------------------------------------
-- Оружие и экономика
---------------------------------------------------------------------
Config.WEAPONS = {
	pistol = { name = "Пистолет", class = "pistols", cost = 0, power = 0.60, reward = 300, range = 26 },
	deagle = { name = "Тяж. пистолет", class = "pistols", cost = 700, power = 0.78, reward = 300, range = 32 },
	smg = { name = "ПП", class = "smgs", cost = 1250, power = 0.82, reward = 600, range = 26 },
	rifleT = { name = "Штурм. винтовка", class = "rifles", cost = 2700, power = 1.0, reward = 300, range = 42 },
	rifleCT = { name = "Карабин", class = "rifles", cost = 2900, power = 0.98, reward = 300, range = 42 },
	sniper = { name = "Снайперка", class = "snipers", cost = 4750, power = 1.08, reward = 100, range = 60 },
}

Config.ECON = {
	startMoney = 800,
	maxMoney = 16000,
	winElim = 3250,
	winBomb = 3500,
	winDefuse = 3500,
	winTime = 3250,
	lossBase = 1400,
	lossStep = 500,
	lossMax = 3400,
	plantBonus = 800,
	armor = 650,
	helmet = 1000,
	utility = 500,
	kit = 400,
	otMoney = 10000,
}

Config.ROUND_TIME = 115
Config.BOMB_TIME = 40
Config.PLANT_TIME = 3
Config.DEFUSE_KIT = 5
Config.DEFUSE_NOKIT = 10
Config.ROUNDS_HALF = 12
Config.ROUNDS_WIN = 13
Config.OT_HALF = 3
Config.TIMEOUTS = 3

---------------------------------------------------------------------
-- Тактика
---------------------------------------------------------------------
Config.FREQ = { "Never", "Sometimes", "Often" }
Config.FREQ_NAME = { Never = "Никогда", Sometimes = "Иногда", Often = "Часто" }
Config.PACE = { "Slow", "Balanced", "Fast" }
Config.PACE_NAME = { Slow = "Медленный", Balanced = "Сбалансированный", Fast = "Быстрый" }
Config.MENTALITY = { "Defensive", "Balanced", "Aggressive" }
Config.MENTALITY_NAME = { Defensive = "Осторожный", Balanced = "Сбалансированный", Aggressive = "Агрессивный" }
Config.SITE_PREF = { "A", "Mid", "B", "Balanced" }
Config.SITE_PREF_NAME = { A = "Давить A", Mid = "Давить мид", B = "Давить B", Balanced = "Баланс" }
Config.SPREAD = { "Grouped", "Balanced", "Spread" }
Config.SPREAD_NAME = { Grouped = "Кучно", Balanced = "Обычно", Spread = "Разреженно" }
Config.STRAT_T_STYLES = { { "exec", "Выход" }, { "rush", "Раш" }, { "fake", "Финт" }, { "slow", "Медленно" } }
Config.STRAT_CT_SETUPS = { { "default", "Стандарт" }, { "stackA", "Стак A" }, { "stackB", "Стак B" }, { "push", "Агрессивный пуш" }, { "retake", "Отдать и ретейкать" } }
Config.STRAT_WEIGHTS = { { 1, "Редко" }, { 2, "Иногда" }, { 4, "Часто" } }

-- Быстрые указания на раунд
Config.T_CALLS = {
	{ id = "auto", name = "На усмотрение капитана" },
	{ id = "execA", name = "Выход на A" },
	{ id = "execB", name = "Выход на B" },
	{ id = "rushA", name = "Раш A" },
	{ id = "rushB", name = "Раш B" },
	{ id = "fakeA", name = "Финт A → B" },
	{ id = "fakeB", name = "Финт B → A" },
	{ id = "slow", name = "Медленный дефолт" },
}
Config.CT_CALLS = {
	{ id = "auto", name = "На усмотрение капитана" },
	{ id = "stackA", name = "Стак на A" },
	{ id = "stackB", name = "Стак на B" },
	{ id = "push", name = "Агрессивный пуш" },
	{ id = "retake", name = "Отдать сайт и ретейкать" },
}
Config.BUY_CALLS = {
	{ id = "auto", name = "Закупка: авто" },
	{ id = "full", name = "Полная закупка" },
	{ id = "force", name = "Форс-бай" },
	{ id = "eco", name = "Эко" },
}

---------------------------------------------------------------------
-- Персонал и инфраструктура
---------------------------------------------------------------------
Config.STAFF_ROLES = {
	{ id = "HeadCoach", name = "Главный тренер", key = { "tactical", "motivation", "discipline" } },
	{ id = "AssistantCoach", name = "Ассистент тренера", key = { "tactical", "mental" } },
	{ id = "Analyst", name = "Аналитик", key = { "tactical", "judgingAbility" } },
	{ id = "PerformanceCoach", name = "Тренер по форме", key = { "mental", "motivation" } },
	{ id = "Scout", name = "Скаут", key = { "judgingAbility", "judgingPotential" } },
	{ id = "AcademyHead", name = "Глава академии", key = { "youngsters", "judgingPotential" } },
}
Config.STAFF_ROLE_BY_ID = {}
for _, r in ipairs(Config.STAFF_ROLES) do
	Config.STAFF_ROLE_BY_ID[r.id] = r
end

Config.STAFF_SKILLS = {
	{ id = "tactical", name = "Тактика" },
	{ id = "mental", name = "Ментал" },
	{ id = "motivation", name = "Мотивация" },
	{ id = "discipline", name = "Дисциплина" },
	{ id = "youngsters", name = "Работа с молодёжью" },
	{ id = "judgingAbility", name = "Оценка умения" },
	{ id = "judgingPotential", name = "Оценка потенциала" },
}

Config.FACILITIES = {
	{ id = "coffee", name = "Кофемашина", effect = "Качество ментальной практики", per = 0.04, maxLevel = 4, cost = 25000, upkeep = 800 },
	{ id = "fiber", name = "Оптоволокно", effect = "Качество механической практики", per = 0.05, maxLevel = 4, cost = 40000, upkeep = 1500 },
	{ id = "recreation", name = "Комната отдыха", effect = "Качество практики сыгранности", per = 0.05, maxLevel = 4, cost = 35000, upkeep = 1500 },
	{ id = "ventilation", name = "Вентиляция", effect = "Качество практики маппула", per = 0.05, maxLevel = 4, cost = 35000, upkeep = 1500 },
	{ id = "branding", name = "Брендинг-центр", effect = "Макс. уровень спонсоров", per = 0.5, maxLevel = 9, cost = 60000, upkeep = 2500 },
	{ id = "academy", name = "Академия", effect = "Качество набора молодёжи", per = 1, maxLevel = 4, cost = 80000, upkeep = 2000 },
}
Config.FACILITY_BY_ID = {}
for _, f in ipairs(Config.FACILITIES) do
	Config.FACILITY_BY_ID[f.id] = f
end

Config.FACILITY_GRADES = { "F", "D", "C", "B", "A", "A+", "S", "S+", "S++", "X" }

---------------------------------------------------------------------
-- Тренировки
---------------------------------------------------------------------
Config.PRACTICE = {
	{ id = "mechanics", name = "Механика", desc = "Навыки стрельбы и реакции" },
	{ id = "mental", name = "Ментал", desc = "Видение игры, решения, хладнокровие" },
	{ id = "maps", name = "Маппул", desc = "Знание выбранных карт" },
	{ id = "cohesion", name = "Сыгранность", desc = "Командное взаимодействие" },
	{ id = "rest", name = "Отдых", desc = "Восстановление энергии и настроения" },
}

-- недельные пресеты расписания (пн..вс × 3 сессии)
local B3 = function(a, b, c)
	return { a, b, c }
end
Config.PRACTICE_PRESETS = {
	{ id = "balanced", name = "Сбалансировано", week = { B3("mechanics", "mental", "rest"), B3("maps", "cohesion", "rest"), B3("mechanics", "mental", "rest"), B3("maps", "mechanics", "rest"), B3("mental", "maps", "rest"), B3("rest", "rest", "rest"), B3("rest", "rest", "rest") } },
	{ id = "mechanics", name = "Механика", week = { B3("mechanics", "mechanics", "rest"), B3("mechanics", "maps", "rest"), B3("mechanics", "mechanics", "rest"), B3("mechanics", "mental", "rest"), B3("mechanics", "cohesion", "rest"), B3("rest", "rest", "rest"), B3("rest", "rest", "rest") } },
	{ id = "mental", name = "Ментал", week = { B3("mental", "mental", "rest"), B3("mental", "maps", "rest"), B3("mental", "cohesion", "rest"), B3("mental", "mechanics", "rest"), B3("mental", "mental", "rest"), B3("rest", "rest", "rest"), B3("rest", "rest", "rest") } },
	{ id = "maps", name = "Маппул", week = { B3("maps", "maps", "rest"), B3("maps", "mechanics", "rest"), B3("maps", "maps", "rest"), B3("maps", "cohesion", "rest"), B3("maps", "mental", "rest"), B3("rest", "rest", "rest"), B3("rest", "rest", "rest") } },
	{ id = "cohesion", name = "Сыгранность", week = { B3("cohesion", "cohesion", "rest"), B3("cohesion", "maps", "rest"), B3("cohesion", "mechanics", "rest"), B3("cohesion", "mental", "rest"), B3("cohesion", "cohesion", "rest"), B3("rest", "rest", "rest"), B3("rest", "rest", "rest") } },
	{ id = "recovery", name = "Восстановление", week = { B3("mechanics", "rest", "rest"), B3("maps", "rest", "rest"), B3("rest", "rest", "rest"), B3("mental", "rest", "rest"), B3("cohesion", "rest", "rest"), B3("rest", "rest", "rest"), B3("rest", "rest", "rest") } },
}
Config.PRACTICE_PRESET_BY_ID = {}
for _, pr in ipairs(Config.PRACTICE_PRESETS) do
	Config.PRACTICE_PRESET_BY_ID[pr.id] = pr
end

---------------------------------------------------------------------
-- Репутация
---------------------------------------------------------------------
Config.REPUTATION = { "Неизвестный", "Начинающий", "Признанный", "Известный", "Прославленный", "Легендарный" }

function Config.reputationName(r)
	local i = math.floor((r or 0) + 0.5) + 1
	if i < 1 then
		i = 1
	end
	if i > #Config.REPUTATION then
		i = #Config.REPUTATION
	end
	return Config.REPUTATION[i]
end

Config.MONTHS = { "января", "февраля", "марта", "апреля", "мая", "июня", "июля", "августа", "сентября", "октября", "ноября", "декабря" }
Config.MONTHS_SHORT = { "янв", "фев", "мар", "апр", "май", "июн", "июл", "авг", "сен", "окт", "ноя", "дек" }
Config.WEEKDAYS = { "Понедельник", "Вторник", "Среда", "Четверг", "Пятница", "Суббота", "Воскресенье" }

return Config

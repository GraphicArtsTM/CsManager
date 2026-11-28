-- Maps: 7 оригинальных карт (координаты 0..100, вид сверху). Раскладки придуманы для игры;
-- реальные карты других игр не копируются.
-- Т-спавн внизу, КТ-спавн вверху. Коридоры — L-образные (hv: сначала по X, потом по Y; vh — наоборот).
local Maps = {}

local CORRIDOR = 8

-- Формат карты:
--   nodes: id = { x, y, w, h, "Название", site = "A"|"B", kind = "in" (помещение), extra = {{x1,y1,x2,y2},...} }
--   edges: { "из", "в", "hv"|"vh", w = ширина коридора, kind = "in" }
--   props: декор { t = тип, x1, y1, x2, y2, c = вариант, under = true (рисуется под полом) }
--     типы: box, water, plant, tree, rail, stairs, pillar, glow, carpet, barrel, planks, snow, rock, lamp
-- Обязательные узлы для движка: TS, CTS, A, B, AApp, BApp, MidT, MidCT (ACon/BCon — желательно).
local DEFS = {
	-----------------------------------------------------------------
	{
		id = "harbor",
		tBias = 0, -- поправка баланса атаки (подобрана прогонами движка)
		name = "Гавань",
		theme = "Портовые склады и доки",
		floor = { 190, 196, 202 },
		floorIn = { 158, 166, 178 },
		wall = { 54, 64, 78 },
		siteColor = { 232, 110, 96 },
		nodes = {
			TS = { 50, 91, 33, 12, "Т-спавн" },
			TL = { 22, 82, 14, 12, "Склады", kind = "in" },
			TR = { 78, 83, 14, 9, "Причал" },
			Cont = { 32, 66, 12, 9, "Контейнеры" },
			Cranes = { 68, 68, 12, 9, "Краны" },
			MidT = { 50, 70, 14, 12, "Низ мида" },
			Bridge = { 50, 54, 9, 12, "Мост" },
			MidCT = { 50, 36, 17, 12, "Верх мида" },
			AApp = { 12, 57, 12, 19, "Длинный A" },
			AShort = { 33, 37, 9, 12, "Шорт A", kind = "in" },
			A = { 18, 21, 28, 21, "Плент A", site = "A", extra = { { 6, 10, 14, 14 } } },
			BApp = { 88, 60, 12, 17, "Пирс" },
			BWin = { 69, 45, 9, 9, "Палуба" },
			B = { 82, 26, 26, 24, "Плент B", site = "B", extra = { { 88, 14, 96, 18 } } },
			ACon = { 34, 13, 9, 9, "КТ к A" },
			BCon = { 69, 13, 9, 9, "КТ к B", kind = "in" },
			CTS = { 52, 9, 28, 12, "КТ-спавн" },
		},
		edges = {
			{ "TS", "TL", "hv", w = 9 }, { "TL", "AApp", "hv", w = 9 }, { "AApp", "A", "vh", w = 9 },
			{ "TS", "TR", "hv", w = 9 }, { "TR", "BApp", "hv", w = 9 }, { "BApp", "B", "vh", w = 10 },
			{ "TS", "MidT", "vh", w = 10 }, { "MidT", "Bridge", "vh", w = 8 }, { "Bridge", "MidCT", "vh", w = 8 },
			{ "MidCT", "CTS", "vh", w = 10 },
			{ "TL", "Cont", "vh", w = 7 }, { "Cont", "MidT", "hv", w = 7 },
			{ "TR", "Cranes", "vh", w = 7 }, { "Cranes", "MidT", "hv", w = 7 },
			{ "Cont", "AShort", "vh", w = 6 },
			{ "MidCT", "AShort", "hv", w = 8, kind = "in" }, { "AShort", "A", "vh", w = 8 },
			{ "MidCT", "BWin", "hv", w = 7 }, { "BWin", "B", "vh", w = 8 },
			{ "CTS", "ACon", "hv" }, { "ACon", "A", "hv" },
			{ "CTS", "BCon", "hv", kind = "in" }, { "BCon", "B", "hv" },
		},
		props = {
			{ t = "water", 0, 42, 100, 50, under = true },
			{ t = "water", 94, 50, 100, 100, under = true },
			{ t = "planks", 8, 42, 16, 50 },
			{ t = "planks", 47, 42, 53, 50 },
			{ t = "planks", 29, 42, 35, 50 },
			{ t = "planks", 84, 50, 92, 52 },
			{ t = "box", 26, 62, 30, 66, c = "orange" },
			{ t = "box", 34, 68, 38, 71, c = "blue" },
			{ t = "box", 9, 12, 12, 15, c = "wood" },
			{ t = "box", 23, 25, 26, 28, c = "wood" },
			{ t = "box", 26, 25, 28, 28, c = "wood" },
			{ t = "box", 77, 19, 81, 22, c = "metal" },
			{ t = "box", 87, 30, 91, 34, c = "orange" },
			{ t = "box", 74, 80, 77, 83, c = "blue" },
			{ t = "pillar", 66, 66, 68, 68 }, { t = "pillar", 70, 66, 72, 68 },
			{ t = "barrel", 18, 79, 20, 81 }, { t = "barrel", 20, 85, 22, 87 },
			{ t = "lamp", 49, 33, 51, 35 },
		},
		def = { AAnchor = "A", ARotator = "AShort", Mid = "MidCT", BRotator = "BWin", BAnchor = "B" },
	},
	-----------------------------------------------------------------
	{
		id = "oasis",
		tBias = 0, -- поправка баланса атаки (подобрана прогонами движка)
		void = "sand",
		name = "Оазис",
		theme = "Пустынный городок с рынком",
		floor = { 228, 208, 170 },
		floorIn = { 200, 176, 140 },
		wall = { 146, 112, 80 },
		siteColor = { 226, 104, 84 },
		nodes = {
			TS = { 50, 90, 35, 12, "Т-спавн" },
			TL = { 26, 82, 12, 9, "Рынок", kind = "in" },
			TR = { 74, 82, 12, 9, "Колодец" },
			BApp = { 14, 62, 12, 19, "Аллея B" },
			BLow = { 28, 50, 9, 9, "Лавки", kind = "in" },
			B = { 17, 27, 26, 24, "Плент B", site = "B", extra = { { 4, 12, 12, 18 } } },
			MidT = { 50, 67, 14, 9, "Арка" },
			Yard = { 50, 49, 19, 14, "Двор" },
			MidCT = { 48, 30, 12, 9, "Галерея", kind = "in" },
			Cat = { 68, 40, 9, 9, "Карниз" },
			AApp = { 86, 60, 12, 19, "Длинный A" },
			A = { 80, 22, 26, 19, "Плент A", site = "A", extra = { { 88, 30, 96, 36 } } },
			ACon = { 64, 14, 9, 9, "Дворец", kind = "in" },
			BCon = { 30, 14, 9, 9, "Подход B" },
			CTS = { 47, 10, 24, 12, "КТ-спавн" },
		},
		edges = {
			{ "TS", "TL", "hv", w = 9 }, { "TL", "BApp", "hv", w = 8, kind = "in" }, { "BApp", "B", "vh", w = 9 },
			{ "TS", "TR", "hv", w = 9 }, { "TR", "AApp", "hv", w = 9 }, { "AApp", "A", "vh", w = 10 },
			{ "TS", "MidT", "vh", w = 10 }, { "MidT", "Yard", "vh", w = 9 }, { "Yard", "MidCT", "vh", w = 8 },
			{ "MidCT", "CTS", "vh", w = 9 },
			{ "Yard", "Cat", "hv", w = 7 }, { "Cat", "A", "vh", w = 7 },
			{ "MidT", "BLow", "hv", w = 7 }, { "BLow", "B", "vh", w = 7, kind = "in" },
			{ "BLow", "Yard", "hv", w = 5, kind = "in" },
			{ "CTS", "BCon", "hv" }, { "BCon", "B", "hv" },
			{ "CTS", "ACon", "hv", kind = "in" }, { "ACon", "A", "hv" },
		},
		props = {
			{ t = "water", 47, 46, 53, 52, c = "round" },
			{ t = "plant", 42, 44, 45, 47 }, { t = "plant", 55, 51, 58, 54 },
			{ t = "tree", 2, 70, 8, 76, under = true }, { t = "tree", 92, 74, 98, 80, under = true },
			{ t = "tree", 36, 56, 41, 61, under = true }, { t = "tree", 60, 58, 65, 63, under = true },
			{ t = "carpet", 22, 79, 30, 85, c = "red" },
			{ t = "box", 21, 78, 24, 80, c = "cloth" }, { t = "box", 28, 84, 31, 86, c = "cloth2" },
			{ t = "water", 73, 81, 76, 84, c = "round" },
			{ t = "box", 12, 22, 15, 25, c = "wood" }, { t = "box", 22, 31, 26, 34, c = "wood" },
			{ t = "box", 76, 17, 80, 20, c = "wood" }, { t = "box", 84, 24, 87, 27, c = "cloth" },
			{ t = "stairs", 66, 36, 70, 44 },
			{ t = "pillar", 45, 27, 47, 29 }, { t = "pillar", 50, 27, 52, 29 },
		},
		def = { AAnchor = "A", ARotator = "Cat", Mid = "MidCT", BRotator = "BLow", BAnchor = "B" },
	},
	-----------------------------------------------------------------
	{
		id = "citadel",
		tBias = 0.4, -- поправка баланса атаки (подобрана прогонами движка)
		name = "Цитадель",
		theme = "Старая крепость с донжоном",
		floor = { 202, 190, 172 },
		floorIn = { 166, 154, 140 },
		wall = { 82, 70, 62 },
		siteColor = { 218, 96, 86 },
		nodes = {
			TS = { 50, 90, 28, 12, "Т-спавн" },
			TL = { 28, 86, 12, 9, "Конюшни", kind = "in" },
			TR = { 74, 86, 12, 9, "Лавка" },
			AApp = { 14, 64, 12, 17, "Ворота A" },
			Ramp = { 12, 42, 9, 12, "Стена" },
			A = { 23, 24, 26, 21, "Плент A", site = "A" },
			Arch = { 36, 46, 9, 9, "Арка A" },
			MidT = { 46, 70, 14, 9, "Нижний двор" },
			Keep = { 55, 53, 14, 14, "Донжон", kind = "in" },
			MidCT = { 55, 34, 14, 9, "Колокольня" },
			BApp = { 82, 67, 14, 12, "Банк", kind = "in" },
			BHall = { 84, 47, 9, 12, "Зал B", kind = "in" },
			B = { 78, 26, 26, 19, "Плент B", site = "B", kind = "in" },
			ACon = { 36, 14, 9, 9, "КТ к A" },
			BCon = { 68, 14, 9, 9, "КТ к B" },
			CTS = { 52, 10, 26, 12, "КТ-спавн" },
		},
		edges = {
			{ "TS", "TL", "hv", w = 9 }, { "TL", "AApp", "hv", w = 9 }, { "AApp", "Ramp", "vh", w = 8 },
			{ "Ramp", "A", "vh", w = 8 },
			{ "TS", "TR", "hv", w = 9 }, { "TR", "BApp", "hv", w = 9 }, { "BApp", "BHall", "vh", w = 8, kind = "in" },
			{ "BHall", "B", "vh", w = 8, kind = "in" },
			{ "TS", "MidT", "hv", w = 9 }, { "MidT", "Keep", "hv", w = 8 }, { "Keep", "MidCT", "vh", w = 8 },
			{ "MidCT", "CTS", "vh", w = 9 },
			{ "Keep", "Arch", "hv", w = 7 }, { "Arch", "A", "vh", w = 8 },
			{ "MidCT", "B", "hv", w = 7 },
			{ "TL", "MidT", "hv", w = 7, kind = "in" },
			{ "CTS", "ACon", "hv" }, { "ACon", "A", "hv" },
			{ "CTS", "BCon", "hv" }, { "BCon", "B", "hv" },
		},
		props = {
			{ t = "pillar", 48, 46, 50, 48 }, { t = "pillar", 60, 46, 62, 48 },
			{ t = "pillar", 48, 58, 50, 60 }, { t = "pillar", 60, 58, 62, 60 },
			{ t = "stairs", 9, 38, 15, 46 },
			{ t = "water", 20, 21, 25, 26, c = "round" },
			{ t = "carpet", 72, 22, 84, 30, c = "red" },
			{ t = "box", 70, 19, 73, 22, c = "wood" }, { t = "box", 85, 30, 88, 33, c = "wood" },
			{ t = "box", 14, 28, 17, 31, c = "wood" }, { t = "box", 28, 17, 32, 20, c = "metal" },
			{ t = "lamp", 35, 44, 37, 46 }, { t = "lamp", 82, 44, 84, 46 }, { t = "lamp", 54, 31, 56, 33 },
			{ t = "rock", 4, 80, 10, 86, under = true }, { t = "rock", 90, 4, 96, 10, under = true },
			{ t = "barrel", 70, 84, 72, 86 }, { t = "barrel", 72, 87, 74, 89 },
		},
		def = { AAnchor = "A", ARotator = "Arch", Mid = "MidCT", BRotator = "BHall", BAnchor = "B" },
	},
	-----------------------------------------------------------------
	{
		id = "foundry",
		tBias = 0.4, -- поправка баланса атаки (подобрана прогонами движка)
		name = "Литейная",
		theme = "Металлургический цех над расплавом",
		floor = { 168, 164, 158 },
		floorIn = { 136, 132, 128 },
		wall = { 46, 44, 48 },
		siteColor = { 238, 132, 56 },
		nodes = {
			TS = { 50, 90, 28, 12, "Т-спавн" },
			TL = { 28, 80, 12, 9, "Погрузка" },
			TR = { 72, 80, 12, 9, "Котельная", kind = "in" },
			Vent = { 24, 64, 9, 9, "Вентиляция", kind = "in" },
			AApp = { 12, 56, 12, 17, "Склад", kind = "in" },
			BApp = { 88, 56, 12, 17, "Цех", kind = "in" },
			MidT = { 50, 72, 14, 9, "Конвейер" },
			Pipe = { 50, 56, 7, 9, "Трубы" },
			MidCT = { 50, 40, 17, 12, "Печь", kind = "in" },
			AShort = { 32, 40, 9, 9, "Мостик A" },
			BShort = { 68, 40, 9, 9, "Мостик B" },
			A = { 22, 22, 24, 19, "Плент A", site = "A" },
			B = { 78, 22, 24, 19, "Плент B", site = "B", extra = { { 86, 30, 94, 36 } } },
			ACon = { 38, 12, 9, 9, "КТ к A" },
			BCon = { 62, 12, 9, 9, "КТ к B" },
			CTS = { 50, 10, 21, 9, "КТ-спавн" },
		},
		edges = {
			{ "TS", "TL", "hv", w = 9 }, { "TL", "AApp", "hv", w = 9 }, { "AApp", "A", "vh", w = 9 },
			{ "TS", "TR", "hv", w = 9 }, { "TR", "BApp", "hv", w = 9, kind = "in" }, { "BApp", "B", "vh", w = 9 },
			{ "TS", "MidT", "vh", w = 10 }, { "MidT", "Pipe", "vh", w = 6 }, { "Pipe", "MidCT", "vh", w = 6 },
			{ "MidCT", "CTS", "vh", w = 9 },
			{ "MidCT", "AShort", "hv", w = 7 }, { "AShort", "A", "vh", w = 8 },
			{ "MidCT", "BShort", "hv", w = 7 }, { "BShort", "B", "vh", w = 8 },
			{ "TL", "Vent", "vh", w = 7, kind = "in" }, { "Vent", "AShort", "vh", w = 6, kind = "in" },
			{ "TR", "MidT", "hv", w = 7 },
			{ "CTS", "ACon", "hv" }, { "ACon", "A", "hv" },
			{ "CTS", "BCon", "hv" }, { "BCon", "B", "hv" },
		},
		props = {
			{ t = "glow", 36, 47, 64, 64, under = true },
			{ t = "planks", 47, 48, 53, 62, c = "metal" },
			{ t = "planks", 28, 37, 36, 43, c = "metal" }, { t = "planks", 64, 37, 72, 43, c = "metal" },
			{ t = "rail", 40, 70, 60, 74 },
			{ t = "box", 15, 18, 19, 22, c = "metal" }, { t = "box", 26, 25, 30, 29, c = "metal" },
			{ t = "box", 74, 17, 78, 21, c = "metal" }, { t = "box", 82, 25, 86, 28, c = "orange" },
			{ t = "barrel", 9, 52, 11, 54 }, { t = "barrel", 11, 60, 13, 62 },
			{ t = "barrel", 89, 51, 91, 53 }, { t = "barrel", 85, 59, 87, 61 },
			{ t = "glow", 46, 36, 54, 40 },
			{ t = "pillar", 44, 44, 46, 46 }, { t = "pillar", 54, 44, 56, 46 },
		},
		def = { AAnchor = "A", ARotator = "AShort", Mid = "MidCT", BRotator = "BShort", BAnchor = "B" },
	},
	-----------------------------------------------------------------
	{
		id = "glacier",
		tBias = -0.15, -- поправка баланса атаки (подобрана прогонами движка)
		void = "snow",
		name = "Ледник",
		theme = "Полярная станция во льдах",
		floor = { 224, 232, 240 },
		floorIn = { 172, 186, 202 },
		wall = { 84, 102, 124 },
		siteColor = { 84, 146, 230 },
		nodes = {
			TS = { 50, 90, 31, 12, "Т-спавн" },
			TL = { 24, 84, 12, 9, "Ангар", kind = "in" },
			TR = { 76, 84, 12, 9, "Гараж", kind = "in" },
			AApp = { 14, 60, 12, 19, "Ледяной склон" },
			A = { 20, 24, 28, 21, "Плент A", site = "A", extra = { { 8, 33, 14, 38 } } },
			AIce = { 34, 44, 9, 9, "Торосы" },
			MidT = { 50, 68, 14, 9, "Двор" },
			Antenna = { 52, 51, 14, 12, "Антенна" },
			MidCT = { 50, 32, 14, 9, "Лаборатория", kind = "in" },
			BTun = { 66, 58, 9, 9, "Туннель", kind = "in" },
			BApp = { 86, 62, 12, 17, "Бункер", kind = "in" },
			B = { 80, 24, 26, 21, "Плент B", site = "B", kind = "in" },
			ACon = { 36, 14, 9, 9, "КТ к A" },
			BCon = { 66, 13, 9, 9, "КТ к B", kind = "in" },
			CTS = { 50, 9, 26, 12, "КТ-спавн" },
		},
		edges = {
			{ "TS", "TL", "hv", w = 9 }, { "TL", "AApp", "hv", w = 9 }, { "AApp", "A", "vh", w = 9 },
			{ "TS", "TR", "hv", w = 9 }, { "TR", "BApp", "hv", w = 8, kind = "in" }, { "BApp", "B", "vh", w = 8, kind = "in" },
			{ "TS", "MidT", "vh", w = 10 }, { "MidT", "Antenna", "vh", w = 9 }, { "Antenna", "MidCT", "vh", w = 8 },
			{ "MidCT", "CTS", "vh", w = 9, kind = "in" },
			{ "Antenna", "AIce", "hv", w = 7 }, { "AIce", "A", "vh", w = 8 },
			{ "TR", "BTun", "vh", w = 6, kind = "in" }, { "BTun", "B", "vh", w = 6, kind = "in" },
			{ "MidCT", "B", "hv", w = 7, kind = "in" },
			{ "CTS", "ACon", "hv" }, { "ACon", "A", "hv" },
			{ "CTS", "BCon", "hv", kind = "in" }, { "BCon", "B", "hv", kind = "in" },
		},
		props = {
			{ t = "snow", 2, 2, 12, 10, under = true }, { t = "snow", 88, 86, 98, 96, under = true },
			{ t = "snow", 30, 70, 40, 78, under = true }, { t = "snow", 60, 72, 68, 80, under = true },
			{ t = "water", 26, 50, 32, 56, c = "ice", under = true },
			{ t = "rock", 31, 41, 34, 44, c = "ice" }, { t = "rock", 36, 46, 38, 48, c = "ice" },
			{ t = "pillar", 51, 50, 53, 52 },
			{ t = "glow", 47, 46, 57, 56, c = "blue" },
			{ t = "box", 13, 18, 17, 21, c = "metal" }, { t = "box", 25, 28, 29, 31, c = "blue" },
			{ t = "box", 75, 18, 79, 21, c = "metal" }, { t = "box", 84, 27, 88, 30, c = "metal" },
			{ t = "box", 20, 81, 24, 84, c = "orange" }, { t = "box", 78, 86, 81, 88, c = "orange" },
			{ t = "lamp", 49, 29, 51, 31 }, { t = "lamp", 65, 56, 67, 58 },
		},
		def = { AAnchor = "A", ARotator = "AIce", Mid = "MidCT", BRotator = "BTun", BAnchor = "B" },
	},
	-----------------------------------------------------------------
	{
		id = "metro",
		tBias = 0.05, -- поправка баланса атаки (подобрана прогонами движка)
		name = "Метро",
		theme = "Станция метро с путями через центр",
		floor = { 178, 182, 188 },
		floorIn = { 148, 152, 162 },
		wall = { 40, 44, 54 },
		siteColor = { 230, 96, 120 },
		nodes = {
			TS = { 50, 90, 28, 12, "Т-спавн" },
			TL = { 24, 80, 12, 12, "Эскалатор", kind = "in" },
			TR = { 76, 80, 12, 12, "Вестибюль", kind = "in" },
			AApp = { 12, 63, 9, 14, "Тоннель A", kind = "in" },
			BApp = { 88, 63, 9, 14, "Тоннель B", kind = "in" },
			MidT = { 50, 72, 12, 9, "Переход", kind = "in" },
			Tracks = { 50, 57, 76, 9, "Пути" },
			ALink = { 23, 45, 9, 9, "Платформа A" },
			BLink = { 77, 45, 9, 9, "Платформа B" },
			MidCT = { 50, 37, 14, 12, "Касса", kind = "in" },
			A = { 20, 24, 26, 19, "Плент A", site = "A" },
			B = { 80, 24, 26, 19, "Плент B", site = "B", kind = "in" },
			ACon = { 36, 13, 9, 9, "КТ к A", kind = "in" },
			BCon = { 64, 13, 9, 9, "КТ к B", kind = "in" },
			CTS = { 50, 9, 24, 12, "КТ-спавн", kind = "in" },
		},
		edges = {
			{ "TS", "TL", "hv", w = 9 }, { "TL", "AApp", "hv", w = 8, kind = "in" }, { "AApp", "A", "vh", w = 8 },
			{ "TS", "TR", "hv", w = 9 }, { "TR", "BApp", "hv", w = 8, kind = "in" }, { "BApp", "B", "vh", w = 8 },
			{ "TS", "MidT", "vh", w = 9 }, { "MidT", "Tracks", "vh", w = 8, kind = "in" }, { "Tracks", "MidCT", "vh", w = 8 },
			{ "MidCT", "CTS", "vh", w = 9, kind = "in" },
			{ "Tracks", "ALink", "hv", w = 8 }, { "ALink", "A", "vh", w = 8 },
			{ "Tracks", "BLink", "hv", w = 8 }, { "BLink", "B", "vh", w = 8 },
			{ "AApp", "Tracks", "hv", w = 7 }, { "BApp", "Tracks", "hv", w = 7 },
			{ "CTS", "ACon", "hv", kind = "in" }, { "ACon", "A", "hv", kind = "in" },
			{ "CTS", "BCon", "hv", kind = "in" }, { "BCon", "B", "hv", kind = "in" },
		},
		props = {
			{ t = "rail", 18, 55, 82, 59 },
			{ t = "pillar", 30, 48, 32, 50 }, { t = "pillar", 40, 48, 42, 50 }, { t = "pillar", 58, 48, 60, 50 },
			{ t = "pillar", 68, 48, 70, 50 },
			{ t = "box", 46, 40, 54, 42, c = "metal" },
			{ t = "stairs", 20, 76, 28, 84 }, { t = "stairs", 72, 76, 80, 84 },
			{ t = "box", 14, 20, 18, 23, c = "blue" }, { t = "box", 24, 27, 27, 30, c = "metal" },
			{ t = "box", 76, 19, 80, 22, c = "metal" }, { t = "box", 84, 26, 88, 29, c = "blue" },
			{ t = "lamp", 22, 44, 24, 46 }, { t = "lamp", 76, 44, 78, 46 }, { t = "lamp", 49, 70, 51, 72 },
			{ t = "carpet", 46, 33, 54, 36, c = "blue" },
		},
		def = { AAnchor = "A", ARotator = "ALink", Mid = "MidCT", BRotator = "BLink", BAnchor = "B" },
	},
	-----------------------------------------------------------------
	{
		id = "temple",
		tBias = 0.4, -- поправка баланса атаки (подобрана прогонами движка)
		void = "jungle",
		name = "Храм",
		theme = "Затерянный храм в джунглях",
		floor = { 198, 190, 158 },
		floorIn = { 150, 146, 122 },
		wall = { 48, 74, 54 },
		siteColor = { 226, 120, 70 },
		nodes = {
			TS = { 50, 90, 28, 12, "Т-спавн" },
			TL = { 26, 84, 12, 9, "Тропа" },
			TR = { 74, 84, 12, 9, "Руины" },
			AApp = { 12, 60, 12, 19, "Джунгли" },
			A = { 22, 24, 26, 21, "Плент A", site = "A", extra = { { 8, 30, 12, 36 } } },
			AStairs = { 34, 42, 9, 9, "Лестница A" },
			MidT = { 50, 69, 12, 9, "Канал" },
			Bridge = { 50, 54, 9, 9, "Мост" },
			MidCT = { 50, 36, 17, 12, "Алтарь", kind = "in" },
			BRuin = { 70, 48, 9, 9, "Колонны" },
			BApp = { 86, 62, 12, 17, "Водопад" },
			B = { 80, 24, 26, 21, "Плент B", site = "B" },
			ACon = { 36, 14, 9, 9, "КТ к A", kind = "in" },
			BCon = { 66, 14, 9, 9, "КТ к B" },
			CTS = { 50, 9, 26, 12, "КТ-спавн", kind = "in" },
		},
		edges = {
			{ "TS", "TL", "hv", w = 9 }, { "TL", "AApp", "hv", w = 9 }, { "AApp", "A", "vh", w = 9 },
			{ "TS", "TR", "hv", w = 9 }, { "TR", "BApp", "hv", w = 9 }, { "BApp", "B", "vh", w = 9 },
			{ "TS", "MidT", "vh", w = 9 }, { "MidT", "Bridge", "vh", w = 7 }, { "Bridge", "MidCT", "vh", w = 8 },
			{ "MidCT", "CTS", "vh", w = 9, kind = "in" },
			{ "MidCT", "AStairs", "hv", w = 8 }, { "AStairs", "A", "vh", w = 8 },
			{ "MidCT", "BRuin", "hv", w = 7 }, { "BRuin", "B", "vh", w = 8 },
			{ "TR", "BRuin", "vh", w = 7 },
			{ "TL", "AStairs", "vh", w = 6 },
			{ "CTS", "ACon", "hv", kind = "in" }, { "ACon", "A", "hv" },
			{ "CTS", "BCon", "hv" }, { "BCon", "B", "hv" },
		},
		props = {
			{ t = "water", 0, 50, 100, 58, under = true },
			{ t = "water", 18, 20, 24, 26, c = "round" },
			{ t = "planks", 47, 50, 53, 58 },
			{ t = "planks", 23, 50, 29, 58 },
			{ t = "tree", 2, 2, 12, 12, under = true }, { t = "tree", 88, 88, 98, 98, under = true },
			{ t = "tree", 30, 64, 40, 74, under = true }, { t = "tree", 60, 64, 68, 74, under = true },
			{ t = "tree", 90, 36, 98, 44, under = true }, { t = "tree", 2, 80, 8, 88, under = true },
			{ t = "pillar", 67, 45, 69, 47 }, { t = "pillar", 71, 45, 73, 47 },
			{ t = "pillar", 67, 49, 69, 51 }, { t = "pillar", 71, 49, 73, 51 },
			{ t = "stairs", 31, 39, 37, 45 },
			{ t = "plant", 12, 54, 15, 57 }, { t = "plant", 84, 70, 87, 73 }, { t = "plant", 24, 86, 27, 89 },
			{ t = "box", 27, 27, 31, 30, c = "stone" }, { t = "box", 76, 19, 80, 22, c = "stone" },
			{ t = "box", 84, 27, 88, 30, c = "stone" },
			{ t = "glow", 46, 33, 54, 39, c = "gold" },
		},
		def = { AAnchor = "A", ARotator = "AStairs", Mid = "MidCT", BRotator = "BRuin", BAnchor = "B" },
	},
}

Maps.LIST = {}
Maps.BY_ID = {}
Maps.IDS = {}

-- точки L-коридора между двумя узлами
local function cornerPoints(a, b, mode)
	if a.x == b.x or a.y == b.y then
		return {}
	end
	if mode == "vh" then
		return { { a.x, b.y } }
	end
	return { { b.x, a.y } }
end

local function rectFromSegment(x1, y1, x2, y2, w)
	local h = w / 2
	return {
		x1 = math.min(x1, x2) - h,
		y1 = math.min(y1, y2) - h,
		x2 = math.max(x1, x2) + h,
		y2 = math.max(y1, y2) + h,
	}
end

local function build(def)
	local m = {
		id = def.id,
		name = def.name,
		floor = def.floor,
		floorIn = def.floorIn or def.floor,
		wall = def.wall,
		siteColor = def.siteColor,
		theme = def.theme,
		void = def.void,
		tBias = def.tBias or 0,
		props = def.props or {},
		extras = {},
		def = def.def,
		nodes = {},
		nodeList = {},
		adj = {},
		edgeCorners = {},
		rects = {},
		rooms = {},
		corridors = {},
	}
	for id, n in pairs(def.nodes) do
		local node = { id = id, x = n[1], y = n[2], w = n[3], h = n[4], label = n[5], site = n.site, kind = n.kind }
		m.nodes[id] = node
		m.nodeList[#m.nodeList + 1] = node
		m.adj[id] = {}
		local r = { x1 = node.x - node.w / 2, y1 = node.y - node.h / 2, x2 = node.x + node.w / 2, y2 = node.y + node.h / 2, site = node.site }
		m.rects[#m.rects + 1] = r
		m.rooms[#m.rooms + 1] = { x1 = r.x1, y1 = r.y1, x2 = r.x2, y2 = r.y2, site = node.site, label = node.label, id = id, kind = n.kind }
		for _, e in ipairs(n.extra or {}) do
			local xr = { x1 = e[1], y1 = e[2], x2 = e[3], y2 = e[4], site = node.site, kind = n.kind, id = id }
			m.rects[#m.rects + 1] = xr
			m.extras[#m.extras + 1] = xr
		end
	end
	table.sort(m.nodeList, function(a, b)
		return a.id < b.id
	end)
	for _, e in ipairs(def.edges) do
		local a, b = m.nodes[e[1]], m.nodes[e[2]]
		assert(a and b, "bad edge on map " .. def.id .. ": " .. tostring(e[1]) .. "-" .. tostring(e[2]))
		local corners = cornerPoints(a, b, e[3])
		local pts = { { a.x, a.y } }
		for _, c in ipairs(corners) do
			pts[#pts + 1] = c
		end
		pts[#pts + 1] = { b.x, b.y }
		local len = 0
		for i = 1, #pts - 1 do
			local p, q = pts[i], pts[i + 1]
			len = len + math.abs(q[1] - p[1]) + math.abs(q[2] - p[2])
			local r = rectFromSegment(p[1], p[2], q[1], q[2], e.w or CORRIDOR)
			r.kind = e.kind
			m.rects[#m.rects + 1] = r
			m.corridors[#m.corridors + 1] = r
		end
		m.adj[a.id][#m.adj[a.id] + 1] = { to = b.id, len = len }
		m.adj[b.id][#m.adj[b.id] + 1] = { to = a.id, len = len }
		m.edgeCorners[a.id .. ">" .. b.id] = corners
		local rev = {}
		for i = #corners, 1, -1 do
			rev[#rev + 1] = corners[i]
		end
		m.edgeCorners[b.id .. ">" .. a.id] = rev
	end
	m.distCache = {}
	-- сетка пола 1x1 для быстрых проверок
	local grid = {}
	for gx = 0, 100 do
		for gy = 0, 100 do
			local cx, cy = gx + 0.5, gy + 0.5
			for _, r in ipairs(m.rects) do
				if cx >= r.x1 and cx <= r.x2 and cy >= r.y1 and cy <= r.y2 then
					grid[gx * 101 + gy] = true
					break
				end
			end
		end
	end
	m.grid = grid
	return m
end

for _, d in ipairs(DEFS) do
	local m = build(d)
	Maps.LIST[#Maps.LIST + 1] = m
	Maps.BY_ID[m.id] = m
	Maps.IDS[#Maps.IDS + 1] = m.id
end

function Maps.get(id)
	return Maps.BY_ID[id]
end

function Maps.name(id)
	local m = Maps.BY_ID[id]
	return m and m.name or tostring(id)
end

-- точка на полу?
function Maps.onFloor(m, x, y)
	if x < 0 or y < 0 or x > 100 or y > 100 then
		return false
	end
	return m.grid[math.floor(x) * 101 + math.floor(y)] == true
end

-- прямая видимость между точками (сэмплирование по отрезку)
function Maps.lineOfSight(m, x1, y1, x2, y2)
	local dx, dy = x2 - x1, y2 - y1
	local d = math.sqrt(dx * dx + dy * dy)
	local steps = math.max(1, math.floor(d / 1.2))
	for i = 1, steps - 1 do
		local t = i / steps
		if not Maps.onFloor(m, x1 + dx * t, y1 + dy * t) then
			return false
		end
	end
	return true
end

-- ближайший узел
function Maps.nearestNode(m, x, y)
	local best, bd = nil, math.huge
	for _, n in ipairs(m.nodeList) do
		local dx, dy = n.x - x, n.y - y
		local d = dx * dx + dy * dy
		if d < bd then
			bd = d
			best = n
		end
	end
	return best
end

-- зона точки: "A", "B" или nil
function Maps.zoneAt(m, x, y)
	for _, r in ipairs(m.rooms) do
		if r.site and x >= r.x1 - 6 and x <= r.x2 + 6 and y >= r.y1 - 6 and y <= r.y2 + 6 then
			return r.site
		end
	end
	return nil
end

-- Дейкстра: путь из узла from в узел to (список id)
function Maps.path(m, from, to)
	if from == to then
		return { from }
	end
	local key = from .. ">" .. to
	local cached = m.distCache[key]
	if cached then
		return cached.path, cached.len
	end
	local dist, prev, done = {}, {}, {}
	for id in pairs(m.nodes) do
		dist[id] = math.huge
	end
	dist[from] = 0
	while true do
		local u, ud = nil, math.huge
		for id, d in pairs(dist) do
			if not done[id] and d < ud then
				u, ud = id, d
			end
		end
		if not u or u == to then
			break
		end
		done[u] = true
		for _, e in ipairs(m.adj[u]) do
			local nd = ud + e.len
			if nd < dist[e.to] then
				dist[e.to] = nd
				prev[e.to] = u
			end
		end
	end
	local path = {}
	local cur = to
	while cur do
		table.insert(path, 1, cur)
		cur = prev[cur]
	end
	if path[1] ~= from then
		path = { from, to }
	end
	m.distCache[key] = { path = path, len = dist[to] }
	return path, dist[to]
end

-- Полилиния (список точек) по пути из узлов
function Maps.polyline(m, nodePath)
	local pts = {}
	for i = 1, #nodePath do
		local n = m.nodes[nodePath[i]]
		if i > 1 then
			local corners = m.edgeCorners[nodePath[i - 1] .. ">" .. nodePath[i]] or {}
			for _, c in ipairs(corners) do
				pts[#pts + 1] = { c[1], c[2] }
			end
		end
		pts[#pts + 1] = { n.x, n.y }
	end
	return pts
end

-- Данные для отрисовки на клиенте
function Maps.renderData(id)
	local m = Maps.BY_ID[id]
	return {
		id = m.id,
		name = m.name,
		floor = m.floor,
		floorIn = m.floorIn,
		wall = m.wall,
		siteColor = m.siteColor,
		rooms = m.rooms,
		corridors = m.corridors,
		extras = m.extras,
		props = m.props,
		void = m.void,
	}
end

return Maps

-- Смоук-тест: сервер + клиент в эмуляции Roblox, прокликиваем интерфейс
local Mock = dofile(ROOT .. "/tests/roblox_mock.lua")

local function run(path)
	local chunk, err = loadfile(ROOT .. "/" .. path)
	assert(chunk, err)
	local co = coroutine.create(chunk)
	local ok, e = coroutine.resume(co)
	if not ok then
		error(path .. ": " .. tostring(e))
	end
end

local function check(stage)
	if #Mock.errors > 0 then
		error("Ошибки на этапе '" .. stage .. "':\n" .. table.concat(Mock.errors, "\n"))
	end
	print("OK: " .. stage .. " (элементов UI: " .. Mock.countInstances() .. ")")
end

run("src/server/Main.server.lua")
run("src/client/App.client.lua")
check("запуск")

assert(Mock.hasText("CLUTCH"), "нет титульного экрана")
Mock.click("Новая карьера")
check("слоты")
Mock.click("Начать здесь")
Mock.click("Выбрать команду")
check("выбор команды")
Mock.click("Любительские")
Mock.click("Все", 1)
local rows = {}
for _, b in ipairs(Mock.findButtons("#", true)) do
	if rawget(b, "_props").Size and rawget(b, "_props").Size.yo == 28 then
		rows[#rows + 1] = b
	end
end
assert(#rows > 0, "нет строк команд")
rawget(rows[12], "_props").MouseButton1Click:Fire()
check("предпросмотр команды")
Mock.click("Продолжить")
check("создание менеджера")
Mock.click("Слабые")
Mock.click("+", 1)
Mock.click("▶", 1)
for _, o in ipairs(Mock.playerGui:GetDescendants()) do
	if rawget(o, "ClassName") == "TextBox" and rawget(o, "_props").PlaceholderText == "Ваше имя" then
		o.Text = "Тестовый Менеджер"
	end
end
Mock.click("НАЧАТЬ ИГРУ")
check("старт карьеры")
assert(Mock.hasText("НУЖЕН ОТВЕТ"), "нет обязательного ответа на цели")
Mock.click("ОБЫЧНЫЕ ЦЕЛИ")
check("цели сезона")
assert(Mock.hasText("ПРОДОЛЖИТЬ"), "нет кнопки продолжить")
Mock.click("Доверие владельца")
check("экран владельца")

local NAV = { "ТУРНИРЫ", "СОСТАВ", "ТАКТИКА", "ТРЕНИРОВКИ", "ПЕРСОНАЛ", "СКАУТИНГ", "ФИНАНСЫ", "ОРГАНИЗАЦИЯ", "БАЗА", "ГЛАВНАЯ" }
for _, n in ipairs(NAV) do
	Mock.click(n)
	check("экран " .. n)
end

-- тактика: другая карта, смена настроек
Mock.click("ТАКТИКА")
Mock.click("Оазис")
Mock.click("Давить B")
Mock.click("Авто")
check("тактика: действия")

-- перетаскивание точки игрока на карте
local pin
for _, b in ipairs(Mock.findButtons("", true)) do
	local sz = rawget(b, "_props").Size
	if sz and sz.xo == 88 and sz.yo == 20 then
		pin = b
		break
	end
end
assert(pin, "нет меток игроков на карте")
local MB1 = Enum.UserInputType.MouseButton1
rawget(pin, "_props").InputBegan:Fire({ UserInputType = MB1, Position = Vector2.new(10, 10) })
Mock.uis.InputChanged:Fire({ UserInputType = Enum.UserInputType.MouseMovement, Position = Vector2.new(60, 40) })
Mock.uis.InputEnded:Fire({ UserInputType = MB1, Position = Vector2.new(60, 40) })
check("тактика: перетаскивание точки")
assert(Mock.hasText("Сбросить точки"), "нет кнопки сброса точек")
Mock.click("Давить мид")
Mock.click("Стратегии атаки")
Mock.click("Добавить стратегию")
check("тактика: стратегия добавлена")
Mock.click("В ЗАЩИТЕ", -1)
Mock.click("Стак A", -1)
Mock.click("Добавить стратегию")
check("тактика: стратегия защиты")

-- тренировки
Mock.click("ТРЕНИРОВКИ")
Mock.click("Восстановление")
Mock.click("Отдых")
Mock.click("Гавань")
check("тренировки: действия")

-- профиль игрока из состава
Mock.click("СОСТАВ")
local playerRows = Mock.findButtons("ADR", true)
local squadRows = {}
for _, b in ipairs(Mock.findButtons("", true)) do
	if rawget(b, "_props").Size and rawget(b, "_props").Size.yo == 30 and rawget(b, "_props").Size.xs == 1 and rawget(b, "_props").Text == "" then
		squadRows[#squadRows + 1] = b
	end
end
assert(#squadRows > 0, "нет строк состава")
rawget(squadRows[1], "_props").MouseButton1Click:Fire()
check("быстрый профиль")
Mock.click("Открыть полный профиль")
check("профиль игрока")
Mock.click("Продлить контракт")
check("переговоры")
Mock.click("Предложить")
check("переговоры: предложение")
Mock.click("Отозвать")
check("переговоры: отзыв")

-- роли и язык команды
Mock.click("СОСТАВ")
Mock.click("Выбрать", 2)
Mock.click("Выбрать", -1)
check("роль: второй капитан")
Mock.click("Выбрать язык")
Mock.click("Автоматически", -1)
check("язык команды")

-- персонал: сравнение с лигой
Mock.click("ПЕРСОНАЛ")
for _, b in ipairs(Mock.findButtons("", true)) do
	local sz = rawget(b, "_props").Size
	if sz and sz.xo == 28 and sz.yo > 2 then
		rawget(b, "_props").MouseButton1Click:Fire()
		break
	end
end
assert(Mock.hasText("ЛУЧШИЙ"), "нет всплывающего сравнения персонала")
check("персонал: сравнение")

-- скаутинг: фильтры, быстрый профиль, переговоры
Mock.click("СКАУТИНГ")
Mock.click("Фильтры")
check("скаутинг: окно фильтров")
Mock.click("Свободные агенты", -1)
Mock.click("Энтри", -1)
Mock.click("Применить")
check("скаутинг: фильтры применены")
Mock.click("Сбросить")
Mock.click("Фильтры")
Mock.click("Свободные агенты", -1)
Mock.click("Применить")
local scoutRows = {}
for _, b in ipairs(Mock.findButtons("Свободный агент", true)) do
	local sz = rawget(b, "_props").Size
	if sz and sz.xs == 1 then
		scoutRows[#scoutRows + 1] = b
	end
end
assert(#scoutRows > 0, "нет свободных агентов в скаутинге")
rawget(scoutRows[1], "_props").MouseButton1Click:Fire()
check("скаутинг: быстрый профиль")
Mock.click("Открыть полный профиль")
check("профиль свободного агента")
if #Mock.findButtons("Предложить контракт") > 0 then
	Mock.click("Предложить контракт")
	check("переговоры со свободным агентом")
	Mock.click("Предложить")
	check("переговоры: ответ игрока")
end
-- скаутинг персонала и переговоры с персоналом
Mock.click("СКАУТИНГ")
Mock.click("Персонал", 1)
check("скаутинг: персонал")
Mock.click("Фильтры")
Mock.click("Аналитик", -1)
Mock.click("Заинтересованы", -1)
Mock.click("Применить")
check("скаутинг персонала: фильтр")
Mock.click("Профиль")
check("профиль специалиста")
if #Mock.findButtons("Предложить контракт") > 0 then
	Mock.click("Предложить контракт")
	if Mock.hasText("Условия контракта") then
		Mock.click("Предложить")
		check("переговоры с персоналом")
		Mock.click("Отозвать")
	end
end
check("персонал: переговоры")

-- финансы, база
Mock.click("ФИНАНСЫ")
Mock.click("Предложения")
check("финансы: окно предложений")
if #Mock.findButtons("Принять") > 0 then
	Mock.click("Принять")
end
check("финансы: спонсор")
Mock.click("● Месяц")
check("финансы: год")
Mock.click("ТУРНИРЫ")
Mock.click("Только доступные")
check("турниры: фильтр")
if #Mock.findButtons("📝") > 0 then
	Mock.click("📝")
	if #Mock.findButtons("Записаться", true) > 0 then
		Mock.click("Записаться", -1)
	end
end
check("турниры: запись")
Mock.click("БАЗА")
check("база")
local upBtns = Mock.findButtons("Улучшить ·")
if #upBtns > 0 then
	rawget(upBtns[1], "_props").MouseButton1Click:Fire()
	assert(Mock.hasText("ПОСЛЕ УЛУЧШЕНИЯ"), "нет окна сравнения улучшения")
	Mock.click("Отмена", -1)
end
check("база: окно улучшения")
Mock.click("ГЛАВНАЯ")
assert(Mock.hasText("ТРАНСФЕРЫ В МИРЕ"), "нет блока трансферов мира")
check("главная: календарь и новости")

-- рейтинги через меню
Mock.click("☰")
Mock.click("Мировой рейтинг команд")
check("рейтинг команд")
Mock.click("Менеджеры Roblox")
check("рейтинг менеджеров")

-- продвигаем время до матча
local reachedMatch = false
for i = 1, 60 do
	if Mock.hasText("К МАТЧУ") then
		reachedMatch = true
		break
	end
	-- отвечаем на письма и приглашения
	Mock.click("ГЛАВНАЯ")
	for _ = 1, 5 do
		if #Mock.findButtons("Принять приглашение") > 0 then
			Mock.click("Принять приглашение")
		elseif #Mock.findButtons("ОБЫЧНЫЕ ЦЕЛИ") > 0 then
			Mock.click("ОБЫЧНЫЕ ЦЕЛИ")
		elseif #Mock.findButtons("Отклонить") > 0 then
			Mock.click("Отклонить")
		end
	end
	if #Mock.findButtons("ПРОДОЛЖИТЬ") > 0 then
		Mock.click("ПРОДОЛЖИТЬ")
	elseif #Mock.findButtons("НУЖЕН ОТВЕТ") > 0 then
		Mock.click("НУЖЕН ОТВЕТ")
	end
	check("продолжить #" .. i)
end
assert(reachedMatch, "не дошли до матча")

-- письма с вложениями: отчёт перед матчем и отчёт скаута
local function openMail(prefix)
	for _, o in ipairs(Mock.playerGui:GetDescendants()) do
		if rawget(o, "ClassName") == "TextLabel" then
			local t = rawget(o, "_props").Text
			if t and t:sub(1, #prefix) == prefix then
				local par = o.Parent
				while par and rawget(par, "ClassName") ~= "TextButton" do
					par = par.Parent
				end
				if par then
					rawget(par, "_props").MouseButton1Click:Fire()
					return true
				end
			end
		end
	end
	return false
end
Mock.click("ГЛАВНАЯ")
assert(openMail("Отчёт перед матчем"), "нет письма с отчётом перед матчем")
check("письмо: отчёт перед матчем")
assert(Mock.hasText("Личные встречи"), "нет карточки отчёта")
Mock.click("Открыть отчёт")
assert(Mock.hasText("ВЕРОЯТНЫЙ СОСТАВ") and Mock.hasText("ОЖИДАЕМАЯ ТАКТИКА"), "нет полного отчёта")
check("полный отчёт перед матчем")
Mock.click("Закрыть", -1)
if openMail("Отчёт скаута") then
	assert(Mock.hasText("Интерес к вам") or Mock.hasText("Потенциал"), "нет карточки игрока в отчёте скаута")
	check("письмо: отчёт скаута")
	Mock.click("Открыть профиль")
	check("профиль из отчёта скаута")
	Mock.click("ГЛАВНАЯ")
end
Mock.click("К МАТЧУ")
check("предматчевый экран")
assert(Mock.hasText("ПРОГНОЗ РЕЙТИНГА") and Mock.hasText("КОМФОРТ"), "нет прогноза рейтинга или доски вето")
for _ = 1, 8 do
	if #Mock.findButtons("Авто-вето") == 0 then
		break
	end
	Mock.click("Авто-вето")
end
check("вето")
Mock.click("НАЧАТЬ КАРТУ")
check("матч: старт карты")
-- напутствие и установка перед картой
assert(Mock.hasText("НАПУТСТВИЕ"), "нет напутствия перед картой")
Mock.click("не подведите")
check("напутствие")
local reacted = false
for _, w in ipairs({ "Воодушевлён", "Собран", "Без изменений", "Подавлен", "Расстроен" }) do
	if Mock.hasText(w) then
		reacted = true
	end
end
assert(reacted, "нет реакции игроков на напутствие")
Mock.click("Полная закупка", -1)
Mock.click("В БОЙ", -1)
check("установка на раунд")
-- проигрываем несколько раундов
for r = 1, 6 do
	Mock.step(0.25, 400)
	Mock.flushDelays()
	check("матч: раунд " .. r)
end
assert(Mock.hasText("РАУНД"), "нет счётчика раундов")
assert(Mock.hasText("ШАНС НА КАРТЕ"), "нет шанса на победу")
Mock.click("Обзор")
assert(Mock.hasText("ПОЛНЫЕ ЗАКУПКИ") and Mock.hasText("ХОД КАРТЫ"), "нет обзора карты")
check("обзор карты")
Mock.click("Закрыть", -1)
Mock.click("Тайм-аут")
assert(Mock.hasText("УСТАНОВКА НА СЛЕДУЮЩИЙ РАУНД"), "нет окна тайм-аута")
check("тайм-аут: напутствие и установка")
Mock.click("В БОЙ", -1)
Mock.click("Досимулировать")
Mock.click("Досимулировать", -1)
check("матч: досимулировать")
for _ = 1, 3 do
	if #Mock.findButtons("СЛЕДУЮЩАЯ КАРТА") > 0 then
		Mock.click("СЛЕДУЮЩАЯ КАРТА")
		check("следующая карта")
		Mock.click("НАЧАТЬ КАРТУ")
		Mock.step(0.25, 200)
		Mock.flushDelays()
		Mock.click("Досимулировать")
		Mock.click("Досимулировать", -1)
		check("досимулировать следующую")
	end
end
if #Mock.findButtons("ЗАВЕРШИТЬ МАТЧ") == 0 then
	for _, b in ipairs(Mock.findButtons("", true)) do
		local t = rawget(b, "_props").Text
		if t and t ~= "" then io.write("[", t, "] ") end
	end
	print()
	for _, o in ipairs(Mock.playerGui:GetDescendants()) do
		if rawget(o, "ClassName") == "TextLabel" then
			local t = rawget(o, "_props").Text
			if t and (t:find("Карта") or t:find("серии") or t:find("Ошибка")) then print("LABEL", t) end
		end
	end
end
Mock.click("ЗАВЕРШИТЬ МАТЧ")
check("итог матча")
assert(Mock.hasText("Продолжить"), "нет окна итогов")
assert(Mock.hasText("Отчёт о матче"), "нет кнопки отчёта о матче")
Mock.click("Отчёт о матче", -1)
assert(Mock.hasText("МАТРИЦА УБИЙСТВ") and Mock.hasText("ПОСЛЕ МАТЧА"), "нет экрана отчёта о матче")
check("отчёт о матче")
Mock.click("Все карты")
Mock.click("ГЛАВНАЯ")
assert(openMail("Статья после матча"), "нет статьи после матча")
assert(Mock.hasText("MVP"), "нет MVP в статье")
check("статья после матча")
if #Mock.findButtons("ПРОДОЛЖИТЬ") > 0 then Mock.click("ПРОДОЛЖИТЬ") end
check("после матча")

-- сохранение
Mock.click("☰")
Mock.click("Сохранить игру")
check("сохранение")
local saved = false
for k in pairs(Mock.memStore) do
	if k:find("ClutchCareer_v1/u_424242", 1, true) then
		saved = true
	end
end
assert(saved, "сохранение не записано")
-- выход в меню и загрузка
Mock.click("☰")
Mock.click("Сохранить и выйти в меню")
check("главное меню")
assert(Mock.hasText("Продолжить") and Mock.hasText("Ваша карьера"), "нет продолжения в меню")
Mock.click("Загрузить игру")
Mock.click("Загрузить", -1)
check("загрузка слота")
Mock.click("☰")
Mock.click("Сохранить и выйти в меню")
-- своя организация во втором слоте
Mock.click("Новая карьера")
Mock.click("Начать здесь")
Mock.click("Создать команду")
check("экран создания")
for _, o in ipairs(Mock.playerGui:GetDescendants()) do
	if rawget(o, "ClassName") == "TextBox" then
		local ph = rawget(o, "_props").PlaceholderText or ""
		if ph:find("Северное", 1, true) then
			o.Text = "Северное Сияние"
		elseif ph == "NRL" then
			o.Text = "SVS"
		end
	end
end
Mock.click("🦅")
Mock.click("Далее: менеджер")
for _, o in ipairs(Mock.playerGui:GetDescendants()) do
	if rawget(o, "ClassName") == "TextBox" and rawget(o, "_props").PlaceholderText == "Ваше имя" then
		o.Text = "Второй"
	end
end
Mock.click("НАЧАТЬ ИГРУ")
check("своя организация")
assert(Mock.hasText("Северное Сияние"), "название организации не применено")
Mock.click("ОБЫЧНЫЕ ЦЕЛИ")
Mock.click("ОРГАНИЗАЦИЯ")
check("экран организации (своя)")
print("ВСЕ ПРОВЕРКИ ПРОЙДЕНЫ")

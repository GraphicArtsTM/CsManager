-- Скриншоты всех экранов (через render_harness.py)
local Mock = dofile(ROOT .. "/tests/roblox_mock.lua")
local function run(path)
	local chunk = assert(loadfile(ROOT .. "/" .. path))
	local co = coroutine.create(chunk)
	assert(coroutine.resume(co))
end
local function firstRow(h)
	for _, b in ipairs(Mock.findButtons("", true)) do
		local sz = rawget(b, "_props").Size
		if sz and sz.yo == h and sz.xs == 1 and rawget(b, "_props").Text == "" then
			return b
		end
	end
end
run("src/server/Main.server.lua")
run("src/client/App.client.lua")
Mock.snap("01_menu.png")
Mock.click("НОВАЯ КАРЬЕРА")
Mock.snap("02_slots.png")
Mock.click("Начать здесь")
Mock.snap("03_mode.png")
Mock.click("Выбрать команду")
Mock.click("Европа")
local rows = {}
for _, b in ipairs(Mock.findButtons("#", true)) do
	if rawget(b, "_props").Size and rawget(b, "_props").Size.yo == 28 then rows[#rows + 1] = b end
end
rawget(rows[9], "_props").MouseButton1Click:Fire()
Mock.snap("04_team_select.png")
Mock.click("Продолжить")
for _, o in ipairs(Mock.playerGui:GetDescendants()) do
	if rawget(o, "ClassName") == "TextBox" and rawget(o, "_props").PlaceholderText == "Ваше имя" then o.Text = "Алекс" end
end
Mock.click("▶", 1)
Mock.click("▶", 3)
Mock.snap("05_manager.png")
Mock.click("НАЧАТЬ ИГРУ")
Mock.snap("06_home_goals.png")
Mock.click("ОБЫЧНЫЕ ЦЕЛИ")
Mock.click("Доверие владельца")
Mock.snap("07_board.png")
local list = { { "Состав", "08_squad.png" }, { "Тактика", "09_tactics.png" }, { "Финансы", "10_finances.png" }, { "Турниры", "11_tournaments.png" }, { "Персонал", "12_staff.png" }, { "Тренировки", "12b_practice.png" } }
for _, it in ipairs(list) do
	Mock.click(it[1])
	Mock.snap(it[2])
end
Mock.click("Персонал")
for _, b in ipairs(Mock.findButtons("", true)) do
	local sz = rawget(b, "_props").Size
	if sz and sz.xo == 28 and sz.yo > 2 then rawget(b, "_props").MouseButton1Click:Fire() break end
end
Mock.snap("12c_staff_compare.png")
Mock.click("Тактика")
Mock.click("Стратегии атаки")
Mock.click("Добавить стратегию")
Mock.snap("09b_strats.png")
Mock.click("Состав")
Mock.click("Выбрать", 3)
Mock.snap("08b_role_modal.png")
Mock.click("Финансы")
Mock.click("Предложения")
Mock.snap("13_sponsor_offers.png")
Mock.click("Скаутинг")
Mock.click("Фильтры")
Mock.click("Энтри", -1)
Mock.snap("20_scout_filters.png")
Mock.click("Применить")
Mock.snap("21_scouting.png")
Mock.click("🔍 Скаут", 1)
Mock.click("🔍 Скаут", 2)
Mock.click("Персонал", 1)
Mock.snap("22_scout_staff.png")
Mock.click("Профиль")
Mock.snap("23_staff_profile.png")
if #Mock.findButtons("Предложить контракт") > 0 then
	Mock.click("Предложить контракт")
	if Mock.hasText("Условия контракта") then
		Mock.click("Предложить")
		Mock.snap("24_staff_negotiation.png")
		Mock.click("Отозвать")
	end
end
Mock.click("Организация")
Mock.snap("25_org.png")
Mock.click("База")
local ub = Mock.findButtons("Улучшить ·")
if ub[1] then rawget(ub[1], "_props").MouseButton1Click:Fire() end
Mock.snap("26_facility_upgrade.png")
Mock.click("Состав")
rawget(firstRow(30), "_props").MouseButton1Click:Fire()
Mock.snap("14_quick_profile.png")
Mock.click("Открыть полный профиль")
Mock.snap("14_player.png")
Mock.click("Продлить контракт")
Mock.snap("15_negotiation.png")
Mock.click("Отозвать")
Mock.click("☰")
Mock.click("Мировой рейтинг команд")
Mock.snap("16_rankings.png")
for i = 1, 60 do
	if Mock.hasText("К МАТЧУ") then break end
	Mock.click("Главная")
	for _ = 1, 4 do
		if #Mock.findButtons("Принять приглашение") > 0 then Mock.click("Принять приглашение")
		elseif #Mock.findButtons("ОБЫЧНЫЕ ЦЕЛИ") > 0 then Mock.click("ОБЫЧНЫЕ ЦЕЛИ")
		elseif #Mock.findButtons("Отклонить") > 0 then Mock.click("Отклонить") end
	end
	if #Mock.findButtons("ПРОДОЛЖИТЬ") > 0 then Mock.click("ПРОДОЛЖИТЬ") end
end
Mock.click("Главная")
Mock.snap("17_inbox.png")
local function openMail(prefix)
	for _, o in ipairs(Mock.playerGui:GetDescendants()) do
		if rawget(o, "ClassName") == "TextLabel" then
			local t = rawget(o, "_props").Text
			if t and t:sub(1, #prefix) == prefix then
				local par = o.Parent
				while par and rawget(par, "ClassName") ~= "TextButton" do par = par.Parent end
				if par then rawget(par, "_props").MouseButton1Click:Fire() return true end
			end
		end
	end
	return false
end
if openMail("Отчёт перед матчем") then
	Mock.snap("31_mail_prematch.png")
	Mock.click("Открыть отчёт")
	Mock.snap("32_prematch_report.png")
	Mock.click("Закрыть", -1)
end
Mock.click("К МАТЧУ")
Mock.snap("18_prematch.png")
for _ = 1, 8 do
	if #Mock.findButtons("Авто-вето") == 0 then break end
	Mock.click("Авто-вето")
end
Mock.snap("18b_prematch_ready.png")
Mock.click("НАЧАТЬ КАРТУ")
Mock.click("не подведите")
Mock.snap("33_pep_talk.png")
Mock.click("В БОЙ", -1)
Mock.step(0.25, 160)
Mock.snap("19_match.png")
Mock.step(0.25, 400)
Mock.flushDelays()
Mock.click("Обзор")
Mock.snap("34_overview.png")
Mock.click("Закрыть", -1)
-- доигрываем и ждём отчёт скаута
local function playMatch()
	for _ = 1, 8 do
		if #Mock.findButtons("Авто-вето") == 0 then break end
		Mock.click("Авто-вето")
	end
	for _ = 1, 3 do
		if #Mock.findButtons("НАЧАТЬ КАРТУ") > 0 then Mock.click("НАЧАТЬ КАРТУ") end
		Mock.click("Досимулировать")
		Mock.click("Досимулировать", -1)
		if #Mock.findButtons("СЛЕДУЮЩАЯ КАРТА") == 0 then break end
		Mock.click("СЛЕДУЮЩАЯ КАРТА")
	end
	Mock.click("ЗАВЕРШИТЬ МАТЧ")
	Mock.click("Продолжить")
end
-- первый матч доигрываем вручную, чтобы снять отчёт и статью
Mock.click("Досимулировать")
Mock.click("Досимулировать", -1)
for _ = 1, 3 do
	if #Mock.findButtons("СЛЕДУЮЩАЯ КАРТА") == 0 then break end
	Mock.click("СЛЕДУЮЩАЯ КАРТА")
	Mock.click("НАЧАТЬ КАРТУ")
	Mock.click("Досимулировать")
	Mock.click("Досимулировать", -1)
end
Mock.click("ЗАВЕРШИТЬ МАТЧ")
Mock.snap("35_summary.png")
Mock.click("Отчёт о матче", -1)
Mock.snap("36_match_report.png")
Mock.click("Главная")
if openMail("Статья после матча") then Mock.snap("37_article.png") end
for _ = 1, 30 do
	Mock.click("Главная")
	if openMail("Отчёт скаута") then
		Mock.snap("30_mail_scout.png")
		break
	end
	for _ = 1, 4 do
		if #Mock.findButtons("Принять приглашение") > 0 then Mock.click("Принять приглашение")
		elseif #Mock.findButtons("Подписать контракт") > 0 then Mock.click("Отозвать контракт")
		elseif #Mock.findButtons("Отклонить") > 0 then Mock.click("Отклонить") end
	end
	if #Mock.findButtons("ПРОДОЛЖИТЬ") > 0 then Mock.click("ПРОДОЛЖИТЬ")
	elseif #Mock.findButtons("К МАТЧУ") > 0 then
		Mock.click("К МАТЧУ")
		playMatch()
	end
end
print("screens done")

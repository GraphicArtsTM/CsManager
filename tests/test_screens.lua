-- Скриншоты всех экранов (через render_harness.py)
local Mock = dofile(ROOT .. "/tests/roblox_mock.lua")
local function run(path)
	local chunk = assert(loadfile(ROOT .. "/" .. path))
	local co = coroutine.create(chunk)
	assert(coroutine.resume(co))
end
run("src/server/Main.server.lua")
run("src/client/App.client.lua")
Mock.snap("01_start.png")
Mock.click("Встать у руля команды")
local rows = Mock.findButtons("Европа")
rawget(rows[3], "_props").MouseButton1Click:Fire()
Mock.snap("02_team_select.png")
Mock.click("НАЧАТЬ КАРЬЕРУ")
Mock.snap("03_home.png")
local list = { { "Состав", "04_squad.png" }, { "Тактика", "05_tactics.png" }, { "Тренировки", "06_practice.png" }, { "Персонал", "07_staff.png" }, { "Скаутинг", "08_scouting.png" }, { "Финансы", "09_finances.png" }, { "Организация", "10_org.png" }, { "База", "11_facilities.png" }, { "Турниры", "12_tournaments.png" } }
for _, it in ipairs(list) do
	Mock.click(it[1])
	Mock.snap(it[2])
end
Mock.click("Состав")
for _, b in ipairs(Mock.findButtons("", true)) do
	local sz = rawget(b, "_props").Size
	if sz and sz.yo == 28 and rawget(b, "_props").Text == "" then
		rawget(b, "_props").MouseButton1Click:Fire()
		break
	end
end
Mock.snap("13_player.png")
Mock.click("Продлить контракт")
Mock.snap("14_negotiation.png")
Mock.click("Отозвать")
Mock.click("☰")
Mock.click("Мировой рейтинг команд")
Mock.snap("15_rankings.png")
for i = 1, 60 do
	if Mock.hasText("К МАТЧУ") then break end
	Mock.click("Главная")
	while #Mock.findButtons("Принять приглашение") > 0 do Mock.click("Принять приглашение") end
	Mock.click("ПРОДОЛЖИТЬ")
end
Mock.click("К МАТЧУ")
Mock.snap("16_prematch.png")
for _ = 1, 8 do
	if #Mock.findButtons("Авто-вето") == 0 then break end
	Mock.click("Авто-вето")
end
Mock.click("НАЧАТЬ КАРТУ")
Mock.step(0.25, 30)
Mock.snap("17_match_start.png")
Mock.step(0.25, 140)
Mock.snap("18_match_mid.png")
print("screens done")

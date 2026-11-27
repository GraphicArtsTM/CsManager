-- Calendar: день 0 = 1 января START_YEAR
local Config = require(script.Parent.Config)

local Calendar = {}

local MDAYS = { 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }

local function isLeap(y)
	return (y % 4 == 0 and y % 100 ~= 0) or (y % 400 == 0)
end

local function daysInMonth(y, m)
	if m == 2 and isLeap(y) then
		return 29
	end
	return MDAYS[m]
end
Calendar.daysInMonth = daysInMonth

-- weekday для 1 января START_YEAR (1=Пн ... 7=Вс). 1 янв 2026 — четверг.
local function weekdayOfStart()
	-- формула Сакамото
	local y, m, d = Config.START_YEAR, 1, 1
	local t = { 0, 3, 2, 5, 0, 3, 5, 1, 4, 6, 2, 4 }
	if m < 3 then
		y = y - 1
	end
	local w = (y + math.floor(y / 4) - math.floor(y / 100) + math.floor(y / 400) + t[m] + d) % 7 -- 0=Вс
	if w == 0 then
		return 7
	end
	return w
end
local START_WD = weekdayOfStart()

function Calendar.toDate(day)
	local y, m = Config.START_YEAR, 1
	local d = day
	while true do
		local yl = isLeap(y) and 366 or 365
		if d >= yl then
			d = d - yl
			y = y + 1
		elseif d < 0 then
			y = y - 1
			d = d + (isLeap(y) and 366 or 365)
		else
			break
		end
	end
	while d >= daysInMonth(y, m) do
		d = d - daysInMonth(y, m)
		m = m + 1
	end
	local wd = ((START_WD - 1 + day) % 7) + 1
	return { y = y, m = m, d = d + 1, wd = wd }
end

function Calendar.fromDate(y, m, d)
	local day = 0
	for yy = Config.START_YEAR, y - 1 do
		day = day + (isLeap(yy) and 366 or 365)
	end
	for mm = 1, m - 1 do
		day = day + daysInMonth(y, mm)
	end
	return day + d - 1
end

function Calendar.format(day)
	local t = Calendar.toDate(day)
	return t.d .. " " .. Config.MONTHS[t.m] .. " " .. t.y
end

function Calendar.formatShort(day)
	local t = Calendar.toDate(day)
	return t.d .. " " .. Config.MONTHS_SHORT[t.m]
end

function Calendar.weekdayName(day)
	return Config.WEEKDAYS[Calendar.toDate(day).wd]
end

function Calendar.isMonthStart(day)
	return Calendar.toDate(day).d == 1
end

function Calendar.yearOf(day)
	return Calendar.toDate(day).y
end

-- день начала полугодия (1 янв / 1 июл) для данного дня
function Calendar.seasonStart(day)
	local t = Calendar.toDate(day)
	if t.m <= 6 then
		return Calendar.fromDate(t.y, 1, 1)
	end
	return Calendar.fromDate(t.y, 7, 1)
end

return Calendar

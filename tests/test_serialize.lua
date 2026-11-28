-- Проверка: структуры совместимы с DataStore/RemoteFunction (JSON-подобные правила Roblox)
local Career = require(script.Parent.Career)
local Views = require(script.Parent.Views)
local Live = require(script.Parent.LiveMatch)
local Tournaments = require(script.Parent.Tournaments)
local Maps = require(script.Parent.Maps)

local problems = 0
local function walk(v, path, seen)
  local t = type(v)
  if t == "number" then
    if v ~= v or v == math.huge or v == -math.huge then problems = problems + 1 print("BAD NUMBER", path) end
    return
  elseif t == "string" or t == "boolean" or t == "nil" then return
  elseif t ~= "table" then problems = problems + 1 print("BAD TYPE", t, path) return end
  if seen[v] then problems = problems + 1 print("CYCLE/SHARED", path) return end
  seen[v] = true
  local n, strKeys, numKeys, maxN = 0, 0, 0, 0
  for k in pairs(v) do
    n = n + 1
    if type(k) == "string" then strKeys = strKeys + 1
    elseif type(k) == "number" then numKeys = numKeys + 1 if k > maxN then maxN = k end
    else problems = problems + 1 print("BAD KEY TYPE", path) end
  end
  if strKeys > 0 and numKeys > 0 then problems = problems + 1 print("MIXED TABLE", path) end
  if numKeys > 0 and maxN ~= numKeys then problems = problems + 1 print("SPARSE ARRAY", path, numKeys, maxN) end
  for k, x in pairs(v) do walk(x, path .. "." .. tostring(k), seen) end
  seen[v] = nil
end

local function jsonLen(v)
  local t = type(v)
  if t == "table" then local s = 2 for k, x in pairs(v) do s = s + (type(k) == "string" and #k + 3 or 0) + jsonLen(x) + 1 end return s
  elseif t == "string" then return #v + 2
  elseif t == "number" then return #string.format("%.14g", v)
  else return 5 end
end

local save = Career.newCareer(4242, { mode = "team", rankIndex = 60 })
for i = 1, 40 do
  for _, it in ipairs(save.inbox) do
    if it.action and it.action.type == "invite" and not it.done then it.done = true Tournaments.respondInvite(save, it.action.tourId, true) end
  end
  local r = Career.continue(save)
  if r == "respond" then
    local it = require(script.Parent.News).pending(save)
    if it.action.type == "goals" then Career.Board.commit(save, "high") elseif it.action.type == "sign" then require(script.Parent.Transfers).respondSign(save, it.action.kind, it.action.id, true) else Career.respondBid(save, it.action.bidId, false) end
    it.done = true
  elseif r == "match" then
    local live = Live.create(save)
    local pre = Live.vetoState(save, live)
    walk(pre, "veto", {})
    local info = Live.startMap(save, live)
    walk(info, "mapInfo", {})
    local rr = Live.playRound(save, live, { t = "auto", ct = "auto", buy = "auto" })
    walk(rr, "round", {})
    walk(Live.preData(save, live), "preData", {})
    walk(Live.overview(save, live), "overview", {})
    walk(Live.pepOptions(save, live), "pep", {})
    Live.finalize(save, live)
  end
end
-- копия как в stripForSave
local copy = {}
for k, v in pairs(save) do if k ~= "usedNicks" and k ~= "usedTeamNames" and k ~= "stopFlag" then copy[k] = v end end
walk(copy, "save", {})
print("save json ~", jsonLen(copy), "bytes")
local uid = save.userTeamId
local team = save.teams[uid]
local views = {
  header = Views.header(save), home = Views.home(save), squad = Views.squad(save),
  player = Views.player(save, team.roster[1]), tactics = Views.tactics(save, Maps.IDS[2]),
  practice = Views.practice(save), staff = Views.staff(save), scouting = Views.scouting(save, {}),
  finances = Views.finances(save), org = Views.org(save), facilities = Views.facilities(save),
  tournaments = Views.tournaments(save), rankings = Views.rankings(save),
  board = Career.Board.view(save),
}
local tl = Views.tournaments(save).list
if tl[1] then views.tournament = Views.tournament(save, tl[1].id) end
if save.matchReports and save.matchReports[1] then views.matchReport = Views.matchReport(save, save.matchReports[1].id) end
print("match reports", save.matchReports and #save.matchReports or 0)
for name, v in pairs(views) do walk(v, "view:" .. name, {}) end
print("problems:", problems)
local nums = 0
local function cnt(v) if type(v) == "table" then for _, x in pairs(v) do cnt(x) end elseif type(v) == "number" then nums = nums + 1 end end
cnt(copy)
print("numbers in save", nums, "worst-case json ~", jsonLen(copy) + nums * 12)

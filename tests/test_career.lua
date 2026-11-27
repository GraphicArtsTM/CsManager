local Career = require(script.Parent.Career)
local Live = require(script.Parent.LiveMatch)
local Tournaments = require(script.Parent.Tournaments)
local Transfers = require(script.Parent.Transfers)
local Calendar = require(script.Parent.Calendar)
local Gen = require(script.Parent.Gen)
local Util = require(script.Parent.Util)

local t0 = os.clock()
local save = Career.newCareer(12345, { mode = "team", rankIndex = 30 })
local team = save.teams[save.userTeamId]
print("world created", os.clock() - t0, "team", team.name, team.rank, team.region, "players", Util.count(save.players))
local matches, wins = 0, 0
local guard = 0
while save.day < 400 and guard < 2000 do
  guard = guard + 1
  -- принять приглашения
  for _, it in ipairs(save.inbox) do
    if it.action and it.action.type == "invite" and not it.done then
      it.done = true
      Tournaments.respondInvite(save, it.action.tourId, true)
    end
  end
  local r = Career.continue(save)
  if r == "match" then
    local live = Live.create(save)
    local vs = Live.vetoState(save, live)
    if vs.userTurn then
      local ok, err = Live.veto(save, live, vs.maps[1].available and vs.maps[1].id or live.available[1])
    end
    if matches == 0 then
      local info = Live.startMap(save, live)
      local rr = Live.playRound(save, live, { t = "execA", ct = "stackA", buy = "auto" })
      print("first live round frames", #rr.frames, "winner", rr.winner, rr.reason)
      Live.timeout(save, live)
    end
    local sum = Live.finalize(save, live)
    matches = matches + 1
    if sum.won then wins = wins + 1 end
  elseif r == "fired" then
    print("FIRED on day", save.day)
    break
  end
end
local t = save.teams[save.userTeamId]
print("day", save.day, Calendar.format(save.day), "matches", matches, "wins", wins, "rank", t.rank, "pts", t.points, "balance", t.balance, "security", save.board.security, "time", os.clock()-t0)
print("tours", #save.tourOrder, "inbox", #save.inbox, "players", Util.count(save.players))
for i = 1, 10 do local tm = save.teams[save.rankingOrder[i]] print(i, tm.name, tm.region, tm.points, string.format("%.1f", tm.quality)) end
-- transfers smoke
local fa = Career.freeAgents(save)
table.sort(fa, function(a,b) return Gen.abilityScore(a) > Gen.abilityScore(b) end)
local p = fa[1]
print("best FA", p.nick, Gen.stars(p), Transfers.interest(save, p))
local ok, neg = Transfers.start(save, p.id)
print("neg start", ok, type(neg) == "table" and neg.message or neg)
if ok then
  local d = Transfers.demands(save, p)
  local ok2, n2 = Transfers.suggest(save, p.id, { status = d.status, salary = d.salary, expiry = save.day + 365*d.years, igl = d.igl, sniper = d.sniper, bonus = d.bonus })
  print("suggest", ok2, n2.agreed, n2.message)
  print("confirm", Transfers.confirm(save, p.id))
end
for i = 1, 5 do print(save.inbox[i].title) end
-- json size estimate
local function size(v, depth)
  local t = type(v)
  if t == "table" then local s = 2 for k, x in pairs(v) do s = s + size(k) + size(x) + 2 end return s
  elseif t == "string" then return #v + 2 elseif t == "number" then return #tostring(v) else return 5 end
end
print("approx save size bytes", size(save))

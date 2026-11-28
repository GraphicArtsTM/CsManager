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
  if r == "respond" then
    local News = require(script.Parent.News)
    local it = News.pending(save)
    if it.action.type == "goals" then Career.Board.commit(save, (save.day % 2 == 0) and "regular" or "high")
    elseif it.action.type == "bid" then Career.respondBid(save, it.action.bidId, false)
    elseif it.action.type == "sign" then require(script.Parent.Transfers).respondSign(save, it.action.kind, it.action.id, true) end
    it.done = true
  elseif r == "match" then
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
      -- напутствие после тайм-аута
      local po = Live.pepOptions(save, live)
      assert(po and po.available and #po.options == 5, "нет вариантов напутствия")
      local okP, pd = Live.pepTalk(save, live, po.options[1].id)
      assert(okP and pd.players[1].reaction, "напутствие не сработало")
      assert(not Live.pepTalk(save, live, po.options[1].id), "напутствие дважды подряд")
      local ov = Live.overview(save, live)
      assert(ov and ov.teams[1].players[1].moodLabel and ov.winProb, "нет обзора карты")
      local pd2 = Live.preData(save, live)
      assert(pd2.forecast.user.win.delta > 0 and pd2.forecast.user.loss.delta <= 0 and #pd2.board == 7, "нет прогноза")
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
local Board = Career.Board
local bv = Board.view(save)
for _, it in ipairs(bv.items) do print("BOARD", it.name, it.grade, it.text) end
for _, h in ipairs(bv.history) do print("SEASON", h.season, h.grade, h.level) end
local quals, myq = 0, 0
for _, id in ipairs(save.tourOrder) do local t = save.tours[id] if t.kind == "qual" then quals = quals + 1 if Util.find(t.teams, save.userTeamId) then myq = myq + 1 end end end
print("quals", quals, "user quals", myq)
local L = require(script.Parent.Ledger).year(save)
for k, v in pairs(L) do io.write(k, "=", v, " ") end print()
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
  for _ = 1, 4 do Career.advanceDay(save) end
  local it = require(script.Parent.News).pending(save)
  print("pending sign", it and it.title)
  if it and it.action.type == "sign" then
    local ok, sum = Transfers.respondSign(save, it.action.kind, it.action.id, true)
    print("signed", ok, ok and sum.title or sum)
  end
  -- персонал: переговоры и подписание
  local free
  for _, st in pairs(save.staff) do if not st.teamId and (st.rep or 0) < 2 then free = st break end end
  local okS, negS = Transfers.staffStart(save, free.id)
  local dS = Transfers.staffDemands(save, free)
  print("staff neg", okS, Transfers.staffSuggest(save, free.id, { role = dS.role, salary = dS.salary, expiry = save.day + 365 * dS.years }))
  print("staff confirm", Transfers.staffConfirm(save, free.id))
  for _ = 1, 4 do Career.advanceDay(save) end
  local it2 = require(script.Parent.News).pending(save)
  if it2 and it2.action.type == "sign" then
    local ok2, sum2 = Transfers.respondSign(save, it2.action.kind, it2.action.id, true)
    print("staff signed", ok2, ok2 and sum2.title or sum2)
  end
  print("world moves", save.worldMoves and #save.worldMoves, save.worldMoves and save.worldMoves[1] and save.worldMoves[1].text)
end
for i = 1, 5 do print(save.inbox[i].title) end
-- json size estimate
local function size(v, depth)
  local t = type(v)
  if t == "table" then local s = 2 for k, x in pairs(v) do s = s + size(k) + size(x) + 2 end return s
  elseif t == "string" then return #v + 2 elseif t == "number" then return #tostring(v) else return 5 end
end
print("approx save size bytes", size(save))
-- отчёты перед матчами с вложением
local nRep = 0
for _, it in ipairs(save.inbox) do
  if it.attach and it.attach.type == "prematch" then
    nRep = nRep + 1
    local Views = require(script.Parent.Views)
    local r = Views.prematchReport(save, it.attach.tourId, it.attach.matchId)
    assert(r == nil or (r.opp and #r.lineup > 0 and r.tactics.mentality), "битый отчёт перед матчем")
  end
end
print("prematch reports in inbox", nRep)
assert(nRep > 0, "нет отчётов перед матчем")
-- отчёты о матчах
local Views = require(script.Parent.Views)
assert(save.matchReports and #save.matchReports > 0, "нет отчётов о матчах")
local rep = Views.matchReport(save, save.matchReports[1].id)
assert(rep and #rep.views >= 2 and #rep.views[1].data.players[1] == 5, "битый отчёт о матче")
print("match report", rep.title, rep.views[1].data.rating[1], rep.mvp and rep.mvp.nick)
local nArt = 0
for _, it in ipairs(save.inbox) do
  if it.attach and it.attach.type == "article" then nArt = nArt + 1 end
end
assert(nArt > 0, "нет статей после матча")

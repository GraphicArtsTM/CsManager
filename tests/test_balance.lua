local Engine = require(script.Parent.MatchEngine)
local Maps = require(script.Parent.Maps)
local Config = require(script.Parent.Config)
local Util = require(script.Parent.Util)
local rng = Util.newRng(99)
local function mkTeam(base, lvl, side)
  local ps = {}
  for i = 1, 5 do
    local sk = {}
    for _, id in ipairs(Config.SKILLS) do sk[id] = lvl end
    ps[i] = { id = "p"..(base+i), nick = "P"..(base+i), skills = sk, posR = {}, fam = 60, mood = 60, energy = 80,
      defSlot = Config.DEF_SLOTS[i].id, attSlot = Config.ATT_SLOTS[i].id }
  end
  return { id = "t"..base, name = "Team"..base, short = "T"..base, startSide = side, players = ps, cohesion = 60, igl = 3, sniper = 4 }
end
local agg = {}
local function inc(k) agg[k] = (agg[k] or 0) + 1 end
local callsCount = {}
for _, mapId in ipairs(Maps.IDS) do
  for g = 1, 3 do
    local st = Engine.newMatch({ mapId = mapId, seed = g * 7 + #mapId * 13, teams = { mkTeam(0, 13, "CT"), mkTeam(10, 13, "T") } })
    while not st.finished do
      local r = Engine.playRound(st, nil, false)
      local planted = false
      for _, e in ipairs(r.events) do
        if e.type == "plant" then planted = true end
        if e.type == "call" then callsCount[e.text] = (callsCount[e.text] or 0) + 1 end
      end
      inc((planted and "planted:" or "noplant:") .. r.winnerSide .. ":" .. r.reason)
      inc("side:" .. r.winnerSide)
      inc("buy:" .. r.header.buyType[1] .. "/" .. r.header.buyType[2])
      inc("plan:" .. r.header.tPlan.style)
      agg.dur = (agg.dur or 0) + r.duration
      agg.n = (agg.n or 0) + 1
    end
  end
end
local ks = {} for k in pairs(agg) do ks[#ks+1]=k end table.sort(ks)
for _, k in ipairs(ks) do print(k, agg[k]) end
print("avg dur", agg.dur/agg.n)
for k,v in pairs(callsCount) do print("CALL", k, v) end

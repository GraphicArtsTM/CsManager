local Engine = require(script.Parent.MatchEngine)
local Maps = require(script.Parent.Maps)
local Config = require(script.Parent.Config)
local Util = require(script.Parent.Util)

local function mkPlayer(i, lvl, rng)
  local sk = {}
  for _, id in ipairs(Config.SKILLS) do sk[id] = Util.clamp(math.floor(rng:normal(lvl, 2)+0.5), 1, 20) end
  return { id = "p"..i, nick = "P"..i, skills = sk, posR = {Anchor=3,Rotator=3,Mid=3,Entry=3,Support=3,Lurker=3,Closer=3}, fam = 60, mood = 60, energy = 80 }
end

local function mkTeam(base, lvl, side, rng)
  local ps = {}
  for i = 1, 5 do
    local p = mkPlayer(base+i, lvl, rng)
    p.defSlot = Config.DEF_SLOTS[i].id
    p.attSlot = Config.ATT_SLOTS[i].id
    ps[i] = p
  end
  return { id = "t"..base, name = "Team"..base, short = "T"..base, startSide = side, players = ps, cohesion = 60, igl = 3, sniper = 4 }
end

local rng = Util.newRng(7)
local wins = {0,0}
local totalRounds, reasons = 0, {}
local t0 = os.clock()
for _, mapId in ipairs(Maps.IDS) do
  for g = 1, 4 do
    local lvlA, lvlB = 13, (g <= 2) and 13 or 10
    local st = Engine.newMatch({ mapId = mapId, seed = g * 101 + #mapId, teams = { mkTeam(0, lvlA, "CT", rng), mkTeam(10, lvlB, "T", rng) } })
    local r1 = Engine.playRound(st, nil, true)
    assert(r1.frames and #r1.frames > 5, "frames")
    Engine.simulateRest(st)
    wins[st.winner] = wins[st.winner] + 1
    for _, h in ipairs(st.history) do reasons[h.side..":"..h.reason] = (reasons[h.side..":"..h.reason] or 0) + 1 end
    totalRounds = totalRounds + st.round
    print(mapId, g, st.score[1], st.score[2], "rounds", st.round, "firstRoundDur", r1.duration, "events", #r1.events)
  end
end
print("wins", wins[1], wins[2], "avg rounds", totalRounds/28, "time", os.clock()-t0)
for k, v in pairs(reasons) do print(k, v) end
local st = Engine.newMatch({ mapId = "harbor", seed = 5, teams = { mkTeam(0, 13, "CT", rng), mkTeam(10, 13, "T", rng) } })
Engine.simulateRest(st)
for ti=1,2 do for _, s in ipairs(Engine.playerStats(st)[ti]) do print(ti, s.nick, s.k, s.d, s.a, s.adr, s.rating) end end

-- стратегии, свои точки, давление через мид, разброс, второй снайпер
local ta = mkTeam(0, 13, "T", rng)
ta.sniper2 = 2
ta.igl2 = 5
ta.tactics = Engine.defaultTactics()
ta.tactics.attack.sitePref = "Mid"
ta.tactics.attack.spread = "Spread"
ta.tactics.strats = { t = { { site = "B", style = "rush", weight = 4 }, { site = "A", style = "fake", weight = 1 } }, ct = { { setup = "stackA", weight = 2 } } }
ta.tactics.attSpots = { Lurker = "MidCT" }
ta.tactics.defSpots = { Mid = "BCon" }
local tb = mkTeam(10, 13, "CT", rng)
local st2 = Engine.newMatch({ mapId = "metro", seed = 77, teams = { ta, tb } })
Engine.simulateRest(st2)
print("strats match", st2.score[1], st2.score[2], "rounds", st2.round)

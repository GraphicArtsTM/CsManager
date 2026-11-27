local Gen = require(script.Parent.Gen)
local Career = require(script.Parent.Career)
local Util = require(script.Parent.Util)
local save = Career.newCareer(99, { mode = "team", rankIndex = 5 })
local hist = {}
local en = 0; local n = 0
for _, p in pairs(save.players) do
  if p.teamId and save.teams[p.teamId].rank <= 30 then
    n = n + 1
    if p.langs.en then en = en + 1 end
    for _, v in pairs(p.posR) do hist[v] = (hist[v] or 0) + 1 end
  end
end
local ks = {} for k in pairs(hist) do ks[#ks+1] = k end table.sort(ks)
for _, k in ipairs(ks) do io.write(k, ":", hist[k], "  ") end print()
print("top30 english share", en / n)
local t = save.teams[save.userTeamId]
local chem = Career.chemistry(save, t)
print("user team", t.name, "cohesion", t.cohesion, "cap", chem.cap, "lang", chem.lang)
local caps, confl = {}, 0
for _, tid in ipairs(save.teamOrder) do
  local c = Career.chemistry(save, save.teams[tid])
  caps[#caps+1] = c.cap; confl = confl + #c.conflicts
end
table.sort(caps)
print("cap min/median/max", caps[1], caps[math.floor(#caps/2)], caps[#caps], "avg conflicts", confl / #caps)

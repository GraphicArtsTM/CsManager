local Career = require(script.Parent.Career)
local Gen = require(script.Parent.Gen)
local save = Career.newCareer(12345, { mode = "team", rankIndex = 30 })
for _, idx in ipairs({1, 5, 15, 30, 60, 100, 140}) do
  local t = save.teams[save.rankingOrder[idx]]
  local b = Career.monthlyBreakdown(save, t)
  print(idx, t.name, string.format("q=%.1f", t.quality), "bal", t.balance, "owner", b.income.owner, "merch", b.income.merch, "sal", b.expenses.salaries, "staff", b.expenses.staff, "fac", b.expenses.facilities, "net", b.net)
end
local s2 = Career.newCareer(777, { mode = "custom", name = "Test Org", short = "TST", country = "RU" })
local t = s2.teams[s2.userTeamId]
local b = Career.monthlyBreakdown(s2, t)
print("custom", t.rank, "bal", t.balance, "owner", b.income.owner, "merch", b.income.merch, "sal", b.expenses.salaries, "staff", b.expenses.staff, "net", b.net)

--!strict
-- Print the balance report. Run with: lune run tests/balance.luau
-- The committed numbers live in docs/BALANCE.md.

local loadShared = require("./loader")
local BalanceSim = loadShared("BalanceSim")
local Format = loadShared("Format")

local report = BalanceSim.run(400)
print(string.format("days %d", report.days))
print(string.format("full-load fuel %s/MWh", Format.money(report.fullLoadCostPerMwh)))
print(string.format("naive %s", Format.money(report.naive)))
print(string.format("average %s", Format.money(report.average)))
print(string.format("expert %s", Format.money(report.expert)))
print(string.format("always-max %s", Format.money(report.alwaysMax)))
print(string.format("always-max best days %d", report.alwaysMaxBestDays))

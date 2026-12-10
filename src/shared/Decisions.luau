--!strict
-- Pure quotes and rules for each alarm choice.
-- Dollars are in-game profit, never Robux. The same inputs always give the same number.

local Config = require(script.Parent:WaitForChild("Config"))
local Modifiers = require(script.Parent:WaitForChild("Modifiers"))
local PlantModel = require(script.Parent:WaitForChild("PlantModel"))

local Decisions = {}

function Decisions.referenceMW(offered: number): number
	if offered <= 0 then
		return Config.Plant.BlockMediumMW
	end
	return math.clamp(offered, Config.Plant.MinimumLoadMW, Config.Plant.NameplateMW)
end

function Decisions.repeatTrip(startedHour: number, daySeed: number): boolean
	local modulus = Config.Decisions.RepeatTripModulus
	if modulus <= 1 then
		return false
	end
	local mixed = math.abs(math.floor(startedHour) * 17 + math.floor(daySeed)) % modulus
	return mixed == 0
end

function Decisions.filterShouldTrip(hoursOnDerate: number): boolean
	return hoursOnDerate >= Config.Decisions.FilterTripAfterHours
end

local function hourProfit(mw: number, price: number, ambient: number, derate: number, heatMultiplier: number): number
	local mods = Modifiers.identity()
	mods.heatRateMultiplier = heatMultiplier
	local result = PlantModel.simulateHour({
		previousMW = mw,
		scheduledMW = mw,
		tripped = false,
		startupHoursRemaining = 0,
		ambientF = ambient,
		capacityDerateFraction = derate,
		pricePerMwh = price,
		holdSetpoint = true,
		modifiers = mods,
	})
	return result.profit
end

function Decisions.hourMargin(price: number, offeredMW: number): number
	local mw = Decisions.referenceMW(offeredMW)
	return hourProfit(mw, price, Config.Plant.DefaultAmbientF, 0, 1)
end

-- Deterministic stand-in for "about 60% of the time the protection was real."
function Decisions.bypassDamaged(startedHour: number, daySeed: number): boolean
	local percent = Config.Decisions.BypassDamagePercent
	if percent <= 0 then
		return false
	end
	if percent >= 100 then
		return true
	end
	local roll = math.abs(math.floor(startedHour) * 31 + math.floor(daySeed) * 13) % 100
	return roll < percent
end

-- Dollar hit if the bypass was wrong: the repair plus the margin given up by staying
-- offline for the rest of today. A negative margin is not treated as a gain.
function Decisions.bypassFailureCost(price: number, offeredMW: number, hoursRemaining: number): number
	local margin = math.max(0, Decisions.hourMargin(price, offeredMW))
	local hours = math.max(0, hoursRemaining)
	return -(Config.Decisions.BypassRepairDollars + margin * hours)
end

-- Expected change versus having stayed online. Lucky is $0 (the unit is already back).
-- Unlucky is the repair, the rest of this day, and a late start tomorrow.
-- At the default chance and repair bill this is worse than either real restart.
function Decisions.bypassExpectedImpact(price: number, offeredMW: number, hoursRemaining: number): number
	local chance = Config.Decisions.BypassDamagePercent / 100
	local margin = Decisions.hourMargin(price, offeredMW)
	local hours = math.max(0, hoursRemaining)
	local lucky = 0
	local lostToday = math.max(0, margin) * hours
	local lostTomorrow = math.max(0, margin) * Config.Decisions.BypassNextDayLateHours
	local unlucky = -Config.Decisions.BypassRepairDollars - lostToday - lostTomorrow
	return (1 - chance) * lucky + chance * unlucky
end

-- Change in day profit versus running the quoted hour at full available output.
-- Negative means the choice costs the day money.
function Decisions.impact(
	choice: string,
	price: number,
	offeredMW: number,
	hoursLeft: number,
	startedHour: number,
	daySeed: number
): number
	local mw = Decisions.referenceMW(offeredMW)
	local ambient = Config.Plant.DefaultAmbientF
	local hours = math.max(1, hoursLeft)
	local full = hourProfit(mw, price, ambient, 0, 1)

	if choice == "SwapFilterNow" then
		local offlineHours = Config.Decisions.FilterSwapOfflineHours
		return -full * offlineHours
	end
	if choice == "RunDerated" then
		local derated = hourProfit(mw, price, ambient, 0.18, Config.Decisions.FilterDerateHeatRateMultiplier)
		return (derated - full) * Config.Decisions.FilterTripAfterHours
	end
	if choice == "InletFogging" then
		local hot = hourProfit(mw, price, 102, 0, 1)
		local cooled = hourProfit(mw, price, Config.Decisions.FoggingEffectiveAmbientF, 0, 1)
		return (cooled - hot) * hours - Config.Decisions.FoggingCostDollars
	end
	if choice == "RideItOut" then
		local normal = hourProfit(mw, price, ambient, 0, 1)
		local hot = hourProfit(mw, price, 102, 0, 1)
		return (hot - normal) * hours
	end
	if choice == "BypassTrip" then
		return Decisions.bypassExpectedImpact(price, offeredMW, hours)
	end
	if choice == "HotRestart" then
		local startupHours = Config.Plant.StartupHours
		local lost = full * startupHours + Config.Plant.StartupFuelCostDollars
		if Decisions.repeatTrip(startedHour, daySeed) then
			lost = lost + full * Config.Decisions.RepeatTripHours
		end
		return -lost
	end
	if choice == "InvestigateFirst" then
		local lost = full * Config.Decisions.InvestigateHours + Config.Decisions.InvestigateFuelCostDollars
		return -lost
	end
	if choice == "SecureOffline" then
		return -full * Config.Decisions.AlarmSecureOfflineHours
	end
	if choice == "HoldDerate" then
		local derated = hourProfit(mw, price, ambient, Config.Decisions.AlarmDerateFraction, 1)
		return (derated - full) * Config.Decisions.AlarmHoldHours
	end
	if choice == "RideAlarm" then
		local derated = hourProfit(mw, price, ambient, Config.Decisions.AlarmDerateFraction, 1)
		local whileRiding = (derated - full) * Config.Decisions.AlarmRideHours
		return whileRiding - full * Config.Decisions.AlarmRideHours
	end
	return 0
end

return Decisions

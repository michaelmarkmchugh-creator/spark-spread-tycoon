--!strict
-- Many market days for the four bidding habits.
-- Naive holds Medium every hour. The pre-filled default is the block suggestion,
-- which is also what an untouched player runs. Expert runs Max only when the
-- forecast covers fuel plus a small spike cushion. Always-Max never is.

local BidPlan = require(script.Parent:WaitForChild("BidPlan"))
local Config = require(script.Parent:WaitForChild("Config"))
local DayType = require(script.Parent:WaitForChild("DayType"))
local MarketModel = require(script.Parent:WaitForChild("MarketModel"))
local Modifiers = require(script.Parent:WaitForChild("Modifiers"))
local PlantModel = require(script.Parent:WaitForChild("PlantModel"))
local Rng = require(script.Parent:WaitForChild("Rng"))

local BalanceSim = {}

export type Report = {
	days: number,
	naive: number,
	average: number,
	prefilled: number,
	auto: number,
	expert: number,
	alwaysMax: number,
	alwaysMaxBestDays: number,
	fullLoadCostPerMwh: number,
}

-- About the expected spike (5% of a $70 to $180 add). Bidding this far under
-- fuel cost is a coin flip, not a plan.
local SPIKE_CUSHION = 6

function BalanceSim.fullLoadCostPerMwh(): number
	local mw = Config.Plant.NameplateMW
	local result = PlantModel.simulateHour({
		previousMW = mw,
		scheduledMW = mw,
		tripped = false,
		startupHoursRemaining = 0,
		ambientF = Config.Plant.DefaultAmbientF,
		capacityDerateFraction = 0,
		pricePerMwh = 0,
		holdSetpoint = true,
		modifiers = Modifiers.identity(),
	})
	return -result.profit / math.max(mw, 1)
end

function BalanceSim.play(schedule: { number }, prices: { number }, fuelMultiplier: number?): number
	local previous = 0
	local total = 0
	local hours = Config.Round.MarketHours
	local mods = Modifiers.identity()
	if typeof(fuelMultiplier) == "number" and fuelMultiplier > 0 then
		mods.fuelPriceMultiplier = fuelMultiplier
	end
	for hour = 1, hours do
		local result = PlantModel.simulateHour({
			previousMW = previous,
			scheduledMW = schedule[hour] or 0,
			tripped = false,
			startupHoursRemaining = 0,
			ambientF = Config.Plant.DefaultAmbientF,
			capacityDerateFraction = 0,
			pricePerMwh = prices[hour] or 0,
			holdSetpoint = hour == 1 and previous <= 0,
			modifiers = mods,
		})
		total = total + result.profit
		previous = result.outputMW
	end
	return total
end

function BalanceSim.schedules(forecast: { number }, day: DayType.Kind?): { [string]: { number } }
	local hours = Config.Round.MarketHours
	local naive = BidPlan.naiveSchedule()
	local alwaysMax = table.create(hours, Config.Plant.NameplateMW)
	local fuel = if day ~= nil then day.fuelMultiplier else 1
	local average = BidPlan.suggestedSchedule(forecast, day)
	local auto = BidPlan.autoSchedule(forecast, day)
	local expert = table.create(hours, 0)
	local cost = BalanceSim.fullLoadCostPerMwh() * fuel
	for hour = 1, hours do
		local price = forecast[hour] or 0
		expert[hour] = if price >= cost - SPIKE_CUSHION then Config.Plant.NameplateMW else 0
	end
	return {
		naive = naive,
		average = average,
		auto = auto,
		expert = expert,
		alwaysMax = alwaysMax,
	}
end

function BalanceSim.run(days: number): Report
	local totals = {
		naive = 0,
		average = 0,
		prefilled = 0,
		auto = 0,
		expert = 0,
		alwaysMax = 0,
	}
	local maxBest = 0
	local count = math.max(1, math.floor(days))
	for seed = 1, count do
		local rng = Rng.new(seed * 997 + 13)
		local forecast = MarketModel.buildForecast(rng)
		local actual = table.create(Config.Round.MarketHours, 0)
		for hour = 1, Config.Round.MarketHours do
			actual[hour] = MarketModel.clearPrice(rng, forecast[hour], 0)
		end
		local plans = BalanceSim.schedules(forecast)
		local scored = {
			naive = BalanceSim.play(plans.naive, actual),
			average = BalanceSim.play(plans.average, actual),
			expert = BalanceSim.play(plans.expert, actual),
			alwaysMax = BalanceSim.play(plans.alwaysMax, actual),
		}
		totals.naive = totals.naive + scored.naive
		totals.average = totals.average + scored.average
		totals.prefilled = totals.prefilled + scored.average
		totals.auto = totals.auto + BalanceSim.play(plans.auto, actual)
		totals.expert = totals.expert + scored.expert
		totals.alwaysMax = totals.alwaysMax + scored.alwaysMax
		if
			scored.alwaysMax > scored.expert
			and scored.alwaysMax > scored.average
			and scored.alwaysMax > scored.naive
		then
			maxBest = maxBest + 1
		end
	end
	return {
		days = count,
		naive = totals.naive / count,
		average = totals.average / count,
		prefilled = totals.prefilled / count,
		auto = totals.auto / count,
		expert = totals.expert / count,
		alwaysMax = totals.alwaysMax / count,
		alwaysMaxBestDays = maxBest,
		fullLoadCostPerMwh = BalanceSim.fullLoadCostPerMwh(),
	}
end

function BalanceSim.runKind(days: number, kindId: string): Report
	local day = DayType.get(kindId)
	local totals = { naive = 0, average = 0, prefilled = 0, auto = 0, expert = 0, alwaysMax = 0 }
	local count = math.max(1, math.floor(days))
	for seed = 1, count do
		local rng = Rng.new(seed * 997 + 13)
		local forecast = DayType.shape(day, MarketModel.buildForecast(rng))
		local actual = table.create(Config.Round.MarketHours, 0)
		for hour = 1, Config.Round.MarketHours do
			actual[hour] =
				MarketModel.clearPrice(rng, forecast[hour] or 0, 0, DayType.floor(day, hour), DayType.cap(day, hour))
		end
		local plans = BalanceSim.schedules(forecast, day)
		local naiveProfit = BalanceSim.play(plans.naive, actual, day.fuelMultiplier)
		local suggestedProfit = BalanceSim.play(plans.average, actual, day.fuelMultiplier)
		totals.naive = totals.naive + naiveProfit
		totals.average = totals.average + suggestedProfit
		totals.prefilled = totals.prefilled + suggestedProfit
		totals.auto = totals.auto + BalanceSim.play(plans.auto, actual, day.fuelMultiplier)
		totals.expert = totals.expert + BalanceSim.play(plans.expert, actual, day.fuelMultiplier)
		totals.alwaysMax = totals.alwaysMax + BalanceSim.play(plans.alwaysMax, actual, day.fuelMultiplier)
	end
	return {
		days = count,
		naive = totals.naive / count,
		average = totals.average / count,
		prefilled = totals.prefilled / count,
		auto = totals.auto / count,
		expert = totals.expert / count,
		alwaysMax = totals.alwaysMax / count,
		alwaysMaxBestDays = 0,
		fullLoadCostPerMwh = BalanceSim.fullLoadCostPerMwh() * day.fuelMultiplier,
	}
end

return BalanceSim

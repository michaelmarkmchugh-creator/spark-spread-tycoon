--!strict
-- Day-ahead plan at forecast prices. Each hour is offered as bid, already online,
-- so the number is energy, revenue, fuel, and margin before the real-time clear.

local Config = require(script.Parent:WaitForChild("Config"))
local Modifiers = require(script.Parent:WaitForChild("Modifiers"))
local PlantModel = require(script.Parent:WaitForChild("PlantModel"))

local PlanEstimate = {}

export type Quote = {
	energyMwh: number,
	revenue: number,
	fuel: number,
	margin: number,
}

function PlanEstimate.quote(schedule: { number }, prices: { number }, fuelMultiplier: number?): Quote
	local energy = 0
	local revenue = 0
	local fuel = 0
	local ambient = Config.Plant.DefaultAmbientF
	local mods = Modifiers.identity()
	if typeof(fuelMultiplier) == "number" and fuelMultiplier > 0 then
		mods.fuelPriceMultiplier = fuelMultiplier
	end
	for hour = 1, Config.Round.MarketHours do
		local offered = schedule[hour] or 0
		local price = prices[hour] or 0
		local result = PlantModel.simulateHour({
			previousMW = offered,
			scheduledMW = offered,
			tripped = false,
			startupHoursRemaining = 0,
			ambientF = ambient,
			capacityDerateFraction = 0,
			pricePerMwh = price,
			holdSetpoint = true,
			modifiers = mods,
		})
		energy = energy + result.outputMW
		revenue = revenue + result.revenue
		fuel = fuel + result.fuelCost
	end
	return {
		energyMwh = energy,
		revenue = revenue,
		fuel = fuel,
		margin = revenue - fuel,
	}
end

return PlanEstimate

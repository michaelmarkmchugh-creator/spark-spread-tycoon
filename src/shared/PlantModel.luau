--!strict
-- Pure 1x1 combined-cycle dispatch for one market hour.
-- Money per hour = (price × MW) − fuel. Fuel uses the net plant heat rate.

local Config = require(script.Parent:WaitForChild("Config"))
local Format = require(script.Parent:WaitForChild("Format"))
local Modifiers = require(script.Parent:WaitForChild("Modifiers"))

local PlantModel = {}

export type HourInput = {
	previousMW: number,
	scheduledMW: number,
	tripped: boolean,
	startupHoursRemaining: number,
	ambientF: number,
	capacityDerateFraction: number,
	pricePerMwh: number,
	holdSetpoint: boolean,
	modifiers: Modifiers.ModifierContext?,
}

export type HourResult = {
	outputMW: number,
	gtMW: number,
	stMW: number,
	heatRateBtuPerKwh: number,
	fuelCost: number,
	revenue: number,
	profit: number,
	tripped: boolean,
	startupHoursRemaining: number,
	online: boolean,
	rampLimited: boolean,
	clampedToMinimum: boolean,
	clampedToAvailable: boolean,
}

function PlantModel.availableMW(ambientF: number, derateFraction: number, modifiers: Modifiers.ModifierContext?): number
	local plant = Config.Plant
	local mods = Modifiers.sanitize(modifiers)
	local over = math.max(0, ambientF - plant.AmbientDerateStartF)
	local ambientFactor = 1 - over * plant.AmbientCapacityLossPerDegreeF
	ambientFactor = math.clamp(ambientFactor, plant.MinimumCapacityFraction, 1)
	local derate = math.clamp(derateFraction, 0, plant.MaxScenarioDerateFraction)
	local nameplate = math.max(plant.NameplateMW, 1)
	return math.max(0, nameplate * ambientFactor * (1 - derate) * mods.capacityMultiplier)
end

function PlantModel.heatRateBtuPerKwh(outputMW: number, ambientF: number, modifiers: Modifiers.ModifierContext?): number
	local plant = Config.Plant
	local mods = Modifiers.sanitize(modifiers)
	local nameplate = math.max(plant.NameplateMW, 1)
	local fraction = math.clamp(outputMW / nameplate, 0, 1)
	local minFraction = math.clamp(plant.MinimumLoadMW / nameplate, 0, 0.99)
	local span = math.max(0.0001, 1 - minFraction)
	local loadPenalty = math.clamp((1 - fraction) / span, 0, 1)
	local partMultiplier = 1 + (plant.PartLoadHeatRateMultiplier - 1) * loadPenalty
	local ambientPenalty = math.max(0, ambientF - plant.AmbientReferenceF) * plant.AmbientHeatRatePerDegreeF
	return plant.FullLoadHeatRateBtuPerKwh * partMultiplier * (1 + ambientPenalty) * mods.heatRateMultiplier
end

-- Returns the MW to store and a player-facing note (empty when the offer was fine).
function PlantModel.sanitizeOffer(mw: number): (number, string)
	local plant = Config.Plant
	if typeof(mw) ~= "number" or mw ~= mw or mw == math.huge or mw == -math.huge then
		return plant.DefaultOfferMW[1] or plant.EcoOfferMW, "That offer was not a number. Restored a safe value."
	end
	if mw <= 0.5 then
		return 0, ""
	end
	local rounded = math.floor(mw + 0.5)
	if rounded < plant.MinimumLoadMW then
		return plant.MinimumLoadMW,
			string.format("Below minimum load. Holding %d MW. Choose 0 to take the unit offline.", plant.MinimumLoadMW)
	end
	if rounded > plant.NameplateMW then
		return plant.NameplateMW, string.format("Capped at nameplate %d MW.", plant.NameplateMW)
	end
	return rounded, ""
end

function PlantModel.trimOffer(mw: number, available: number): number
	local plant = Config.Plant
	if mw <= 0 then
		return 0
	end
	local cap = math.floor(math.max(0, available) + 0.0001)
	if cap < plant.MinimumLoadMW then
		return 0
	end
	if mw > cap then
		return cap
	end
	return mw
end

function PlantModel.presetSchedule(name: string): { number }?
	local plant = Config.Plant
	local hours = Config.Round.MarketHours
	if name == "Recommended" then
		local copy = table.clone(plant.DefaultOfferMW)
		return copy
	end
	if name == "FullLoad" then
		local schedule = table.create(hours, plant.NameplateMW)
		return schedule
	end
	if name == "Eco" then
		local schedule = table.create(hours, plant.EcoOfferMW)
		return schedule
	end
	if name == "OfflineOvernight" then
		local schedule = table.clone(plant.DefaultOfferMW)
		local offlineHours = math.clamp(plant.OvernightOfflineHours, 0, hours)
		for hour = 1, offlineHours do
			schedule[hour] = 0
		end
		return schedule
	end
	return nil
end

local function splitOutput(outputMW: number): (number, number)
	local plant = Config.Plant
	local nameplate = math.max(plant.NameplateMW, 1)
	local gasShare = plant.GasTurbineNameplateMW / nameplate
	local gasMW = outputMW * gasShare
	local steamMW = outputMW - gasMW
	return gasMW, steamMW
end

function PlantModel.simulateHour(input: HourInput): HourResult
	local plant = Config.Plant
	local mods = Modifiers.sanitize(input.modifiers)
	local available = PlantModel.availableMW(input.ambientF, input.capacityDerateFraction, mods)

	local output = 0
	local fuel = 0
	local heatRate = 0
	local tripped = input.tripped
	local startupLeft = math.max(0, input.startupHoursRemaining)
	local rampLimited = false
	local clampedToMinimum = false
	local clampedToAvailable = false

	if tripped then
		output = 0
		startupLeft = 0
	elseif startupLeft > 0 then
		output = 0
		local hours = math.max(1, plant.StartupHours)
		fuel = (plant.StartupFuelCostDollars * mods.fuelPriceMultiplier) / hours
		startupLeft = startupLeft - 1
		tripped = false
	else
		local scheduled = input.scheduledMW
		if scheduled <= 0 then
			if plant.InstantOffline or input.previousMW <= 0 then
				output = 0
			else
				output = math.max(0, input.previousMW - plant.RampRateMWPerHour)
				rampLimited = output > 0
			end
		else
			local minLoad = math.min(plant.MinimumLoadMW, available)
			local target = scheduled
			if target < minLoad then
				target = minLoad
				clampedToMinimum = true
			end
			if target > available then
				target = available
				clampedToAvailable = true
			end
			if input.holdSetpoint and input.previousMW <= 0 then
				output = target
			elseif input.previousMW <= 0 then
				local ramped = math.min(target, plant.RampRateMWPerHour)
				rampLimited = ramped + 0.001 < target
				output = ramped
			else
				local desired = target - input.previousMW
				local limited = math.clamp(desired, -plant.RampRateMWPerHour, plant.RampRateMWPerHour)
				rampLimited = math.abs(limited - desired) > 0.001
				output = math.max(0, input.previousMW + limited)
			end
			if output > 0 then
				heatRate = PlantModel.heatRateBtuPerKwh(output, input.ambientF, mods)
				-- MMBtu = MW * heatRate(Btu/kWh) / 1000. Cost = MMBtu * $/MMBtu.
				local mmBtu = output * heatRate / 1000
				fuel = mmBtu * plant.FuelPriceDollarsPerMmBtu * mods.fuelPriceMultiplier
			end
		end
	end

	local revenue = input.pricePerMwh * output
	if output <= 0 and (input.tripped or input.startupHoursRemaining > 0) then
		local lostMW = math.clamp(input.scheduledMW, 0, plant.NameplateMW * mods.capacityMultiplier)
		revenue = revenue + lostMW * input.pricePerMwh * mods.tripRevenueCushionFraction
	end

	fuel = Format.round(fuel, 2)
	revenue = Format.round(revenue, 2)
	local profit = Format.round(revenue - fuel, 2)
	local gasMW, steamMW = splitOutput(output)
	local online = (not tripped) and startupLeft <= 0 and output > 0

	return {
		outputMW = output,
		gtMW = gasMW,
		stMW = steamMW,
		heatRateBtuPerKwh = heatRate,
		fuelCost = fuel,
		revenue = revenue,
		profit = profit,
		tripped = tripped,
		startupHoursRemaining = startupLeft,
		online = online,
		rampLimited = rampLimited,
		clampedToMinimum = clampedToMinimum,
		clampedToAvailable = clampedToAvailable,
	}
end

return PlantModel

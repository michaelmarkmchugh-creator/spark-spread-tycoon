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
	startupFuelPerHour: number?,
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

export type ColdStart = {
	startupHoursRemaining: number,
	spoolIssued: boolean,
}

function PlantModel.armColdStart(state: {
	scheduledMW: number,
	previousMW: number,
	startupHoursRemaining: number,
	spoolIssued: boolean,
	blocked: boolean,
}): ColdStart
	local startup = state.startupHoursRemaining
	local spool = state.spoolIssued
	if state.scheduledMW > 0 and state.previousMW <= 0 and startup <= 0 and not spool and not state.blocked then
		startup = Config.Plant.StartupHours
		spool = true
	end
	return {
		startupHoursRemaining = startup,
		spoolIssued = spool,
	}
end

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

export type DayBlock = {
	id: string,
	name: string,
	hint: string,
	firstHour: number,
	lastHour: number,
}

local LEVEL_ORDER = { "Off", "Low", "Medium", "Max" }

function PlantModel.levelOrder(): { string }
	return LEVEL_ORDER
end

function PlantModel.levelMW(levelId: string): number?
	local plant = Config.Plant
	if levelId == "Off" then
		return 0
	end
	if levelId == "Low" then
		return plant.MinimumLoadMW
	end
	if levelId == "Medium" then
		return plant.BlockMediumMW
	end
	if levelId == "Max" then
		return plant.NameplateMW
	end
	return nil
end

function PlantModel.blocks(): { DayBlock }
	local list: { DayBlock } = {}
	local source = (Config :: any).DayBlocks
	if typeof(source) ~= "table" then
		return list
	end
	for _, raw in source do
		if typeof(raw) == "table" and typeof(raw.Id) == "string" then
			table.insert(list, {
				id = raw.Id,
				name = if typeof(raw.Name) == "string" then raw.Name else raw.Id,
				hint = if typeof(raw.Hint) == "string" then raw.Hint else "",
				firstHour = math.floor(if typeof(raw.FirstHour) == "number" then raw.FirstHour else 1),
				lastHour = math.floor(if typeof(raw.LastHour) == "number" then raw.LastHour else 1),
			})
		end
	end
	return list
end

export type BlockContext = {
	fuelMultiplier: number?,
	floorForHour: ((number) -> number?)?,
	capForHour: ((number) -> number?)?,
}

function PlantModel.recommendBlocks(prices: { number }, context: BlockContext?): { [string]: string }
	-- Each day-part is one button. Score Off, Low, Medium, and Max with this
	-- day's fuel, price floor, and cap. Off wins ties, so the suggestion does
	-- not take a block that loses money on the forecast.
	local levels: { [string]: string } = {}
	local mods = Modifiers.identity()
	if context ~= nil and typeof(context.fuelMultiplier) == "number" and context.fuelMultiplier > 0 then
		mods.fuelPriceMultiplier = context.fuelMultiplier
	end
	for _, block in PlantModel.blocks() do
		local bestLevel = "Off"
		local bestProfit = 0
		for _, level in LEVEL_ORDER do
			local mw = PlantModel.levelMW(level) or 0
			local total = 0
			for hour = block.firstHour, block.lastHour do
				local price = prices[hour]
				if typeof(price) ~= "number" then
					price = 0
				end
				local floor = Config.Market.PriceFloorPerMwh
				if context ~= nil and context.floorForHour ~= nil then
					local custom = context.floorForHour(hour)
					if typeof(custom) == "number" then
						floor = custom
					end
				end
				price = math.max(price, floor)
				if context ~= nil and context.capForHour ~= nil then
					local cap = context.capForHour(hour)
					if typeof(cap) == "number" then
						price = math.min(price, cap)
					end
				end
				local result = PlantModel.simulateHour({
					previousMW = mw,
					scheduledMW = mw,
					tripped = false,
					startupHoursRemaining = 0,
					ambientF = Config.Plant.DefaultAmbientF,
					capacityDerateFraction = 0,
					pricePerMwh = price,
					holdSetpoint = true,
					modifiers = mods,
				})
				total = total + result.profit
			end
			if total > bestProfit + 0.5 then
				bestProfit = total
				bestLevel = level
			end
		end
		levels[block.id] = bestLevel
	end
	return levels
end

function PlantModel.scheduleFromBlocks(levels: { [string]: string }): { number }
	local hours = Config.Round.MarketHours
	local schedule = table.create(hours, Config.Plant.BlockMediumMW)
	for _, block in PlantModel.blocks() do
		local level = levels[block.id]
		local mw = if typeof(level) == "string" then PlantModel.levelMW(level) else nil
		if mw == nil then
			mw = Config.Plant.BlockMediumMW
		end
		for hour = block.firstHour, block.lastHour do
			if hour >= 1 and hour <= hours then
				schedule[hour] = mw
			end
		end
	end
	return schedule
end

function PlantModel.inferBlockLevel(schedule: { number }, firstHour: number, lastHour: number): string
	local uniform = true
	local sample: number? = nil
	local sum = 0
	local count = 0
	for hour = firstHour, lastHour do
		local mw = schedule[hour] or 0
		sum = sum + mw
		count = count + 1
		if sample == nil then
			sample = mw
		elseif math.abs(mw - sample) > 0.5 then
			uniform = false
		end
	end
	if uniform and sample ~= nil then
		for _, level in LEVEL_ORDER do
			local target = PlantModel.levelMW(level)
			if target ~= nil and math.abs(target - sample) < 0.5 then
				return level
			end
		end
	end
	local average = if count > 0 then sum / count else 0
	local nearest = "Medium"
	local nearestDistance = math.huge
	for _, level in LEVEL_ORDER do
		local target = PlantModel.levelMW(level) or 0
		local distance = math.abs(target - average)
		if distance < nearestDistance then
			nearestDistance = distance
			nearest = level
		end
	end
	return nearest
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
		if input.startupFuelPerHour ~= nil then
			fuel = input.startupFuelPerHour * mods.fuelPriceMultiplier
		else
			local hours = math.max(1, plant.StartupHours)
			fuel = (plant.StartupFuelCostDollars * mods.fuelPriceMultiplier) / hours
		end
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

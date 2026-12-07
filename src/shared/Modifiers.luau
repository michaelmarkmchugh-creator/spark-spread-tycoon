--!strict
-- Modifier hook for systems that are not in this build.
-- BatteryBackup cushions revenue while the unit is tripped or starting.
-- PremiumFuelBlend changes heat rate and fuel price.
-- Both ship disabled. Paid restarts and paid repairs are not modifiers and
-- must not be added here.

local Config = require(script.Parent:WaitForChild("Config"))

local Modifiers = {}

export type ModifierContext = {
	capacityMultiplier: number,
	heatRateMultiplier: number,
	fuelPriceMultiplier: number,
	tripRevenueCushionFraction: number,
}

function Modifiers.identity(): ModifierContext
	return {
		capacityMultiplier = 1,
		heatRateMultiplier = 1,
		fuelPriceMultiplier = 1,
		tripRevenueCushionFraction = 0,
	}
end

function Modifiers.sanitize(ctx: ModifierContext?): ModifierContext
	local caps = Config.ModifierCaps
	local source = ctx or Modifiers.identity()
	local function pick(value: number?, fallback: number, minValue: number, maxValue: number): number
		local numberValue = if typeof(value) == "number" then value else fallback
		if numberValue ~= numberValue or numberValue == math.huge or numberValue == -math.huge then
			numberValue = fallback
		end
		return math.clamp(numberValue, minValue, maxValue)
	end
	return {
		capacityMultiplier = pick(source.capacityMultiplier, 1, caps.MinCapacityMultiplier, caps.MaxCapacityMultiplier),
		heatRateMultiplier = pick(source.heatRateMultiplier, 1, caps.MinHeatRateMultiplier, caps.MaxHeatRateMultiplier),
		fuelPriceMultiplier = pick(
			source.fuelPriceMultiplier,
			1,
			caps.MinFuelPriceMultiplier,
			caps.MaxFuelPriceMultiplier
		),
		tripRevenueCushionFraction = pick(source.tripRevenueCushionFraction, 0, 0, caps.MaxTripRevenueCushionFraction),
	}
end

function Modifiers.fromEntitlements(ids: { string }): ModifierContext
	local ctx = Modifiers.identity()
	local catalog = Config.FutureModifiers :: any
	for _, id in ids do
		local entry = catalog[id]
		if typeof(entry) == "table" and entry.Enabled == true then
			if typeof(entry.TripRevenueCushionFraction) == "number" then
				ctx.tripRevenueCushionFraction = ctx.tripRevenueCushionFraction + entry.TripRevenueCushionFraction
			end
			if typeof(entry.HeatRateMultiplier) == "number" then
				ctx.heatRateMultiplier = ctx.heatRateMultiplier * entry.HeatRateMultiplier
			end
			if typeof(entry.FuelPriceMultiplier) == "number" then
				ctx.fuelPriceMultiplier = ctx.fuelPriceMultiplier * entry.FuelPriceMultiplier
			end
			if typeof(entry.CapacityMultiplier) == "number" then
				ctx.capacityMultiplier = ctx.capacityMultiplier * entry.CapacityMultiplier
			end
		end
	end
	return Modifiers.sanitize(ctx)
end

return Modifiers

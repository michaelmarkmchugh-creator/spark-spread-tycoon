--!strict
-- Price-taker energy market. The player offers megawatts; the hour clears a price.
-- Day-ahead shows a forecast. Real-time pays the cleared price, which can drift or spike.

local Config = require(script.Parent:WaitForChild("Config"))
local Format = require(script.Parent:WaitForChild("Format"))
local Rng = require(script.Parent:WaitForChild("Rng"))

local MarketModel = {}

function MarketModel.buildForecast(rng: Rng.Generator): { number }
	local market = Config.Market
	local hours = Config.Round.MarketHours
	local forecast = table.create(hours, market.PriceFloorPerMwh)
	for hour = 1, hours do
		local base = market.ForecastPricePerMwh[hour] or market.PriceFloorPerMwh
		local wobble = (rng() - 0.5) * 2 * market.ForecastWobbleFraction
		local price = math.max(market.PriceFloorPerMwh, base * (1 + wobble))
		forecast[hour] = Format.round(price, 2)
	end
	return forecast
end

-- Second return is true when this hour included a random spike (not a scenario adder).
function MarketModel.clearPrice(
	rng: Rng.Generator,
	forecastPrice: number,
	priceAdder: number,
	floorOverride: number?,
	cap: number?
): (number, boolean)
	local market = Config.Market
	local noise = (rng() - 0.5) * 2 * market.RealtimeNoiseFraction
	local spiked = rng() < market.SpikeChancePerHour
	local spike = 0
	if spiked then
		spike = market.SpikeMinPerMwh + rng() * (market.SpikeMaxPerMwh - market.SpikeMinPerMwh)
	end
	local price = forecastPrice * (1 + noise) + priceAdder + spike
	local floor = if typeof(floorOverride) == "number" then floorOverride else market.PriceFloorPerMwh
	price = math.max(floor, price)
	if typeof(cap) == "number" then
		price = math.min(price, cap)
	end
	return Format.round(price, 2), spiked
end

return MarketModel

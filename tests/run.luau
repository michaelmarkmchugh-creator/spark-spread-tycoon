--!strict
-- Pure-logic checks for the market day. Run with: lune run tests/run.luau

local fs = require("@lune/fs")
local loadShared = require("./loader")

local Config = loadShared("Config")
local DebugCommands = loadShared("DebugCommands")
local Format = loadShared("Format")
local MarketModel = loadShared("MarketModel")
local Modifiers = loadShared("Modifiers")
local Decisions = loadShared("Decisions")
local HudPolicy = loadShared("HudPolicy")
local YardGrade = loadShared("YardGrade")
local PlantModel = loadShared("PlantModel")
local Rng = loadShared("Rng")
local Scenarios = loadShared("Scenarios")
local Career = loadShared("Career")
local ProfileRecord = loadShared("ProfileRecord")
local TickerBoard = loadShared("TickerBoard")
local BalanceSim = loadShared("BalanceSim")
local RemoteGuard = loadShared("RemoteGuard")
local UiBudget = loadShared("UiBudget")
local Progression = loadShared("Progression")
local DayReport = loadShared("DayReport")
local DayType = loadShared("DayType")
local FirstHint = loadShared("FirstHint")
local Contrast = loadShared("Contrast")
local Settings = loadShared("Settings")
local TutorialAnalytics = loadShared("TutorialAnalytics")
local ViewMode = loadShared("ViewMode")

type Case = { name: string, fn: () -> () }

local cases: { Case } = {}

local function test(name: string, fn: () -> ())
	table.insert(cases, { name = name, fn = fn })
end

local function near(actual: number, expected: number, eps: number?)
	local limit = if eps then eps else 0.05
	if math.abs(actual - expected) > limit then
		error(string.format("expected %.4f, got %.4f", expected, actual))
	end
end

local HOURS = Config.Round.MarketHours

test("config arrays cover every market hour", function()
	if #Config.Plant.DefaultOfferMW ~= HOURS then
		error("DefaultOfferMW length")
	end
	if #Config.Market.ForecastPricePerMwh ~= HOURS then
		error("ForecastPricePerMwh length")
	end
	local roundSeconds = Config.Round.DayAheadSeconds + Config.Round.HourSeconds * HOURS + Config.Round.SummarySeconds
	if math.abs(roundSeconds - 15 * 60) > 0.01 then
		error("a market day must be 15 minutes at timescale 1")
	end
	for hour = 1, HOURS do
		local offer = Config.Plant.DefaultOfferMW[hour]
		if offer ~= 0 and (offer < Config.Plant.MinimumLoadMW or offer > Config.Plant.NameplateMW) then
			error("Default offer out of range at hour " .. tostring(hour))
		end
		if Config.Market.ForecastPricePerMwh[hour] < Config.Market.PriceFloorPerMwh then
			error("Forecast below the price floor")
		end
	end
end)

test("heat rate rises at part load and in hot air", function()
	local mods = Modifiers.identity()
	local full = PlantModel.heatRateBtuPerKwh(Config.Plant.NameplateMW, Config.Plant.AmbientReferenceF, mods)
	local minLoad = PlantModel.heatRateBtuPerKwh(Config.Plant.MinimumLoadMW, Config.Plant.AmbientReferenceF, mods)
	local mid = PlantModel.heatRateBtuPerKwh(210, Config.Plant.AmbientReferenceF, mods)
	local hot = PlantModel.heatRateBtuPerKwh(Config.Plant.NameplateMW, 100, mods)
	near(full, Config.Plant.FullLoadHeatRateBtuPerKwh, 0.01)
	if not (minLoad > mid and mid > full) then
		error("part-load heat rate did not rise")
	end
	if hot <= full then
		error("ambient heat rate did not rise")
	end
end)

test("full-load hour matches price times MW minus fuel", function()
	local result = PlantModel.simulateHour({
		previousMW = 300,
		scheduledMW = 300,
		tripped = false,
		startupHoursRemaining = 0,
		ambientF = Config.Plant.AmbientReferenceF,
		capacityDerateFraction = 0,
		pricePerMwh = 40,
		holdSetpoint = false,
		modifiers = Modifiers.identity(),
	})
	-- 300 MW * 6800 Btu/kWh / 1000 = 2040 MMBtu. At the tuned fuel price, $40/MWh loses.
	near(result.fuelCost, 2040 * Config.Plant.FuelPriceDollarsPerMmBtu, 0.02)
	near(result.revenue, 12000, 0.02)
	near(result.profit, 12000 - result.fuelCost, 0.02)
	near(result.gtMW + result.stMW, result.outputMW, 0.01)
	near(result.gtMW, 200, 0.01)
	near(result.stMW, 100, 0.01)
	if result.profit >= 0 then
		error("full load at $40 should lose money to fuel")
	end
end)

test("minimum load is costlier per MWh but still defined", function()
	local result = PlantModel.simulateHour({
		previousMW = 120,
		scheduledMW = 120,
		tripped = false,
		startupHoursRemaining = 0,
		ambientF = Config.Plant.AmbientReferenceF,
		capacityDerateFraction = 0,
		pricePerMwh = 40,
		holdSetpoint = false,
		modifiers = Modifiers.identity(),
	})
	local expectedHeat = Config.Plant.FullLoadHeatRateBtuPerKwh * Config.Plant.PartLoadHeatRateMultiplier
	near(result.heatRateBtuPerKwh, expectedHeat, 0.1)
	if result.profit >= 0 then
		error("minimum load at $40 should lose money to fuel")
	end
end)

test("offers below minimum load clamp, zero is offline", function()
	local clamped, note = PlantModel.sanitizeOffer(10)
	if clamped ~= Config.Plant.MinimumLoadMW or note == "" then
		error("expected a minimum-load clamp")
	end
	local offline, offlineNote = PlantModel.sanitizeOffer(0)
	if offline ~= 0 or offlineNote ~= "" then
		error("zero should be a clean offline offer")
	end
	local capped = PlantModel.sanitizeOffer(9999)
	if capped ~= Config.Plant.NameplateMW then
		error("expected a nameplate cap")
	end
	local garbage = PlantModel.sanitizeOffer(0 / 0)
	if garbage <= 0 then
		error("non-finite offer should fall back to a safe positive default")
	end
end)

test("ramp limits a start from zero and a move between hours", function()
	local fromZero = PlantModel.simulateHour({
		previousMW = 0,
		scheduledMW = 300,
		tripped = false,
		startupHoursRemaining = 0,
		ambientF = 72,
		capacityDerateFraction = 0,
		pricePerMwh = 50,
		holdSetpoint = false,
		modifiers = Modifiers.identity(),
	})
	near(fromZero.outputMW, Config.Plant.RampRateMWPerHour, 0.01)
	if not fromZero.rampLimited then
		error("expected ramp limit from zero")
	end

	local held = PlantModel.simulateHour({
		previousMW = 0,
		scheduledMW = 300,
		tripped = false,
		startupHoursRemaining = 0,
		ambientF = 72,
		capacityDerateFraction = 0,
		pricePerMwh = 50,
		holdSetpoint = true,
		modifiers = Modifiers.identity(),
	})
	near(held.outputMW, 300, 0.01)

	local down = PlantModel.simulateHour({
		previousMW = 300,
		scheduledMW = 120,
		tripped = false,
		startupHoursRemaining = 0,
		ambientF = 72,
		capacityDerateFraction = 0,
		pricePerMwh = 50,
		holdSetpoint = false,
		modifiers = Modifiers.identity(),
	})
	near(down.outputMW, 300 - Config.Plant.RampRateMWPerHour, 0.01)
end)

test("offline is instant and burns no fuel", function()
	local result = PlantModel.simulateHour({
		previousMW = 300,
		scheduledMW = 0,
		tripped = false,
		startupHoursRemaining = 0,
		ambientF = 72,
		capacityDerateFraction = 0,
		pricePerMwh = 80,
		holdSetpoint = false,
		modifiers = Modifiers.identity(),
	})
	near(result.outputMW, 0, 0.01)
	near(result.fuelCost, 0, 0.01)
	near(result.profit, 0, 0.01)
end)

test("trip is zero output and startup fuel is finite", function()
	local tripped = PlantModel.simulateHour({
		previousMW = 300,
		scheduledMW = 280,
		tripped = true,
		startupHoursRemaining = 0,
		ambientF = 72,
		capacityDerateFraction = 0,
		pricePerMwh = 70,
		holdSetpoint = false,
		modifiers = Modifiers.identity(),
	})
	near(tripped.outputMW, 0, 0.01)
	near(tripped.fuelCost, 0, 0.01)
	near(tripped.revenue, 0, 0.01)

	local starting = PlantModel.simulateHour({
		previousMW = 0,
		scheduledMW = 280,
		tripped = false,
		startupHoursRemaining = Config.Plant.StartupHours,
		ambientF = 72,
		capacityDerateFraction = 0,
		pricePerMwh = 70,
		holdSetpoint = false,
		modifiers = Modifiers.identity(),
	})
	near(starting.outputMW, 0, 0.01)
	near(starting.startupHoursRemaining, Config.Plant.StartupHours - 1, 0.01)
	if starting.fuelCost <= 0 then
		error("startup should burn fuel")
	end
	if starting.profit >= 0 then
		error("startup hour should show a fuel cost on the meter")
	end
end)

test("filter derate and heat cut available megawatts", function()
	local cool = PlantModel.availableMW(70, 0, Modifiers.identity())
	near(cool, Config.Plant.NameplateMW, 0.01)
	local derated = PlantModel.availableMW(70, 0.18, Modifiers.identity())
	near(derated, Config.Plant.NameplateMW * 0.82, 0.01)
	local hot = PlantModel.availableMW(102, 0, Modifiers.identity())
	if hot >= cool then
		error("heat should derate capacity")
	end
	local absurd = PlantModel.availableMW(70, 0.99, Modifiers.identity())
	local floor = Config.Plant.NameplateMW * (1 - Config.Plant.MaxScenarioDerateFraction)
	if absurd + 0.01 < floor * Config.Plant.MinimumCapacityFraction then
		error("derate cap failed open")
	end
	if absurd <= 0 then
		error("derate must not zero the unit")
	end
end)

test("battery cushion is capped and disabled modifiers do nothing", function()
	local cushion = Modifiers.sanitize({
		capacityMultiplier = 1,
		heatRateMultiplier = 1,
		fuelPriceMultiplier = 1,
		tripRevenueCushionFraction = 5,
	})
	local covered = PlantModel.simulateHour({
		previousMW = 0,
		scheduledMW = 200,
		tripped = true,
		startupHoursRemaining = 0,
		ambientF = 72,
		capacityDerateFraction = 0,
		pricePerMwh = 50,
		holdSetpoint = false,
		modifiers = cushion,
	})
	near(covered.revenue, 200 * 50, 0.02)
	if covered.revenue > 200 * 50 + 0.01 then
		error("cushion paid more than the lost energy")
	end

	local disabled = Modifiers.fromEntitlements({ "BatteryBackup", "PremiumFuelBlend" })
	local plain = Modifiers.identity()
	if disabled.tripRevenueCushionFraction ~= plain.tripRevenueCushionFraction then
		error("disabled battery changed the cushion")
	end
	if disabled.heatRateMultiplier ~= plain.heatRateMultiplier then
		error("disabled fuel blend changed heat rate")
	end
	if Config.FutureModifiers.BatteryBackup.Enabled ~= false then
		error("BatteryBackup must ship disabled")
	end
	if Config.FutureModifiers.PremiumFuelBlend.Enabled ~= false then
		error("PremiumFuelBlend must ship disabled")
	end
	if Config.GamePassIds.Live.Supporter ~= 0 or Config.GamePassIds.Test.Supporter ~= 0 then
		error("Supporter pass ids must stay 0 until Mike pastes them")
	end
	if Config.gamePassId("Supporter") ~= 0 or Config.productId("Supporter") ~= 0 then
		error("unset place must not resolve a pass or product")
	end
end)

local function basePrices(): { number }
	local prices = table.create(HOURS, 0)
	for hour = 1, HOURS do
		prices[hour] = Config.Market.ForecastPricePerMwh[hour]
	end
	return prices
end

local function playDay(options: {
	schedule: { number },
	prices: { number },
	tripHour: number?,
	restartHour: number?,
	filterStart: number?,
	filterEnd: number?,
	heatStart: number?,
	heatHours: number?,
}): (number, { any })
	local previous = 0
	local startup = 0
	local tripped = false
	local total = 0
	local results = {}
	for hour = 1, HOURS do
		if options.tripHour == hour then
			tripped = true
			startup = 0
		end
		if options.restartHour == hour then
			tripped = false
			startup = Config.Plant.StartupHours
		end
		local derate = 0
		if
			options.filterStart
			and hour >= options.filterStart
			and (options.filterEnd == nil or hour < options.filterEnd)
		then
			derate = 0.18
		end
		local ambient = Config.Plant.DefaultAmbientF
		local price = options.prices[hour]
		if
			options.heatStart
			and options.heatHours
			and hour >= options.heatStart
			and hour < options.heatStart + options.heatHours
		then
			ambient = 102
			price = price + 95
		end
		local result = PlantModel.simulateHour({
			previousMW = previous,
			scheduledMW = options.schedule[hour],
			tripped = tripped,
			startupHoursRemaining = startup,
			ambientF = ambient,
			capacityDerateFraction = derate,
			pricePerMwh = price,
			holdSetpoint = hour == 1 and not tripped and startup == 0,
			modifiers = Modifiers.identity(),
		})
		previous = result.outputMW
		startup = result.startupHoursRemaining
		tripped = result.tripped
		total = total + result.profit
		results[hour] = result
	end
	return total, results
end

test("a shaped day is green at the forecast and red at the price floor", function()
	local total, hours = playDay({
		schedule = Config.Plant.DefaultOfferMW,
		prices = basePrices(),
	})
	for hour = 13, 18 do
		if hours[hour].profit <= 0 then
			error(string.format("peak hour %d profit %.2f", hour, hours[hour].profit))
		end
	end
	if total <= 0 then
		error(string.format("shaped day lost money at the forecast: %.0f", total))
	end
	print(string.format("  shaped-day profit %s", Format.money(total)))

	local floored = table.create(HOURS, Config.Market.PriceFloorPerMwh)
	local floorTotal = playDay({
		schedule = Config.Plant.DefaultOfferMW,
		prices = floored,
	})
	if floorTotal >= 0 then
		error("running every hour at the price floor should lose money")
	end
end)

test("a trip plus a free restart still finishes ahead", function()
	local total = playDay({
		schedule = Config.Plant.DefaultOfferMW,
		prices = basePrices(),
		tripHour = 8,
		restartHour = 9,
	})
	if total <= 0 then
		error(string.format("trip day was not positive: %.0f", total))
	end
	local ignored = playDay({
		schedule = Config.Plant.DefaultOfferMW,
		prices = basePrices(),
		tripHour = 8,
	})
	if ignored >= total then
		error("leaving a trip unrecovered should not beat a free restart")
	end
end)

test("filter and heat wave days stay positive and a filter costs output", function()
	local clean = playDay({
		schedule = Config.Plant.DefaultOfferMW,
		prices = basePrices(),
	})
	local filtered = playDay({
		schedule = Config.Plant.DefaultOfferMW,
		prices = basePrices(),
		filterStart = 3,
	})
	if filtered <= 0 or filtered >= clean then
		error(string.format("filter day %.0f vs clean %.0f", filtered, clean))
	end
	local hot = playDay({
		schedule = Config.Plant.DefaultOfferMW,
		prices = basePrices(),
		heatStart = 8,
		heatHours = 4,
	})
	if hot <= 0 then
		error("heat wave day lost money")
	end
end)

test("real-time prices never print below the floor", function()
	for seed = 1, 40 do
		local rng = Rng.new(seed * 7919)
		local forecast = MarketModel.buildForecast(rng)
		if #forecast ~= HOURS then
			error("forecast length")
		end
		for hour = 1, HOURS do
			local price, spiked = MarketModel.clearPrice(rng, forecast[hour], 0)
			if price < Config.Market.PriceFloorPerMwh - 0.001 then
				error("price below floor")
			end
			if spiked and price < forecast[hour] then
				error("a spike should not cut the price")
			end
		end
		local withWave = MarketModel.clearPrice(Rng.new(seed), forecast[1], 95)
		if withWave < Config.Market.PriceFloorPerMwh + 90 then
			error("heat-wave adder missing")
		end
	end
end)

test("scenario list is data-driven and every response is free", function()
	local problem = Scenarios.validate()
	if problem then
		error(problem)
	end
	local filter = Scenarios.get("CloggedFuelGasFilter")
	local heat = Scenarios.get("HeatWave")
	local trip = Scenarios.get("UnitTrip")
	if filter == nil or heat == nil or trip == nil then
		error("missing a required scenario")
	end
	for _, scenario in Scenarios.all() do
		for _, response in scenario.responses do
			local lower = string.lower(response.label)
			if string.find(lower, "(free)", 1, true) or string.find(lower, "robux", 1, true) then
				error("cost belongs beside the button, not in the label: " .. response.label)
			end
			if response.cost < 0 then
				error("negative repair cost")
			end
		end
	end
	if #filter.responses ~= 2 or #heat.responses ~= 2 or #trip.responses ~= 3 then
		error("each alarm needs its real choices, and the trip needs the bypass")
	end
	local bypass = trip.responses[3]
	if bypass.id ~= "BypassTrip" or bypass.label ~= "Bypass trip in DCS" then
		error("bypass label")
	end
	if bypass.cost ~= 0 or bypass.badge ~= "HIGH RISK" then
		error("bypass is free and marked high risk")
	end
	if bypass.detail ~= "Protection trips exist for a reason." then
		error(bypass.detail)
	end
	if filter.responses[1].cost ~= 0 or trip.responses[1].cost ~= 0 then
		error("shipped repairs are free")
	end
	for _, response in heat.responses do
		if response.cost ~= 0 then
			error("heat wave choices are free")
		end
	end
	if filter.scope ~= "Unit" or trip.scope ~= "Unit" or heat.scope ~= "Market" then
		error("scenario scope")
	end
	local effects = Scenarios.combine({
		{
			id = "CloggedFuelGasFilter",
			startedHour = 4,
			endsHour = nil,
			resolved = false,
			acknowledged = false,
			recovering = false,
		},
		{
			id = "UnitTrip",
			startedHour = 8,
			endsHour = nil,
			resolved = false,
			acknowledged = false,
			recovering = true,
		},
	})
	if effects.derate < 0.17 then
		error("filter derate missing")
	end
	if effects.trip then
		error("a restarting unit should not stay tripped")
	end
	local queued = Scenarios.plan(Rng.new(3), "Unit", 1, 1)
	if #queued < 1 then
		error("planner produced no unit event")
	end
	if Scenarios.resolveId("trip") ~= "UnitTrip" then
		error("alias")
	end
	if Scenarios.resolveId("heat") ~= "HeatWave" then
		error("heat alias")
	end
end)

test("debug command parser", function()
	local trip = DebugCommands.parse("/force trip")
	if trip == nil or trip.kind ~= "force" or trip.scenarioId ~= "UnitTrip" then
		error("force trip")
	end
	local heat = DebugCommands.parse("  /Force HEAT ")
	if heat == nil or heat.scenarioId ~= "HeatWave" then
		error("force heat")
	end
	local filter = DebugCommands.parse("/force filter")
	if filter == nil or filter.scenarioId ~= "CloggedFuelGasFilter" then
		error("force filter")
	end
	if DebugCommands.parse("hello /force trip") ~= nil then
		error("commands must be the whole message")
	end
	local skip = DebugCommands.parse("/skip")
	if skip == nil or skip.kind ~= "skip" then
		error("skip")
	end
	local scale = DebugCommands.parse("/timescale 12")
	if scale == nil or scale.timeScale ~= 12 then
		error("timescale")
	end
	local bad = DebugCommands.parse("/timescale 0")
	if bad == nil or bad.kind ~= "invalid" then
		error("bad timescale should explain itself")
	end
end)

test("money and clock formatting", function()
	if Format.money(0) ~= "$0" then
		error(Format.money(0))
	end
	if Format.money(1234) ~= "$1,234" then
		error(Format.money(1234))
	end
	if Format.money(-500) ~= "-$500" then
		error(Format.money(-500))
	end
	if Format.money(1000000) ~= "$1,000,000" then
		error(Format.money(1000000))
	end
	if Format.deltaMoney(20) ~= "+$20" then
		error(Format.deltaMoney(20))
	end
	if Format.clock(90) ~= "1:30" then
		error(Format.clock(90))
	end
	if Format.hourName(1) ~= "12am" or Format.hourName(13) ~= "12pm" or Format.hourName(24) ~= "11pm" then
		error("hour labels")
	end
	if Format.repairCost(0) ~= "FREE" or Format.repairCost(-5) ~= "FREE" then
		error(Format.repairCost(0))
	end
	if Format.repairCost(12000) ~= "$12,000" then
		error(Format.repairCost(12000))
	end
	if Format.impact(0) ~= "FREE" or Format.impact(200) ~= "FREE" then
		error(Format.impact(0))
	end
	if Format.impact(-18000) ~= "-$18k est." then
		error(Format.impact(-18000))
	end
	if Format.impact(800) ~= "+$800 est." then
		error(Format.impact(800))
	end
end)

test("day blocks cover the day and follow the forecast", function()
	local seen = {}
	for hour = 1, HOURS do
		seen[hour] = 0
	end
	local blocks = PlantModel.blocks()
	if #blocks ~= 4 then
		error("expected 4 day blocks")
	end
	for _, block in blocks do
		if block.firstHour > block.lastHour then
			error(block.id)
		end
		for hour = block.firstHour, block.lastHour do
			seen[hour] = (seen[hour] or 0) + 1
		end
	end
	for hour = 1, HOURS do
		if seen[hour] ~= 1 then
			error("hour " .. tostring(hour) .. " is in " .. tostring(seen[hour]) .. " blocks")
		end
	end
	local medium = PlantModel.levelMW("Medium")
	local low = PlantModel.levelMW("Low")
	local maxMW = PlantModel.levelMW("Max")
	if medium == nil or low == nil or maxMW == nil then
		error("levels")
	end
	if not (low < medium and medium < maxMW) then
		error("level order")
	end
	if PlantModel.levelMW("Nope") ~= nil then
		error("unknown level")
	end

	local recommended = PlantModel.recommendBlocks(Config.Market.ForecastPricePerMwh)
	if recommended.Overnight ~= "Off" or recommended.Morning ~= "Max" then
		error("morning plan " .. recommended.Overnight .. " " .. recommended.Morning)
	end
	if recommended.Afternoon ~= "Max" or recommended.Evening ~= "Off" then
		error("evening plan " .. recommended.Afternoon .. " " .. recommended.Evening)
	end

	local dipped = table.clone(Config.Market.ForecastPricePerMwh)
	for hour = 1, HOURS do
		dipped[hour] = dipped[hour] * 0.97
	end
	local still = PlantModel.recommendBlocks(dipped)
	for _, block in blocks do
		if still[block.id] ~= recommended[block.id] then
			error("forecast wobble changed " .. block.id)
		end
	end

	local planned = PlantModel.scheduleFromBlocks(recommended)
	if #planned ~= HOURS then
		error("plan length")
	end
	for hour = 1, HOURS do
		local allowed = false
		for _, level in PlantModel.levelOrder() do
			if planned[hour] == PlantModel.levelMW(level) then
				allowed = true
			end
		end
		if not allowed then
			error("hour " .. tostring(hour) .. " is not a block level")
		end
	end
	for _, block in blocks do
		if PlantModel.inferBlockLevel(planned, block.firstHour, block.lastHour) ~= recommended[block.id] then
			error("infer " .. block.id)
		end
	end

	local total, hours = playDay({
		schedule = planned,
		prices = basePrices(),
	})
	-- Hour 7 is inside a Max block but prints under fuel cost. That thin hour is
	-- why an hour-by-hour plan beats the block suggestion.
	for hour = 8, 18 do
		if hours[hour].profit <= 0 then
			error(string.format("block plan hour %d profit %.2f", hour, hours[hour].profit))
		end
	end
	if hours[7].profit >= 0 then
		error("hour 7 should be the thin hour inside the morning block")
	end
	if total < 12000 then
		error(string.format("block plan profit too low: %.0f", total))
	end
	print(string.format("  block-plan profit %s", Format.money(total)))
end)

test("tutorial is three short steps", function()
	if #Config.Tutorial ~= 3 then
		error("tutorial length")
	end
	local expected = {
		"Pick how hard to run in each part of the day.",
		"Prices can spike, and alarms can hit.",
		"Fix alarms for free and beat your best day.",
	}
	for index, sentence in expected do
		if Config.Tutorial[index].Body ~= sentence then
			error(Config.Tutorial[index].Body)
		end
	end
	local Strings = loadShared("Strings")
	if Config.Tutorial ~= Strings.HowToPlay or Config.PlayerGuide ~= Strings.PlayerGuide then
		error("how to play copy should live in Strings")
	end
	if #Config.PlayerGuide < 4 then
		error("how to play is missing the extra lines")
	end
	for _, line in Config.PlayerGuide do
		local first = string.sub(line, 1, 1)
		if first ~= string.upper(first) then
			error("how to play line should start with a capital: " .. line)
		end
	end
end)

test("presets stay inside plant limits", function()
	for _, name in { "Recommended", "FullLoad", "Eco", "OfflineOvernight" } do
		local schedule = PlantModel.presetSchedule(name)
		if schedule == nil or #schedule ~= HOURS then
			error(name)
		end
		for hour = 1, HOURS do
			local mw = schedule[hour]
			if mw ~= 0 and (mw < Config.Plant.MinimumLoadMW or mw > Config.Plant.NameplateMW) then
				error(name .. " hour " .. tostring(hour))
			end
		end
	end
	local overnight = PlantModel.presetSchedule("OfflineOvernight")
	if overnight == nil or overnight[1] ~= 0 or overnight[Config.Plant.OvernightOfflineHours] ~= 0 then
		error("overnight preset")
	end
	if overnight[Config.Plant.OvernightOfflineHours + 1] == 0 then
		error("overnight preset cleared the daytime")
	end
	local trimmed = PlantModel.trimOffer(300, 246.2)
	if trimmed ~= 246 then
		error("trim")
	end
end)

test("bypassing a trip is a worse bet than either restart", function()
	local percent = Config.Decisions.BypassDamagePercent
	if percent < 50 or percent > 60 then
		error("damage chance should stay in the 50-60% range")
	end
	local hits = 0
	local total = 0
	for hour = 1, HOURS do
		for daySeed = 0, 99 do
			total = total + 1
			local damaged = Decisions.bypassDamaged(hour, daySeed)
			if damaged ~= Decisions.bypassDamaged(hour, daySeed) then
				error("bypass roll is not deterministic")
			end
			if damaged then
				hits = hits + 1
			end
		end
	end
	if hits ~= total * percent / 100 then
		error(string.format("expected %d damage rolls, got %d", total * percent / 100, hits))
	end
	local prices = { Config.Market.PriceFloorPerMwh, 80, 400 }
	local hourCounts = { 1, 12, HOURS }
	local megawatts = { Config.Plant.NameplateMW, Config.Plant.MinimumLoadMW }
	for _, price in prices do
		for _, hoursLeft in hourCounts do
			for _, mw in megawatts do
				local expected = Decisions.bypassExpectedImpact(price, mw, hoursLeft)
				for daySeed = 1, 12 do
					for startedHour = 1, HOURS, 5 do
						local hot = Decisions.impact("HotRestart", price, mw, hoursLeft, startedHour, daySeed)
						local look = Decisions.impact("InvestigateFirst", price, mw, hoursLeft, startedHour, daySeed)
						if not (expected < hot and expected < look) then
							error(
								string.format(
									"bypass EV %.0f is not worse than hot %.0f and investigate %.0f at $%.0f, %d MW, %d h",
									expected,
									hot,
									look,
									price,
									mw,
									hoursLeft
								)
							)
						end
					end
				end
			end
		end
	end
	local swap = Decisions.impact("SwapFilterNow", 80, 300, 4, 6, 1)
	local derated = Decisions.impact("RunDerated", 80, 300, 4, 6, 1)
	if swap >= 0 or derated >= 0 then
		error("filter choices should cost the day")
	end
	if Decisions.filterShouldTrip(Config.Decisions.FilterTripAfterHours - 1) then
		error("filter trips too early")
	end
	if not Decisions.filterShouldTrip(Config.Decisions.FilterTripAfterHours) then
		error("filter should trip at the deadline")
	end
	local repeated = Decisions.repeatTrip(4, 0)
	if repeated ~= Decisions.repeatTrip(4, 0) then
		error("repeat trip roll")
	end
end)

test("the faceplate stays up after Run this plan and a closed one stays closed", function()
	local function phase(state, name)
		return HudPolicy.reduce(state, { kind = "phase", phase = name })
	end
	local planning = phase(HudPolicy.initial(), "DayAhead")
	if not planning.panelOpen then
		error("day-ahead opens the faceplate")
	end
	local ran = HudPolicy.reduce(planning, { kind = "runPlan" })
	if not ran.panelOpen then
		error("Run this plan keeps the dashboard up")
	end
	local realtime = phase(ran, "RealTime")
	if not realtime.panelOpen then
		error("real-time keeps an open faceplate")
	end
	local closed = HudPolicy.reduce(realtime, { kind = "close" })
	if closed.panelOpen then
		error("Close dismisses the faceplate")
	end
	local nextHour = phase(closed, "RealTime")
	if nextHour.panelOpen then
		error("an hour tick must not reopen a closed faceplate")
	end
	local afterAlarm = HudPolicy.reduce(nextHour, { kind = "alarm" })
	if afterAlarm.panelOpen then
		error("an alarm must not reopen a closed faceplate")
	end
	local summary = phase(closed, "Summary")
	if not summary.panelOpen or summary.summaryDismissed then
		error("the summary opens the faceplate")
	end
	local walking = HudPolicy.reduce(summary, { kind = "close" })
	if walking.panelOpen then
		error("the yard button hides the summary faceplate")
	end
	local nextDay = phase(walking, "DayAhead")
	if not nextDay.panelOpen then
		error("the next day-ahead opens a fresh faceplate")
	end
	if HudPolicy.showAlarm(true, false) or HudPolicy.showAlarm(false, true) then
		error("a choice or Hide closes the alarm banner")
	end
	if not HudPolicy.showAlarm(false, false) then
		error("an unanswered alarm stays up")
	end
end)

test("yard equipment sits on the ground, not inside a slab centered at the origin", function()
	local grade = YardGrade.GRADE
	local thick = YardGrade.THICKNESS
	local center = YardGrade.baseplateCenterY(thick)
	local top = YardGrade.groundTop(center, thick)
	if math.abs(top - grade) > 1e-6 then
		error("baseplate top must be the grade")
	end
	local originTop = YardGrade.groundTop(0, thick)
	if originTop <= grade then
		error("a slab centered at the origin is the bury bug")
	end
	local spawnBottom = YardGrade.spawnCenterY(1) - 0.5
	if spawnBottom < grade - 1e-6 then
		error("spawn is inside the ground")
	end

	local flat = string.gsub(fs.readFile("src/server/Yard.luau"), "%s+", " ")
	if not string.find(flat, "YardGrade.baseplateCenterY", 1, true) then
		error("the yard must seat the baseplate from YardGrade")
	end
	local seen = 0
	local function consider(name: string, centerY: number, extentY: number)
		seen = seen + 1
		local bottom = centerY - extentY / 2
		if bottom < grade - 1e-3 then
			error(string.format("%s bottom %.2f is below grade %.2f", name, bottom, grade))
		end
	end
	local centers: { [string]: number } = {}
	for varName, y in string.gmatch(flat, "local (%w+) = CFrame%.new%([%d%.%-]+, ([%d%.%-]+),") do
		centers[varName] = tonumber(y) :: number
	end
	for name, sy, y in
		string.gmatch(
			flat,
			'block%s*%(%s*%w+,%s*"([^"]+)",%s*Vector3%.new%([%d%.%-]+,%s*([%d%.%-]+),%s*[%d%.%-]+%),%s*CFrame%.new%([%d%.%-]+,%s*([%d%.%-]+),'
		)
	do
		consider(name, tonumber(y) :: number, tonumber(sy) :: number)
	end
	for name, sy, varName in
		string.gmatch(
			flat,
			'block%s*%(%s*%w+,%s*"([^"]+)",%s*Vector3%.new%([%d%.%-]+,%s*([%d%.%-]+),%s*[%d%.%-]+%),%s*(%w+),%s*Color3'
		)
	do
		local y = centers[varName]
		if y == nil then
			error("missing center for " .. name)
		end
		consider(name, y, tonumber(sy) :: number)
	end
	for name, sy, y in
		string.gmatch(
			flat,
			'wedge%s*%(%s*%w+,%s*"([^"]+)",%s*Vector3%.new%([%d%.%-]+,%s*([%d%.%-]+),%s*[%d%.%-]+%),%s*CFrame%.new%([%d%.%-]+,%s*([%d%.%-]+),'
		)
	do
		consider(name, tonumber(y) :: number, tonumber(sy) :: number)
	end
	for name, sy, y in
		string.gmatch(
			flat,
			'neon%s*%([^,]+,%s*"([^"]+)",%s*Vector3%.new%([%d%.%-]+,%s*([%d%.%-]+),%s*[%d%.%-]+%),%s*CFrame%.new%([%d%.%-]+,%s*([%d%.%-]+),'
		)
	do
		consider(name, tonumber(y) :: number, tonumber(sy) :: number)
	end
	-- Horizontal cylinders: world-up extent is the diameter.
	for name, diameter, y in
		string.gmatch(
			flat,
			'cylinder%s*%(%s*%w+,%s*"([^"]+)",%s*[%d%.%-]+,%s*([%d%.%-]+),%s*CFrame%.new%([%d%.%-]+,%s*([%d%.%-]+),'
		)
	do
		consider(name, tonumber(y) :: number, tonumber(diameter) :: number)
	end
	-- Upright cylinders: world-up extent is the length. stackBase Y is 28.
	for name, length, rise in
		string.gmatch(
			flat,
			'cylinder%s*%(%s*model,%s*"([^"]+)",%s*([%d%.%-]+),%s*[%d%.%-]+,%s*up%(stackBase %+ Vector3%.new%(0,%s*([%d%.%-]+),'
		)
	do
		consider(name, 28 + (tonumber(rise) :: number), tonumber(length) :: number)
	end
	for baseY in string.gmatch(flat, "poleLight%s*%(%s*model,%s*Vector3%.new%([^,]+,%s*([%d%.%-]+),") do
		consider("YardPole", (tonumber(baseY) :: number) + 7, 14)
	end
	local towers = 0
	for y in string.gmatch(flat, "CFrame%.new%(x,%s*([%d%.%-]+),%s*%-40%)") do
		consider("SwitchTower", tonumber(y) :: number, 16)
		towers = towers + 1
	end
	for y in string.gmatch(flat, "CFrame%.new%(84,%s*([%d%.%-]+),%s*%-40%)") do
		consider("LineTower", tonumber(y) :: number, 18)
		towers = towers + 1
	end
	if towers < 2 then
		error("switchyard towers were not checked")
	end
	if seen < 24 then
		error("yard parser only saw " .. tostring(seen) .. " parts")
	end
	for _, token in { "GT1", "HRSG1", "ST1", "FilterHouse", "Stack" } do
		if string.find(flat, token, 1, true) == nil then
			error("yard is missing " .. token)
		end
	end
end)

local plantBench = require("./plant-count")
local countPlant = plantBench.count

test("the test place is a PlaceId match and does not resolve live products", function()
	if Config.TEST_PLACE_ID ~= 130060428867324 then
		error("TEST_PLACE_ID must be the private test place")
	end
	if Config.TEST_UNIVERSE_ID ~= 10783573649 then
		error("TEST_UNIVERSE_ID must be the private test universe")
	end
	local savedId = Config.TEST_PLACE_ID
	local savedLiveProduct = Config.ProductIds.Live.Widget
	local savedTestProduct = Config.ProductIds.Test.Widget
	local savedLivePass = Config.GamePassIds.Live.Supporter
	local savedTestPass = Config.GamePassIds.Test.Supporter
	local env = getfenv(Config.isTestPlace)
	local savedGame = env.game
	local function finish()
		Config.TEST_PLACE_ID = savedId
		Config.ProductIds.Live.Widget = savedLiveProduct
		Config.ProductIds.Test.Widget = savedTestProduct
		Config.GamePassIds.Live.Supporter = savedLivePass
		Config.GamePassIds.Test.Supporter = savedTestPass
		env.game = savedGame
	end
	Config.TEST_PLACE_ID = 88001
	Config.ProductIds.Live.Widget = 555001
	Config.ProductIds.Test.Widget = 0
	Config.GamePassIds.Live.Supporter = 4242
	Config.GamePassIds.Test.Supporter = 0
	env.game = { PlaceId = 0 }
	if Config.isTestPlace() then
		finish()
		error("place 0 is not the test place")
	end
	if Config.dataStoreName("PlayerProfile") ~= "SST_PlayerProfile_v1" then
		finish()
		error("a non-test place keeps the live DataStore name")
	end
	env.game = { PlaceId = 123 }
	if Config.isTestPlace() then
		finish()
		error("a different place is not the test place")
	end
	if Config.productId("Widget") ~= 555001 then
		finish()
		error("live place should resolve the live product id")
	end
	env.game = { PlaceId = 88001 }
	if not Config.isTestPlace() then
		finish()
		error("the matching place id is the test place")
	end
	if Config.productId("Widget") ~= 0 then
		finish()
		error("test place must not resolve a live product id")
	end
	if Config.gamePassId("Supporter") ~= 0 then
		finish()
		error("test place must not resolve a live pass id")
	end
	if Config.canPromptSupporter() then
		finish()
		error("a zero test pass must not prompt")
	end
	Config.GamePassIds.Test.Supporter = 77
	if not Config.canPromptSupporter() then
		finish()
		error("a test-place pass id should be promptable")
	end
	env.game = { PlaceId = 123 }
	if Config.canPromptSupporter() then
		finish()
		error("a live place must not prompt the supporter pass")
	end
	env.game = { PlaceId = 88001 }
	if Config.dataStoreName("PlayerProfile") ~= "TEST_SST_PlayerProfile_v1" then
		finish()
		error("test place prefixes DataStores")
	end
	if Config.dataStoreName("DailyPrefix") ~= "TEST_SST_DailyProfit_v1_" then
		finish()
		error("test place prefixes the daily store")
	end
	finish()
	local publish = fs.readFile("scripts/publish-test.sh")
	local promote = fs.readFile("scripts/promote-to-live.sh")
	for _, token in { "ROBLOX_TEST_PUBLISH_KEY", "SST_TEST_UNIVERSE_ID", "SST_TEST_PLACE_ID" } do
		if string.find(publish, token, 1, true) == nil then
			error("publish-test.sh is missing " .. token)
		end
	end
	if string.find(publish, "SST_LIVE", 1, true) ~= nil then
		error("publish-test.sh must not know about the live place")
	end
	for _, token in { "ROBLOX_LIVE_PUBLISH_KEY", "SST_LIVE_UNIVERSE_ID", "SST_LIVE_PLACE_ID", "PUBLISH LIVE" } do
		if string.find(promote, token, 1, true) == nil then
			error("promote-to-live.sh is missing " .. token)
		end
	end
	if string.find(publish, "%d%d%d%d%d%d%d%d") ~= nil or string.find(promote, "%d%d%d%d%d%d%d%d") ~= nil then
		error("publish scripts must not hardcode a place or universe id")
	end
end)

test("the yard still builds when DataStores and Marketplace throw", function()
	local worldSrc = fs.readFile("src/server/World.luau")
	if string.find(worldSrc, "Lighting.Technology", 1, true) ~= nil then
		error("Lighting.Technology is not writable at runtime")
	end
	local project = fs.readFile("default.project.json")
	if string.find(project, '"Technology": "Future"', 1, true) == nil then
		error("the place file must set Future lighting")
	end
	if string.find(project, '"StreamingEnabled": true', 1, true) == nil then
		error("the place file must enable streaming")
	end
	local started = plantBench.startup()
	if started.parts < 1 then
		error("world did not build")
	end
	if started.storeCalls < 1 or started.marketCalls < 1 then
		error("startup did not reach the failing services")
	end
	for _, message in started.warnings do
		if string.find(message, "World failed", 1, true) ~= nil then
			error(message)
		end
	end
end)

test("plant detail stays dense enough for a phone", function()
	local built = countPlant()
	if built.parts < 1500 or built.parts > 3000 then
		error("plant part count " .. tostring(built.parts) .. " is outside 1500-3000")
	end
	local surfaces = built.classes.SurfaceGui or 0
	if surfaces > 16 then
		error("surface gui count " .. tostring(surfaces))
	end
	local function need(name: string, least: number)
		local have = built.names[name] or 0
		if have < least then
			error(name .. " count " .. tostring(have))
		end
	end
	need("Seam", 40)
	need("FanBlade", 12)
	need("FilterMedia", 20)
	need("SilencerSteam", 4)
	need("Conductor", 8)
	need("Grate", 20)
	if built.texts["Spark Spread Energy Center"] ~= true then
		error("missing the site sign")
	end
	if built.texts["Danger: high voltage"] ~= true then
		error("missing the high voltage sign")
	end
	if built.texts["Hearing protection required"] ~= true then
		error("missing the hearing sign")
	end
end)

test("control-room sign is a 2x2 hour, price, load, and output board", function()
	local hourLine, loadLine, priceLine, outputLine = TickerBoard.cells(TickerBoard.blank())
	if hourLine ~= "Hour ending —" or loadLine ~= "Load —%" then
		error(hourLine .. " / " .. loadLine)
	end
	if priceLine ~= "Real-time price $—/MWh" or outputLine ~= "Output — MW" then
		error(priceLine .. " / " .. outputLine)
	end

	local live = {
		hourEnding = 8,
		price = 48,
		loadPercent = TickerBoard.loadPercent(210, 300),
		outputMW = 210,
		spiked = false,
		summary = false,
	}
	hourLine, loadLine, priceLine, outputLine = TickerBoard.cells(live)
	if hourLine ~= "Hour ending 08" then
		error(hourLine)
	end
	if loadLine ~= "Load 70%" then
		error(loadLine)
	end
	if priceLine ~= "Real-time price $48.00/MWh" then
		error(priceLine)
	end
	if outputLine ~= "Output 210 MW" then
		error(outputLine)
	end
	if TickerBoard.loadPercent(0, 300) ~= 0 or TickerBoard.loadPercent(-5, 300) ~= 0 then
		error("offline load")
	end
	if TickerBoard.loadPercent(400, 246) ~= 100 then
		error("load caps at the available capacity")
	end
	local offline = {
		hourEnding = 24,
		price = 180.5,
		loadPercent = 0,
		outputMW = 0,
		spiked = true,
		summary = false,
	}
	hourLine, loadLine, priceLine, outputLine = TickerBoard.cells(offline)
	if hourLine ~= "Hour ending 24" or loadLine ~= "Load 0%" then
		error(hourLine .. " / " .. loadLine)
	end
	if priceLine ~= "Real-time price $180.50/MWh" or outputLine ~= "Output 0 MW" then
		error(priceLine .. " / " .. outputLine)
	end
	if TickerBoard.signature(live) ~= TickerBoard.signature(live) then
		error("signature should be stable")
	end
	if TickerBoard.signature(live) == TickerBoard.signature(offline) then
		error("a price or hour change must change the signature")
	end
	local spiked = {
		hourEnding = live.hourEnding,
		price = live.price,
		loadPercent = live.loadPercent,
		outputMW = live.outputMW,
		spiked = true,
		summary = false,
	}
	if TickerBoard.signature(live) == TickerBoard.signature(spiked) then
		error("spike flag is part of the scene key")
	end
	local _, _, spikedPrice = TickerBoard.cells(spiked)
	if spikedPrice ~= "Real-time price $48.00/MWh" then
		error(spikedPrice)
	end
	local _, _, bigPrice = TickerBoard.cells({
		hourEnding = 1,
		price = 1234.56,
		loadPercent = 100,
		outputMW = 999,
		spiked = false,
		summary = false,
	})
	if bigPrice ~= "Real-time price $1234.56/MWh" then
		error(bigPrice)
	end
	if string.find(bigPrice, "/MWh", 1, true) == nil then
		error("price is missing its unit")
	end
	if TickerBoard.outputText(999) ~= "Output 999 MW" then
		error(TickerBoard.outputText(999))
	end
	if TickerBoard.loadText(100) ~= "Load 100%" then
		error(TickerBoard.loadText(100))
	end
end)

local ControlRoom = loadShared("ControlRoom")
local Tutorial = loadShared("Tutorial")
local PlanEstimate = loadShared("PlanEstimate")
local BidPlan = loadShared("BidPlan")
local TutorialGate = loadShared("TutorialGate")
local TutorialPointer = loadShared("TutorialPointer")

test("shift-lead speech shows only inside the control room", function()
	if ControlRoom.enterable ~= true then
		error("the control room should be enterable")
	end
	if not ControlRoom.contains({ X = -18, Y = 4.5, Z = -28 } :: any) then
		error("the chair should sit inside the room")
	end
	if ControlRoom.contains({ X = 22, Y = 3, Z = 12 } :: any) then
		error("spawn is outside the control room")
	end
	if ControlRoom.contains({ X = -18, Y = 4.5, Z = -10 } :: any) then
		error("the yard in front of the door is outside")
	end
	local ticker = ControlRoom.tickerBox()
	if ControlRoom.intersectsApproach(ticker.cx, ticker.cy, ticker.cz, ticker.sx, ticker.sy, ticker.sz) then
		error("the yard board blocks the door approach")
	end
	if not ControlRoom.intersectsApproach(-18, 5.35, -20.5, 17.6, 5.2, 0.3) then
		error("the approach box should still catch a board across the door")
	end
	local FaceLayout = loadShared("FaceLayout")
	if not FaceLayout.usesDesktop(1000) or not FaceLayout.usesDesktop(1024) or FaceLayout.usesDesktop(999) then
		error("desktop layout starts at 1000 px")
	end
	local wideW, wideH = FaceLayout.pixelSize(1600, 900)
	if wideW > FaceLayout.DesignWidth or wideH > FaceLayout.DesignHeight then
		error("the faceplate must stay inside 1280 by 720")
	end
	local deskW, deskH = FaceLayout.pixelSize(1024, 768)
	if deskW > 1024 or deskH > 768 or deskW > FaceLayout.DesignWidth then
		error("a 1024 px window must still frame the board")
	end
	if not ViewMode.showsTrendStrips(false, true) or ViewMode.showsTrendStrips(true, true) then
		error("three trend strips are the wide default, and advanced view turns them off")
	end
	local hmi = fs.readFile("src/client/Hmi.luau")
	if string.find(hmi, "BuilderSans.json", 1, true) == nil or string.find(hmi, "PointerRing", 1, true) == nil then
		error("the faceplate should stay on Variant A")
	end
	if string.find(hmi, "ViewportSize.X >= 1000", 1, true) == nil then
		error("wide screens should get the three trend strips")
	end
	if string.find(hmi, "gui.advancedView == true", 1, true) == nil then
		error("advanced view should stay off until the player turns it on")
	end
	if string.find(hmi, "DesktopFace.build", 1, true) == nil then
		error("desktop should use the framed Variant A board")
	end
	local desk = fs.readFile("src/client/DesktopFace.luau")
	if string.find(desk, "EARLY ACCESS", 1, true) == nil or string.find(desk, "AutomaticSize", 1, true) == nil then
		error("the early access chip should stay on one line")
	end
	if string.find(desk, "12a", 1, true) == nil or string.find(desk, "Hour ending", 1, true) == nil then
		error("trends need clock ticks and tiles need an hour-ending subline")
	end
	if string.find(desk, "+ ADVANCED", 1, true) == nil or string.find(desk, "ON TRACK", 1, true) == nil then
		error("nav and goals should use the Variant A chips")
	end
	if string.find(desk, "HRSG", 1, true) == nil or string.find(desk, "DesktopFlow", 1, true) == nil then
		error("the plant train should be a schematic with flow dots")
	end
	if string.find(desk, "%d active", 1, true) ~= nil then
		error("the alarm count belongs in the circle, not beside it")
	end
	if string.find(desk, "ALARMS · ALL CLEAR", 1, true) == nil or string.find(desk, "$/MWh", 1, true) == nil then
		error("the idle alarm card and the price unit should stay on the desktop board")
	end
	local yard = fs.readFile("src/server/Yard.luau")
	if
		string.find(yard, "BuilderSans.json", 1, true) == nil
		or string.find(yard, "FontStyle.Italic", 1, true) ~= nil
	then
		error("the yard board should use Builder Sans with no italics")
	end
	ControlRoom.enterable = false
	if ControlRoom.contains({ X = -18, Y = 4.5, Z = -28 } :: any) then
		ControlRoom.enterable = true
		error("turning the room off hides the speech")
	end
	ControlRoom.enterable = true
end)

test("the first-day notes show until they have been seen, and can be replayed by step", function()
	if not Tutorial.shouldShow(false) then
		error("an unseen tutorial should show")
	end
	if Tutorial.shouldShow(true) then
		error("a seen tutorial should stay quiet")
	end
	if #Tutorial.stepIds ~= 3 then
		error("expected three tutorial steps")
	end
	local first = Tutorial.step(1)
	if first == nil or first.Body ~= "Pick how hard to run in each part of the day." then
		error("step 1 drifted from the tutorial copy")
	end
end)

test("tutorial steps advance only on their action", function()
	if TutorialGate.advance(1, "runPlan", 4) ~= 1 then
		error("run plan does not skip the bidding steps")
	end
	if TutorialGate.advance(1, "openBidding", 0) ~= 2 then
		error("opening bidding should reach step 2")
	end
	if TutorialGate.advance(2, "review", 3) ~= 2 then
		error("three blocks is not all four")
	end
	if TutorialGate.advance(2, "review", 4) ~= 3 then
		error("four reviewed blocks should reach run this plan")
	end
	if TutorialGate.advance(3, "runPlan", 4) ~= 4 then
		error("run this plan should reach the hour")
	end
	if TutorialGate.advance(4, "hourCleared", 4) ~= 5 then
		error("the first cleared hour should reach the alarm")
	end
	if TutorialGate.advance(5, "alarmChoice", 4) ~= 6 then
		error("an alarm choice should reach the grade")
	end
	if TutorialGate.advance(2, "skip", 1) ~= 0 then
		error("skip ends the tutorial")
	end
	if TutorialGate.advance(6, "finish", 4) ~= 0 then
		error("finish ends the tutorial")
	end
	if TutorialGate.advance(2, "looksGood", 0) ~= 3 then
		error("Looks good should accept the default plan with no edits")
	end
	if TutorialGate.advance(2, "runPlan", 0) ~= 4 then
		error("confirming the bid should also leave the bidding step")
	end
	if TutorialGate.advance(4, "next", 0) ~= 5 then
		error("Next should clear the hour step")
	end
end)

test("step 1 advances via Looks good without bid edits", function()
	if TutorialGate.advance(2, "looksGood", 0) ~= 3 then
		error("the bidding step should advance without touching a level")
	end
	if TutorialGate.target(2) ~= "looksGood" then
		error("the highlight should be the Looks good button")
	end
end)

test("step 5 spawns a practice alarm and any response advances with no profit change", function()
	local TutorialPractice = loadShared("TutorialPractice")
	local card = TutorialPractice.card()
	if card.title ~= "ALARM · PRACTICE TRIP" then
		error(card.title)
	end
	if string.find(card.subline, "No cost", 1, true) == nil then
		error(card.subline)
	end
	if TutorialGate.target(5) ~= "practiceCard" then
		error("step 5 should highlight the decision card")
	end
	for _, choice in card.choices do
		local result = TutorialPractice.resolve(choice.id)
		if result.profitDelta ~= 0 or result.goalsChanged or result.cleanDayChanged or result.statsChanged then
			error(choice.id .. " changed the plant")
		end
		if result.explanation == "" then
			error(choice.id .. " needs an explanation")
		end
		if TutorialGate.advance(5, result.action, 0) ~= 6 then
			error(choice.id .. " should advance")
		end
	end
	local face = fs.readFile("src/client/Hmi.luau")
	if string.find(face, "TutorialPractice.resolve", 1, true) == nil then
		error("the client should resolve the practice alarm locally")
	end
	if string.find(face, "if practiceOpen then", 1, true) == nil then
		error("a real alarm choice must ignore the practice card")
	end
end)

test("each tutorial step has a completion path", function()
	for step = 1, 6 do
		local action = TutorialGate.completes(step)
		local nextStep = TutorialGate.advance(step, action, 0)
		if step == 6 then
			if nextStep ~= 0 then
				error("finish should end the tutorial")
			end
		elseif nextStep ~= step + 1 then
			error(string.format("step %d via %s went to %s", step, action, tostring(nextStep)))
		end
		local aim = TutorialGate.target(step)
		if step == 5 and aim ~= "practiceCard" then
			error("step 5 highlight")
		end
		if aim == "" then
			error("step " .. step)
		end
	end
end)

test("the tutorial bubble sits outside the bright hole around the target", function()
	local below = TutorialPointer.place(800, 600, 40, 40, 160, 48, 280, 140)
	if below.side ~= "below" then
		error(below.side)
	end
	if below.holeX > 40 or below.holeY > 40 or below.holeX + below.holeW < 200 or below.holeY + below.holeH < 88 then
		error("the hole must contain the target")
	end
	if
		TutorialPointer.overlaps(
			below.bubbleX,
			below.bubbleY,
			below.bubbleW,
			below.bubbleH,
			below.holeX,
			below.holeY,
			below.holeW,
			below.holeH
		)
	then
		error("the bubble covers the target")
	end
	local above = TutorialPointer.place(800, 600, 40, 500, 160, 48, 280, 140)
	if above.side ~= "above" then
		error(above.side)
	end
	if
		TutorialPointer.overlaps(
			above.bubbleX,
			above.bubbleY,
			above.bubbleW,
			above.bubbleH,
			above.holeX,
			above.holeY,
			above.holeW,
			above.holeH
		)
	then
		error("a low target still gets covered")
	end
	local phone = TutorialPointer.place(390, 844, 8, 780, 360, 50, 360, 160)
	if
		phone.bubbleX < 0
		or phone.bubbleY < 0
		or phone.bubbleX + phone.bubbleW > 391
		or phone.bubbleY + phone.bubbleH > 845
	then
		error("phone bubble left the viewport")
	end
	local tablet = TutorialPointer.place(1024, 768, 12, 700, 200, 40, 420, 160)
	if tablet.bubbleY + tablet.bubbleH > 769 or tablet.bubbleX + tablet.bubbleW > 1025 then
		error("tablet bubble left the viewport")
	end
end)

test("the bidding estimate is energy, revenue, fuel, and margin at the forecast", function()
	local schedule = table.create(24, 0)
	local prices = table.create(24, 40)
	for hour = 1, 24 do
		schedule[hour] = 300
		prices[hour] = 50
	end
	local quote = PlanEstimate.quote(schedule, prices)
	if math.abs(quote.energyMwh - 7200) > 1 then
		error("energy " .. tostring(quote.energyMwh))
	end
	if math.abs(quote.revenue - 7200 * 50) > 1 then
		error("revenue " .. tostring(quote.revenue))
	end
	if quote.fuel <= 0 then
		error("full load still burns fuel")
	end
	if math.abs(quote.margin - (quote.revenue - quote.fuel)) > 0.01 then
		error("margin is revenue minus fuel")
	end
	local offline = PlanEstimate.quote(table.create(24, 0), prices)
	if offline.energyMwh ~= 0 or offline.revenue ~= 0 or offline.fuel ~= 0 then
		error("an off plan has no energy, revenue, or fuel")
	end
end)

test("a brand-new day 1 snapshot survives nil fields", function()
	local HmiSnapshot = loadShared("HmiSnapshot")
	local fresh = {
		phase = "DayAhead",
		bestProfit = nil,
		profit = nil,
		schedule = nil,
		outputByHour = nil,
		profitByHour = nil,
		achievements = nil,
		daysPlayed = nil,
		captureHours = nil,
		captureSum = nil,
		fullDay = nil,
		hadTrip = nil,
		xp = nil,
		roundsCompleted = nil,
		rankName = nil,
		dayWord = nil,
		daySubline = nil,
		autoNotice = nil,
		autoPlanDay = nil,
		autoPlanGap = nil,
		dayGrade = nil,
		dayTip = nil,
		dayPerfect = nil,
		dayXp = nil,
		tutorialSeen = nil,
		outputMW = nil,
		quietShift = nil,
		rankedUp = nil,
	}
	local snap = HmiSnapshot.fromRun(fresh)
	if snap.phase ~= "DayAhead" or snap.roundsCompleted ~= 0 or snap.profit ~= 0 then
		error("day 1 defaults")
	end
	if snap.bestProfit ~= -1 or snap.rankName ~= "Trainee Operator" then
		error("a missing best must not be compared as a number")
	end
	if typeof(snap.goals) ~= "table" or #snap.goals < 6 then
		error("goals should still be sent")
	end
	for _, aim in snap.goals do
		if aim.id == "personal_best" and aim.done then
			error("nil best profit is not a personal best")
		end
	end
	local today = HmiSnapshot.goalsToday(fresh)
	if today.personal_best or today.five_days or today.afternoon_max or today.no_outage then
		error("nil day 1 aims should be open")
	end
	local early = HmiSnapshot.goalsToday({
		phase = "DayAhead",
		fullDay = true,
		hadTrip = false,
		bestProfit = 100,
		profit = 0,
	})
	if early.no_outage or early.personal_best then
		error("a day that has not started is not on track")
	end
	local skipped = HmiSnapshot.field("demo", function()
		error("boom")
	end, "kept")
	if skipped ~= "kept" then
		error("a bad field should keep the rest of the snapshot")
	end
	local round = fs.readFile("src/server/RoundService.luau")
	if string.find(round, "run.bestProfit > 0", 1, true) ~= nil then
		error("the snapshot still compares a nil personal best")
	end
	if string.find(round, "HmiSnapshot.goalsToday", 1, true) == nil then
		error("the server snapshot should use the nil-safe goals")
	end
end)

test("an unsubmitted plan becomes the suggestion, not Medium all day", function()
	local medium = Config.Plant.BlockMediumMW
	local naive = BidPlan.naiveSchedule()
	if #naive ~= 24 or naive[1] ~= medium or naive[24] ~= medium then
		error("naive is Medium every hour")
	end
	local day = DayType.get("gas")
	local forecast = DayType.shape(day, MarketModel.buildForecast(Rng.new(4)))
	local suggested = BidPlan.suggestedSchedule(forecast, day)
	local same = true
	for hour = 1, 24 do
		if suggested[hour] ~= naive[hour] then
			same = false
		end
	end
	if same then
		error("the gas-spike suggestion should not be the naive plan")
	end
	local closed = BidPlan.atWindowClose(false, naive, suggested, 0, forecast, day)
	if closed.kind ~= "suggested" or closed.schedule[1] ~= suggested[1] then
		error("days 1 to 3 should submit the suggestion")
	end
	local kept = BidPlan.atWindowClose(true, naive, suggested, 5, forecast, day)
	if kept.kind ~= "player" or kept.schedule[8] ~= naive[8] then
		error("a submitted plan should stay")
	end
	local forecastProfit = BalanceSim.play(suggested, forecast, day.fuelMultiplier)
	if forecastProfit < -0.5 then
		error(string.format("suggested gas plan lost %.0f on the forecast", forecastProfit))
	end
	local round = fs.readFile("src/server/RoundService.luau")
	if string.find(round, "BidPlan.atWindowClose", 1, true) == nil then
		error("the window close should call the pre-fill")
	end
	if string.find(round, "BidPlan.noticeText", 1, true) == nil then
		error("the suggested-plan notice should be sent")
	end
	if string.find(round, 'id == "autoPlan"', 1, true) == nil then
		error("the auto-plan notice should be dismissible for the day")
	end
	local Strings = loadShared("Strings")
	if Strings.Notice.suggested ~= "We used the suggested plan. Open Bidding to set your own." then
		error(Strings.Notice.suggested)
	end
	if BidPlan.noticeText("suggested", 0) ~= Strings.Notice.suggested then
		error("days 1 to 3 keep the suggested-plan sentence")
	end
end)

test("from day 4 an empty bid is the auto plan, not a projected loss", function()
	if Config.AUTO_PLAN_EFFICIENCY ~= 0.85 then
		error("the efficiency constant moved")
	end
	local AutoPlanAnalytics = loadShared("AutoPlanAnalytics")
	if AutoPlanAnalytics.event(3, 1000) ~= nil or AutoPlanAnalytics.event(4, -1) ~= nil then
		error("auto-plan analytics should ignore onboarding days and a negative gap")
	end
	local logged = AutoPlanAnalytics.event(4, 1500.4)
	if logged == nil or logged.name ~= "AutoPlan" or logged.value ~= 1500 or logged.dayIndex ~= 4 then
		error("auto-plan analytics")
	end
	for _, id in DayType.ids() do
		local day = DayType.get(id)
		local forecast = DayType.shape(day, MarketModel.buildForecast(Rng.new(11)))
		local suggested = BidPlan.suggestedSchedule(forecast, day)
		for _, completed in { 0, 1, 2 } do
			local early = BidPlan.atWindowClose(false, suggested, suggested, completed, forecast, day)
			if early.kind ~= "suggested" then
				error(id .. " day " .. tostring(completed + 1))
			end
			for hour = 1, 24 do
				if early.schedule[hour] ~= suggested[hour] then
					error("onboarding should keep the suggestion")
				end
			end
		end
		local later = BidPlan.atWindowClose(false, suggested, suggested, 3, forecast, day)
		if later.kind ~= "auto" then
			error(id .. " day 4 should use the auto plan")
		end
		local suggestedMargin = BidPlan.forecastMargin(suggested, forecast, day)
		local autoMargin = BidPlan.forecastMargin(later.schedule, forecast, day)
		if suggestedMargin > 0.5 and autoMargin < -0.5 then
			error(string.format("%s auto plan projected a loss of %.0f", id, autoMargin))
		end
		if suggestedMargin > 1000 then
			local ratio = autoMargin / suggestedMargin
			if ratio < 0.7 or ratio > 1.001 then
				error(string.format("%s auto plan ratio %.2f", id, ratio))
			end
		end
		local notice = BidPlan.noticeText("auto", later.gap)
		if string.find(notice, "Auto plan used.", 1, true) == nil or string.find(notice, "$", 1, true) == nil then
			error(notice)
		end
		if BidPlan.noticeText("auto", later.gap) ~= notice then
			error("the notice is one sentence for the day")
		end
	end
	local face = fs.readFile("src/client/Hmi.luau")
	if string.find(face, "AutoPlanAnalytics.event", 1, true) == nil then
		error("the client should log the auto plan once")
	end
end)

test("the first three days are ordinary or a heat wave", function()
	local function rolled(seed: number, completed: number): string
		return DayType.roll(Rng.new(seed), completed).id
	end
	for completed = 0, 2 do
		if rolled(20000, completed) ~= "ordinary" or rolled(22245, completed) ~= "heat" then
			error(
				string.format(
					"day %d rolled %s and %s",
					completed + 1,
					rolled(20000, completed),
					rolled(22245, completed)
				)
			)
		end
	end
	if rolled(20000, 3) == "ordinary" or rolled(20000, 3) == "heat" then
		error("day 4 should be able to leave the safe pair, got " .. rolled(20000, 3))
	end
	if rolled(22245, 3) ~= "gas" then
		error("expected a gas spike on day 4, got " .. rolled(22245, 3))
	end
	if DayType.earliest({}) ~= 0 or DayType.earliest({ 4, 0, 2 }) ~= 0 or DayType.earliest({ 3, 9 }) ~= 3 then
		error("the shared day follows the least experienced player")
	end
end)

test("a projected loss warns with the dollar figure", function()
	if BidPlan.lossWarning(0) ~= nil or BidPlan.lossWarning(1200) ~= nil or BidPlan.lossWarning(-0.4) ~= nil then
		error("a scratch or a profit should stay quiet")
	end
	local warned = BidPlan.lossWarning(-1500)
	if
		warned == nil
		or string.find(warned, "Projected loss", 1, true) == nil
		or string.find(warned, "-$1,500", 1, true) == nil
	then
		error(warned or "missing warning")
	end
	local prices = table.create(24, 40)
	local full = table.create(24, 300)
	local cheap = PlanEstimate.quote(full, prices, 1)
	local gas = PlanEstimate.quote(full, prices, 1.6)
	if gas.fuel <= cheap.fuel then
		error("a gas spike should burn more fuel in the estimate")
	end
	if gas.margin >= 0 then
		error(string.format("300 MW at $40/MWh on a gas spike should lose, got %.0f", gas.margin))
	end
	local gasWarning = BidPlan.lossWarning(gas.margin)
	if gasWarning == nil or string.find(gasWarning, "$", 1, true) == nil then
		error("the gas estimate should warn with a dollar figure")
	end
	local face = fs.readFile("src/client/Hmi.luau")
	if string.find(face, "Strings.Button.useSuggested", 1, true) == nil then
		error("the warning needs a one-tap suggested plan")
	end
end)

test("career ranks, quiet shifts, grades, and goals are earned", function()
	if Career.rankFor(0).name ~= "Trainee Operator" then
		error(Career.rankFor(0).name)
	end
	if Career.rankFor(250).id ~= "operator" or Career.rankFor(9000).name ~= "Plant Manager" then
		error("rank thresholds")
	end
	local ranks = Career.ranks()
	local Strings = loadShared("Strings")
	if Strings.Rank.lockedWord ~= "Locked" or Strings.Rank.analyst ~= "AI Analyst. Unlocks at Shift Supervisor." then
		error(Strings.Rank.analyst)
	end
	local sawSupervisor = false
	for _, rank in ranks do
		if rank.id == "supervisor" and rank.name == "Shift Supervisor" then
			sawSupervisor = true
		end
	end
	if not sawSupervisor then
		error("the rank list should include Shift Supervisor")
	end
	local face = fs.readFile("src/client/Hmi.luau")
	if string.find(face, "Strings.Rank.analyst", 1, true) == nil then
		error("the rank list should show the locked analyst")
	end
	local previousXp = 0
	local previousGap = 0
	for index, rank in ranks do
		if index > 1 then
			local gap = rank.xp - previousXp
			if gap < 200 then
				error(rank.id .. " is too cheap")
			end
			if previousGap > 0 and gap > previousGap * 3 then
				error(rank.id .. " is a rank wall")
			end
			previousGap = gap
		end
		previousXp = rank.xp
	end
	local loss = Career.applyDay(Career.blankStats(), {
		profit = -1000,
		prices = Config.Market.ForecastPricePerMwh,
		hadTrip = true,
		investigated = false,
		swappedFilter = false,
		rodeDerate = false,
		hotRestart = false,
		captureRate = 0,
		captureHours = 0,
		eveningMwh = 0,
		quiet = false,
		onlineDuringSpike = false,
		fullDay = true,
	})
	if loss.xpGain < 50 then
		error("a losing day should still move the rank")
	end
	if Career.wantsQuietShift(0, 0) then
		error("the teaching day is not a quiet shift")
	end
	local quiet = 0
	for roll = 0, 599 do
		if Career.wantsQuietShift(3, roll / 600) then
			quiet = quiet + 1
		end
	end
	if quiet < 80 or quiet > 120 then
		error("quiet shifts should be about 1 in 6, got " .. tostring(quiet))
	end
	local facts = {
		profit = 200000,
		prices = Config.Market.ForecastPricePerMwh,
		hadTrip = false,
		investigated = false,
		swappedFilter = false,
		rodeDerate = false,
		hotRestart = false,
		captureRate = 0.97,
		captureHours = 20,
		eveningMwh = 1200,
		quiet = true,
		onlineDuringSpike = false,
		fullDay = true,
	}
	local perfect = Career.perfectProfit(facts.prices)
	if perfect <= 0 then
		error("a forecast day has a positive perfect bid")
	end
	if Career.grade(perfect, perfect) ~= "A" or Career.grade(perfect * 0.5, perfect) ~= "D" then
		error("grade bands")
	end
	local result = Career.applyDay(Career.blankStats(), facts)
	if result.xpGain <= 0 or result.rank.name == "" then
		error("a finished day grants XP")
	end
	local goalDone = 0
	for _, goal in result.goals do
		if goal.done then
			goalDone = goalDone + 1
		end
	end
	if goalDone < 3 then
		error("a clean accurate peak day clears the three goals")
	end
	if not result.stats.achievements.quiet_shift or not result.stats.achievements.first_day then
		error("quiet shift and first day should record")
	end
	if result.stats.lifetimeEarnings ~= facts.profit then
		error("lifetime earnings add the day's profit")
	end
	local tripped = Career.tip({
		profit = 1,
		prices = facts.prices,
		hadTrip = true,
		investigated = false,
		swappedFilter = false,
		rodeDerate = false,
		hotRestart = true,
		captureRate = 0,
		captureHours = 0,
		eveningMwh = 0,
		quiet = false,
		onlineDuringSpike = false,
		fullDay = true,
	})
	if string.find(tripped, "Investigating", 1, true) == nil then
		error(tripped)
	end
	local locked = { sessionLock = { jobId = "other", at = 1000 } }
	if ProfileRecord.merge(locked, { xp = 10 }, "mine", 1050) ~= nil then
		error("a live session lock must block the save")
	end
	local saved = ProfileRecord.merge(locked, { xp = 10, displayName = "Ada" }, "mine", 1200)
	if saved == nil or saved.xp ~= 10 or saved.sessionLock.jobId ~= "mine" then
		error("an expired lock allows the merge")
	end
	local tease = Career.tease(2)
	if tease.text == "" then
		error("tease")
	end
	local biased = Career.applyTease({ 40, 40, 40, 40, 40, 40 }, "cold")
	if biased[1] >= 40 then
		error("a cool night eases the overnight price")
	end
end)

local failed = 0
local OfferWindow = loadShared("OfferWindow")
local StatusKind = loadShared("StatusKind")

test("a market day walks standby, running, derate, trip, restart, and a grade", function()
	local schedule = table.create(24, 300)
	local blank = {
		phase = "DayAhead",
		hourIndex = 0,
		outputMW = 0,
		scheduledMW = schedule,
		tripped = false,
		startupHoursRemaining = 0,
		derate = 0,
		filterChoice = "",
	}
	if StatusKind.kind(blank) ~= "standby" then
		error(StatusKind.kind(blank))
	end
	local running = table.clone(blank)
	running.phase = "RealTime"
	running.hourIndex = 8
	running.outputMW = 300
	if StatusKind.kind(running) ~= "running" then
		error(StatusKind.kind(running))
	end
	local derated = table.clone(running)
	derated.derate = 0.18
	derated.outputMW = 246
	if StatusKind.kind(derated) ~= "derated" then
		error(StatusKind.kind(derated))
	end
	local tripped = table.clone(running)
	tripped.tripped = true
	tripped.outputMW = 0
	if StatusKind.kind(tripped) ~= "tripped" then
		error(StatusKind.kind(tripped))
	end
	local restart = table.clone(running)
	restart.startupHoursRemaining = 2
	restart.outputMW = 0
	restart.tripped = false
	restart.tripChoice = "HotRestart"
	if StatusKind.kind(restart) ~= "restarting" then
		error(StatusKind.kind(restart))
	end
	local spool = table.clone(running)
	spool.hourIndex = 1
	spool.outputMW = 0
	spool.startupHoursRemaining = 1
	if StatusKind.kind(spool) ~= "starting" then
		error(StatusKind.kind(spool))
	end
	local prices = Config.Market.ForecastPricePerMwh
	local profit = 0
	local previous = 0
	for hour = 1, 24 do
		local result = PlantModel.simulateHour({
			previousMW = previous,
			scheduledMW = 300,
			tripped = false,
			startupHoursRemaining = 0,
			ambientF = Config.Plant.DefaultAmbientF,
			capacityDerateFraction = 0,
			pricePerMwh = prices[hour],
			holdSetpoint = hour == 1,
			modifiers = Modifiers.identity(),
		})
		profit = profit + result.profit
		previous = result.outputMW
	end
	local perfect = Career.perfectProfit(prices)
	local grade = Career.grade(profit, perfect)
	if profit <= 0 then
		error(string.format("a full-load day lost money: %.0f", profit))
	end
	if grade ~= "A" and grade ~= "B" and grade ~= "C" and grade ~= "D" and grade ~= "F" then
		error("missing grade " .. tostring(grade))
	end
	if grade == "A" then
		error("running Max through cheap hours should not grade as a perfect day")
	end
end)

test("cleared hours and a closed day refuse new bids", function()
	if OfferWindow.canEdit("Summary", 24, 10) then
		error("summary is closed")
	end
	if OfferWindow.canEdit("RealTime", 14, 14) then
		error("the clearing hour is locked")
	end
	if OfferWindow.canEdit("RealTime", 14, 8) then
		error("a past hour is locked")
	end
	if not OfferWindow.canEdit("RealTime", 14, 15) then
		error("a future hour stays editable")
	end
	if not OfferWindow.canEdit("DayAhead", 0, 1) then
		error("day-ahead is open")
	end
	if OfferWindow.openHours("RealTime", 24) ~= 0 then
		error("after hour 24 the window is closed")
	end
end)

test("the tutorial bubble stays on a phone and a 4:3 tablet", function()
	local function inside(viewW: number, viewH: number, x: number, y: number)
		local placed = TutorialPointer.place(viewW, viewH, x, y, 120, 44, math.min(420, viewW - 16), 148)
		if placed.bubbleX < 0 or placed.bubbleY < 0 then
			error("bubble origin is off the screen")
		end
		if placed.bubbleX + placed.bubbleW > viewW + 1 or placed.bubbleY + placed.bubbleH > viewH + 1 then
			error("bubble runs off " .. tostring(viewW) .. "x" .. tostring(viewH))
		end
		if
			TutorialPointer.overlaps(
				placed.bubbleX,
				placed.bubbleY,
				placed.bubbleW,
				placed.bubbleH,
				placed.holeX,
				placed.holeY,
				placed.holeW,
				placed.holeH
			)
		then
			error("bubble covers the hole")
		end
	end
	inside(390, 844, 16, 640)
	inside(1024, 768, 40, 620)
	inside(390, 844, 200, 20)
end)

test("skill pays and always-max is not the winning habit", function()
	local report = BalanceSim.run(120)
	if report.naive <= 0 then
		error(string.format("naive lost money: %.0f", report.naive))
	end
	if report.naive > 40000 then
		error(string.format("naive profit is not small: %.0f", report.naive))
	end
	if not (report.expert > report.average and report.average > report.naive) then
		error(string.format("order expert %.0f average %.0f naive %.0f", report.expert, report.average, report.naive))
	end
	if report.alwaysMax >= report.average then
		error(string.format("always-max %.0f beat the suggestion %.0f", report.alwaysMax, report.average))
	end
	if report.alwaysMaxBestDays > report.days * 0.4 then
		error(string.format("always-max won %d of %d days", report.alwaysMaxBestDays, report.days))
	end
end)

test("reduced motion stops the roll-up and the flow speedup", function()
	local snapped = Settings.shownProfit(0, 1000, 0.016, true)
	if snapped ~= 1000 then
		error("reduced motion should show the profit immediately")
	end
	local crawling = Settings.shownProfit(0, 1000, 0.016, false)
	if crawling <= 0 or crawling >= 1000 then
		error("the roll-up should move partway")
	end
	local steady = Settings.flowPace(300, true)
	local fast = Settings.flowPace(300, false)
	if steady ~= 0.15 or fast <= steady then
		error(string.format("pace steady %.2f fast %.2f", steady, fast))
	end
	if Settings.statusWord("DERATED", false) ~= "DERATED" then
		error("colorblind off keeps the word")
	end
	if Settings.statusWord("DERATED", true) == "DERATED" then
		error("colorblind on adds a shape")
	end
end)

test("tutorial funnel events are steps, skips, and finishes", function()
	local step = TutorialAnalytics.event("step", 2)
	if step == nil or step.name ~= "TutorialFunnel" or step.value ~= 2 or step.action ~= "step" then
		error("step event")
	end
	if TutorialAnalytics.event("skip", 4) == nil then
		error("skip event")
	end
	if TutorialAnalytics.event("finish", 6) == nil then
		error("finish event")
	end
	if TutorialAnalytics.event("step", 0) ~= nil or TutorialAnalytics.event("buy", 1) ~= nil then
		error("rejected a bad funnel event")
	end
end)

test("the process graphic is an optional advanced view", function()
	if ViewMode.trainHeight(false) ~= 64 then
		error("standard train height")
	end
	if ViewMode.trainHeight(true) <= ViewMode.trainHeight(false) then
		error("advanced train should grow")
	end
	if ViewMode.showsTrendStrips(true, true) or ViewMode.showsTrendLine(true, false) then
		error("advanced view hides both trend readouts")
	end
	if not ViewMode.showsTrendStrips(false, true) or not ViewMode.showsTrendLine(false, false) then
		error("standard view keeps the phone line and the wide strips")
	end
end)

test("a client cannot set profit, output, or a grade", function()
	local poisoned = {
		kind = "hour",
		hour = 5,
		mw = 210,
		profit = 999999,
		outputMW = 300,
		grade = "A",
		xp = 50,
		bestProfit = 1,
	}
	local offer = RemoteGuard.schedule(poisoned)
	if offer == nil or offer.kind ~= "hour" or offer.hour ~= 5 or offer.mw ~= 210 then
		error("a normal hour offer should pass")
	end
	if (offer :: any).profit ~= nil or (offer :: any).grade ~= nil or (offer :: any).outputMW ~= nil then
		error("client money was copied onto the command")
	end
	if RemoteGuard.schedule({ kind = "hour", hour = 0, mw = 100 }) ~= nil then
		error("hour 0")
	end
	if RemoteGuard.schedule({ kind = "hour", hour = 25, mw = 100 }) ~= nil then
		error("hour 25")
	end
	if RemoteGuard.schedule({ kind = "hour", hour = 3, mw = 0 / 0 }) ~= nil then
		error("nan megawatts")
	end
	if RemoteGuard.schedule({ kind = "profit", hour = 3, mw = 100, profit = 1 }) ~= nil then
		error("profit kind")
	end
	local levels = { Overnight = "Off", Morning = "Max", Afternoon = "Max", Evening = "Off" }
	local blocks = RemoteGuard.schedule({ kind = "blocks", levels = levels, profit = 5 })
	if blocks == nil or blocks.kind ~= "blocks" or (blocks :: any).profit ~= nil then
		error("block plan")
	end
	levels.Morning = "Hack"
	if RemoteGuard.schedule({ kind = "blocks", levels = levels }) ~= nil then
		error("bad block level")
	end
	if RemoteGuard.schedule({ kind = "preset", preset = "FullLoad" }) == nil then
		error("known preset")
	end
	if RemoteGuard.schedule({ kind = "preset", preset = "GiveMoney" }) ~= nil then
		error("unknown preset")
	end
	local alarm = RemoteGuard.response({
		scenarioId = "UnitTrip",
		responseId = "HotRestart",
		profit = 10,
		grade = "A",
	})
	if alarm == nil or alarm.scenarioId ~= "UnitTrip" or (alarm :: any).profit ~= nil then
		error("alarm response")
	end
	if RemoteGuard.response({ scenarioId = string.rep("A", 80), responseId = "HotRestart" }) ~= nil then
		error("oversized scenario id")
	end
	if RemoteGuard.debug({ scenarioId = "UnitTrip", profit = 1 }, false) ~= nil then
		error("debug must stay off outside Studio")
	end
	if RemoteGuard.debug({ scenarioId = "UnitTrip" }, true) ~= "UnitTrip" then
		error("debug id")
	end
	if RemoteGuard.advance("RealTime") or not RemoteGuard.advance("Summary") then
		error("advance is summary only")
	end
	local bucket = nil
	local allowed = false
	for _ = 1, RemoteGuard.MaxPerSecond do
		allowed, bucket = RemoteGuard.takeToken(10, bucket, RemoteGuard.MaxPerSecond)
		if not allowed then
			error("the budget should allow a short burst")
		end
	end
	allowed, bucket = RemoteGuard.takeToken(10.2, bucket, RemoteGuard.MaxPerSecond)
	if allowed then
		error("the 41st call in one second should drop")
	end
	allowed, bucket = RemoteGuard.takeToken(11.3, bucket, RemoteGuard.MaxPerSecond)
	if not allowed then
		error("a new second should open the budget")
	end
end)

test("hidden faceplate work stays off", function()
	if UiBudget.tickFlow(false, true) or UiBudget.tickFlow(true, false) then
		error("flow dots should stop when the train or the face is hidden")
	end
	if not UiBudget.tickFlow(true, true) then
		error("flow dots should move on an open train")
	end
	if UiBudget.tickProfit(false, 0, 1000) then
		error("a closed face should not roll the profit")
	end
	if not UiBudget.tickProfit(true, 0, 1000) then
		error("an open face should roll a new profit")
	end
	if UiBudget.tickProfit(true, 10, 10.2) then
		error("a settled profit should not keep rewriting")
	end
	if not UiBudget.changed("Output 0 MW", "Output 10 MW") then
		error("a new console string should write")
	end
	if UiBudget.changed("Standby", "Standby") then
		error("the same console string should not write")
	end
end)

test("week aims invite one goal and never reset", function()
	local fresh = Progression.view({}, {})
	if fresh[1].mark ~= "When you want" or fresh[2].mark ~= "Later" then
		error(fresh[1].mark .. " " .. fresh[2].mark)
	end
	local text = string.lower(Progression.cardText(fresh))
	if
		string.find(text, "streak", 1, true)
		or string.find(text, "expires", 1, true)
		or string.find(text, "hurry", 1, true)
	then
		error("the goals card uses a dark pattern")
	end
	if string.find(text, "no penalty", 1, true) == nil then
		error("skipping a goal should stay free")
	end
	local done = Progression.view({ "personal_best", "no_outage" }, {})
	if done[1].mark ~= "Done" or done[3].mark ~= "When you want" then
		error("a finished aim should stay done and the next one should invite")
	end
	local schedule = table.create(24, 0)
	local output = table.create(24, -1)
	for hour = 13, 18 do
		schedule[hour] = 300
		output[hour] = 300
	end
	if not Progression.afternoonMax(schedule, output) then
		error("afternoon Max")
	end
	output[18] = -1
	if Progression.afternoonMax(schedule, output) then
		error("the peak is not done until hour 18 clears")
	end
	if not Progression.offlineOvernight(table.create(24, 0), 100, true) then
		error("offline overnight in the green")
	end
	if Progression.offlineOvernight(table.create(24, 0), -5, true) then
		error("a losing day is not the overnight aim")
	end
end)

test("the day report names the grade, the best hour, and one change", function()
	if DayReport.gradeLine("A") ~= "Grade A  Within 10% of a perfect bid." then
		error(DayReport.gradeLine("A"))
	end
	if DayReport.gradeLine("D") ~= "Grade D  At least 35% of a perfect bid." then
		error(DayReport.gradeLine("D"))
	end
	local prices = table.create(24, 40)
	local output = table.create(24, 0)
	local cumulative = table.create(24, -1)
	prices[4] = 36
	output[4] = 300
	cumulative[4] = -2000
	prices[16] = 90
	output[16] = 300
	cumulative[16] = 8000
	local review = DayReport.review("B", prices, output, cumulative)
	if string.find(review.bestCall, "16", 1, true) == nil then
		error(review.bestCall)
	end
	if string.find(review.tryTomorrow, "04", 1, true) == nil then
		error(review.tryTomorrow)
	end
	if string.find(review.gradeLine, "Grade B", 1, true) == nil then
		error(review.gradeLine)
	end
	if review.price[16] ~= 90 or review.output[16] ~= 300 or review.profit[16] <= 0 then
		error("hour bars")
	end
	if DayReport.dayNote("gas", -4000) ~= "Gas spike. Fuel was about $91/MWh, so hours left online lost money." then
		error(DayReport.dayNote("gas", -4000))
	end
	if string.find(DayReport.dayNote("wind", -1), "$0/MWh", 1, true) == nil then
		error(DayReport.dayNote("wind", -1))
	end
	if string.find(DayReport.dayNote("shoulder", -20), "$46/MWh", 1, true) == nil then
		error(DayReport.dayNote("shoulder", -20))
	end
	if string.find(DayReport.dayNote("heat", 160000), "$30/MWh", 1, true) == nil then
		error(DayReport.dayNote("heat", 160000))
	end
	if string.find(DayReport.dayNote("emergency", 130000), "$250/MWh", 1, true) == nil then
		error(DayReport.dayNote("emergency", 130000))
	end
	if DayReport.dayNote("heat", 20000) ~= "" or DayReport.dayNote("ordinary", -9000) ~= "" then
		error("a quiet result should not blame the day type")
	end
	if DayReport.dayNote("gas", 1100) ~= "" then
		error("a small gas-spike profit is not a loss")
	end
end)

test("status colors clear contrast and taps are at least 44 px", function()
	for _, pair in Contrast.statusPairs() do
		local score = Contrast.ratio(pair.ink, pair.fill)
		if not Contrast.passes(pair.ink, pair.fill) then
			error(string.format("%s contrast %.2f", pair.name, score))
		end
	end
	if not Contrast.tap(120, 44) or Contrast.tap(90, 22) or Contrast.tap(40, 44) then
		error("tap target rule")
	end
	if Contrast.MinimumBodyPx < 13 then
		error("body text floor")
	end
	local hmi = fs.readFile("src/client/Hmi.luau")
	if string.find(hmi, "58, 64, 72", 1, true) or string.find(hmi, "141, 31, 38", 1, true) then
		error("a status fill is still below the contrast bar")
	end
	if string.find(hmi, "fromOffset(132, 44)", 1, true) == nil then
		error("the skip control should be a 44 px target")
	end
	if string.find(hmi, "viewToggle.Size = UDim2.new(1, 0, 0, 44)", 1, true) == nil then
		error("advanced view should be a 44 px target")
	end
end)

test("six day types change the market and announce themselves", function()
	if #DayType.ids() ~= 6 then
		error("expected 6 day types")
	end
	local opening = DayType.roll(Rng.new(1), 0)
	if opening.id ~= "ordinary" and opening.id ~= "heat" then
		error("the first day should be ordinary or a heat wave")
	end
	local base = MarketModel.buildForecast(Rng.new(4))
	local heat = DayType.shape(DayType.get("heat"), base)
	local heatSum = 0
	local baseSum = 0
	for hour = 13, 18 do
		heatSum = heatSum + heat[hour]
		baseSum = baseSum + base[hour]
	end
	if heatSum <= baseSum then
		error("a heat wave should lift the afternoon")
	end
	local shoulder = DayType.shape(DayType.get("shoulder"), base)
	local function spread(prices: { number }): number
		local low = math.huge
		local high = -math.huge
		for hour = 1, 24 do
			low = math.min(low, prices[hour])
			high = math.max(high, prices[hour])
		end
		return high - low
	end
	if spread(shoulder) >= spread(base) then
		error("a shoulder day should tighten the spread")
	end
	local wind = DayType.shape(DayType.get("wind"), base)
	for hour = 1, 6 do
		if wind[hour] >= 0 then
			error("overnight should print below $0/MWh")
		end
	end
	local emergency = DayType.shape(DayType.get("emergency"), base)
	if emergency[15] ~= 250 then
		error("the emergency hour should sit on the cap")
	end
	if DayType.get("gas").fuelMultiplier <= 1 then
		error("a gas spike should raise fuel")
	end
	local cleared = MarketModel.clearPrice(Rng.new(3), -20, 0, DayType.floor(DayType.get("wind"), 2), nil)
	if cleared >= 0 then
		error("the windy floor should allow a negative print")
	end
	local capped = MarketModel.clearPrice(Rng.new(3), 400, 0, nil, DayType.cap(DayType.get("emergency"), 15))
	if capped > 250.001 then
		error("the emergency hour should not clear above the cap")
	end
	for _, id in DayType.ids() do
		local day = DayType.get(id)
		local first = string.sub(day.word, 1, 1)
		if first ~= string.upper(first) or day.subline == "" then
			error("day type needs a word and a subline")
		end
		if string.find(day.subline, "/MWh", 1, true) == nil and string.find(day.subline, "%%", 1, true) == nil then
			error(day.id .. " subline needs a unit")
		end
		local report = BalanceSim.runKind(40, id)
		if id ~= "ordinary" and report.expert <= report.alwaysMax then
			error(string.format("%s expert %.0f did not beat always-max %.0f", id, report.expert, report.alwaysMax))
		end
		if id == "shoulder" then
			if report.average < 0 then
				error(string.format("shoulder block suggestion lost money: %.0f", report.average))
			end
			if report.expert < report.average * 1.2 then
				error(
					string.format(
						"shoulder hour-by-hour %.0f should clearly beat blocks %.0f",
						report.expert,
						report.average
					)
				)
			end
		end
	end
	local announced = TickerBoard.cells({
		hourEnding = nil,
		price = nil,
		loadPercent = nil,
		outputMW = nil,
		spiked = false,
		summary = false,
		announceWord = "Heat wave",
		announceSub = "Afternoon prices run hot.",
	})
	if announced ~= "Heat wave" then
		error(announced)
	end
end)

test("new plant alarms have three free responses and a worse ride", function()
	if Scenarios.validate() ~= nil then
		error(Scenarios.validate())
	end
	for _, id in { "HrsgDrumLevel", "LubeOilTemp", "FuelGasPressure", "InletFilterDp" } do
		local alarm = Scenarios.get(id)
		if alarm == nil or #alarm.responses ~= 3 then
			error(id)
		end
		for _, response in alarm.responses do
			if response.cost ~= 0 then
				error(id .. " charges")
			end
			local lower = string.lower(response.label)
			if string.find(lower, "robux", 1, true) then
				error(id)
			end
		end
	end
	local secure = Decisions.impact("SecureOffline", 80, 300, 3, 8, 1)
	local hold = Decisions.impact("HoldDerate", 80, 300, 3, 8, 1)
	local ride = Decisions.impact("RideAlarm", 80, 300, 3, 8, 1)
	if not (ride < secure and secure < hold and hold < 0) then
		error(string.format("ride %.0f secure %.0f hold %.0f", ride, secure, hold))
	end
end)

test("one first-time hint shows, and a dismiss moves to the next", function()
	local quiet = {
		dayId = "ordinary",
		price = 40,
		derated = false,
		tripped = false,
		tutorialOpen = false,
	}
	if FirstHint.pick({}, quiet) ~= nil then
		error("an ordinary hour should not hint")
	end
	local busy = {
		dayId = "wind",
		price = -12,
		derated = true,
		tripped = true,
		tutorialOpen = true,
	}
	if FirstHint.pick({}, busy) ~= nil then
		error("the tutorial should hide hints")
	end
	busy.tutorialOpen = false
	local first = FirstHint.pick({}, busy)
	if first == nil or first.id ~= "dayType" then
		error("the day type should be the first hint")
	end
	local second = FirstHint.pick({ "dayType" }, busy)
	if second == nil or second.id ~= "negative" then
		error("dismissing the day type should reveal the price")
	end
	if FirstHint.known("buy") then
		error("unknown hint")
	end
end)

test("cosmetic passes are test placeholders at zero", function()
	local names = {
		"MugPlain",
		"MugPlant",
		"SlippersPlaid",
		"SlippersSolid",
		"ConsoleNight",
		"ConsolePaper",
		"NameplateBrass",
		"NameplateSteel",
	}
	for _, name in names do
		if Config.GamePassIds.Test[name] ~= 0 then
			error(name .. " must stay 0 until a TEST pass exists")
		end
		if Config.GamePassIds.Live[name] ~= nil then
			error(name .. " must not have a live id")
		end
	end
end)

test("profile merge keeps hints, achievements, and the tutorial", function()
	local old = {
		tutorialSeen = true,
		achievements = { "first_day" },
		hintsSeen = { "dayType" },
		xp = 100,
		sessionLock = { jobId = "mine", at = 1000 },
	}
	local merged =
		ProfileRecord.merge(old, { hintsSeen = { "negative" }, achievements = { "green_day" }, xp = 40 }, "mine", 2000)
	if merged == nil then
		error("own lock should allow the save")
	end
	local hints = ProfileRecord.readAchievements(merged.hintsSeen)
	if hints.dayType ~= true or hints.negative ~= true then
		error("hints should only grow")
	end
	local achievements = ProfileRecord.readAchievements(merged.achievements)
	if achievements.first_day ~= true or achievements.green_day ~= true then
		error("achievements should only grow")
	end
	if merged.tutorialSeen ~= true or merged.xp ~= 100 then
		error("a smaller incoming xp must not walk the rank backward")
	end
	local reset = ProfileRecord.merge(old, { resetTutorial = true, hintsSeen = { "walkthroughOffer" } }, "mine", 3000)
	if reset.tutorialSeen ~= false then
		error("a tutorial reset should clear the flag")
	end
	local resetHints = ProfileRecord.readAchievements(reset.hintsSeen)
	if resetHints.walkthroughOffer == true then
		error("a tutorial reset should clear the offer")
	end
	if resetHints.dayType ~= true then
		error("a tutorial reset should keep the other hints")
	end
end)

test("market clearing respects a windy floor and an emergency cap", function()
	local negative = MarketModel.clearPrice(Rng.new(11), -30, 0, -80, nil)
	if negative >= 0 then
		error("windy overnight should be allowed to print below $0/MWh")
	end
	local capped = MarketModel.clearPrice(Rng.new(11), 900, 50, nil, 250)
	if capped > 250.001 then
		error("a capped hour cleared at " .. tostring(capped))
	end
	local floored = MarketModel.clearPrice(Rng.new(11), 10, 0, nil, nil)
	if floored < Config.Market.PriceFloorPerMwh - 0.001 then
		error("the normal floor dropped")
	end
end)

test("riding a new alarm is the worst of its three outcomes", function()
	for _, id in { "HrsgDrumLevel", "LubeOilTemp", "FuelGasPressure", "InletFilterDp" } do
		local alarm = Scenarios.get(id)
		if alarm == nil then
			error(id)
		end
		local worst = math.huge
		local ride = 0
		local sawRide = false
		for _, response in alarm.responses do
			local impact = Decisions.impact(response.choice, 80, 300, 3, 8, 2)
			if impact < worst then
				worst = impact
			end
			if response.choice == "RideAlarm" then
				ride = impact
				sawRide = true
			end
		end
		if not sawRide or ride ~= worst then
			error(id .. " ride should be the worst outcome")
		end
	end
end)

test("for every day type, blocks do not lose and hour-by-hour keeps up", function()
	local function priced(day: DayType.Kind, forecast: { number }, hour: number): number
		local price = forecast[hour] or 0
		local floor = DayType.floor(day, hour)
		if floor == nil then
			floor = Config.Market.PriceFloorPerMwh
		end
		price = math.max(price, floor)
		local cap = DayType.cap(day, hour)
		if cap ~= nil then
			price = math.min(price, cap)
		end
		return price
	end
	for _, id in DayType.ids() do
		local day = DayType.get(id)
		local mods = Modifiers.identity()
		mods.fuelPriceMultiplier = day.fuelMultiplier
		local nameplate = Config.Plant.NameplateMW
		for seed = 1, 12 do
			local forecast = DayType.shape(day, MarketModel.buildForecast(Rng.new(seed * 1009 + 3)))
			local plans = BalanceSim.schedules(forecast, day)
			local blockProfit = 0
			local hourProfit = 0
			for hour = 1, 24 do
				local price = priced(day, forecast, hour)
				local function held(mw: number): number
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
					return result.profit
				end
				local offered = plans.average[hour] or 0
				blockProfit = blockProfit + held(offered)
				local atMax = held(nameplate)
				hourProfit = hourProfit + (if atMax > 0.5 then atMax else 0)
			end
			if blockProfit < -0.5 then
				error(string.format("%s seed %d block plan lost %.0f on the forecast", id, seed, blockProfit))
			end
			if hourProfit + 0.5 < blockProfit then
				error(
					string.format("%s seed %d hour-by-hour %.0f trailed blocks %.0f", id, seed, hourProfit, blockProfit)
				)
			end
		end
	end
end)

test("a cold unit with a full-day bid is starting at hour 1, then online at the offer", function()
	local schedule = PlantModel.scheduleFromBlocks({
		Overnight = "Max",
		Morning = "Max",
		Afternoon = "Max",
		Evening = "Max",
	})
	for hour = 1, 24 do
		if (schedule[hour] or 0) <= 0 then
			error("hour " .. hour .. " has no bid")
		end
	end
	local previous = 0
	local startup = 0
	local spool = false
	local firstOutput = 0
	local onlineHour = 0
	for hour = 1, 6 do
		local armed = PlantModel.armColdStart({
			scheduledMW = schedule[hour],
			previousMW = previous,
			startupHoursRemaining = startup,
			spoolIssued = spool,
			blocked = false,
		})
		startup = armed.startupHoursRemaining
		spool = armed.spoolIssued
		local kind = StatusKind.kind({
			phase = "RealTime",
			hourIndex = hour,
			outputMW = previous,
			scheduledMW = schedule,
			tripped = false,
			startupHoursRemaining = startup,
			derate = 0,
			filterChoice = "",
		})
		if hour == 1 and kind ~= "starting" then
			error("hour 1 should be starting, got " .. kind)
		end
		local result = PlantModel.simulateHour({
			previousMW = previous,
			scheduledMW = schedule[hour],
			tripped = false,
			startupHoursRemaining = startup,
			ambientF = Config.Plant.DefaultAmbientF,
			capacityDerateFraction = 0,
			pricePerMwh = 80,
			holdSetpoint = startup <= 0 and previous <= 0 and spool,
		})
		if hour == 1 and result.outputMW > 0.5 then
			error("hour 1 should still be spooling")
		end
		startup = result.startupHoursRemaining
		if result.outputMW > 0.5 and onlineHour == 0 then
			onlineHour = hour
			firstOutput = result.outputMW
		end
		if result.outputMW > 0 then
			spool = false
		end
		previous = result.outputMW
	end
	if onlineHour ~= Config.Plant.StartupHours + 1 then
		error("expected online at hour " .. tostring(Config.Plant.StartupHours + 1) .. ", got " .. tostring(onlineHour))
	end
	if math.abs(firstOutput - schedule[onlineHour]) > 0.5 then
		error("the first producing hour should hit the bid")
	end
end)

test("heat-wave choices are independent and a bypass names a dollar figure", function()
	local fog = Decisions.impact("InletFogging", 180, 300, 8, 12, 3)
	local ride = Decisions.impact("RideItOut", 180, 300, 8, 12, 3)
	if math.abs(fog + ride) < 1 then
		error("fog and ride are still mirrors")
	end
	local bypass = Decisions.impact("BypassTrip", 180, 300, 8, 12, 3)
	if bypass == 0 then
		error("bypass impact is blank")
	end
	local hold = Decisions.hourMargin(180, 300) * 8
	if hold <= 0 then
		error("the hold case should be a gain at $180/MWh")
	end
	local price = 179.55
	local hoursLeft = 13
	local fail = Decisions.bypassFailureCost(price, 300, hoursLeft)
	if fail > -600000 then
		error("bypass damage should include a repair above $600k, got " .. tostring(fail))
	end
	local bypassEv = Decisions.bypassExpectedImpact(price, 300, hoursLeft)
	local hotEv = Decisions.impact("HotRestart", price, 300, hoursLeft, 12, 1)
	local lookEv = Decisions.impact("InvestigateFirst", price, 300, hoursLeft, 12, 1)
	if not (bypassEv < hotEv and bypassEv < lookEv) then
		error(string.format("bypass EV %.0f should lose to hot %.0f and investigate %.0f", bypassEv, hotEv, lookEv))
	end
	if Config.Decisions.BypassRepairDollars < 600000 then
		error("repair bill")
	end
end)

test("today's goal chips ignore a saved achievement until the day has output", function()
	local GoalChips = loadShared("GoalChips")
	local quiet = GoalChips.mark("personal_best", {
		phase = "RealTime",
		hour = 1,
		profit = 0,
		best = 159647,
		produced = false,
		tripped = false,
		savedDone = true,
		savedMark = "Done",
	})
	if quiet ~= "NOT YET" then
		error(quiet)
	end
	local behind = GoalChips.mark("personal_best", {
		phase = "RealTime",
		hour = 12,
		profit = -13856,
		best = 159647,
		produced = true,
		tripped = true,
		savedDone = true,
		savedMark = "Done",
	})
	if behind ~= "BEHIND" then
		error(behind)
	end
	local pace = GoalChips.mark("personal_best", {
		phase = "RealTime",
		hour = 12,
		profit = 40000,
		best = 159647,
		produced = true,
		tripped = false,
		savedDone = true,
		savedMark = "Done",
	})
	if pace ~= "AT RISK" then
		error(pace)
	end
	local clean = GoalChips.mark("no_outage", {
		phase = "RealTime",
		hour = 12,
		profit = -13856,
		best = 159647,
		produced = true,
		tripped = true,
		savedDone = true,
		savedMark = "Done",
	})
	if clean ~= "BEHIND" then
		error(clean)
	end
end)

test("the legacy trip screen is gone and the alarms page is a card", function()
	local hmi = fs.readFile("src/client/Hmi.luau")
	if string.find(hmi, 'Name = "Trip"', 1, true) or string.find(hmi, "Unit status", 1, true) then
		error("the legacy trip screen is still in the HMI")
	end
	if string.find(hmi, "CriticalAlarm", 1, true) == nil then
		error("the critical card is missing")
	end
	if string.find(hmi, "Not available while the unit is offline.", 1, true) == nil then
		error("an offline advisory should say it is unavailable")
	end
	if string.find(hmi, "faceStroke.Transparency", 1, true) == nil then
		error("the full-screen face stroke should hide on the desktop board")
	end
	if
		string.find(hmi, "If it fails: about", 1, true) == nil
		or string.find(hmi, "out for the day", 1, true) == nil
	then
		error("bypass should show the failure cost")
	end
end)

for _, case in cases do
	local ok, err = pcall(case.fn)
	if ok then
		print("PASS", case.name)
	else
		failed = failed + 1
		print("FAIL", case.name, err)
	end
end

if failed > 0 then
	error(string.format("%d test(s) failed", failed))
end
print(string.format("All %d tests passed", #cases))

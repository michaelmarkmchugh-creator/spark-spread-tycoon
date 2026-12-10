--!strict
-- Spark Spread Tycoon tunables.
-- Every gameplay number lives here. Systems read this module and do not hardcode balance.
--
-- Look here first when a day feels too easy, too harsh, or too long:
--   Market.PriceFloorPerMwh, Market.ForecastPricePerMwh
--   Plant.DefaultOfferMW, Plant.FuelPriceDollarsPerMmBtu, Plant.StartupHours
--   Round.DayAheadSeconds, Round.HourSeconds
--   ScenarioList (weights, derate, heat-wave adder)
--   GamePassIds.Live.Supporter (0 disables the cosmetic pass check)

local Strings = require(script.Parent:WaitForChild("Strings"))

local Config = {
	GameName = "Spark Spread Tycoon",
	GameSubtitle = "Every megawatt counts",

	-- Private TEST experience. The banner, TEST_ DataStores, and Test pass/product
	-- tables turn on only when game.PlaceId equals TEST_PLACE_ID.
	-- TEST_UNIVERSE_ID documents that experience. Publish scripts still read the
	-- universe and place from the environment. Do not put a live place or universe id here.
	TEST_PLACE_ID = 130060428867324,
	TEST_UNIVERSE_ID = 10783573649,

	-- Day 4 and later, an empty bid runs softer than the block suggestion.
	-- 0.85 aims each day-part's forecast margin at 85% of the suggestion.
	-- Days 1–3 still receive the full suggestion. Recalibrate this one number.
	AUTO_PLAN_EFFICIENCY = 0.85,

	-- 90 + 24 * 32.5 + 30 = 900 seconds. One round is one market day.
	Round = {
		DayAheadSeconds = 90,
		HourSeconds = 32.5,
		MarketHours = 24,
		SummarySeconds = 30,
	},

	Plant = {
		-- 1x1 combined cycle: one gas turbine, HRSG, one steam turbine.
		NameplateMW = 300,
		GasTurbineNameplateMW = 200,
		SteamTurbineNameplateMW = 100,
		-- Below this, an offer is raised to minimum load. 0 MW is offline and burns no fuel.
		MinimumLoadMW = 120,
		-- How far output can move in one market hour once the unit is online.
		-- Hour 1 of a normal day is already at its offer (the plant was in service).
		-- Ramp binds when the offer changes, when the unit comes back from offline,
		-- and after a restart.
		RampRateMWPerHour = 160,
		-- Shutting down to a 0 MW offer is immediate so a new player is not stuck
		-- ramping through a part-load hour they did not ask for.
		InstantOffline = true,

		-- Net plant heat rate at full load, ISO-style reference (Btu/kWh).
		FullLoadHeatRateBtuPerKwh = 6800,
		-- At minimum load the heat rate is this many times the full-load rate
		-- (before ambient). 1.3 means part-load fuel use is 30% worse per MWh.
		PartLoadHeatRateMultiplier = 1.3,
		AmbientReferenceF = 59,
		-- No capacity derate at or below this temperature.
		AmbientDerateStartF = 85,
		-- Fraction of nameplate lost per degree F above AmbientDerateStartF.
		AmbientCapacityLossPerDegreeF = 0.006,
		-- Fractional heat-rate increase per degree F above AmbientReferenceF.
		AmbientHeatRatePerDegreeF = 0.0025,
		DefaultAmbientF = 72,
		-- Safety rails so a future scenario cannot zero the unit by stacking derates.
		MinimumCapacityFraction = 0.5,
		MaxScenarioDerateFraction = 0.5,
		-- Ambient at or above this tints the yard (heat-wave visual).
		HeatVisualAboveF = 90,

		-- High enough that a cheap hour loses money at full load. Skill is
		-- staying offline overnight, not holding Max through every print.
		FuelPriceDollarsPerMmBtu = 8.1,
		-- Flat dollar cost, split across StartupHours, so the ding is predictable.
		StartupFuelCostDollars = 2500,
		StartupHours = 2,

		-- Suggested day-ahead offers (MW), hour-ending 1..24 (12am through 11pm).
		-- Shaped toward the hours that clear above fuel. Cheap hours stay low.
		DefaultOfferMW = {
			200,
			180,
			180,
			180,
			180,
			200,
			230,
			260,
			280,
			300,
			300,
			300,
			300,
			300,
			300,
			300,
			300,
			280,
			250,
			230,
			210,
			200,
			190,
			180,
		},
		EcoOfferMW = 230,
		OvernightOfflineHours = 6,
		-- "Medium" on the four day-part buttons. Between minimum load and full output.
		BlockMediumMW = 210,
	},

	Market = {
		-- Real-time clears never print below this. It is below full-load fuel
		-- cost, so a cheap hour loses money if the unit stays online.
		PriceFloorPerMwh = 34,
		-- Day-ahead forecast before the small per-day wobble. $/MWh, hours 1..24.
		ForecastPricePerMwh = {
			40,
			38,
			36,
			36,
			38,
			42,
			52,
			60,
			68,
			74,
			80,
			84,
			88,
			92,
			96,
			98,
			90,
			76,
			64,
			56,
			50,
			46,
			42,
			40,
		},
		-- Forecast wobble and real-time noise are fractions (0.08 = ±8%).
		ForecastWobbleFraction = 0.03,
		RealtimeNoiseFraction = 0.08,
		SpikeChancePerHour = 0.05,
		SpikeMinPerMwh = 70,
		SpikeMaxPerMwh = 180,
		-- The block buttons simulate each level and keep the one that makes
		-- money. Off wins a tie. There is no price-band cutoff.
	},

	-- First-time bidding. Each block expands to the same MW every hour in the range.
	-- Off = 0, Low = minimum load, Medium = BlockMediumMW, Max = nameplate.
	DayBlocks = {
		{
			Id = "Overnight",
			Name = "Overnight",
			Hint = "12am–6am",
			FirstHour = 1,
			LastHour = 6,
		},
		{
			Id = "Morning",
			Name = "Morning",
			Hint = "6am–12pm",
			FirstHour = 7,
			LastHour = 12,
		},
		{
			Id = "Afternoon",
			Name = "Afternoon Peak",
			Hint = "12pm–6pm",
			FirstHour = 13,
			LastHour = 18,
		},
		{
			Id = "Evening",
			Name = "Evening",
			Hint = "6pm–12am",
			FirstHour = 19,
			LastHour = 24,
		},
	},

	Scenarios = {
		-- First completed day: exactly one unit event, so the alarm loop shows up
		-- without stacking a trip on a filter. Later days roll this range.
		FirstRoundUnitEvents = 1,
		MinUnitEvents = 1,
		MaxUnitEvents = 2,
		-- Chance the shared heat-wave scenario is queued for the day.
		MarketEventChance = 0.75,
		-- After the teaching day, about one market day in six has no unit alarm.
		QuietShiftChance = 1 / 6,
		MinHoursBetween = 4,
	},

	-- Data-driven events. Add a weekly scenario by appending one entry.
	-- Scope "Unit" hits one player's block. Scope "Market" is shared weather/price.
	-- Effects: CapacityDerateFraction, AmbientTempF, PriceAdderPerMwh, Trip.
	-- Cost is always 0. It is not Robux and it is not a cash button.
	-- The number beside a choice is an in-game estimate from Decisions (below).
	-- DurationHours is ignored when UntilResolved is true.
	ScenarioList = {
		{
			Id = "CloggedFuelGasFilter",
			Name = "Clogged fuel gas filter",
			Scope = "Unit",
			AlarmText = "ALARM: Fuel gas filter differential pressure high. The gas turbine is derated. Swap it and sit offline for an hour, or keep running short.",
			Weight = 3,
			EarliestHour = 3,
			LatestHour = 18,
			UntilResolved = true,
			DurationHours = 0,
			Effects = {
				{ Kind = "CapacityDerateFraction", Amount = 0.18 },
			},
			Responses = {
				{
					Id = "SwapFilterNow",
					Label = "Swap filter now",
					Cost = 0,
					Choice = "SwapFilterNow",
					Detail = "Offline about 1 hour, then full output.",
				},
				{
					Id = "RunDerated",
					Label = "Run derated",
					Cost = 0,
					Choice = "RunDerated",
					Detail = "Less MW and a worse heat rate. A trip follows if you wait.",
				},
			},
		},
		{
			Id = "HeatWave",
			Name = "Heat wave",
			Scope = "Market",
			AlarmText = "ALARM: Heat wave. Inlet air is hot and the real-time price is up. Fog the inlet, or ride the derate.",
			Weight = 2,
			EarliestHour = 6,
			LatestHour = 16,
			UntilResolved = false,
			DurationHours = 4,
			Effects = {
				{ Kind = "AmbientTempF", Amount = 102 },
				{ Kind = "PriceAdderPerMwh", Amount = 95 },
			},
			Responses = {
				{
					Id = "InletFogging",
					Label = "Inlet fogging",
					Cost = 0,
					Choice = "InletFogging",
					Detail = "Recovers some MW. Water and O&M come out of the day.",
				},
				{
					Id = "RideItOut",
					Label = "Ride it out",
					Cost = 0,
					Choice = "RideItOut",
					Detail = "Lower MW while the price is high. No extra O&M.",
				},
			},
		},
		{
			Id = "UnitTrip",
			Name = "Unit trip",
			Scope = "Unit",
			AlarmText = "ALARM: Unit trip. Output is 0 MW. Restart it, check the cause, or bypass the trip.",
			Weight = 2,
			EarliestHour = 8,
			LatestHour = 16,
			UntilResolved = true,
			DurationHours = 0,
			Effects = {
				{ Kind = "Trip", Amount = 1 },
			},
			Responses = {
				{
					Id = "HotRestart",
					Label = "Hot restart",
					Cost = 0,
					Choice = "HotRestart",
					Detail = "Startup clock and startup fuel. Repeat trip if the cause wasn't checked.",
				},
				{
					Id = "InvestigateFirst",
					Label = "Investigate first",
					Cost = 0,
					Choice = "InvestigateFirst",
					Detail = "Longer outage, then a clean start. No repeat trip.",
				},
				{
					Id = "BypassTrip",
					Label = "Bypass trip in DCS",
					Cost = 0,
					Choice = "BypassTrip",
					Badge = "HIGH RISK",
					Detail = "Protection trips exist for a reason.",
				},
			},
		},
		{
			Id = "HrsgDrumLevel",
			Name = "High HRSG drum level",
			Scope = "Unit",
			AlarmText = "ALARM: HRSG drum level is high. Water carryover can damage the steam turbine.",
			Weight = 2,
			EarliestHour = 4,
			LatestHour = 18,
			UntilResolved = false,
			DurationHours = 3,
			Effects = {
				{ Kind = "CapacityDerateFraction", Amount = 0.12 },
			},
			Responses = {
				{
					Id = "BlowDown",
					Label = "Blow down now",
					Cost = 0,
					Choice = "SecureOffline",
					Detail = "Offline about 1 hour, then the level is back in range.",
				},
				{
					Id = "DerateDrum",
					Label = "Derate the unit",
					Cost = 0,
					Choice = "HoldDerate",
					Detail = "Less MW until the level comes down. No trip.",
				},
				{
					Id = "HoldDrum",
					Label = "Hold full load",
					Cost = 0,
					Choice = "RideAlarm",
					Detail = "More MW now. A high level can trip the unit.",
				},
			},
		},
		{
			Id = "LubeOilTemp",
			Name = "Lube oil temperature high",
			Scope = "Unit",
			AlarmText = "ALARM: Lube oil temperature is high. The bearings need cooler oil.",
			Weight = 2,
			EarliestHour = 5,
			LatestHour = 20,
			UntilResolved = false,
			DurationHours = 3,
			Effects = {
				{ Kind = "CapacityDerateFraction", Amount = 0.1 },
			},
			Responses = {
				{
					Id = "CoolOil",
					Label = "Cool the oil offline",
					Cost = 0,
					Choice = "SecureOffline",
					Detail = "Offline about 1 hour while the oil cools.",
				},
				{
					Id = "ReduceForOil",
					Label = "Reduce load",
					Cost = 0,
					Choice = "HoldDerate",
					Detail = "Less MW and less heat into the oil.",
				},
				{
					Id = "HoldOil",
					Label = "Hold load",
					Cost = 0,
					Choice = "RideAlarm",
					Detail = "The temperature can keep climbing into a trip.",
				},
			},
		},
		{
			Id = "FuelGasPressure",
			Name = "Fuel gas pressure low",
			Scope = "Unit",
			AlarmText = "ALARM: Fuel gas pressure is low. The gas turbine cannot make full output on this supply.",
			Weight = 2,
			EarliestHour = 2,
			LatestHour = 20,
			UntilResolved = false,
			DurationHours = 3,
			Effects = {
				{ Kind = "CapacityDerateFraction", Amount = 0.2 },
			},
			Responses = {
				{
					Id = "MatchSupply",
					Label = "Match the gas supply",
					Cost = 0,
					Choice = "HoldDerate",
					Detail = "Less MW until the pressure recovers.",
				},
				{
					Id = "OfflinePressure",
					Label = "Take it offline",
					Cost = 0,
					Choice = "SecureOffline",
					Detail = "Offline about 1 hour. No flameout.",
				},
				{
					Id = "HoldPressure",
					Label = "Hold the bid",
					Cost = 0,
					Choice = "RideAlarm",
					Detail = "The flame can go out. That is a trip.",
				},
			},
		},
		{
			Id = "InletFilterDp",
			Name = "Inlet filter differential high",
			Scope = "Unit",
			AlarmText = "ALARM: Inlet filter differential pressure is high. The compressor is short of air.",
			Weight = 2,
			EarliestHour = 3,
			LatestHour = 18,
			UntilResolved = false,
			DurationHours = 3,
			Effects = {
				{ Kind = "CapacityDerateFraction", Amount = 0.15 },
			},
			Responses = {
				{
					Id = "SwapInlet",
					Label = "Swap the inlet filter",
					Cost = 0,
					Choice = "SecureOffline",
					Detail = "Offline about 1 hour, then full air.",
				},
				{
					Id = "DerateInlet",
					Label = "Run derated",
					Cost = 0,
					Choice = "HoldDerate",
					Detail = "Less MW until the filter is changed.",
				},
				{
					Id = "DelayInlet",
					Label = "Delay the swap",
					Cost = 0,
					Choice = "RideAlarm",
					Detail = "The differential can trip the unit.",
				},
			},
		},
	},

	-- In-game consequences for the choices on each alarm. Cost on the response
	-- stays 0 (no Robux, no paid button). These numbers drive the estimate and the plant.
	Decisions = {
		-- Swap the fuel-gas filter: GT at 0 MW for this many market hours, then the derate is gone.
		FilterSwapOfflineHours = 1,
		-- Running with the clog: extra heat-rate multiplier on top of the scenario derate.
		FilterDerateHeatRateMultiplier = 1.08,
		-- Still derated this many hours after the choice, then the unit trips. Deterministic.
		FilterTripAfterHours = 4,
		-- Evap cooler / inlet fogging. Flat in-game water and O&M, not Robux.
		FoggingCostDollars = 4500,
		-- A 102F inlet is pulled down toward this. Capacity and heat rate use it.
		FoggingEffectiveAmbientF = 90,
		-- Careful restart. Longer than Plant.StartupHours, smaller fuel bill, no repeat trip.
		InvestigateHours = 4,
		InvestigateFuelCostDollars = 900,
		-- Hot restart can trip again for this many hours when the deterministic roll hits.
		RepeatTripHours = 1,
		-- Repeat when (startedHour * 17 + daySeed) % modulus == 0. About one trip in four.
		RepeatTripModulus = 4,
		-- Bypass the trip in the DCS. The unit comes back immediately. This often was a real trip.
		-- 60% of the time the protection was right: a repair of about $650k, the rest of the day
		-- offline, and a late start the next day. That expected value stays worse than a hot restart.
		BypassDamagePercent = 60,
		BypassRepairDollars = 650000,
		BypassNextDayLateHours = 6,
		-- Shared by the drum, lube-oil, fuel-pressure, and inlet-filter alarms.
		-- Secure is one hour offline. Holding the derate is cheaper. Riding it trips.
		AlarmSecureOfflineHours = 1,
		AlarmHoldHours = 3,
		AlarmRideHours = 2,
		AlarmDerateFraction = 0.15,
	},

	-- Sanity rails for modifiers. A future battery or fuel blend cannot pay more
	-- than the energy it covers, and cannot multiply the plant past these caps
	-- without an intentional config edit.
	ModifierCaps = {
		MaxTripRevenueCushionFraction = 1,
		MinCapacityMultiplier = 0,
		MaxCapacityMultiplier = 2,
		MinHeatRateMultiplier = 0.5,
		MaxHeatRateMultiplier = 1.5,
		MinFuelPriceMultiplier = 0.25,
		MaxFuelPriceMultiplier = 4,
	},

	-- Plugged in later. Enabled must stay false until that system exists.
	-- Nothing here may charge Robux to restart or to clear an alarm.
	FutureModifiers = {
		BatteryBackup = {
			Enabled = false,
			-- Fraction of (offered MW × price) credited while tripped or starting.
			TripRevenueCushionFraction = 0.5,
		},
		PremiumFuelBlend = {
			Enabled = false,
			HeatRateMultiplier = 0.97,
			FuelPriceMultiplier = 1.1,
		},
	},

	DataStores = {
		PlayerProfile = "SST_PlayerProfile_v1",
		Leaderboard = "SST_BestDayProfit_v1",
		Lifetime = "SST_LifetimeEarnings_v1",
		DailyPrefix = "SST_DailyProfit_v1_",
	},

	-- 0 skips MarketplaceService entirely. Paste a real pass id only after the
	-- pass exists on that experience. Ownership shows a badge and a nameplate.
	-- It must not change MW, price, fuel, or profit.
	-- Test stays 0 so a test place never prompts for a live pass.
	GamePassIds = {
		Live = {
			Supporter = 0,
		} :: { [string]: number },
		Test = {
			Supporter = 0,
			-- Cosmetic placeholders. 0 means not for sale. Do not copy these names
			-- into Live until the TEST experience has its own passes.
			MugPlain = 0,
			MugPlant = 0,
			SlippersPlaid = 0,
			SlippersSolid = 0,
			ConsoleNight = 0,
			ConsolePaper = 0,
			NameplateBrass = 0,
			NameplateSteel = 0,
		} :: { [string]: number },
	},

	-- Developer products are not sold. Test stays empty so a test place cannot
	-- resolve a live product id.
	ProductIds = {
		Live = {} :: { [string]: number },
		Test = {} :: { [string]: number },
	},

	Debug = {
		-- Chat commands and the HMI force buttons work in Studio either way.
		-- Leave this false for the public build.
		AllowOutsideStudio = false,
		-- Server command bar:
		-- game:GetService("ServerScriptService"):SetAttribute("ForceScenario", "UnitTrip")
		ForceAttribute = "ForceScenario",
	},

	Ui = {
		EarlyAccessLabel = "EARLY ACCESS",
		MascotCalm = "😎  Shift lead: calm",
		MascotAlert = "😰  Shift lead: check alarms",
		SupporterLabel = "SUPPORTER",
		OfferNudgeMW = 1,
		OfferStepMW = 10,
	},

	Tutorial = Strings.HowToPlay,

	-- Extra How to play lines. The three Tutorial sentences above stay exact.
	PlayerGuide = Strings.PlayerGuide,
}

-- True only in the published TEST experience. Studio's PlaceId is 0, so it is not this.
function Config.isTestPlace(): boolean
	local ok, placeId = pcall(function()
		return game.PlaceId
	end)
	if not ok or type(placeId) ~= "number" then
		return false
	end
	return placeId ~= 0 and placeId == Config.TEST_PLACE_ID
end

-- The banner is the one Studio exception. Live servers are not Studio and not the test place.
function Config.showTestBanner(): boolean
	if Config.isTestPlace() then
		return true
	end
	local ok, studio = pcall(function()
		return game:GetService("RunService"):IsStudio()
	end)
	return ok and studio == true
end

local function catalogId(testBucket: { [string]: number }, liveBucket: { [string]: number }, name: string): number
	local bucket = if Config.isTestPlace() then testBucket else liveBucket
	local id = bucket[name]
	if type(id) ~= "number" or id <= 0 then
		return 0
	end
	return id
end

function Config.gamePassId(name: string): number
	return catalogId(Config.GamePassIds.Test, Config.GamePassIds.Live, name)
end

-- The thanks badge can be prompted only in the published TEST place, and only
-- after that place has its own pass id. Live ids are never prompted from here.
function Config.canPromptSupporter(): boolean
	if not Config.isTestPlace() then
		return false
	end
	return Config.gamePassId("Supporter") > 0
end

function Config.productId(name: string): number
	return catalogId(Config.ProductIds.Test, Config.ProductIds.Live, name)
end

function Config.dataStoreName(which: string): string
	local base = ""
	if which == "PlayerProfile" then
		base = Config.DataStores.PlayerProfile
	elseif which == "Leaderboard" then
		base = Config.DataStores.Leaderboard
	elseif which == "Lifetime" then
		base = Config.DataStores.Lifetime
	elseif which == "DailyPrefix" then
		base = Config.DataStores.DailyPrefix
	else
		error("Unknown DataStore " .. which)
	end
	if Config.isTestPlace() then
		return "TEST_" .. base
	end
	return base
end

return Config

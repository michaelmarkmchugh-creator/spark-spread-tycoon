--!strict
-- Server-authoritative market day.
-- Day-ahead: players edit 24 hourly MW offers.
-- Real-time: each hour clears a shared price and dispatches each plant.
-- Summary: personal best and the leaderboard update, then the next day starts.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local function loadModule(parent: Instance, name: string): any
	local child = parent:WaitForChild(name)
	if not child:IsA("ModuleScript") then
		error("[Spark Spread] Missing module " .. name)
	end
	return require(child)
end

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BidPlan = loadModule(Shared, "BidPlan")
local Career = loadModule(Shared, "Career")
local Config = loadModule(Shared, "Config")
local ProfileRecord = loadModule(Shared, "ProfileRecord")
local DayType = loadModule(Shared, "DayType")
local Decisions = loadModule(Shared, "Decisions")
local DebugCommands = loadModule(Shared, "DebugCommands")
local FirstHint = loadModule(Shared, "FirstHint")
local HmiSnapshot = loadModule(Shared, "HmiSnapshot")
local Format = loadModule(Shared, "Format")
local OfferWindow = loadModule(Shared, "OfferWindow")
local RemoteGuard = loadModule(Shared, "RemoteGuard")
local StatusKind = loadModule(Shared, "StatusKind")
local TickerBoard = loadModule(Shared, "TickerBoard")
local Tutorial = loadModule(Shared, "Tutorial")
local MarketModel = loadModule(Shared, "MarketModel")
local Modifiers = loadModule(Shared, "Modifiers")
local Net = loadModule(Shared, "Net")
local PlantModel = loadModule(Shared, "PlantModel")
local Progression = loadModule(Shared, "Progression")
local Rng = loadModule(Shared, "Rng")
local Scenarios = loadModule(Shared, "Scenarios")

local Leaderboard = loadModule(script.Parent, "Leaderboard")
local Persistence = loadModule(script.Parent, "Persistence")
local Supporter = loadModule(script.Parent, "Supporter")
local World = loadModule(script.Parent, "World")

local RoundService = {}

local HOURS = Config.Round.MarketHours
local LOOP_TOKEN = "SparkRoundToken"

type Run = {
	schedule: { number },
	previousMW: number,
	outputMW: number,
	gtMW: number,
	stMW: number,
	heatRate: number,
	tripped: boolean,
	startupHoursRemaining: number,
	profit: number,
	revenueTotal: number,
	fuelTotal: number,
	lastRevenue: number,
	lastFuel: number,
	lastProfit: number,
	scenarios: { any },
	queued: { any },
	marketAck: { [string]: boolean },
	notice: string,
	noticeUntil: number,
	bestProfit: number?,
	tutorialSeen: boolean,
	roundsCompleted: number,
	profileReady: boolean,
	fullDay: boolean,
	summaryNote: string,
	displayName: string,
	filterChoice: string,
	filterOfflineLeft: number,
	filterTripHour: number,
	choices: { [string]: string },
	secureOfflineLeft: number,
	rideTripHour: number,
	rideAlarmId: string,
	heatChoice: string,
	tripChoice: string,
	startupFuelPerHour: number,
	repeatAfterStartup: boolean,
	repeatOfflineLeft: number,
	decisionLines: { string },
	bypassPending: boolean,
	bypassRollHour: number,
	bypassMood: string,
	forcedOutage: boolean,
	lateStartHours: number,
	lateStartHoursNext: number,
	eveningMwh: number,
	captureSum: number,
	captureHours: number,
	hadTrip: boolean,
	investigated: boolean,
	swappedFilter: boolean,
	rodeDerate: boolean,
	hotRestart: boolean,
	onlineDuringSpike: boolean,
	quietShift: boolean,
	forecastTease: string,
	xp: number,
	lifetimeEarnings: number,
	daysPlayed: number,
	bestCaptureRate: number,
	tripsAvoided: number,
	achievements: { string },
	dayGrade: string,
	dayTip: string,
	dayPerfect: number,
	dayXp: number,
	rankedUp: boolean,
	rankName: string,
	teaseText: string,
	hintsSeen: { string },
	spoolIssued: boolean,
	planSubmitted: boolean,
	autoNotice: string,
	autoPlanDay: number,
	autoPlanGap: number,
}

type Env = {
	ambientF: number,
	derate: number,
	trip: boolean,
}

local phase = "Boot"
local dayKind = DayType.get("ordinary")
local hourIndex = 0
local roundId = 0
local seed = 1
local forecast: { number } = {}
local actual: { number } = {}
local marketActives: { any } = {}
local queuedMarket: { any } = {}
local marketRng = Rng.new(1)
local phaseDeadline = 0
local phaseStart = 0
local phaseLength = 0
local timeScale = 1
local skipFlag = false
local currentPrice = 0
local currentSpiked = false
local runs: { [Player]: Run } = {}
-- Same server, same market day. A rejoin keeps the live offers instead of a fresh plan.
local rejoin: { [number]: { roundId: number, run: Run } } = {}
local remoteBudget: { [Player]: { t: number, n: number } } = {}

local stateEvent: RemoteEvent
local setScheduleEvent: RemoteEvent
local responseEvent: RemoteEvent
local dismissEvent: RemoteEvent
local debugEvent: RemoteEvent

local function debugAllowed(): boolean
	return Config.Debug.AllowOutsideStudio == true or RunService:IsStudio() or Config.isTestPlace()
end

local function finite(value: number): number
	if typeof(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return 0
	end
	return value
end

local function startingSchedule(): { number }
	local prices = if #forecast >= HOURS then forecast else Config.Market.ForecastPricePerMwh
	return BidPlan.suggestedSchedule(prices, dayKind)
end

local function blankRun(player: Player, fullDay: boolean): Run
	return {
		schedule = startingSchedule(),
		previousMW = 0,
		outputMW = 0,
		gtMW = 0,
		stMW = 0,
		heatRate = 0,
		tripped = false,
		startupHoursRemaining = 0,
		profit = 0,
		revenueTotal = 0,
		fuelTotal = 0,
		lastRevenue = 0,
		lastFuel = 0,
		lastProfit = 0,
		scenarios = {},
		queued = {},
		marketAck = {},
		notice = "",
		noticeUntil = 0,
		bestProfit = nil,
		tutorialSeen = false,
		roundsCompleted = 0,
		profileReady = false,
		fullDay = fullDay,
		summaryNote = "",
		displayName = player.DisplayName,
		filterChoice = "",
		filterOfflineLeft = 0,
		filterTripHour = 0,
		choices = {},
		secureOfflineLeft = 0,
		rideTripHour = 0,
		rideAlarmId = "",
		heatChoice = "",
		tripChoice = "",
		startupFuelPerHour = -1,
		repeatAfterStartup = false,
		repeatOfflineLeft = 0,
		decisionLines = {},
		bypassPending = false,
		bypassRollHour = 1,
		bypassMood = "",
		forcedOutage = false,
		lateStartHours = 0,
		lateStartHoursNext = 0,
		eveningMwh = 0,
		outputByHour = table.create(HOURS, -1),
		profitByHour = table.create(HOURS, -1),
		captureSum = 0,
		captureHours = 0,
		hadTrip = false,
		investigated = false,
		swappedFilter = false,
		rodeDerate = false,
		hotRestart = false,
		onlineDuringSpike = false,
		quietShift = false,
		forecastTease = "",
		hintsSeen = {},
		xp = 0,
		lifetimeEarnings = 0,
		daysPlayed = 0,
		bestCaptureRate = 0,
		tripsAvoided = 0,
		achievements = {},
		dayGrade = "",
		dayTip = "",
		dayPerfect = 0,
		dayXp = 0,
		rankedUp = false,
		rankName = "Trainee Operator",
		teaseText = "",
		spoolIssued = false,
		planSubmitted = false,
		autoNotice = "",
		autoPlanDay = 0,
		autoPlanGap = 0,
	}
end

local function mixSeed(userId: number, roundsCompleted: number): number
	local mixed = math.abs(math.floor(seed * 131 + userId + roundsCompleted * 17)) % 2147483646
	if mixed < 1 then
		mixed = 1
	end
	return mixed
end

local function unitEventCount(roundsCompleted: number, rng: any): number
	if Career.wantsQuietShift(roundsCompleted, rng()) then
		return 0
	end
	if roundsCompleted <= 0 then
		return Config.Scenarios.FirstRoundUnitEvents
	end
	local minCount = Config.Scenarios.MinUnitEvents
	local maxCount = math.max(minCount, Config.Scenarios.MaxUnitEvents)
	local span = maxCount - minCount + 1
	return minCount + math.floor(rng() * span)
end

local function planUnit(player: Player, run: Run)
	local rng = Rng.new(mixSeed(player.UserId, run.roundsCompleted))
	local count = unitEventCount(run.roundsCompleted, rng)
	local minHour = if phase == "RealTime" then hourIndex + 1 else 1
	run.queued = Scenarios.plan(rng, "Unit", count, minHour)
	-- Teaching day: one gentle filter alarm if the roll did not already queue one.
	if run.roundsCompleted <= 0 and Tutorial.shouldShow(run.tutorialSeen) then
		local hasFilter = false
		for _, queued in run.queued do
			if queued.id == "CloggedFuelGasFilter" then
				hasFilter = true
			end
		end
		if not hasFilter then
			local hour = 8
			if #run.queued > 0 and typeof(run.queued[1].hour) == "number" then
				hour = run.queued[1].hour
			end
			if #run.queued == 0 then
				table.insert(run.queued, { id = "CloggedFuelGasFilter", hour = hour })
			else
				run.queued[1] = { id = "CloggedFuelGasFilter", hour = hour }
			end
		end
	end
	run.quietShift = #run.queued == 0 and #queuedMarket == 0
end

local function setNotice(run: Run, text: string)
	run.notice = text
	run.noticeUntil = os.clock() + 6
end

local function activate(list: { any }, id: string, hour: number)
	for _, active in list do
		if active.id == id and not active.resolved then
			return
		end
	end
	local def = Scenarios.get(id)
	if def == nil then
		return
	end
	local endsHour: number? = nil
	if not def.untilResolved and def.durationHours > 0 then
		endsHour = hour + def.durationHours - 1
	end
	table.insert(list, {
		id = id,
		startedHour = hour,
		endsHour = endsHour,
		resolved = false,
		acknowledged = false,
		recovering = false,
	})
	if def.scope == "Market" then
		for _, run in runs do
			run.marketAck[id] = nil
		end
	end
	print(string.format("[Spark Spread] Event live: %s", def.name))
end

local function activateDue(list: { any }, queue: { any }, hour: number)
	local remain = {}
	for _, queued in queue do
		if queued.hour == hour then
			activate(list, queued.id, hour)
		elseif queued.hour > hour then
			table.insert(remain, queued)
		end
	end
	table.clear(queue)
	for _, queued in remain do
		table.insert(queue, queued)
	end
end

local function expire(list: { any }, hour: number)
	for _, active in list do
		if active.endsHour ~= nil and hour > active.endsHour then
			active.resolved = true
		end
	end
end

local function environmentFor(run: Run): Env
	local marketFx = Scenarios.combine(marketActives)
	local unitFx = Scenarios.combine(run.scenarios)
	local ambient = Config.Plant.DefaultAmbientF
	if marketFx.ambientF then
		ambient = math.max(ambient, marketFx.ambientF)
	end
	if unitFx.ambientF then
		ambient = math.max(ambient, unitFx.ambientF)
	end
	return {
		ambientF = ambient,
		derate = unitFx.derate + marketFx.derate,
		trip = unitFx.trip or marketFx.trip,
	}
end

local function scenarioTrips(def: any): boolean
	for _, effect in def.effects do
		if effect.kind == "Trip" and effect.amount > 0 then
			return true
		end
	end
	return false
end

local function findActive(list: { any }, id: string): any
	for _, active in list do
		if active.id == id and not active.resolved then
			return active
		end
	end
	return nil
end

local function modifiersFor(): any
	-- No gameplay entitlements. Supporter is cosmetic and is not read here.
	-- BatteryBackup / PremiumFuelBlend can be added to this list later.
	-- Never add a paid restart or a paid repair.
	local mods = Modifiers.fromEntitlements({})
	if dayKind.fuelMultiplier ~= 1 then
		mods.fuelPriceMultiplier = mods.fuelPriceMultiplier * dayKind.fuelMultiplier
	end
	return mods
end

local function resolveNamed(list: { any }, id: string)
	for _, active in list do
		if active.id == id and not active.resolved then
			active.resolved = true
		end
	end
end

local function persistLateStart(run: Run)
	for _, player in Players:GetPlayers() do
		if runs[player] == run and player.Parent == Players then
			local snapshot = {
				bestProfit = run.bestProfit,
				tutorialSeen = run.tutorialSeen,
				roundsCompleted = run.roundsCompleted,
				displayName = player.DisplayName,
				lateStartHours = run.lateStartHoursNext,
				xp = run.xp,
				lifetimeEarnings = run.lifetimeEarnings,
				daysPlayed = run.daysPlayed,
				bestCaptureRate = run.bestCaptureRate,
				tripsAvoided = run.tripsAvoided,
				achievements = run.achievements,
				forecastTease = run.forecastTease,
			}
			task.spawn(function()
				Persistence.save(player.UserId, snapshot)
			end)
			return
		end
	end
end

local function resolveBypass(run: Run)
	if not run.bypassPending then
		return
	end
	run.bypassPending = false
	if Decisions.bypassDamaged(run.bypassRollHour, seed) then
		run.bypassMood = "bad"
		run.forcedOutage = true
		run.outputMW = 0
		run.gtMW = 0
		run.stMW = 0
		run.previousMW = 0
		run.profit = finite(run.profit - Config.Decisions.BypassRepairDollars)
		run.lateStartHoursNext = Config.Decisions.BypassNextDayLateHours
		persistLateStart(run)
		table.insert(
			run.decisionLines,
			string.format("Bypassing the trip cost you %s.", Format.money(Config.Decisions.BypassRepairDollars))
		)
		setNotice(run, "The protection was real. Equipment damage, and the unit is down for the day.")
	else
		run.bypassMood = "lucky"
		table.insert(run.decisionLines, "Got away with it this time.")
		setNotice(run, "Got away with it this time.")
	end
end

local function stepPlayer(run: Run, hour: number, price: number)
	resolveBypass(run)
	activateDue(run.scenarios, run.queued, hour)
	expire(run.scenarios, hour)
	if run.rideTripHour > 0 and hour >= run.rideTripHour then
		local alarmId = run.rideAlarmId
		run.rideTripHour = 0
		run.rideAlarmId = ""
		if alarmId ~= "" then
			resolveNamed(run.scenarios, alarmId)
		end
		if findActive(run.scenarios, "UnitTrip") == nil then
			activate(run.scenarios, "UnitTrip", hour)
		end
		table.insert(run.decisionLines, "The alarm was left in. The unit tripped.")
	end
	if run.filterChoice == "RunDerated" and run.filterTripHour > 0 and hour >= run.filterTripHour then
		resolveNamed(run.scenarios, "CloggedFuelGasFilter")
		run.filterChoice = "Tripped"
		run.filterTripHour = 0
		if findActive(run.scenarios, "UnitTrip") == nil then
			activate(run.scenarios, "UnitTrip", hour)
		end
		table.insert(run.decisionLines, "Filter: still clogged, so the unit tripped.")
	end
	if run.startupHoursRemaining <= 0 then
		local wasRecovering = false
		for _, active in run.scenarios do
			if active.recovering then
				active.recovering = false
				active.resolved = true
				wasRecovering = true
			end
		end
		if wasRecovering and run.repeatAfterStartup then
			run.repeatAfterStartup = false
			run.repeatOfflineLeft = Config.Decisions.RepeatTripHours
			table.insert(run.decisionLines, "Trip: repeat trip. The cause was not checked.")
		end
	end
	local env = environmentFor(run)
	local scheduled = run.schedule[hour]
	if typeof(scheduled) ~= "number" then
		scheduled = 0
		run.schedule[hour] = 0
	end
	if run.filterOfflineLeft > 0 or run.secureOfflineLeft > 0 then
		scheduled = 0
	end
	if run.forcedOutage or (run.lateStartHours > 0 and hour <= run.lateStartHours) then
		scheduled = 0
		run.previousMW = 0
	end
	local mods = modifiersFor()
	if run.filterChoice == "RunDerated" then
		mods.heatRateMultiplier = mods.heatRateMultiplier * Config.Decisions.FilterDerateHeatRateMultiplier
	end
	local ambient = env.ambientF
	if run.heatChoice == "InletFogging" then
		ambient = math.min(ambient, Config.Decisions.FoggingEffectiveAmbientF)
	end
	local tripped = env.trip or run.repeatOfflineLeft > 0
	local armed = PlantModel.armColdStart({
		scheduledMW = scheduled,
		previousMW = run.previousMW,
		startupHoursRemaining = run.startupHoursRemaining,
		spoolIssued = run.spoolIssued,
		blocked = tripped or run.filterOfflineLeft > 0 or run.secureOfflineLeft > 0 or run.forcedOutage,
	})
	run.startupHoursRemaining = armed.startupHoursRemaining
	run.spoolIssued = armed.spoolIssued
	local startupFuel = if run.startupFuelPerHour >= 0 then run.startupFuelPerHour else nil
	local result = PlantModel.simulateHour({
		previousMW = run.previousMW,
		scheduledMW = scheduled,
		tripped = tripped,
		startupHoursRemaining = run.startupHoursRemaining,
		ambientF = ambient,
		capacityDerateFraction = env.derate,
		pricePerMwh = price,
		holdSetpoint = run.startupHoursRemaining <= 0
			and run.previousMW <= 0
			and scheduled > 0
			and run.spoolIssued
			and not tripped
			and run.filterOfflineLeft <= 0,
		modifiers = mods,
		startupFuelPerHour = startupFuel,
	})
	if run.filterOfflineLeft > 0 then
		run.filterOfflineLeft = run.filterOfflineLeft - 1
	end
	if run.secureOfflineLeft > 0 then
		run.secureOfflineLeft = run.secureOfflineLeft - 1
	end
	if run.repeatOfflineLeft > 0 then
		run.repeatOfflineLeft = run.repeatOfflineLeft - 1
	end
	if run.startupHoursRemaining > 0 and result.startupHoursRemaining <= 0 then
		run.startupFuelPerHour = -1
	end
	run.previousMW = result.outputMW
	run.outputMW = result.outputMW
	run.gtMW = result.gtMW
	run.stMW = result.stMW
	run.heatRate = result.heatRateBtuPerKwh
	run.tripped = result.tripped
	run.startupHoursRemaining = result.startupHoursRemaining
	if result.outputMW > 0 then
		run.spoolIssued = false
	end
	run.profit = finite(run.profit + result.profit)
	run.revenueTotal = finite(run.revenueTotal + result.revenue)
	run.fuelTotal = finite(run.fuelTotal + result.fuelCost)
	run.lastRevenue = result.revenue
	run.lastFuel = result.fuelCost
	run.lastProfit = result.profit
	if hour >= 19 then
		run.eveningMwh = run.eveningMwh + result.outputMW
	end
	run.outputByHour[hour] = result.outputMW
	run.profitByHour[hour] = run.profit
	if scheduled > 0 then
		run.captureSum = run.captureSum + math.min(result.outputMW, scheduled) / scheduled
		run.captureHours = run.captureHours + 1
	end
	if result.tripped or tripped then
		run.hadTrip = true
	end
	if currentSpiked and result.outputMW > 0 then
		run.onlineDuringSpike = true
	end
end

local function statusFor(run: Run, env: Env): string
	if run.forcedOutage then
		return "Equipment damage from the bypassed trip. The unit is offline for the rest of the day."
	end
	if run.lateStartHours > 0 and hourIndex >= 1 and hourIndex <= run.lateStartHours then
		return "Late start. The bypassed trip is still in the shop, so these hours stay at 0 MW."
	end
	if run.bypassPending then
		return "Back on the line. The trip is bypassed in the DCS."
	end
	if run.filterOfflineLeft > 0 then
		return "Swapping the fuel filter. Gas turbine is offline for this hour, then it can return to full output."
	end
	if run.repeatOfflineLeft > 0 then
		return "Repeat trip. The hot restart did not check the cause. Output is 0 for this hour."
	end
	if run.startupHoursRemaining > 0 then
		local kind = if run.tripChoice == "InvestigateFirst" then "Checking the trip" else "Hot restart"
		return string.format("%s — %d market hour(s) at 0 MW. No Robux.", kind, run.startupHoursRemaining)
	end
	if env.trip or run.tripped then
		return "Tripped — output is 0. Hot restart is faster. Investigating takes longer and avoids a repeat trip."
	end
	for _, active in run.scenarios do
		if active.recovering then
			return "Startup finished. The unit ramps toward your offer on the next hour."
		end
	end
	if env.derate > 0.01 then
		return "Derated. Use the alarm banner to clear it. There is no repair fee."
	end
	if env.ambientF >= Config.Plant.HeatVisualAboveF then
		return string.format(
			"Heat wave — %d°F inlet air. Capacity is down and the clearing price is up.",
			math.floor(env.ambientF + 0.5)
		)
	end
	if not run.fullDay and (phase == "RealTime" or phase == "Summary") then
		return "You joined mid-day. This round will not post. Stay for the next day-ahead."
	end
	if phase == "DayAhead" or phase == "Boot" then
		return "Day-ahead window. The suggested offers already clear fuel cost."
	end
	if phase == "Summary" then
		if run.summaryNote ~= "" then
			return run.summaryNote
		end
		return "Market day complete."
	end
	if run.outputMW <= 0 then
		return "Unit is offline. Offer MW on a future hour to bring it back. Offline burns no fuel."
	end
	return string.format(
		"Online at %d MW. This hour pays the real-time price minus fuel.",
		math.floor(run.outputMW + 0.5)
	)
end

local function choiceImpact(run: Run, choice: string, startedHour: number, endsHour: number?): number
	local index = math.clamp(if hourIndex < 1 then 1 else hourIndex, 1, HOURS)
	local price = if hourIndex >= 1 then currentPrice else (forecast[index] or Config.Market.PriceFloorPerMwh)
	local offered = run.schedule[index] or 0
	local left = Config.Decisions.FilterTripAfterHours
	if endsHour ~= nil then
		left = math.max(1, endsHour - math.max(hourIndex, startedHour) + 1)
	end
	return Decisions.impact(choice, price, offered, left, startedHour, seed)
end

local function alreadyChose(run: Run, scenarioId: string): boolean
	if scenarioId == "CloggedFuelGasFilter" then
		return run.filterChoice ~= ""
	end
	if scenarioId == "HeatWave" then
		return run.heatChoice ~= ""
	end
	if scenarioId == "UnitTrip" then
		return run.tripChoice ~= ""
	end
	return false
end

local function collectAlarms(run: Run)
	local list = {}
	local function push(active: any)
		-- A choice closes the banner. Later hours must not put it back.
		if active.resolved or active.recovering or alreadyChose(run, active.id) then
			return
		end
		local def = Scenarios.get(active.id)
		if def == nil then
			return
		end
		local responses = {}
		for _, response in def.responses do
			if response.startsStartup and run.startupHoursRemaining > 0 then
				continue
			end
			if response.choice == "" and response.acknowledgeOnly then
				continue
			end
			local impact = if response.choice ~= "" and response.badge == ""
				then choiceImpact(run, response.choice, active.startedHour, active.endsHour)
				else 0
			local note = ""
			if response.choice == "BypassTrip" then
				local index = math.clamp(if hourIndex < 1 then 1 else hourIndex, 1, HOURS)
				local price = if hourIndex >= 1
					then currentPrice
					else (forecast[index] or Config.Market.PriceFloorPerMwh)
				local offered = run.schedule[index] or 0
				local hoursLeft = math.max(1, HOURS - index + 1)
				impact = Decisions.bypassFailureCost(price, offered, hoursLeft)
				note = string.format("If it fails: about %s, out for the day", Format.impact(impact))
			end
			table.insert(responses, {
				id = response.id,
				label = response.label,
				cost = response.cost,
				detail = response.detail,
				badge = response.badge,
				impact = impact,
				note = note,
			})
		end
		if #responses == 0 then
			return
		end
		table.insert(list, {
			id = active.id,
			name = def.name,
			text = def.alarmText,
			responses = responses,
			urgent = active.id == "UnitTrip",
		})
	end
	for _, active in marketActives do
		push(active)
	end
	for _, active in run.scenarios do
		push(active)
	end
	table.sort(list, function(a, b)
		local rank = function(id: string): number
			return if id == "UnitTrip" then 0 else 1
		end
		return rank(a.id) < rank(b.id)
	end)
	return list
end

local function roundSecondsLeft(): number
	local function scaled(seconds: number): number
		return seconds / math.max(timeScale, 1)
	end
	local left = math.max(0, phaseDeadline - os.clock())
	if phase == "DayAhead" or phase == "Boot" then
		left = left + scaled(Config.Round.HourSeconds) * HOURS + scaled(Config.Round.SummarySeconds)
	elseif phase == "RealTime" then
		local after = math.max(0, HOURS - hourIndex)
		left = left + scaled(Config.Round.HourSeconds) * after + scaled(Config.Round.SummarySeconds)
	end
	return left
end

local statusKindFor: (Run, Env) -> string

local function buildSnapshot(player: Player, run: Run)
	local env = environmentFor(run)
	local alarms = collectAlarms(run)
	local urgent = false
	for _, alarm in alarms do
		if alarm.urgent then
			urgent = true
			break
		end
	end
	local priceIsActual = phase ~= "DayAhead" and phase ~= "Boot" and hourIndex >= 1
	local displayHour = math.clamp(if hourIndex < 1 then 1 else hourIndex, 1, HOURS)
	local price = if priceIsActual then currentPrice else (forecast[displayHour] or 0)
	local notice = if os.clock() < run.noticeUntil then run.notice else ""
	local hint = FirstHint.pick(run.hintsSeen, {
		dayId = dayKind.id,
		price = price,
		derated = env.derate > 0.01,
		tripped = run.tripped,
		tutorialOpen = run.tutorialSeen ~= true,
	})
	local best = HmiSnapshot.num(run.bestProfit, -1)
	local actualCopy = table.create(HOURS, -1)
	local forecastCopy = table.create(HOURS, 0)
	local scheduleCopy = table.create(HOURS, 0)
	local outputCopy = table.create(HOURS, -1)
	local profitCopy = table.create(HOURS, -1)
	local schedule = if typeof(run.schedule) == "table" then run.schedule else {}
	local outputByHour = if typeof(run.outputByHour) == "table" then run.outputByHour else {}
	local profitByHour = if typeof(run.profitByHour) == "table" then run.profitByHour else {}
	for hour = 1, HOURS do
		actualCopy[hour] = if typeof(actual[hour]) == "number" then actual[hour] else -1
		forecastCopy[hour] = forecast[hour] or 0
		scheduleCopy[hour] = HmiSnapshot.num(schedule[hour], 0)
		outputCopy[hour] = if typeof(outputByHour[hour]) == "number" then outputByHour[hour] else -1
		profitCopy[hour] = if typeof(profitByHour[hour]) == "number" then profitByHour[hour] else -1
	end
	return {
		phase = phase,
		hourIndex = hourIndex,
		marketHours = HOURS,
		phaseSecondsLeft = math.max(0, phaseDeadline - os.clock()),
		roundSecondsLeft = roundSecondsLeft(),
		timeScale = timeScale,
		forecast = forecastCopy,
		actual = actualCopy,
		schedule = scheduleCopy,
		outputByHour = outputCopy,
		profitByHour = profitCopy,
		outputMW = finite(run.outputMW),
		gtMW = finite(run.gtMW),
		stMW = finite(run.stMW),
		price = finite(price),
		priceIsActual = priceIsActual,
		priceSpiked = currentSpiked,
		lastRevenue = finite(run.lastRevenue),
		lastFuel = finite(run.lastFuel),
		lastProfit = finite(run.lastProfit),
		revenueTotal = finite(run.revenueTotal),
		fuelTotal = finite(run.fuelTotal),
		profit = finite(run.profit),
		heatRate = finite(run.heatRate),
		ambientF = env.ambientF,
		startupHoursRemaining = run.startupHoursRemaining,
		tripped = run.tripped,
		hadTrip = run.hadTrip,
		alarms = alarms,
		mascot = if urgent then "alert" else "calm",
		mascotText = if urgent then Config.Ui.MascotAlert else Config.Ui.MascotCalm,
		notice = notice,
		statusLine = statusFor(run, env),
		bestProfit = best,
		tutorial = Tutorial.shouldShow(run.tutorialSeen),
		walkthroughOffer = (function(): boolean
			for _, seen in run.hintsSeen do
				if seen == "walkthroughOffer" then
					return false
				end
			end
			return true
		end)(),
		supporter = player:GetAttribute("Supporter") == true,
		debug = debugAllowed(),
		leaderboardNote = if phase == "Summary" then run.summaryNote else "",
		fullDay = run.fullDay,
		hasClearedHour = hourIndex >= 1 and phase ~= "DayAhead" and phase ~= "Boot",
		roundsCompleted = run.roundsCompleted,
		simpleHud = (not run.profileReady) or run.roundsCompleted <= 0,
		advancedUnlocked = run.profileReady and run.roundsCompleted > 0,
		loadPercent = TickerBoard.loadPercent(
			run.outputMW,
			PlantModel.availableMW(env.ambientF, env.derate, modifiersFor())
		),
		statusKind = statusKindFor(run, env),
		quietShift = run.quietShift and not run.hadTrip,
		dayGrade = run.dayGrade,
		dayTip = run.dayTip,
		dayPerfect = run.dayPerfect,
		dayXp = run.dayXp,
		rankedUp = run.rankedUp,
		rankName = run.rankName,
		teaseText = run.teaseText,
		dayWord = dayKind.word,
		daySubline = dayKind.subline,
		autoNotice = run.autoNotice,
		autoPlanDay = run.autoPlanDay,
		autoPlanGap = run.autoPlanGap,
		hintId = if hint then hint.id else "",
		hintText = if hint then hint.text else "",
		xp = run.xp,
		lifetimeEarnings = run.lifetimeEarnings,
		daysPlayed = run.daysPlayed,
		bestCaptureRate = run.bestCaptureRate,
		tripsAvoided = run.tripsAvoided,
		goals = HmiSnapshot.field("goals", function()
			return Progression.view(run.achievements, HmiSnapshot.goalsToday(run))
		end, {}),
		achievements = run.achievements,
		boards = Leaderboard.boards(),
	}
end

function statusKindFor(run: Run, env: Env): string
	local startup = run.startupHoursRemaining
	for _, active in run.scenarios do
		if active.recovering then
			startup = math.max(startup, 1)
		end
	end
	return StatusKind.kind({
		phase = phase,
		hourIndex = hourIndex,
		outputMW = run.outputMW,
		scheduledMW = run.schedule,
		tripped = run.tripped or env.trip,
		startupHoursRemaining = startup,
		derate = env.derate,
		filterChoice = run.filterChoice,
		tripChoice = run.tripChoice,
	})
end

local function liveReadout(): (number, number)
	local output = 0
	local capacity = Config.Plant.NameplateMW
	local chosen = false
	for _, player in Players:GetPlayers() do
		local run = runs[player]
		if run and (not chosen or run.outputMW > output) then
			local env = environmentFor(run)
			output = run.outputMW
			capacity = PlantModel.availableMW(env.ambientF, env.derate, modifiersFor())
			chosen = true
		end
	end
	return output, capacity
end

local function sceneFor(): (string, boolean, TickerBoard.Board)
	local marketFx = Scenarios.combine(marketActives)
	local heat = marketFx.ambientF ~= nil and marketFx.ambientF >= Config.Plant.HeatVisualAboveF
	local board = TickerBoard.blank()
	if phase == "Summary" then
		board.summary = true
	elseif phase == "RealTime" then
		local output, capacity = liveReadout()
		board.hourEnding = hourIndex
		board.price = currentPrice
		board.outputMW = output
		board.loadPercent = TickerBoard.loadPercent(output, capacity)
		board.spiked = currentSpiked
	end
	if phase == "DayAhead" or phase == "Boot" then
		board.announceWord = dayKind.word
		board.announceSub = dayKind.subline
	end
	if phase == "DayAhead" or phase == "Boot" or phase == "Summary" then
		return "idle", heat, board
	end
	local trip = false
	local derate = false
	local online = false
	for _, player in Players:GetPlayers() do
		local run = runs[player]
		if run then
			local env = environmentFor(run)
			if run.tripped or run.startupHoursRemaining > 0 then
				trip = true
			elseif env.derate > 0.01 then
				derate = true
			elseif run.outputMW > 0 then
				online = true
			end
		end
	end
	if trip then
		return "trip", heat, board
	end
	if derate then
		return "derate", heat, board
	end
	if online then
		return "online", heat, board
	end
	return "offline", heat, board
end

local function sceneBypass(): string
	local lucky = false
	for _, player in Players:GetPlayers() do
		local run = runs[player]
		if run then
			if run.bypassMood == "bad" then
				return "bad"
			end
			if run.bypassMood == "lucky" then
				lucky = true
			end
		end
	end
	return if lucky then "lucky" else ""
end

local broadcastWarned = false

local function broadcast()
	local unit, heat, board = sceneFor()
	local busiest = 0
	for _, player in Players:GetPlayers() do
		local run = runs[player]
		local outputNow = HmiSnapshot.num(if run then run.outputMW else 0, 0)
		if run and outputNow > busiest then
			busiest = outputNow
		end
	end
	local load = busiest / math.max(Config.Plant.NameplateMW, 1)
	World.setScene(unit, heat, board, sceneBypass(), load, hourIndex)
	for _, player in Players:GetPlayers() do
		local run = runs[player]
		if run then
			local rank = Career.rankFor(HmiSnapshot.num(run.xp, 0))
			World.setCosmetics(rank.plume, rank.mug)
			break
		end
	end
	if #forecast < HOURS then
		return
	end
	for _, player in Players:GetPlayers() do
		local run = runs[player]
		if run and player.Parent == Players then
			local payload = HmiSnapshot.fromRun(run)
			local ok, builtOrErr = pcall(function()
				return buildSnapshot(player, run)
			end)
			if ok and typeof(builtOrErr) == "table" then
				payload = builtOrErr
			elseif not broadcastWarned then
				broadcastWarned = true
				warn("[Spark Spread] Could not push HMI state: " .. tostring(builtOrErr))
			end
			pcall(function()
				stateEvent:FireClient(player, payload)
			end)
		end
	end
end

local function allowRemote(player: Player): boolean
	local allowed, nextBucket = RemoteGuard.takeToken(os.clock(), remoteBudget[player], RemoteGuard.MaxPerSecond)
	remoteBudget[player] = nextBucket
	return allowed
end

local function editable(hour: number): boolean
	return OfferWindow.canEdit(phase, hourIndex, hour)
end

local function onSetSchedule(player: Player, payload: any)
	if not allowRemote(player) then
		return
	end
	local run = runs[player]
	if run == nil then
		return
	end
	local command = RemoteGuard.schedule(payload)
	if command == nil then
		if typeof(payload) == "table" and payload.kind == "blocks" then
			setNotice(run, "Pick Off, Low, Medium, or Max for each part of the day.")
			broadcast()
		end
		return
	end
	if phase == "Summary" or phase == "Boot" then
		setNotice(run, "The market day is not taking offers right now.")
		broadcast()
		return
	end
	if command.kind == "blocks" then
		if OfferWindow.openHours(phase, hourIndex) == 0 then
			setNotice(run, "The bidding window is closed.")
			broadcast()
			return
		end
		local planned = PlantModel.scheduleFromBlocks(command.levels)
		for hour = 1, HOURS do
			if editable(hour) then
				run.schedule[hour] = planned[hour]
			end
		end
		run.planSubmitted = true
		setNotice(run, "Plan applied. Hours that already cleared stay put.")
		broadcast()
		return
	end
	if command.kind == "preset" then
		local schedule = PlantModel.presetSchedule(command.preset)
		if schedule == nil then
			return
		end
		for hour = 1, HOURS do
			if editable(hour) then
				run.schedule[hour] = schedule[hour]
			end
		end
		run.planSubmitted = true
		setNotice(run, "Offers updated. Locked hours stay as they cleared.")
		broadcast()
		return
	end
	if not editable(command.hour) then
		setNotice(run, "That hour already cleared.")
		broadcast()
		return
	end
	local mw, note = PlantModel.sanitizeOffer(command.mw)
	run.planSubmitted = true
	run.schedule[command.hour] = mw
	if note ~= "" then
		setNotice(run, note)
	end
	broadcast()
end

local function onResponse(player: Player, payload: any)
	if not allowRemote(player) then
		return
	end
	local run = runs[player]
	local command = RemoteGuard.response(payload)
	if run == nil or command == nil then
		return
	end
	local def = Scenarios.get(command.scenarioId)
	if def == nil then
		return
	end
	local response = Scenarios.response(def, command.responseId)
	if response == nil then
		return
	end
	local list = if def.scope == "Market" then marketActives else run.scenarios
	local active = findActive(list, def.id)
	if active == nil then
		setNotice(run, "That alarm has already cleared.")
		broadcast()
		return
	end
	if response.choice ~= "" then
		if run.choices[def.id] ~= nil then
			setNotice(run, "You already chose on this alarm.")
			broadcast()
			return
		end
		run.choices[def.id] = response.choice
		local locked = (def.id == "CloggedFuelGasFilter" and run.filterChoice ~= "")
			or (def.id == "HeatWave" and run.heatChoice ~= "")
			or (def.id == "UnitTrip" and run.tripChoice ~= "")
		if locked then
			setNotice(run, "You already chose on this alarm.")
			broadcast()
			return
		end
		if response.choice ~= "BypassTrip" then
			local impact = choiceImpact(run, response.choice, active.startedHour, active.endsHour)
			table.insert(
				run.decisionLines,
				string.format("%s: %s, about %s.", def.name, response.label, Format.impact(impact))
			)
		end
		if response.choice == "SwapFilterNow" then
			run.swappedFilter = true
			run.filterChoice = response.choice
			run.filterOfflineLeft = Config.Decisions.FilterSwapOfflineHours
			active.resolved = true
			setNotice(run, "Filter swap. Offline for about an hour, then full output.")
		elseif response.choice == "RunDerated" then
			run.rodeDerate = true
			run.filterChoice = response.choice
			run.filterTripHour = math.max(hourIndex, active.startedHour) + Config.Decisions.FilterTripAfterHours
			setNotice(run, "Running derated. If the clog is still in at the deadline, the unit trips.")
		elseif response.choice == "InletFogging" then
			run.heatChoice = response.choice
			run.profit = finite(run.profit - Config.Decisions.FoggingCostDollars)
			setNotice(run, "Inlet fogging is on. Some MW comes back. Water and O&M hit the day.")
		elseif response.choice == "RideItOut" then
			run.heatChoice = response.choice
			setNotice(run, "Riding the heat wave. Lower MW, high price, no extra O&M.")
		elseif response.choice == "HotRestart" then
			run.hotRestart = true
			run.tripChoice = response.choice
			active.recovering = true
			run.tripped = false
			run.startupHoursRemaining = Config.Plant.StartupHours
			run.startupFuelPerHour = -1
			run.repeatAfterStartup = Decisions.repeatTrip(active.startedHour, seed)
			run.outputMW = 0
			run.gtMW = 0
			run.stMW = 0
			setNotice(run, "Hot restart. Startup fuel, then the unit ramps. A repeat trip is possible.")
		elseif response.choice == "InvestigateFirst" then
			run.investigated = true
			run.tripChoice = response.choice
			active.recovering = true
			run.tripped = false
			run.repeatAfterStartup = false
			run.startupHoursRemaining = Config.Decisions.InvestigateHours
			run.startupFuelPerHour = Config.Decisions.InvestigateFuelCostDollars / Config.Decisions.InvestigateHours
			run.outputMW = 0
			run.gtMW = 0
			run.stMW = 0
			setNotice(run, "Investigating first. Longer outage, then a clean start. No repeat trip.")
		elseif response.choice == "BypassTrip" then
			run.tripChoice = response.choice
			active.resolved = true
			run.tripped = false
			run.hadTrip = true
			run.startupHoursRemaining = 0
			run.bypassPending = true
			run.bypassMood = ""
			run.bypassRollHour = math.max(hourIndex, active.startedHour)
			local index = math.clamp(if hourIndex < 1 then 1 else hourIndex, 1, HOURS)
			local price = if hourIndex >= 1 then currentPrice else (forecast[index] or Config.Market.PriceFloorPerMwh)
			local mw = Decisions.referenceMW(run.schedule[index] or 0)
			run.profit = finite(run.profit + Decisions.hourMargin(price, mw))
			run.outputMW = mw
			run.previousMW = mw
			local gtShare = Config.Plant.GasTurbineNameplateMW / Config.Plant.NameplateMW
			run.gtMW = mw * gtShare
			run.stMW = mw - run.gtMW
			setNotice(run, "Back on the line. The trip is bypassed in the DCS.")
		elseif response.choice == "SecureOffline" then
			active.resolved = true
			run.secureOfflineLeft = Config.Decisions.AlarmSecureOfflineHours
			run.outputMW = 0
			run.gtMW = 0
			run.stMW = 0
			setNotice(run, "Secured. Offline for about an hour, then the alarm is clear.")
		elseif response.choice == "HoldDerate" then
			setNotice(run, "Derated until it clears. Less MW, and no trip from this alarm.")
		elseif response.choice == "RideAlarm" then
			run.rideAlarmId = def.id
			run.rideTripHour = math.max(hourIndex, active.startedHour) + Config.Decisions.AlarmRideHours
			setNotice(run, "Holding load. If it is still out of limits, the unit trips.")
		end
		broadcast()
		return
	end
	if response.acknowledgeOnly then
		if def.scope == "Market" then
			run.marketAck[def.id] = true
		else
			active.acknowledged = true
		end
		setNotice(run, "Acknowledged. The weather still runs its course.")
	end
	if response.trimBids then
		local env = environmentFor(run)
		local available = PlantModel.availableMW(env.ambientF, env.derate, modifiersFor())
		local changed = 0
		for hour = 1, HOURS do
			if editable(hour) then
				local trimmed = PlantModel.trimOffer(run.schedule[hour], available)
				if trimmed ~= run.schedule[hour] then
					run.schedule[hour] = trimmed
					changed = changed + 1
				end
			end
		end
		setNotice(run, string.format("Trimmed %d offer(s) to what the unit can make right now.", changed))
	end
	if response.startsStartup then
		if not active.recovering and run.startupHoursRemaining <= 0 then
			active.recovering = true
			run.tripped = false
			run.startupHoursRemaining = Config.Plant.StartupHours
			run.outputMW = 0
			run.gtMW = 0
			run.stMW = 0
			setNotice(run, "Restart started. It is free. The unit stays at 0 MW, then ramps.")
		end
	end
	if response.resolves then
		active.resolved = true
		setNotice(run, def.name .. " cleared.")
	end
	broadcast()
end

local function onDismiss(player: Player)
	if not allowRemote(player) then
		return
	end
	local run = runs[player]
	if run == nil then
		return
	end
	run.tutorialSeen = true
	run.profileReady = true
	task.spawn(function()
		if player.Parent == nil then
			return
		end
		Persistence.save(player.UserId, {
			bestProfit = run.bestProfit,
			tutorialSeen = true,
			roundsCompleted = run.roundsCompleted,
			displayName = player.DisplayName,
			lateStartHours = if run.lateStartHoursNext > 0 then run.lateStartHoursNext else run.lateStartHours,
			xp = run.xp,
			lifetimeEarnings = run.lifetimeEarnings,
			daysPlayed = run.daysPlayed,
			bestCaptureRate = run.bestCaptureRate,
			tripsAvoided = run.tripsAvoided,
			achievements = run.achievements,
			forecastTease = run.forecastTease,
		})
	end)
	broadcast()
end

local function forceScenario(player: Player, id: string)
	local run = runs[player]
	if run == nil then
		return
	end
	if phase ~= "DayAhead" and phase ~= "RealTime" then
		setNotice(run, "The market day isn't running.")
		broadcast()
		return
	end
	local def = Scenarios.get(id)
	if def == nil then
		setNotice(run, "Unknown event.")
		broadcast()
		return
	end
	local hour = math.max(hourIndex, 1)
	if def.scope == "Market" then
		activate(marketActives, id, hour)
	else
		activate(run.scenarios, id, hour)
		if scenarioTrips(def) then
			run.tripped = true
			run.startupHoursRemaining = 0
			run.outputMW = 0
			run.gtMW = 0
			run.stMW = 0
			run.previousMW = 0
		end
	end
	setNotice(run, "Debug: " .. def.name .. " is on the alarm banner. It affects the next hour that clears.")
	broadcast()
end

local function onDebug(player: Player, payload: any)
	if not allowRemote(player) then
		return
	end
	local scenarioId = RemoteGuard.debug(payload, debugAllowed())
	if scenarioId == nil then
		return
	end
	local id = Scenarios.resolveId(scenarioId)
	if id then
		forceScenario(player, id)
	end
end

local function applyDebug(player: Player, parsed: any)
	local run = runs[player]
	if run == nil or parsed == nil then
		return
	end
	if parsed.kind == "skip" then
		skipFlag = true
		setNotice(run, "Skipping ahead.")
	elseif parsed.kind == "timescale" and typeof(parsed.timeScale) == "number" then
		timeScale = math.clamp(parsed.timeScale, 1, 60)
		setNotice(run, string.format("Time scale %g×. /timescale 1 restores the 15-minute day.", timeScale))
	elseif parsed.kind == "force" and typeof(parsed.scenarioId) == "string" then
		forceScenario(player, parsed.scenarioId)
		return
	elseif parsed.kind == "invalid" and typeof(parsed.notice) == "string" then
		setNotice(run, parsed.notice)
	elseif parsed.kind == "tutorial" then
		run.tutorialSeen = false
		local kept = {}
		for _, seen in run.hintsSeen do
			if seen ~= "walkthroughOffer" then
				table.insert(kept, seen)
			end
		end
		run.hintsSeen = kept
		setNotice(run, "Tutorial reset. The guided walkthrough will show again.")
		local userId = player.UserId
		local name = player.DisplayName
		task.spawn(function()
			Persistence.save(userId, {
				resetTutorial = true,
				hintsSeen = kept,
				displayName = name,
			})
		end)
	end
	broadcast()
end

local function consumeForceAttribute()
	if not debugAllowed() then
		return
	end
	if phase ~= "DayAhead" and phase ~= "RealTime" then
		return
	end
	local raw = ServerScriptService:GetAttribute(Config.Debug.ForceAttribute)
	if typeof(raw) ~= "string" or raw == "" then
		return
	end
	ServerScriptService:SetAttribute(Config.Debug.ForceAttribute, "")
	local id = Scenarios.resolveId(raw)
	if id == nil then
		return
	end
	for _, player in Players:GetPlayers() do
		forceScenario(player, id)
	end
end

local function waitPhase(seconds: number)
	phaseStart = os.clock()
	phaseLength = seconds
	while true do
		if ServerScriptService:GetAttribute(LOOP_TOKEN) ~= script:GetAttribute(LOOP_TOKEN) then
			return
		end
		consumeForceAttribute()
		local duration = phaseLength / math.max(timeScale, 1)
		phaseDeadline = phaseStart + duration
		local left = phaseDeadline - os.clock()
		if skipFlag or left <= 0 then
			skipFlag = false
			break
		end
		broadcast()
		task.wait(math.clamp(left, 0.05, 0.25))
	end
	broadcast()
end

local function carry(from: Run?, into: Run)
	if from == nil then
		return
	end
	into.bestProfit = from.bestProfit
	into.tutorialSeen = from.tutorialSeen
	into.roundsCompleted = from.roundsCompleted
	into.profileReady = from.profileReady
	into.displayName = from.displayName
	into.lateStartHours = from.lateStartHoursNext
	into.xp = from.xp
	into.lifetimeEarnings = from.lifetimeEarnings
	into.daysPlayed = from.daysPlayed
	into.bestCaptureRate = from.bestCaptureRate
	into.tripsAvoided = from.tripsAvoided
	into.achievements = table.clone(from.achievements)
	into.forecastTease = from.forecastTease
	into.rankName = from.rankName
	into.spoolIssued = false
end

local function resetRunsForNewDay()
	for _, player in Players:GetPlayers() do
		local previous = runs[player]
		local run = blankRun(player, true)
		carry(previous, run)
		planUnit(player, run)
		runs[player] = run
	end
end

local function nextSeed(): number
	roundId = roundId + 1
	local base = os.time()
	local ok, stamp = pcall(function()
		return DateTime.now().UnixTimestamp
	end)
	if ok and typeof(stamp) == "number" then
		base = stamp
	end
	local mixed = math.abs(base + roundId * 9973) % 2147483646
	if mixed < 1 then
		mixed = 1
	end
	return mixed
end

local function finalize()
	for _, player in Players:GetPlayers() do
		local run = runs[player]
		if run == nil or player.Parent ~= Players then
			continue
		end
		resolveBypass(run)
		local story = if #run.decisionLines > 0 then table.concat(run.decisionLines, " ") .. " " else ""
		if not run.fullDay then
			run.summaryNote = story .. "Joined mid-day, so this round does not post. The next day-ahead will."
			continue
		end
		run.roundsCompleted = run.roundsCompleted + 1
		local captureRate = if run.captureHours > 0 then run.captureSum / run.captureHours else 0
		local facts: Career.DayFacts = {
			profit = run.profit,
			prices = actual,
			hadTrip = run.hadTrip,
			investigated = run.investigated,
			swappedFilter = run.swappedFilter,
			rodeDerate = run.rodeDerate,
			hotRestart = run.hotRestart,
			captureRate = captureRate,
			captureHours = run.captureHours,
			eveningMwh = run.eveningMwh,
			quiet = run.quietShift,
			onlineDuringSpike = run.onlineDuringSpike,
			fullDay = true,
			afternoonMax = Progression.afternoonMax(run.schedule, run.outputByHour),
			offlineOvernight = Progression.offlineOvernight(run.schedule, run.profit, true),
		}
		local achieved: { [string]: boolean } = {}
		for _, id in run.achievements do
			achieved[id] = true
		end
		local previousBest = run.bestProfit
		local result = Career.applyDay({
			xp = run.xp,
			lifetimeEarnings = run.lifetimeEarnings,
			daysPlayed = run.daysPlayed,
			bestDayProfit = run.bestProfit or 0,
			bestCaptureRate = run.bestCaptureRate,
			tripsAvoided = run.tripsAvoided,
			achievements = achieved,
		}, facts)
		run.xp = result.stats.xp
		run.lifetimeEarnings = result.stats.lifetimeEarnings
		run.daysPlayed = result.stats.daysPlayed
		run.bestCaptureRate = result.stats.bestCaptureRate
		run.tripsAvoided = result.stats.tripsAvoided
		run.achievements = ProfileRecord.achievementList(result.stats.achievements)
		run.dayGrade = result.grade
		run.dayTip = result.tip
		run.dayPerfect = result.perfect
		run.dayXp = result.xpGain
		run.rankedUp = result.rankedUp
		run.rankName = result.rank.name
		local tease = Career.tease(seed + player.UserId)
		run.forecastTease = tease.id
		run.teaseText = tease.text
		if result.stats.bestDayProfit > 0 then
			run.bestProfit = result.stats.bestDayProfit
		end
		Leaderboard.recordDay(player.UserId, player.DisplayName, math.max(0, run.profit))
		Leaderboard.recordLife(player.UserId, player.DisplayName, run.lifetimeEarnings)
		local improved = run.profit > 0 and (previousBest == nil or run.profit > previousBest)
		if improved then
			Leaderboard.record(player.UserId, player.DisplayName, run.profit)
			run.summaryNote = story .. "Personal best is on the board. Saving…"
		elseif run.profit <= 0 then
			run.summaryNote = story .. "No positive profit to post this day."
		elseif run.bestProfit ~= nil then
			run.summaryNote = story
				.. string.format("Day complete. Personal best stays %s.", Format.money(run.bestProfit))
		else
			run.summaryNote = story .. "Market day complete."
		end
		-- DataStores yield. Keep that off the round thread so the summary timer still runs.
		local profile = {
			bestProfit = run.bestProfit,
			tutorialSeen = run.tutorialSeen,
			roundsCompleted = run.roundsCompleted,
			displayName = player.DisplayName,
			lateStartHours = run.lateStartHoursNext,
			xp = run.xp,
			lifetimeEarnings = run.lifetimeEarnings,
			daysPlayed = run.daysPlayed,
			bestCaptureRate = run.bestCaptureRate,
			tripsAvoided = run.tripsAvoided,
			achievements = run.achievements,
			forecastTease = run.forecastTease,
		}
		local profit = run.profit
		task.spawn(function()
			local savedProfile = Persistence.save(player.UserId, profile)
			local savedScore = false
			if improved then
				savedScore = Persistence.submitScore(player.UserId, profit)
			end
			if runs[player] ~= run or not improved then
				return
			end
			if savedProfile and savedScore then
				run.summaryNote = story .. "Personal best saved to the global leaderboard."
			elseif savedProfile then
				run.summaryNote = story
					.. "Personal best saved. The global board will catch up when DataStores respond."
			else
				run.summaryNote = story
					.. "Your score is on the board in this server. DataStores did not save — enable Studio API access to keep it."
			end
		end)
	end
	task.spawn(function()
		Leaderboard.refreshGlobal()
	end)
end

local function beginHour(hour: number)
	hourIndex = hour
	activateDue(marketActives, queuedMarket, hour)
	expire(marketActives, hour)
	local marketFx = Scenarios.combine(marketActives)
	local price, didSpike = MarketModel.clearPrice(
		marketRng,
		forecast[hour] or Config.Market.PriceFloorPerMwh,
		marketFx.priceAdder,
		DayType.floor(dayKind, hour),
		DayType.cap(dayKind, hour)
	)
	actual[hour] = price
	currentPrice = price
	currentSpiked = didSpike
	for _, player in Players:GetPlayers() do
		local run = runs[player]
		if run and player.Parent == Players then
			local ok, err = pcall(stepPlayer, run, hour, price)
			if not ok then
				warn("[Spark Spread] Dispatch failed for " .. player.Name .. ": " .. tostring(err))
			end
		end
	end
end

local function runOneRound()
	seed = nextSeed()
	marketRng = Rng.new(seed)
	forecast = MarketModel.buildForecast(marketRng)
	local completed = {}
	for _, player in Players:GetPlayers() do
		local run = runs[player]
		if run then
			table.insert(completed, run.roundsCompleted)
		end
	end
	dayKind = DayType.roll(Rng.new(seed + 91), DayType.earliest(completed))
	forecast = DayType.shape(dayKind, forecast)
	for _, player in Players:GetPlayers() do
		local previous = runs[player]
		if previous and previous.forecastTease ~= "" then
			forecast = Career.applyTease(forecast, previous.forecastTease)
			previous.forecastTease = ""
			break
		end
	end
	actual = table.create(HOURS, -1)
	marketActives = {}
	local marketRoll = Rng.new(seed + 17)
	local marketCount = if marketRoll() < Config.Scenarios.MarketEventChance then 1 else 0
	queuedMarket = Scenarios.plan(marketRoll, "Market", marketCount, 1)
	hourIndex = 0
	currentPrice = forecast[1] or Config.Market.PriceFloorPerMwh
	currentSpiked = false
	phase = "DayAhead"
	resetRunsForNewDay()
	print(string.format("[Spark Spread] Market day %d started", roundId))
	waitPhase(Config.Round.DayAheadSeconds)
	if ServerScriptService:GetAttribute(LOOP_TOKEN) ~= script:GetAttribute(LOOP_TOKEN) then
		return
	end
	local suggested = BidPlan.suggestedSchedule(forecast, dayKind)
	for _, run in runs do
		local closed =
			BidPlan.atWindowClose(run.planSubmitted, run.schedule, suggested, run.roundsCompleted, forecast, dayKind)
		run.schedule = closed.schedule
		if closed.kind == "suggested" then
			setNotice(run, BidPlan.noticeText("suggested", 0))
		elseif closed.kind == "auto" then
			run.autoNotice = BidPlan.noticeText("auto", closed.gap)
			run.autoPlanDay = run.roundsCompleted + 1
			run.autoPlanGap = closed.gap
		end
	end
	broadcast()
	phase = "RealTime"
	for hour = 1, HOURS do
		beginHour(hour)
		waitPhase(Config.Round.HourSeconds)
		if ServerScriptService:GetAttribute(LOOP_TOKEN) ~= script:GetAttribute(LOOP_TOKEN) then
			return
		end
	end
	phase = "Summary"
	finalize()
	print(string.format("[Spark Spread] Market day %d complete", roundId))
	waitPhase(Config.Round.SummarySeconds)
end

local function ensureRun(player: Player)
	if runs[player] then
		return
	end
	local fullDay = phase == "DayAhead" or phase == "Boot"
	local run = blankRun(player, fullDay)
	planUnit(player, run)
	runs[player] = run
end

local function onPlayer(player: Player)
	local saved = rejoin[player.UserId]
	if saved and saved.roundId == roundId then
		runs[player] = saved.run
		rejoin[player.UserId] = nil
	else
		ensureRun(player)
	end
	player.Chatted:Connect(function(message)
		if not debugAllowed() then
			return
		end
		local parsed = DebugCommands.parse(message)
		if parsed == nil then
			return
		end
		applyDebug(player, parsed)
	end)
	task.spawn(function()
		Supporter.watch(player)
		local profile = Persistence.load(player.UserId, player.DisplayName)
		if player.Parent == nil then
			return
		end
		local run = runs[player]
		if run == nil then
			return
		end
		local shouldReplan = profile.roundsCompleted ~= run.roundsCompleted and (phase == "DayAhead" or phase == "Boot")
		run.bestProfit = profile.bestProfit
		run.tutorialSeen = profile.tutorialSeen
		run.roundsCompleted = profile.roundsCompleted
		run.profileReady = true
		run.displayName = player.DisplayName
		run.xp = profile.xp
		run.lifetimeEarnings = profile.lifetimeEarnings
		run.daysPlayed = profile.daysPlayed
		run.bestCaptureRate = profile.bestCaptureRate
		run.tripsAvoided = profile.tripsAvoided
		run.achievements = profile.achievements
		run.hintsSeen = profile.hintsSeen
		run.rankName = Career.rankFor(profile.xp).name
		if profile.forecastTease ~= "" and run.forecastTease == "" then
			run.forecastTease = profile.forecastTease
		end
		if profile.lateStartHours > 0 and run.lateStartHours <= 0 and run.lateStartHoursNext <= 0 then
			local serveNow = phase == "DayAhead"
				or phase == "Boot"
				or (phase == "RealTime" and hourIndex <= profile.lateStartHours)
			if serveNow then
				run.lateStartHours = profile.lateStartHours
			else
				run.lateStartHoursNext = profile.lateStartHours
			end
		end
		if shouldReplan then
			planUnit(player, run)
		end
		if profile.bestProfit and profile.bestProfit > 0 then
			Leaderboard.record(player.UserId, player.DisplayName, profile.bestProfit)
		end
		broadcast()
	end)
end

local function onRemoving(player: Player)
	local live = runs[player]
	if live then
		rejoin[player.UserId] = { roundId = roundId, run = live }
	end
	runs[player] = nil
	remoteBudget[player] = nil
	Supporter.forget(player)
end

local function bind(event: RemoteEvent, handler: (...any) -> ())
	event.OnServerEvent:Connect(function(...)
		local ok, err = pcall(handler, ...)
		if not ok then
			warn("[Spark Spread] Remote failed: " .. tostring(err))
		end
	end)
end

local function makeEvent(parent: Instance, name: string): RemoteEvent
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA("RemoteEvent") then
		return existing
	end
	if existing then
		existing:Destroy()
	end
	local event = Instance.new("RemoteEvent")
	event.Name = name
	event.Parent = parent
	return event
end

function RoundService.start()
	local problem = Scenarios.validate()
	if problem then
		warn("[Spark Spread] Scenario list: " .. problem)
	end
	local token = string.format("%d-%d", os.time(), math.random(1, 1000000))
	script:SetAttribute(LOOP_TOKEN, token)
	ServerScriptService:SetAttribute(LOOP_TOKEN, token)

	local existingFolder = ReplicatedStorage:FindFirstChild(Net.Folder)
	local folder: Folder
	if existingFolder and existingFolder:IsA("Folder") then
		folder = existingFolder
	else
		if existingFolder then
			existingFolder:Destroy()
		end
		folder = Instance.new("Folder")
		folder.Name = Net.Folder
		folder.Parent = ReplicatedStorage
	end
	stateEvent = makeEvent(folder, Net.State)
	setScheduleEvent = makeEvent(folder, Net.SetSchedule)
	responseEvent = makeEvent(folder, Net.ScenarioResponse)
	dismissEvent = makeEvent(folder, Net.DismissTutorial)
	debugEvent = makeEvent(folder, Net.DebugForce)
	local advanceEvent = makeEvent(folder, Net.Advance)
	local hintEvent = makeEvent(folder, Net.DismissHint)

	bind(setScheduleEvent, onSetSchedule)
	bind(responseEvent, onResponse)
	bind(dismissEvent, function(player: Player)
		onDismiss(player)
	end)
	bind(debugEvent, onDebug)
	bind(hintEvent, function(player: Player, payload: any)
		if not allowRemote(player) then
			return
		end
		local run = runs[player]
		local id = if typeof(payload) == "string" then payload else ""
		if run == nil then
			return
		end
		if id == "autoPlan" then
			run.autoNotice = ""
			broadcast()
			return
		end
		if id ~= "walkthroughOffer" and not FirstHint.known(id) then
			return
		end
		for _, seen in run.hintsSeen do
			if seen == id then
				broadcast()
				return
			end
		end
		table.insert(run.hintsSeen, id)
		local userId = player.UserId
		local name = player.DisplayName
		local list = table.clone(run.hintsSeen)
		task.spawn(function()
			Persistence.save(userId, { hintsSeen = list, displayName = name })
		end)
		broadcast()
	end)
	bind(advanceEvent, function(player: Player)
		if not allowRemote(player) or not RemoteGuard.advance(phase) then
			return
		end
		local run = runs[player]
		if run == nil then
			return
		end
		skipFlag = true
	end)

	Players.PlayerAdded:Connect(onPlayer)
	Players.PlayerRemoving:Connect(onRemoving)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end

	task.spawn(function()
		while ServerScriptService:GetAttribute(LOOP_TOKEN) == script:GetAttribute(LOOP_TOKEN) do
			local ok, err = pcall(runOneRound)
			if not ok then
				warn("[Spark Spread] Market day interrupted: " .. tostring(err))
				phase = "Summary"
				task.wait(3)
			end
		end
	end)
end

return RoundService

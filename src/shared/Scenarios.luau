--!strict
-- Reads Config.ScenarioList and turns it into something the round loop can run.
-- Weekly events are new rows in that list, using the effect kinds below.

local Config = require(script.Parent:WaitForChild("Config"))
local Rng = require(script.Parent:WaitForChild("Rng"))

local Scenarios = {}

export type Effect = {
	kind: string,
	amount: number,
}

export type Response = {
	id: string,
	label: string,
	cost: number,
	choice: string,
	detail: string,
	badge: string,
	resolves: boolean,
	acknowledgeOnly: boolean,
	trimBids: boolean,
	startsStartup: boolean,
}

export type Scenario = {
	id: string,
	name: string,
	scope: string,
	alarmText: string,
	weight: number,
	earliestHour: number,
	latestHour: number,
	untilResolved: boolean,
	durationHours: number,
	effects: { Effect },
	responses: { Response },
}

export type ActiveScenario = {
	id: string,
	startedHour: number,
	endsHour: number?,
	resolved: boolean,
	acknowledged: boolean,
	recovering: boolean,
}

export type QueuedScenario = {
	id: string,
	hour: number,
}

export type CombinedEffects = {
	derate: number,
	ambientF: number?,
	priceAdder: number,
	trip: boolean,
}

local ALIASES: { [string]: string } = {
	filter = "CloggedFuelGasFilter",
	heat = "HeatWave",
	heatwave = "HeatWave",
	trip = "UnitTrip",
	unittrip = "UnitTrip",
	drum = "HrsgDrumLevel",
	lube = "LubeOilTemp",
	pressure = "FuelGasPressure",
	inlet = "InletFilterDp",
}

local cached: { Scenario }? = nil

local function asNumber(value: any, fallback: number): number
	if typeof(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge then
		return value
	end
	return fallback
end

local function asString(value: any): string?
	if typeof(value) == "string" and value ~= "" then
		return value
	end
	return nil
end

local function normalize(raw: any): Scenario?
	if typeof(raw) ~= "table" then
		return nil
	end
	local id = asString(raw.Id)
	local name = asString(raw.Name)
	local scope = asString(raw.Scope)
	local alarmText = asString(raw.AlarmText)
	if id == nil or name == nil or alarmText == nil then
		return nil
	end
	if scope ~= "Unit" and scope ~= "Market" then
		return nil
	end
	local effects = {}
	if typeof(raw.Effects) == "table" then
		for _, effectRaw in raw.Effects do
			if typeof(effectRaw) == "table" and asString(effectRaw.Kind) ~= nil then
				table.insert(effects, {
					kind = effectRaw.Kind :: string,
					amount = asNumber(effectRaw.Amount, 0),
				})
			end
		end
	end
	local responses = {}
	if typeof(raw.Responses) == "table" then
		for _, responseRaw in raw.Responses do
			if typeof(responseRaw) == "table" then
				local responseId = asString(responseRaw.Id)
				local label = asString(responseRaw.Label)
				if responseId ~= nil and label ~= nil then
					table.insert(responses, {
						id = responseId,
						label = label,
						cost = math.max(0, asNumber(responseRaw.Cost, 0)),
						choice = if typeof(responseRaw.Choice) == "string" then responseRaw.Choice else "",
						detail = if typeof(responseRaw.Detail) == "string" then responseRaw.Detail else "",
						badge = if typeof(responseRaw.Badge) == "string" then responseRaw.Badge else "",
						resolves = responseRaw.Resolves == true,
						acknowledgeOnly = responseRaw.AcknowledgeOnly == true,
						trimBids = responseRaw.TrimBids == true,
						startsStartup = responseRaw.StartsStartup == true,
					})
				end
			end
		end
	end
	if #responses < 1 then
		return nil
	end
	local earliest = math.floor(asNumber(raw.EarliestHour, 1))
	local latest = math.floor(asNumber(raw.LatestHour, Config.Round.MarketHours))
	return {
		id = id,
		name = name,
		scope = scope,
		alarmText = alarmText,
		weight = math.max(0, asNumber(raw.Weight, 1)),
		earliestHour = earliest,
		latestHour = latest,
		untilResolved = raw.UntilResolved == true,
		durationHours = math.max(0, math.floor(asNumber(raw.DurationHours, 0))),
		effects = effects,
		responses = responses,
	}
end

local function load(): { Scenario }
	if cached then
		return cached
	end
	local list = {}
	local source = (Config :: any).ScenarioList
	if typeof(source) == "table" then
		for _, raw in source do
			local scenario = normalize(raw)
			if scenario then
				table.insert(list, scenario)
			end
		end
	end
	cached = list
	return list
end

function Scenarios.all(): { Scenario }
	return load()
end

function Scenarios.get(id: string): Scenario?
	for _, scenario in load() do
		if scenario.id == id then
			return scenario
		end
	end
	return nil
end

function Scenarios.resolveId(input: string): string?
	if typeof(input) ~= "string" then
		return nil
	end
	local compact = string.lower((string.gsub(input, "%s+", "")))
	local alias = ALIASES[compact]
	if alias and Scenarios.get(alias) then
		return alias
	end
	for _, scenario in load() do
		if string.lower(scenario.id) == compact then
			return scenario.id
		end
	end
	return nil
end

function Scenarios.response(scenario: Scenario, responseId: string): Response?
	for _, response in scenario.responses do
		if response.id == responseId then
			return response
		end
	end
	return nil
end

function Scenarios.validate(): string?
	local list = load()
	if #list < 3 then
		return "Need at least 3 scenarios"
	end
	local seen: { [string]: boolean } = {}
	local hours = Config.Round.MarketHours
	for _, scenario in list do
		if seen[scenario.id] then
			return "Duplicate scenario id " .. scenario.id
		end
		seen[scenario.id] = true
		if scenario.earliestHour < 1 or scenario.latestHour > hours or scenario.earliestHour > scenario.latestHour then
			return "Bad hour window for " .. scenario.id
		end
		if scenario.weight <= 0 then
			return "Weight must be positive for " .. scenario.id
		end
		if #scenario.alarmText < 8 then
			return "Alarm text too short for " .. scenario.id
		end
		local hasFreeResponse = false
		for _, response in scenario.responses do
			local lower = string.lower(response.label)
			if string.find(lower, "robux", 1, true) or string.find(lower, "purchase", 1, true) then
				return "Paid response on " .. scenario.id
			end
			hasFreeResponse = true
		end
		if not hasFreeResponse then
			return "Missing response on " .. scenario.id
		end
	end
	for _, required in { "CloggedFuelGasFilter", "HeatWave", "UnitTrip" } do
		if not seen[required] then
			return "Missing required scenario " .. required
		end
	end
	return nil
end

function Scenarios.combine(active: { ActiveScenario }): CombinedEffects
	local derate = 0
	local ambient: number? = nil
	local priceAdder = 0
	local trip = false
	for _, item in active do
		if item.resolved then
			continue
		end
		local scenario = Scenarios.get(item.id)
		if scenario == nil then
			continue
		end
		for _, effect in scenario.effects do
			if effect.kind == "CapacityDerateFraction" then
				derate = derate + effect.amount
			elseif effect.kind == "AmbientTempF" then
				ambient = math.max(ambient or -math.huge, effect.amount)
			elseif effect.kind == "PriceAdderPerMwh" then
				priceAdder = priceAdder + effect.amount
			elseif effect.kind == "Trip" then
				if effect.amount > 0 and not item.recovering then
					trip = true
				end
			end
		end
	end
	return {
		derate = derate,
		ambientF = ambient,
		priceAdder = priceAdder,
		trip = trip,
	}
end

local function pickHour(
	rng: Rng.Generator,
	earliest: number,
	latest: number,
	used: { number },
	gap: number,
	minHour: number
): number?
	local startHour = math.max(earliest, minHour)
	if startHour > latest then
		return nil
	end
	local function free(hour: number): boolean
		for _, usedHour in used do
			if math.abs(usedHour - hour) < gap then
				return false
			end
		end
		return true
	end
	for _ = 1, 16 do
		local span = latest - startHour + 1
		local hour = startHour + math.floor(rng() * span)
		if free(hour) then
			return hour
		end
	end
	for hour = startHour, latest do
		if free(hour) then
			return hour
		end
	end
	return nil
end

local function weightedIndex(pool: { Scenario }, rng: Rng.Generator): number
	local total = 0
	for _, scenario in pool do
		total = total + scenario.weight
	end
	if total <= 0 then
		return 1
	end
	local roll = rng() * total
	local cursor = 0
	for index, scenario in pool do
		cursor = cursor + scenario.weight
		if roll <= cursor then
			return index
		end
	end
	return #pool
end

function Scenarios.plan(rng: Rng.Generator, scope: string, count: number, minHour: number): { QueuedScenario }
	local pool = {}
	for _, scenario in load() do
		if scenario.scope == scope then
			table.insert(pool, scenario)
		end
	end
	local picked: { QueuedScenario } = {}
	local usedHours: { number } = {}
	local guard = 0
	while #picked < count and #pool > 0 and guard < 12 do
		guard = guard + 1
		local index = weightedIndex(pool, rng)
		local scenario = pool[index]
		table.remove(pool, index)
		local hour = pickHour(
			rng,
			scenario.earliestHour,
			scenario.latestHour,
			usedHours,
			Config.Scenarios.MinHoursBetween,
			minHour
		)
		if hour then
			table.insert(picked, { id = scenario.id, hour = hour })
			table.insert(usedHours, hour)
		end
	end
	table.sort(picked, function(a, b)
		return a.hour < b.hour
	end)
	return picked
end

return Scenarios

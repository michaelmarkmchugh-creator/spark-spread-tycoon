--!strict
-- Earned mastery. Ranks, grades, goals, and achievements are pure functions of
-- what the player already did. Nothing here punishes a skipped goal.

local Config = require(script.Parent:WaitForChild("Config"))
local Modifiers = require(script.Parent:WaitForChild("Modifiers"))
local PlantModel = require(script.Parent:WaitForChild("PlantModel"))

local Career = {}

export type Rank = {
	id: string,
	name: string,
	xp: number,
	plume: string,
	mug: string,
	accent: string,
}

export type Stats = {
	xp: number,
	lifetimeEarnings: number,
	daysPlayed: number,
	bestDayProfit: number,
	bestCaptureRate: number,
	tripsAvoided: number,
	achievements: { [string]: boolean },
}

export type DayFacts = {
	profit: number,
	prices: { number },
	hadTrip: boolean,
	investigated: boolean,
	swappedFilter: boolean,
	rodeDerate: boolean,
	hotRestart: boolean,
	captureRate: number,
	captureHours: number,
	eveningMwh: number,
	quiet: boolean,
	onlineDuringSpike: boolean,
	fullDay: boolean,
	afternoonMax: boolean?,
	offlineOvernight: boolean?,
}

export type GoalView = {
	id: string,
	title: string,
	detail: string,
	done: boolean,
}

export type Achievement = {
	id: string,
	name: string,
	detail: string,
}

local RANKS: { Rank } = {
	{ id = "trainee", name = "Trainee Operator", xp = 0, plume = "steam", mug = "white", accent = "steel" },
	{ id = "operator", name = "Operator", xp = 250, plume = "warm", mug = "cream", accent = "steel" },
	{ id = "lead", name = "Lead Operator", xp = 800, plume = "blue", mug = "cream", accent = "blue" },
	{ id = "cro", name = "Control Room Operator", xp = 2000, plume = "blue", mug = "amber", accent = "amber" },
	{ id = "supervisor", name = "Shift Supervisor", xp = 4500, plume = "copper", mug = "amber", accent = "copper" },
	{ id = "manager", name = "Plant Manager", xp = 9000, plume = "white", mug = "gold", accent = "gold" },
}

local ACHIEVEMENTS: { Achievement } = {
	{ id = "first_day", name = "First market day", detail = "Finish one full market day." },
	{ id = "green_day", name = "In the green", detail = "Finish a day with profit above zero." },
	{ id = "personal_best", name = "Personal best", detail = "Beat your best market-day profit." },
	{ id = "quiet_shift", name = "Quiet shift", detail = "Finish a day with no unit alarm." },
	{ id = "investigated", name = "Checked the cause", detail = "Investigate a trip before restarting." },
	{ id = "swapped_filter", name = "Filter swapped", detail = "Swap a clogged fuel-gas filter." },
	{ id = "no_outage", name = "Zero forced outages", detail = "Finish a day with no unit trip." },
	{ id = "evening_peak", name = "Evening peak", detail = "Deliver 900 MWh from 6pm to midnight." },
	{ id = "spike_online", name = "On for the spike", detail = "Be generating when the real-time price spikes." },
	{ id = "accurate", name = "Bid accuracy", detail = "Deliver at least 95% of the MW you offered." },
	{ id = "five_days", name = "Five shifts", detail = "Finish five market days." },
	{ id = "ten_days", name = "Ten shifts", detail = "Finish ten market days." },
	{ id = "rank_operator", name = "Qualified operator", detail = "Reach the Operator rank." },
	{ id = "rank_lead", name = "Lead on shift", detail = "Reach Lead Operator." },
	{ id = "rank_cro", name = "Control room", detail = "Reach Control Room Operator." },
	{ id = "lifetime_1m", name = "Seven figures", detail = "Accumulate $1,000,000 of lifetime earnings." },
	{ id = "afternoon_max", name = "Afternoon peak at Max", detail = "Hold Max through hours 13 to 18." },
	{
		id = "offline_overnight",
		name = "Offline overnight",
		detail = "Take hours 1 to 6 Off and still finish in the green.",
	},
}

local GOALS = {
	{
		id = "evening",
		title = "Capture the evening peak",
		detail = "Deliver 900 MWh from 6pm to midnight.",
	},
	{
		id = "no_trip",
		title = "Zero forced outages",
		detail = "Finish the market day without a unit trip.",
	},
	{
		id = "accuracy",
		title = "Hit 95% bid accuracy",
		detail = "When you offered MW, deliver at least 95% of it.",
	},
}

function Career.ranks(): { Rank }
	return RANKS
end

function Career.achievements(): { Achievement }
	return ACHIEVEMENTS
end

function Career.blankStats(): Stats
	return {
		xp = 0,
		lifetimeEarnings = 0,
		daysPlayed = 0,
		bestDayProfit = 0,
		bestCaptureRate = 0,
		tripsAvoided = 0,
		achievements = {},
	}
end

function Career.rankFor(xp: number): Rank
	local current = RANKS[1]
	for _, rank in RANKS do
		if xp >= rank.xp then
			current = rank
		end
	end
	return current
end

function Career.nextRank(xp: number): Rank?
	local current = Career.rankFor(xp)
	for index, rank in RANKS do
		if rank.id == current.id then
			return RANKS[index + 1]
		end
	end
	return nil
end

-- About one market day in six, after the teaching day, has no unit alarm.
function Career.wantsQuietShift(roundsCompleted: number, roll: number): boolean
	if roundsCompleted <= 0 then
		return false
	end
	local chance = Config.Scenarios.QuietShiftChance
	if typeof(chance) ~= "number" then
		return false
	end
	return roll < chance
end

function Career.goals(): { GoalView }
	local list = {}
	for _, goal in GOALS do
		table.insert(list, {
			id = goal.id,
			title = goal.title,
			detail = goal.detail,
			done = false,
		})
	end
	return list
end

function Career.scoreGoals(facts: DayFacts): { GoalView }
	local evening = facts.eveningMwh >= 900
	local noTrip = not facts.hadTrip
	local accurate = facts.captureHours >= 1 and facts.captureRate >= 0.95
	local done = { evening = evening, no_trip = noTrip, accuracy = accurate }
	local list = {}
	for _, goal in GOALS do
		table.insert(list, {
			id = goal.id,
			title = goal.title,
			detail = goal.detail,
			done = done[goal.id] == true,
		})
	end
	return list
end

-- Hindsight: each hour runs at available MW when that beats staying offline.
function Career.perfectProfit(prices: { number }): number
	local mods = Modifiers.identity()
	local ambient = Config.Plant.DefaultAmbientF
	local available = PlantModel.availableMW(ambient, 0, mods)
	local previous = 0
	local total = 0
	local hours = Config.Round.MarketHours
	for hour = 1, hours do
		local price = prices[hour]
		if typeof(price) ~= "number" or price < 0 then
			price = Config.Market.PriceFloorPerMwh
		end
		local function run(mw: number, hold: boolean): number
			local result = PlantModel.simulateHour({
				previousMW = previous,
				scheduledMW = mw,
				tripped = false,
				startupHoursRemaining = 0,
				ambientF = ambient,
				capacityDerateFraction = 0,
				pricePerMwh = price,
				holdSetpoint = hold,
				modifiers = mods,
			})
			return result.profit
		end
		local hold = hour == 1
		local atFull = run(available, hold)
		local offline = run(0, hold)
		local choose = if atFull >= offline then available else 0
		local result = PlantModel.simulateHour({
			previousMW = previous,
			scheduledMW = choose,
			tripped = false,
			startupHoursRemaining = 0,
			ambientF = ambient,
			capacityDerateFraction = 0,
			pricePerMwh = price,
			holdSetpoint = hold,
			modifiers = mods,
		})
		total = total + result.profit
		previous = result.outputMW
	end
	return total
end

function Career.grade(profit: number, perfect: number): string
	if perfect <= 0 then
		if profit > 0 then
			return "A"
		end
		return "F"
	end
	local ratio = profit / perfect
	if ratio >= 0.9 then
		return "A"
	end
	if ratio >= 0.75 then
		return "B"
	end
	if ratio >= 0.55 then
		return "C"
	end
	if ratio >= 0.35 then
		return "D"
	end
	return "F"
end

function Career.tip(facts: DayFacts): string
	if facts.hadTrip and facts.hotRestart then
		return "A hot restart is faster, and a repeat trip is still possible. Investigating first avoids that."
	end
	if facts.hadTrip then
		return "The trip took the unit to 0 MW. Those restart hours are lost revenue."
	end
	if facts.rodeDerate and not facts.swappedFilter then
		return "The filter derate cut megawatts. Swapping it is about one hour offline, then full output."
	end
	if facts.eveningMwh < 900 then
		return "The evening price is the valuable part of the day. A higher output level there captures it."
	end
	return "The offer is already in when the price spikes. Compare the real-time price with the plan."
end

local TEASES = {
	{
		id = "heat",
		text = "Tomorrow's forecast: a heat wave is possible. Inlet air may cut capacity.",
	},
	{
		id = "cold",
		text = "Tomorrow's forecast: a cooler night. Fuel per megawatt should ease.",
	},
	{
		id = "calm",
		text = "Tomorrow's forecast: a calm grid. The plan you set is the whole job.",
	},
	{
		id = "spike",
		text = "Tomorrow's forecast: the evening price looks firmer than today.",
	},
}

function Career.tease(seed: number): { id: string, text: string }
	local index = math.abs(math.floor(seed)) % #TEASES + 1
	return TEASES[index]
end

function Career.applyTease(prices: { number }, teaseId: string): { number }
	local nextPrices = table.create(#prices, 0)
	for hour, price in prices do
		local value = price
		if teaseId == "heat" and hour >= 13 and hour <= 18 then
			value = price * 1.08
		elseif teaseId == "cold" and hour <= 6 then
			value = math.max(Config.Market.PriceFloorPerMwh, price * 0.94)
		elseif teaseId == "spike" and hour >= 19 and hour <= 22 then
			value = price + 12
		end
		nextPrices[hour] = value
	end
	return nextPrices
end

local function earned(stats: Stats, facts: DayFacts, newBest: boolean, rankId: string): { string }
	local have = stats.achievements
	local ids = {}
	local function grant(id: string, ok: boolean)
		if ok and have[id] ~= true then
			table.insert(ids, id)
		end
	end
	grant("first_day", facts.fullDay)
	grant("green_day", facts.fullDay and facts.profit > 0)
	grant("personal_best", newBest)
	grant("quiet_shift", facts.quiet and not facts.hadTrip)
	grant("investigated", facts.investigated)
	grant("swapped_filter", facts.swappedFilter)
	grant("no_outage", facts.fullDay and not facts.hadTrip)
	grant("evening_peak", facts.eveningMwh >= 900)
	grant("spike_online", facts.onlineDuringSpike)
	grant("accurate", facts.captureHours >= 1 and facts.captureRate >= 0.95)
	grant("five_days", stats.daysPlayed >= 5)
	grant("ten_days", stats.daysPlayed >= 10)
	grant(
		"rank_operator",
		rankId == "operator" or rankId == "lead" or rankId == "cro" or rankId == "supervisor" or rankId == "manager"
	)
	grant("rank_lead", rankId == "lead" or rankId == "cro" or rankId == "supervisor" or rankId == "manager")
	grant("rank_cro", rankId == "cro" or rankId == "supervisor" or rankId == "manager")
	grant("lifetime_1m", stats.lifetimeEarnings >= 1000000)
	grant("afternoon_max", facts.afternoonMax == true)
	grant("offline_overnight", facts.offlineOvernight == true)
	return ids
end

export type DayResult = {
	stats: Stats,
	xpGain: number,
	newAchievements: { string },
	rankedUp: boolean,
	previousRank: string,
	rank: Rank,
	grade: string,
	tip: string,
	perfect: number,
	goals: { GoalView },
}

function Career.applyDay(stats: Stats, facts: DayFacts): DayResult
	local previous = Career.rankFor(stats.xp)
	local perfect = Career.perfectProfit(facts.prices)
	local grade = if facts.fullDay then Career.grade(facts.profit, perfect) else "F"
	local goals = Career.scoreGoals(facts)
	local xpGain = 0
	if facts.fullDay then
		xpGain = xpGain + 50
		if facts.profit > 0 then
			xpGain = xpGain + 25
		end
		if grade == "A" then
			xpGain = xpGain + 40
		elseif grade == "B" then
			xpGain = xpGain + 20
		elseif grade == "C" then
			xpGain = xpGain + 10
		end
		if not facts.hadTrip then
			xpGain = xpGain + 25
			stats.tripsAvoided = stats.tripsAvoided + 1
		end
		if facts.quiet then
			xpGain = xpGain + 15
		end
		stats.daysPlayed = stats.daysPlayed + 1
		if facts.profit > 0 then
			stats.lifetimeEarnings = stats.lifetimeEarnings + facts.profit
		end
		if facts.captureRate > stats.bestCaptureRate then
			stats.bestCaptureRate = facts.captureRate
		end
	end
	local goalCount = 0
	for _, goal in goals do
		if goal.done then
			goalCount = goalCount + 1
		end
	end
	xpGain = xpGain + goalCount * 35
	local newBest = facts.fullDay and facts.profit > stats.bestDayProfit and facts.profit > 0
	if newBest then
		stats.bestDayProfit = facts.profit
		xpGain = xpGain + 40
	end
	stats.xp = stats.xp + xpGain
	local rank = Career.rankFor(stats.xp)
	local fresh = earned(stats, facts, newBest, rank.id)
	for _, id in fresh do
		stats.achievements[id] = true
	end
	return {
		stats = stats,
		xpGain = xpGain,
		newAchievements = fresh,
		rankedUp = rank.id ~= previous.id,
		previousRank = previous.name,
		rank = rank,
		grade = grade,
		tip = Career.tip(facts),
		perfect = perfect,
		goals = goals,
	}
end

return Career

--!strict
-- What an untouched player runs.
-- Naive bids Medium every hour and ignores the day. The day-ahead window
-- does not leave that plan in place.
-- Days 1–3 submit the block suggestion. From day 4, an empty bid submits
-- an auto plan: each day-part is softened, in real MW, until its forecast
-- margin is as close as possible to AUTO_PLAN_EFFICIENCY times the suggestion.
-- A profitable suggestion is never replaced by a block that projects a loss.

local Config = require(script.Parent:WaitForChild("Config"))
local DayType = require(script.Parent:WaitForChild("DayType"))
local Format = require(script.Parent:WaitForChild("Format"))
local Modifiers = require(script.Parent:WaitForChild("Modifiers"))
local PlantModel = require(script.Parent:WaitForChild("PlantModel"))
local Strings = require(script.Parent:WaitForChild("Strings"))

local BidPlan = {}

export type Close = {
	schedule: { number },
	kind: string,
	gap: number,
}

function BidPlan.naiveSchedule(): { number }
	return table.create(Config.Round.MarketHours, Config.Plant.BlockMediumMW)
end

function BidPlan.contextFor(day: DayType.Kind): PlantModel.BlockContext
	return {
		fuelMultiplier = day.fuelMultiplier,
		floorForHour = function(hour: number): number?
			return DayType.floor(day, hour)
		end,
		capForHour = function(hour: number): number?
			return DayType.cap(day, hour)
		end,
	}
end

function BidPlan.suggestedSchedule(prices: { number }, day: DayType.Kind?): { number }
	local kind = if day ~= nil then day else DayType.get("ordinary")
	return PlantModel.scheduleFromBlocks(PlantModel.recommendBlocks(prices, BidPlan.contextFor(kind)))
end

local function priced(day: DayType.Kind, prices: { number }, hour: number): number
	local price = prices[hour]
	if typeof(price) ~= "number" then
		price = 0
	end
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

local function blockProfit(
	day: DayType.Kind,
	prices: { number },
	firstHour: number,
	lastHour: number,
	mw: number
): number
	local mods = Modifiers.identity()
	if day.fuelMultiplier > 0 then
		mods.fuelPriceMultiplier = day.fuelMultiplier
	end
	local total = 0
	for hour = firstHour, lastHour do
		local result = PlantModel.simulateHour({
			previousMW = mw,
			scheduledMW = mw,
			tripped = false,
			startupHoursRemaining = 0,
			ambientF = Config.Plant.DefaultAmbientF,
			capacityDerateFraction = 0,
			pricePerMwh = priced(day, prices, hour),
			holdSetpoint = true,
			modifiers = mods,
		})
		total = total + result.profit
	end
	return total
end

function BidPlan.forecastMargin(schedule: { number }, prices: { number }, day: DayType.Kind?): number
	local kind = if day ~= nil then day else DayType.get("ordinary")
	local total = 0
	for _, block in PlantModel.blocks() do
		local mw = schedule[block.firstHour] or 0
		total = total + blockProfit(kind, prices, block.firstHour, block.lastHour, mw)
	end
	return total
end

-- Soften each suggested block toward AUTO_PLAN_EFFICIENCY of its forecast margin.
-- Off is $0. Steps are 10 MW, never above the suggestion, and never below
-- minimum load except Off. A profitable suggestion cannot be replaced by a loss.
function BidPlan.autoSchedule(prices: { number }, day: DayType.Kind?): { number }
	local kind = if day ~= nil then day else DayType.get("ordinary")
	local suggested = BidPlan.suggestedSchedule(prices, kind)
	local schedule = table.clone(suggested)
	local efficiency = Config.AUTO_PLAN_EFFICIENCY
	if typeof(efficiency) ~= "number" or efficiency <= 0 or efficiency > 1 then
		efficiency = 0.85
	end
	local minLoad = Config.Plant.MinimumLoadMW
	for _, block in PlantModel.blocks() do
		local suggestedMw = suggested[block.firstHour] or 0
		local suggestedProfit = blockProfit(kind, prices, block.firstHour, block.lastHour, suggestedMw)
		if suggestedProfit <= 0.5 or suggestedMw <= 0.5 then
			continue
		end
		local target = efficiency * suggestedProfit
		local bestMw = suggestedMw
		local bestDistance = math.abs(suggestedProfit - target)
		local function consider(mw: number)
			local profit = if mw <= 0.5 then 0 else blockProfit(kind, prices, block.firstHour, block.lastHour, mw)
			if profit < -0.5 then
				return
			end
			local distance = math.abs(profit - target)
			if distance + 0.01 < bestDistance then
				bestDistance = distance
				bestMw = mw
			end
		end
		consider(0)
		local mw = minLoad
		while mw < suggestedMw - 0.1 do
			consider(mw)
			mw = mw + 10
		end
		for hour = block.firstHour, block.lastHour do
			schedule[hour] = bestMw
		end
	end
	return schedule
end

function BidPlan.noticeText(kind: string, gap: number): string
	if kind == "suggested" then
		return Strings.Notice.suggested
	end
	if kind == "auto" then
		local dollars = if typeof(gap) == "number" and gap > 0 then gap else 0
		return string.format(Strings.Notice.auto, Format.money(dollars))
	end
	return ""
end

function BidPlan.atWindowClose(
	submitted: boolean,
	current: { number },
	suggested: { number },
	completedDays: number?,
	prices: { number }?,
	day: DayType.Kind?
): Close
	if submitted then
		return { schedule = current, kind = "player", gap = 0 }
	end
	local completed = if typeof(completedDays) == "number" then completedDays else 0
	if DayType.onboarding(completed) or prices == nil then
		return { schedule = suggested, kind = "suggested", gap = 0 }
	end
	local auto = BidPlan.autoSchedule(prices, day)
	local kindDay = if day ~= nil then day else DayType.get("ordinary")
	local gap = BidPlan.forecastMargin(suggested, prices, kindDay) - BidPlan.forecastMargin(auto, prices, kindDay)
	if gap < 0 then
		gap = 0
	end
	return { schedule = auto, kind = "auto", gap = gap }
end

-- A forecast margin below $0.50 is a loss. $0 is a scratch and stays quiet.
function BidPlan.lossWarning(margin: number): string?
	if typeof(margin) ~= "number" or margin >= -0.5 then
		return nil
	end
	return Strings.Warn.word .. "  " .. string.format(Strings.Warn.sub, Format.money(margin))
end

return BidPlan

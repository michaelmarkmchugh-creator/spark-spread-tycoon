--!strict
-- What an untouched player runs.
-- Naive bids Medium every hour and ignores the day. The day-ahead window
-- does not leave that plan in place. If the player never submits, the close
-- submits the block suggestion for that day type.

local Config = require(script.Parent:WaitForChild("Config"))
local DayType = require(script.Parent:WaitForChild("DayType"))
local Format = require(script.Parent:WaitForChild("Format"))
local PlantModel = require(script.Parent:WaitForChild("PlantModel"))
local Strings = require(script.Parent:WaitForChild("Strings"))

local BidPlan = {}

export type Close = {
	schedule: { number },
	usedSuggestion: boolean,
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

function BidPlan.atWindowClose(submitted: boolean, current: { number }, suggested: { number }): Close
	if submitted then
		return { schedule = current, usedSuggestion = false }
	end
	return { schedule = suggested, usedSuggestion = true }
end

-- A forecast margin below $0.50 is a loss. $0 is a scratch and stays quiet.
function BidPlan.lossWarning(margin: number): string?
	if typeof(margin) ~= "number" or margin >= -0.5 then
		return nil
	end
	return Strings.Warn.word .. "  " .. string.format(Strings.Warn.sub, Format.money(margin))
end

return BidPlan

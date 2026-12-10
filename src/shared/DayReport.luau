--!strict
-- End-of-day lines derived from the hours that actually cleared.
-- The grade sentence matches Career.grade bands. The tip is one change, not a lecture.

local Format = require(script.Parent:WaitForChild("Format"))
local Strings = require(script.Parent:WaitForChild("Strings"))

local DayReport = {}

export type Review = {
	gradeLine: string,
	bestCall: string,
	tryTomorrow: string,
	dayNote: string,
	price: { number },
	output: { number },
	profit: { number },
}

-- One line when the day type explains a loss or a large win. An ordinary day stays quiet.
function DayReport.dayNote(dayId: string, profit: number): string
	if dayId == "gas" and profit < 0 then
		return Strings.Report.gasLoss
	end
	if dayId == "wind" and profit < 0 then
		return Strings.Report.windLoss
	end
	if dayId == "shoulder" and profit < 0 then
		return Strings.Report.shoulderLoss
	end
	if dayId == "heat" and profit >= 140000 then
		return Strings.Report.heatWin
	end
	if dayId == "emergency" and profit >= 120000 then
		return Strings.Report.emergencyWin
	end
	return ""
end

function DayReport.gradeLine(grade: string): string
	if grade == "A" then
		return Strings.Grade.A
	end
	if grade == "B" then
		return Strings.Grade.B
	end
	if grade == "C" then
		return Strings.Grade.C
	end
	if grade == "D" then
		return Strings.Grade.D
	end
	if grade == "F" then
		return Strings.Grade.F
	end
	return Strings.Grade.none
end

local function hourProfit(cumulative: { number }, hour: number): number
	local now = cumulative[hour]
	if typeof(now) ~= "number" or now <= -0.5 and now >= -1.5 then
		return 0
	end
	local prev = 0
	if hour > 1 then
		local earlier = cumulative[hour - 1]
		if typeof(earlier) == "number" and not (earlier <= -0.5 and earlier >= -1.5) then
			prev = earlier
		end
	end
	return now - prev
end

function DayReport.review(grade: string, prices: { number }, output: { number }, cumulative: { number }): Review
	local priceBars = table.create(24, 0)
	local outputBars = table.create(24, 0)
	local profitBars = table.create(24, 0)
	local bestHour = 0
	local bestProfit = 0
	local worstHour = 0
	local worstProfit = 0
	local missedHour = 0
	local missedPrice = 0
	for hour = 1, 24 do
		local price = prices[hour]
		local mw = output[hour]
		local earned = hourProfit(cumulative, hour)
		priceBars[hour] = if typeof(price) == "number" and price > 0 then price else 0
		outputBars[hour] = if typeof(mw) == "number" and mw > 0 then mw else 0
		profitBars[hour] = earned
		if typeof(mw) == "number" and mw > 0 and earned > bestProfit then
			bestProfit = earned
			bestHour = hour
		end
		if typeof(mw) == "number" and mw > 0 and earned < worstProfit then
			worstProfit = earned
			worstHour = hour
		end
		if typeof(price) == "number" and price > missedPrice and (typeof(mw) ~= "number" or mw < 120) then
			missedPrice = price
			missedHour = hour
		end
	end
	local bestCall = Strings.Report.bestNone
	if bestHour > 0 then
		bestCall = string.format(
			Strings.Report.best,
			bestHour,
			Format.money(bestProfit),
			math.floor(outputBars[bestHour] + 0.5)
		)
	end
	local tryTomorrow = Strings.Report.tryKeep
	if worstHour > 0 and worstProfit < -1 then
		tryTomorrow = string.format(Strings.Report.tryOff, worstHour, Format.money(math.abs(worstProfit)))
	elseif missedHour > 0 and missedPrice >= 60 then
		tryTomorrow = string.format(
			Strings.Report.tryThin,
			missedHour,
			Format.money(missedPrice),
			math.floor(outputBars[missedHour] + 0.5)
		)
	end
	return {
		gradeLine = DayReport.gradeLine(grade),
		bestCall = bestCall,
		tryTomorrow = tryTomorrow,
		dayNote = "",
		price = priceBars,
		output = outputBars,
		profit = profitBars,
	}
end

return DayReport

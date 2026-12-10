--!strict
-- Defensive fields for the faceplate snapshot.
-- A brand-new player has no personal best yet. Comparing that nil with a
-- number used to abort the whole push, so the client stayed on Standby.

local Progression = require(script.Parent:WaitForChild("Progression"))

local HmiSnapshot = {}

export type Today = {
	personal_best: boolean,
	no_outage: boolean,
	afternoon_max: boolean,
	offline_overnight: boolean,
	accurate: boolean,
	five_days: boolean,
}

function HmiSnapshot.num(value: any, fallback: number): number
	if typeof(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge then
		return value
	end
	return fallback
end

function HmiSnapshot.field(name: string, make: () -> any, fallback: any): any
	local ok, value = pcall(make)
	if not ok then
		warn(string.format("[Spark Spread] HMI field %s skipped: %s", name, tostring(value)))
		return fallback
	end
	if value == nil then
		return fallback
	end
	return value
end

-- Day 1 has no saved best. Nil must not be compared with a number.
function HmiSnapshot.goalsToday(run: any): Today
	local record = if typeof(run) == "table" then run else {}
	local schedule = if typeof(record.schedule) == "table" then record.schedule else {}
	local output = if typeof(record.outputByHour) == "table" then record.outputByHour else {}
	local best = HmiSnapshot.num(record.bestProfit, 0)
	local profit = HmiSnapshot.num(record.profit, 0)
	local captureHours = HmiSnapshot.num(record.captureHours, 0)
	local captureSum = HmiSnapshot.num(record.captureSum, 0)
	local days = HmiSnapshot.num(record.daysPlayed, 0)
	local full = record.fullDay == true
	local rate = if captureHours > 0 then captureSum / captureHours else 0
	local phase = if typeof(record.phase) == "string" then record.phase else "DayAhead"
	local started = phase == "RealTime" or phase == "Summary"
	return {
		personal_best = started and best > 0 and profit > best,
		no_outage = phase == "Summary" and full and record.hadTrip ~= true,
		afternoon_max = Progression.afternoonMax(schedule, output),
		offline_overnight = Progression.offlineOvernight(schedule, profit, full),
		accurate = full and captureHours > 0 and rate >= 0.95,
		five_days = days >= 5,
	}
end

-- The fields a fresh profile can leave unset. Used by the server snapshot
-- and by the day-1 test. A throwing field becomes its fallback.
function HmiSnapshot.fromRun(run: any): { [string]: any }
	local record = if typeof(run) == "table" then run else {}
	local goals = HmiSnapshot.field("goals", function()
		return Progression.view(record.achievements, HmiSnapshot.goalsToday(record))
	end, {})
	local best = HmiSnapshot.field("bestProfit", function()
		return HmiSnapshot.num(record.bestProfit, -1)
	end, -1)
	return {
		phase = if typeof(record.phase) == "string" then record.phase else "DayAhead",
		roundsCompleted = HmiSnapshot.num(record.roundsCompleted, 0),
		profit = HmiSnapshot.num(record.profit, 0),
		bestProfit = best,
		xp = HmiSnapshot.num(record.xp, 0),
		daysPlayed = HmiSnapshot.num(record.daysPlayed, 0),
		captureHours = HmiSnapshot.num(record.captureHours, 0),
		captureSum = HmiSnapshot.num(record.captureSum, 0),
		outputMW = HmiSnapshot.num(record.outputMW, 0),
		rankName = if typeof(record.rankName) == "string" and record.rankName ~= ""
			then record.rankName
			else "Trainee Operator",
		dayWord = if typeof(record.dayWord) == "string" and record.dayWord ~= "" then record.dayWord else "Ordinary",
		daySubline = if typeof(record.daySubline) == "string" then record.daySubline else "",
		autoNotice = if typeof(record.autoNotice) == "string" then record.autoNotice else "",
		autoPlanDay = HmiSnapshot.num(record.autoPlanDay, 0),
		autoPlanGap = HmiSnapshot.num(record.autoPlanGap, 0),
		dayGrade = if typeof(record.dayGrade) == "string" then record.dayGrade else "",
		dayTip = if typeof(record.dayTip) == "string" then record.dayTip else "",
		dayPerfect = HmiSnapshot.num(record.dayPerfect, 0),
		dayXp = HmiSnapshot.num(record.dayXp, 0),
		goals = goals,
		achievements = if typeof(record.achievements) == "table" then record.achievements else {},
		schedule = if typeof(record.schedule) == "table" then record.schedule else {},
		outputByHour = if typeof(record.outputByHour) == "table" then record.outputByHour else {},
		tutorial = record.tutorialSeen ~= true,
		fullDay = record.fullDay == true,
		quietShift = record.quietShift == true and record.hadTrip ~= true,
		rankedUp = record.rankedUp == true,
	}
end

return HmiSnapshot

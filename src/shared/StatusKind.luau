--!strict
-- The word on the status bar. A word is never color alone.
-- Day-ahead and hour 0 are standby. A trip beats a derate. A restart beats both.

local Config = require(script.Parent:WaitForChild("Config"))

local StatusKind = {}

export type Input = {
	phase: string,
	hourIndex: number,
	outputMW: number,
	scheduledMW: { number },
	tripped: boolean,
	startupHoursRemaining: number,
	derate: number,
	filterChoice: string,
	tripChoice: string?,
}

function StatusKind.kind(input: Input): string
	if input.tripped then
		return "tripped"
	end
	if input.derate > 0.01 or input.filterChoice == "RunDerated" then
		return "derated"
	end
	if input.phase == "RealTime" and input.outputMW <= 0 then
		if input.startupHoursRemaining > 0 and input.tripChoice ~= nil and input.tripChoice ~= "" then
			return "restarting"
		end
		local offered = input.scheduledMW[math.clamp(input.hourIndex, 1, Config.Round.MarketHours)] or 0
		if offered > 0 or input.startupHoursRemaining > 0 then
			return "starting"
		end
		return "off"
	end
	if input.startupHoursRemaining > 0 then
		if input.tripChoice == nil or input.tripChoice == "" then
			return "starting"
		end
		return "restarting"
	end
	if input.phase == "DayAhead" or input.phase == "Boot" or input.hourIndex < 1 then
		return "standby"
	end
	if input.phase ~= "RealTime" then
		local anyMw = false
		for hour = 1, Config.Round.MarketHours do
			if (input.scheduledMW[hour] or 0) > 0 then
				anyMw = true
				break
			end
		end
		return if anyMw then "running" else "off"
	end
	return "running"
end

return StatusKind

--!strict
-- Which hours still take an offer. Cleared hours and a closed day do not.

local Config = require(script.Parent:WaitForChild("Config"))

local OfferWindow = {}

function OfferWindow.canEdit(phase: string, hourIndex: number, hour: number): boolean
	if phase == "Summary" or phase == "Boot" then
		return false
	end
	if hour < 1 or hour > Config.Round.MarketHours then
		return false
	end
	if phase == "RealTime" and hour <= hourIndex then
		return false
	end
	return true
end

function OfferWindow.openHours(phase: string, hourIndex: number): number
	local count = 0
	for hour = 1, Config.Round.MarketHours do
		if OfferWindow.canEdit(phase, hourIndex, hour) then
			count = count + 1
		end
	end
	return count
end

return OfferWindow

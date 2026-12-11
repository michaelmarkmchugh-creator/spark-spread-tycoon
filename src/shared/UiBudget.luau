--!strict
-- What the client should bother redrawing.
-- A closed faceplate and an unchanged console string do no work.

local UiBudget = {}

function UiBudget.tickFlow(faceVisible: boolean, trainVisible: boolean): boolean
	return faceVisible == true and trainVisible == true
end

function UiBudget.tickProfit(faceVisible: boolean, shown: number, target: number): boolean
	if faceVisible ~= true then
		return false
	end
	if shown ~= shown or target ~= target then
		return false
	end
	return math.abs(shown - target) > 0.5
end

function UiBudget.changed(current: string, nextText: string): boolean
	return current ~= nextText
end

return UiBudget

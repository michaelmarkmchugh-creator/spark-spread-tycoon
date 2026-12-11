--!strict
-- Variant A is the faceplate with the short plant train and the trend strips.
-- Variant B is an optional process graphic. It starts off.
-- Draft: the boxes stand in for the B mockup until Mike compares them.

local ViewMode = {}

function ViewMode.trainHeight(advanced: boolean): number
	if advanced then
		return 220
	end
	return 64
end

function ViewMode.showsTrendStrips(advanced: boolean, wide: boolean): boolean
	return not advanced and wide
end

function ViewMode.showsTrendLine(advanced: boolean, wide: boolean): boolean
	return not advanced and not wide
end

return ViewMode

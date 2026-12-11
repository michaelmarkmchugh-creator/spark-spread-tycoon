--!strict
-- One contextual hint at a time. Each id shows once, then stays dismissed.
-- The tutorial coach takes the first day. These start after that.

local Strings = require(script.Parent:WaitForChild("Strings"))

local FirstHint = {}

export type Hint = {
	id: string,
	text: string,
}

export type Moment = {
	dayId: string,
	price: number,
	derated: boolean,
	tripped: boolean,
	tutorialOpen: boolean,
}

local ORDER = { "dayType", "negative", "derate", "trip" }

local TEXT: { [string]: string } = {
	dayType = Strings.Hint.dayType,
	negative = Strings.Hint.negative,
	derate = Strings.Hint.derate,
	trip = Strings.Hint.trip,
}

function FirstHint.known(id: string): boolean
	return TEXT[id] ~= nil
end

function FirstHint.pick(seen: { string }?, moment: Moment): Hint?
	if moment.tutorialOpen then
		return nil
	end
	local have: { [string]: boolean } = {}
	if typeof(seen) == "table" then
		for _, id in seen do
			if typeof(id) == "string" then
				have[id] = true
			end
		end
	end
	for _, id in ORDER do
		if not have[id] then
			local show = false
			if id == "dayType" then
				show = moment.dayId ~= "" and moment.dayId ~= "ordinary"
			elseif id == "negative" then
				show = moment.price < 0
			elseif id == "derate" then
				show = moment.derated
			elseif id == "trip" then
				show = moment.tripped
			end
			if show then
				return { id = id, text = TEXT[id] }
			end
		end
	end
	return nil
end

return FirstHint

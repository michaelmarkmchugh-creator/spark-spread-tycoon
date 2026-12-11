--!strict
-- The kind of market day. No new screens. The morning ticker says which one
-- it is, and the forecast is the one the player bids against.

local Format = require(script.Parent:WaitForChild("Format"))
local Strings = require(script.Parent:WaitForChild("Strings"))

local DayType = {}

export type Kind = {
	id: string,
	word: string,
	subline: string,
	fuelMultiplier: number,
}

local ORDER = { "ordinary", "heat", "shoulder", "gas", "wind", "emergency" }

local function kind(id: string, word: string, subline: string, fuel: number): Kind
	return {
		id = id,
		word = word,
		subline = subline,
		fuelMultiplier = fuel,
	}
end

local BY_ID: { [string]: Kind } = {
	ordinary = kind("ordinary", Strings.Day.ordinaryWord, Strings.Day.ordinarySub, 1),
	heat = kind("heat", Strings.Day.heatWord, Strings.Day.heatSub, 1),
	shoulder = kind("shoulder", Strings.Day.shoulderWord, Strings.Day.shoulderSub, 1),
	gas = kind("gas", Strings.Day.gasWord, Strings.Day.gasSub, 1.6),
	wind = kind("wind", Strings.Day.windWord, Strings.Day.windSub, 1),
	emergency = kind("emergency", Strings.Day.emergencyWord, Strings.Day.emergencySub, 1),
}

function DayType.ids(): { string }
	return ORDER
end

function DayType.get(id: string): Kind
	return BY_ID[id] or BY_ID.ordinary
end

-- The first three finished-day counts (0, 1, 2) stay on Ordinary or Heat wave.
function DayType.onboarding(completedDays: number): boolean
	return completedDays < 3
end

function DayType.roll(rng: () -> number, completedDays: number): Kind
	local pool = if DayType.onboarding(completedDays) then { "ordinary", "heat" } else ORDER
	local index = math.clamp(math.floor(rng() * #pool) + 1, 1, #pool)
	return DayType.get(pool[index])
end

-- One shared market. The least experienced player on the server sets the pool,
-- so a new player is not dropped into a gas spike beside a veteran.
function DayType.earliest(completed: { number }): number
	if #completed == 0 then
		return 0
	end
	local least = completed[1]
	for index = 2, #completed do
		if completed[index] < least then
			least = completed[index]
		end
	end
	return least
end

function DayType.shape(day: Kind, forecast: { number }): { number }
	local hours = #forecast
	local shaped = table.create(hours, 0)
	for hour = 1, hours do
		shaped[hour] = forecast[hour] or 0
	end
	if day.id == "heat" then
		for hour = 13, 18 do
			shaped[hour] = Format.round(shaped[hour] * 1.35 + 30, 2)
		end
	elseif day.id == "shoulder" then
		for hour = 1, hours do
			shaped[hour] = Format.round(46 + (shaped[hour] - 46) * 0.35, 2)
		end
	elseif day.id == "wind" then
		local night = { -28, -22, -35, -18, -12, -8 }
		for hour = 1, 6 do
			shaped[hour] = night[hour]
		end
	elseif day.id == "emergency" then
		shaped[15] = 250
	end
	return shaped
end

function DayType.floor(day: Kind, hour: number): number?
	if day.id == "wind" and hour >= 1 and hour <= 6 then
		return -80
	end
	return nil
end

function DayType.cap(day: Kind, hour: number): number?
	if day.id == "emergency" and hour == 15 then
		return 250
	end
	return nil
end

return DayType

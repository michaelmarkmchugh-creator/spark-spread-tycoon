--!strict
-- Checks on every client remote before the server changes a run.
-- Profit, output, grades, and XP are never fields a client can set.
-- The server computes those from the plant model.

local PlantModel = require(script.Parent:WaitForChild("PlantModel"))

local RemoteGuard = {}

RemoteGuard.MaxPerSecond = 40
RemoteGuard.MaxText = 64

export type Bucket = { t: number, n: number }

export type ScheduleCommand =
	{ kind: "blocks", levels: { [string]: string } }
	| { kind: "preset", preset: string }
	| { kind: "hour", hour: number, mw: number }

export type ResponseCommand = { scenarioId: string, responseId: string }

local function finite(value: any): number?
	if typeof(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return nil
	end
	return value
end

local function shortText(value: any): string?
	if typeof(value) ~= "string" then
		return nil
	end
	if #value < 1 or #value > RemoteGuard.MaxText then
		return nil
	end
	return value
end

function RemoteGuard.takeToken(now: number, bucket: Bucket?, limit: number): (boolean, Bucket?)
	local clock = finite(now)
	local cap = finite(limit)
	if clock == nil or cap == nil or cap < 1 then
		return false, bucket
	end
	if bucket == nil or clock - bucket.t > 1 then
		return true, { t = clock, n = 1 }
	end
	local count = bucket.n + 1
	local nextBucket = { t = bucket.t, n = count }
	return count <= cap, nextBucket
end

function RemoteGuard.schedule(payload: any): ScheduleCommand?
	if typeof(payload) ~= "table" or typeof(payload.kind) ~= "string" then
		return nil
	end
	if payload.kind == "blocks" then
		if typeof(payload.levels) ~= "table" then
			return nil
		end
		local levels: { [string]: string } = {}
		for _, block in PlantModel.blocks() do
			local level = shortText(payload.levels[block.id])
			if level == nil or PlantModel.levelMW(level) == nil then
				return nil
			end
			levels[block.id] = level
		end
		return { kind = "blocks", levels = levels }
	end
	if payload.kind == "preset" then
		local name = shortText(payload.preset)
		if name == nil or PlantModel.presetSchedule(name) == nil then
			return nil
		end
		return { kind = "preset", preset = name }
	end
	if payload.kind ~= "hour" then
		return nil
	end
	local hour = finite(payload.hour)
	local mw = finite(payload.mw)
	if hour == nil or mw == nil then
		return nil
	end
	hour = math.floor(hour)
	if hour < 1 or hour > 24 then
		return nil
	end
	return { kind = "hour", hour = hour, mw = mw }
end

function RemoteGuard.response(payload: any): ResponseCommand?
	if typeof(payload) ~= "table" then
		return nil
	end
	local scenarioId = shortText(payload.scenarioId)
	local responseId = shortText(payload.responseId)
	if scenarioId == nil or responseId == nil then
		return nil
	end
	return { scenarioId = scenarioId, responseId = responseId }
end

function RemoteGuard.debug(payload: any, allowed: boolean): string?
	if allowed ~= true or typeof(payload) ~= "table" then
		return nil
	end
	return shortText(payload.scenarioId)
end

function RemoteGuard.advance(phase: string): boolean
	return phase == "Summary"
end

return RemoteGuard

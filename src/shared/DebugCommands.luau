--!strict
-- Studio chat commands. Parsing is pure so it can be tested; the server
-- decides whether the caller is allowed to run them.

local Scenarios = require(script.Parent:WaitForChild("Scenarios"))

local DebugCommands = {}

export type Parsed = {
	kind: string,
	scenarioId: string?,
	timeScale: number?,
	notice: string?,
}

function DebugCommands.parse(message: string): Parsed?
	if typeof(message) ~= "string" then
		return nil
	end
	local text = string.lower(message)
	text = string.gsub(text, "^%s+", "")
	text = string.gsub(text, "%s+$", "")
	if text == "" or string.sub(text, 1, 1) ~= "/" then
		return nil
	end
	if text == "/skip" then
		return { kind = "skip" }
	end
	if text == "/tutorial" then
		return { kind = "tutorial" }
	end
	local scaleText = string.match(text, "^/timescale%s+([%d%.]+)$")
	if scaleText then
		local scale = tonumber(scaleText)
		if scale and scale >= 1 and scale <= 60 then
			return { kind = "timescale", timeScale = scale }
		end
		return { kind = "invalid", notice = "Use /timescale from 1 to 60. 1 is the real 15-minute day." }
	end
	local forceText = string.match(text, "^/force%s+([%w_]+)$")
	if forceText then
		local scenarioId = Scenarios.resolveId(forceText)
		if scenarioId then
			return { kind = "force", scenarioId = scenarioId }
		end
		return {
			kind = "invalid",
			notice = "Unknown event. Try /force filter, /force heat, or /force trip.",
		}
	end
	if text == "/force" or text == "/timescale" then
		return {
			kind = "invalid",
			notice = "Try /force filter, /force heat, /force trip, /skip, /tutorial, or /timescale 8.",
		}
	end
	return nil
end

return DebugCommands

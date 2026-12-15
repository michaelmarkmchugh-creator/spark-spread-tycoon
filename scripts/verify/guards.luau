-- Regression guards. One command locally and in CI:
-- lune run scripts/verify/guards.luau

local fs = require("@lune/fs")

local Guards = {}

function Guards.legacyChrome(hmi: string): string?
	if string.find(hmi, 'Name = "Trip"', 1, true) or string.find(hmi, 'trip.Name = "Trip"', 1, true) then
		return "The full-screen Trip frame is back. Use CriticalAlarm. Do not parent a Frame named Trip to the faceplate."
	end
	if string.find(hmi, "Unit status", 1, true) then
		return 'The legacy "Unit status" screen is back. The status word lives on the faceplate banner.'
	end
	if string.find(hmi, "faceStroke.Transparency = 1", 1, true) == nil then
		return "When the faceplate background is transparent, set faceStroke.Transparency = 1 so the topbar line does not return."
	end
	return nil
end

function Guards.boardMarkers(face: string): string?
	if string.find(face, "DesktopFlow", 1, true) == nil then
		return "Plant-train pipes need DesktopFlow dots. Do not replace the schematic with floating bars."
	end
	if string.find(face, '"12a"', 1, true) == nil then
		return "Each trend needs the 12a/6a/12p/6p/12a ticks. Do not drop the axis when resizing cards."
	end
	if string.find(face, "placeSteps", 1, true) == nil then
		return "Output vs bid must draw the plan with placeSteps, not a sentinel cliff."
	end
	return nil
end

function Guards.tutorial(gate: string, hmi: string): string?
	if string.find(gate, 'action == "looksGood"', 1, true) == nil then
		return "The bidding step must advance on looksGood with zero reviews. Do not require four level edits."
	end
	if string.find(gate, "function TutorialGate.completes", 1, true) == nil then
		return "Every tutorial step needs TutorialGate.completes so a step cannot wait on a random alarm."
	end
	if string.find(hmi, "TutorialPractice.resolve", 1, true) == nil then
		return "Step 5 must resolve TutorialPractice locally. Do not wait for a live UnitTrip."
	end
	return nil
end

function Guards.buttonFont(source: string, path: string): string?
	local index = 1
	while true do
		local _, finish = string.find(source, 'Instance.new("TextButton")', index, true)
		if finish == nil then
			break
		end
		local window = string.sub(source, finish, finish + 500)
		if string.find(window, "FontFace", 1, true) == nil then
			return path
				.. " creates a TextButton without FontFace. Use metalButton or set FontFace to Builder Sans (SANS / SANS_BOLD). Do not leave Enum.Font as the only face."
		end
		index = finish + 1
	end
	return nil
end

function Guards.statusWords(strings: string): string?
	if string.find(strings, 'starting = "STARTING"', 1, true) == nil then
		return 'Status words are uppercase. Use Strings.Status.starting = "STARTING" plus a subline, not a lowercase label.'
	end
	if string.find(strings, 'offDetail = "By plan · 0 MW"', 1, true) == nil then
		return "Offline copy needs the unit: By plan · 0 MW."
	end
	return nil
end

function Guards.bypass(hmi: string, config: string): string?
	if string.find(hmi, "if it holds", 1, true) then
		return "Do not lead the bypass button with the hold payoff. Show the failure: If it fails: about …, out for the day."
	end
	if string.find(hmi, "If it fails:", 1, true) == nil then
		return "Bypass must show the failure cost from Decisions.bypassFailureCost, in the sentence If it fails."
	end
	local repair = string.match(config, "BypassRepairDollars = (%d+)")
	if repair == nil or tonumber(repair) < 600000 then
		return "BypassRepairDollars must stay at least 650000 so bypass is not the dominant strategy. Check Decisions.bypassExpectedImpact against HotRestart."
	end
	return nil
end

local function fail(err: string?)
	if err ~= nil then
		error(err)
	end
end

fail(Guards.legacyChrome(fs.readFile("src/client/Hmi.luau")))
fail(Guards.boardMarkers(fs.readFile("src/client/DesktopFace.luau")))
fail(Guards.tutorial(fs.readFile("src/shared/TutorialGate.luau"), fs.readFile("src/client/Hmi.luau")))
fail(Guards.buttonFont(fs.readFile("src/client/Hmi.luau"), "src/client/Hmi.luau"))
fail(Guards.buttonFont(fs.readFile("src/client/DesktopFace.luau"), "src/client/DesktopFace.luau"))
fail(Guards.statusWords(fs.readFile("src/shared/Strings.luau")))
fail(Guards.bypass(fs.readFile("src/client/Hmi.luau"), fs.readFile("src/shared/Config.luau")))
print("guards ok")

return Guards

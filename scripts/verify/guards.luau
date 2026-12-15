-- Regression guards. One command locally and in CI:
-- lune run scripts/verify/guards.luau

local fs = require("@lune/fs")

local Guards = {}

function Guards.legacyChrome(hmi: string): string?
	if string.find(hmi, 'Name = "Trip"', 1, true) or string.find(hmi, 'trip.Name = "Trip"', 1, true) then
		return 'The full-screen Trip frame is back. Use CriticalAlarm. Do not parent a Frame named Trip to the faceplate.'
	end
	if string.find(hmi, "Unit status", 1, true) then
		return 'The legacy "Unit status" screen is back. The status word lives on the faceplate banner.'
	end
	if string.find(hmi, "faceStroke.Transparency = 1", 1, true) == nil then
		return "When the faceplate background is transparent, set faceStroke.Transparency = 1 so the topbar line does not return."
	end
	return nil
end

local function fail(err: string?)
	if err ~= nil then
		error(err)
	end
end

fail(Guards.legacyChrome(fs.readFile("src/client/Hmi.luau")))
print("guards ok")

return Guards

-- Show each guard failing on a real past mistake, then passing on HEAD.
-- lune run scripts/verify/prove-guards.luau

local fs = require("@lune/fs")
local process = require("@lune/process")
local Guards = require("./guards")

local function show(spec: string): string?
	local result = process.exec("git", { "show", spec })
	if not result.ok then
		return nil
	end
	return result.stdout
end

local function mustFail(label: string, err: string?)
	if err == nil then
		error(label .. " was accepted and should have been rejected")
	end
	print("old mistake rejected:", label)
	print("  ", err)
end

local function mustPass(label: string, err: string?)
	if err ~= nil then
		error(label .. " failed on HEAD: " .. err)
	end
	print("HEAD accepted:", label)
end

mustPass("legacy chrome", Guards.legacyChrome(fs.readFile("src/client/Hmi.luau")))
mustPass("board markers", Guards.boardMarkers(fs.readFile("src/client/DesktopFace.luau")))
mustPass("tutorial", Guards.tutorial(fs.readFile("src/shared/TutorialGate.luau"), fs.readFile("src/client/Hmi.luau")))
mustPass("button font", Guards.buttonFont(fs.readFile("src/client/Hmi.luau"), "src/client/Hmi.luau"))
mustPass("desktop font", Guards.buttonFont(fs.readFile("src/client/DesktopFace.luau"), "src/client/DesktopFace.luau"))
mustPass("status words", Guards.statusWords(fs.readFile("src/shared/Strings.luau")))
mustPass("bypass", Guards.bypass(fs.readFile("src/client/Hmi.luau"), fs.readFile("src/shared/Config.luau")))

local trip = show("3c71a8d:src/client/Hmi.luau")
if trip == nil then
	error("git show 3c71a8d:src/client/Hmi.luau failed. Fetch the history that contains the Trip frame.")
end
mustFail("3c71a8d Trip frame and missing face stroke", Guards.legacyChrome(trip))

local bareTrain = show("cb3333f:src/client/DesktopFace.luau")
if bareTrain == nil then
	error("git show cb3333f:src/client/DesktopFace.luau failed. Fetch the history from before the pipes.")
end
mustFail("cb3333f plant train before DesktopFlow", Guards.boardMarkers(bareTrain))

local oldGate = show("b1295d2^:src/shared/TutorialGate.luau")
local oldHmi = show("b1295d2^:src/client/Hmi.luau")
if oldGate == nil or oldHmi == nil then
	error("git show of the pre-practice tutorial failed. Fetch history through b1295d2.")
end
mustFail("tutorial before Looks good and the practice trip", Guards.tutorial(oldGate, oldHmi))

mustFail("3c71a8d TextButtons still on Gotham", Guards.buttonFont(trip, "src/client/Hmi.luau"))
local oldStrings = show("3c71a8d:src/shared/Strings.luau")
if oldStrings == nil then
	error("git show 3c71a8d:src/shared/Strings.luau failed")
end
mustFail("3c71a8d status copy before STARTING", Guards.statusWords(oldStrings))

local oldBypass = show("0496299:src/client/Hmi.luau")
local oldConfig = show("0496299:src/shared/Config.luau")
if oldBypass == nil or oldConfig == nil then
	error("git show 0496299 bypass files failed")
end
mustFail("0496299 bypass led with the hold payoff", Guards.bypass(oldBypass, oldConfig))

print("prove-guards ok")

--!strict
-- Headless boot check. Builds the place with Rojo, then boots the server
-- modules under Lune. A runtime write to Lighting.Technology fails here,
-- the same way it failed in the published TEST place.

local fs = require("@lune/fs")
local process = require("@lune/process")
local bench = require("./plant-count")

local worldSrc = fs.readFile("src/server/World.luau")
if string.find(worldSrc, "Lighting.Technology", 1, true) ~= nil then
	error("Lighting.Technology is not writable at runtime")
end

local project = fs.readFile("default.project.json")
if string.find(project, '"Technology": "Future"', 1, true) == nil then
	error("default.project.json must set Lighting.Technology to Future")
end
if string.find(project, '"StreamingEnabled": true', 1, true) == nil then
	error("default.project.json must enable streaming")
end

local place = (process.env.TMPDIR or "/tmp") .. "/sst-smoke.rbxl"
local built = process.exec("rojo", { "build", "-o", place }, { stdio = "inherit" })
if not built.ok then
	error("rojo build failed with code " .. tostring(built.code))
end
local info = fs.metadata(place)
if info == nil or info.size < 10000 then
	error("rojo build did not write a place file")
end

local started = bench.startup()
if started.parts < 1500 then
	error("boot built only " .. tostring(started.parts) .. " parts")
end
if started.storeCalls < 1 or started.marketCalls < 1 then
	error("boot did not reach DataStores and Marketplace after the world")
end
for _, message in started.warnings do
	if string.find(message, "World failed", 1, true) ~= nil then
		error(message)
	end
	if string.find(message, "Technology", 1, true) ~= nil then
		error(message)
	end
end

local yard = bench.count()
if (yard.names.ControlDoor or 0) < 1 then
	error("the control room door is missing from the boot")
end
if (yard.names.ScreenFace or 0) < 1 then
	error("the faceplate screen is missing from the boot")
end

print(string.format("Boot smoke ok. %d parts. Place %s (%d bytes).", started.parts, place, info.size))

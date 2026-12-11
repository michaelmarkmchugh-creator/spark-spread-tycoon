--!strict
-- Server entry. The yard is built before the market day, the board, or any save.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local function loadModule(parent: Instance, name: string): any
	local child = parent:WaitForChild(name)
	if not child:IsA("ModuleScript") then
		error("[Spark Spread] Missing module " .. name)
	end
	return require(child)
end

local Config = loadModule(ReplicatedStorage:WaitForChild("Shared"), "Config")
local Boot = loadModule(script.Parent, "Boot")
local World = loadModule(script.Parent, "World")
local RoundService = loadModule(script.Parent, "RoundService")
local Leaderboard = loadModule(script.Parent, "Leaderboard")

print(("[%s] server started"):format(Config.GameName))
if Config.isTestPlace() then
	warn("[SST] TEST BUILD - running in TEST place", game.PlaceId)
end

Boot.start(World, RoundService, Leaderboard)

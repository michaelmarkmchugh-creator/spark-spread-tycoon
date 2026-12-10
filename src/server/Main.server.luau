--!strict
-- Server entry. The market day starts here.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local function loadModule(parent: Instance, name: string): any
	local child = parent:WaitForChild(name)
	if not child:IsA("ModuleScript") then
		error("[Spark Spread] Missing module " .. name)
	end
	return require(child)
end

local Config = loadModule(ReplicatedStorage:WaitForChild("Shared"), "Config")
local RoundService = loadModule(script.Parent, "RoundService")

print(("[%s] server started"):format(Config.GameName))
if Config.isTestPlace() then
	warn("[SST] TEST BUILD - running in TEST place", game.PlaceId)
end
RoundService.start()

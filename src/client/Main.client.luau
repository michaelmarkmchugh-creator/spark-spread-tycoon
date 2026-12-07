--!strict
-- Client entry. The HMI is a ScreenGui; the yard is server-owned.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local function loadModule(parent: Instance, name: string): any
	local child = parent:WaitForChild(name)
	if not child:IsA("ModuleScript") then
		error("[Spark Spread] Missing module " .. name)
	end
	return require(child)
end

local Config = loadModule(ReplicatedStorage:WaitForChild("Shared"), "Config")
local Hmi = loadModule(script.Parent, "Hmi")

print(("[%s] client started"):format(Config.GameName))

local ok, err = pcall(function()
	Hmi.start()
end)

if not ok then
	warn("[Spark Spread] HMI failed to start: " .. tostring(err))
	local player = Players.LocalPlayer
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	if playerGui == nil then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "SparkHmiFailure"
	gui.ResetOnSpawn = false
	gui.Parent = playerGui
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromOffset(420, 80)
	label.BackgroundColor3 = Color3.fromRGB(22, 28, 38)
	label.Font = Enum.Font.GothamMedium
	label.TextSize = 16
	label.TextWrapped = true
	label.TextColor3 = Color3.fromRGB(236, 240, 245)
	label.Text = "The plant HMI failed to start. Leave and rejoin the experience."
	label.Parent = gui
end

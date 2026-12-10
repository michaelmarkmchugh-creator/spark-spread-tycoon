--!strict
-- Client entry. The HMI is a ScreenGui; the yard is server-owned.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local function loadModule(parent: Instance, name: string): any
	local child = parent:WaitForChild(name)
	if not child:IsA("ModuleScript") then
		error("[Spark Spread] Missing module " .. name)
	end
	return require(child)
end

local Config = loadModule(ReplicatedStorage:WaitForChild("Shared"), "Config")
local ControlRoom = loadModule(ReplicatedStorage:WaitForChild("Shared"), "ControlRoom")
local Hmi = loadModule(script.Parent, "Hmi")

print(("[%s] client started"):format(Config.GameName))

-- Separate from the faceplate so H cannot hide it and a click falls through.
local function mountTestBanner()
	if not Config.showTestBanner() then
		return
	end
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")
	if playerGui:FindFirstChild("SparkTestBanner") then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "SparkTestBanner"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 100
	gui.Parent = playerGui

	local banner = Instance.new("TextLabel")
	banner.Name = "Banner"
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Position = UDim2.new(0.5, 0, 0, 2)
	banner.Size = UDim2.fromOffset(240, 18)
	banner.BackgroundColor3 = Color3.fromRGB(176, 32, 28)
	banner.BorderSizePixel = 0
	banner.Font = Enum.Font.GothamBold
	banner.TextSize = 12
	banner.TextColor3 = Color3.fromRGB(255, 244, 240)
	banner.Text = "TEST BUILD - NOT LIVE"
	banner.Active = false
	banner.Selectable = false
	banner.Parent = gui
end

mountTestBanner()

-- The shift lead's line is a billboard. It stays off unless this player is
-- inside the control room. There is no enterable interior yet.
local speechGui: BillboardGui? = nil
RunService.Heartbeat:Connect(function()
	if speechGui == nil or speechGui.Parent == nil then
		local plant = Workspace:FindFirstChild("Plant")
		local found = if plant then plant:FindFirstChild("Speech", true) else nil
		speechGui = if found and found:IsA("BillboardGui") then found else nil
	end
	local gui = speechGui
	if gui == nil then
		return
	end
	local character = Players.LocalPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local inside = root ~= nil and root:IsA("BasePart") and ControlRoom.contains(root.Position)
	gui.Enabled = inside
end)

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

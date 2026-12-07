--!strict
-- Cosmetic supporter pass. GamePassIds.Supporter = 0 skips MarketplaceService.
-- Ownership never changes MW, price, fuel, ramp, or profit.

local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local function loadModule(parent: Instance, name: string): any
	local child = parent:WaitForChild(name)
	if not child:IsA("ModuleScript") then
		error("[Spark Spread] Missing module " .. name)
	end
	return require(child)
end

local Config = loadModule(ReplicatedStorage:WaitForChild("Shared"), "Config")

local Supporter = {}

local hooked: { [Player]: boolean } = {}

local function attach(player: Player, character: Model)
	local head = character:FindFirstChild("Head")
	if head == nil then
		local waited = character:WaitForChild("Head", 5)
		if waited and waited:IsA("BasePart") then
			head = waited
		end
	end
	if head == nil or not head:IsA("BasePart") then
		return
	end
	local existing = head:FindFirstChild("SupporterPlate")
	if player:GetAttribute("Supporter") ~= true then
		if existing then
			existing:Destroy()
		end
		return
	end
	if existing then
		return
	end
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "SupporterPlate"
	billboard.Size = UDim2.fromOffset(168, 28)
	billboard.StudsOffset = Vector3.new(0, 2.8, 0)
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = 100
	billboard.LightInfluence = 0
	billboard.Parent = head

	local plate = Instance.new("TextLabel")
	plate.BackgroundColor3 = Color3.fromRGB(28, 22, 10)
	plate.BackgroundTransparency = 0.1
	plate.Size = UDim2.fromScale(1, 1)
	plate.Font = Enum.Font.GothamBold
	plate.TextSize = 14
	plate.TextColor3 = Color3.fromRGB(255, 196, 84)
	plate.Text = "★ " .. Config.Ui.SupporterLabel
	plate.Parent = billboard

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = plate
end

function Supporter.watch(player: Player)
	if hooked[player] then
		return
	end
	hooked[player] = true
	player.CharacterAdded:Connect(function(character)
		task.defer(function()
			if player.Parent then
				attach(player, character)
			end
		end)
	end)

	local owns = false
	local passId = Config.GamePassIds.Supporter
	if typeof(passId) == "number" and passId > 0 and player.UserId > 0 then
		local ok, result = pcall(function()
			return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passId)
		end)
		owns = ok and result == true
	end
	if player.Parent == nil then
		hooked[player] = nil
		return
	end
	-- Cosmetic flag only. Dispatch does not read it.
	player:SetAttribute("Supporter", owns)
	if player.Character then
		attach(player, player.Character)
	end
end

function Supporter.forget(player: Player)
	hooked[player] = nil
end

return Supporter

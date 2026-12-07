--!strict
-- Simple part yard: 1x1 block, a price ticker, and a hint for first-time operators.
-- Art stays at primitive parts on purpose.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local function loadModule(parent: Instance, name: string): any
	local child = parent:WaitForChild(name)
	if not child:IsA("ModuleScript") then
		error("[Spark Spread] Missing module " .. name)
	end
	return require(child)
end

local Config = loadModule(ReplicatedStorage:WaitForChild("Shared"), "Config")

local World = {}

local plant: Model? = nil
local tickerLabel: TextLabel? = nil
local stackLight: PointLight? = nil
local captured = false
local originalAmbient: Color3 = Lighting.Ambient
local originalOutdoor: Color3 = Lighting.OutdoorAmbient
local originalBrightness = Lighting.Brightness
local originalClock = Lighting.ClockTime
local lastUnit = ""
local lastHeat = false
local lastTicker = ""

local function part(
	parent: Instance,
	name: string,
	size: Vector3,
	position: Vector3,
	color: Color3,
	material: Enum.Material
): Part
	local existing = parent:FindFirstChild(name)
	local block = if existing and existing:IsA("Part") then existing else Instance.new("Part")
	block.Name = name
	block.Anchored = true
	block.Size = size
	block.Position = position
	block.Color = color
	block.Material = material
	block.TopSurface = Enum.SurfaceType.Smooth
	block.BottomSurface = Enum.SurfaceType.Smooth
	block.Parent = parent
	return block
end

local function surface(parent: BasePart, text: string, height: number)
	local existing = parent:FindFirstChild("SignGui")
	if existing then
		existing:Destroy()
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "SignGui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Parent = parent
	local label = Instance.new("TextLabel")
	label.BackgroundColor3 = Color3.fromRGB(14, 18, 24)
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextSize = 28
	label.TextWrapped = true
	label.TextColor3 = Color3.fromRGB(236, 240, 245)
	label.Text = text
	label.Parent = gui
	parent.Size = Vector3.new(parent.Size.X, height, parent.Size.Z)
end

local function ensurePlant(): Model
	local existing = workspace:FindFirstChild("Plant")
	local model = if existing and existing:IsA("Model") then existing else Instance.new("Model")
	model.Name = "Plant"
	model.Parent = workspace
	part(
		model,
		"Plinth",
		Vector3.new(84, 2, 52),
		Vector3.new(0, 1, -64),
		Color3.fromRGB(58, 60, 66),
		Enum.Material.Concrete
	)
	part(
		model,
		"GasTurbine",
		Vector3.new(22, 10, 12),
		Vector3.new(-24, 7, -62),
		Color3.fromRGB(176, 112, 72),
		Enum.Material.Metal
	)
	part(
		model,
		"Hrsg",
		Vector3.new(16, 22, 14),
		Vector3.new(0, 13, -64),
		Color3.fromRGB(120, 128, 136),
		Enum.Material.DiamondPlate
	)
	part(
		model,
		"SteamTurbine",
		Vector3.new(20, 8, 12),
		Vector3.new(24, 6, -62),
		Color3.fromRGB(86, 122, 148),
		Enum.Material.Metal
	)
	part(
		model,
		"DuctGT",
		Vector3.new(12, 3, 3),
		Vector3.new(-12, 8, -62),
		Color3.fromRGB(90, 94, 100),
		Enum.Material.Metal
	)
	part(
		model,
		"DuctST",
		Vector3.new(12, 3, 3),
		Vector3.new(12, 7, -62),
		Color3.fromRGB(90, 94, 100),
		Enum.Material.Metal
	)
	local stack = part(
		model,
		"Stack",
		Vector3.new(5, 34, 5),
		Vector3.new(8, 20, -78),
		Color3.fromRGB(70, 74, 78),
		Enum.Material.Metal
	)
	stack.CanCollide = false
	local light = stack:FindFirstChild("StackLight")
	local point = if light and light:IsA("PointLight") then light else Instance.new("PointLight")
	point.Name = "StackLight"
	point.Color = Color3.fromRGB(255, 150, 70)
	point.Range = 22
	point.Brightness = 1.4
	point.Enabled = false
	point.Parent = stack
	stackLight = point

	local board = part(
		model,
		"Ticker",
		Vector3.new(14, 4, 0.4),
		Vector3.new(0, 8, -40),
		Color3.fromRGB(20, 24, 30),
		Enum.Material.Metal
	)
	board.CFrame = CFrame.lookAt(Vector3.new(0, 8, -40), Vector3.new(0, 6, 0))
	local existingGui = board:FindFirstChild("TickerGui")
	if existingGui then
		existingGui:Destroy()
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "TickerGui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.BackgroundColor3 = Color3.fromRGB(14, 18, 24)
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextSize = 32
	label.TextColor3 = Color3.fromRGB(255, 176, 46)
	label.Text = "STARTING"
	label.Parent = gui
	tickerLabel = label

	local hint = part(
		workspace,
		"HintSign",
		Vector3.new(16, 5, 0.4),
		Vector3.new(0, 4, -18),
		Color3.fromRGB(20, 24, 30),
		Enum.Material.Metal
	)
	hint.CFrame = CFrame.lookAt(Vector3.new(0, 4.2, -18), Vector3.new(0, 4, 0))
	surface(hint, "Your HMI is on screen.\nDay-ahead first, then each hour clears a real-time price.", 5)

	local plaque = part(
		model,
		"PlantSign",
		Vector3.new(14, 4, 0.4),
		Vector3.new(-34, 5, -48),
		Color3.fromRGB(20, 24, 30),
		Enum.Material.Metal
	)
	plaque.CFrame = CFrame.lookAt(Vector3.new(-34, 5, -48), Vector3.new(0, 4, 0))
	surface(plaque, "1x1 COMBINED CYCLE\nGT  ·  HRSG  ·  ST", 4)
	return model
end

local function paint(unit: string)
	local model = plant
	if model == nil then
		return
	end
	local gas = model:FindFirstChild("GasTurbine")
	local stack = model:FindFirstChild("Stack")
	local gasColor = Color3.fromRGB(176, 112, 72)
	local stackColor = Color3.fromRGB(70, 74, 78)
	local lightOn = false
	if unit == "online" then
		gasColor = Color3.fromRGB(232, 122, 48)
		stackColor = Color3.fromRGB(150, 90, 60)
		lightOn = true
	elseif unit == "derate" then
		gasColor = Color3.fromRGB(232, 196, 64)
		stackColor = Color3.fromRGB(170, 140, 60)
		lightOn = true
	elseif unit == "trip" then
		gasColor = Color3.fromRGB(140, 52, 52)
		stackColor = Color3.fromRGB(50, 46, 48)
		lightOn = false
	elseif unit == "offline" then
		gasColor = Color3.fromRGB(90, 86, 84)
		lightOn = false
	end
	if gas and gas:IsA("BasePart") then
		gas.Color = gasColor
	end
	if stack and stack:IsA("BasePart") then
		stack.Color = stackColor
	end
	if stackLight then
		stackLight.Enabled = lightOn
	end
end

local function applyHeat(heat: boolean)
	if not captured then
		originalAmbient = Lighting.Ambient
		originalOutdoor = Lighting.OutdoorAmbient
		originalBrightness = Lighting.Brightness
		originalClock = Lighting.ClockTime
		captured = true
	end
	if heat then
		Lighting.Ambient = Color3.fromRGB(90, 62, 42)
		Lighting.OutdoorAmbient = Color3.fromRGB(190, 130, 80)
		Lighting.Brightness = 2.6
		Lighting.ClockTime = 16.4
	else
		Lighting.Ambient = originalAmbient
		Lighting.OutdoorAmbient = originalOutdoor
		Lighting.Brightness = originalBrightness
		Lighting.ClockTime = originalClock
	end
end

function World.setScene(unit: string, heat: boolean, ticker: string)
	if unit == lastUnit and heat == lastHeat and ticker == lastTicker then
		return
	end
	lastUnit = unit
	lastHeat = heat
	lastTicker = ticker
	paint(unit)
	applyHeat(heat)
	if tickerLabel then
		tickerLabel.Text = ticker
	end
end

function World.start()
	plant = ensurePlant()
	World.setScene("idle", false, Config.GameName)
end

return World

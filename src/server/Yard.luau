--!strict
-- 1x1 combined-cycle yard, built only from Roblox parts. No meshes, no asset ids.
-- Kept under a couple hundred anchored parts so a phone can draw it at dusk.
-- Equipment feet are at YardGrade.GRADE. The ground slab is seated so its top
-- is that same line; a thick part left centered at the origin would bury them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TickerBoard = require(Shared:WaitForChild("TickerBoard"))
local YardGrade = require(Shared:WaitForChild("YardGrade"))

local Yard = {}

export type TickerFace = {
	set: (hourLine: string, loadLine: string, priceLine: string, outputLine: string) -> (),
}

export type Handles = {
	model: Model,
	ticker: TickerFace,
	plume: Folder,
	windows: Folder,
	screens: Folder,
	sodium: { PointLight },
	filterLamp: BasePart,
	filterLight: PointLight,
	stackWash: PointLight,
}

local STEEL = Color3.fromRGB(118, 124, 130)
local STEEL_DARK = Color3.fromRGB(62, 66, 72)
local CONCRETE = Color3.fromRGB(78, 80, 84)
local WARM = Color3.fromRGB(255, 176, 92)
local GLASS = Color3.fromRGB(186, 210, 220)
local RED = Color3.fromRGB(196, 32, 32)

local function finish(part: BasePart, collide: boolean)
	part.Anchored = true
	part.CanTouch = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CanCollide = collide
	part.CastShadow = collide
end

local function block(
	parent: Instance,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material,
	collide: boolean
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	finish(part, collide)
	part.Parent = parent
	return part
end

local function cylinder(
	parent: Instance,
	name: string,
	length: number,
	diameter: number,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material,
	collide: boolean
): Part
	local part = block(parent, name, Vector3.new(length, diameter, diameter), cframe, color, material, collide)
	part.Shape = Enum.PartType.Cylinder
	return part
end

-- Cylinder length follows local X. This aims that axis at world Y.
local function up(position: Vector3): CFrame
	return CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90))
end

local function wedge(
	parent: Instance,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material
): WedgePart
	local part = Instance.new("WedgePart")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	finish(part, true)
	part.Parent = parent
	return part
end

local function neon(parent: Instance, name: string, size: Vector3, cframe: CFrame, color: Color3): Part
	local part = block(parent, name, size, cframe, color, Enum.Material.Neon, false)
	part.CastShadow = false
	return part
end

local function poleLight(parent: Instance, position: Vector3, lights: { PointLight })
	block(
		parent,
		"YardPole",
		Vector3.new(0.6, 14, 0.6),
		CFrame.new(position + Vector3.new(0, 7, 0)),
		STEEL_DARK,
		Enum.Material.Metal,
		false
	)
	local head = neon(parent, "Sodium", Vector3.new(1.4, 0.5, 0.6), CFrame.new(position + Vector3.new(0, 14, 0)), WARM)
	local light = Instance.new("PointLight")
	light.Color = WARM
	light.Range = 22
	light.Brightness = 1.3
	light.Shadows = false
	light.Parent = head
	table.insert(lights, light)
end

local SIGN_INK = Color3.fromRGB(14, 18, 24)
local SIGN_AMBER = Color3.fromRGB(255, 176, 46)
local SIGN_LINE = Color3.fromRGB(120, 84, 28)

local function signCell(parent: Instance, xScale: number, yScale: number): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = UDim2.new(xScale, if xScale > 0 then 8 else 10, yScale, if yScale > 0 then 4 else 2)
	label.Size = UDim2.new(0.5, -16, 0.5, -8)
	label.Font = Enum.Font.GothamBold
	label.TextSize = 28
	label.TextWrapped = false
	label.TextColor3 = SIGN_AMBER
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Text = ""
	label.ZIndex = 2
	label.Parent = parent
	return label
end

-- 2×2 board. Built once; only the four strings change after that.
local function sign(parent: BasePart): TickerFace
	local gui = Instance.new("SurfaceGui")
	gui.Name = "TickerGui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 42
	gui.LightInfluence = 0
	gui.Parent = parent

	local plate = Instance.new("Frame")
	plate.Name = "Plate"
	plate.Size = UDim2.fromScale(1, 1)
	plate.BackgroundColor3 = SIGN_INK
	plate.BorderSizePixel = 0
	plate.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Color = SIGN_LINE
	stroke.Thickness = 2
	stroke.Parent = plate

	local vertical = Instance.new("Frame")
	vertical.Name = "ColumnRule"
	vertical.AnchorPoint = Vector2.new(0.5, 0)
	vertical.Position = UDim2.fromScale(0.5, 0)
	vertical.Size = UDim2.new(0, 2, 1, 0)
	vertical.BackgroundColor3 = SIGN_LINE
	vertical.BorderSizePixel = 0
	vertical.ZIndex = 3
	vertical.Parent = plate

	local horizontal = Instance.new("Frame")
	horizontal.Name = "RowRule"
	horizontal.AnchorPoint = Vector2.new(0, 0.5)
	horizontal.Position = UDim2.fromScale(0, 0.5)
	horizontal.Size = UDim2.new(1, 0, 0, 2)
	horizontal.BackgroundColor3 = SIGN_LINE
	horizontal.BorderSizePixel = 0
	horizontal.ZIndex = 3
	horizontal.Parent = plate

	local hourLine = signCell(plate, 0, 0)
	local loadLine = signCell(plate, 0.5, 0)
	local priceLine = signCell(plate, 0, 0.5)
	local outputLine = signCell(plate, 0.5, 0.5)
	local face: TickerFace = {
		set = function(hourText: string, loadText: string, priceText: string, outputText: string)
			hourLine.Text = hourText
			loadLine.Text = loadText
			priceLine.Text = priceText
			outputLine.Text = outputText
		end,
	}
	local blankHour, blankLoad, blankPrice, blankOutput = TickerBoard.cells(TickerBoard.blank())
	face.set(blankHour, blankLoad, blankPrice, blankOutput)
	return face
end

function Yard.build(): Handles
	local existing = workspace:FindFirstChild("Plant")
	if existing then
		existing:Destroy()
	end
	local model = Instance.new("Model")
	model.Name = "Plant"
	model.Parent = workspace

	local sodium: { PointLight } = {}
	local windows = Instance.new("Folder")
	windows.Name = "Windows"
	windows.Parent = model
	local screens = Instance.new("Folder")
	screens.Name = "Screens"
	screens.Parent = model
	local plume = Instance.new("Folder")
	plume.Name = "Plume"
	plume.Parent = model

	-- Pad. Its bottom is the grade. The baseplate top is seated to the same line.
	block(
		model,
		"Pad",
		Vector3.new(130, 1, 100),
		CFrame.new(4, 0.5, -58),
		Color3.fromRGB(48, 50, 54),
		Enum.Material.Concrete,
		true
	)
	block(
		model,
		"Road",
		Vector3.new(10, 0.2, 70),
		CFrame.new(6, 1.1, -28),
		Color3.fromRGB(36, 38, 42),
		Enum.Material.Asphalt,
		false
	)

	-- Gas turbine enclosure and inlet filter house, west side.
	local gt = CFrame.new(-30, 6, -60)
	block(model, "GasTurbine", Vector3.new(26, 10, 14), gt, Color3.fromRGB(168, 96, 58), Enum.Material.Metal, true)
	wedge(
		model,
		"GtRoof",
		Vector3.new(14, 3, 26),
		CFrame.new(-30, 12.5, -60) * CFrame.Angles(0, math.rad(90), 0),
		STEEL,
		Enum.Material.Metal
	)
	block(
		model,
		"GtDoor",
		Vector3.new(4, 7, 0.4),
		CFrame.new(-30, 4.5, -52.8),
		STEEL_DARK,
		Enum.Material.DiamondPlate,
		false
	)
	-- Filter house on the inlet face.
	block(
		model,
		"FilterHouse",
		Vector3.new(8, 9, 6),
		CFrame.new(-46, 5.5, -60),
		Color3.fromRGB(196, 198, 202),
		Enum.Material.DiamondPlate,
		true
	)
	for index = 0, 2 do
		cylinder(
			model,
			"FilterCan",
			5,
			1.6,
			CFrame.new(-46, 4.2 + index * 2.2, -63.2),
			Color3.fromRGB(210, 214, 218),
			Enum.Material.Metal,
			false
		)
	end
	cylinder(model, "InletDuct", 10, 3.2, CFrame.new(-38, 7, -60), STEEL, Enum.Material.Metal, false)
	local filterLamp = neon(model, "FilterWarning", Vector3.new(0.6, 0.6, 0.6), CFrame.new(-46, 10.6, -57.2), RED)
	filterLamp.Shape = Enum.PartType.Ball
	local filterLight = Instance.new("PointLight")
	filterLight.Color = RED
	filterLight.Range = 10
	filterLight.Brightness = 0
	filterLight.Shadows = false
	filterLight.Parent = filterLamp

	-- HRSG and stack.
	block(model, "Hrsg", Vector3.new(16, 24, 14), CFrame.new(-8, 13, -66), STEEL, Enum.Material.DiamondPlate, true)
	cylinder(model, "GtExhaust", 12, 3.4, CFrame.new(-18, 8, -64), STEEL_DARK, Enum.Material.Metal, false)
	local stackBase = Vector3.new(-8, 28, -74)
	cylinder(
		model,
		"Stack",
		42,
		5.5,
		up(stackBase + Vector3.new(0, 18, 0)),
		Color3.fromRGB(70, 74, 78),
		Enum.Material.Metal,
		false
	)
	cylinder(model, "StackCap", 1.2, 7, up(stackBase + Vector3.new(0, 39.5, 0)), STEEL_DARK, Enum.Material.Metal, false)
	for _, side in { Vector3.new(3.2, 0, 0), Vector3.new(-3.2, 0, 0) } do
		local beacon = neon(
			model,
			"AviationLight",
			Vector3.new(0.7, 0.7, 0.7),
			CFrame.new(stackBase + Vector3.new(0, 40.2, 0) + side),
			RED
		)
		beacon.Shape = Enum.PartType.Ball
	end
	local stackWash = Instance.new("PointLight")
	stackWash.Name = "StackWash"
	stackWash.Color = Color3.fromRGB(255, 150, 80)
	stackWash.Range = 18
	stackWash.Brightness = 0
	stackWash.Shadows = false
	stackWash.Parent = model:FindFirstChild("Stack")

	local function puff(name: string, diameter: number, height: number, transparency: number)
		local puffPart = cylinder(
			plume,
			name,
			4,
			diameter,
			up(stackBase + Vector3.new(0, height, 0)),
			Color3.fromRGB(210, 214, 218),
			Enum.Material.SmoothPlastic,
			false
		)
		puffPart.Transparency = transparency
		puffPart.CastShadow = false
	end
	puff("PlumeA", 4.2, 46, 0.35)
	puff("PlumeB", 6, 52, 0.5)
	puff("PlumeC", 8, 58, 0.68)

	-- Steam turbine hall.
	block(
		model,
		"SteamHall",
		Vector3.new(28, 9, 16),
		CFrame.new(22, 5.5, -58),
		Color3.fromRGB(70, 108, 132),
		Enum.Material.Metal,
		true
	)
	wedge(
		model,
		"StRoof",
		Vector3.new(16, 3, 28),
		CFrame.new(22, 11.5, -58) * CFrame.Angles(0, math.rad(90), 0),
		STEEL,
		Enum.Material.Metal
	)
	cylinder(
		model,
		"Generator",
		10,
		3.6,
		CFrame.new(22, 4.2, -58),
		Color3.fromRGB(40, 44, 48),
		Enum.Material.Metal,
		false
	)
	cylinder(model, "SteamPipe", 14, 2.2, CFrame.new(8, 7, -62), STEEL, Enum.Material.Metal, false)

	-- Air-cooled condenser: a rack of fans beside the steam hall, away from the leaderboard.
	block(model, "AccDeck", Vector3.new(22, 1, 16), CFrame.new(24, 8, -80), STEEL_DARK, Enum.Material.Metal, true)
	for _, leg in { Vector3.new(-8, 0, -6), Vector3.new(8, 0, -6), Vector3.new(-8, 0, 6), Vector3.new(8, 0, 6) } do
		block(
			model,
			"AccLeg",
			Vector3.new(1, 7, 1),
			CFrame.new(Vector3.new(24, 4.5, -80) + leg),
			STEEL,
			Enum.Material.Metal,
			false
		)
	end
	for col = -1, 1 do
		for row = -1, 0 do
			local fan = cylinder(
				model,
				"AccFan",
				0.4,
				3.2,
				up(Vector3.new(24 + col * 6, 8.6, -80 + row * 6)),
				Color3.fromRGB(30, 32, 36),
				Enum.Material.Metal,
				false
			)
			fan.CastShadow = false
		end
	end

	-- Step-up transformer, switchyard, and a short line leaving the site.
	block(
		model,
		"TransformerPad",
		Vector3.new(16, 0.6, 12),
		CFrame.new(52, 1.3, -48),
		CONCRETE,
		Enum.Material.Concrete,
		true
	)
	for index = -1, 1 do
		block(
			model,
			"Transformer",
			Vector3.new(3, 4, 3),
			CFrame.new(52 + index * 4, 3.6, -48),
			Color3.fromRGB(150, 86, 48),
			Enum.Material.Metal,
			true
		)
		cylinder(
			model,
			"Bushing",
			2.2,
			0.5,
			up(Vector3.new(52 + index * 4, 6.4, -48)),
			Color3.fromRGB(210, 206, 196),
			Enum.Material.SmoothPlastic,
			false
		)
	end
	for _, x in { 46, 58 } do
		local tower = Instance.new("TrussPart")
		tower.Name = "SwitchTower"
		tower.Size = Vector3.new(2, 16, 2)
		tower.CFrame = CFrame.new(x, 9, -40)
		tower.Anchored = true
		tower.CanCollide = false
		tower.Color = STEEL
		tower.Parent = model
	end
	block(
		model,
		"Span",
		Vector3.new(14, 0.25, 0.25),
		CFrame.new(52, 16.5, -40),
		Color3.fromRGB(20, 20, 22),
		Enum.Material.Metal,
		false
	)
	block(
		model,
		"LineOut",
		Vector3.new(0.25, 0.25, 28),
		CFrame.new(70, 15, -40),
		Color3.fromRGB(20, 20, 22),
		Enum.Material.Metal,
		false
	)
	local far = Instance.new("TrussPart")
	far.Name = "LineTower"
	far.Size = Vector3.new(2, 18, 2)
	far.CFrame = CFrame.new(84, 10, -40)
	far.Anchored = true
	far.CanCollide = false
	far.Color = STEEL
	far.Parent = model

	-- Control room, near spawn, glass toward the player so the operator reads.
	local room = CFrame.new(-18, 4.5, -28)
	block(model, "ControlRoom", Vector3.new(18, 8, 14), room, Color3.fromRGB(54, 58, 66), Enum.Material.Concrete, true)
	wedge(
		model,
		"ControlRoof",
		Vector3.new(14, 2.5, 18),
		CFrame.new(-18, 9.6, -28) * CFrame.Angles(0, math.rad(90), 0),
		STEEL_DARK,
		Enum.Material.Metal
	)
	-- Front wall is +Z (toward spawn). Leave a glass band instead of a solid face.
	local front = CFrame.new(-18, 5.2, -21.2)
	local window = neon(windows, "ControlGlass", Vector3.new(12, 4.2, 0.3), front, GLASS)
	window.Material = Enum.Material.Glass
	window.Transparency = 0.35
	window.Color = Color3.fromRGB(255, 214, 160)
	neon(windows, "SideWindow", Vector3.new(0.3, 3, 6), CFrame.new(-26.8, 5, -28), Color3.fromRGB(255, 206, 150))
	block(
		model,
		"Console",
		Vector3.new(8, 1.1, 2.4),
		CFrame.new(-18, 2.4, -32.4),
		Color3.fromRGB(28, 30, 34),
		Enum.Material.Metal,
		false
	)
	neon(screens, "ScreenA", Vector3.new(2.2, 1.2, 0.15), CFrame.new(-20, 3.3, -31.2), Color3.fromRGB(84, 196, 120))
	neon(screens, "ScreenB", Vector3.new(2.2, 1.2, 0.15), CFrame.new(-16.4, 3.3, -31.2), Color3.fromRGB(84, 196, 120))
	block(
		model,
		"Chair",
		Vector3.new(2.2, 0.4, 2.2),
		CFrame.new(-18, 1.8, -29.2),
		Color3.fromRGB(42, 44, 48),
		Enum.Material.Fabric,
		false
	)
	block(
		model,
		"ChairBack",
		Vector3.new(2.2, 2.2, 0.3),
		CFrame.new(-18, 3, -28.2),
		Color3.fromRGB(42, 44, 48),
		Enum.Material.Fabric,
		false
	)

	-- Facade sign, in front of the control-room glass and under the roof.
	-- Wide enough that TextSize 28 still fits "R.T.P. - $1,234.56/MWh" and "Output - 999 MW".
	local tickerPart = block(
		model,
		"Ticker",
		Vector3.new(17.6, 5.2, 0.3),
		CFrame.lookAt(Vector3.new(-18, 5.35, -20.5), Vector3.new(-18, 4.7, 14)),
		Color3.fromRGB(16, 18, 24),
		Enum.Material.Metal,
		false
	)
	local ticker = sign(tickerPart)

	poleLight(model, Vector3.new(-40, 1, -40), sodium)
	poleLight(model, Vector3.new(8, 1, -40), sodium)
	poleLight(model, Vector3.new(40, 1, -56), sodium)
	poleLight(model, Vector3.new(-8, 1, -90), sodium)
	local interior = neon(windows, "InteriorLight", Vector3.new(1, 0.4, 1), CFrame.new(-18, 7.4, -28), WARM)
	local interiorLight = Instance.new("PointLight")
	interiorLight.Color = WARM
	interiorLight.Range = 16
	interiorLight.Brightness = 1
	interiorLight.Shadows = false
	interiorLight.Parent = interior
	table.insert(sodium, interiorLight)

	-- A 20-stud slab centered at Y = 0 has its top at Y = 10 and covers the unit.
	-- Seat whatever thickness the place has so the top is exactly the grade.
	local terrain = workspace.Terrain
	pcall(function()
		terrain:Clear()
	end)
	local base = workspace:FindFirstChild("Baseplate")
	if base and base:IsA("BasePart") then
		local thick = base.Size.Y
		if thick < 1 then
			thick = YardGrade.THICKNESS
		end
		local pos = base.Position
		base.Size = Vector3.new(math.max(base.Size.X, 300), thick, math.max(base.Size.Z, 300))
		base.CFrame = CFrame.new(pos.X, YardGrade.baseplateCenterY(thick), pos.Z)
		base.Anchored = true
		base.CanCollide = true
		base.Color = Color3.fromRGB(26, 30, 36)
	end
	local spawn = workspace:FindFirstChild("SpawnLocation")
	if spawn and spawn:IsA("SpawnLocation") then
		local height = 1
		spawn.Size = Vector3.new(12, height, 12)
		local stand = YardGrade.spawnCenterY(height)
		-- Level pad. A tilted look would push a corner down into the slab.
		spawn.CFrame = CFrame.lookAt(Vector3.new(4, stand, 14), Vector3.new(-6, stand, -24))
		spawn.Anchored = true
		spawn.CanCollide = true
	end

	return {
		model = model,
		ticker = ticker,
		plume = plume,
		windows = windows,
		screens = screens,
		sodium = sodium,
		filterLamp = filterLamp,
		filterLight = filterLight,
		stackWash = stackWash,
	}
end

return Yard

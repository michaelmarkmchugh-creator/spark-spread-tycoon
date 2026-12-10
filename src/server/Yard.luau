--!strict
-- 1x1 combined-cycle yard, built only from Roblox parts. No meshes, no asset ids.
-- Detail lives in YardDetail. Small repeats do not collide or cast shadows.
-- Equipment feet are at YardGrade.GRADE. The ground slab is seated so its top
-- is that same line; a thick part left centered at the origin would bury them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ControlRoom = require(Shared:WaitForChild("ControlRoom"))
local TickerBoard = require(Shared:WaitForChild("TickerBoard"))
local YardGrade = require(Shared:WaitForChild("YardGrade"))
local YardDetail = require(script.Parent:WaitForChild("YardDetail"))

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
	statusLamp: BasePart,
	statusLight: PointLight,
	vent: Folder,
	haze: Folder,
	fans: { BasePart },
	blinks: { BasePart },
	groundFog: BasePart,
}

local STEEL = Color3.fromRGB(118, 124, 130)
local STEEL_DARK = Color3.fromRGB(62, 66, 72)
local CONCRETE = Color3.fromRGB(78, 80, 84)
local WARM = Color3.fromRGB(255, 176, 92)
local GLASS = Color3.fromRGB(186, 210, 220)
local RED = Color3.fromRGB(176, 42, 36)
local GALV = Color3.fromRGB(176, 180, 184)
local CASING = Color3.fromRGB(214, 216, 210)
local YELLOW = Color3.fromRGB(214, 168, 32)
local PIPE = Color3.fromRGB(58, 96, 128)
local LAG = Color3.fromRGB(186, 174, 146)
local ASPHALT = Color3.fromRGB(40, 42, 44)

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
	finish(part, false)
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

-- Same palette as the faceplate. Not raw yellow on pure black.
local SIGN_PANEL = Color3.fromRGB(21, 25, 30)
local SIGN_GOLD = Color3.fromRGB(216, 189, 106)
local SIGN_LINE = Color3.fromRGB(52, 59, 68)
local SANS = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium, Enum.FontStyle.Normal)

local function signCell(parent: Instance, xScale: number, yScale: number): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromScale(xScale, yScale)
	label.Size = UDim2.fromScale(0.5, 0.5)
	label.FontFace = SANS
	label.TextScaled = true
	label.TextWrapped = true
	label.TextColor3 = SIGN_GOLD
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.Text = ""
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.Parent = label
	local limit = Instance.new("UITextSizeConstraint")
	limit.MinTextSize = 10
	limit.MaxTextSize = 18
	limit.Parent = label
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
	plate.BackgroundColor3 = SIGN_PANEL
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
	pcall(function()
		-- StreamingEnabled is a place property (default.project.json), not a runtime write.
		workspace.StreamingMinRadius = 220
		model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	end)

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

	local function area(name: string): Model
		local group = Instance.new("Model")
		group.Name = name
		group.Parent = model
		pcall(function()
			group.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		end)
		return group
	end

	local site = area("Site")
	local gtArea = area("GasTurbine")
	local hrsgArea = area("Hrsg")
	local stArea = area("SteamTurbine")
	local accArea = area("Condenser")
	local pipeArea = area("PipeRack")
	local tankArea = area("Tanks")
	local fuelArea = area("FuelGas")
	local yardArea = area("Switchyard")
	local admin = area("Admin")
	local scenery = area("Scenery")
	local vehicles = area("Vehicles")
	local vent = Instance.new("Folder")
	vent.Name = "Vent"
	vent.Parent = model
	local haze = Instance.new("Folder")
	haze.Name = "Haze"
	haze.Parent = model

	local function plate(parent: Instance, text: string, position: Vector3)
		local board = block(
			parent,
			"Nameplate",
			Vector3.new(3.4, 1.15, 0.12),
			CFrame.lookAt(position, position + Vector3.new(0, 0, 1)),
			Color3.fromRGB(22, 24, 28),
			Enum.Material.Metal,
			false
		)
		board.CastShadow = false
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.LightInfluence = 0
		gui.Parent = board
		local title = Instance.new("TextLabel")
		title.BackgroundTransparency = 1
		title.Size = UDim2.fromScale(1, 1)
		title.Font = Enum.Font.GothamBold
		title.TextSize = 32
		title.TextColor3 = Color3.fromRGB(236, 240, 245)
		title.Text = text
		title.Parent = gui
	end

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
	block(site, "Road", Vector3.new(8, 0.2, 78), CFrame.new(22, 0.2, -24), ASPHALT, Enum.Material.Asphalt, true)
	block(site, "RoadSpur", Vector3.new(28, 0.2, 8), CFrame.new(4, 0.2, -16), ASPHALT, Enum.Material.Asphalt, true)
	block(site, "Parking", Vector3.new(16, 0.15, 10), CFrame.new(-36, 0.18, -14), ASPHALT, Enum.Material.Asphalt, true)
	for stall = 0, 3 do
		block(
			site,
			"Stall",
			Vector3.new(0.15, 0.05, 4.2),
			CFrame.new(-42 + stall * 3.4, 0.28, -14),
			YELLOW,
			Enum.Material.SmoothPlastic,
			false
		)
	end

	-- Gas turbine enclosure and inlet filter house, west side.
	local gt = CFrame.new(-30, 6, -60)
	block(gtArea, "GasTurbine", Vector3.new(26, 10, 14), gt, CASING, Enum.Material.Metal, true)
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
	block(hrsgArea, "Hrsg", Vector3.new(16, 24, 14), CFrame.new(-8, 13, -66), CASING, Enum.Material.DiamondPlate, true)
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
	block(stArea, "SteamHall", Vector3.new(28, 9, 16), CFrame.new(22, 5.5, -58), CASING, Enum.Material.Metal, true)
	wedge(
		stArea,
		"StRoof",
		Vector3.new(16, 3, 28),
		CFrame.new(22, 11.5, -58) * CFrame.Angles(0, math.rad(90), 0),
		STEEL,
		Enum.Material.Metal
	)
	cylinder(
		stArea,
		"Generator",
		10,
		3.6,
		CFrame.new(22, 4.2, -58),
		Color3.fromRGB(40, 44, 48),
		Enum.Material.Metal,
		false
	)
	cylinder(pipeArea, "SteamPipe", 14, 2.2, CFrame.new(8, 7, -62), STEEL, Enum.Material.Metal, false)

	-- Air-cooled condenser: a rack of fans beside the steam hall, away from the leaderboard.
	block(accArea, "AccDeck", Vector3.new(22, 1, 16), CFrame.new(24, 8, -80), STEEL_DARK, Enum.Material.Metal, true)
	for _, leg in { Vector3.new(-8, 0, -6), Vector3.new(8, 0, -6), Vector3.new(-8, 0, 6), Vector3.new(8, 0, 6) } do
		block(
			accArea,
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
				accArea,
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
		yardArea,
		"TransformerPad",
		Vector3.new(16, 0.6, 12),
		CFrame.new(52, 1.3, -48),
		CONCRETE,
		Enum.Material.Concrete,
		true
	)
	for index = -1, 1 do
		block(
			yardArea,
			"Transformer",
			Vector3.new(3, 4, 3),
			CFrame.new(52 + index * 4, 3.6, -48),
			Color3.fromRGB(150, 86, 48),
			Enum.Material.Metal,
			true
		)
		cylinder(
			yardArea,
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
		tower.Parent = yardArea
	end
	block(
		yardArea,
		"Span",
		Vector3.new(14, 0.25, 0.25),
		CFrame.new(52, 16.5, -40),
		Color3.fromRGB(20, 20, 22),
		Enum.Material.Metal,
		false
	)
	block(
		yardArea,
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
	far.Parent = yardArea

	local function consoleReadout(part: BasePart, title: string)
		local gui = Instance.new("SurfaceGui")
		gui.Name = "ConsoleHmi"
		gui.Face = Enum.NormalId.Back
		gui.CanvasSize = Vector2.new(400, 240)
		gui.Parent = part
		local panel = Instance.new("Frame")
		panel.Size = UDim2.fromScale(1, 1)
		panel.BackgroundColor3 = Color3.fromRGB(14, 16, 19)
		panel.BorderSizePixel = 0
		panel.Parent = gui
		local function line(name: string, text: string, y: number, size: number, color: Color3, font: Enum.Font)
			local label = Instance.new("TextLabel")
			label.Name = name
			label.BackgroundTransparency = 1
			label.Font = font
			label.TextSize = size
			label.TextColor3 = color
			label.TextXAlignment = Enum.TextXAlignment.Left
			label.Text = text
			label.Position = UDim2.fromOffset(12, y)
			label.Size = UDim2.new(1, -24, 0, size + 8)
			label.Parent = panel
		end
		line("Title", title, 12, 22, Color3.fromRGB(152, 163, 176), Enum.Font.GothamBold)
		line("Status", "Standby", 48, 28, Color3.fromRGB(236, 240, 245), Enum.Font.GothamBold)
		line("Detail", "Awaiting dispatch · 0 MW", 88, 18, Color3.fromRGB(152, 163, 176), Enum.Font.GothamMedium)
		line("Output", "Output 0 MW", 128, 22, Color3.fromRGB(216, 189, 106), Enum.Font.GothamBold)
		line("Price", "$—/MWh", 164, 18, Color3.fromRGB(236, 240, 245), Enum.Font.GothamMedium)
	end

	-- Control room, matched to the entrance / operator / shift-lead mockups.
	-- Parts only. The door faces spawn. The window faces the plant. Screens
	-- carry the HMI. The speech box is unchanged.
	local wall = Color3.fromRGB(62, 70, 82)
	local gold = Color3.fromRGB(216, 189, 106)
	local screenColor = Color3.fromRGB(16, 28, 26)
	block(
		admin,
		"ControlFloor",
		Vector3.new(18, 0.4, 14),
		CFrame.new(-18, 0.2, -28),
		Color3.fromRGB(24, 36, 42),
		Enum.Material.Concrete,
		true
	)
	block(
		admin,
		"ControlBack",
		Vector3.new(18, 8, 0.6),
		CFrame.new(-18, 4.5, -34.7),
		wall,
		Enum.Material.Concrete,
		true
	)
	block(
		admin,
		"ControlLeft",
		Vector3.new(0.6, 8, 14),
		CFrame.new(-26.7, 4.5, -28),
		wall,
		Enum.Material.Concrete,
		true
	)
	block(
		admin,
		"ControlRight",
		Vector3.new(0.6, 8, 14),
		CFrame.new(-9.3, 4.5, -28),
		wall,
		Enum.Material.Concrete,
		true
	)
	block(
		admin,
		"ControlFrontL",
		Vector3.new(6.2, 8, 0.6),
		CFrame.new(-23.6, 4.5, -21.3),
		wall,
		Enum.Material.Concrete,
		true
	)
	block(
		admin,
		"ControlFrontR",
		Vector3.new(6.2, 8, 0.6),
		CFrame.new(-12.4, 4.5, -21.3),
		wall,
		Enum.Material.Concrete,
		true
	)
	block(
		admin,
		"ControlLintel",
		Vector3.new(5.6, 1.2, 0.6),
		CFrame.new(-18, 7.9, -21.3),
		wall,
		Enum.Material.Concrete,
		true
	)
	block(
		admin,
		"ControlDoor",
		Vector3.new(4.2, 6.4, 0.16),
		CFrame.new(-20.6, 3.6, -22.8) * CFrame.Angles(0, math.rad(62), 0),
		Color3.fromRGB(236, 228, 210),
		Enum.Material.SmoothPlastic,
		false
	)
	block(
		admin,
		"DoorJambL",
		Vector3.new(0.28, 6.6, 0.28),
		CFrame.new(-20.6, 3.6, -21.3),
		gold,
		Enum.Material.Metal,
		false
	)
	block(
		admin,
		"DoorJambR",
		Vector3.new(0.28, 6.6, 0.28),
		CFrame.new(-15.4, 3.6, -21.3),
		gold,
		Enum.Material.Metal,
		false
	)
	block(
		admin,
		"DoorHead",
		Vector3.new(5.5, 0.28, 0.28),
		CFrame.new(-18, 6.95, -21.3),
		gold,
		Enum.Material.Metal,
		false
	)
	local doorSign = block(
		admin,
		"DoorSign",
		Vector3.new(4.4, 1.1, 0.2),
		CFrame.new(-18, 7.7, -21.05),
		Color3.fromRGB(16, 18, 22),
		Enum.Material.Metal,
		false
	)
	local plaque = Instance.new("SurfaceGui")
	plaque.Name = "DoorPlaque"
	plaque.Face = Enum.NormalId.Back
	plaque.CanvasSize = Vector2.new(440, 110)
	plaque.Parent = doorSign
	local plaqueText = Instance.new("TextLabel")
	plaqueText.BackgroundTransparency = 1
	plaqueText.Size = UDim2.fromScale(1, 1)
	plaqueText.FontFace = SANS
	plaqueText.TextSize = 28
	plaqueText.TextColor3 = gold
	plaqueText.Text = "Control room"
	plaqueText.Parent = plaque
	wedge(
		admin,
		"ControlRoof",
		Vector3.new(14, 2.5, 18),
		CFrame.new(-18, 9.6, -28) * CFrame.Angles(0, math.rad(90), 0),
		STEEL_DARK,
		Enum.Material.Metal
	)
	-- Window faces the plant (−Z), not the door. Side glass matches the mockup.
	local plantWindow = neon(windows, "PlantWindow", Vector3.new(6.5, 3.2, 0.18), CFrame.new(-22.2, 5.1, -34.25), GLASS)
	plantWindow.Material = Enum.Material.Glass
	plantWindow.Transparency = 0.4
	plantWindow.Color = Color3.fromRGB(255, 176, 120)
	local sideGlass = neon(windows, "SideWindow", Vector3.new(0.18, 2.6, 5), CFrame.new(-26.55, 5, -28), GLASS)
	sideGlass.Material = Enum.Material.Glass
	sideGlass.Transparency = 0.4
	sideGlass.Color = Color3.fromRGB(255, 176, 120)
	-- Operator desk: bidding, faceplate, trends. The chair faces the plant window.
	block(
		model,
		"Desk",
		Vector3.new(8.4, 0.2, 2.6),
		CFrame.new(-18, 2.5, -30.6),
		Color3.fromRGB(36, 40, 46),
		Enum.Material.Metal,
		true
	)
	block(
		model,
		"DeskLip",
		Vector3.new(8.4, 0.12, 0.12),
		CFrame.new(-18, 2.62, -29.35),
		gold,
		Enum.Material.Neon,
		false
	)
	local screenBid =
		neon(screens, "ScreenBid", Vector3.new(2.1, 1.5, 0.12), CFrame.new(-20.6, 3.5, -31.2), screenColor)
	local screenFace =
		neon(screens, "ScreenFace", Vector3.new(2.6, 1.8, 0.12), CFrame.new(-18, 3.7, -31.2), screenColor)
	local screenTrend =
		neon(screens, "ScreenTrend", Vector3.new(2.1, 1.5, 0.12), CFrame.new(-15.4, 3.5, -31.2), screenColor)
	consoleReadout(screenBid, "Bidding")
	consoleReadout(screenFace, "Faceplate")
	consoleReadout(screenTrend, "Trends")
	-- Video wall on the plant side, to the right of the window.
	local video = neon(screens, "VideoWall", Vector3.new(5.2, 2.4, 0.12), CFrame.new(-13.6, 5.4, -34.2), screenColor)
	consoleReadout(video, "HMI")
	cylinder(
		model,
		"Coffee",
		0.35,
		0.28,
		up(Vector3.new(-16.6, 2.7, -30.2)),
		Color3.fromRGB(20, 16, 14),
		Enum.Material.SmoothPlastic,
		false
	)
	block(
		model,
		"Chair",
		Vector3.new(1.6, 0.2, 1.6),
		CFrame.new(-18, 1.5, -28.4),
		Color3.fromRGB(32, 36, 42),
		Enum.Material.Fabric,
		false
	)
	block(
		model,
		"ChairBack",
		Vector3.new(1.6, 1.8, 0.2),
		CFrame.new(-18, 2.4, -27.7),
		Color3.fromRGB(32, 36, 42),
		Enum.Material.Fabric,
		false
	)
	block(
		model,
		"SlipperA",
		Vector3.new(0.7, 0.22, 0.4),
		CFrame.new(-16.6, 0.5, -22.6),
		Color3.fromRGB(176, 84, 42),
		Enum.Material.Fabric,
		false
	)
	block(
		model,
		"SlipperB",
		Vector3.new(0.7, 0.22, 0.4),
		CFrame.new(-15.6, 0.5, -22.4),
		Color3.fromRGB(232, 196, 150),
		Enum.Material.Fabric,
		false
	)
	block(
		model,
		"Pot",
		Vector3.new(0.6, 0.4, 0.6),
		CFrame.new(-24.6, 0.6, -33.4),
		Color3.fromRGB(48, 42, 36),
		Enum.Material.Concrete,
		false
	)
	block(
		model,
		"Plant",
		Vector3.new(0.7, 1.2, 0.7),
		CFrame.new(-24.6, 1.4, -33.4),
		Color3.fromRGB(46, 120, 72),
		Enum.Material.Grass,
		false
	)
	block(
		model,
		"FloorLine",
		Vector3.new(14, 0.04, 0.08),
		CFrame.new(-18, 0.42, -23.2),
		gold,
		Enum.Material.Neon,
		false
	)
	block(
		model,
		"FloorLineB",
		Vector3.new(0.08, 0.04, 10),
		CFrame.new(-24.8, 0.42, -28),
		gold,
		Enum.Material.Neon,
		false
	)
	for index, x in { -22, -18, -14 } do
		local lamp = neon(
			windows,
			"Ceiling" .. tostring(index),
			Vector3.new(2.4, 0.12, 0.8),
			CFrame.new(x, 8.2, -28),
			Color3.fromRGB(255, 244, 220)
		)
		local glow = Instance.new("PointLight")
		glow.Color = Color3.fromRGB(255, 236, 210)
		glow.Range = 12
		glow.Brightness = 0.6
		glow.Shadows = false
		glow.Parent = lamp
	end

	-- Beside the door, flush on the left pier. Not across the walk into the room.
	local pose = ControlRoom.tickerBox()
	local tickerCenter = Vector3.new(pose.cx, pose.cy, pose.cz)
	local tickerPart = block(
		model,
		"Ticker",
		Vector3.new(pose.sx, pose.sy, pose.sz),
		CFrame.lookAt(tickerCenter, tickerCenter + Vector3.new(0, 0, 8)),
		SIGN_PANEL,
		Enum.Material.Metal,
		false
	)
	tickerPart.CanCollide = false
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

	-- Chamfers, lagging, and the rest of a 1x1 combined cycle. Decor does not collide.
	wedge(gtArea, "GtChamferL", Vector3.new(14, 1.2, 2), CFrame.new(-30, 11.2, -52.2), GALV, Enum.Material.Metal)
	wedge(gtArea, "GtChamferR", Vector3.new(14, 1.2, 2), CFrame.new(-30, 11.2, -67.8), GALV, Enum.Material.Metal)
	for band = 0, 2 do
		cylinder(gtArea, "GtLagging", 24, 0.6, CFrame.new(-30, 4 + band * 2.4, -60), LAG, Enum.Material.Concrete, false)
	end
	cylinder(gtArea, "ExhaustTransition", 8, 4.2, CFrame.new(-20, 8.2, -64), STEEL_DARK, Enum.Material.Metal, false)
	plate(gtArea, "GT1", Vector3.new(-30, 8, -52.4))

	cylinder(hrsgArea, "SteamDrumA", 12, 1.8, CFrame.new(-8, 26.2, -63), GALV, Enum.Material.Metal, false)
	cylinder(hrsgArea, "SteamDrumB", 12, 1.8, CFrame.new(-8, 26.2, -69), GALV, Enum.Material.Metal, false)
	cylinder(hrsgArea, "Downcomer", 1.1, 0.7, up(Vector3.new(-12, 20, -66)), PIPE, Enum.Material.Metal, false)
	block(
		hrsgArea,
		"HrsgPlatform",
		Vector3.new(8, 0.25, 6),
		CFrame.new(-2, 22.2, -74),
		GALV,
		Enum.Material.DiamondPlate,
		false
	)
	block(
		hrsgArea,
		"HrsgRail",
		Vector3.new(8, 0.15, 0.15),
		CFrame.new(-2, 23.2, -71.2),
		YELLOW,
		Enum.Material.Metal,
		false
	)
	local ladder = Instance.new("TrussPart")
	ladder.Name = "StackLadder"
	ladder.Size = Vector3.new(2, 22, 2)
	ladder.CFrame = CFrame.new(-1.2, 12, -76)
	ladder.Anchored = true
	ladder.CanCollide = false
	ladder.CastShadow = false
	ladder.Color = GALV
	ladder.Parent = hrsgArea
	plate(hrsgArea, "HRSG1", Vector3.new(-8, 16, -58.6))

	plate(stArea, "ST1", Vector3.new(22, 7, -49.6))
	block(pipeArea, "RackBeam", Vector3.new(36, 0.4, 0.4), CFrame.new(-4, 8.5, -54), GALV, Enum.Material.Metal, false)
	block(pipeArea, "RackBeamB", Vector3.new(0.4, 0.4, 16), CFrame.new(8, 8.5, -58), GALV, Enum.Material.Metal, false)
	for _, x in { -16, -4, 8 } do
		block(pipeArea, "RackPost", Vector3.new(0.4, 8, 0.4), CFrame.new(x, 4, -54), GALV, Enum.Material.Metal, false)
	end
	cylinder(pipeArea, "SteamHeader", 28, 1.1, CFrame.new(-6, 7.6, -54), PIPE, Enum.Material.Metal, false)
	cylinder(pipeArea, "FireWaterLine", 28, 0.45, CFrame.new(-6, 6.6, -54.8), RED, Enum.Material.Metal, false)
	for wheel = 0, 2 do
		cylinder(
			pipeArea,
			"Handwheel",
			0.2,
			0.9,
			CFrame.new(-14 + wheel * 6, 5.2, -52.6),
			YELLOW,
			Enum.Material.Metal,
			false
		)
	end

	cylinder(tankArea, "DeminTank", 8, 5, up(Vector3.new(40, 4.2, -78)), CASING, Enum.Material.Metal, true)
	cylinder(tankArea, "FireTank", 6, 4.2, up(Vector3.new(52, 3.2, -78)), RED, Enum.Material.CorrodedMetal, true)
	plate(tankArea, "DEMIN", Vector3.new(40, 6, -74.8))
	block(
		fuelArea,
		"FuelSkid",
		Vector3.new(8, 0.4, 4),
		CFrame.new(-58, 0.4, -52),
		GALV,
		Enum.Material.DiamondPlate,
		true
	)
	cylinder(fuelArea, "FuelBottle", 3.2, 1.1, CFrame.new(-58, 1.8, -52), GALV, Enum.Material.Metal, false)
	cylinder(fuelArea, "FuelMeter", 4, 0.4, CFrame.new(-58, 2.6, -50.6), PIPE, Enum.Material.Metal, false)
	plate(fuelArea, "FG", Vector3.new(-58, 3.2, -49.6))

	block(
		accArea,
		"AccRail",
		Vector3.new(20, 0.15, 0.15),
		CFrame.new(24, 9.1, -72.2),
		YELLOW,
		Enum.Material.Metal,
		false
	)

	local function fencePost(x: number, z: number)
		block(site, "FencePost", Vector3.new(0.3, 3.2, 0.3), CFrame.new(x, 1.6, z), GALV, Enum.Material.Metal, false)
	end
	for x = -68, 88, 20 do
		if x < 14 or x > 30 then
			fencePost(x, -8)
		end
		fencePost(x, -102)
	end
	for z = -88, -22, 22 do
		fencePost(-68, z)
		fencePost(88, z)
	end
	block(site, "FenceRailN", Vector3.new(84, 0.15, 0.15), CFrame.new(-26, 2.6, -8), GALV, Enum.Material.Metal, true)
	block(site, "FenceRailNE", Vector3.new(60, 0.15, 0.15), CFrame.new(58, 2.6, -8), GALV, Enum.Material.Metal, true)
	block(site, "FenceRailS", Vector3.new(156, 0.15, 0.15), CFrame.new(10, 2.6, -102), GALV, Enum.Material.Metal, true)
	block(site, "FenceRailW", Vector3.new(0.15, 0.15, 94), CFrame.new(-68, 2.6, -55), GALV, Enum.Material.Metal, true)
	block(site, "FenceRailE", Vector3.new(0.15, 0.15, 94), CFrame.new(88, 2.6, -55), GALV, Enum.Material.Metal, true)
	block(site, "GatePostA", Vector3.new(0.4, 3.6, 0.4), CFrame.new(16, 1.8, -8), YELLOW, Enum.Material.Metal, true)
	block(site, "GatePostB", Vector3.new(0.4, 3.6, 0.4), CFrame.new(28, 1.8, -8), YELLOW, Enum.Material.Metal, true)
	plate(site, "GATE", Vector3.new(22, 3.2, -7.2))

	for _, puffAt in { Vector3.new(-4, 24.5, -62), Vector3.new(-10, 24.2, -68) } do
		local puffPart = cylinder(
			vent,
			"SteamVent",
			1.4,
			0.8,
			up(puffAt),
			Color3.fromRGB(230, 234, 236),
			Enum.Material.SmoothPlastic,
			false
		)
		puffPart.Transparency = 1
		puffPart.CastShadow = false
	end
	local hazeA = block(
		haze,
		"IntakeHaze",
		Vector3.new(2, 6, 6),
		CFrame.new(-48, 6, -60),
		Color3.fromRGB(210, 214, 218),
		Enum.Material.SmoothPlastic,
		false
	)
	hazeA.Transparency = 1
	hazeA.CastShadow = false

	local statusPost = block(
		gtArea,
		"StatusPost",
		Vector3.new(0.35, 6, 0.35),
		CFrame.new(-20, 3, -50),
		GALV,
		Enum.Material.Metal,
		false
	)
	local statusLamp =
		neon(gtArea, "UnitStatus", Vector3.new(0.7, 0.7, 0.7), CFrame.new(-20, 6.4, -50), Color3.fromRGB(40, 120, 70))
	statusLamp.Shape = Enum.PartType.Ball
	local statusLight = Instance.new("PointLight")
	statusLight.Color = Color3.fromRGB(80, 200, 120)
	statusLight.Range = 12
	statusLight.Brightness = 0.4
	statusLight.Shadows = false
	statusLight.Parent = statusLamp
	statusPost.CastShadow = false

	local fans: { BasePart } = {}
	local blinks: { BasePart } = {}
	YardDetail.dress({
		block = block,
		cylinder = cylinder,
		wedge = wedge,
		neon = neon,
		up = up,
		site = site,
		gt = gtArea,
		hrsg = hrsgArea,
		st = stArea,
		acc = accArea,
		pipes = pipeArea,
		tanks = tankArea,
		fuel = fuelArea,
		switchyard = yardArea,
		admin = admin,
		scenery = scenery,
		vehicles = vehicles,
		vent = vent,
		fans = fans,
		blinks = blinks,
	})
	for _, child in model:GetDescendants() do
		if child:IsA("BasePart") and child.Name == "AviationLight" then
			table.insert(blinks, child)
		end
	end
	local groundFog = block(
		site,
		"GroundFog",
		Vector3.new(200, 2.4, 160),
		CFrame.new(4, 1.5, -48),
		Color3.fromRGB(176, 184, 196),
		Enum.Material.SmoothPlastic,
		false
	)
	groundFog.Transparency = 1
	groundFog.CastShadow = false

	local partCount = 0
	for _, child in model:GetDescendants() do
		if child:IsA("BasePart") then
			partCount = partCount + 1
		end
	end
	model:SetAttribute("PartCount", partCount)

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
		-- Level pad, aimed at the HRSG and stack so the first view is the power block.
		spawn.CFrame = CFrame.lookAt(Vector3.new(22, stand, 12), Vector3.new(-10, stand, -70))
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
		statusLamp = statusLamp,
		statusLight = statusLight,
		vent = vent,
		haze = haze,
		fans = fans,
		blinks = blinks,
		groundFog = groundFog,
	}
end

return Yard

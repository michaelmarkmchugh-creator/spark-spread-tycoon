--!strict
-- Shift lead, built from parts. Feet up when the unit is behaving, sitting up
-- at the console when something needs a person. No avatar asset, no Humanoid.

local Operator = {}

export type Handle = {
	setMood: (mood: string) -> (),
	setMug: (color: Color3) -> (),
}

local SHIRT = Color3.fromRGB(36, 58, 92)
local SKIN = Color3.fromRGB(214, 176, 148)
local SLIPPER = Color3.fromRGB(92, 48, 42)
local MUG = Color3.fromRGB(236, 232, 226)

local LINES: { [string]: string } = {
	idle = "Forecast already covers the fuel. Feet up until the bell.",
	running = "On our offer. Coffee's still hot.",
	spike = "Price spike. We don't chase it. The offer's already in.",
	trip = "Unit trip, all hands on deck",
	filter = "Filter differential is high. Swap it. No invoice.",
	heat = "Inlet air is hot. We're shorter, and the price noticed.",
	offline = "Offline on purpose. No fuel, no drama.",
	summary = "That's a day I'd sign. Go look at the board.",
	bypass = "Writing this one up. Maybe skip the part where we bypassed it.",
	bypassLucky = "Got away with it this time. I would not put that in the procedure.",
}

local function limb(parent: Instance, name: string, size: Vector3, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

function Operator.build(parent: Instance): Handle
	local existing = parent:FindFirstChild("Operator")
	if existing then
		existing:Destroy()
	end
	local model = Instance.new("Model")
	model.Name = "Operator"
	model.Parent = parent

	local torso = limb(model, "Torso", Vector3.new(2, 2.1, 1.1), SHIRT, Enum.Material.Fabric)
	local head = limb(model, "Head", Vector3.new(1.25, 1.25, 1.25), SKIN, Enum.Material.SmoothPlastic)
	local hair = limb(model, "Hair", Vector3.new(1.3, 0.35, 1.3), Color3.fromRGB(42, 36, 32), Enum.Material.Fabric)
	local armL = limb(model, "ArmL", Vector3.new(0.7, 1.8, 0.7), SHIRT, Enum.Material.Fabric)
	local armR = limb(model, "ArmR", Vector3.new(0.7, 1.8, 0.7), SHIRT, Enum.Material.Fabric)
	local handR = limb(model, "HandR", Vector3.new(0.45, 0.45, 0.45), SKIN, Enum.Material.SmoothPlastic)
	local legL = limb(model, "LegL", Vector3.new(0.75, 1.8, 0.75), Color3.fromRGB(46, 48, 54), Enum.Material.Fabric)
	local legR = limb(model, "LegR", Vector3.new(0.75, 1.8, 0.75), Color3.fromRGB(46, 48, 54), Enum.Material.Fabric)
	local footL = limb(model, "SlipperL", Vector3.new(0.8, 0.35, 1.5), SLIPPER, Enum.Material.Fabric)
	local footR = limb(model, "SlipperR", Vector3.new(0.8, 0.35, 1.5), SLIPPER, Enum.Material.Fabric)
	local mug = limb(model, "Mug", Vector3.new(0.45, 0.6, 0.45), MUG, Enum.Material.SmoothPlastic)
	mug.Shape = Enum.PartType.Cylinder

	-- The head sits inside the control room. A billboard there is cut off by
	-- the walls (the heat line was showing as "…ter, and" through the side).
	-- Park the bubble above the roof and just outside the glass, toward spawn.
	local bubble = Instance.new("BillboardGui")
	bubble.Name = "Speech"
	bubble.Size = UDim2.fromOffset(320, 104)
	bubble.StudsOffsetWorldSpace = Vector3.new(0, 4.6, 10)
	bubble.AlwaysOnTop = false
	bubble.MaxDistance = 40
	bubble.LightInfluence = 0
	-- Hidden until a client confirms the player is inside the control room.
	-- There is no enterable interior yet, so this stays off.
	bubble.Enabled = false
	bubble.Parent = head
	local plate = Instance.new("TextLabel")
	plate.BackgroundColor3 = Color3.fromRGB(16, 18, 24)
	plate.BackgroundTransparency = 0.15
	plate.Size = UDim2.fromScale(1, 1)
	plate.Font = Enum.Font.GothamMedium
	plate.TextSize = 15
	plate.TextWrapped = true
	plate.TextXAlignment = Enum.TextXAlignment.Center
	plate.TextYAlignment = Enum.TextYAlignment.Center
	plate.ClipsDescendants = true
	plate.TextColor3 = Color3.fromRGB(236, 240, 245)
	plate.Text = LINES.idle
	plate.Parent = bubble
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.Parent = plate
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = plate

	-- Chair is at (-18, 1.8, -29.2), facing the console toward -Z.
	local seat = CFrame.new(-18, 2.6, -29.4)
	local function relaxed()
		torso.CFrame = seat * CFrame.new(0, 0.7, 0.15) * CFrame.Angles(math.rad(22), 0, 0)
		head.CFrame = torso.CFrame * CFrame.new(0, 1.55, 0) * CFrame.Angles(math.rad(-8), 0, 0)
		hair.CFrame = head.CFrame * CFrame.new(0, 0.55, 0.05)
		armL.CFrame = torso.CFrame * CFrame.new(-1.25, -0.1, 0.1) * CFrame.Angles(math.rad(20), 0, math.rad(8))
		armR.CFrame = torso.CFrame * CFrame.new(1.25, 0.1, -0.2) * CFrame.Angles(math.rad(-30), 0, math.rad(-12))
		handR.CFrame = armR.CFrame * CFrame.new(0, -1.05, 0)
		mug.CFrame = handR.CFrame * CFrame.new(0, -0.35, 0.15) * CFrame.Angles(0, 0, math.rad(80))
		-- Legs kicked onto the console.
		legL.CFrame = seat * CFrame.new(-0.45, 0.35, -1.3) * CFrame.Angles(math.rad(78), 0, 0)
		legR.CFrame = seat * CFrame.new(0.45, 0.35, -1.3) * CFrame.Angles(math.rad(78), 0, 0)
		footL.CFrame = legL.CFrame * CFrame.new(0, -1.05, -0.35)
		footR.CFrame = legR.CFrame * CFrame.new(0, -1.05, -0.35)
	end
	local function upright()
		torso.CFrame = seat * CFrame.new(0, 0.85, -0.35)
		head.CFrame = torso.CFrame * CFrame.new(0, 1.55, -0.05) * CFrame.Angles(math.rad(8), 0, 0)
		hair.CFrame = head.CFrame * CFrame.new(0, 0.55, 0.05)
		armL.CFrame = torso.CFrame * CFrame.new(-1.25, -0.15, -0.35) * CFrame.Angles(math.rad(55), 0, math.rad(6))
		armR.CFrame = torso.CFrame * CFrame.new(1.2, -0.1, -0.15) * CFrame.Angles(math.rad(18), 0, math.rad(-8))
		handR.CFrame = armR.CFrame * CFrame.new(0, -1.05, 0)
		mug.CFrame = CFrame.new(-15.2, 3.15, -32.2) * CFrame.Angles(0, 0, math.rad(90))
		legL.CFrame = seat * CFrame.new(-0.45, -0.15, -0.55) * CFrame.Angles(math.rad(85), 0, 0)
		legR.CFrame = seat * CFrame.new(0.45, -0.15, -0.55) * CFrame.Angles(math.rad(85), 0, 0)
		footL.CFrame = legL.CFrame * CFrame.new(0, -1.1, -0.15)
		footR.CFrame = legR.CFrame * CFrame.new(0, -1.1, -0.15)
	end

	relaxed()
	local current = "idle"

	local function setMood(mood: string)
		if mood == current then
			return
		end
		current = mood
		local line = LINES[mood] or LINES.idle
		plate.Text = line
		if mood == "trip" or mood == "filter" or mood == "heat" or mood == "bypass" then
			upright()
		else
			relaxed()
		end
	end

	return {
		setMood = setMood,
		setMug = function(color: Color3)
			mug.Color = color
		end,
	}
end

return Operator

--!strict
-- Dusk yard: lighting, live plant state, and the shift lead in the control room.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local function loadModule(parent: Instance, name: string): any
	local child = parent:WaitForChild(name)
	if not child:IsA("ModuleScript") then
		error("[Spark Spread] Missing module " .. name)
	end
	return require(child)
end

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TickerBoard = loadModule(Shared, "TickerBoard")
local Operator = loadModule(script.Parent, "Operator")
local Yard = loadModule(script.Parent, "Yard")

local World = {}

local handles: Yard.Handles? = nil
local operator: Operator.Handle? = nil
local lastKey = ""
local lastLoad = 0
local lastHour = 0
local plumeTint = Color3.fromRGB(210, 214, 218)

local PLUME_COLOR = {
	steam = Color3.fromRGB(210, 214, 218),
	warm = Color3.fromRGB(255, 196, 150),
	blue = Color3.fromRGB(170, 206, 230),
	copper = Color3.fromRGB(214, 146, 96),
	white = Color3.fromRGB(244, 244, 248),
}

local MUG_COLOR = {
	white = Color3.fromRGB(236, 232, 226),
	cream = Color3.fromRGB(232, 214, 180),
	amber = Color3.fromRGB(196, 122, 64),
	gold = Color3.fromRGB(212, 168, 72),
}

local function dusk()
	Lighting.ClockTime = 18.85
	Lighting.Brightness = 1.35
	Lighting.Ambient = Color3.fromRGB(32, 40, 64)
	Lighting.OutdoorAmbient = Color3.fromRGB(48, 58, 92)
	Lighting.ColorShift_Top = Color3.fromRGB(18, 28, 62)
	Lighting.ColorShift_Bottom = Color3.fromRGB(70, 48, 28)
	Lighting.EnvironmentDiffuseScale = 0.4
	Lighting.EnvironmentSpecularScale = 0.35
	Lighting.GlobalShadows = true
	Lighting.FogColor = Color3.fromRGB(16, 22, 40)
	Lighting.FogStart = 90
	Lighting.FogEnd = 420

	local existing = Lighting:FindFirstChild("DuskAir")
	local air = if existing and existing:IsA("Atmosphere") then existing else Instance.new("Atmosphere")
	air.Name = "DuskAir"
	air.Density = 0.32
	air.Offset = 0.12
	air.Color = Color3.fromRGB(46, 62, 102)
	air.Decay = Color3.fromRGB(110, 78, 48)
	air.Glare = 0.15
	air.Haze = 1.4
	air.Parent = Lighting

	-- Technology is RobloxScript-only. It is set on Lighting in default.project.json.
	local bloom = Lighting:FindFirstChild("PlantBloom")
	if not (bloom and bloom:IsA("BloomEffect")) then
		if bloom then
			bloom:Destroy()
		end
		bloom = Instance.new("BloomEffect")
		bloom.Name = "PlantBloom"
		bloom.Parent = Lighting
	end
	if bloom and bloom:IsA("BloomEffect") then
		bloom.Intensity = 0.4
		bloom.Size = 16
		bloom.Threshold = 1.05
	end
	local grade = Lighting:FindFirstChild("PlantGrade")
	if not (grade and grade:IsA("ColorCorrectionEffect")) then
		if grade then
			grade:Destroy()
		end
		grade = Instance.new("ColorCorrectionEffect")
		grade.Name = "PlantGrade"
		grade.Parent = Lighting
	end
	if grade and grade:IsA("ColorCorrectionEffect") then
		grade.Saturation = -0.04
		grade.Contrast = 0.06
		grade.TintColor = Color3.fromRGB(255, 244, 230)
	end
end

local function moodFor(unit: string, heat: boolean, board: TickerBoard.Board): string
	if board.summary then
		return "summary"
	end
	if unit == "trip" then
		return "trip"
	end
	if unit == "derate" then
		return "filter"
	end
	if heat then
		return "heat"
	end
	if board.spiked then
		return "spike"
	end
	if unit == "offline" then
		return "offline"
	end
	if unit == "online" then
		return "running"
	end
	return "idle"
end

local function apply(unit: string, heat: boolean, mood: string)
	local yard = handles
	if yard == nil then
		return
	end
	local running = unit == "online" or unit == "derate" or unit == "idle"
	local plumeTransparency = if running then 0 else 1
	local load = if typeof(lastLoad) == "number" then lastLoad else 0
	for _, child in yard.plume:GetChildren() do
		if child:IsA("BasePart") then
			local base = if child.Name == "PlumeA" then 0.35 elseif child.Name == "PlumeB" then 0.5 else 0.68
			child.Transparency = if running then base else plumeTransparency
			local baseLength = child:GetAttribute("BaseLength")
			if typeof(baseLength) ~= "number" then
				baseLength = child.Size.X
				child:SetAttribute("BaseLength", baseLength)
			end
			local scale = 0.2 + 0.8 * load
			child.Size = Vector3.new(baseLength * scale, child.Size.Y, child.Size.Z)
			child.Color = plumeTint
		end
	end
	local windowColor = if running then Color3.fromRGB(255, 206, 150) else Color3.fromRGB(28, 32, 40)
	for _, child in yard.windows:GetChildren() do
		if child:IsA("BasePart") and child.Name ~= "ControlGlass" then
			child.Color = windowColor
		end
	end
	local screenColor = Color3.fromRGB(40, 48, 44)
	if mood == "trip" or mood == "filter" or mood == "bypass" then
		screenColor = Color3.fromRGB(196, 64, 48)
	elseif mood == "heat" or mood == "spike" then
		screenColor = Color3.fromRGB(232, 168, 64)
	elseif running then
		screenColor = Color3.fromRGB(84, 196, 120)
	end
	for _, child in yard.screens:GetChildren() do
		if child:IsA("BasePart") then
			child.Color = screenColor
		end
	end
	local night = lastHour <= 6 or lastHour >= 19 or lastHour < 1
	local sodiumBrightness = if night then 1.5 else 0.45
	for _, light in yard.sodium do
		light.Brightness = sodiumBrightness
	end
	local beacon = Color3.fromRGB(70, 90, 70)
	local beaconBright = 0.2
	if mood == "trip" or mood == "bypass" then
		beacon = Color3.fromRGB(220, 48, 40)
		beaconBright = 2.2
	elseif mood == "filter" or mood == "heat" then
		beacon = Color3.fromRGB(255, 170, 48)
		beaconBright = 1.8
	elseif running then
		beacon = Color3.fromRGB(70, 200, 110)
		beaconBright = 0.9
	end
	yard.statusLamp.Color = beacon
	yard.statusLight.Color = beacon
	yard.statusLight.Brightness = beaconBright
	local venting = mood == "trip" or mood == "bypass"
	for _, child in yard.vent:GetChildren() do
		if child:IsA("BasePart") and child.Name == "SteamVent" then
			child.Transparency = if venting then 0.4 else 1
		end
	end
	local hazy = running and load > 0.35
	for _, child in yard.haze:GetChildren() do
		if child:IsA("BasePart") then
			child.Transparency = if hazy then 0.62 else 1
		end
	end
	yard.stackWash.Brightness = if running then 0.4 + 1.4 * load else 0
	local clockHour = if lastHour >= 1 then lastHour % 24 else 18.85
	Lighting.ClockTime = clockHour
	local air = Lighting:FindFirstChild("DuskAir")
	local dark = (lastHour >= 1 and lastHour <= 5) or lastHour >= 20
	yard.groundFog.Transparency = if dark then 0.9 else 1
	if air and air:IsA("Atmosphere") then
		if dark then
			air.Density = 0.48
			air.Haze = 2.3
			air.Color = Color3.fromRGB(24, 32, 58)
			Lighting.FogStart = 20
			Lighting.FogEnd = 240
			Lighting.Brightness = 1.05
			Lighting.Ambient = Color3.fromRGB(26, 32, 54)
			Lighting.OutdoorAmbient = Color3.fromRGB(36, 44, 72)
		elseif clockHour >= 9 and clockHour <= 16 then
			air.Density = 0.2
			air.Haze = 0.7
			air.Color = Color3.fromRGB(176, 196, 216)
			Lighting.FogStart = 160
			Lighting.FogEnd = 640
			Lighting.Brightness = 2.15
			Lighting.Ambient = Color3.fromRGB(118, 122, 128)
			Lighting.OutdoorAmbient = Color3.fromRGB(150, 158, 166)
		else
			air.Density = 0.32
			air.Haze = 1.4
			air.Color = Color3.fromRGB(46, 62, 102)
			Lighting.FogStart = 70
			Lighting.FogEnd = 380
			Lighting.Brightness = 1.35
			Lighting.Ambient = Color3.fromRGB(32, 40, 64)
			Lighting.OutdoorAmbient = Color3.fromRGB(48, 58, 92)
		end
	end
	yard.filterLight.Brightness = if mood == "filter" then 2.2 else 0
	yard.filterLamp.Color = if mood == "filter" then Color3.fromRGB(255, 48, 40) else Color3.fromRGB(70, 24, 24)
	if heat then
		Lighting.OutdoorAmbient = Color3.fromRGB(92, 64, 48)
		Lighting.FogColor = Color3.fromRGB(42, 28, 24)
	else
		Lighting.OutdoorAmbient = Color3.fromRGB(48, 58, 92)
		Lighting.FogColor = Color3.fromRGB(16, 22, 40)
	end
	if operator then
		operator.setMood(mood)
	end
end

function World.setCosmetics(plumeName: string, mugName: string)
	plumeTint = PLUME_COLOR[plumeName] or PLUME_COLOR.steam
	if operator then
		operator.setMug(MUG_COLOR[mugName] or MUG_COLOR.white)
	end
	local yard = handles
	if yard then
		for _, child in yard.plume:GetChildren() do
			if child:IsA("BasePart") then
				child.Color = plumeTint
			end
		end
	end
end

function World.setScene(
	unit: string,
	heat: boolean,
	board: TickerBoard.Board,
	bypassMood: string?,
	loadFraction: number?,
	marketHour: number?
)
	local bypass = if typeof(bypassMood) == "string" then bypassMood else ""
	local load = if typeof(loadFraction) == "number" then math.clamp(loadFraction, 0, 1) else 0
	local hour = if typeof(marketHour) == "number" then marketHour else 0
	lastLoad = load
	lastHour = hour
	local key = unit
		.. "|"
		.. (if heat then "1" else "0")
		.. "|"
		.. TickerBoard.signature(board)
		.. "|"
		.. bypass
		.. "|"
		.. string.format("%.2f", load)
		.. "|"
		.. tostring(hour)
	if key == lastKey then
		return
	end
	lastKey = key
	local yard = handles
	if yard then
		local hourLine, loadLine, priceLine, outputLine = TickerBoard.cells(board)
		yard.ticker.set(hourLine, loadLine, priceLine, outputLine)
	end
	local mood = moodFor(unit, heat, board)
	if bypass == "bad" then
		mood = "bypass"
	elseif bypass == "lucky" then
		mood = "bypassLucky"
	end
	apply(unit, heat, mood)
end

local ticking = false

local function live()
	local yard = handles
	if yard == nil then
		return
	end
	local now = os.clock()
	local spin = now * (0.35 + 2.4 * lastLoad)
	for _, blade in yard.fans do
		local rel = blade:GetAttribute("Rel")
		local px = blade:GetAttribute("PivotX")
		local py = blade:GetAttribute("PivotY")
		local pz = blade:GetAttribute("PivotZ")
		if typeof(rel) == "CFrame" and typeof(px) == "number" and typeof(py) == "number" and typeof(pz) == "number" then
			blade.CFrame = CFrame.new(px, py, pz) * CFrame.Angles(0, spin, 0) * rel
		end
	end
	for _, lamp in yard.blinks do
		local phase = lamp:GetAttribute("Phase")
		local offset = if typeof(phase) == "number" then phase else 0
		local fast = lamp.Name == "AviationLight"
		local rate = if fast then 2 else 1
		local on = math.floor(now * rate + offset) % 2 == 0
		lamp.Transparency = if on then 0 else 0.72
	end
	local drift = 0.74 + 0.08 * math.sin(now * 1.4)
	for _, child in yard.vent:GetChildren() do
		if child:IsA("BasePart") and child.Name == "SilencerSteam" then
			child.Transparency = drift
			local px = child:GetAttribute("PivotX")
			local py = child:GetAttribute("BaseY")
			local pz = child:GetAttribute("PivotZ")
			if typeof(px) == "number" and typeof(py) == "number" and typeof(pz) == "number" then
				child.CFrame = CFrame.new(px, py + math.sin(now * 0.8 + px) * 0.35, pz)
			end
		end
	end
end

function World.start()
	dusk()
	handles = Yard.build()
	if handles then
		operator = Operator.build(handles.model)
	end
	lastKey = ""
	World.setScene("idle", false, TickerBoard.blank())
	if not ticking then
		ticking = true
		RunService.Heartbeat:Connect(live)
	end
end

return World

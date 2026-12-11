--!strict
-- Generated detail for the 1x1 yard. Repeats (rails, grating, pipe, fins, seams)
-- keep the part count in the phone range. Small parts do not collide or cast shadows.
-- The walking surface is the site pad (top at y = 1). Ground-level detail sits on it.

local Detail = {}

local GALV = Color3.fromRGB(176, 180, 184)
local STEEL = Color3.fromRGB(118, 124, 130)
local STEEL_DARK = Color3.fromRGB(62, 66, 72)
local CASING = Color3.fromRGB(214, 216, 210)
local YELLOW = Color3.fromRGB(214, 168, 32)
local PIPE = Color3.fromRGB(58, 96, 128)
local RED = Color3.fromRGB(176, 42, 36)
local LAG = Color3.fromRGB(186, 174, 146)
local SILVER = Color3.fromRGB(198, 202, 206)
local INK = Color3.fromRGB(22, 24, 28)
local WHITE = Color3.fromRGB(236, 240, 245)
local GRAVEL = Color3.fromRGB(92, 90, 84)
local ASPHALT = Color3.fromRGB(36, 38, 42)
local CONCRETE = Color3.fromRGB(168, 168, 164)
local GLASS = Color3.fromRGB(186, 210, 220)
local TREE = Color3.fromRGB(46, 72, 48)
local BARK = Color3.fromRGB(92, 74, 52)
local HILL = Color3.fromRGB(58, 68, 62)
local STEAM = Color3.fromRGB(226, 230, 232)
local ORANGE = Color3.fromRGB(196, 112, 42)

local PAD = 1.05
local SEAM = 1.35
local PIPE_SEG = 2.5

export type Kit = {
	block: (Instance, string, Vector3, CFrame, Color3, Enum.Material, boolean) -> Part,
	cylinder: (Instance, string, number, number, CFrame, Color3, Enum.Material, boolean) -> Part,
	wedge: (Instance, string, Vector3, CFrame, Color3, Enum.Material) -> WedgePart,
	neon: (Instance, string, Vector3, CFrame, Color3) -> Part,
	up: (Vector3) -> CFrame,
	site: Instance,
	gt: Instance,
	hrsg: Instance,
	st: Instance,
	acc: Instance,
	pipes: Instance,
	tanks: Instance,
	fuel: Instance,
	switchyard: Instance,
	admin: Instance,
	scenery: Instance,
	vehicles: Instance,
	vent: Instance,
	fans: { BasePart },
	blinks: { BasePart },
}

local function slim(part: BasePart)
	part.CastShadow = false
	part.CanCollide = false
	part.CanTouch = false
end

local function pipe(
	kit: Kit,
	parent: Instance,
	name: string,
	a: Vector3,
	b: Vector3,
	diameter: number,
	color: Color3,
	material: Enum.Material
)
	local delta = b - a
	local len = delta.Magnitude
	if len < 0.08 then
		return
	end
	local mid = (a + b) / 2
	local cf: CFrame
	if math.abs(delta.X) < 0.02 and math.abs(delta.Z) < 0.02 then
		cf = kit.up(mid)
	else
		cf = CFrame.lookAt(mid, b) * CFrame.Angles(0, math.rad(90), 0)
	end
	slim(kit.cylinder(parent, name, len, diameter, cf, color, material, false))
end

local function flange(kit: Kit, parent: Instance, at: Vector3, direction: Vector3, diameter: number)
	if direction.Magnitude < 0.05 then
		return
	end
	local thick = math.max(0.14, diameter * 0.32)
	local tip = at + direction.Unit * thick
	pipe(kit, parent, "Flange", at, tip, math.max(diameter * 1.75, diameter + 0.28), GALV, Enum.Material.Metal)
end

local function pipeRun(
	kit: Kit,
	parent: Instance,
	name: string,
	a: Vector3,
	b: Vector3,
	diameter: number,
	color: Color3,
	material: Enum.Material,
	sleeve: Color3?,
	supports: boolean
)
	local delta = b - a
	local len = delta.Magnitude
	if len < 0.2 then
		return
	end
	local n = math.max(1, math.floor(len / PIPE_SEG))
	local step = delta / n
	for i = 0, n - 1 do
		local p0 = a + step * i
		local p1 = a + step * (i + 1)
		pipe(kit, parent, name, p0, p1, diameter, color, material)
		if sleeve ~= nil then
			pipe(kit, parent, "Lagging", p0, p1, diameter * 1.45, sleeve, Enum.Material.Concrete)
		end
		if i % 2 == 0 then
			flange(kit, parent, p0, step, diameter)
		end
		if supports and i % 4 == 0 and p0.Y > PAD + 2 then
			pipe(
				kit,
				parent,
				"PipeSupport",
				Vector3.new(p0.X, PAD + 0.15, p0.Z),
				Vector3.new(p0.X, p0.Y, p0.Z),
				0.18,
				GALV,
				Enum.Material.Metal
			)
		end
	end
	local elbow = kit.block(
		parent,
		"Elbow",
		Vector3.new(diameter * 1.3, diameter * 1.3, diameter * 1.3),
		CFrame.new(b),
		color,
		material,
		false
	)
	elbow.Shape = Enum.PartType.Ball
	slim(elbow)
end

local function handrail(kit: Kit, parent: Instance, a: Vector3, b: Vector3)
	local lift = Vector3.new(0, 3.05, 0)
	local midLift = Vector3.new(0, 1.6, 0)
	pipe(kit, parent, "Rail", a + lift, b + lift, 0.16, YELLOW, Enum.Material.Metal)
	pipe(kit, parent, "Rail", a + midLift, b + midLift, 0.12, GALV, Enum.Material.Metal)
	local span = (Vector3.new(b.X, 0, b.Z) - Vector3.new(a.X, 0, a.Z)).Magnitude
	local posts = math.max(2, math.floor(span / 2.4) + 1)
	for i = 0, posts - 1 do
		local t = if posts <= 1 then 0 else i / (posts - 1)
		local p = a:Lerp(b, t)
		slim(
			kit.cylinder(
				parent,
				"RailPost",
				3.05,
				0.14,
				kit.up(p + Vector3.new(0, 1.52, 0)),
				GALV,
				Enum.Material.Metal,
				false
			)
		)
	end
end

local function grate(kit: Kit, parent: Instance, center: Vector3, sizeX: number, sizeZ: number, step: number)
	local nx = math.max(1, math.floor(sizeX / step))
	local nz = math.max(1, math.floor(sizeZ / step))
	for i = 0, nx - 1 do
		local x = center.X - sizeX / 2 + (i + 0.5) * (sizeX / nx)
		slim(
			kit.block(
				parent,
				"Grate",
				Vector3.new(0.07, 0.05, sizeZ),
				CFrame.new(Vector3.new(x, center.Y, center.Z)),
				GALV,
				Enum.Material.Metal,
				false
			)
		)
	end
	for i = 0, nz - 1 do
		local z = center.Z - sizeZ / 2 + (i + 0.5) * (sizeZ / nz)
		slim(
			kit.block(
				parent,
				"Grate",
				Vector3.new(sizeX, 0.05, 0.07),
				CFrame.new(Vector3.new(center.X, center.Y + 0.02, z)),
				STEEL,
				Enum.Material.Metal,
				false
			)
		)
	end
end

local function platform(kit: Kit, parent: Instance, center: Vector3, sizeX: number, sizeZ: number)
	local deck = kit.block(
		parent,
		"Deck",
		Vector3.new(sizeX, 0.22, sizeZ),
		CFrame.new(center),
		GALV,
		Enum.Material.DiamondPlate,
		true
	)
	deck.CastShadow = false
	grate(kit, parent, center + Vector3.new(0, 0.14, 0), sizeX * 0.94, sizeZ * 0.94, 0.72)
	local y = center.Y + 0.1
	local hx = sizeX / 2
	local hz = sizeZ / 2
	local west = center.X - hx
	local east = center.X + hx
	local north = center.Z + hz
	local south = center.Z - hz
	handrail(kit, parent, Vector3.new(east, y, south), Vector3.new(east, y, north))
	handrail(kit, parent, Vector3.new(west, y, north), Vector3.new(east, y, north))
	handrail(kit, parent, Vector3.new(west, y, south), Vector3.new(east, y, south))
end

local function flight(
	kit: Kit,
	parent: Instance,
	origin: Vector3,
	dir: Vector3,
	steps: number,
	rise: number,
	run: number,
	width: number
)
	for i = 0, steps - 1 do
		local pos = origin + dir * ((i + 0.5) * run) + Vector3.new(0, (i + 0.5) * rise, 0)
		local size = if math.abs(dir.X) > 0.5
			then Vector3.new(run * 0.96, rise * 0.88, width)
			else Vector3.new(width, rise * 0.88, run * 0.96)
		local tread = kit.block(parent, "Tread", size, CFrame.new(pos), GALV, Enum.Material.DiamondPlate, true)
		tread.CastShadow = false
	end
	local side = Vector3.new(-dir.Z, 0, dir.X) * (width * 0.55)
	local top = origin + dir * (steps * run) + Vector3.new(0, steps * rise, 0)
	handrail(kit, parent, origin + side, top + side)
	handrail(kit, parent, origin - side, top - side)
end

local function ladder(kit: Kit, parent: Instance, base: Vector3, height: number)
	local rungs = math.max(2, math.floor(height / 0.9))
	for i = 0, rungs - 1 do
		local y = base.Y + 0.7 + i * (height / rungs)
		pipe(
			kit,
			parent,
			"Rung",
			base + Vector3.new(-0.5, y - base.Y, 0),
			base + Vector3.new(0.5, y - base.Y, 0),
			0.1,
			YELLOW,
			Enum.Material.Metal
		)
	end
	slim(
		kit.cylinder(
			parent,
			"LadderRail",
			height,
			0.14,
			kit.up(base + Vector3.new(-0.5, height / 2, 0)),
			GALV,
			Enum.Material.Metal,
			false
		)
	)
	slim(
		kit.cylinder(
			parent,
			"LadderRail",
			height,
			0.14,
			kit.up(base + Vector3.new(0.5, height / 2, 0)),
			GALV,
			Enum.Material.Metal,
			false
		)
	)
	local hoops = math.max(1, math.floor(height / 4.5))
	for h = 1, hoops do
		local y = base.Y + h * (height / (hoops + 1))
		for k = 0, 4 do
			local ang = math.rad(-80 + k * 40)
			local offset = Vector3.new(math.sin(ang) * 1.05, 0, math.cos(ang) * 1.05)
			slim(
				kit.cylinder(
					parent,
					"Cage",
					0.55,
					0.1,
					kit.up(base + offset + Vector3.new(0, y - base.Y, 0)),
					GALV,
					Enum.Material.Metal,
					false
				)
			)
		end
	end
end

local function seams(
	kit: Kit,
	parent: Instance,
	center: Vector3,
	normal: Vector3,
	tangent: Vector3,
	width: number,
	height: number,
	inset: number
)
	local faceCenter = center + normal * inset
	local across = math.max(1, math.floor(width / SEAM))
	local upCount = math.max(1, math.floor(height / SEAM))
	for i = 0, across do
		local along = -width / 2 + i * (width / across)
		local pos = faceCenter + tangent * along
		slim(
			kit.block(
				parent,
				"Seam",
				Vector3.new(0.08, height * 0.96, 0.08),
				CFrame.new(pos),
				GALV,
				Enum.Material.Metal,
				false
			)
		)
	end
	local horizontal = if math.abs(tangent.X) > 0.5
		then Vector3.new(width, 0.08, 0.1)
		else Vector3.new(0.1, 0.08, width)
	for j = 0, upCount do
		local y = -height / 2 + j * (height / upCount)
		slim(
			kit.block(
				parent,
				"Seam",
				horizontal,
				CFrame.new(faceCenter + Vector3.new(0, y, 0)),
				STEEL,
				Enum.Material.Metal,
				false
			)
		)
	end
	local levels = math.max(2, math.floor(height / 4))
	local beam = if math.abs(tangent.X) > 0.5
		then Vector3.new(width + 0.4, 0.32, 0.32)
		else Vector3.new(0.32, 0.32, width + 0.4)
	for level = 0, levels - 1 do
		local y = -height / 2 + (level + 0.5) * (height / levels)
		local pos = faceCenter + normal * 0.28 + Vector3.new(0, y, 0)
		slim(kit.block(parent, "Buckstay", beam, CFrame.new(pos), STEEL_DARK, Enum.Material.Metal, false))
	end
end

local function lamp(kit: Kit, parent: Instance, at: Vector3, phase: number)
	local glow =
		kit.neon(parent, "PanelLamp", Vector3.new(0.22, 0.22, 0.16), CFrame.new(at), Color3.fromRGB(80, 200, 120))
	glow.Shape = Enum.PartType.Ball
	glow:SetAttribute("Phase", phase)
	table.insert(kit.blinks, glow)
end

local function signBoard(kit: Kit, parent: Instance, at: Vector3, size: Vector3, text: string, ink: Color3)
	local postBottom = if at.Y > 0.4 then at.Y else 0
	slim(
		kit.cylinder(
			parent,
			"SignPost",
			3.1,
			0.22,
			kit.up(Vector3.new(at.X, postBottom + 1.55, at.Z)),
			GALV,
			Enum.Material.Metal,
			false
		)
	)
	local board = kit.block(
		parent,
		"SignBoard",
		size,
		CFrame.lookAt(at + Vector3.new(0, 3.2, 0), at + Vector3.new(0, 3.2, 1)),
		INK,
		Enum.Material.Metal,
		false
	)
	slim(board)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextWrapped = true
	label.TextColor3 = ink
	label.Text = text
	label.Parent = gui
end

local function fan(kit: Kit, parent: Instance, center: Vector3)
	for i = 0, 11 do
		local ang = math.rad(i * 30)
		local pos = Vector3.new(center.X + math.cos(ang) * 2.35, center.Y, center.Z + math.sin(ang) * 2.35)
		slim(
			kit.block(
				parent,
				"Shroud",
				Vector3.new(0.7, 0.85, 0.28),
				CFrame.new(pos) * CFrame.Angles(0, ang, 0),
				STEEL_DARK,
				Enum.Material.Metal,
				false
			)
		)
	end
	slim(kit.cylinder(parent, "FanHub", 0.45, 0.7, kit.up(center), STEEL, Enum.Material.Metal, false))
	local pivot = CFrame.new(center)
	for i = 0, 3 do
		local rel = CFrame.Angles(0, math.rad(i * 90), 0) * CFrame.new(1.15, 0.05, 0)
		local blade =
			kit.block(parent, "FanBlade", Vector3.new(2.15, 0.08, 0.42), pivot * rel, GALV, Enum.Material.Metal, false)
		slim(blade)
		blade:SetAttribute("Rel", rel)
		blade:SetAttribute("PivotX", center.X)
		blade:SetAttribute("PivotY", center.Y)
		blade:SetAttribute("PivotZ", center.Z)
		table.insert(kit.fans, blade)
	end
end

local function truck(kit: Kit, parent: Instance, at: Vector3, color: Color3, longZ: number)
	local cf = CFrame.new(at + Vector3.new(0, 1.35, 0))
	local body = kit.block(parent, "TruckBed", Vector3.new(2.5, 1.15, longZ), cf, color, Enum.Material.Metal, true)
	body.CastShadow = false
	local cab = kit.block(
		parent,
		"TruckCab",
		Vector3.new(2.35, 1.35, 2.1),
		cf * CFrame.new(0, 0.85, -longZ * 0.32),
		STEEL_DARK,
		Enum.Material.Metal,
		true
	)
	cab.CastShadow = false
	slim(
		kit.block(
			parent,
			"TruckGlass",
			Vector3.new(2.1, 0.7, 0.12),
			cf * CFrame.new(0, 1.15, -longZ * 0.32 - 1.05),
			GLASS,
			Enum.Material.Glass,
			false
		)
	)
	for _, z in { -longZ * 0.28, longZ * 0.28 } do
		for _, x in { -1.15, 1.15 } do
			slim(
				kit.block(
					parent,
					"Wheel",
					Vector3.new(0.45, 1.15, 1.15),
					cf * CFrame.new(x, -0.7, z),
					INK,
					Enum.Material.Metal,
					false
				)
			)
		end
	end
end

local function tree(kit: Kit, parent: Instance, at: Vector3)
	slim(kit.cylinder(parent, "Trunk", 4.8, 0.55, kit.up(at + Vector3.new(0, 2.4, 0)), BARK, Enum.Material.Wood, false))
	local crown = kit.block(
		parent,
		"Crown",
		Vector3.new(4.2, 3.6, 4.2),
		CFrame.new(at + Vector3.new(0, 5.6, 0)),
		TREE,
		Enum.Material.Grass,
		false
	)
	crown.Shape = Enum.PartType.Ball
	slim(crown)
	local top = kit.block(
		parent,
		"Crown",
		Vector3.new(2.8, 2.4, 2.8),
		CFrame.new(at + Vector3.new(0.4, 7.1, 0.2)),
		Color3.fromRGB(62, 96, 58),
		Enum.Material.Grass,
		false
	)
	top.Shape = Enum.PartType.Ball
	slim(top)
end

local function relief(kit: Kit, at: Vector3)
	slim(
		kit.cylinder(
			kit.hrsg,
			"SafetyValve",
			1.15,
			0.62,
			kit.up(at + Vector3.new(0, 0.55, 0)),
			STEEL_DARK,
			Enum.Material.Metal,
			false
		)
	)
	slim(
		kit.cylinder(
			kit.hrsg,
			"Handwheel",
			0.12,
			0.85,
			CFrame.new(at + Vector3.new(0, 1.25, 0)),
			YELLOW,
			Enum.Material.Metal,
			false
		)
	)
	for i = 1, 4 do
		slim(
			kit.cylinder(
				kit.hrsg,
				"Silencer",
				0.32,
				1.15 - i * 0.12,
				kit.up(at + Vector3.new(0, 1.7 + i * 0.4, 0)),
				GALV,
				Enum.Material.Metal,
				false
			)
		)
	end
	for i = 1, 2 do
		local pos = at + Vector3.new(0, 4.1 + i * 1.15, 0)
		local puff = kit.block(
			kit.vent,
			"SilencerSteam",
			Vector3.new(0.7, 1.2, 0.7),
			CFrame.new(pos),
			STEAM,
			Enum.Material.SmoothPlastic,
			false
		)
		puff.Shape = Enum.PartType.Ball
		puff.Transparency = 0.8
		slim(puff)
		puff:SetAttribute("PivotX", pos.X)
		puff:SetAttribute("BaseY", pos.Y)
		puff:SetAttribute("PivotZ", pos.Z)
	end
end

local function panel(kit: Kit, parent: Instance, at: Vector3, name: string)
	slim(kit.block(parent, name, Vector3.new(2.4, 1.5, 0.18), CFrame.new(at), STEEL_DARK, Enum.Material.Metal, false))
	for i = 0, 3 do
		lamp(kit, parent, at + Vector3.new(-0.8 + i * 0.5, 0.25, -0.12), i)
	end
end

function Detail.dress(kit: Kit)
	-- GT enclosure: seams, louvers, doors, inlet face, lube skid, generator.
	local gtCenter = Vector3.new(-30, 6, -60)
	seams(kit, kit.gt, gtCenter, Vector3.new(0, 0, 1), Vector3.new(1, 0, 0), 24, 9, 7.2)
	seams(kit, kit.gt, gtCenter, Vector3.new(0, 0, -1), Vector3.new(1, 0, 0), 24, 9, 7.2)
	seams(kit, kit.gt, gtCenter, Vector3.new(1, 0, 0), Vector3.new(0, 0, 1), 12, 9, 13.2)
	seams(kit, kit.gt, gtCenter, Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1), 12, 9, 13.2)
	for i = 0, 15 do
		local x = -40.5 + i * 1.4
		local slat = kit.wedge(
			kit.gt,
			"Louver",
			Vector3.new(1.15, 0.32, 0.45),
			CFrame.new(Vector3.new(x, 7.2, -52.7)) * CFrame.Angles(math.rad(22), 0, 0),
			STEEL,
			Enum.Material.Metal
		)
		slim(slat)
		local lower = kit.wedge(
			kit.gt,
			"Louver",
			Vector3.new(1.15, 0.32, 0.45),
			CFrame.new(Vector3.new(x, 4.4, -52.7)) * CFrame.Angles(math.rad(22), 0, 0),
			STEEL_DARK,
			Enum.Material.Metal
		)
		slim(lower)
	end
	for i = 0, 7 do
		local z = -64.2 + i * 1.15
		slim(
			kit.wedge(
				kit.gt,
				"Louver",
				Vector3.new(0.45, 0.32, 1.05),
				CFrame.new(Vector3.new(-16.7, 6.2, z)) * CFrame.Angles(0, 0, math.rad(-22)),
				STEEL,
				Enum.Material.Metal
			)
		)
	end
	slim(
		kit.block(
			kit.gt,
			"AccessDoor",
			Vector3.new(3.2, 6.2, 0.18),
			CFrame.new(Vector3.new(-24, 4.2, -52.6)),
			CASING,
			Enum.Material.Metal,
			false
		)
	)
	slim(
		kit.block(
			kit.gt,
			"AccessDoor",
			Vector3.new(2.4, 6.2, 0.18),
			CFrame.new(Vector3.new(-36, 4.2, -52.6)),
			CASING,
			Enum.Material.Metal,
			false
		)
	)
	slim(
		kit.cylinder(
			kit.gt,
			"DoorHandle",
			0.35,
			0.28,
			CFrame.new(Vector3.new(-22.5, 4.2, -52.4)),
			YELLOW,
			Enum.Material.Metal,
			false
		)
	)
	slim(
		kit.cylinder(
			kit.gt,
			"DoorHandle",
			0.35,
			0.28,
			CFrame.new(Vector3.new(-34.8, 4.2, -52.4)),
			YELLOW,
			Enum.Material.Metal,
			false
		)
	)
	for row = 0, 4 do
		for col = 0, 7 do
			local dirty = (row + col) % 3 == 0
			local mediaColor = if dirty then Color3.fromRGB(150, 142, 120) else Color3.fromRGB(214, 216, 208)
			slim(
				kit.block(
					kit.gt,
					"FilterMedia",
					Vector3.new(0.22, 0.95, 0.4),
					CFrame.new(Vector3.new(-50.35, 3.1 + row * 1.15, -62.1 + col * 0.55)),
					mediaColor,
					Enum.Material.DiamondPlate,
					false
				)
			)
		end
	end
	slim(
		kit.wedge(
			kit.gt,
			"WeatherHood",
			Vector3.new(6.2, 1.4, 2.2),
			CFrame.new(Vector3.new(-51.6, 8.6, -60)) * CFrame.Angles(0, 0, math.rad(90)),
			GALV,
			Enum.Material.Metal
		)
	)
	slim(
		kit.wedge(
			kit.gt,
			"WeatherHood",
			Vector3.new(2.2, 1.1, 1.4),
			CFrame.new(Vector3.new(-52.2, 8.2, -62.4)) * CFrame.Angles(0, math.rad(25), math.rad(80)),
			GALV,
			Enum.Material.Metal
		)
	)
	slim(
		kit.block(
			kit.gt,
			"LubeSkid",
			Vector3.new(6.5, 0.28, 3.2),
			CFrame.new(Vector3.new(-30, PAD + 0.2, -71.2)),
			GALV,
			Enum.Material.DiamondPlate,
			false
		)
	)
	slim(
		kit.cylinder(
			kit.gt,
			"LubeReservoir",
			4.2,
			1.35,
			CFrame.new(Vector3.new(-30, PAD + 1.15, -71.2)),
			LAG,
			Enum.Material.Metal,
			false
		)
	)
	slim(
		kit.block(
			kit.gt,
			"LubePump",
			Vector3.new(0.9, 0.8, 0.9),
			CFrame.new(Vector3.new(-27.2, PAD + 0.7, -70.2)),
			STEEL_DARK,
			Enum.Material.Metal,
			false
		)
	)
	slim(
		kit.block(
			kit.gt,
			"LubePump",
			Vector3.new(0.9, 0.8, 0.9),
			CFrame.new(Vector3.new(-32.6, PAD + 0.7, -70.2)),
			STEEL_DARK,
			Enum.Material.Metal,
			false
		)
	)
	pipeRun(
		kit,
		kit.gt,
		"LubeOil",
		Vector3.new(-30, PAD + 1.5, -71.2),
		Vector3.new(-30, PAD + 2.2, -66.5),
		0.28,
		YELLOW,
		Enum.Material.Metal,
		nil,
		false
	)
	slim(
		kit.cylinder(
			kit.gt,
			"GeneratorHousing",
			7.5,
			3.2,
			CFrame.new(Vector3.new(-46, 3.3, -51.5)),
			STEEL_DARK,
			Enum.Material.Metal,
			false
		)
	)
	for i = 0, 5 do
		slim(
			kit.cylinder(
				kit.gt,
				"GeneratorRib",
				0.18,
				3.5,
				CFrame.new(Vector3.new(-49 + i * 1.2, 3.3, -51.5)),
				GALV,
				Enum.Material.Metal,
				false
			)
		)
	end
	slim(
		kit.block(
			kit.gt,
			"TerminalBox",
			Vector3.new(1.6, 1.3, 0.8),
			CFrame.new(Vector3.new(-46, 3.2, -49.4)),
			CASING,
			Enum.Material.Metal,
			false
		)
	)
	for i = 0, 5 do
		slim(
			kit.cylinder(
				kit.gt,
				"Terminal",
				0.7,
				0.22,
				kit.up(Vector3.new(-46.6 + i * 0.25, 4.1, -49.3)),
				GLASS,
				Enum.Material.SmoothPlastic,
				false
			)
		)
	end
	panel(kit, kit.gt, Vector3.new(-22.5, 4.6, -52.5), "GtPanel")
	handrail(kit, kit.gt, Vector3.new(-42, 11.1, -53.2), Vector3.new(-18, 11.1, -53.2))

	-- HRSG casing, platforms, drums piping, valves, stack access, CEMS.
	local hrsgCenter = Vector3.new(-8, 13, -66)
	seams(kit, kit.hrsg, hrsgCenter, Vector3.new(0, 0, 1), Vector3.new(1, 0, 0), 15, 22, 7.2)
	seams(kit, kit.hrsg, hrsgCenter, Vector3.new(0, 0, -1), Vector3.new(1, 0, 0), 15, 22, 7.2)
	seams(kit, kit.hrsg, hrsgCenter, Vector3.new(1, 0, 0), Vector3.new(0, 0, 1), 13, 22, 8.2)
	seams(kit, kit.hrsg, hrsgCenter, Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1), 13, 22, 8.2)
	for _, corner in
		{
			Vector3.new(-16.2, 13, -73.2),
			Vector3.new(0.2, 13, -73.2),
			Vector3.new(-16.2, 13, -58.8),
			Vector3.new(0.2, 13, -58.8),
		}
	do
		slim(
			kit.block(
				kit.hrsg,
				"CornerColumn",
				Vector3.new(0.45, 22, 0.45),
				CFrame.new(corner),
				STEEL_DARK,
				Enum.Material.Metal,
				false
			)
		)
	end
	platform(kit, kit.hrsg, Vector3.new(3.4, 8, -66), 5.2, 12)
	platform(kit, kit.hrsg, Vector3.new(3.4, 14.6, -66), 5.2, 12)
	platform(kit, kit.hrsg, Vector3.new(3.4, 21.2, -66), 5.2, 10)
	flight(kit, kit.hrsg, Vector3.new(6.5, 1.15, -60.2), Vector3.new(0, 0, 1), 10, 0.68, 0.55, 2.1)
	flight(kit, kit.hrsg, Vector3.new(6.5, 8, -71.8), Vector3.new(0, 0, -1), 10, 0.66, 0.5, 2.1)
	flight(kit, kit.hrsg, Vector3.new(6.5, 14.6, -60.2), Vector3.new(0, 0, 1), 10, 0.66, 0.5, 2.1)
	for _, x in { -13.2, -2.8 } do
		pipe(
			kit,
			kit.hrsg,
			"Downcomer",
			Vector3.new(x, 4, -58.2),
			Vector3.new(x, 25.2, -58.2),
			0.55,
			PIPE,
			Enum.Material.Metal
		)
		pipe(
			kit,
			kit.hrsg,
			"Riser",
			Vector3.new(x + 0.85, 6, -57.5),
			Vector3.new(x + 0.85, 25.4, -57.5),
			0.4,
			SILVER,
			Enum.Material.Metal
		)
		for band = 0, 4 do
			flange(kit, kit.hrsg, Vector3.new(x, 6 + band * 4, -58.2), Vector3.new(0, 1, 0), 0.55)
		end
	end
	for _, x in { -12.4, -3.6 } do
		pipe(
			kit,
			kit.hrsg,
			"Downcomer",
			Vector3.new(x, 4, -73.8),
			Vector3.new(x, 24.6, -73.8),
			0.5,
			PIPE,
			Enum.Material.Metal
		)
	end
	relief(kit, Vector3.new(-12, 27.3, -63))
	relief(kit, Vector3.new(-4, 27.3, -63))
	relief(kit, Vector3.new(-12, 27.3, -69))
	relief(kit, Vector3.new(-4, 27.3, -69))
	panel(kit, kit.hrsg, Vector3.new(3.2, 9.2, -61), "SamplePanel")
	for i = 0, 5 do
		slim(
			kit.block(
				kit.hrsg,
				"Breeching",
				Vector3.new(4.2, 0.18, 1.1),
				CFrame.new(Vector3.new(-8, 19.2 + (i % 2) * 2.4, -72.2 - i * 0.45)),
				STEEL,
				Enum.Material.Metal,
				false
			)
		)
	end
	platform(kit, kit.hrsg, Vector3.new(-3.2, 18, -74), 4.2, 6)
	ladder(kit, kit.hrsg, Vector3.new(-4.6, 1.1, -74), 34)
	slim(
		kit.block(
			kit.hrsg,
			"CemsShelter",
			Vector3.new(4.2, 3.2, 3.4),
			CFrame.new(Vector3.new(3.5, PAD + 1.7, -84)),
			CASING,
			Enum.Material.Concrete,
			true
		)
	)
	slim(
		kit.wedge(
			kit.hrsg,
			"CemsRoof",
			Vector3.new(3.4, 0.8, 4.4),
			CFrame.new(Vector3.new(3.5, PAD + 3.6, -84)) * CFrame.Angles(0, math.rad(90), 0),
			STEEL_DARK,
			Enum.Material.Metal
		)
	)
	for i = 0, 3 do
		pipe(
			kit,
			kit.hrsg,
			"SampleLine",
			Vector3.new(3.2, PAD + 2.2, -82.4),
			Vector3.new(-2 + i * 0.4, 16, -73),
			0.16,
			YELLOW,
			Enum.Material.Metal
		)
	end

	-- Steam turbine hood, crossover, main steam and valve blocks.
	slim(
		kit.cylinder(
			kit.st,
			"TurbineHood",
			22,
			4.4,
			CFrame.new(Vector3.new(22, 12.15, -58)),
			CASING,
			Enum.Material.Metal,
			false
		)
	)
	for i = 0, 9 do
		slim(
			kit.cylinder(
				kit.st,
				"HoodRib",
				0.16,
				4.7,
				CFrame.new(Vector3.new(12.5 + i * 2.1, 12.15, -58)),
				GALV,
				Enum.Material.Metal,
				false
			)
		)
	end
	pipeRun(
		kit,
		kit.st,
		"Crossover",
		Vector3.new(14, 7.2, -58),
		Vector3.new(18, 10.4, -58),
		1.15,
		SILVER,
		Enum.Material.Metal,
		LAG,
		false
	)
	pipeRun(
		kit,
		kit.st,
		"Crossover",
		Vector3.new(18, 10.4, -58),
		Vector3.new(26, 10.4, -58),
		1.15,
		SILVER,
		Enum.Material.Metal,
		LAG,
		false
	)
	pipeRun(
		kit,
		kit.st,
		"Crossover",
		Vector3.new(26, 10.4, -58),
		Vector3.new(30, 7.2, -58),
		1.15,
		SILVER,
		Enum.Material.Metal,
		LAG,
		false
	)
	pipeRun(
		kit,
		kit.pipes,
		"MainSteam",
		Vector3.new(-6, 22, -60),
		Vector3.new(8, 12.5, -54),
		1.35,
		SILVER,
		Enum.Material.Metal,
		LAG,
		true
	)
	pipeRun(
		kit,
		kit.pipes,
		"MainSteam",
		Vector3.new(8, 12.5, -54),
		Vector3.new(16, 9.2, -57),
		1.35,
		SILVER,
		Enum.Material.Metal,
		LAG,
		true
	)
	slim(
		kit.block(
			kit.st,
			"StopValve",
			Vector3.new(1.6, 1.8, 1.4),
			CFrame.new(Vector3.new(14.2, 8.2, -56.2)),
			STEEL_DARK,
			Enum.Material.Metal,
			false
		)
	)
	slim(
		kit.block(
			kit.st,
			"ControlValve",
			Vector3.new(1.5, 1.6, 1.3),
			CFrame.new(Vector3.new(16.4, 8, -56.6)),
			STEEL_DARK,
			Enum.Material.Metal,
			false
		)
	)
	slim(
		kit.cylinder(
			kit.st,
			"Handwheel",
			0.14,
			0.9,
			CFrame.new(Vector3.new(14.2, 9.3, -56.2)),
			YELLOW,
			Enum.Material.Metal,
			false
		)
	)
	slim(
		kit.cylinder(
			kit.st,
			"Handwheel",
			0.14,
			0.9,
			CFrame.new(Vector3.new(16.4, 9, -56.6)),
			YELLOW,
			Enum.Material.Metal,
			false
		)
	)
	panel(kit, kit.st, Vector3.new(22, 6.4, -49.7), "StPanel")

	-- Air-cooled condenser: shrouds, blades, A-frame, steam duct.
	for _, x in { 18, 24, 30 } do
		for _, z in { -86, -80 } do
			fan(kit, kit.acc, Vector3.new(x, 8.9, z))
		end
	end
	for side = -1, 1, 2 do
		for i = 0, 11 do
			local z = -86.4 + i * 1.15
			local low = Vector3.new(24 + side * 1.4, 1.7, z)
			local high = Vector3.new(24 + side * 8.5, 7.15, z)
			pipe(kit, kit.acc, "AccTube", low, high, 0.28, SILVER, Enum.Material.Metal)
			for f = 0, 2 do
				local p = low:Lerp(high, 0.28 + f * 0.22)
				slim(
					kit.block(
						kit.acc,
						"Fin",
						Vector3.new(0.08, 0.65, 0.65),
						CFrame.new(p),
						GALV,
						Enum.Material.Metal,
						false
					)
				)
			end
		end
		pipe(
			kit,
			kit.acc,
			"AccHeader",
			Vector3.new(24 + side * 8.5, 7.3, -86.4),
			Vector3.new(24 + side * 8.5, 7.3, -73.8),
			0.55,
			SILVER,
			Enum.Material.Metal
		)
	end
	pipeRun(
		kit,
		kit.acc,
		"SteamDuct",
		Vector3.new(22, 6.4, -66),
		Vector3.new(24, 7.2, -74),
		1.5,
		SILVER,
		Enum.Material.Metal,
		LAG,
		false
	)

	-- Pipe rack tiers: steam, feedwater, fuel gas, fire water.
	type Line = { color: Color3, sleeve: Color3?, name: string, diameter: number }
	local services: { Line } = {
		{ color = SILVER, sleeve = LAG, name = "SteamLine", diameter = 0.72 },
		{ color = PIPE, sleeve = nil, name = "Feedwater", diameter = 0.42 },
		{ color = YELLOW, sleeve = nil, name = "FuelGas", diameter = 0.38 },
		{ color = RED, sleeve = nil, name = "FireWater", diameter = 0.34 },
	}
	local heights = { 6.3, 7.5, 8.9 }
	for _, height in heights do
		for index, service in services do
			local z = -55.4 + (index - 1) * 0.55
			pipeRun(
				kit,
				kit.pipes,
				service.name,
				Vector3.new(-20, height, z),
				Vector3.new(16, height, z),
				service.diameter,
				service.color,
				Enum.Material.Metal,
				service.sleeve,
				true
			)
		end
	end
	for i = 0, 5 do
		slim(
			kit.cylinder(
				kit.pipes,
				"Handwheel",
				0.12,
				0.7,
				CFrame.new(Vector3.new(-16 + i * 4, 5.4, -52.8)),
				YELLOW,
				Enum.Material.Metal,
				false
			)
		)
	end

	-- Switchyard, transformer radiators, trays, breakers.
	for _, x in { 48, 52, 56 } do
		for fin = 0, 9 do
			slim(
				kit.block(
					kit.switchyard,
					"Radiator",
					Vector3.new(0.08, 2.5, 1.5),
					CFrame.new(Vector3.new(x - 1.2 + fin * 0.26, 3.5, -46.15)),
					STEEL,
					Enum.Material.CorrodedMetal,
					false
				)
			)
		end
		slim(
			kit.cylinder(
				kit.switchyard,
				"Conservator",
				2.2,
				0.55,
				CFrame.new(Vector3.new(x, 6.3, -48)),
				GALV,
				Enum.Material.Metal,
				false
			)
		)
	end
	local wall = kit.block(
		kit.switchyard,
		"Firewall",
		Vector3.new(1.1, 8.2, 16),
		CFrame.new(Vector3.new(40, 5.2, -48)),
		CONCRETE,
		Enum.Material.Concrete,
		true
	)
	wall.CastShadow = true
	for i = 0, 3 do
		slim(
			kit.block(
				kit.switchyard,
				"FirewallRib",
				Vector3.new(0.35, 7.4, 0.35),
				CFrame.new(Vector3.new(40.6, 5, -54 + i * 4)),
				CONCRETE,
				Enum.Material.Concrete,
				false
			)
		)
	end
	local function tray(a: Vector3, b: Vector3)
		local side = Vector3.new(0, 0, 0.35)
		if math.abs(b.X - a.X) < 0.2 then
			side = Vector3.new(0.35, 0, 0)
		end
		pipe(kit, kit.switchyard, "TrayRail", a + side, b + side, 0.12, GALV, Enum.Material.Metal)
		pipe(kit, kit.switchyard, "TrayRail", a - side, b - side, 0.12, GALV, Enum.Material.Metal)
		local span = (b - a).Magnitude
		local n = math.max(2, math.floor(span / 0.75))
		for i = 0, n do
			local p = a:Lerp(b, i / n)
			local rung = if math.abs(side.X) > 0.2 then Vector3.new(0.08, 0.08, 0.7) else Vector3.new(0.7, 0.08, 0.08)
			slim(kit.block(kit.switchyard, "TrayRung", rung, CFrame.new(p), YELLOW, Enum.Material.Metal, false))
		end
	end
	tray(Vector3.new(44, 5.3, -46), Vector3.new(70, 5.3, -46))
	tray(Vector3.new(52, 4.4, -48), Vector3.new(52, 4.4, -38))
	local breakerSpots = {
		Vector3.new(46, 0, -42),
		Vector3.new(52, 0, -42),
		Vector3.new(58, 0, -42),
		Vector3.new(46, 0, -45),
		Vector3.new(52, 0, -45),
		Vector3.new(58, 0, -45),
	}
	for index, spot in breakerSpots do
		local base = Vector3.new(spot.X, PAD + 0.9, spot.Z)
		slim(
			kit.block(
				kit.switchyard,
				"Breaker",
				Vector3.new(1.3, 1.6, 0.9),
				CFrame.new(base),
				STEEL_DARK,
				Enum.Material.Metal,
				false
			)
		)
		slim(
			kit.cylinder(
				kit.switchyard,
				"BreakerBushing",
				1.3,
				0.28,
				kit.up(base + Vector3.new(0, 1.3, 0)),
				GLASS,
				Enum.Material.SmoothPlastic,
				false
			)
		)
		slim(
			kit.block(
				kit.switchyard,
				"Disconnect",
				Vector3.new(0.12, 1.8, 0.12),
				CFrame.new(base + Vector3.new(0.8, 1.2, 0)) * CFrame.Angles(0, 0, math.rad(18)),
				GALV,
				Enum.Material.Metal,
				false
			)
		)
		lamp(kit, kit.switchyard, base + Vector3.new(0, 0.4, -0.5), index)
	end
	local function sag(a: Vector3, b: Vector3, droop: number, segments: number)
		for i = 0, segments - 1 do
			local t0 = i / segments
			local t1 = (i + 1) / segments
			local function point(t: number): Vector3
				local p = a:Lerp(b, t)
				return Vector3.new(p.X, p.Y - math.sin(t * math.pi) * droop, p.Z)
			end
			pipe(kit, kit.switchyard, "Conductor", point(t0), point(t1), 0.12, INK, Enum.Material.Metal)
		end
	end
	for phase = -1, 1 do
		local y = 15.2 + phase * 0.8
		sag(Vector3.new(46, y, -40), Vector3.new(58, y, -40), 0.8, 5)
		sag(Vector3.new(58, y, -40), Vector3.new(84, y + 0.6, -40), 2.4, 8)
		for _, x in { 46, 52, 58 } do
			if phase == 0 then
				for disc = 0, 6 do
					slim(
						kit.cylinder(
							kit.switchyard,
							"Insulator",
							0.12,
							0.5,
							kit.up(Vector3.new(x, 15.6 - disc * 0.28, -40)),
							GLASS,
							Enum.Material.Glass,
							false
						)
					)
				end
			end
		end
	end

	-- Ground, vehicles, signs, windsocks, skyline.
	slim(
		kit.block(
			kit.site,
			"Gravel",
			Vector3.new(70, 0.06, 78),
			CFrame.new(Vector3.new(-22, PAD, -62)),
			GRAVEL,
			Enum.Material.Slate,
			false
		)
	)
	slim(
		kit.block(
			kit.site,
			"Gravel",
			Vector3.new(40, 0.06, 50),
			CFrame.new(Vector3.new(48, PAD, -70)),
			GRAVEL,
			Enum.Material.Slate,
			false
		)
	)
	slim(
		kit.block(
			kit.site,
			"RoadWear",
			Vector3.new(7.2, 0.05, 78),
			CFrame.new(Vector3.new(22, PAD + 0.05, -52)),
			ASPHALT,
			Enum.Material.Asphalt,
			false
		)
	)
	for i = 0, 14 do
		slim(
			kit.block(
				kit.site,
				"LaneDash",
				Vector3.new(0.18, 0.04, 1.6),
				CFrame.new(Vector3.new(22, PAD + 0.1, -14 - i * 5)),
				YELLOW,
				Enum.Material.SmoothPlastic,
				false
			)
		)
	end
	for i = 0, 4 do
		slim(
			kit.block(
				kit.site,
				"LaneDash",
				Vector3.new(0.18, 0.04, 1.6),
				CFrame.new(Vector3.new(22, 0.36, 8 - i * 3.2)),
				YELLOW,
				Enum.Material.SmoothPlastic,
				false
			)
		)
	end
	slim(
		kit.block(
			kit.site,
			"EdgeLine",
			Vector3.new(0.16, 0.04, 70),
			CFrame.new(Vector3.new(18.6, PAD + 0.1, -48)),
			WHITE,
			Enum.Material.SmoothPlastic,
			false
		)
	)
	slim(
		kit.block(
			kit.site,
			"EdgeLine",
			Vector3.new(0.16, 0.04, 70),
			CFrame.new(Vector3.new(25.4, PAD + 0.1, -48)),
			WHITE,
			Enum.Material.SmoothPlastic,
			false
		)
	)
	for i = 0, 7 do
		slim(
			kit.block(
				kit.site,
				"Curb",
				Vector3.new(0.35, 0.28, 3.2),
				CFrame.new(Vector3.new(16.6, 0.2, 6 - i * 1.6)),
				CONCRETE,
				Enum.Material.Concrete,
				false
			)
		)
		slim(
			kit.block(
				kit.site,
				"Curb",
				Vector3.new(0.35, 0.28, 3.2),
				CFrame.new(Vector3.new(27.4, 0.2, 6 - i * 1.6)),
				CONCRETE,
				Enum.Material.Concrete,
				false
			)
		)
	end
	for _, spot in
		{
			Vector3.new(15.2, 1.15, 4),
			Vector3.new(28.8, 1.15, 4),
			Vector3.new(15.2, 1.15, -2),
			Vector3.new(28.8, 1.15, -2),
		}
	do
		slim(kit.cylinder(kit.site, "Bollard", 2.1, 0.38, kit.up(spot), YELLOW, Enum.Material.Metal, true))
	end
	slim(
		kit.block(
			kit.site,
			"EquipPad",
			Vector3.new(30, 0.16, 18),
			CFrame.new(Vector3.new(-30, PAD + 0.1, -60)),
			CONCRETE,
			Enum.Material.Concrete,
			false
		)
	)
	slim(
		kit.block(
			kit.site,
			"EquipPad",
			Vector3.new(20, 0.16, 20),
			CFrame.new(Vector3.new(-8, PAD + 0.1, -66)),
			CONCRETE,
			Enum.Material.Concrete,
			false
		)
	)
	slim(
		kit.block(
			kit.site,
			"EquipPad",
			Vector3.new(32, 0.16, 20),
			CFrame.new(Vector3.new(22, PAD + 0.1, -58)),
			CONCRETE,
			Enum.Material.Concrete,
			false
		)
	)
	truck(kit, kit.vehicles, Vector3.new(-40, PAD, -15), Color3.fromRGB(196, 122, 48), 6.2)
	truck(kit, kit.vehicles, Vector3.new(-33, PAD, -16.2), STEEL, 5.4)
	truck(kit, kit.vehicles, Vector3.new(-26.5, PAD, -14.6), Color3.fromRGB(48, 70, 96), 4.6)
	truck(kit, kit.vehicles, Vector3.new(-31, PAD, -22), Color3.fromRGB(150, 48, 40), 4.2)
	signBoard(kit, kit.site, Vector3.new(8, 0, -5), Vector3.new(8.4, 2.2, 0.18), "Spark Spread Energy Center", WHITE)
	signBoard(
		kit,
		kit.switchyard,
		Vector3.new(44, PAD, -34),
		Vector3.new(4.6, 1.5, 0.16),
		"Danger: high voltage",
		YELLOW
	)
	signBoard(
		kit,
		kit.gt,
		Vector3.new(-36, PAD, -50),
		Vector3.new(5.2, 1.35, 0.16),
		"Hearing protection required",
		WHITE
	)
	local function sock(at: Vector3)
		local baseY = if at.Y > 0.4 then at.Y else 0
		slim(
			kit.cylinder(
				kit.site,
				"WindsockPole",
				6.2,
				0.18,
				kit.up(Vector3.new(at.X, baseY + 3.1, at.Z)),
				GALV,
				Enum.Material.Metal,
				false
			)
		)
		for i = 1, 5 do
			slim(
				kit.cylinder(
					kit.site,
					"Windsock",
					0.7,
					0.95 - i * 0.12,
					CFrame.new(Vector3.new(at.X + i * 0.65, baseY + 6.1, at.Z))
						* CFrame.Angles(0, math.rad(78), math.rad(8)),
					ORANGE,
					Enum.Material.Fabric,
					false
				)
			)
		end
	end
	sock(Vector3.new(34, 0, -6))
	sock(Vector3.new(-62, PAD, -24))
	for x = -88, 96, 8 do
		tree(kit, kit.scenery, Vector3.new(x, 0, -122))
	end
	for z = -30, -100, 18 do
		tree(kit, kit.scenery, Vector3.new(-102, 0, z))
		tree(kit, kit.scenery, Vector3.new(108, 0, z))
	end
	for i = 0, 6 do
		local height = 10 + (i % 3) * 3
		local hill = kit.wedge(
			kit.scenery,
			"Hill",
			Vector3.new(28, height, 22),
			CFrame.new(Vector3.new(-80 + i * 26, height / 2, -138)) * CFrame.Angles(0, math.rad(180), 0),
			HILL,
			Enum.Material.Grass
		)
		slim(hill)
	end
end

return Detail

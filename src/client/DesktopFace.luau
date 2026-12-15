--!strict
-- Desktop Variant A board. Two columns inside a fixed frame. The phone column stays separate.

local GoalChips = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("GoalChips"))

local DesktopFace = {}

local PIPE = {
	fuel = Color3.fromRGB(224, 167, 58),
	hp = Color3.fromRGB(255, 143, 107),
	lp = Color3.fromRGB(207, 216, 227),
	cond = Color3.fromRGB(63, 160, 238),
	electric = Color3.fromRGB(83, 214, 192),
	idle = Color3.fromRGB(74, 82, 92),
}

local PLOT_W = 432
local PLOT_H = 88
local INK = Color3.fromRGB(236, 240, 245)
local MUTED = Color3.fromRGB(152, 163, 176)
local GOLD = Color3.fromRGB(216, 189, 106)

local function box(parent: Instance, color: Color3, radius: number): Frame
	local frame = Instance.new("Frame")
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = frame
	return frame
end

local function text(parent: Instance, value: string, size: number, color: Color3, bold: boolean): TextLabel
	local item = Instance.new("TextLabel")
	item.BackgroundTransparency = 1
	item.FontFace = Font.new(
		"rbxasset://fonts/families/BuilderSans.json",
		if bold then Enum.FontWeight.Bold else Enum.FontWeight.Medium,
		Enum.FontStyle.Normal
	)
	item.TextSize = size
	item.TextColor3 = color
	item.TextXAlignment = Enum.TextXAlignment.Left
	item.TextYAlignment = Enum.TextYAlignment.Center
	item.TextWrapped = false
	item.Text = value
	item.Parent = parent
	return item
end

local function richValue(amount: string, unit: string, unitSize: number): string
	return amount .. string.format('<font size="%d" color="#98a3b0"> %s</font>', unitSize, unit)
end

local function disc(parent: Instance, x: number, y: number, size: number, color: Color3): Frame
	local circle = box(parent, color, math.floor(size / 2))
	circle.Position = UDim2.fromOffset(x, y)
	circle.Size = UDim2.fromOffset(size, size)
	local round = circle:FindFirstChildOfClass("UICorner")
	if round then
		round.CornerRadius = UDim.new(1, 0)
	end
	return circle
end

local function stroke(parent: Instance, color: Color3, thickness: number): UIStroke
	local line = Instance.new("UIStroke")
	line.Color = color
	line.Thickness = thickness
	line.Parent = parent
	return line
end

local function pipe(
	parent: Instance,
	flow: { Frame },
	x: number,
	y: number,
	wide: number,
	tall: number,
	color: Color3,
	axis: string,
	dotColor: Color3
): Frame
	local bar = Instance.new("Frame")
	bar.Name = "Pipe"
	bar.BackgroundColor3 = color
	bar.BorderSizePixel = 0
	bar.Position = UDim2.fromOffset(x, y)
	bar.Size = UDim2.fromOffset(math.max(wide, 4), math.max(tall, 4))
	bar.ZIndex = 1
	bar.Parent = parent
	local cap = Instance.new("UICorner")
	cap.CornerRadius = UDim.new(1, 0)
	cap.Parent = bar
	local dot = Instance.new("Frame")
	dot.Name = "Flow"
	dot.BackgroundColor3 = dotColor
	dot.BorderSizePixel = 0
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.fromScale(0.5, 0.5)
	dot.Size = UDim2.fromOffset(6, 6)
	dot.ZIndex = 4
	dot.Visible = false
	dot:SetAttribute("DesktopFlow", true)
	dot:SetAttribute("FlowAxis", axis)
	dot.Parent = bar
	local dotRound = Instance.new("UICorner")
	dotRound.CornerRadius = UDim.new(1, 0)
	dotRound.Parent = dot
	table.insert(flow, dot)
	return bar
end

local function chart(parent: Instance, title: string, ink: Color3): { [string]: any }
	local card = box(parent, Color3.fromRGB(18, 22, 27), 10)
	card.Size = UDim2.new(1, 0, 0, 128)
	card.ClipsDescendants = false
	local caption = text(card, title, 12, MUTED, true)
	caption.Position = UDim2.fromOffset(40, 2)
	caption.Size = UDim2.new(0.5, 0, 0, 14)
	local value = text(card, "—", 18, ink, true)
	value.RichText = true
	value.Position = UDim2.new(1, -8, 0, 2)
	value.Size = UDim2.new(0.42, 0, 0, 20)
	value.TextXAlignment = Enum.TextXAlignment.Right
	value.AnchorPoint = Vector2.new(1, 0)
	local yHigh = text(card, "—", 11, Color3.fromRGB(108, 118, 132), false)
	yHigh.Position = UDim2.fromOffset(0, 18)
	yHigh.Size = UDim2.fromOffset(32, 12)
	yHigh.TextXAlignment = Enum.TextXAlignment.Right
	local yMid = text(card, "—", 11, Color3.fromRGB(108, 118, 132), false)
	yMid.Position = UDim2.fromOffset(0, 58)
	yMid.Size = UDim2.fromOffset(32, 12)
	yMid.TextXAlignment = Enum.TextXAlignment.Right
	local yLow = text(card, "0", 11, Color3.fromRGB(108, 118, 132), false)
	yLow.Position = UDim2.fromOffset(0, 96)
	yLow.Size = UDim2.fromOffset(32, 12)
	yLow.TextXAlignment = Enum.TextXAlignment.Right
	local plot = Instance.new("Frame")
	plot.Name = "Plot"
	plot.BackgroundColor3 = Color3.fromRGB(15, 19, 23)
	plot.BorderSizePixel = 0
	plot.Position = UDim2.fromOffset(36, 20)
	plot.Size = UDim2.fromOffset(PLOT_W, PLOT_H)
	plot.ClipsDescendants = true
	plot.Parent = card
	for _, frac in { 0, 0.5, 1 } do
		local grid = Instance.new("Frame")
		grid.BackgroundColor3 = Color3.fromRGB(38, 45, 53)
		grid.BorderSizePixel = 0
		grid.Position = UDim2.fromScale(0, frac)
		grid.Size = UDim2.new(1, 0, 0, 1)
		grid.ZIndex = 1
		grid.Parent = plot
	end
	local ticks = { "12a", "6a", "12p", "6p", "12a" }
	for index, label in ticks do
		local tick = text(card, label, 11, Color3.fromRGB(108, 118, 132), false)
		tick.AnchorPoint = Vector2.new(0.5, 0)
		tick.Position = UDim2.fromOffset(36 + ((index - 1) / 4) * PLOT_W, 110)
		tick.Size = UDim2.fromOffset(36, 12)
		tick.TextXAlignment = Enum.TextXAlignment.Center
		local mark = Instance.new("Frame")
		mark.BackgroundColor3 = Color3.fromRGB(34, 41, 48)
		mark.BorderSizePixel = 0
		mark.Position = UDim2.fromScale((index - 1) / 4, 0)
		mark.Size = UDim2.new(0, 1, 1, 0)
		mark.Parent = plot
	end
	local function marks(name: string, count: number, wide: number, tall: number, color: Color3): { Frame }
		local list = {}
		for _ = 1, count do
			local mark = Instance.new("Frame")
			mark.Name = name
			mark.AnchorPoint = Vector2.new(0.5, 0.5)
			mark.BorderSizePixel = 0
			mark.BackgroundColor3 = color
			mark.BackgroundTransparency = if name == "Area" then 0.78 else 0
			mark.Size = UDim2.fromOffset(wide, tall)
			mark.Visible = false
			mark.ZIndex = if name == "Area" then 1 else 3
			mark.Parent = plot
			table.insert(list, mark)
		end
		return list
	end
	local now = Instance.new("Frame")
	now.Name = "Now"
	now.BackgroundColor3 = GOLD
	now.BorderSizePixel = 0
	now.AnchorPoint = Vector2.new(0.5, 0)
	now.Size = UDim2.new(0, 2, 1, 0)
	now.Position = UDim2.fromScale(0, 0)
	now.ZIndex = 4
	now.Parent = plot
	local nowLabel = text(plot, "NOW", 10, GOLD, true)
	nowLabel.Position = UDim2.fromOffset(4, 0)
	nowLabel.Size = UDim2.fromOffset(36, 12)
	nowLabel.ZIndex = 5
	return {
		value = value,
		plot = plot,
		ink = ink,
		yHigh = yHigh,
		yMid = yMid,
		yLow = yLow,
		area = marks("Area", 24, 8, 4, ink),
		solid = marks("Solid", 24, 5, 5, ink),
		solidLines = marks("SolidLine", 23, 8, 3, ink),
		dashLines = marks("DashStep", 24, 8, 3, Color3.fromRGB(213, 219, 227)),
		dashRise = marks("DashRise", 23, 3, 8, Color3.fromRGB(213, 219, 227)),
		now = now,
		nowLabel = nowLabel,
	}
end

local function placeSeries(dots: { Frame }, values: { number }?, peak: number)
	for hour, dot in dots do
		local value = if typeof(values) == "table" then values[hour] else nil
		local show = typeof(value) == "number" and value == value and value >= 0
		dot.Visible = show
		if show and typeof(value) == "number" then
			local y = 1 - math.clamp(value / math.max(peak, 0.001), 0, 1)
			dot.Position = UDim2.fromScale((hour - 0.5) / 24, y)
		end
	end
end

local function placeArea(cols: { Frame }, values: { number }?, peak: number)
	local slot = PLOT_W / 24
	for hour, col in cols do
		local value = if typeof(values) == "table" then values[hour] else nil
		local show = typeof(value) == "number" and value == value and value >= 0
		col.Visible = show
		if show and typeof(value) == "number" then
			local y = (1 - math.clamp(value / math.max(peak, 0.001), 0, 1)) * PLOT_H
			local height = math.max(PLOT_H - y, 1)
			col.Position = UDim2.fromOffset((hour - 0.5) / 24 * PLOT_W, y + height / 2)
			col.Size = UDim2.fromOffset(math.max(slot - 1, 2), height)
		end
	end
end

local function placeLines(segs: { Frame }, values: { number }?, peak: number, dashed: boolean)
	for index, seg in segs do
		local leftValue = if typeof(values) == "table" then values[index] else nil
		local rightValue = if typeof(values) == "table" then values[index + 1] else nil
		local finite = typeof(leftValue) == "number"
			and leftValue == leftValue
			and leftValue >= 0
			and typeof(rightValue) == "number"
			and rightValue == rightValue
			and rightValue >= 0
		seg.Visible = finite
		if finite and typeof(leftValue) == "number" and typeof(rightValue) == "number" then
			local x1 = ((index - 0.5) / 24) * PLOT_W
			local y1 = (1 - math.clamp(leftValue / math.max(peak, 0.001), 0, 1)) * PLOT_H
			local x2 = ((index + 0.5) / 24) * PLOT_W
			local y2 = (1 - math.clamp(rightValue / math.max(peak, 0.001), 0, 1)) * PLOT_H
			local dx = x2 - x1
			local dy = y2 - y1
			local length = math.sqrt(dx * dx + dy * dy)
			local drawn = if dashed then math.max(length * 0.55, 3) else length
			seg.Size = UDim2.fromOffset(drawn, 3)
			seg.Position = UDim2.fromOffset((x1 + x2) / 2, (y1 + y2) / 2)
			seg.Rotation = math.deg(math.atan2(dy, dx))
		end
	end
end

local function peakOf(values: { number }?, floor: number): number
	local peak = floor
	if typeof(values) == "table" then
		for hour = 1, 24 do
			local value = values[hour]
			if typeof(value) == "number" and value > peak then
				peak = value
			end
		end
	end
	return peak
end

local function axisText(peak: number): string
	return string.format("%d", math.floor(peak + 0.5))
end

local function axisMoney(peak: number): string
	local absPeak = math.abs(peak)
	local sign = if peak < 0 then "-" else ""
	if absPeak >= 1000 then
		return sign .. "$" .. string.format("%dk", math.floor(absPeak / 1000 + 0.5))
	end
	return sign .. "$" .. string.format("%d", math.floor(absPeak + 0.5))
end

local function hasSignal(values: { number }?): boolean
	if typeof(values) ~= "table" then
		return false
	end
	for hour = 1, 24 do
		local value = values[hour]
		if typeof(value) == "number" and value == value and value >= 0 and value > 0.5 then
			return true
		end
	end
	return false
end

local function placeSteps(bars: { Frame }, rises: { Frame }, values: { number }?, peak: number)
	local function yOf(value: number): number
		return (1 - math.clamp(value / math.max(peak, 0.001), 0, 1)) * PLOT_H
	end
	for hour, bar in bars do
		local value = if typeof(values) == "table" then values[hour] else nil
		local show = typeof(value) == "number" and value == value and value >= 0
		bar.Visible = show
		bar.Rotation = 0
		if show and typeof(value) == "number" then
			local y = yOf(value)
			local x0 = (hour - 1) / 24 * PLOT_W
			bar.AnchorPoint = Vector2.new(0, 0.5)
			bar.Position = UDim2.fromOffset(x0, y)
			bar.Size = UDim2.fromOffset(math.max(PLOT_W / 24, 1), 3)
		end
		local rise = rises[hour]
		if rise then
			local nextValue = if typeof(values) == "table" then values[hour + 1] else nil
			local both = show and typeof(nextValue) == "number" and nextValue == nextValue
			rise.Visible = false
			rise.Rotation = 0
			if both and typeof(value) == "number" and typeof(nextValue) == "number" then
				local y1 = yOf(value)
				local y2 = yOf(nextValue)
				rise.Visible = math.abs(y2 - y1) > 0.5
				rise.AnchorPoint = Vector2.new(0.5, 0)
				rise.Position = UDim2.fromOffset(hour / 24 * PLOT_W, math.min(y1, y2))
				rise.Size = UDim2.fromOffset(3, math.max(math.abs(y2 - y1), 1))
			end
		end
	end
end

local function hourEnding(hourIndex: number): string
	local hour = hourIndex % 24
	local suffix = if hour < 12 then "am" else "pm"
	local hour12 = hour % 12
	if hour12 == 0 then
		hour12 = 12
	end
	return string.format("Hour ending %d%s", hour12, suffix)
end

function DesktopFace.build(parent: Instance, onClick: { [string]: any }): { [string]: any }
	local root = Instance.new("Frame")
	root.Name = "DesktopBoard"
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.Size = UDim2.fromOffset(1280, 720)
	root.BackgroundColor3 = Color3.fromRGB(21, 25, 30)
	root.BorderSizePixel = 0
	root.Visible = false
	root.Parent = parent
	local scale = Instance.new("UIScale")
	scale.Name = "Fit"
	scale.Parent = root
	local shellCorner = Instance.new("UICorner")
	shellCorner.CornerRadius = UDim.new(0, 16)
	shellCorner.Parent = root
	stroke(root, Color3.fromRGB(69, 77, 88), 1.5)

	local left = Instance.new("Frame")
	left.BackgroundTransparency = 1
	left.Position = UDim2.fromOffset(16, 16)
	left.Size = UDim2.fromOffset(760, 688)
	left.Parent = root
	local right = Instance.new("Frame")
	right.BackgroundTransparency = 1
	right.Position = UDim2.fromOffset(788, 16)
	right.Size = UDim2.fromOffset(476, 688)
	right.Parent = root

	local header = box(left, Color3.fromRGB(24, 29, 35), 10)
	header.Size = UDim2.new(1, 0, 0, 74)
	local title = text(header, "SPARK SPREAD TYCOON", 20, INK, true)
	title.Position = UDim2.fromOffset(12, 8)
	title.Size = UDim2.fromOffset(230, 24)
	local chip = box(header, Color3.fromRGB(21, 25, 30), 4)
	chip.Position = UDim2.fromOffset(236, 10)
	chip.AutomaticSize = Enum.AutomaticSize.X
	chip.Size = UDim2.fromOffset(0, 22)
	stroke(chip, GOLD, 1.5)
	local chipPad = Instance.new("UIPadding")
	chipPad.PaddingLeft = UDim.new(0, 8)
	chipPad.PaddingRight = UDim.new(0, 8)
	chipPad.Parent = chip
	local chipText = text(chip, "EARLY ACCESS", 11, GOLD, true)
	chipText.AutomaticSize = Enum.AutomaticSize.X
	chipText.Size = UDim2.fromOffset(0, 22)
	chipText.TextXAlignment = Enum.TextXAlignment.Center
	local subtitle = text(header, "Every megawatt counts", 14, MUTED, false)
	subtitle.Position = UDim2.fromOffset(12, 36)
	subtitle.Size = UDim2.fromOffset(240, 18)
	local pill = box(header, Color3.fromRGB(30, 44, 63), 10)
	pill.Position = UDim2.fromOffset(348, 12)
	pill.Size = UDim2.fromOffset(228, 50)
	stroke(pill, Color3.fromRGB(64, 89, 122), 1.5)
	local leadDot = disc(pill, 10, 19, 12, Color3.fromRGB(111, 141, 179))
	local shift = text(pill, "Shift lead", 13, INK, true)
	shift.Position = UDim2.fromOffset(28, 6)
	shift.Size = UDim2.new(1, -34, 0, 18)
	shift.TextTruncate = Enum.TextTruncate.AtEnd
	local xp = text(pill, "Trainee Operator  ·  0 / 250 XP", 11, MUTED, false)
	xp.Position = UDim2.fromOffset(28, 26)
	xp.Size = UDim2.new(1, -34, 0, 16)
	xp.TextTruncate = Enum.TextTruncate.AtEnd
	local dayClock = text(header, "15:00", 30, GOLD, true)
	dayClock.Position = UDim2.new(1, -168, 0, 6)
	dayClock.Size = UDim2.fromOffset(78, 34)
	dayClock.TextXAlignment = Enum.TextXAlignment.Center
	local dayCap = text(header, "DAY LEFT", 11, MUTED, true)
	dayCap.Position = UDim2.new(1, -168, 0, 40)
	dayCap.Size = UDim2.fromOffset(78, 14)
	dayCap.TextXAlignment = Enum.TextXAlignment.Center
	local hourClock = text(header, "1:30", 30, INK, true)
	hourClock.Position = UDim2.new(1, -84, 0, 6)
	hourClock.Size = UDim2.fromOffset(74, 34)
	hourClock.TextXAlignment = Enum.TextXAlignment.Center
	local hourCap = text(header, "THIS HOUR", 11, MUTED, true)
	hourCap.Position = UDim2.new(1, -84, 0, 40)
	hourCap.Size = UDim2.fromOffset(74, 14)
	hourCap.TextXAlignment = Enum.TextXAlignment.Center

	local banner = box(left, Color3.fromRGB(24, 29, 35), 10)
	banner.Position = UDim2.fromOffset(0, 78)
	banner.Size = UDim2.new(1, 0, 0, 30)
	local bannerText =
		text(banner, "DAY-AHEAD  ·  Set the plan. Each hour then clears at the real-time price.", 14, INK, false)
	bannerText.Position = UDim2.fromOffset(12, 0)
	bannerText.Size = UDim2.new(1, -24, 1, 0)

	local hero = box(left, Color3.fromRGB(28, 33, 39), 10)
	hero.Position = UDim2.fromOffset(0, 112)
	hero.Size = UDim2.new(1, 0, 0, 168)
	local profitCap = text(hero, "MARKET-DAY PROFIT", 12, MUTED, true)
	profitCap.Position = UDim2.fromOffset(16, 8)
	profitCap.Size = UDim2.fromOffset(300, 16)
	local profit = text(hero, "$0", 72, Color3.fromRGB(127, 139, 152), true)
	profit.Position = UDim2.fromOffset(16, 24)
	profit.Size = UDim2.fromOffset(340, 76)
	local lastHour = text(hero, "Last hour  $0  ·  Revenue $0  ·  Fuel $0", 13, Color3.fromRGB(207, 214, 223), false)
	lastHour.Position = UDim2.fromOffset(16, 104)
	lastHour.Size = UDim2.fromOffset(340, 18)
	local best = text(hero, "Personal best  —", 14, MUTED, false)
	best.Position = UDim2.fromOffset(16, 126)
	best.Size = UDim2.fromOffset(340, 18)
	local tiles = {}
	local captions = { "H.E.", "LOAD", "REAL-TIME PRICE", "OUTPUT" }
	for index, caption in captions do
		local col = (index - 1) % 2
		local row = math.floor((index - 1) / 2)
		local cell = Instance.new("Frame")
		cell.BackgroundTransparency = 1
		cell.Position = UDim2.fromScale(0.48 + col * 0.26, row * 0.5)
		cell.Size = UDim2.fromScale(0.25, 0.5)
		cell.Parent = hero
		local cap = text(cell, caption, 12, MUTED, true)
		cap.Size = UDim2.new(1, -8, 0, 16)
		cap.Position = UDim2.fromOffset(8, 8)
		local value = text(cell, "—", 32, INK, true)
		value.RichText = true
		value.Position = UDim2.fromOffset(8, 26)
		value.Size = UDim2.new(1, -8, 0, 36)
		local sub = text(cell, "", 13, MUTED, false)
		sub.Position = UDim2.fromOffset(8, 64)
		sub.Size = UDim2.new(1, -8, 0, 16)
		tiles[index] = { value = value, sub = sub }
	end

	local train = box(left, Color3.fromRGB(18, 22, 27), 10)
	train.Position = UDim2.fromOffset(0, 284)
	train.Size = UDim2.new(1, 0, 0, 196)
	train.ClipsDescendants = true
	local trainTitle = text(train, "PLANT TRAIN  ·  LIVE", 12, MUTED, true)
	trainTitle.Position = UDim2.fromOffset(12, 6)
	trainTitle.Size = UDim2.fromOffset(240, 16)
	local walk = Instance.new("TextButton")
	walk.Name = "WalkYard"
	walk.AutoButtonColor = true
	walk.BackgroundColor3 = Color3.fromRGB(44, 51, 60)
	walk.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold, Enum.FontStyle.Normal)
	walk.TextSize = 14
	walk.TextColor3 = INK
	walk.Text = "Walk the yard"
	walk.Size = UDim2.fromOffset(130, 26)
	walk.Position = UDim2.new(1, -142, 0, 4)
	walk.Parent = train
	local walkCorner = Instance.new("UICorner")
	walkCorner.CornerRadius = UDim.new(0, 8)
	walkCorner.Parent = walk
	stroke(walk, Color3.fromRGB(75, 85, 97), 1)
	walk.MouseButton1Click:Connect(onClick.walk)

	local schematic = Instance.new("Frame")
	schematic.Name = "Schematic"
	schematic.BackgroundTransparency = 1
	schematic.Position = UDim2.fromOffset(8, 34)
	schematic.Size = UDim2.fromOffset(744, 108)
	schematic.Parent = train
	local flow = {}
	local function raise(target: GuiObject)
		target.ZIndex = 3
	end
	local gtBody = box(schematic, Color3.fromRGB(63, 71, 82), 8)
	gtBody.Position = UDim2.fromOffset(48, 36)
	gtBody.Size = UDim2.fromOffset(78, 40)
	raise(gtBody)
	local gtStroke = stroke(gtBody, PIPE.idle, 2)
	local combustor = box(gtBody, Color3.fromRGB(255, 157, 58), 4)
	combustor.Position = UDim2.fromOffset(8, 8)
	combustor.Size = UDim2.fromOffset(16, 24)
	local gtGen = disc(schematic, 126, 40, 32, Color3.fromRGB(20, 25, 30))
	raise(gtGen)
	stroke(gtGen, Color3.fromRGB(62, 194, 123), 2)
	local gtG = text(gtGen, "G", 16, INK, true)
	gtG.Size = UDim2.fromScale(1, 1)
	gtG.TextXAlignment = Enum.TextXAlignment.Center
	gtG.ZIndex = 4
	local gtLabel = text(gtBody, "GT", 14, MUTED, true)
	gtLabel.Position = UDim2.fromOffset(28, 8)
	gtLabel.Size = UDim2.fromOffset(44, 24)
	gtLabel.TextXAlignment = Enum.TextXAlignment.Center
	gtLabel.ZIndex = 6
	local hrsg = box(schematic, Color3.fromRGB(32, 38, 45), 6)
	hrsg.Position = UDim2.fromOffset(210, 32)
	hrsg.Size = UDim2.fromOffset(112, 48)
	raise(hrsg)
	local hrsgStroke = stroke(hrsg, Color3.fromRGB(62, 194, 123), 2)
	local tubes = {}
	for tube = 0, 7 do
		local bank = Instance.new("Frame")
		bank.BackgroundColor3 = PIPE.idle
		bank.BorderSizePixel = 0
		bank.Position = UDim2.fromOffset(10 + tube * 12, 18)
		bank.Size = UDim2.fromOffset(4, 24)
		bank.ZIndex = 5
		bank.Parent = hrsg
		table.insert(tubes, bank)
	end
	local hrsgLabel = text(schematic, "HRSG", 12, MUTED, true)
	hrsgLabel.Position = UDim2.fromOffset(230, 2)
	hrsgLabel.Size = UDim2.fromOffset(80, 14)
	hrsgLabel.TextXAlignment = Enum.TextXAlignment.Center
	hrsgLabel.ZIndex = 6
	local stBody = box(schematic, Color3.fromRGB(63, 71, 82), 8)
	stBody.Position = UDim2.fromOffset(360, 36)
	stBody.Size = UDim2.fromOffset(78, 40)
	raise(stBody)
	local stStroke = stroke(stBody, PIPE.idle, 2)
	local stGen = disc(schematic, 438, 40, 32, Color3.fromRGB(20, 25, 30))
	raise(stGen)
	stroke(stGen, Color3.fromRGB(62, 194, 123), 2)
	local stG = text(stGen, "G", 16, INK, true)
	stG.Size = UDim2.fromScale(1, 1)
	stG.TextXAlignment = Enum.TextXAlignment.Center
	stG.ZIndex = 4
	local stLabel = text(stBody, "ST", 14, MUTED, true)
	stLabel.Position = UDim2.fromOffset(8, 8)
	stLabel.Size = UDim2.new(1, -16, 0, 24)
	stLabel.TextXAlignment = Enum.TextXAlignment.Center
	stLabel.ZIndex = 6
	local mast = Instance.new("Frame")
	mast.Name = "Tower"
	mast.BackgroundColor3 = Color3.fromRGB(154, 163, 173)
	mast.BorderSizePixel = 0
	mast.Position = UDim2.fromOffset(704, 12)
	mast.Size = UDim2.fromOffset(5, 90)
	mast.ZIndex = 3
	mast.Parent = schematic
	for _, arm in { { 16, 28 }, { 32, 22 }, { 48, 16 } } do
		local cross = Instance.new("Frame")
		cross.BackgroundColor3 = Color3.fromRGB(154, 163, 173)
		cross.BorderSizePixel = 0
		cross.Position = UDim2.fromOffset(706 - arm[2] / 2, arm[1])
		cross.Size = UDim2.fromOffset(arm[2], 3)
		cross.ZIndex = 3
		cross.Parent = schematic
	end
	for fan = 0, 2 do
		local unit = disc(schematic, 500 + fan * 32, 68, 20, Color3.fromRGB(20, 25, 30))
		raise(unit)
		stroke(unit, Color3.fromRGB(207, 216, 227), 1.5)
		local hub = disc(unit, 6, 6, 8, Color3.fromRGB(207, 216, 227))
		hub.ZIndex = 4
		for blade = 0, 2 do
			local vane = Instance.new("Frame")
			vane.AnchorPoint = Vector2.new(0.5, 0.5)
			vane.BackgroundColor3 = Color3.fromRGB(207, 216, 227)
			vane.BorderSizePixel = 0
			vane.Position = UDim2.fromScale(0.5, 0.5)
			vane.Size = UDim2.fromOffset(14, 2)
			vane.Rotation = blade * 60
			vane.ZIndex = 4
			vane.Parent = unit
		end
	end
	local fans = text(schematic, "ACC Idle", 11, Color3.fromRGB(207, 216, 227), true)
	fans.Position = UDim2.fromOffset(500, 54)
	fans.Size = UDim2.fromOffset(96, 12)
	fans.ZIndex = 4
	local pipes = {}
	local function route(
		x: number,
		y: number,
		wide: number,
		tall: number,
		color: Color3,
		axis: string,
		dotColor: Color3
	)
		local bar = pipe(schematic, flow, x, y, wide, tall, PIPE.idle, axis, dotColor)
		table.insert(pipes, { bar = bar, color = color })
	end
	local dark = Color3.fromRGB(236, 240, 245)
	route(0, 53, 56, 6, PIPE.fuel, "X", dark)
	route(90, 22, 6, 18, PIPE.hp, "Y", dark)
	route(90, 22, 130, 6, PIPE.hp, "X", dark)
	route(214, 22, 6, 16, PIPE.hp, "Y", dark)
	route(316, 53, 50, 6, Color3.fromRGB(229, 72, 77), "X", dark)
	route(250, 74, 6, 14, PIPE.cond, "Y", dark)
	route(250, 84, 260, 5, PIPE.cond, "X", dark)
	route(139, 68, 6, 32, PIPE.electric, "Y", dark)
	route(451, 68, 6, 32, PIPE.electric, "Y", dark)
	route(139, 96, 570, 6, PIPE.electric, "X", dark)
	local fuelCaption = text(schematic, "FUEL GAS", 11, PIPE.fuel, true)
	fuelCaption.Position = UDim2.fromOffset(2, 38)
	fuelCaption.Size = UDim2.fromOffset(46, 14)
	fuelCaption.ZIndex = 4

	local function valueTag(x: number, caption: string, accent: Color3): (TextLabel, TextLabel)
		local card = box(train, Color3.fromRGB(13, 17, 21), 7)
		card.Position = UDim2.fromOffset(x, 146)
		card.Size = UDim2.fromOffset(144, 44)
		stroke(card, accent, 1.5)
		local name = text(card, caption, 11, MUTED, true)
		name.Position = UDim2.fromOffset(8, 4)
		name.Size = UDim2.new(1, -70, 0, 14)
		local chipLabel = text(card, "OFFLINE", 10, MUTED, true)
		chipLabel.BackgroundTransparency = 0
		chipLabel.BackgroundColor3 = Color3.fromRGB(42, 48, 56)
		chipLabel.Position = UDim2.new(1, -66, 0, 3)
		chipLabel.Size = UDim2.fromOffset(58, 16)
		chipLabel.TextXAlignment = Enum.TextXAlignment.Center
		local chipCorner = Instance.new("UICorner")
		chipCorner.CornerRadius = UDim.new(0, 4)
		chipCorner.Parent = chipLabel
		local value = text(card, "—", 14, INK, true)
		value.Position = UDim2.fromOffset(8, 20)
		value.Size = UDim2.new(1, -12, 0, 18)
		return value, chipLabel
	end
	local fuel, fuelChip = valueTag(8, "FUEL", PIPE.fuel)
	local gt, gtChip = valueTag(158, "GT", Color3.fromRGB(232, 184, 46))
	local hrsgValue, hrsgChip = valueTag(308, "HRSG", Color3.fromRGB(62, 194, 123))
	local st, stChip = valueTag(458, "ST", Color3.fromRGB(62, 194, 123))
	local grid, gridChip = valueTag(608, "GRID", PIPE.electric)

	local status = Instance.new("TextButton")
	status.Name = "UnitStatus"
	status.AutoButtonColor = false
	status.FontFace =
		Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold, Enum.FontStyle.Normal)
	status.BackgroundColor3 = Color3.fromRGB(43, 62, 90)
	status.Text = ""
	status.Position = UDim2.fromOffset(0, 484)
	status.Size = UDim2.new(1, 0, 0, 62)
	status.Parent = left
	local statusCorner = Instance.new("UICorner")
	statusCorner.CornerRadius = UDim.new(0, 12)
	statusCorner.Parent = status
	local statusWord = text(status, "STANDBY", 32, Color3.fromRGB(255, 255, 255), true)
	statusWord.Size = UDim2.new(1, -180, 0, 34)
	statusWord.Position = UDim2.fromOffset(0, 4)
	statusWord.TextXAlignment = Enum.TextXAlignment.Center
	local statusDetail = text(status, "Awaiting dispatch  ·  0 MW", 14, Color3.fromRGB(255, 255, 255), false)
	statusDetail.Size = UDim2.new(1, -180, 0, 18)
	statusDetail.Position = UDim2.fromOffset(0, 38)
	statusDetail.TextXAlignment = Enum.TextXAlignment.Center
	local investigate = text(status, "Tap to investigate", 14, Color3.fromRGB(255, 255, 255), true)
	investigate.AnchorPoint = Vector2.new(1, 0.5)
	investigate.Position = UDim2.new(1, -16, 0.5, 0)
	investigate.Size = UDim2.fromOffset(160, 24)
	investigate.TextXAlignment = Enum.TextXAlignment.Right
	investigate.Visible = false
	status.MouseButton1Click:Connect(onClick.investigate)

	local nav = Instance.new("Frame")
	nav.BackgroundTransparency = 1
	nav.Position = UDim2.fromOffset(0, 550)
	nav.Size = UDim2.new(1, 0, 0, 136)
	nav.Parent = left
	local accents = {
		Color3.fromRGB(232, 184, 46),
		Color3.fromRGB(229, 72, 77),
		Color3.fromRGB(63, 160, 238),
		GOLD,
		Color3.fromRGB(83, 214, 192),
		Color3.fromRGB(183, 156, 240),
	}
	local names = { "BIDDING", "ALARMS", "MARKET DAY SUMMARY", "LEADERBOARD", "HOW TO PLAY", "SUPPORTER" }
	local subs = {
		"Four day-parts, or Advanced hourly offers",
		"No active alarms",
		"Day profit, revenue, fuel, next day-ahead",
		"Today, best day, lifetime",
		"Plan, market, and score",
		"Cosmetic badge and nameplate only",
	}
	local keys = { "bidding", "alarms", "summary", "leaderboard", "help", "supporter" }
	local buttons = {}
	local alarmBadge: TextLabel? = nil
	for index, name in names do
		local col = (index - 1) % 3
		local row = math.floor((index - 1) / 3)
		local tile = Instance.new("TextButton")
		tile.Name = name
		tile.AutoButtonColor = true
		tile.FontFace =
			Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold, Enum.FontStyle.Normal)
		tile.BackgroundColor3 = Color3.fromRGB(28, 33, 39)
		tile.Text = ""
		tile.Size = UDim2.new(1 / 3, -8, 0, 64)
		tile.Position = UDim2.new(col / 3, 4, 0, row * 70)
		tile.Parent = nav
		local tileCorner = Instance.new("UICorner")
		tileCorner.CornerRadius = UDim.new(0, 10)
		tileCorner.Parent = tile
		local accent = Instance.new("Frame")
		accent.BackgroundColor3 = accents[index]
		accent.BorderSizePixel = 0
		accent.Size = UDim2.new(0, 6, 1, 0)
		accent.Parent = tile
		local label = text(tile, name, 13, INK, true)
		label.Position = UDim2.fromOffset(14, 8)
		label.Size = UDim2.new(1, -96, 0, 18)
		local sub = text(tile, subs[index], 12, MUTED, false)
		sub.Position = UDim2.fromOffset(14, 30)
		sub.Size = UDim2.new(1, -24, 0, 28)
		sub.TextWrapped = true
		local key = keys[index]
		if key == "bidding" then
			local advanced = box(tile, Color3.fromRGB(28, 33, 39), 4)
			advanced.AnchorPoint = Vector2.new(1, 0)
			advanced.Position = UDim2.new(1, -8, 0, 8)
			advanced.Size = UDim2.fromOffset(78, 16)
			stroke(advanced, GOLD, 1.5)
			local advancedText = text(advanced, "+ ADVANCED", 10, GOLD, true)
			advancedText.Size = UDim2.fromScale(1, 1)
			advancedText.TextXAlignment = Enum.TextXAlignment.Center
		elseif key == "alarms" then
			local badgeFrame = Instance.new("Frame")
			badgeFrame.Name = "AlarmCount"
			badgeFrame.BackgroundColor3 = Color3.fromRGB(229, 72, 77)
			badgeFrame.BorderSizePixel = 0
			badgeFrame.AnchorPoint = Vector2.new(1, 0)
			badgeFrame.Position = UDim2.new(1, -12, 0, 8)
			badgeFrame.Size = UDim2.fromOffset(26, 26)
			badgeFrame.ZIndex = 6
			badgeFrame.Visible = false
			badgeFrame.Parent = tile
			local badgeRound = Instance.new("UICorner")
			badgeRound.CornerRadius = UDim.new(1, 0)
			badgeRound.Parent = badgeFrame
			local badge = text(badgeFrame, "", 14, Color3.fromRGB(255, 255, 255), true)
			badge.AnchorPoint = Vector2.new(0.5, 0.5)
			badge.Position = UDim2.fromScale(0.5, 0.5)
			badge.Size = UDim2.fromScale(1, 1)
			badge.TextXAlignment = Enum.TextXAlignment.Center
			badge.TextYAlignment = Enum.TextYAlignment.Center
			badge.ZIndex = 7
			alarmBadge = badge
			sub.Size = UDim2.new(1, -46, 0, 28)
		elseif key == "summary" then
			local page = box(tile, Color3.fromRGB(111, 178, 239), 2)
			page.AnchorPoint = Vector2.new(1, 0)
			page.Position = UDim2.new(1, -10, 0, 8)
			page.Size = UDim2.fromOffset(16, 20)
			for line = 0, 2 do
				local rule = Instance.new("Frame")
				rule.BackgroundColor3 = Color3.fromRGB(28, 33, 39)
				rule.BorderSizePixel = 0
				rule.Position = UDim2.fromOffset(3, 4 + line * 5)
				rule.Size = UDim2.fromOffset(10, 2)
				rule.Parent = page
			end
		elseif key == "leaderboard" then
			local cup = box(tile, GOLD, 3)
			cup.AnchorPoint = Vector2.new(1, 0)
			cup.Position = UDim2.new(1, -10, 0, 8)
			cup.Size = UDim2.fromOffset(14, 10)
			local stem = Instance.new("Frame")
			stem.BackgroundColor3 = GOLD
			stem.BorderSizePixel = 0
			stem.AnchorPoint = Vector2.new(1, 0)
			stem.Position = UDim2.new(1, -14, 0, 18)
			stem.Size = UDim2.fromOffset(4, 6)
			stem.Parent = tile
			local base = Instance.new("Frame")
			base.BackgroundColor3 = GOLD
			base.BorderSizePixel = 0
			base.AnchorPoint = Vector2.new(1, 0)
			base.Position = UDim2.new(1, -8, 0, 24)
			base.Size = UDim2.fromOffset(16, 3)
			base.Parent = tile
		elseif key == "help" then
			local mark = text(tile, "?", 20, Color3.fromRGB(83, 214, 192), true)
			mark.AnchorPoint = Vector2.new(1, 0)
			mark.Position = UDim2.new(1, -8, 0, 4)
			mark.Size = UDim2.fromOffset(18, 22)
			mark.TextXAlignment = Enum.TextXAlignment.Center
		else
			local heartLeft = disc(tile, 0, 0, 10, Color3.fromRGB(229, 72, 77))
			heartLeft.AnchorPoint = Vector2.new(1, 0)
			heartLeft.Position = UDim2.new(1, -20, 0, 8)
			local heartRight = disc(tile, 0, 0, 10, Color3.fromRGB(229, 72, 77))
			heartRight.AnchorPoint = Vector2.new(1, 0)
			heartRight.Position = UDim2.new(1, -12, 0, 8)
			local heartBody = Instance.new("Frame")
			heartBody.BackgroundColor3 = Color3.fromRGB(229, 72, 77)
			heartBody.BorderSizePixel = 0
			heartBody.AnchorPoint = Vector2.new(0.5, 0.5)
			heartBody.Position = UDim2.new(1, -18, 0, 18)
			heartBody.Size = UDim2.fromOffset(12, 12)
			heartBody.Rotation = 45
			heartBody.Parent = tile
		end
		local action = onClick[key]
		if action then
			tile.MouseButton1Click:Connect(action)
		end
		buttons[key] = { button = tile, sub = sub }
	end

	local trendsTitle = text(right, "LIVE TRENDS  ·  24-HOUR MARKET DAY", 13, GOLD, true)
	trendsTitle.Size = UDim2.new(1, -90, 0, 18)
	local settings = Instance.new("TextButton")
	settings.Name = "Settings"
	settings.AutoButtonColor = true
	settings.BackgroundTransparency = 1
	settings.FontFace =
		Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold, Enum.FontStyle.Normal)
	settings.TextSize = 13
	settings.TextColor3 = MUTED
	settings.Text = "Settings"
	settings.Size = UDim2.fromOffset(80, 18)
	settings.Position = UDim2.new(1, -80, 0, 0)
	settings.Parent = right
	local openSettings = onClick.settings
	if openSettings then
		settings.MouseButton1Click:Connect(openSettings)
	end
	local priceInk = Color3.fromRGB(111, 178, 239)
	local outputInk = Color3.fromRGB(232, 184, 46)
	local profitInk = Color3.fromRGB(102, 208, 143)
	local priceChart = chart(right, "REAL-TIME PRICE", priceInk)
	priceChart.value.Parent.Position = UDim2.fromOffset(0, 20)
	for _, child in priceChart.value.Parent:GetChildren() do
		if child:IsA("TextLabel") and child.Text == "REAL-TIME PRICE" then
			child.Size = UDim2.fromOffset(140, 14)
		end
	end
	local priceUnit = text(priceChart.value.Parent, "$/MWh", 10, MUTED, true)
	priceUnit.Position = UDim2.fromOffset(186, 3)
	priceUnit.Size = UDim2.fromOffset(52, 12)
	priceUnit.TextXAlignment = Enum.TextXAlignment.Left
	local outputChart = chart(right, "OUTPUT VS BID", outputInk)
	outputChart.value.Parent.Position = UDim2.fromOffset(0, 156)
	local profitChart = chart(right, "PROFIT VS BEST DAY", profitInk)
	profitChart.value.Parent.Position = UDim2.fromOffset(0, 292)

	local alarm = box(right, Color3.fromRGB(24, 29, 35), 12)
	alarm.Position = UDim2.fromOffset(0, 428)
	alarm.Size = UDim2.new(1, 0, 0, 152)
	alarm.Visible = true
	local alarmStroke = stroke(alarm, Color3.fromRGB(69, 77, 88), 1.5)
	local clearDot = disc(alarm, 12, 5, 12, Color3.fromRGB(62, 194, 123))
	clearDot.ZIndex = 5
	local clearMark = text(clearDot, "", 11, Color3.fromRGB(18, 48, 31), true)
	clearMark.Size = UDim2.fromScale(1, 1)
	clearMark.TextXAlignment = Enum.TextXAlignment.Center
	clearMark.ZIndex = 6
	local alarmTitle = text(alarm, "ALARMS · ALL CLEAR", 13, Color3.fromRGB(215, 221, 229), true)
	alarmTitle.Position = UDim2.fromOffset(30, 4)
	alarmTitle.Size = UDim2.new(1, -24, 0, 14)
	local alarmBody = text(alarm, "", 13, Color3.fromRGB(228, 233, 239), false)
	alarmBody.Position = UDim2.fromOffset(12, 18)
	alarmBody.Size = UDim2.new(1, -24, 0, 14)
	alarmBody.TextTruncate = Enum.TextTruncate.AtEnd
	local function choiceRow(y: number): { [string]: any }
		local button = Instance.new("TextButton")
		button.AutoButtonColor = true
		button.BackgroundColor3 = Color3.fromRGB(36, 42, 50)
		button.FontFace =
			Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold, Enum.FontStyle.Normal)
		button.TextSize = 14
		button.TextColor3 = INK
		button.TextXAlignment = Enum.TextXAlignment.Left
		button.TextTruncate = Enum.TextTruncate.AtEnd
		button.Text = ""
		button.Position = UDim2.fromOffset(12, y)
		button.Size = UDim2.new(0.62, -12, 0, 26)
		button.Visible = false
		button.Parent = alarm
		local buttonCorner = Instance.new("UICorner")
		buttonCorner.CornerRadius = UDim.new(0, 8)
		buttonCorner.Parent = button
		local buttonPad = Instance.new("UIPadding")
		buttonPad.PaddingLeft = UDim.new(0, 10)
		buttonPad.Parent = button
		stroke(button, Color3.fromRGB(69, 77, 88), 1)
		local impact = text(alarm, "", 14, Color3.fromRGB(232, 184, 46), true)
		impact.AnchorPoint = Vector2.new(1, 0)
		impact.Position = UDim2.new(1, -12, 0, y)
		impact.Size = UDim2.fromOffset(120, 26)
		impact.TextXAlignment = Enum.TextXAlignment.Right
		impact.Visible = false
		local detail = text(alarm, "", 12, MUTED, false)
		detail.Position = UDim2.fromOffset(12, y + 28)
		detail.Size = UDim2.new(1, -24, 0, 16)
		detail.TextTruncate = Enum.TextTruncate.AtEnd
		detail.Visible = false
		button.MouseButton1Click:Connect(function()
			local pick = onClick.choose
			local scenarioId = button:GetAttribute("ScenarioId")
			local responseId = button:GetAttribute("ResponseId")
			if typeof(pick) == "function" and typeof(scenarioId) == "string" and typeof(responseId) == "string" then
				pick(scenarioId, responseId)
			end
		end)
		return { button = button, impact = impact, detail = detail }
	end
	local choices = { choiceRow(42), choiceRow(84) }

	local goals = box(right, Color3.fromRGB(18, 22, 27), 10)
	goals.Position = UDim2.fromOffset(0, 588)
	goals.Size = UDim2.new(1, 0, 0, 100)
	local goalsTitle = text(goals, "TODAY'S GOALS", 12, MUTED, true)
	goalsTitle.Position = UDim2.fromOffset(10, 4)
	goalsTitle.Size = UDim2.new(1, -20, 0, 14)
	local goalsNote = text(goals, "Optional. No penalty.", 12, MUTED, false)
	goalsNote.Position = UDim2.fromOffset(10, 18)
	goalsNote.Size = UDim2.new(1, -20, 0, 14)
	local goalRows = {}
	for index = 1, 3 do
		local y = 36 + (index - 1) * 20
		local name = text(goals, "", 14, INK, true)
		name.Position = UDim2.fromOffset(10, y)
		name.Size = UDim2.new(1, -100, 0, 18)
		local mark = text(goals, "NOT YET", 11, Color3.fromRGB(111, 141, 179), true)
		mark.BackgroundTransparency = 0
		mark.BackgroundColor3 = Color3.fromRGB(30, 44, 63)
		mark.AnchorPoint = Vector2.new(1, 0)
		mark.Position = UDim2.new(1, -8, 0, y)
		mark.Size = UDim2.fromOffset(78, 18)
		mark.TextXAlignment = Enum.TextXAlignment.Center
		local markCorner = Instance.new("UICorner")
		markCorner.CornerRadius = UDim.new(0, 4)
		markCorner.Parent = mark
		stroke(mark, Color3.fromRGB(111, 141, 179), 1)
		table.insert(goalRows, { name = name, chip = mark })
	end

	local strip = Instance.new("Frame")
	strip.Name = "StatusStrip"
	strip.Visible = false
	strip.BackgroundColor3 = Color3.fromRGB(21, 25, 30)
	strip.Size = UDim2.new(1, -16, 0, 44)
	strip.Position = UDim2.fromOffset(8, 8)
	strip.Parent = parent
	local stripCorner = Instance.new("UICorner")
	stripCorner.CornerRadius = UDim.new(0, 10)
	stripCorner.Parent = strip
	local stripStatus = text(strip, "STANDBY", 16, Color3.fromRGB(255, 255, 255), true)
	stripStatus.Position = UDim2.fromOffset(12, 0)
	stripStatus.Size = UDim2.fromOffset(160, 44)
	local stripProfit = text(strip, "$0", 16, Color3.fromRGB(102, 208, 143), true)
	stripProfit.Position = UDim2.fromOffset(180, 0)
	stripProfit.Size = UDim2.fromOffset(160, 44)
	local stripRead = text(strip, "0 MW  ·  $—/MWh", 15, INK, false)
	stripRead.Position = UDim2.fromOffset(350, 0)
	stripRead.Size = UDim2.fromOffset(280, 44)
	local open = Instance.new("TextButton")
	open.BackgroundTransparency = 1
	open.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold, Enum.FontStyle.Normal)
	open.TextSize = 15
	open.TextColor3 = GOLD
	open.Text = "Open faceplate"
	open.Size = UDim2.fromOffset(140, 44)
	open.Position = UDim2.new(1, -148, 0, 0)
	open.Parent = strip
	open.MouseButton1Click:Connect(onClick.open)

	return {
		root = root,
		scale = scale,
		strip = strip,
		stripStatus = stripStatus,
		stripProfit = stripProfit,
		stripRead = stripRead,
		shift = shift,
		xp = xp,
		pill = pill,
		leadDot = leadDot,
		dayClock = dayClock,
		hourClock = hourClock,
		hourCap = hourCap,
		banner = bannerText,
		profit = profit,
		lastHour = lastHour,
		best = best,
		tiles = tiles,
		gt = gt,
		st = st,
		grid = grid,
		fuel = fuel,
		hrsg = hrsgValue,
		gtBody = gtBody,
		stBody = stBody,
		hrsgBody = hrsg,
		gtLabel = gtLabel,
		stLabel = stLabel,
		hrsgLabel = hrsgLabel,
		tubes = tubes,
		pipes = pipes,
		clearDot = clearDot,
		fans = fans,
		gtChip = gtChip,
		stChip = stChip,
		gridChip = gridChip,
		fuelChip = fuelChip,
		hrsgChip = hrsgChip,
		gtStroke = gtStroke,
		stStroke = stStroke,
		hrsgStroke = hrsgStroke,
		flow = flow,
		status = status,
		statusWord = statusWord,
		statusDetail = statusDetail,
		investigate = investigate,
		bid = buttons.bidding.button,
		alarms = buttons.alarms.button,
		alarmSub = buttons.alarms.sub,
		alarmBadge = alarmBadge,
		boardSub = buttons.leaderboard.sub,
		price = priceChart,
		output = outputChart,
		profitChart = profitChart,
		alarm = alarm,
		alarmStroke = alarmStroke,
		alarmTitle = alarmTitle,
		alarmBody = alarmBody,
		choices = choices,
		goals = goals,
		goalRows = goalRows,
		left = left,
		right = right,
	}
end

local function nextRankXp(xp: number): number
	local ranks = { 0, 250, 800, 2000, 4500, 9000 }
	for _, threshold in ranks do
		if xp < threshold then
			return threshold
		end
	end
	return 9000
end

local function chipInk(state: string): (Color3, Color3, Color3)
	if state == "ONLINE" then
		return Color3.fromRGB(62, 194, 123), Color3.fromRGB(18, 48, 31), Color3.fromRGB(62, 194, 123)
	elseif state == "DERATED" or state == "STARTING" then
		return Color3.fromRGB(232, 184, 46), Color3.fromRGB(59, 48, 16), Color3.fromRGB(232, 184, 46)
	end
	return MUTED, Color3.fromRGB(42, 48, 56), PIPE.idle
end

local function applyChip(label: TextLabel, state: string)
	local ink, fill, line = chipInk(state)
	label.Text = state
	label.TextColor3 = ink
	label.BackgroundColor3 = fill
	local outline = label:FindFirstChildOfClass("UIStroke")
	if outline then
		outline.Color = line
	end
end

local function impactLine(dollars: number): string
	if dollars ~= dollars or math.abs(dollars) < 500 then
		return "FREE"
	end
	local sign = if dollars < 0 then "-" else "+"
	local absDollars = math.abs(dollars)
	local body = if absDollars >= 10000
		then string.format("$%dk", math.floor(absDollars / 1000 + 0.5))
		else string.format("$%d", math.floor(absDollars + 0.5))
	return sign .. body .. " est."
end

local function unitState(mw: number, kind: string, derateThis: boolean): string
	if
		kind == "tripped"
		or kind == "off"
		or kind == "standby"
		or kind == "restarting"
		or kind == "starting"
		or mw < 1
	then
		return "OFFLINE"
	end
	if derateThis and kind == "derated" then
		return "DERATED"
	end
	return "ONLINE"
end

function DesktopFace.paint(
	widgets: { [string]: any },
	snapshot: any,
	money: (number) -> string,
	priceText: (number) -> string
)
	local xp = if typeof(snapshot.xp) == "number" then snapshot.xp else 0
	local rankName = tostring(snapshot.rankName or "Trainee Operator")
	widgets.xp.Text = string.format("%s  ·  %d / %d XP", rankName, math.floor(xp), nextRankXp(xp))
	local alarms = if typeof(snapshot.alarms) == "table" then #snapshot.alarms else 0
	local lead = if alarms > 0 then "Shift lead: Check alarms" else "Shift lead"
	widgets.shift.Text = lead
	if alarms > 0 then
		widgets.pill.BackgroundColor3 = Color3.fromRGB(59, 48, 16)
		widgets.leadDot.BackgroundColor3 = Color3.fromRGB(232, 184, 46)
	else
		widgets.pill.BackgroundColor3 = Color3.fromRGB(30, 44, 63)
		widgets.leadDot.BackgroundColor3 = Color3.fromRGB(111, 141, 179)
	end
	local profitValue = if typeof(snapshot.profit) == "number" then snapshot.profit else 0
	widgets.profit.Text = money(profitValue)
	widgets.profit.TextColor3 = if profitValue > 0
		then Color3.fromRGB(102, 208, 143)
		elseif profitValue < 0 then Color3.fromRGB(229, 72, 77)
		else Color3.fromRGB(127, 139, 152)
	widgets.stripProfit.Text = widgets.profit.Text
	widgets.stripProfit.TextColor3 = widgets.profit.TextColor3
	local last = if typeof(snapshot.lastProfit) == "number" then snapshot.lastProfit else 0
	local revenue = if typeof(snapshot.revenueTotal) == "number" then snapshot.revenueTotal else 0
	local fuelCost = if typeof(snapshot.fuelTotal) == "number" then snapshot.fuelTotal else 0
	local lastText = if last > 0 then "+" .. money(last) else money(last)
	widgets.lastHour.Text =
		string.format("Last hour  %s  ·  Revenue %s  ·  Fuel %s", lastText, money(revenue), money(fuelCost))
	local bestValue = snapshot.bestProfit
	widgets.best.Text = if typeof(bestValue) == "number" and bestValue >= 0
		then "Personal best  " .. money(bestValue)
		else "Personal best  —"
	if widgets.boardSub then
		widgets.boardSub.Text = if typeof(bestValue) == "number" and bestValue >= 0
			then "Personal best  " .. money(bestValue)
			else "Today, best day, lifetime"
	end
	local hour = if typeof(snapshot.hourIndex) == "number" and snapshot.hourIndex >= 1 then snapshot.hourIndex else 1
	widgets.tiles[1].value.Text = string.format("%02d", hour)
	widgets.tiles[1].sub.Text = hourEnding(hour)
	local load = if typeof(snapshot.loadPercent) == "number" then snapshot.loadPercent else 0
	widgets.tiles[2].value.Text = richValue(string.format("%d", math.floor(load + 0.5)), "%", 16)
	widgets.tiles[2].sub.Text = string.format("GT %.0f MW  ·  ST %.0f MW", snapshot.gtMW or 0, snapshot.stMW or 0)
	local cleared = snapshot.priceIsActual == true
	local priceAmount = if cleared then priceText(snapshot.price or 0) else "—"
	widgets.tiles[3].value.Text = richValue(priceAmount, "/MWh", 16)
	widgets.tiles[3].sub.Text = if cleared
		then string.format("Hour %d clearing", hour)
		else "Real-time starts at hour 1"
	local outputMW = snapshot.outputMW or 0
	widgets.tiles[4].value.Text = richValue(string.format("%d", math.floor(outputMW + 0.5)), "MW", 16)
	local heat = snapshot.heatRate or 0
	widgets.tiles[4].sub.Text = if heat > 0
		then string.format("Heat rate  %d Btu/kWh", math.floor(heat + 0.5))
		else "Heat rate  — Btu/kWh"
	local kind = tostring(snapshot.statusKind or "standby")
	local gtMW = if typeof(snapshot.gtMW) == "number" then snapshot.gtMW else 0
	local stMW = if typeof(snapshot.stMW) == "number" then snapshot.stMW else 0
	local gtState = if kind == "starting" then "STARTING" else unitState(gtMW, kind, true)
	local steamState = unitState(math.max(gtMW, outputMW), kind, false)
	local stState = unitState(stMW, kind, false)
	local gridState = unitState(outputMW, kind, false)
	local fuelFlow = if heat > 0 and outputMW > 0 then outputMW * heat / 1000 else 0
	local fuelState = unitState(fuelFlow, kind, false)
	widgets.gt.Text = string.format("%.0f MW", gtMW)
	widgets.st.Text = string.format("%.0f MW", stMW)
	widgets.grid.Text = string.format("%.0f MW", outputMW)
	local function grouped(amount: number): string
		local digits = tostring(math.floor(amount + 0.5))
		local groupedText = ""
		while #digits > 3 do
			groupedText = "," .. string.sub(digits, -3) .. groupedText
			digits = string.sub(digits, 1, #digits - 3)
		end
		return digits .. groupedText
	end
	widgets.fuel.Text = if fuelFlow > 0 then grouped(fuelFlow) .. " MMBtu/h" else "— MMBtu/h"
	widgets.hrsg.Text = if steamState == "OFFLINE" then "—" else "Steam"
	widgets.fans.Text = if outputMW > 1 then string.format("ACC %.0f%%", load) else "ACC Idle"
	applyChip(widgets.gtChip, gtState)
	applyChip(widgets.stChip, stState)
	applyChip(widgets.gridChip, gridState)
	applyChip(widgets.fuelChip, fuelState)
	applyChip(widgets.hrsgChip, steamState)
	local _, _, gtLine = chipInk(gtState)
	local _, _, stLine = chipInk(stState)
	local _, _, hrsgLine = chipInk(steamState)
	widgets.gtStroke.Color = gtLine
	widgets.stStroke.Color = stLine
	widgets.hrsgStroke.Color = hrsgLine
	local idleBody = Color3.fromRGB(58, 64, 72)
	local liveBody = Color3.fromRGB(63, 71, 82)
	widgets.gtBody.BackgroundColor3 = if gtState == "OFFLINE" then idleBody else liveBody
	widgets.stBody.BackgroundColor3 = if stState == "OFFLINE" then idleBody else liveBody
	widgets.hrsgBody.BackgroundColor3 = if steamState == "OFFLINE" then idleBody else Color3.fromRGB(32, 38, 45)
	widgets.gtLabel.TextColor3 = if gtState == "OFFLINE" then MUTED else INK
	widgets.stLabel.TextColor3 = if stState == "OFFLINE" then MUTED else INK
	widgets.hrsgLabel.TextColor3 = if steamState == "OFFLINE" then MUTED else INK
	local tubeColors = {
		Color3.fromRGB(200, 81, 43),
		Color3.fromRGB(143, 74, 46),
		Color3.fromRGB(59, 95, 134),
	}
	for index, bank in widgets.tubes do
		bank.BackgroundColor3 = if steamState == "OFFLINE" then PIPE.idle else tubeColors[((index - 1) % 3) + 1]
	end
	local flowing = gtState ~= "OFFLINE" or stState ~= "OFFLINE" or steamState ~= "OFFLINE"
	for _, run in widgets.pipes do
		run.bar.BackgroundColor3 = if flowing then run.color else PIPE.idle
		local dot = run.bar:FindFirstChild("Flow")
		if dot and dot:IsA("GuiObject") then
			dot.Visible = flowing
		end
	end
	local phase = tostring(snapshot.phase or "DayAhead")
	if phase == "RealTime" then
		local hourLoss = if typeof(snapshot.lastProfit) == "number" then snapshot.lastProfit else 0
		if outputMW > 0 and hourLoss < -500 then
			widgets.banner.Text = "Running below cost. Losing about " .. axisMoney(math.abs(hourLoss)) .. "/hr."
		else
			widgets.banner.Text = string.format(
				"REAL-TIME  ·  Hour %d of 24 is clearing now. Profit this hour is price × actual MW, minus fuel.",
				hour
			)
		end
		widgets.hourCap.Text = "THIS HOUR"
	else
		widgets.banner.Text = "DAY-AHEAD  ·  Set the plan. Each hour then clears at the real-time price."
		widgets.hourCap.Text = "THIS HOUR"
	end
	local firstAlarm: any = nil
	if typeof(snapshot.alarms) == "table" then
		for _, alarm in snapshot.alarms do
			if typeof(alarm) == "table" and typeof(alarm.responses) == "table" and #alarm.responses > 0 then
				firstAlarm = alarm
				break
			end
		end
	end
	local alarmOpen = firstAlarm ~= nil
	local alarmName = if alarmOpen then tostring(firstAlarm.text or "Alarm") else "Alarm"
	widgets.alarmSub.Text = if alarms > 0 then alarmName else "No active alarms"
	widgets.alarms.BackgroundColor3 = if alarms > 0 then Color3.fromRGB(58, 29, 32) else Color3.fromRGB(28, 33, 39)
	if widgets.alarmBadge then
		widgets.alarmBadge.Text = tostring(alarms)
		widgets.alarmBadge.Visible = alarms > 0
		if widgets.alarmBadge.Parent then
			widgets.alarmBadge.Parent.Visible = alarms > 0
		end
	end
	widgets.alarm.Visible = true
	widgets.goals.Position = UDim2.fromOffset(0, 588)
	if alarmOpen then
		widgets.alarm.BackgroundColor3 = Color3.fromRGB(42, 21, 23)
		widgets.alarmStroke.Color = Color3.fromRGB(229, 72, 77)
		widgets.clearDot.Visible = false
		widgets.alarmTitle.Position = UDim2.fromOffset(12, 4)
		local alarmId = tostring(firstAlarm.id or "")
		local alarmWord = if typeof(firstAlarm.name) == "string" and firstAlarm.name ~= ""
			then string.upper(firstAlarm.name)
			else "ALARM"
		widgets.alarmTitle.Text = "ALARM  ·  " .. alarmWord
		local report = "Open Alarms to choose a response. There is no fee."
		if alarmId == "CloggedFuelGasFilter" then
			report = "Fuel-gas filter differential is high."
		elseif alarmId == "HeatWave" then
			report = "Inlet air is hot and the real-time price is up."
		elseif alarmId == "UnitTrip" then
			report = "Output is 0 MW. Restart it, or check the cause."
		end
		if alarms > 1 then
			report = report .. "  +" .. tostring(alarms - 1) .. " more"
		end
		widgets.alarmBody.Text = report
		local responses = firstAlarm.responses
		for index, row in widgets.choices do
			local response = responses[index]
			local show = typeof(response) == "table" and typeof(response.id) == "string"
			row.button.Visible = show
			row.impact.Visible = show
			row.detail.Visible = show
			if show then
				local label = tostring(response.label or "Choose")
				if label ~= "" then
					label = string.upper(string.sub(label, 1, 1)) .. string.sub(label, 2)
				end
				row.button.Text = label
				row.button:SetAttribute("ScenarioId", alarmId)
				row.button:SetAttribute("ResponseId", response.id)
				local badge = if typeof(response.badge) == "string" then response.badge else ""
				local impact = if typeof(response.impact) == "number" then response.impact else 0
				local note = if typeof(response.note) == "string" then response.note else ""
				row.impact.Text = if note ~= "" then note elseif badge ~= "" then badge else impactLine(impact)
				row.detail.Text = tostring(response.detail or "")
			end
		end
	else
		widgets.alarm.BackgroundColor3 = Color3.fromRGB(24, 29, 35)
		widgets.alarmStroke.Color = Color3.fromRGB(69, 77, 88)
		widgets.clearDot.Visible = true
		widgets.alarmTitle.Position = UDim2.fromOffset(30, 4)
		widgets.alarmTitle.Text = "ALARMS · ALL CLEAR"
		local health = if kind == "standby"
				or kind == "off"
				or kind == "starting"
			then "Plant offline. Awaiting dispatch."
			else "No active alarms. Plant health normal."
		widgets.alarmBody.Text = health .. "  " .. gtState .. " GT · " .. steamState .. " HRSG · " .. stState .. " ST"
		for _, row in widgets.choices do
			row.button.Visible = false
			row.impact.Visible = false
			row.detail.Visible = false
		end
	end
	widgets.investigate.Visible = alarms > 0 or kind == "derated" or kind == "tripped"
	local fills = {
		standby = Color3.fromRGB(43, 62, 90),
		running = Color3.fromRGB(29, 107, 67),
		derated = Color3.fromRGB(232, 184, 46),
		off = Color3.fromRGB(58, 64, 72),
		tripped = Color3.fromRGB(168, 42, 42),
		restarting = Color3.fromRGB(92, 18, 24),
		starting = Color3.fromRGB(36, 48, 72),
	}
	local ink = if kind == "derated" then Color3.fromRGB(23, 20, 10) else Color3.fromRGB(255, 255, 255)
	widgets.status.BackgroundColor3 = fills[kind] or fills.standby
	widgets.statusWord.TextColor3 = ink
	widgets.statusDetail.TextColor3 = ink
	widgets.stripStatus.Text = widgets.statusWord.Text
	widgets.stripRead.Text = string.format(
		"%d MW  ·  %s/MWh",
		math.floor(outputMW + 0.5),
		if cleared then priceText(snapshot.price or 0) else "$—"
	)
	local function draw(
		chartWidgets,
		solidValues,
		dashValues,
		caption: string,
		labeler: (number) -> string,
		emptyTop: number
	)
		local dataPeak = math.max(peakOf(solidValues, 0), peakOf(dashValues, 0))
		local shown = if dataPeak > 0.5 then dataPeak else emptyTop
		local peak = math.max(shown, 1)
		chartWidgets.yHigh.Text = labeler(shown)
		chartWidgets.yMid.Text = labeler(shown / 2)
		chartWidgets.yLow.Text = labeler(0)
		local solidOn = hasSignal(solidValues)
		local dashOn = hasSignal(dashValues)
		placeArea(chartWidgets.area, if solidOn then solidValues else {}, peak)
		placeSeries(chartWidgets.solid, if solidOn then solidValues else {}, peak)
		placeLines(chartWidgets.solidLines, if solidOn then solidValues else {}, peak, false)
		placeSteps(chartWidgets.dashLines, chartWidgets.dashRise, if dashOn then dashValues else {}, peak)
		local nowHour = math.clamp(hour, 1, 24)
		local nowX = (nowHour - 0.5) / 24
		chartWidgets.now.Position = UDim2.fromScale(nowX, 0)
		chartWidgets.nowLabel.Position = UDim2.new(nowX, 4, 0, 0)
		chartWidgets.value.TextColor3 = chartWidgets.ink
		chartWidgets.value.Text = caption
	end
	local forecast = if typeof(snapshot.forecast) == "table" then snapshot.forecast else {}
	local priceCaption = if cleared then richValue(priceText(snapshot.price or 0), "/MWh", 12) else "—"
	draw(widgets.price, if cleared then snapshot.actual else {}, forecast, priceCaption, axisText, 120)
	local mwCaption = richValue(string.format("%d", math.floor(outputMW + 0.5)), "MW", 12)
	draw(widgets.output, snapshot.outputByHour, snapshot.schedule, mwCaption, axisText, 300)
	local bestLine = table.create(24, 0)
	local bestTotal = if typeof(bestValue) == "number" and bestValue > 0 then bestValue else 0
	for step = 1, 24 do
		bestLine[step] = bestTotal * step / 24
	end
	local profitDash = if bestTotal > 0.5 then bestLine else {}
	local profitScale = if bestTotal > 0.5 then bestTotal else 160000
	draw(widgets.profitChart, snapshot.profitByHour, profitDash, money(profitValue), axisMoney, profitScale)
	local goals = if typeof(snapshot.goals) == "table" then snapshot.goals else {}
	for index, row in widgets.goalRows do
		local goal = goals[index]
		if typeof(goal) == "table" then
			row.name.Text = tostring(goal.title or "")
			row.chip.Visible = true
			local goalId = tostring(goal.id or "")
			local produced = false
			local hoursOut = if typeof(snapshot.outputByHour) == "table" then snapshot.outputByHour else {}
			for step = 1, 24 do
				local made = hoursOut[step]
				if typeof(made) == "number" and made > 0 then
					produced = true
					break
				end
			end
			local best = if typeof(bestValue) == "number" then bestValue else 0
			local todayMark = GoalChips.mark(goalId, {
				phase = phase,
				hour = hour,
				profit = profitValue,
				best = best,
				produced = produced,
				tripped = snapshot.tripped == true or snapshot.hadTrip == true,
				savedDone = goal.done == true,
				savedMark = tostring(goal.mark or ""),
			})
			if todayMark == "BEHIND" then
				row.chip.Text = "BEHIND"
				row.chip.TextColor3 = Color3.fromRGB(229, 72, 77)
				row.chip.BackgroundColor3 = Color3.fromRGB(42, 21, 23)
			elseif todayMark == "AT RISK" then
				applyChip(row.chip, "DERATED")
				row.chip.Text = "AT RISK"
			elseif todayMark == "ON TRACK" then
				applyChip(row.chip, "ONLINE")
				row.chip.Text = "ON TRACK"
			else
				row.chip.Text = "NOT YET"
				row.chip.TextColor3 = Color3.fromRGB(111, 141, 179)
				row.chip.BackgroundColor3 = Color3.fromRGB(30, 44, 63)
				local outline = row.chip:FindFirstChildOfClass("UIStroke")
				if outline then
					outline.Color = Color3.fromRGB(111, 141, 179)
				end
			end
		else
			row.name.Text = ""
			row.chip.Visible = false
		end
	end
end

return DesktopFace

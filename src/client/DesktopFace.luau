--!strict
-- Desktop Variant A board. Two columns inside a fixed frame. The phone column stays separate.

local DesktopFace = {}

local PIPE = {
	fuel = Color3.fromRGB(224, 167, 58),
	hp = Color3.fromRGB(255, 143, 107),
	lp = Color3.fromRGB(207, 216, 227),
	cond = Color3.fromRGB(63, 160, 238),
	electric = Color3.fromRGB(83, 214, 192),
	idle = Color3.fromRGB(74, 82, 92),
}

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
	item.Text = value
	item.Parent = parent
	return item
end

local function chart(parent: Instance, title: string, order: number): { [string]: any }
	local card = box(parent, Color3.fromRGB(18, 22, 27), 10)
	card.Size = UDim2.new(1, 0, 0, 132)
	card.LayoutOrder = order
	local caption = text(card, title, 12, Color3.fromRGB(152, 163, 176), true)
	caption.Position = UDim2.fromOffset(10, 6)
	caption.Size = UDim2.new(0.62, 0, 0, 16)
	local value = text(card, "—", 18, Color3.fromRGB(236, 240, 245), true)
	value.Position = UDim2.new(1, -10, 0, 4)
	value.Size = UDim2.new(0.36, 0, 0, 20)
	value.TextXAlignment = Enum.TextXAlignment.Right
	value.AnchorPoint = Vector2.new(1, 0)
	local plot = Instance.new("Frame")
	plot.BackgroundColor3 = Color3.fromRGB(15, 19, 23)
	plot.BorderSizePixel = 0
	plot.Position = UDim2.fromOffset(10, 28)
	plot.Size = UDim2.new(1, -20, 1, -36)
	plot.Parent = card
	local function dots(name: string, wide: number, color: Color3): { Frame }
		local list = {}
		for _ = 1, 24 do
			local dot = Instance.new("Frame")
			dot.Name = name
			dot.AnchorPoint = Vector2.new(0.5, 0.5)
			dot.BorderSizePixel = 0
			dot.BackgroundColor3 = color
			dot.Size = UDim2.fromOffset(wide, if name == "Dash" then 3 else 6)
			dot.Visible = false
			dot.Parent = plot
			table.insert(list, dot)
		end
		return list
	end
	local now = Instance.new("Frame")
	now.Name = "Now"
	now.BackgroundColor3 = Color3.fromRGB(216, 189, 106)
	now.BorderSizePixel = 0
	now.AnchorPoint = Vector2.new(0.5, 0)
	now.Size = UDim2.new(0, 2, 1, 0)
	now.Position = UDim2.fromScale(0, 0)
	now.ZIndex = 3
	now.Parent = plot
	local nowLabel = text(plot, "NOW", 10, Color3.fromRGB(216, 189, 106), true)
	nowLabel.Position = UDim2.fromOffset(4, 0)
	nowLabel.Size = UDim2.fromOffset(36, 12)
	nowLabel.ZIndex = 4
	return {
		value = value,
		plot = plot,
		solid = dots("Solid", 6, Color3.fromRGB(111, 178, 239)),
		dash = dots("Dash", 4, Color3.fromRGB(108, 118, 132)),
		now = now,
		nowLabel = nowLabel,
	}
end

local function placeSeries(dots: { Frame }, values: { number }?, peak: number, allowZero: boolean)
	for hour, dot in dots do
		local value = if typeof(values) == "table" then values[hour] else nil
		local show = typeof(value) == "number" and value == value and (allowZero or value >= 0)
		dot.Visible = show
		if show and typeof(value) == "number" then
			local y = 1 - math.clamp(value / math.max(peak, 0.001), 0, 1)
			dot.Position = UDim2.fromScale((hour - 0.5) / 24, y)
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

function DesktopFace.build(parent: Instance, onClick: { [string]: () -> () }): { [string]: any }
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
	local shellStroke = Instance.new("UIStroke")
	shellStroke.Color = Color3.fromRGB(69, 77, 88)
	shellStroke.Thickness = 1.5
	shellStroke.Parent = root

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
	header.Size = UDim2.new(1, 0, 0, 72)
	local title = text(header, "SPARK SPREAD TYCOON", 22, Color3.fromRGB(236, 240, 245), true)
	title.Position = UDim2.fromOffset(14, 10)
	title.Size = UDim2.fromOffset(280, 26)
	local chip = box(header, Color3.fromRGB(21, 25, 30), 4)
	chip.Position = UDim2.fromOffset(300, 12)
	chip.Size = UDim2.fromOffset(118, 22)
	local chipStroke = Instance.new("UIStroke")
	chipStroke.Color = Color3.fromRGB(216, 189, 106)
	chipStroke.Parent = chip
	local chipText = text(chip, "EARLY ACCESS", 11, Color3.fromRGB(216, 189, 106), true)
	chipText.Size = UDim2.fromScale(1, 1)
	chipText.TextXAlignment = Enum.TextXAlignment.Center
	local subtitle = text(header, "Every megawatt counts", 14, Color3.fromRGB(152, 163, 176), false)
	subtitle.Position = UDim2.fromOffset(14, 40)
	subtitle.Size = UDim2.fromOffset(280, 18)
	local pill = box(header, Color3.fromRGB(30, 44, 63), 10)
	pill.Position = UDim2.fromOffset(430, 12)
	pill.Size = UDim2.fromOffset(200, 48)
	local shift = text(pill, "Shift lead", 15, Color3.fromRGB(236, 240, 245), true)
	shift.Position = UDim2.fromOffset(12, 4)
	shift.Size = UDim2.new(1, -16, 0, 18)
	local xp = text(pill, "Trainee Operator  ·  0 / 250 XP", 12, Color3.fromRGB(152, 163, 176), false)
	xp.Position = UDim2.fromOffset(12, 24)
	xp.Size = UDim2.new(1, -16, 0, 16)
	local dayClock = text(header, "15:00", 26, Color3.fromRGB(216, 189, 106), true)
	dayClock.Position = UDim2.new(1, -150, 0, 8)
	dayClock.Size = UDim2.fromOffset(70, 28)
	dayClock.TextXAlignment = Enum.TextXAlignment.Center
	local dayCap = text(header, "DAY LEFT", 11, Color3.fromRGB(152, 163, 176), true)
	dayCap.Position = UDim2.new(1, -150, 0, 38)
	dayCap.Size = UDim2.fromOffset(70, 14)
	dayCap.TextXAlignment = Enum.TextXAlignment.Center
	local hourClock = text(header, "1:30", 26, Color3.fromRGB(236, 240, 245), true)
	hourClock.Position = UDim2.new(1, -74, 0, 8)
	hourClock.Size = UDim2.fromOffset(64, 28)
	hourClock.TextXAlignment = Enum.TextXAlignment.Center
	local hourCap = text(header, "THIS HOUR", 11, Color3.fromRGB(152, 163, 176), true)
	hourCap.Position = UDim2.new(1, -74, 0, 38)
	hourCap.Size = UDim2.fromOffset(64, 14)
	hourCap.TextXAlignment = Enum.TextXAlignment.Center

	local banner = box(left, Color3.fromRGB(24, 29, 35), 10)
	banner.Position = UDim2.fromOffset(0, 80)
	banner.Size = UDim2.new(1, 0, 0, 36)
	local bannerText = text(
		banner,
		"DAY-AHEAD  ·  Set the plan. Each hour then clears at the real-time price.",
		15,
		Color3.fromRGB(236, 240, 245),
		false
	)
	bannerText.Position = UDim2.fromOffset(12, 0)
	bannerText.Size = UDim2.new(1, -24, 1, 0)

	local hero = box(left, Color3.fromRGB(28, 33, 39), 10)
	hero.Position = UDim2.fromOffset(0, 124)
	hero.Size = UDim2.new(1, 0, 0, 168)
	local profitCap = text(hero, "MARKET-DAY PROFIT", 12, Color3.fromRGB(152, 163, 176), true)
	profitCap.Position = UDim2.fromOffset(16, 10)
	profitCap.Size = UDim2.fromOffset(220, 16)
	local profit = text(hero, "$0", 56, Color3.fromRGB(127, 139, 152), true)
	profit.Position = UDim2.fromOffset(16, 28)
	profit.Size = UDim2.fromOffset(280, 62)
	local lastHour = text(hero, "Last hour  —", 14, Color3.fromRGB(207, 214, 223), false)
	lastHour.Position = UDim2.fromOffset(16, 96)
	lastHour.Size = UDim2.fromOffset(300, 18)
	local best = text(hero, "Personal best  —", 14, Color3.fromRGB(152, 163, 176), false)
	best.Position = UDim2.fromOffset(16, 118)
	best.Size = UDim2.fromOffset(300, 18)
	local tiles = {}
	local captions = { "H.E.", "LOAD", "REAL-TIME PRICE", "OUTPUT" }
	for index, caption in captions do
		local col = (index - 1) % 2
		local row = math.floor((index - 1) / 2)
		local cell = Instance.new("Frame")
		cell.BackgroundTransparency = 1
		cell.Position = UDim2.fromScale(0.42 + col * 0.29, row * 0.5)
		cell.Size = UDim2.fromScale(0.28, 0.5)
		cell.Parent = hero
		local cap = text(cell, caption, 12, Color3.fromRGB(152, 163, 176), true)
		cap.Size = UDim2.new(1, -8, 0, 16)
		cap.Position = UDim2.fromOffset(8, 8)
		local value = text(cell, "—", 28, Color3.fromRGB(236, 240, 245), true)
		value.Position = UDim2.fromOffset(8, 26)
		value.Size = UDim2.new(1, -8, 0, 32)
		local sub = text(cell, "", 13, Color3.fromRGB(152, 163, 176), false)
		sub.Position = UDim2.fromOffset(8, 58)
		sub.Size = UDim2.new(1, -8, 0, 16)
		tiles[index] = { value = value, sub = sub }
	end

	local train = box(left, Color3.fromRGB(18, 22, 27), 10)
	train.Position = UDim2.fromOffset(0, 300)
	train.Size = UDim2.new(1, 0, 0, 168)
	local trainTitle = text(train, "PLANT TRAIN  ·  LIVE", 12, Color3.fromRGB(152, 163, 176), true)
	trainTitle.Position = UDim2.fromOffset(12, 8)
	trainTitle.Size = UDim2.fromOffset(240, 16)
	local walk = Instance.new("TextButton")
	walk.Name = "WalkYard"
	walk.AutoButtonColor = true
	walk.BackgroundColor3 = Color3.fromRGB(44, 51, 60)
	walk.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold, Enum.FontStyle.Normal)
	walk.TextSize = 14
	walk.TextColor3 = Color3.fromRGB(236, 240, 245)
	walk.Text = "Walk the yard"
	walk.Size = UDim2.fromOffset(130, 28)
	walk.Position = UDim2.new(1, -142, 0, 6)
	walk.Parent = train
	local walkCorner = Instance.new("UICorner")
	walkCorner.CornerRadius = UDim.new(0, 8)
	walkCorner.Parent = walk
	walk.MouseButton1Click:Connect(onClick.walk)
	local legend = text(
		train,
		"Fuel gas   HP steam   LP steam   Condensate   Electric   Idle",
		12,
		Color3.fromRGB(195, 203, 213),
		false
	)
	legend.Position = UDim2.fromOffset(12, 142)
	legend.Size = UDim2.new(1, -24, 0, 16)
	local pipes = Instance.new("Frame")
	pipes.BackgroundTransparency = 1
	pipes.Position = UDim2.fromOffset(12, 32)
	pipes.Size = UDim2.new(1, -24, 0, 18)
	pipes.Parent = train
	local pipeColors = { PIPE.fuel, PIPE.hp, PIPE.lp, PIPE.cond, PIPE.electric, PIPE.idle }
	for index, color in pipeColors do
		local pipe = Instance.new("Frame")
		pipe.BackgroundColor3 = color
		pipe.BorderSizePixel = 0
		pipe.Position = UDim2.fromScale((index - 1) / 6, 0.35)
		pipe.Size = UDim2.new(1 / 6, -8, 0, 6)
		pipe.Parent = pipes
	end
	local flow = {}
	for index = 1, 8 do
		local dot = Instance.new("Frame")
		dot.Name = "Flow"
		dot.BackgroundColor3 = PIPE.electric
		dot.BorderSizePixel = 0
		dot.Size = UDim2.fromOffset(8, 8)
		dot.Position = UDim2.new((index - 1) / 8, 0, 0, 56)
		dot.Parent = train
		local dotCorner = Instance.new("UICorner")
		dotCorner.CornerRadius = UDim.new(1, 0)
		dotCorner.Parent = dot
		table.insert(flow, dot)
	end
	local gt = text(train, "GAS TURBINE  0 MW", 16, Color3.fromRGB(236, 240, 245), true)
	gt.Position = UDim2.fromOffset(12, 78)
	gt.Size = UDim2.fromOffset(220, 20)
	local st = text(train, "STEAM TURBINE  0 MW", 16, Color3.fromRGB(236, 240, 245), true)
	st.Position = UDim2.fromOffset(250, 78)
	st.Size = UDim2.fromOffset(230, 20)
	local grid = text(train, "GRID EXPORT  0 MW", 16, Color3.fromRGB(236, 240, 245), true)
	grid.Position = UDim2.fromOffset(490, 78)
	grid.Size = UDim2.fromOffset(220, 20)
	local fuel = text(train, "FUEL GAS  — MMBtu/h", 14, PIPE.fuel, true)
	fuel.Position = UDim2.fromOffset(12, 108)
	fuel.Size = UDim2.fromOffset(240, 18)
	local fans = text(train, "ACC FANS  —", 14, Color3.fromRGB(207, 216, 227), true)
	fans.Position = UDim2.fromOffset(270, 108)
	fans.Size = UDim2.fromOffset(180, 18)

	local status = Instance.new("TextButton")
	status.Name = "UnitStatus"
	status.AutoButtonColor = false
	status.BackgroundColor3 = Color3.fromRGB(43, 62, 90)
	status.Text = ""
	status.Position = UDim2.fromOffset(0, 476)
	status.Size = UDim2.new(1, 0, 0, 78)
	status.Parent = left
	local statusCorner = Instance.new("UICorner")
	statusCorner.CornerRadius = UDim.new(0, 12)
	statusCorner.Parent = status
	local statusWord = text(status, "STANDBY", 36, Color3.fromRGB(255, 255, 255), true)
	statusWord.Size = UDim2.new(1, -180, 0, 40)
	statusWord.Position = UDim2.fromOffset(0, 8)
	statusWord.TextXAlignment = Enum.TextXAlignment.Center
	local statusDetail = text(status, "Awaiting dispatch  ·  0 MW", 16, Color3.fromRGB(255, 255, 255), false)
	statusDetail.Size = UDim2.new(1, -180, 0, 20)
	statusDetail.Position = UDim2.fromOffset(0, 48)
	statusDetail.TextXAlignment = Enum.TextXAlignment.Center
	local investigate = text(status, "Tap to investigate", 16, Color3.fromRGB(255, 255, 255), true)
	investigate.AnchorPoint = Vector2.new(1, 0.5)
	investigate.Position = UDim2.new(1, -16, 0.5, 0)
	investigate.Size = UDim2.fromOffset(160, 28)
	investigate.TextXAlignment = Enum.TextXAlignment.Right
	investigate.Visible = false
	status.MouseButton1Click:Connect(onClick.investigate)

	local nav = Instance.new("Frame")
	nav.BackgroundTransparency = 1
	nav.Position = UDim2.fromOffset(0, 562)
	nav.Size = UDim2.new(1, 0, 0, 126)
	nav.Parent = left
	local accents = {
		Color3.fromRGB(232, 184, 46),
		Color3.fromRGB(229, 72, 77),
		Color3.fromRGB(63, 160, 238),
		Color3.fromRGB(216, 189, 106),
		Color3.fromRGB(83, 214, 192),
		Color3.fromRGB(183, 156, 240),
	}
	local names = { "BIDDING", "ALARMS", "MARKET DAY SUMMARY", "LEADERBOARD", "HOW TO PLAY", "SUPPORTER" }
	local subs = {
		"Four day-parts, or hourly offers",
		"No active alarms",
		"Day profit, grade, and one tip",
		"Today, best day, lifetime",
		"Plan, market, and score",
		"Cosmetic badge only",
	}
	local keys = { "bidding", "alarms", "summary", "leaderboard", "help", "supporter" }
	local buttons = {}
	for index, name in names do
		local col = (index - 1) % 3
		local row = math.floor((index - 1) / 3)
		local tile = Instance.new("TextButton")
		tile.Name = name
		tile.AutoButtonColor = true
		tile.BackgroundColor3 = Color3.fromRGB(28, 33, 39)
		tile.Text = ""
		tile.Size = UDim2.new(1 / 3, -8, 0, 58)
		tile.Position = UDim2.new(col / 3, 4, row, row * 8)
		tile.Parent = nav
		local tileCorner = Instance.new("UICorner")
		tileCorner.CornerRadius = UDim.new(0, 10)
		tileCorner.Parent = tile
		local accent = Instance.new("Frame")
		accent.BackgroundColor3 = accents[index]
		accent.BorderSizePixel = 0
		accent.Size = UDim2.new(0, 6, 1, 0)
		accent.Parent = tile
		local label = text(tile, name, 14, Color3.fromRGB(236, 240, 245), true)
		label.Position = UDim2.fromOffset(14, 6)
		label.Size = UDim2.new(1, -20, 0, 18)
		local sub = text(tile, subs[index], 12, Color3.fromRGB(152, 163, 176), false)
		sub.Position = UDim2.fromOffset(14, 28)
		sub.Size = UDim2.new(1, -20, 0, 22)
		sub.TextWrapped = true
		local action = onClick[keys[index]]
		if action then
			tile.MouseButton1Click:Connect(action)
		end
		buttons[keys[index]] = { button = tile, sub = sub }
	end

	local trendsTitle = text(right, "LIVE TRENDS  ·  24-HOUR MARKET DAY", 13, Color3.fromRGB(216, 189, 106), true)
	trendsTitle.Size = UDim2.new(1, 0, 0, 18)
	local priceChart = chart(right, "REAL-TIME PRICE", 0)
	priceChart.value.Parent.Position = UDim2.fromOffset(0, 24)
	local outputChart = chart(right, "OUTPUT VS BID", 0)
	outputChart.value.Parent.Position = UDim2.fromOffset(0, 164)
	for _, dot in outputChart.solid do
		dot.BackgroundColor3 = Color3.fromRGB(232, 184, 46)
	end
	local profitChart = chart(right, "PROFIT VS BEST DAY", 0)
	profitChart.value.Parent.Position = UDim2.fromOffset(0, 304)
	for _, dot in profitChart.solid do
		dot.BackgroundColor3 = Color3.fromRGB(102, 208, 143)
	end

	local alarm = box(right, Color3.fromRGB(42, 21, 23), 12)
	alarm.Position = UDim2.fromOffset(0, 444)
	alarm.Size = UDim2.new(1, 0, 0, 110)
	alarm.Visible = false
	local alarmTitle = text(alarm, "ALARM", 13, Color3.fromRGB(215, 221, 229), true)
	alarmTitle.Position = UDim2.fromOffset(12, 8)
	alarmTitle.Size = UDim2.new(1, -24, 0, 16)
	local alarmBody = text(alarm, "", 14, Color3.fromRGB(228, 233, 239), false)
	alarmBody.Position = UDim2.fromOffset(12, 28)
	alarmBody.Size = UDim2.new(1, -24, 0, 70)
	alarmBody.TextWrapped = true
	alarmBody.TextYAlignment = Enum.TextYAlignment.Top

	local goals = box(right, Color3.fromRGB(18, 22, 27), 10)
	goals.Position = UDim2.fromOffset(0, 562)
	goals.Size = UDim2.new(1, 0, 0, 120)
	local goalsTitle = text(goals, "TODAY'S GOALS  ·  OPTIONAL, NO PENALTY", 12, Color3.fromRGB(152, 163, 176), true)
	goalsTitle.Position = UDim2.fromOffset(10, 8)
	goalsTitle.Size = UDim2.new(1, -20, 0, 16)
	local goalRows = {}
	for index = 1, 3 do
		local name = text(goals, "", 14, Color3.fromRGB(236, 240, 245), true)
		name.Position = UDim2.fromOffset(10, 28 + (index - 1) * 28)
		name.Size = UDim2.new(1, -120, 0, 24)
		local mark = text(goals, "NOT YET", 12, Color3.fromRGB(111, 141, 179), true)
		mark.Position = UDim2.new(1, -100, 0, 30 + (index - 1) * 28)
		mark.Size = UDim2.fromOffset(88, 18)
		mark.TextXAlignment = Enum.TextXAlignment.Right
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
	stripProfit.Size = UDim2.fromOffset(140, 44)
	local stripRead = text(strip, "0 MW  ·  $—/MWh", 15, Color3.fromRGB(236, 240, 245), false)
	stripRead.Position = UDim2.fromOffset(330, 0)
	stripRead.Size = UDim2.fromOffset(280, 44)
	local open = Instance.new("TextButton")
	open.BackgroundTransparency = 1
	open.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold, Enum.FontStyle.Normal)
	open.TextSize = 15
	open.TextColor3 = Color3.fromRGB(216, 189, 106)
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
		fans = fans,
		flow = flow,
		status = status,
		statusWord = statusWord,
		statusDetail = statusDetail,
		investigate = investigate,
		bid = buttons.bidding.button,
		alarms = buttons.alarms.button,
		alarmSub = buttons.alarms.sub,
		price = priceChart,
		output = outputChart,
		profitChart = profitChart,
		alarm = alarm,
		alarmTitle = alarmTitle,
		alarmBody = alarmBody,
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
	widgets.shift.Text = if alarms > 0 then "Shift lead: Check alarms" else "Shift lead"
	local profitValue = if typeof(snapshot.profit) == "number" then snapshot.profit else 0
	widgets.profit.Text = money(profitValue)
	widgets.profit.TextColor3 = if profitValue > 1
		then Color3.fromRGB(102, 208, 143)
		elseif profitValue < -1 then Color3.fromRGB(229, 72, 77)
		else Color3.fromRGB(127, 139, 152)
	widgets.stripProfit.Text = widgets.profit.Text
	widgets.stripProfit.TextColor3 = widgets.profit.TextColor3
	local last = if typeof(snapshot.lastProfit) == "number" then snapshot.lastProfit else 0
	local revenue = if typeof(snapshot.revenueTotal) == "number" then snapshot.revenueTotal else 0
	local fuelCost = if typeof(snapshot.fuelTotal) == "number" then snapshot.fuelTotal else 0
	widgets.lastHour.Text =
		string.format("Last hour  %s   ·  Revenue %s   ·  Fuel %s", money(last), money(revenue), money(fuelCost))
	local bestValue = snapshot.bestProfit
	widgets.best.Text = if typeof(bestValue) == "number" and bestValue >= 0
		then "Personal best  " .. money(bestValue)
		else "Personal best  —"
	local hour = if typeof(snapshot.hourIndex) == "number" and snapshot.hourIndex >= 1 then snapshot.hourIndex else 1
	widgets.tiles[1].value.Text = string.format("%02d", hour)
	widgets.tiles[1].sub.Text = "Hour ending"
	local load = if typeof(snapshot.loadPercent) == "number" then snapshot.loadPercent else 0
	widgets.tiles[2].value.Text = string.format("%d%%", math.floor(load + 0.5))
	widgets.tiles[2].sub.Text = string.format("GT %.0f MW  ·  ST %.0f MW", snapshot.gtMW or 0, snapshot.stMW or 0)
	local cleared = snapshot.priceIsActual == true
	widgets.tiles[3].value.Text = if cleared then priceText(snapshot.price or 0) .. "/MWh" else "—/MWh"
	widgets.tiles[3].sub.Text = if cleared
		then string.format("Hour %d clearing", hour)
		else "Real-time starts at hour 1"
	widgets.tiles[4].value.Text = string.format("%d MW", math.floor((snapshot.outputMW or 0) + 0.5))
	local heat = snapshot.heatRate or 0
	widgets.tiles[4].sub.Text = if heat > 0
		then string.format("Heat rate  %d Btu/kWh", math.floor(heat + 0.5))
		else "Heat rate  — Btu/kWh"
	widgets.gt.Text = string.format("GAS TURBINE  %.0f MW", snapshot.gtMW or 0)
	widgets.st.Text = string.format("STEAM TURBINE  %.0f MW", snapshot.stMW or 0)
	widgets.grid.Text = string.format("GRID EXPORT  %.0f MW", snapshot.outputMW or 0)
	local outputMW = snapshot.outputMW or 0
	widgets.fuel.Text = if heat > 0 and outputMW > 0
		then string.format("FUEL GAS  %.0f MMBtu/h", outputMW * heat / 1000)
		else "FUEL GAS  — MMBtu/h"
	widgets.fans.Text = if outputMW > 1 then "ACC FANS  Online" else "ACC FANS  Idle"
	local phase = tostring(snapshot.phase or "DayAhead")
	if phase == "RealTime" then
		widgets.banner.Text = string.format(
			"REAL-TIME  ·  Hour %d of 24 is clearing now. Profit this hour is price × actual MW, minus fuel.",
			hour
		)
		widgets.hourCap.Text = "THIS HOUR"
	else
		widgets.banner.Text = "DAY-AHEAD  ·  Set the plan. Each hour then clears at the real-time price."
		widgets.hourCap.Text = "THIS HOUR"
	end
	widgets.alarmSub.Text = if alarms > 0 then string.format("%d active", alarms) else "No active alarms"
	local alarm = if typeof(snapshot.alarms) == "table" then snapshot.alarms[1] else nil
	widgets.alarm.Visible = typeof(alarm) == "table"
	if typeof(alarm) == "table" then
		widgets.alarmTitle.Text = "ALARM  ·  " .. string.upper(tostring(alarm.text or "Unit"))
		widgets.alarmBody.Text = "Open Alarms to choose a response. There is no fee."
	end
	widgets.investigate.Visible = alarms > 0 or snapshot.statusKind == "derated" or snapshot.statusKind == "tripped"
	local kind = tostring(snapshot.statusKind or "standby")
	local fills = {
		standby = Color3.fromRGB(43, 62, 90),
		running = Color3.fromRGB(29, 107, 67),
		derated = Color3.fromRGB(232, 184, 46),
		off = Color3.fromRGB(58, 64, 72),
		tripped = Color3.fromRGB(168, 42, 42),
		restarting = Color3.fromRGB(92, 18, 24),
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
	local function draw(chartWidgets, solidValues, dashValues, solidFloor: number, dashFloor: number, caption: string)
		local solidPeak = peakOf(solidValues, solidFloor)
		local dashPeak = peakOf(dashValues, dashFloor)
		local peak = math.max(solidPeak, dashPeak, 1)
		placeSeries(chartWidgets.solid, solidValues, peak, false)
		placeSeries(chartWidgets.dash, dashValues, peak, true)
		local nowHour = math.clamp(hour, 1, 24)
		chartWidgets.now.Position = UDim2.fromScale((nowHour - 0.5) / 24, 0)
		chartWidgets.value.Text = caption
	end
	local forecast = if typeof(snapshot.forecast) == "table" then snapshot.forecast else {}
	draw(widgets.price, if cleared then snapshot.actual else {}, forecast, 1, 1, widgets.tiles[3].value.Text)
	draw(widgets.output, snapshot.outputByHour, snapshot.schedule, 1, 1, widgets.tiles[4].value.Text)
	local bestLine = table.create(24, 0)
	local bestTotal = if typeof(bestValue) == "number" and bestValue > 0 then bestValue else 0
	for step = 1, 24 do
		bestLine[step] = bestTotal * step / 24
	end
	draw(widgets.profitChart, snapshot.profitByHour, bestLine, 1, 1, money(profitValue))
	local goals = if typeof(snapshot.goals) == "table" then snapshot.goals else {}
	for index, row in widgets.goalRows do
		local goal = goals[index]
		if typeof(goal) == "table" then
			row.name.Text = tostring(goal.title or "")
			local done = goal.done == true or goal.mark == "Done"
			if done then
				row.chip.Text = "ON TRACK"
				row.chip.TextColor3 = Color3.fromRGB(62, 194, 123)
			elseif goal.mark == "When you want" then
				row.chip.Text = "AT RISK"
				row.chip.TextColor3 = Color3.fromRGB(232, 184, 46)
			else
				row.chip.Text = "NOT YET"
				row.chip.TextColor3 = Color3.fromRGB(111, 141, 179)
			end
		else
			row.name.Text = ""
			row.chip.Text = ""
		end
	end
end

return DesktopFace

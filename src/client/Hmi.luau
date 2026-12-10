--!strict
-- Control-room faceplate. One board, section panels, no full-screen scroll.
-- The root does not capture the mouse, and the bottom of the screen stays clear
-- so the player can walk the yard.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local function loadModule(parent: Instance, name: string): any
	local child = parent:WaitForChild(name)
	if not child:IsA("ModuleScript") then
		error("[Spark Spread] Missing module " .. name)
	end
	return require(child)
end

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Career = loadModule(Shared, "Career")
local Config = loadModule(Shared, "Config")
local Format = loadModule(Shared, "Format")
local HudPolicy = loadModule(Shared, "HudPolicy")
local Net = loadModule(Shared, "Net")
local PlantModel = loadModule(Shared, "PlantModel")

local Hmi = {}

local COLOR = {
	bg = Color3.fromRGB(14, 16, 20),
	panel = Color3.fromRGB(24, 28, 34),
	raised = Color3.fromRGB(36, 42, 50),
	line = Color3.fromRGB(88, 96, 108),
	text = Color3.fromRGB(236, 240, 245),
	muted = Color3.fromRGB(154, 164, 176),
	green = Color3.fromRGB(62, 214, 140),
	greenDeep = Color3.fromRGB(16, 48, 36),
	amber = Color3.fromRGB(255, 196, 64),
	amberDeep = Color3.fromRGB(72, 52, 12),
	ink = Color3.fromRGB(16, 18, 22),
	red = Color3.fromRGB(232, 86, 86),
	redDeep = Color3.fromRGB(72, 22, 26),
}

local HOURS = Config.Round.MarketHours
local chosenLevels: { [string]: string } = {}
local schedule: { number } = {}
local hud = HudPolicy.initial()
local tripHidden = ""
local coachStep = 0
local coachDismissed = false
local replayCoach = false
local shownProfit = 0
local targetProfit = 0
local shakeUntil = 0
local lastStatus = ""
local lastSnapshot: any = nil
local updateWarned = false
local gui: { [string]: any } = {}

local setEvent: RemoteEvent
local responseEvent: RemoteEvent
local dismissEvent: RemoteEvent
local debugEvent: RemoteEvent
local advanceEvent: RemoteEvent

local function corner(parent: Instance, radius: number)
	local item = Instance.new("UICorner")
	item.CornerRadius = UDim.new(0, radius)
	item.Parent = parent
end

local function stroke(parent: Instance, color: Color3)
	local item = Instance.new("UIStroke")
	item.Color = color
	item.Thickness = 1
	item.Parent = parent
	return item
end

local function label(parent: Instance, text: string, size: number, color: Color3, font: Enum.Font): TextLabel
	local item = Instance.new("TextLabel")
	item.BackgroundTransparency = 1
	item.Font = font
	item.TextSize = size
	item.TextColor3 = color
	item.TextXAlignment = Enum.TextXAlignment.Left
	item.TextYAlignment = Enum.TextYAlignment.Center
	item.Text = text
	item.Parent = parent
	return item
end

local function metalButton(parent: Instance, text: string): TextButton
	local item = Instance.new("TextButton")
	item.AutoButtonColor = true
	item.BackgroundColor3 = COLOR.raised
	item.Font = Enum.Font.GothamBold
	item.TextSize = 16
	item.TextColor3 = COLOR.text
	item.Text = text
	item.Size = UDim2.new(1, 0, 0, 48)
	item.Parent = parent
	corner(item, 8)
	stroke(item, COLOR.line)
	return item
end

local function capitalize(text: string): string
	if text == "" then
		return text
	end
	return string.upper(string.sub(text, 1, 1)) .. string.sub(text, 2)
end

local function findAlarm(snapshot: any, id: string): any
	local alarms = if typeof(snapshot.alarms) == "table" then snapshot.alarms else {}
	for _, alarm in alarms do
		if typeof(alarm) == "table" and alarm.id == id then
			local responses = if typeof(alarm.responses) == "table" then alarm.responses else {}
			if #responses > 0 then
				return alarm
			end
		end
	end
	return nil
end

local function alarmCount(snapshot: any): number
	local alarms = if typeof(snapshot.alarms) == "table" then snapshot.alarms else {}
	local count = 0
	for _, alarm in alarms do
		if typeof(alarm) == "table" then
			local responses = if typeof(alarm.responses) == "table" then alarm.responses else {}
			if #responses > 0 then
				count = count + 1
			end
		end
	end
	return count
end

local function sendPlan()
	if setEvent == nil then
		return
	end
	local levels: { [string]: string } = {}
	for _, block in PlantModel.blocks() do
		local chosen = chosenLevels[block.id]
		if chosen == nil then
			chosen = PlantModel.inferBlockLevel(schedule, block.firstHour, block.lastHour)
		end
		levels[block.id] = chosen
	end
	setEvent:FireServer({ kind = "blocks", levels = levels })
	hud = HudPolicy.reduce(hud, { kind = "runPlan" })
end

local function choose(scenarioId: string, responseId: string)
	if responseEvent == nil then
		return
	end
	responseEvent:FireServer({ scenarioId = scenarioId, responseId = responseId })
	tripHidden = scenarioId
end

local function statusCopy(snapshot: any): (string, string, Color3, Color3)
	local kind = if typeof(snapshot.statusKind) == "string" then snapshot.statusKind else "running"
	local mw = math.floor((snapshot.outputMW or 0) + 0.5)
	if kind == "tripped" then
		return "TRIPPED", "Output is 0 MW. Choose a restart.", COLOR.text, COLOR.redDeep
	end
	if kind == "restarting" then
		local left = math.max(0, math.floor((snapshot.startupHoursRemaining or 0) + 0.5))
		return "RESTARTING", string.format("%d market hour(s) at 0 MW.", left), COLOR.text, COLOR.redDeep
	end
	if kind == "derated" then
		local name = "Filter alarm"
		if findAlarm(snapshot, "HeatWave") then
			name = "Heat alarm"
		end
		return "DERATED", string.format("%d MW · %s · Tap to investigate ›", mw, name), COLOR.ink, COLOR.amber
	end
	if kind == "off" then
		return "OFF", "By plan · 0 MW", COLOR.text, COLOR.raised
	end
	if kind == "standby" then
		return "STANDBY", "Awaiting dispatch · 0 MW", COLOR.text, COLOR.raised
	end
	return "RUNNING", string.format("As bid · %d MW", mw), COLOR.ink, COLOR.green
end

local function fillChoices(parent: Instance, alarm: any, layoutOrderStart: number)
	local responses = if typeof(alarm.responses) == "table" then alarm.responses else {}
	local order = layoutOrderStart
	for _, response in responses do
		if typeof(response) ~= "table" or typeof(response.id) ~= "string" then
			continue
		end
		local wrap = Instance.new("Frame")
		wrap.BackgroundTransparency = 1
		wrap.Size = UDim2.new(1, 0, 0, 78)
		wrap.LayoutOrder = order
		wrap.Parent = parent
		order = order + 1
		local button = metalButton(wrap, capitalize(response.label))
		button.Size = UDim2.new(0.62, -6, 0, 48)
		local badge = if typeof(response.badge) == "string" and response.badge ~= "" then response.badge else ""
		local impact = if typeof(response.impact) == "number" then response.impact else 0
		local readout = if badge ~= "" then badge else Format.impact(impact)
		local cost = label(wrap, readout, 18, if badge ~= "" then COLOR.red else COLOR.amber, Enum.Font.GothamBold)
		cost.AnchorPoint = Vector2.new(1, 0)
		cost.Position = UDim2.new(1, 0, 0, 8)
		cost.Size = UDim2.new(0.36, 0, 0, 28)
		cost.TextXAlignment = Enum.TextXAlignment.Right
		local detail = if typeof(response.detail) == "string" then response.detail else ""
		local detailLine = label(wrap, capitalize(detail), 13, COLOR.muted, Enum.Font.GothamMedium)
		detailLine.Position = UDim2.fromOffset(0, 52)
		detailLine.Size = UDim2.new(1, 0, 0, 22)
		local scenarioId = alarm.id
		local responseId = response.id
		button.MouseButton1Click:Connect(function()
			choose(scenarioId, responseId)
		end)
	end
end

local function showSection(name: string)
	gui.home.Visible = name == ""
	gui.panel.Visible = name ~= ""
	gui.panelTitle.Text = ""
	for _, child in gui.panelBody:GetChildren() do
		if not child:IsA("UIListLayout") and not child:IsA("UIPadding") then
			child:Destroy()
		end
	end
end

local function openBidding()
	showSection("bidding")
	gui.panelTitle.Text = "Bidding"
	local advanced = false
	local function redraw()
		for _, child in gui.panelBody:GetChildren() do
			if child:IsA("Frame") or child:IsA("TextButton") or child:IsA("TextLabel") then
				child:Destroy()
			end
		end
		local tab = metalButton(gui.panelBody, if advanced then "Plan" else "Advanced")
		tab.LayoutOrder = 1
		tab.Size = UDim2.new(1, 0, 0, 44)
		tab.MouseButton1Click:Connect(function()
			advanced = not advanced
			redraw()
		end)
		if not advanced then
			local order = 2
			for _, block in PlantModel.blocks() do
				local row = Instance.new("Frame")
				row.BackgroundTransparency = 1
				row.Size = UDim2.new(1, 0, 0, 52)
				row.LayoutOrder = order
				row.Parent = gui.panelBody
				order = order + 1
				local name = label(row, block.name, 16, COLOR.text, Enum.Font.GothamBold)
				name.Size = UDim2.fromScale(0.42, 1)
				local level = chosenLevels[block.id]
					or PlantModel.inferBlockLevel(schedule, block.firstHour, block.lastHour)
				local pills = Instance.new("Frame")
				pills.BackgroundTransparency = 1
				pills.Position = UDim2.fromScale(0.42, 0)
				pills.Size = UDim2.fromScale(0.58, 1)
				pills.Parent = row
				local layout = Instance.new("UIListLayout")
				layout.FillDirection = Enum.FillDirection.Horizontal
				layout.Padding = UDim.new(0, 6)
				layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
				layout.VerticalAlignment = Enum.VerticalAlignment.Center
				layout.Parent = pills
				for _, levelId in PlantModel.levelOrder() do
					local pill = metalButton(pills, levelId)
					pill.Size = UDim2.new(0.23, 0, 0, 44)
					pill.TextSize = 13
					if levelId == level then
						pill.BackgroundColor3 = COLOR.amber
						pill.TextColor3 = COLOR.ink
					end
					local captured = block
					local picked = levelId
					pill.MouseButton1Click:Connect(function()
						local mw = PlantModel.levelMW(picked)
						if mw == nil then
							return
						end
						for hour = captured.firstHour, captured.lastHour do
							schedule[hour] = mw
						end
						chosenLevels[captured.id] = picked
						redraw()
					end)
				end
			end
			local run = metalButton(gui.panelBody, "Run this plan")
			run.LayoutOrder = 20
			run.BackgroundColor3 = COLOR.amber
			run.TextColor3 = COLOR.ink
			run.MouseButton1Click:Connect(function()
				sendPlan()
				showSection("")
			end)
		else
			local order = 2
			for hour = 1, HOURS do
				local mw = schedule[hour] or 0
				local row = metalButton(gui.panelBody, string.format("%s    %d MW", Format.hourName(hour), mw))
				row.LayoutOrder = order
				row.Size = UDim2.new(1, 0, 0, 44)
				order = order + 1
				local captured = hour
				row.MouseButton1Click:Connect(function()
					local current = schedule[captured] or 0
					local nextMw = 0
					if current <= 0 then
						nextMw = Config.Plant.MinimumLoadMW
					elseif current < Config.Plant.BlockMediumMW then
						nextMw = Config.Plant.BlockMediumMW
					elseif current < Config.Plant.NameplateMW then
						nextMw = Config.Plant.NameplateMW
					end
					schedule[captured] = nextMw
					if setEvent then
						setEvent:FireServer({ kind = "hour", hour = captured, mw = nextMw })
					end
					redraw()
				end)
			end
		end
	end
	redraw()
end

local function openAlarms(snapshot: any)
	showSection("alarms")
	gui.panelTitle.Text = "Alarms"
	local alarms = if typeof(snapshot.alarms) == "table" then snapshot.alarms else {}
	local any = false
	local order = 1
	for _, alarm in alarms do
		if typeof(alarm) == "table" then
			local responses = if typeof(alarm.responses) == "table" then alarm.responses else {}
			if #responses > 0 then
				any = true
				local title =
					label(gui.panelBody, capitalize(tostring(alarm.text)), 15, COLOR.text, Enum.Font.GothamMedium)
				title.Size = UDim2.new(1, 0, 0, 48)
				title.TextWrapped = true
				title.LayoutOrder = order
				order = order + 1
				fillChoices(gui.panelBody, alarm, order)
				order = order + #responses
			end
		end
	end
	if not any then
		local empty = label(gui.panelBody, "No active alarms.", 16, COLOR.muted, Enum.Font.GothamMedium)
		empty.Size = UDim2.new(1, 0, 0, 32)
	end
end

local function openRadio(snapshot: any)
	local alarm = findAlarm(snapshot, "CloggedFuelGasFilter") or findAlarm(snapshot, "HeatWave")
	showSection("radio")
	gui.panelTitle.Text = "Radio the field operator"
	local report = "Field report: the unit is short. Choose a response. There is no fee."
	if alarm and alarm.id == "CloggedFuelGasFilter" then
		report =
			"Field report: fuel-gas filter differential is high. Swap it and sit offline for about an hour, or keep the derate."
	elseif alarm and alarm.id == "HeatWave" then
		report =
			"Field report: inlet air is hot. Fogging brings megawatts back and costs water and O&M. Riding it out keeps the derate."
	end
	local body = label(gui.panelBody, report, 16, COLOR.amber, Enum.Font.GothamMedium)
	body.Size = UDim2.new(1, 0, 0, 88)
	body.TextWrapped = true
	body.LayoutOrder = 1
	if alarm then
		fillChoices(gui.panelBody, alarm, 2)
	end
end

local function openSummary(snapshot: any)
	showSection("summary")
	gui.panelTitle.Text = "Market day summary"
	local lines = {}
	if snapshot.phase == "Summary" then
		table.insert(lines, "Grade  " .. tostring(snapshot.dayGrade or "—"))
		table.insert(lines, "Profit  " .. Format.money(snapshot.profit or 0))
		local best = snapshot.bestProfit
		if typeof(best) == "number" and best >= 0 then
			table.insert(lines, "Personal best  " .. Format.money(best))
		end
		table.insert(lines, "Perfect bid would have made  " .. Format.money(snapshot.dayPerfect or 0))
		table.insert(lines, tostring(snapshot.dayTip or ""))
		table.insert(
			lines,
			string.format("XP this day  %d    Rank  %s", snapshot.dayXp or 0, tostring(snapshot.rankName or ""))
		)
		if snapshot.rankedUp == true then
			table.insert(lines, "Rank up. " .. tostring(snapshot.rankName))
		end
		if snapshot.quietShift == true then
			table.insert(lines, "Quiet shift, no alarms")
		end
		if typeof(snapshot.teaseText) == "string" and snapshot.teaseText ~= "" then
			table.insert(lines, snapshot.teaseText)
		end
	else
		table.insert(lines, "The summary posts when the market day ends.")
	end
	local goals = if typeof(snapshot.goals) == "table" then snapshot.goals else {}
	for _, goal in goals do
		if typeof(goal) == "table" then
			local mark = if goal.done == true then "Done" else "Open"
			table.insert(lines, string.format("%s · %s", mark, tostring(goal.title)))
		end
	end
	table.insert(lines, "Achievements")
	local earned: { [string]: boolean } = {}
	local have = if typeof(snapshot.achievements) == "table" then snapshot.achievements else {}
	for _, id in have do
		if typeof(id) == "string" then
			earned[id] = true
		end
	end
	for _, item in Career.achievements() do
		local mark = if earned[item.id] then "Earned" else "Not yet"
		table.insert(lines, string.format("%s · %s", mark, item.name))
	end
	local order = 1
	for _, line in lines do
		local row = label(gui.panelBody, line, 15, COLOR.text, Enum.Font.GothamMedium)
		row.Size = UDim2.new(1, 0, 0, 28)
		row.TextWrapped = true
		row.LayoutOrder = order
		order = order + 1
	end
	if snapshot.phase == "Summary" then
		local nextDay = metalButton(gui.panelBody, "Start next market day")
		nextDay.LayoutOrder = 80
		nextDay.BackgroundColor3 = COLOR.amber
		nextDay.TextColor3 = COLOR.ink
		nextDay.MouseButton1Click:Connect(function()
			if advanceEvent then
				advanceEvent:FireServer()
			end
		end)
	end
end

local function openLeaderboard(snapshot: any)
	showSection("leaderboard")
	gui.panelTitle.Text = "Leaderboard"
	local boards = if typeof(snapshot.boards) == "table" then snapshot.boards else {}
	local function add(title: string, rows: any, order: number): number
		local head = label(gui.panelBody, title, 14, COLOR.amber, Enum.Font.GothamBold)
		head.Size = UDim2.new(1, 0, 0, 24)
		head.LayoutOrder = order
		order = order + 1
		local list = if typeof(rows) == "table" then rows else {}
		if #list == 0 then
			local empty = label(gui.panelBody, "No scores yet.", 15, COLOR.muted, Enum.Font.GothamMedium)
			empty.Size = UDim2.new(1, 0, 0, 24)
			empty.LayoutOrder = order
			return order + 1
		end
		for _, row in list do
			if typeof(row) == "table" then
				local rank = Career.rankFor(0)
				local text = string.format(
					"%s · %s    %s",
					tostring(row.name or "Player"),
					rank.name,
					Format.money(row.profit or 0)
				)
				if typeof(row.rankName) == "string" and row.rankName ~= "" then
					text = string.format("%s · %s    %s", row.name, row.rankName, Format.money(row.profit or 0))
				end
				local line = label(gui.panelBody, text, 15, COLOR.text, Enum.Font.GothamMedium)
				line.Size = UDim2.new(1, 0, 0, 24)
				line.LayoutOrder = order
				order = order + 1
			end
		end
		return order
	end
	local order = add("Today", boards.daily, 1)
	order = add("Best day", boards.best, order)
	add("Lifetime earnings", boards.lifetime, order)
end

local function openHelp()
	showSection("help")
	gui.panelTitle.Text = "How to play"
	local order = 1
	for _, page in Config.Tutorial do
		local title = label(gui.panelBody, page.Title, 16, COLOR.amber, Enum.Font.GothamBold)
		title.Size = UDim2.new(1, 0, 0, 24)
		title.LayoutOrder = order
		order = order + 1
		local body = label(gui.panelBody, page.Body, 15, COLOR.text, Enum.Font.GothamMedium)
		body.Size = UDim2.new(1, 0, 0, 36)
		body.TextWrapped = true
		body.LayoutOrder = order
		order = order + 1
	end
	local replay = metalButton(gui.panelBody, "Show the notes")
	replay.Size = UDim2.new(1, 0, 0, 48)
	replay.LayoutOrder = order
	replay.MouseButton1Click:Connect(function()
		coachDismissed = false
		coachStep = 1
		replayCoach = true
		gui.coach.Visible = true
		local page = Config.Tutorial[1]
		gui.coachText.Text = if page then page.Body else ""
		gui.coachCount.Text = string.format("1 / %d", #Config.Tutorial)
	end)
end

local function openSupporter(snapshot: any)
	showSection("supporter")
	gui.panelTitle.Text = "Supporter"
	local owned = snapshot.supporter == true
	local body = if owned
		then "Thank you. The badge and nameplate are cosmetic. They do not change MW, price, or profit."
		else "A supporter pass is a thank-you. It adds a badge and a nameplate only."
	local line = label(gui.panelBody, body, 16, COLOR.text, Enum.Font.GothamMedium)
	line.Size = UDim2.new(1, 0, 0, 72)
	line.TextWrapped = true
end

local function refreshChrome()
	local open = hud.panelOpen
	gui.face.Visible = open
	gui.reopen.Visible = not open
end

local function apply(raw: any)
	if typeof(raw) ~= "table" or typeof(raw.phase) ~= "string" then
		return
	end
	if typeof(raw.schedule) ~= "table" then
		return
	end
	local snapshot = raw
	lastSnapshot = snapshot
	for hour = 1, HOURS do
		local mw = snapshot.schedule[hour]
		if typeof(mw) == "number" then
			schedule[hour] = mw
		end
	end
	hud = HudPolicy.reduce(hud, { kind = "phase", phase = snapshot.phase })
	targetProfit = snapshot.profit or 0
	gui.rank.Text = tostring(snapshot.rankName or "Trainee Operator")
	gui.shift.Text = "Shift lead"
	local alarms = alarmCount(snapshot)
	gui.shift.Text = if alarms > 0 then "Shift lead: Check alarms" else "Shift lead"
	gui.dayClock.Text = Format.clock(snapshot.roundSecondsLeft or 0)
	local phaseLabel = "This hour"
	if snapshot.phase == "DayAhead" or snapshot.phase == "Boot" then
		phaseLabel = "Day ahead"
	elseif snapshot.phase == "Summary" then
		phaseLabel = "Summary"
	end
	gui.phaseClock.Text = Format.clock(snapshot.phaseSecondsLeft or 0)
	gui.phaseName.Text = phaseLabel
	local clearing = (snapshot.hourIndex or 0) >= 1 and snapshot.phase == "RealTime"
	local hour = if clearing then snapshot.hourIndex else 1
	gui.heValue.Text = string.format("%02d", hour)
	gui.loadValue.Text = if typeof(snapshot.loadPercent) == "number"
		then string.format("%d%%", math.floor(snapshot.loadPercent + 0.5))
		else "0%"
	gui.priceValue.Text = Format.price(snapshot.price or 0) .. "/MWh"
	gui.outputValue.Text = string.format("%d MW", math.floor((snapshot.outputMW or 0) + 0.5))
	gui.gt.Text = string.format("GT %.0f MW · ST %.0f MW", snapshot.gtMW or 0, snapshot.stMW or 0)
	local heat = snapshot.heatRate or 0
	gui.heat.Text = if heat > 0
		then string.format("Heat rate %s Btu/kWh", Format.grouped(heat))
		else "Heat rate — Btu/kWh"
	local title, detail, ink, fill = statusCopy(snapshot)
	gui.statusWord.Text = title
	gui.statusWord.TextColor3 = ink
	gui.statusDetail.Text = detail
	gui.statusDetail.TextColor3 = ink
	gui.statusBox.BackgroundColor3 = fill
	if title == "TRIPPED" and lastStatus ~= "TRIPPED" then
		shakeUntil = os.clock() + 0.45
	end
	lastStatus = title
	if clearing then
		gui.phaseStrip.Text = string.format(
			"Hour ending %02d of %d is clearing now. Profit this hour is price × actual MW, minus fuel.",
			hour,
			HOURS
		)
	else
		gui.phaseStrip.Text = "Day ahead. Hour ending 01 has not cleared. Output is 0 MW."
	end
	local count = alarmCount(snapshot)
	gui.alarmBadge.Text = if count > 0 then tostring(count) else ""
	gui.alarmBadge.Visible = count > 0
	local trip = findAlarm(snapshot, "UnitTrip")
	local showTrip = trip ~= nil and tripHidden ~= trip.id
	gui.trip.Visible = showTrip and hud.panelOpen
	if showTrip then
		gui.tripProfit.Text = Format.money(snapshot.profit or 0)
		gui.tripHe.Text = gui.heValue.Text
		gui.tripLoad.Text = gui.loadValue.Text
		gui.tripPrice.Text = Format.price(snapshot.price or 0) .. "/MWh"
		gui.tripOut.Text = "0 MW"
	end
	local showCoach = snapshot.tutorial == true or replayCoach
	if showCoach and not coachDismissed and coachStep == 0 then
		coachStep = 1
	end
	gui.coach.Visible = coachStep > 0 and showCoach and not coachDismissed
	if gui.coach.Visible then
		local page = Config.Tutorial[coachStep]
		gui.coachText.Text = if page then page.Body else ""
		gui.coachCount.Text = string.format("%d / %d", coachStep, #Config.Tutorial)
	end
	refreshChrome()
end

local function build(playerGui: PlayerGui)
	local existing = playerGui:FindFirstChild("SparkHmi")
	if existing then
		existing:Destroy()
	end
	local screen = Instance.new("ScreenGui")
	screen.Name = "SparkHmi"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = false
	screen.DisplayOrder = 6
	screen.Parent = playerGui

	local root = Instance.new("Frame")
	root.Name = "Root"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.Active = false
	root.Parent = screen

	local face = Instance.new("Frame")
	face.Name = "Faceplate"
	face.Active = false
	face.BackgroundColor3 = COLOR.bg
	face.Position = UDim2.fromOffset(8, 8)
	face.Size = UDim2.new(1, -16, 1, -132)
	face.Parent = root
	corner(face, 12)
	stroke(face, COLOR.line)
	gui.face = face

	local home = Instance.new("ScrollingFrame")
	home.Name = "Home"
	home.Active = true
	home.BackgroundTransparency = 1
	home.BorderSizePixel = 0
	home.Position = UDim2.fromOffset(12, 12)
	home.Size = UDim2.new(1, -24, 1, -24)
	home.ScrollBarThickness = 4
	home.AutomaticCanvasSize = Enum.AutomaticSize.Y
	home.CanvasSize = UDim2.new()
	home.Parent = face
	gui.home = home
	local homeLayout = Instance.new("UIListLayout")
	homeLayout.Padding = UDim.new(0, 10)
	homeLayout.SortOrder = Enum.SortOrder.LayoutOrder
	homeLayout.Parent = home

	local title = label(home, string.upper(Config.GameName), 22, COLOR.text, Enum.Font.GothamBold)
	title.Size = UDim2.new(1, 0, 0, 28)
	title.LayoutOrder = 1
	local sub = label(home, Config.GameSubtitle, 14, COLOR.muted, Enum.Font.GothamMedium)
	sub.Size = UDim2.new(1, 0, 0, 18)
	sub.LayoutOrder = 2

	local meta = Instance.new("Frame")
	meta.BackgroundTransparency = 1
	meta.Size = UDim2.new(1, 0, 0, 36)
	meta.LayoutOrder = 3
	meta.Parent = home
	gui.rank = label(meta, "Trainee Operator", 14, COLOR.amber, Enum.Font.GothamBold)
	gui.rank.Size = UDim2.fromScale(0.46, 1)
	gui.shift = label(meta, "Shift lead", 14, COLOR.text, Enum.Font.GothamMedium)
	gui.shift.Position = UDim2.fromScale(0.46, 0)
	gui.shift.Size = UDim2.fromScale(0.28, 1)
	gui.dayClock = label(meta, "15:00", 18, COLOR.amber, Enum.Font.GothamBold)
	gui.dayClock.Position = UDim2.fromScale(0.74, 0)
	gui.dayClock.Size = UDim2.fromScale(0.13, 1)
	gui.dayClock.TextXAlignment = Enum.TextXAlignment.Right
	gui.phaseClock = label(meta, "1:30", 18, COLOR.text, Enum.Font.GothamBold)
	gui.phaseClock.Position = UDim2.fromScale(0.88, 0)
	gui.phaseClock.Size = UDim2.fromScale(0.12, 1)
	gui.phaseClock.TextXAlignment = Enum.TextXAlignment.Right
	gui.phaseName = label(home, "Day ahead", 12, COLOR.muted, Enum.Font.GothamBold)
	gui.phaseName.Size = UDim2.new(1, 0, 0, 16)
	gui.phaseName.LayoutOrder = 4

	gui.phaseStrip = label(home, "", 14, COLOR.text, Enum.Font.GothamMedium)
	gui.phaseStrip.Size = UDim2.new(1, 0, 0, 36)
	gui.phaseStrip.TextWrapped = true
	gui.phaseStrip.LayoutOrder = 5

	local meter = Instance.new("Frame")
	meter.BackgroundColor3 = COLOR.panel
	meter.Size = UDim2.new(1, 0, 0, 168)
	meter.LayoutOrder = 6
	meter.Parent = home
	corner(meter, 10)
	label(meter, "Market-day profit", 12, COLOR.muted, Enum.Font.GothamBold).Size = UDim2.new(0.48, -8, 0, 18)
	local profit = label(meter, "$0", 40, COLOR.green, Enum.Font.GothamBold)
	profit.Position = UDim2.fromOffset(8, 28)
	profit.Size = UDim2.new(0.48, -12, 0, 52)
	gui.profit = profit

	local function cell(x: number, y: number, caption: string): TextLabel
		local cap = label(meter, caption, 11, COLOR.muted, Enum.Font.GothamBold)
		cap.Position = UDim2.new(x, 8, y, 8)
		cap.Size = UDim2.new(0.25, -12, 0, 16)
		local value = label(meter, "--", 22, COLOR.text, Enum.Font.GothamBold)
		value.Position = UDim2.new(x, 8, y, 26)
		value.Size = UDim2.new(0.25, -12, 0, 28)
		value.TextScaled = true
		value.TextWrapped = true
		local capLimit = Instance.new("UITextSizeConstraint")
		capLimit.MinTextSize = 10
		capLimit.MaxTextSize = 22
		capLimit.Parent = value
		return value
	end
	gui.heValue = cell(0.5, 0, "Hour ending")
	gui.loadValue = cell(0.75, 0, "Load")
	gui.priceValue = cell(0.5, 0.5, "Real-time price")
	gui.outputValue = cell(0.75, 0.5, "Output")
	gui.gt = label(meter, "", 12, COLOR.muted, Enum.Font.GothamMedium)
	gui.gt.Position = UDim2.new(0.5, 8, 1, -36)
	gui.gt.Size = UDim2.new(0.5, -12, 0, 16)
	gui.heat = label(meter, "", 12, COLOR.muted, Enum.Font.GothamMedium)
	gui.heat.Position = UDim2.new(0.5, 8, 1, -18)
	gui.heat.Size = UDim2.new(0.5, -12, 0, 16)

	local status = Instance.new("TextButton")
	status.AutoButtonColor = true
	status.BackgroundColor3 = COLOR.green
	status.Font = Enum.Font.GothamBold
	status.Text = ""
	status.Size = UDim2.new(1, 0, 0, 72)
	status.LayoutOrder = 7
	status.Parent = home
	corner(status, 10)
	gui.statusBox = status
	local statusCopyFrame = Instance.new("Frame")
	statusCopyFrame.Name = "StatusCopy"
	statusCopyFrame.BackgroundTransparency = 1
	statusCopyFrame.Size = UDim2.fromScale(1, 1)
	statusCopyFrame.Active = false
	statusCopyFrame.Parent = status
	local statusLayout = Instance.new("UIListLayout")
	statusLayout.FillDirection = Enum.FillDirection.Vertical
	statusLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	statusLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	statusLayout.Padding = UDim.new(0, 2)
	statusLayout.Parent = statusCopyFrame
	gui.statusWord = label(statusCopyFrame, "Standby", 28, COLOR.ink, Enum.Font.GothamBold)
	gui.statusWord.Size = UDim2.new(1, -16, 0, 32)
	gui.statusWord.TextXAlignment = Enum.TextXAlignment.Center
	gui.statusWord.TextYAlignment = Enum.TextYAlignment.Center
	gui.statusDetail = label(statusCopyFrame, "Awaiting dispatch · 0 MW", 14, COLOR.ink, Enum.Font.GothamMedium)
	gui.statusDetail.Size = UDim2.new(1, -16, 0, 20)
	gui.statusDetail.TextXAlignment = Enum.TextXAlignment.Center
	gui.statusDetail.TextYAlignment = Enum.TextYAlignment.Center
	status.MouseButton1Click:Connect(function()
		if lastSnapshot and lastSnapshot.statusKind == "derated" then
			openRadio(lastSnapshot)
		elseif lastSnapshot and (lastSnapshot.statusKind == "tripped" or lastSnapshot.statusKind == "restarting") then
			tripHidden = ""
			apply(lastSnapshot)
		end
	end)

	local yard = metalButton(home, "Walk the yard")
	yard.LayoutOrder = 8
	yard.Size = UDim2.new(1, 0, 0, 44)
	yard.MouseButton1Click:Connect(function()
		hud = HudPolicy.reduce(hud, { kind = "close" })
		refreshChrome()
	end)

	local grid = Instance.new("Frame")
	grid.BackgroundTransparency = 1
	grid.Size = UDim2.new(1, 0, 0, 300)
	grid.LayoutOrder = 9
	grid.Parent = home
	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellPadding = UDim2.fromOffset(8, 8)
	gridLayout.CellSize = UDim2.new(0.5, -4, 0, 92)
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = grid
	gridLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
		grid.Size = UDim2.new(1, 0, 0, gridLayout.AbsoluteContentSize.Y)
	end)

	local function sectionButton(text: string, order: number, handler: () -> ())
		local button = metalButton(grid, text)
		button.LayoutOrder = order
		button.Size = UDim2.fromScale(1, 1)
		button.MouseButton1Click:Connect(handler)
		return button
	end
	sectionButton("Bidding", 1, function()
		if lastSnapshot then
			openBidding()
		end
	end)
	local alarmsButton = sectionButton("Alarms", 2, function()
		if lastSnapshot then
			openAlarms(lastSnapshot)
		end
	end)
	gui.alarmBadge = label(alarmsButton, "", 14, COLOR.ink, Enum.Font.GothamBold)
	gui.alarmBadge.AnchorPoint = Vector2.new(1, 0)
	gui.alarmBadge.Position = UDim2.new(1, -8, 0, 6)
	gui.alarmBadge.Size = UDim2.fromOffset(28, 22)
	gui.alarmBadge.BackgroundColor3 = COLOR.red
	gui.alarmBadge.BackgroundTransparency = 0
	gui.alarmBadge.TextXAlignment = Enum.TextXAlignment.Center
	gui.alarmBadge.Visible = false
	corner(gui.alarmBadge, 8)
	sectionButton("Market day summary", 3, function()
		if lastSnapshot then
			openSummary(lastSnapshot)
		end
	end)
	sectionButton("Leaderboard", 4, function()
		if lastSnapshot then
			openLeaderboard(lastSnapshot)
		end
	end)
	sectionButton("How to play", 5, openHelp)
	sectionButton("Supporter", 6, function()
		if lastSnapshot then
			openSupporter(lastSnapshot)
		end
	end)

	local panel = Instance.new("Frame")
	panel.Name = "Section"
	panel.Visible = false
	panel.BackgroundTransparency = 1
	panel.Position = UDim2.fromOffset(12, 12)
	panel.Size = UDim2.new(1, -24, 1, -24)
	panel.Parent = face
	gui.panel = panel
	local back = metalButton(panel, "Home")
	back.Size = UDim2.fromOffset(120, 44)
	back.MouseButton1Click:Connect(function()
		showSection("")
	end)
	gui.panelTitle = label(panel, "", 20, COLOR.text, Enum.Font.GothamBold)
	gui.panelTitle.Position = UDim2.fromOffset(132, 8)
	gui.panelTitle.Size = UDim2.new(1, -140, 0, 28)
	local body = Instance.new("ScrollingFrame")
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.Position = UDim2.fromOffset(0, 56)
	body.Size = UDim2.new(1, 0, 1, -56)
	body.ScrollBarThickness = 4
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.CanvasSize = UDim2.new()
	body.Parent = panel
	gui.panelBody = body
	local bodyLayout = Instance.new("UIListLayout")
	bodyLayout.Padding = UDim.new(0, 8)
	bodyLayout.SortOrder = Enum.SortOrder.LayoutOrder
	bodyLayout.Parent = body

	local trip = Instance.new("Frame")
	trip.Name = "Trip"
	trip.Visible = false
	trip.BackgroundColor3 = COLOR.redDeep
	trip.Position = UDim2.fromOffset(12, 12)
	trip.Size = UDim2.new(1, -24, 1, -24)
	trip.Parent = face
	corner(trip, 10)
	stroke(trip, COLOR.red)
	gui.trip = trip
	local hide = metalButton(trip, "Hide")
	hide.Size = UDim2.fromOffset(88, 44)
	hide.Position = UDim2.new(1, -96, 0, 8)
	hide.MouseButton1Click:Connect(function()
		local alarm = if lastSnapshot then findAlarm(lastSnapshot, "UnitTrip") else nil
		if alarm then
			tripHidden = alarm.id
		end
		gui.trip.Visible = false
	end)
	label(trip, "Unit status", 12, COLOR.amber, Enum.Font.GothamBold).Position = UDim2.fromOffset(12, 8)
	local tripped = label(trip, "Tripped", 36, COLOR.text, Enum.Font.GothamBold)
	tripped.Position = UDim2.fromOffset(12, 28)
	tripped.Size = UDim2.new(1, -24, 0, 42)
	local explain = label(
		trip,
		"Hot restart is faster but riskier. Investigating takes longer and avoids a repeat trip.",
		15,
		COLOR.text,
		Enum.Font.GothamMedium
	)
	explain.Position = UDim2.fromOffset(12, 74)
	explain.Size = UDim2.new(1, -24, 0, 48)
	explain.TextWrapped = true
	gui.tripProfit = label(trip, "$0", 14, COLOR.green, Enum.Font.GothamBold)
	gui.tripProfit.Position = UDim2.fromOffset(12, 126)
	gui.tripHe = label(trip, "--", 14, COLOR.text, Enum.Font.GothamBold)
	gui.tripHe.Position = UDim2.new(0.22, 0, 0, 126)
	gui.tripLoad = label(trip, "--", 14, COLOR.text, Enum.Font.GothamBold)
	gui.tripLoad.Position = UDim2.new(0.4, 0, 0, 126)
	gui.tripPrice = label(trip, "$0.00/MWh", 14, COLOR.text, Enum.Font.GothamBold)
	gui.tripPrice.Position = UDim2.new(0.56, 0, 0, 126)
	gui.tripPrice.Size = UDim2.fromScale(0.24, 0)
	gui.tripOut = label(trip, "0 MW", 14, COLOR.red, Enum.Font.GothamBold)
	gui.tripOut.Position = UDim2.new(0.8, 0, 0, 126)
	local tripChoices = Instance.new("Frame")
	tripChoices.BackgroundTransparency = 1
	tripChoices.Position = UDim2.fromOffset(12, 160)
	tripChoices.Size = UDim2.new(1, -24, 1, -172)
	tripChoices.Parent = trip
	local tripLayout = Instance.new("UIListLayout")
	tripLayout.Padding = UDim.new(0, 8)
	tripLayout.Parent = tripChoices
	local function tripButton(text: string, detailText: string, responseId: string, risk: boolean)
		local wrap = Instance.new("Frame")
		wrap.BackgroundTransparency = 1
		wrap.Size = UDim2.new(1, 0, 0, 84)
		wrap.Parent = tripChoices
		local button = metalButton(wrap, text)
		button.Size = UDim2.new(0.62, -6, 0, 48)
		local flag = label(wrap, if risk then "High risk" else "", 16, COLOR.red, Enum.Font.GothamBold)
		flag.AnchorPoint = Vector2.new(1, 0)
		flag.Position = UDim2.new(1, 0, 0, 10)
		flag.Size = UDim2.new(0.36, 0, 0, 24)
		flag.TextXAlignment = Enum.TextXAlignment.Right
		local detailLabel = label(wrap, detailText, 13, COLOR.muted, Enum.Font.GothamMedium)
		detailLabel.Position = UDim2.fromOffset(0, 52)
		detailLabel.Size = UDim2.new(1, 0, 0, 28)
		detailLabel.TextWrapped = true
		button.MouseButton1Click:Connect(function()
			choose("UnitTrip", responseId)
			gui.trip.Visible = false
		end)
	end
	tripButton(
		"Hot restart",
		"Startup clock and startup fuel. Risks repeat trip if the cause wasn't resolved.",
		"HotRestart",
		false
	)
	tripButton("Investigate first", "Longer outage, then a clean start. No repeat trip.", "InvestigateFirst", false)
	tripButton("Bypass trip in DCS", "Protection trips exist for a reason.", "BypassTrip", true)

	local coach = Instance.new("Frame")
	coach.Visible = false
	coach.BackgroundColor3 = COLOR.panel
	coach.AnchorPoint = Vector2.new(0.5, 1)
	coach.Position = UDim2.new(0.5, 0, 1, -148)
	coach.Size = UDim2.new(1, -32, 0, 120)
	coach.Parent = root
	corner(coach, 10)
	stroke(coach, COLOR.amber)
	gui.coach = coach
	gui.coachText = label(coach, "", 16, COLOR.text, Enum.Font.GothamMedium)
	gui.coachText.Position = UDim2.fromOffset(12, 12)
	gui.coachText.Size = UDim2.new(1, -24, 0, 48)
	gui.coachText.TextWrapped = true
	gui.coachCount = label(coach, "", 12, COLOR.muted, Enum.Font.GothamBold)
	gui.coachCount.Position = UDim2.fromOffset(12, 64)
	gui.coachCount.Size = UDim2.fromOffset(80, 20)
	local nextCoach = metalButton(coach, "Next")
	nextCoach.Size = UDim2.fromOffset(100, 44)
	nextCoach.Position = UDim2.new(1, -112, 1, -52)
	nextCoach.BackgroundColor3 = COLOR.amber
	nextCoach.TextColor3 = COLOR.ink
	local skip = metalButton(coach, "Skip")
	skip.Size = UDim2.fromOffset(88, 44)
	skip.Position = UDim2.new(1, -208, 1, -52)
	local function finishCoach()
		coachDismissed = true
		coachStep = 0
		replayCoach = false
		gui.coach.Visible = false
		if dismissEvent then
			dismissEvent:FireServer()
		end
	end
	skip.MouseButton1Click:Connect(finishCoach)
	nextCoach.MouseButton1Click:Connect(function()
		if coachStep >= #Config.Tutorial then
			finishCoach()
		else
			coachStep = coachStep + 1
			if lastSnapshot then
				apply(lastSnapshot)
			end
		end
	end)

	local reopen = metalButton(root, "HMI")
	reopen.Visible = false
	reopen.Size = UDim2.fromOffset(72, 44)
	reopen.Position = UDim2.fromOffset(8, 8)
	reopen.MouseButton1Click:Connect(function()
		hud = HudPolicy.reduce(hud, { kind = "toggle" })
		refreshChrome()
	end)
	gui.reopen = reopen

	local debugRow = Instance.new("Frame")
	debugRow.Name = "Debug"
	debugRow.Visible = false
	debugRow.BackgroundTransparency = 1
	debugRow.AnchorPoint = Vector2.new(1, 0)
	debugRow.Position = UDim2.new(1, -8, 0, 8)
	debugRow.Size = UDim2.fromOffset(360, 44)
	debugRow.Parent = root
	gui.debugRow = debugRow
	local debugLayout = Instance.new("UIListLayout")
	debugLayout.FillDirection = Enum.FillDirection.Horizontal
	debugLayout.Padding = UDim.new(0, 6)
	debugLayout.Parent = debugRow
	local function force(text: string, id: string)
		local button = metalButton(debugRow, text)
		button.Size = UDim2.fromOffset(110, 44)
		button.MouseButton1Click:Connect(function()
			if debugEvent then
				debugEvent:FireServer({ scenarioId = id })
			end
		end)
	end
	force("Filter", "CloggedFuelGasFilter")
	force("Heat", "HeatWave")
	force("Trip", "UnitTrip")
end

function Hmi.start()
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	end)
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")
	build(playerGui :: PlayerGui)

	local folder = ReplicatedStorage:WaitForChild(Net.Folder, 20)
	if folder == nil or not folder:IsA("Folder") then
		return
	end
	local state = folder:WaitForChild(Net.State, 10)
	local setRemote = folder:WaitForChild(Net.SetSchedule, 10)
	local responseRemote = folder:WaitForChild(Net.ScenarioResponse, 10)
	local dismissRemote = folder:WaitForChild(Net.DismissTutorial, 10)
	local debugRemote = folder:WaitForChild(Net.DebugForce, 10)
	local advanceRemote = folder:WaitForChild(Net.Advance, 10)
	if state and state:IsA("RemoteEvent") then
		setEvent = setRemote :: RemoteEvent
		responseEvent = responseRemote :: RemoteEvent
		dismissEvent = dismissRemote :: RemoteEvent
		debugEvent = debugRemote :: RemoteEvent
		advanceEvent = advanceRemote :: RemoteEvent
		state.OnClientEvent:Connect(function(payload)
			local ok, err = pcall(apply, payload)
			if not ok and not updateWarned then
				updateWarned = true
				warn("[Spark Spread] HMI update failed: " .. tostring(err))
			end
			if typeof(payload) == "table" and gui.debugRow then
				gui.debugRow.Visible = payload.debug == true
			end
		end)
	end

	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed or input.KeyCode ~= Enum.KeyCode.H then
			return
		end
		hud = HudPolicy.reduce(hud, { kind = "toggle" })
		refreshChrome()
	end)

	local baseCamera: CFrame? = nil
	RunService.Heartbeat:Connect(function(dt: number)
		shownProfit = shownProfit + (targetProfit - shownProfit) * math.clamp(dt * 5, 0, 1)
		if gui.profit then
			gui.profit.Text = Format.money(shownProfit)
			gui.profit.TextColor3 = if shownProfit >= 0 then COLOR.green else COLOR.red
		end
		if lastSnapshot and lastSnapshot.priceSpiked == true and gui.priceValue then
			local pulse = 0.55 + 0.45 * math.abs(math.sin(os.clock() * 4))
			gui.priceValue.TextTransparency = 1 - pulse
		elseif gui.priceValue then
			gui.priceValue.TextTransparency = 0
		end
		if lastStatus == "TRIPPED" and gui.statusBox then
			local flash = 0.35 + 0.65 * math.abs(math.sin(os.clock() * 6))
			gui.statusBox.BackgroundTransparency = 1 - flash
		elseif gui.statusBox then
			gui.statusBox.BackgroundTransparency = 0
		end
		local camera = Workspace.CurrentCamera
		if camera then
			if os.clock() < shakeUntil then
				if baseCamera == nil then
					baseCamera = camera.CFrame
				end
				local mag = (shakeUntil - os.clock()) * 0.6
				camera.CFrame = baseCamera
					* CFrame.new((math.noise(os.clock() * 40)) * mag, math.noise(os.clock() * 30) * mag, 0)
			elseif baseCamera then
				camera.CFrame = baseCamera
				baseCamera = nil
			end
		end
	end)
end

return Hmi

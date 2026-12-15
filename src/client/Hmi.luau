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
local AutoPlanAnalytics = loadModule(Shared, "AutoPlanAnalytics")
local BidPlan = loadModule(Shared, "BidPlan")
local Career = loadModule(Shared, "Career")
local DayType = loadModule(Shared, "DayType")
local Decisions = loadModule(Shared, "Decisions")
local Config = loadModule(Shared, "Config")
local FaceLayout = loadModule(Shared, "FaceLayout")
local Format = loadModule(Shared, "Format")
local HudPolicy = loadModule(Shared, "HudPolicy")
local Net = loadModule(Shared, "Net")
local PlanEstimate = loadModule(Shared, "PlanEstimate")
local DayReport = loadModule(Shared, "DayReport")
local PlantModel = loadModule(Shared, "PlantModel")
local Progression = loadModule(Shared, "Progression")
local Settings = loadModule(Shared, "Settings")
local Strings = loadModule(Shared, "Strings")
local TutorialAnalytics = loadModule(Shared, "TutorialAnalytics")
local TutorialGate = loadModule(Shared, "TutorialGate")
local TutorialPractice = loadModule(Shared, "TutorialPractice")
local TutorialPointer = loadModule(Shared, "TutorialPointer")
local UiBudget = loadModule(Shared, "UiBudget")
local ViewMode = loadModule(Shared, "ViewMode")
local DesktopFace = loadModule(script.Parent, "DesktopFace")

local Hmi = {}

local COLOR = {
	bg = Color3.fromRGB(14, 16, 19),
	panel = Color3.fromRGB(21, 25, 30),
	card = Color3.fromRGB(28, 33, 39),
	raised = Color3.fromRGB(36, 42, 50),
	line = Color3.fromRGB(52, 59, 68),
	line2 = Color3.fromRGB(69, 77, 88),
	text = Color3.fromRGB(236, 240, 245),
	muted = Color3.fromRGB(152, 163, 176),
	dim = Color3.fromRGB(108, 118, 132),
	green = Color3.fromRGB(102, 208, 143),
	greenDeep = Color3.fromRGB(29, 107, 67),
	amber = Color3.fromRGB(232, 184, 46),
	amberDeep = Color3.fromRGB(122, 92, 11),
	ink = Color3.fromRGB(23, 20, 10),
	red = Color3.fromRGB(229, 72, 77),
	redDeep = Color3.fromRGB(92, 18, 24),
	gold = Color3.fromRGB(216, 189, 106),
	steel = Color3.fromRGB(43, 62, 90),
	white = Color3.fromRGB(255, 255, 255),
}

local HOURS = Config.Round.MarketHours
local chosenLevels: { [string]: string } = {}
local schedule: { number } = {}
local hud = HudPolicy.initial()
local tripHidden = ""
local walkOfferHidden = false
local coachStep = 0
local practiceOpen = false
local practiceDone = false
local practiceExplain = ""
local showPractice: () -> ()
local coachDismissed = false
local replayCoach = false
local reviewedBlocks: { [string]: boolean } = {}
local loggedAutoDay = 0
local flowDots: { Frame } = {}
local flowOffset = 0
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
local hintEvent: RemoteEvent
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

local SANS = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium, Enum.FontStyle.Normal)
local SANS_BOLD = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold, Enum.FontStyle.Normal)

local function label(parent: Instance, text: string, size: number, color: Color3, font: Enum.Font): TextLabel
	local item = Instance.new("TextLabel")
	item.BackgroundTransparency = 1
	item.FontFace = if font == Enum.Font.GothamBold then SANS_BOLD else SANS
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
	item.FontFace = SANS_BOLD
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

local TUTORIAL_STEPS = Strings.Coach.steps

local placePointer: () -> ()
local apply: (any) -> ()

local function reviewedCount(): number
	local count = 0
	for _, block in PlantModel.blocks() do
		if reviewedBlocks[block.id] then
			count = count + 1
		end
	end
	return count
end

local function refreshTutorial(snapshot: any?)
	local coach = gui.coach
	if coach == nil then
		return
	end
	local page = TUTORIAL_STEPS[coachStep]
	local showing = coachStep > 0
		and not coachDismissed
		and (replayCoach or (snapshot ~= nil and snapshot.tutorial == true))
	coach.Visible = showing
	if not showing or page == nil then
		if placePointer then
			placePointer()
		end
		return
	end
	gui.coachCount.Text = string.format(Strings.Coach.count, coachStep)
	gui.coachText.Text = page.title
	local window = "1:12"
	if snapshot ~= nil then
		window = Format.clock(snapshot.phaseSecondsLeft or 0)
	end
	local body = page.body
	if coachStep == 1 then
		body = string.format(page.body, window)
	end
	gui.coachBody.Text = body
	local waiting = page.wait
	gui.coachWait.Text = Strings.Coach.waiting .. waiting
	if coachStep == 6 and practiceExplain ~= "" then
		gui.coachBody.Text = practiceExplain
	end
	if gui.coachNext then
		gui.coachNext.Visible = coachStep == 4
	end
	local coachZ = if practiceOpen then 49 else 31
	gui.coachCount.ZIndex = coachZ
	gui.coachText.ZIndex = coachZ
	gui.coachBody.ZIndex = coachZ
	gui.coachWait.ZIndex = coachZ
	if gui.coachSkip then
		gui.coachSkip.ZIndex = coachZ
	end
	if gui.coachNext then
		gui.coachNext.ZIndex = coachZ
	end
	if gui.coachSkip then
		gui.coachSkip.Text = if coachStep == 6 then Strings.Coach.finish else Strings.Coach.skip
	end
	if placePointer then
		placePointer()
	end
end

local function reportAutoPlan(dayIndex: number, gap: number)
	if loggedAutoDay == dayIndex then
		return
	end
	local event = AutoPlanAnalytics.event(dayIndex, gap)
	if event == nil then
		return
	end
	loggedAutoDay = dayIndex
	pcall(function()
		local AnalyticsService = game:GetService("AnalyticsService")
		local key = "customField01"
		pcall(function()
			key = Enum.AnalyticsCustomFieldKeys.CustomField01.Name
		end)
		local fields: { [string]: string } = {}
		fields[key] = string.format("day %d", event.dayIndex)
		AnalyticsService:LogCustomEvent(Players.LocalPlayer, event.name, event.value, fields)
	end)
end

local function reportFunnel(action: string, step: number)
	local event = TutorialAnalytics.event(action, step)
	if event == nil then
		return
	end
	pcall(function()
		local AnalyticsService = game:GetService("AnalyticsService")
		local key = "customField01"
		pcall(function()
			key = Enum.AnalyticsCustomFieldKeys.CustomField01.Name
		end)
		local fields: { [string]: string } = {}
		fields[key] = event.action
		AnalyticsService:LogCustomEvent(Players.LocalPlayer, event.name, event.value, fields)
	end)
end

local function closePractice()
	practiceOpen = false
	if gui.critical and not (lastSnapshot and findAlarm(lastSnapshot, "UnitTrip")) then
		gui.critical.Visible = false
		if gui.dimmer then
			gui.dimmer.Visible = false
		end
	end
	if gui.decideLater then
		gui.decideLater.Visible = true
	end
end

local function resetPractice()
	practiceOpen = false
	practiceDone = false
	practiceExplain = ""
	closePractice()
end

local function finishTutorial()
	coachDismissed = true
	coachStep = 0
	replayCoach = false
	closePractice()
	refreshTutorial(lastSnapshot)
	if dismissEvent then
		dismissEvent:FireServer()
	end
end

local function tutorialNote(action: string)
	if coachStep <= 0 or coachDismissed then
		return
	end
	local previous = coachStep
	local nextStep = TutorialGate.advance(coachStep, action, reviewedCount())
	if nextStep == 0 then
		reportFunnel(if action == "skip" then "skip" else "finish", previous)
		finishTutorial()
		return
	end
	coachStep = nextStep
	if nextStep ~= previous then
		reportFunnel("step", nextStep)
	end
	if nextStep == 5 and not practiceDone then
		showPractice()
	end
	refreshTutorial(lastSnapshot)
end

local function chainVisible(object: Instance?): boolean
	local current = object
	while current do
		if current:IsA("GuiObject") and not current.Visible then
			return false
		end
		if current:IsA("ScreenGui") and not current.Enabled then
			return false
		end
		current = current.Parent
	end
	return object ~= nil
end

local function usableTarget(object: GuiObject?): GuiObject?
	if object == nil or not chainVisible(object) or object.AbsoluteSize.X < 2 or object.AbsoluteSize.Y < 2 then
		return nil
	end
	return object
end

local function targetForStep(): GuiObject?
	local name = TutorialGate.target(coachStep)
	local picked: GuiObject? = nil
	if name == "bidding" then
		picked = gui.bidButton
	elseif name == "looksGood" then
		picked = gui.looksGood or gui.bidButton
	elseif name == "runPlan" then
		picked = gui.runButton or gui.bidButton
	elseif name == "profit" then
		picked = gui.profitMeter
	elseif name == "practiceCard" then
		return usableTarget(gui.critical)
	elseif name == "summary" then
		picked = gui.summaryButton
	end
	return usableTarget(picked) or usableTarget(gui.profitMeter)
end

local function revealTarget(target: GuiObject)
	local home = gui.home
	if home == nil or not home:IsA("ScrollingFrame") then
		return
	end
	if not target:IsDescendantOf(home) then
		return
	end
	local relative = target.AbsolutePosition.Y - home.AbsolutePosition.Y + home.CanvasPosition.Y
	local view = home.AbsoluteSize.Y
	if relative < home.CanvasPosition.Y or relative > home.CanvasPosition.Y + view - 80 then
		home.CanvasPosition = Vector2.new(0, math.max(0, relative - 24))
	end
end

function placePointer()
	local showing = gui.coach ~= nil and gui.coach.Visible
	local panels = { gui.dimTop, gui.dimBottom, gui.dimLeft, gui.dimRight }
	if not showing or gui.root == nil then
		for _, panel in panels do
			if panel then
				panel.Visible = false
			end
		end
		if gui.ring then
			gui.ring.Visible = false
		end
		if gui.arrow then
			gui.arrow.Visible = false
		end
		return
	end
	local function shade(name: string): Frame
		local existing = gui[name]
		if existing then
			return existing
		end
		local frame = Instance.new("Frame")
		frame.Name = name
		frame.BackgroundColor3 = Color3.new(0, 0, 0)
		frame.BackgroundTransparency = 0.5
		frame.BorderSizePixel = 0
		frame.Active = true
		frame.ZIndex = 20
		frame.Parent = gui.root
		gui[name] = frame
		return frame
	end
	local top = shade("dimTop")
	local bottom = shade("dimBottom")
	local left = shade("dimLeft")
	local right = shade("dimRight")
	if gui.ring == nil then
		local ring = Instance.new("Frame")
		ring.Name = "PointerRing"
		ring.BackgroundTransparency = 1
		ring.Active = false
		ring.ZIndex = 25
		ring.Parent = gui.root
		local outline = Instance.new("UIStroke")
		outline.Name = "Pulse"
		outline.Color = COLOR.gold
		outline.Thickness = 3
		outline.Parent = ring
		gui.ring = ring
	end
	if gui.arrow == nil then
		local arrow = Instance.new("Frame")
		arrow.Name = "Pointer"
		arrow.BackgroundTransparency = 1
		arrow.Size = UDim2.fromOffset(18, 12)
		arrow.ZIndex = 32
		arrow.Parent = gui.coach
		local function chevron(rotation: number, x: number)
			local bar = Instance.new("Frame")
			bar.AnchorPoint = Vector2.new(0.5, 0.5)
			bar.BackgroundColor3 = COLOR.ink
			bar.BorderSizePixel = 0
			bar.Position = UDim2.fromOffset(x, 6)
			bar.Size = UDim2.fromOffset(12, 3)
			bar.Rotation = rotation
			bar.ZIndex = 33
			bar.Parent = arrow
		end
		chevron(40, 5)
		chevron(-40, 13)
		gui.arrow = arrow
	end
	local target = targetForStep()
	if target then
		revealTarget(target)
	end
	if target == nil or target.AbsoluteSize.X < 2 then
		top.Visible = false
		bottom.Visible = false
		left.Visible = false
		right.Visible = false
		gui.ring.Visible = false
		gui.arrow.Visible = false
		return
	end
	local origin = gui.root.AbsolutePosition
	local view = gui.root.AbsoluteSize
	local placed = TutorialPointer.place(
		view.X,
		view.Y,
		target.AbsolutePosition.X - origin.X,
		target.AbsolutePosition.Y - origin.Y,
		target.AbsoluteSize.X,
		target.AbsoluteSize.Y,
		math.min(440, math.max(220, view.X - 24)),
		148
	)
	local function box(frame: Frame, x: number, y: number, w: number, h: number)
		frame.Visible = w > 1 and h > 1
		frame.Position = UDim2.fromOffset(x, y)
		frame.Size = UDim2.fromOffset(math.max(0, w), math.max(0, h))
	end
	box(top, 0, 0, view.X, placed.holeY)
	box(bottom, 0, placed.holeY + placed.holeH, view.X, view.Y - (placed.holeY + placed.holeH))
	box(left, 0, placed.holeY, placed.holeX, placed.holeH)
	box(right, placed.holeX + placed.holeW, placed.holeY, view.X - (placed.holeX + placed.holeW), placed.holeH)
	gui.ring.Visible = true
	gui.ring.ZIndex = if practiceOpen then 50 else 25
	if gui.coach then
		gui.coach.ZIndex = if practiceOpen then 48 else 30
	end
	gui.ring.Position = UDim2.fromOffset(placed.holeX, placed.holeY)
	gui.ring.Size = UDim2.fromOffset(placed.holeW, placed.holeH)
	gui.coach.AnchorPoint = Vector2.new(0, 0)
	gui.coach.Position = UDim2.fromOffset(placed.bubbleX, placed.bubbleY)
	gui.coach.Size = UDim2.fromOffset(placed.bubbleW, placed.bubbleH)
	gui.arrow.Visible = true
	if placed.side == "above" then
		gui.arrow.AnchorPoint = Vector2.new(0.5, 0)
		gui.arrow.Position = UDim2.new(0.5, 0, 1, -2)
		gui.arrow.Rotation = 180
	elseif placed.side == "below" then
		gui.arrow.AnchorPoint = Vector2.new(0.5, 1)
		gui.arrow.Position = UDim2.new(0.5, 0, 0, 2)
		gui.arrow.Rotation = 0
	elseif placed.side == "left" then
		gui.arrow.AnchorPoint = Vector2.new(0, 0.5)
		gui.arrow.Position = UDim2.new(1, -2, 0.5, 0)
		gui.arrow.Rotation = -90
	else
		gui.arrow.AnchorPoint = Vector2.new(1, 0.5)
		gui.arrow.Position = UDim2.new(0, 2, 0.5, 0)
		gui.arrow.Rotation = 90
	end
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
	tutorialNote("runPlan")
end

local function choose(scenarioId: string, responseId: string)
	if practiceOpen then
		return
	end
	if responseEvent == nil then
		return
	end
	responseEvent:FireServer({ scenarioId = scenarioId, responseId = responseId })
	tripHidden = scenarioId
	tutorialNote("alarmChoice")
end

function showPractice()
	if practiceDone or practiceOpen or gui.critical == nil then
		return
	end
	practiceOpen = true
	local card = TutorialPractice.card()
	gui.critical.Visible = true
	gui.criticalTitle.Text = card.title
	gui.criticalReport.Text = card.subline
	gui.criticalClock.Text = "Training"
	if gui.dimmer then
		gui.dimmer.Visible = true
		gui.dimmer.ZIndex = 40
	end
	if gui.decideLater then
		gui.decideLater.Visible = false
	end
	for _, child in gui.criticalChoices:GetChildren() do
		if not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end
	if gui.criticalChoices:FindFirstChildOfClass("UIListLayout") == nil then
		local layout = Instance.new("UIListLayout")
		layout.Padding = UDim.new(0, 6)
		layout.Parent = gui.criticalChoices
	end
	for _, choice in card.choices do
		local row = Instance.new("TextButton")
		row.AutoButtonColor = false
		row.BackgroundColor3 = Color3.fromRGB(36, 24, 26)
		row.Size = UDim2.new(1, 0, 0, 64)
		row.FontFace = SANS_BOLD
		row.TextSize = 16
		row.TextColor3 = COLOR.white
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.Text = "  " .. choice.label
		row.ZIndex = 44
		row.Parent = gui.criticalChoices
		corner(row, 8)
		local picked = choice.id
		row.MouseButton1Click:Connect(function()
			if not practiceOpen then
				return
			end
			local result = TutorialPractice.resolve(picked)
			practiceExplain = result.explanation
			practiceOpen = false
			practiceDone = true
			gui.critical.Visible = false
			if gui.dimmer then
				gui.dimmer.Visible = false
			end
			if gui.decideLater then
				gui.decideLater.Visible = true
			end
			tutorialNote(result.action)
		end)
	end
end

local function statusCopy(snapshot: any): (string, string, Color3, Color3)
	local kind = if typeof(snapshot.statusKind) == "string" then snapshot.statusKind else "running"
	local mw = math.floor((snapshot.outputMW or 0) + 0.5)
	if kind == "tripped" then
		return Strings.Status.tripped, Strings.Status.trippedDetail, COLOR.white, COLOR.redDeep
	end
	if kind == "restarting" then
		local left = math.max(0, math.floor((snapshot.startupHoursRemaining or 0) + 0.5))
		return Strings.Status.restarting,
			string.format(Strings.Status.restartingDetail, left),
			COLOR.white,
			COLOR.redDeep
	end
	if kind == "derated" then
		local name = Strings.Status.filterAlarm
		if findAlarm(snapshot, "HeatWave") then
			name = Strings.Status.heatAlarm
		end
		return Strings.Status.derated, string.format(Strings.Status.deratedDetail, mw, name), COLOR.ink, COLOR.amber
	end
	if kind == "starting" then
		local left = if typeof(snapshot.startupHoursRemaining) == "number" then snapshot.startupHoursRemaining else 0
		local online = (snapshot.hourIndex or 1) + left + 1
		return Strings.Status.starting,
			string.format(Strings.Status.startingDetail, online),
			COLOR.white,
			Color3.fromRGB(36, 48, 72)
	end
	if kind == "off" then
		return Strings.Status.off, Strings.Status.offDetail, COLOR.white, Color3.fromRGB(32, 36, 42)
	end
	if kind == "standby" then
		return Strings.Status.standby, Strings.Status.standbyDetail, COLOR.white, COLOR.steel
	end
	return Strings.Status.running, string.format(Strings.Status.runningDetail, mw), COLOR.white, COLOR.greenDeep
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

local function wideNow(): boolean
	local camera = Workspace.CurrentCamera
	return camera ~= nil and FaceLayout.usesDesktop(camera.ViewportSize.X)
end

local function showSection(name: string)
	local wide = wideNow()
	gui.home.Visible = name == "" and not wide
	if gui.desk then
		gui.desk.left.Visible = name == ""
		gui.desk.right.Visible = name == ""
	end
	gui.panel.Visible = name ~= ""
	gui.panelTitle.Text = ""
	for _, child in gui.panelBody:GetChildren() do
		if not child:IsA("UIListLayout") and not child:IsA("UIPadding") then
			child:Destroy()
		end
	end
end

local function dayForEstimate(): DayType.Kind
	local id = if lastSnapshot ~= nil and typeof(lastSnapshot.dayId) == "string" then lastSnapshot.dayId else "ordinary"
	return DayType.get(id)
end

local function paintEstimate()
	if gui.estimate == nil or lastSnapshot == nil then
		return
	end
	local prices = if typeof(lastSnapshot.forecast) == "table" then lastSnapshot.forecast else {}
	local day = dayForEstimate()
	local quote = PlanEstimate.quote(schedule, prices, day.fuelMultiplier)
	gui.estimate.Text = string.format(
		"Energy %s MWh    Revenue %s    Fuel %s    Margin %s",
		Format.grouped(quote.energyMwh),
		Format.money(quote.revenue),
		Format.money(quote.fuel),
		Format.money(quote.margin)
	)
	if gui.lossWarning ~= nil then
		local warning = BidPlan.lossWarning(quote.margin)
		gui.lossWarning.Text = warning or ""
		gui.lossWarning.Visible = warning ~= nil
	end
	if gui.useSuggested ~= nil then
		gui.useSuggested.Visible = BidPlan.lossWarning(quote.margin) ~= nil
	end
end

local function applySuggested()
	if lastSnapshot == nil then
		return
	end
	local prices = if typeof(lastSnapshot.forecast) == "table" then lastSnapshot.forecast else {}
	local levels = PlantModel.recommendBlocks(prices, BidPlan.contextFor(dayForEstimate()))
	for _, block in PlantModel.blocks() do
		local mw = PlantModel.levelMW(levels[block.id] or "Off") or 0
		for hour = block.firstHour, block.lastHour do
			schedule[hour] = mw
		end
		chosenLevels[block.id] = levels[block.id]
	end
	sendPlan()
	showSection("")
end

local function openBidding()
	tutorialNote("openBidding")
	showSection("bidding")
	gui.panelTitle.Text = "Bidding"
	local advanced = false
	local function redraw()
		for _, child in gui.panelBody:GetChildren() do
			if child:IsA("Frame") or child:IsA("TextButton") or child:IsA("TextLabel") then
				child:Destroy()
			end
		end
		local word = if lastSnapshot ~= nil
				and typeof(lastSnapshot.dayWord) == "string"
				and lastSnapshot.dayWord ~= ""
			then lastSnapshot.dayWord
			else Strings.Day.ordinaryWord
		local subline = if lastSnapshot ~= nil
				and typeof(lastSnapshot.daySubline) == "string"
				and lastSnapshot.daySubline ~= ""
			then lastSnapshot.daySubline
			else Strings.Day.ordinarySub
		local callout = label(gui.panelBody, word .. ". " .. subline, 15, COLOR.text, Enum.Font.GothamMedium)
		callout.Size = UDim2.new(1, 0, 0, 48)
		callout.TextWrapped = true
		callout.LayoutOrder = 0
		local tab = metalButton(gui.panelBody, if advanced then Strings.Button.plan else Strings.Button.advanced)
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
						reviewedBlocks[captured.id] = true
						tutorialNote("review")
						redraw()
					end)
				end
			end
			local estimate = label(gui.panelBody, "", 14, COLOR.gold, Enum.Font.GothamBold)
			estimate.Name = "Estimate"
			estimate.Size = UDim2.new(1, 0, 0, 36)
			estimate.TextWrapped = true
			estimate.LayoutOrder = 19
			gui.estimate = estimate
			local warning = label(gui.panelBody, "", 14, COLOR.amber, Enum.Font.GothamMedium)
			warning.Name = "LossWarning"
			warning.Size = UDim2.new(1, 0, 0, 44)
			warning.TextWrapped = true
			warning.LayoutOrder = 20
			warning.Visible = false
			gui.lossWarning = warning
			local useSuggested = metalButton(gui.panelBody, Strings.Button.useSuggested)
			useSuggested.Name = "UseSuggested"
			useSuggested.LayoutOrder = 21
			useSuggested.Size = UDim2.new(1, 0, 0, 44)
			useSuggested.Visible = false
			useSuggested.MouseButton1Click:Connect(applySuggested)
			gui.useSuggested = useSuggested
			paintEstimate()
			local coaching = coachStep > 0 and not coachDismissed and (coachStep == 1 or coachStep == 2)
			if not coaching then
				gui.looksGood = nil
			end
			if coaching then
				local good = metalButton(gui.panelBody, Strings.Button.looksGood)
				good.Name = "LooksGood"
				good.LayoutOrder = 22
				good.Size = UDim2.new(1, 0, 0, 44)
				good.BackgroundColor3 = COLOR.amber
				good.TextColor3 = COLOR.ink
				gui.looksGood = good
				good.MouseButton1Click:Connect(function()
					tutorialNote("looksGood")
				end)
			end
			local run = metalButton(gui.panelBody, Strings.Button.runPlan)
			gui.runButton = run
			gui.bidAnchor = gui.panelBody
			run.LayoutOrder = if coaching then 23 else 22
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
	refreshTutorial(lastSnapshot)
end

local function choiceMeta(choice: string, badge: string): (string, string, string)
	local hours = 0
	local risk = "Low"
	if choice == "HotRestart" then
		hours = Config.Plant.StartupHours
		risk = "Med"
	elseif choice == "InvestigateFirst" then
		hours = Config.Decisions.InvestigateHours
		risk = "Low"
	elseif choice == "SwapFilterNow" or choice == "SecureOffline" then
		hours = 1
		risk = "Low"
	elseif choice == "RunDerated" or choice == "HoldDerate" or choice == "RideItOut" then
		risk = "Med"
	elseif choice == "BypassTrip" or choice == "RideAlarm" then
		risk = "High"
	end
	if badge == "HIGH RISK" then
		risk = "High"
	end
	local time = if hours <= 0 then "Online now" else string.format("Online in %d h", hours)
	return time, risk, choice
end

local function openAlarms(snapshot: any)
	showSection("alarms")
	gui.panelTitle.Text = "Alarms"
	local alarms = if typeof(snapshot.alarms) == "table" then snapshot.alarms else {}
	local ordered = {}
	local rest = {}
	for _, alarm in alarms do
		if typeof(alarm) == "table" and typeof(alarm.responses) == "table" and #alarm.responses > 0 then
			if alarm.id == "UnitTrip" then
				table.insert(ordered, alarm)
			else
				table.insert(rest, alarm)
			end
		end
	end
	for _, alarm in rest do
		table.insert(ordered, alarm)
	end
	if #ordered == 0 then
		local empty = label(gui.panelBody, "No active alarms.", 16, COLOR.muted, Enum.Font.GothamMedium)
		empty.Size = UDim2.new(1, 0, 0, 32)
		return
	end
	local tripped = snapshot.statusKind == "tripped" or snapshot.tripped == true
	local hour = if typeof(snapshot.hourIndex) == "number" then snapshot.hourIndex else 1
	local offer = if typeof(snapshot.schedule) == "table" then snapshot.schedule[hour] or 0 else 0
	local hoursLeft = math.max(1, 24 - hour + 1)
	local order = 1
	for _, alarm in ordered do
		local blocked = tripped and alarm.id == "HeatWave"
		local card = Instance.new("Frame")
		card.BackgroundColor3 = if alarm.id == "UnitTrip"
			then Color3.fromRGB(42, 21, 23)
			else Color3.fromRGB(28, 33, 39)
		card.Size = UDim2.new(1, 0, 0, 48 + #alarm.responses * 72)
		card.LayoutOrder = order
		card.Parent = gui.panelBody
		corner(card, 10)
		local chip = label(
			card,
			if alarm.id == "UnitTrip" then "CRITICAL" else "ADVISORY",
			12,
			COLOR.white,
			Enum.Font.GothamBold
		)
		chip.BackgroundColor3 = if alarm.id == "UnitTrip" then COLOR.red else COLOR.amber
		chip.BackgroundTransparency = 0
		chip.TextColor3 = if alarm.id == "UnitTrip" then COLOR.white else COLOR.ink
		chip.Position = UDim2.fromOffset(12, 10)
		chip.Size = UDim2.fromOffset(88, 18)
		chip.TextXAlignment = Enum.TextXAlignment.Center
		local name = if typeof(alarm.name) == "string" and alarm.name ~= "" then string.upper(alarm.name) else "ALARM"
		local heading = label(card, "ALARM  ·  " .. name, 16, COLOR.text, Enum.Font.GothamBold)
		heading.Position = UDim2.fromOffset(108, 8)
		heading.Size = UDim2.new(1, -120, 0, 22)
		local report = "Answer this alarm. There is no fee."
		if alarm.id == "HeatWave" then
			report = "Inlet air is hot and the real-time price is up."
		elseif alarm.id == "UnitTrip" then
			report = "Output is 0 MW. Restart it, check the cause, or bypass the trip."
		elseif alarm.id == "CloggedFuelGasFilter" then
			report = "Fuel-gas filter differential is high."
		end
		if blocked then
			report = "Not available while the unit is offline."
		end
		local body = label(card, report, 14, COLOR.muted, Enum.Font.GothamMedium)
		body.Position = UDim2.fromOffset(12, 32)
		body.Size = UDim2.new(1, -24, 0, 18)
		local y = 56
		for _, response in alarm.responses do
			if typeof(response) == "table" then
				local button = Instance.new("TextButton")
				button.AutoButtonColor = not blocked
				button.Active = not blocked
				button.BackgroundColor3 = if blocked then Color3.fromRGB(42, 46, 52) else Color3.fromRGB(36, 42, 50)
				button.FontFace = SANS_BOLD
				button.TextSize = 15
				button.TextColor3 = if blocked then COLOR.muted else COLOR.text
				button.TextXAlignment = Enum.TextXAlignment.Left
				button.Text = "  " .. tostring(response.label or "")
				button.Position = UDim2.fromOffset(12, y)
				button.Size = UDim2.new(1, -24, 0, 28)
				button.Parent = card
				corner(button, 8)
				local timeText, risk = choiceMeta(tostring(response.id or ""), tostring(response.badge or ""))
				local impact = if typeof(response.impact) == "number" then response.impact else 0
				local moneyLine = Format.impact(impact)
				if response.id == "BypassTrip" then
					local noted = if typeof(response.note) == "string" and response.note ~= ""
						then response.note
						else ""
					moneyLine = if noted ~= ""
						then noted
						else string.format(
							"If it fails: about %s, out for the day",
							Format.impact(Decisions.bypassFailureCost(snapshot.price or 0, offer, hoursLeft))
						)
				end
				local meta = label(
					card,
					if blocked
						then "Not available while the unit is offline."
						else moneyLine .. "  ·  " .. timeText .. "  ·  " .. risk,
					12,
					COLOR.muted,
					Enum.Font.GothamMedium
				)
				meta.Position = UDim2.fromOffset(12, y + 30)
				meta.Size = UDim2.new(1, -24, 0, 32)
				meta.TextWrapped = true
				if not blocked and typeof(response.id) == "string" then
					local scenarioId = alarm.id
					local responseId = response.id
					button.MouseButton1Click:Connect(function()
						choose(scenarioId, responseId)
						showSection("")
					end)
				end
				y = y + 72
			end
		end
		order = order + 1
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

local function appendRankList(order: number): number
	local head = label(gui.panelBody, Strings.Rank.heading, 16, COLOR.amber, Enum.Font.GothamBold)
	head.Size = UDim2.new(1, 0, 0, 24)
	head.LayoutOrder = order
	order = order + 1
	for _, rank in Career.ranks() do
		local line = label(
			gui.panelBody,
			string.format("%s · %s XP", rank.name, Format.grouped(rank.xp)),
			15,
			COLOR.text,
			Enum.Font.GothamMedium
		)
		line.Size = UDim2.new(1, 0, 0, 24)
		line.LayoutOrder = order
		order = order + 1
		if rank.id == "supervisor" then
			local locked = label(
				gui.panelBody,
				Strings.Rank.lockedWord .. "  " .. Strings.Rank.analyst,
				14,
				COLOR.muted,
				Enum.Font.GothamMedium
			)
			locked.Size = UDim2.new(1, 0, 0, 36)
			locked.TextWrapped = true
			locked.LayoutOrder = order
			order = order + 1
		end
	end
	return order
end

local function openSummary(snapshot: any)
	showSection("summary")
	gui.panelTitle.Text = Strings.Button.summary
	local lines = {}
	local review = nil
	if snapshot.phase == "Summary" then
		review = DayReport.review(
			tostring(snapshot.dayGrade or ""),
			if typeof(snapshot.actual) == "table" then snapshot.actual else {},
			if typeof(snapshot.outputByHour) == "table" then snapshot.outputByHour else {},
			if typeof(snapshot.profitByHour) == "table" then snapshot.profitByHour else {}
		)
		table.insert(lines, review.gradeLine)
		table.insert(lines, Strings.Summary.profit .. Format.money(snapshot.profit or 0))
		local dayNote = DayReport.dayNote(tostring(snapshot.dayId or ""), tonumber(snapshot.profit) or 0)
		if dayNote ~= "" then
			table.insert(lines, dayNote)
		end
		local best = snapshot.bestProfit
		if typeof(best) == "number" and best >= 0 then
			table.insert(lines, Strings.Summary.best .. Format.money(best))
		end
		table.insert(lines, Strings.Summary.perfect .. Format.money(snapshot.dayPerfect or 0))
		table.insert(lines, review.bestCall)
		table.insert(lines, review.tryTomorrow)
		table.insert(lines, tostring(snapshot.dayTip or ""))
		table.insert(lines, string.format(Strings.Summary.xp, snapshot.dayXp or 0, tostring(snapshot.rankName or "")))
		if snapshot.rankedUp == true then
			table.insert(lines, Strings.Summary.rankUp .. tostring(snapshot.rankName))
		end
		if snapshot.quietShift == true then
			table.insert(lines, Strings.Summary.quiet)
		end
		if typeof(snapshot.teaseText) == "string" and snapshot.teaseText ~= "" then
			table.insert(lines, snapshot.teaseText)
		end
	else
		table.insert(lines, Strings.Summary.notYet)
	end
	local goals = if typeof(snapshot.goals) == "table" then snapshot.goals else {}
	for _, goal in goals do
		if typeof(goal) == "table" then
			local mark = if typeof(goal.mark) == "string"
				then goal.mark
				else (if goal.done == true then Strings.Aim.done else Strings.Summary.goalsOpen)
			table.insert(lines, string.format("%s · %s", mark, tostring(goal.title)))
		end
	end
	table.insert(lines, Strings.Summary.achievements)
	local earned: { [string]: boolean } = {}
	local have = if typeof(snapshot.achievements) == "table" then snapshot.achievements else {}
	for _, id in have do
		if typeof(id) == "string" then
			earned[id] = true
		end
	end
	for _, item in Career.achievements() do
		local mark = if earned[item.id] then Strings.Summary.earned else Strings.Summary.open
		table.insert(lines, string.format("%s · %s", mark, item.name))
	end
	local order = 1
	if review then
		local function bars(captionText: string, values: { number }, color: Color3)
			local card = Instance.new("Frame")
			card.BackgroundTransparency = 1
			card.Size = UDim2.new(1, 0, 0, 52)
			card.LayoutOrder = order
			card.Parent = gui.panelBody
			order = order + 1
			local caption = label(card, captionText, 13, COLOR.muted, Enum.Font.GothamBold)
			caption.Size = UDim2.new(1, 0, 0, 14)
			local plot = Instance.new("Frame")
			plot.BackgroundTransparency = 1
			plot.Position = UDim2.fromOffset(0, 16)
			plot.Size = UDim2.new(1, 0, 1, -16)
			plot.Parent = card
			local peak = 1
			for hour = 1, 24 do
				local value = math.abs(values[hour] or 0)
				if value > peak then
					peak = value
				end
			end
			for hour = 1, 24 do
				local value = values[hour] or 0
				local amount = math.clamp(math.abs(value) / peak, 0, 1)
				local bar = Instance.new("Frame")
				bar.BorderSizePixel = 0
				bar.AnchorPoint = Vector2.new(0, 1)
				bar.Position = UDim2.fromScale((hour - 1) / 24, 1)
				bar.Size = UDim2.fromScale(0.03, math.max(amount, 0.04))
				bar.BackgroundColor3 = if value < 0 then COLOR.red else color
				bar.Parent = plot
			end
		end
		bars(Strings.Report.price, review.price, COLOR.amber)
		bars(Strings.Report.output, review.output, COLOR.green)
		bars(Strings.Report.profit, review.profit, COLOR.gold)
	end
	for _, line in lines do
		local row = label(gui.panelBody, line, 15, COLOR.text, Enum.Font.GothamMedium)
		row.Size = UDim2.new(1, 0, 0, 28)
		row.TextWrapped = true
		row.LayoutOrder = order
		order = order + 1
	end
	order = appendRankList(order)
	if snapshot.phase == "Summary" then
		local nextDay = metalButton(gui.panelBody, Strings.Button.nextDay)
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
	gui.panelTitle.Text = Strings.Button.howToPlay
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
	for _, line in Config.PlayerGuide do
		local extra = label(gui.panelBody, line, 15, COLOR.text, Enum.Font.GothamMedium)
		extra.Size = UDim2.new(1, 0, 0, 48)
		extra.TextWrapped = true
		extra.LayoutOrder = order
		order = order + 1
	end
	order = appendRankList(order)
	local replay = metalButton(gui.panelBody, Strings.Button.replayWalk)
	replay.Size = UDim2.new(1, 0, 0, 48)
	replay.LayoutOrder = order
	replay.MouseButton1Click:Connect(function()
		coachDismissed = false
		coachStep = 1
		replayCoach = true
		reviewedBlocks = {}
		resetPractice()
		reportFunnel("step", 1)
		refreshTutorial(lastSnapshot)
	end)
end

local function openSupporter(snapshot: any)
	showSection("supporter")
	gui.panelTitle.Text = Strings.Button.supporter
	local owned = snapshot.supporter == true
	local body = if owned then Strings.Supporter.owned else Strings.Supporter.offer
	local line = label(gui.panelBody, body, 16, COLOR.text, Enum.Font.GothamMedium)
	line.Size = UDim2.new(1, 0, 0, 72)
	line.TextWrapped = true
	line.LayoutOrder = 1
	local noteText = Strings.Supporter.notForSale
	if Config.canPromptSupporter() then
		noteText = Strings.Supporter.testOnly
	end
	local note = label(gui.panelBody, noteText, 14, COLOR.muted, Enum.Font.GothamMedium)
	note.Size = UDim2.new(1, 0, 0, 64)
	note.TextWrapped = true
	note.LayoutOrder = 2
	if Config.canPromptSupporter() then
		local buy = metalButton(gui.panelBody, if owned then Strings.Button.thanks else Strings.Button.getBadge)
		buy.Size = UDim2.new(1, 0, 0, 48)
		buy.LayoutOrder = 3
		buy.MouseButton1Click:Connect(function()
			pcall(function()
				game:GetService("MarketplaceService")
					:PromptGamePassPurchase(Players.LocalPlayer, Config.gamePassId("Supporter"))
			end)
		end)
	end
end

local function openSettings()
	showSection("settings")
	gui.panelTitle.Text = Strings.Button.settings
	local function toggle(caption: string, on: boolean, order: number, handler: () -> ())
		local button = metalButton(gui.panelBody, caption .. (if on then Strings.Button.on else Strings.Button.off))
		button.Size = UDim2.new(1, 0, 0, 48)
		button.LayoutOrder = order
		button.MouseButton1Click:Connect(handler)
	end
	toggle(Strings.Button.reducedMotion, Settings.reducedMotion, 1, function()
		Settings.reducedMotion = not Settings.reducedMotion
		openSettings()
	end)
	toggle(Strings.Button.colorblind, Settings.colorblind, 2, function()
		Settings.colorblind = not Settings.colorblind
		if lastSnapshot then
			apply(lastSnapshot)
		end
		openSettings()
	end)
	local hint = label(gui.panelBody, Strings.Settings.hint, 14, COLOR.muted, Enum.Font.GothamMedium)
	hint.Size = UDim2.new(1, 0, 0, 72)
	hint.TextWrapped = true
	hint.LayoutOrder = 3
end

local function refreshChrome()
	local open = hud.panelOpen
	local camera = Workspace.CurrentCamera
	local wide = camera ~= nil and FaceLayout.usesDesktop(camera.ViewportSize.X)
	if wide and gui.desk then
		gui.face.Visible = true
		gui.face.BackgroundTransparency = 1
		if gui.faceStroke then
			gui.faceStroke.Transparency = 1
		end
		gui.face.Position = UDim2.fromScale(0, 0)
		gui.face.Size = UDim2.fromScale(1, 1)
		gui.home.Visible = false
		gui.desk.root.Visible = open
		gui.desk.scale.Scale = FaceLayout.scale(camera.ViewportSize.X, camera.ViewportSize.Y)
		gui.desk.strip.Visible = not open
		gui.reopen.Visible = false
		gui.bidButton = gui.desk.bid
		gui.panel.Parent = gui.desk.root
		gui.panel.Position = UDim2.fromOffset(16, 16)
		gui.panel.Size = UDim2.new(1, -32, 1, -32)
	else
		gui.face.Visible = open
		gui.face.BackgroundTransparency = 0
		if gui.faceStroke then
			gui.faceStroke.Transparency = 0
		end
		gui.face.Position = UDim2.fromOffset(8, 8)
		gui.face.Size = UDim2.new(1, -16, 1, -132)
		if gui.panel.Visible ~= true then
			gui.home.Visible = true
		end
		gui.panel.Parent = gui.face
		gui.panel.Position = UDim2.fromOffset(12, 12)
		gui.panel.Size = UDim2.new(1, -24, 1, -24)
		if gui.desk then
			gui.desk.root.Visible = false
			gui.desk.strip.Visible = false
		end
		gui.reopen.Visible = not open
	end
end

local function paintCritical(snapshot: any, trip: any)
	gui.criticalTitle.Text = "UNIT TRIP · GT"
	gui.criticalReport.Text = "Output is 0 MW. Restart it, check the cause, or bypass the trip."
	local left = if typeof(snapshot.phaseSecondsLeft) == "number" then snapshot.phaseSecondsLeft else 0
	gui.criticalClock.Text = string.format("Hour %d clearing · %s left", snapshot.hourIndex or 0, Format.clock(left))
	for _, child in gui.criticalChoices:GetChildren() do
		if not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end
	if gui.criticalChoices:FindFirstChildOfClass("UIListLayout") == nil then
		local layout = Instance.new("UIListLayout")
		layout.Padding = UDim.new(0, 6)
		layout.Parent = gui.criticalChoices
	end
	local responses = if typeof(trip.responses) == "table" then trip.responses else {}
	local hour = if typeof(snapshot.hourIndex) == "number" then snapshot.hourIndex else 1
	local offer = if typeof(snapshot.schedule) == "table" then snapshot.schedule[hour] or 0 else 0
	local hoursLeft = math.max(1, 24 - hour + 1)
	for _, response in responses do
		if typeof(response) == "table" and typeof(response.id) == "string" then
			local row = Instance.new("Frame")
			row.BackgroundColor3 = Color3.fromRGB(36, 24, 26)
			row.Size = UDim2.new(1, 0, 0, 64)
			row.Parent = gui.criticalChoices
			corner(row, 8)
			local button = Instance.new("TextButton")
			button.BackgroundTransparency = 1
			button.FontFace = SANS
			button.Size = UDim2.fromScale(1, 1)
			button.Text = ""
			button.ZIndex = 44
			button.Parent = row
			local title = label(row, tostring(response.label or response.id), 16, COLOR.white, Enum.Font.GothamBold)
			title.Position = UDim2.fromOffset(12, 6)
			title.Size = UDim2.new(0.55, 0, 0, 20)
			title.ZIndex = 44
			local timeText, risk = choiceMeta(tostring(response.id or ""), tostring(response.badge or ""))
			local impact = if typeof(response.impact) == "number" then response.impact else 0
			local moneyLine = Format.impact(impact)
			if response.id == "BypassTrip" then
				local noted = if typeof(response.note) == "string" and response.note ~= "" then response.note else ""
				moneyLine = if noted ~= ""
					then noted
					else string.format(
						"If it fails: about %s, out for the day",
						Format.impact(Decisions.bypassFailureCost(snapshot.price or 0, offer, hoursLeft))
					)
			end
			local meta = label(
				row,
				moneyLine .. "  ·  " .. timeText .. "  ·  " .. risk,
				13,
				COLOR.gold,
				Enum.Font.GothamMedium
			)
			meta.Position = UDim2.fromOffset(12, 28)
			meta.Size = UDim2.new(1, -24, 0, 16)
			meta.ZIndex = 44
			local detail = label(row, tostring(response.detail or ""), 12, COLOR.muted, Enum.Font.GothamMedium)
			detail.Position = UDim2.fromOffset(12, 44)
			detail.Size = UDim2.new(1, -24, 0, 16)
			detail.ZIndex = 44
			local responseId = response.id
			button.MouseButton1Click:Connect(function()
				choose("UnitTrip", responseId)
				gui.critical.Visible = false
				if gui.dimmer then
					gui.dimmer.Visible = false
				end
			end)
		end
	end
end

function apply(raw: any)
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
	if gui.profit then
		gui.profit.TextColor3 = if targetProfit > 0
			then COLOR.green
			elseif targetProfit < 0 then COLOR.red
			else COLOR.dim
	end
	if gui.gtTrain then
		gui.gtTrain.Text = string.format("GT  %.0f MW", snapshot.gtMW or 0)
		gui.stTrain.Text = string.format("ST  %.0f MW", snapshot.stMW or 0)
		gui.hrsgTrain.Text = "HRSG"
	end
	if gui.gtBox then
		local gtMW = snapshot.gtMW or 0
		local stMW = snapshot.stMW or 0
		local outputMW = snapshot.outputMW or 0
		local function online(mw: number): string
			return if mw > 1 then "Online" else "Off"
		end
		gui.gtBox.Text = string.format("%.0f MW", gtMW)
		gui.stBox.Text = string.format("%.0f MW", stMW)
		gui.hrsgBox.Text = if gtMW > 1 then "Steam" else "Idle"
		gui.gridBox.Text = string.format("%.0f MW", outputMW)
		gui.gtState.Text = online(gtMW)
		gui.stState.Text = online(stMW)
		gui.hrsgState.Text = if gtMW > 1 then "Online" else "Idle"
		gui.gridState.Text = online(outputMW)
		local heat = snapshot.heatRate or 0
		gui.fuelLine.Text = if heat > 0 and outputMW > 0
			then string.format("Fuel gas  %.0f MMBtu/h", outputMW * heat / 1000)
			else "Fuel gas  — MMBtu/h"
	end
	if gui.trend then
		gui.trend.Text = string.format(
			"Trends  Hour ending %s  ·  %s/MWh  ·  %d MW",
			gui.heValue.Text,
			Format.price(snapshot.price or 0),
			math.floor((snapshot.outputMW or 0) + 0.5)
		)
	end
	local wide = false
	local camera = Workspace.CurrentCamera
	if camera and camera.ViewportSize.X >= 1000 then
		wide = true
	end
	local advanced = gui.advancedView == true
	if gui.train then
		gui.train.Size = UDim2.new(1, 0, 0, ViewMode.trainHeight(advanced))
	end
	if gui.process then
		gui.process.Visible = advanced
	end
	if gui.compactTrain then
		gui.compactTrain.Visible = not advanced
	end
	if gui.viewToggle then
		gui.viewToggle.Text = if advanced then Strings.Button.standardView else Strings.Button.advancedView
	end
	if gui.trendStrips then
		gui.trendStrips.Visible = ViewMode.showsTrendStrips(advanced, wide)
	end
	if gui.trend then
		gui.trend.Visible = ViewMode.showsTrendLine(advanced, wide)
	end
	if wide and gui.priceBars then
		local function seriesMax(list: { number }?, floor: number): number
			local peak = floor
			if typeof(list) == "table" then
				for hour = 1, 24 do
					local value = list[hour]
					if typeof(value) == "number" and value > peak then
						peak = value
					end
				end
			end
			return peak
		end
		local function paint(bars: { Frame }, list: { number }?, peak: number, color: Color3)
			for hour, bar in bars do
				local value = 0
				if typeof(list) == "table" and typeof(list[hour]) == "number" and list[hour] > 0 then
					value = list[hour]
				end
				local height = if peak > 0 then math.clamp(value / peak, 0, 1) else 0
				bar.Size = UDim2.new(1 / 24, -2, height, 0)
				bar.BackgroundColor3 = color
			end
		end
		paint(gui.priceBars, snapshot.actual, seriesMax(snapshot.actual, 1), COLOR.gold)
		paint(
			gui.bidBars,
			snapshot.schedule,
			math.max(seriesMax(snapshot.schedule, 1), seriesMax(snapshot.outputByHour, 1)),
			COLOR.dim
		)
		paint(
			gui.outBars,
			snapshot.outputByHour,
			math.max(seriesMax(snapshot.schedule, 1), seriesMax(snapshot.outputByHour, 1)),
			COLOR.green
		)
		local profitPeak = math.max(
			seriesMax(snapshot.profitByHour, 1),
			if typeof(snapshot.bestProfit) == "number" then snapshot.bestProfit else 0
		)
		paint(gui.profitBars, snapshot.profitByHour, profitPeak, COLOR.green)
	end
	if gui.goals then
		local goals = if typeof(snapshot.goals) == "table" then snapshot.goals else {}
		local views = {}
		for _, goal in goals do
			if typeof(goal) == "table" and typeof(goal.title) == "string" and typeof(goal.mark) == "string" then
				table.insert(views, {
					id = tostring(goal.id or ""),
					title = goal.title,
					detail = tostring(goal.detail or ""),
					done = goal.done == true,
					mark = goal.mark,
				})
			end
		end
		gui.goals.Text = if #views > 0 then Progression.cardText(views) else "Goals  Optional. No penalty for skipping."
	end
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
	local notice = if typeof(snapshot.notice) == "string" then snapshot.notice else ""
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
	gui.statusWord.Text = Settings.statusWord(title, Settings.colorblind)
	gui.statusWord.TextColor3 = ink
	gui.statusDetail.Text = detail
	gui.statusDetail.TextColor3 = ink
	gui.statusBox.BackgroundColor3 = fill
	if gui.desk then
		DesktopFace.paint(gui.desk, snapshot, Format.money, Format.price)
		if gui.desk.banner and string.find(gui.desk.banner.Text, "Running below cost", 1, true) == nil then
			local prices = if typeof(snapshot.forecast) == "table" then snapshot.forecast else {}
			local planned = if typeof(snapshot.schedule) == "table" then snapshot.schedule else {}
			local quote = PlanEstimate.quote(planned, prices, dayForEstimate().fuelMultiplier)
			local warning = BidPlan.lossWarning(quote.margin)
			if warning ~= nil and snapshot.phase == "RealTime" then
				gui.desk.banner.Text = warning
			end
		end
		gui.desk.dayClock.Text = gui.dayClock.Text
		gui.desk.hourClock.Text = gui.phaseClock.Text
		gui.desk.statusWord.Text = gui.statusWord.Text
		gui.desk.statusWord.TextColor3 = ink
		gui.desk.statusDetail.Text = detail
		gui.desk.statusDetail.TextColor3 = ink
		gui.desk.status.BackgroundColor3 = fill
		gui.desk.stripStatus.Text = gui.statusWord.Text
		gui.desk.stripStatus.TextColor3 = ink
	end
	refreshChrome()
	if title == "TRIPPED" and lastStatus ~= "TRIPPED" then
		shakeUntil = os.clock() + 0.45
	end
	lastStatus = title
	if gui.hint then
		local autoText = if typeof(snapshot.autoNotice) == "string" then snapshot.autoNotice else ""
		local text = if autoText ~= ""
			then autoText
			elseif typeof(snapshot.hintText) == "string" then snapshot.hintText
			else ""
		local coachUp = gui.coach ~= nil and gui.coach.Visible
		local hintId = if autoText ~= ""
			then "autoPlan"
			elseif typeof(snapshot.hintId) == "string" then snapshot.hintId
			else ""
		local tripUp = findAlarm(snapshot, "UnitTrip") ~= nil
		gui.hint.Visible = text ~= "" and not coachUp and not (tripUp and hintId == "trip")
		if gui.hintText then
			gui.hintText.Text = text
		end
		gui.hint:SetAttribute("HintId", hintId)
		if autoText ~= "" then
			local dayIndex = if typeof(snapshot.autoPlanDay) == "number" then snapshot.autoPlanDay else 0
			local gap = if typeof(snapshot.autoPlanGap) == "number" then snapshot.autoPlanGap else 0
			reportAutoPlan(dayIndex, gap)
		end
	end
	if notice ~= "" then
		gui.phaseStrip.Text = notice
	elseif clearing then
		gui.phaseStrip.Text = string.format(
			"Hour ending %02d of %d is clearing now. Profit this hour is price × actual MW, minus fuel.",
			hour,
			HOURS
		)
	elseif snapshot.phase == "DayAhead" or snapshot.phase == "Boot" then
		local word = if typeof(snapshot.dayWord) == "string" and snapshot.dayWord ~= ""
			then snapshot.dayWord
			else "Ordinary"
		local subline = if typeof(snapshot.daySubline) == "string" then snapshot.daySubline else ""
		gui.phaseStrip.Text = string.format(
			"%s. %s Hour ending 01 has not cleared. Output is 0 MW.",
			word,
			if subline ~= "" then subline .. " " else ""
		)
	else
		gui.phaseStrip.Text = "Day ahead. Hour ending 01 has not cleared. Output is 0 MW."
	end
	local count = alarmCount(snapshot)
	gui.alarmBadge.Text = if count > 0 then tostring(count) else ""
	gui.alarmBadge.Visible = count > 0
	local trip = findAlarm(snapshot, "UnitTrip")
	local showTrip = trip ~= nil and tripHidden ~= trip.id
	if coachStep == 5 and not practiceDone then
		showPractice()
	end
	if gui.critical then
		if practiceOpen then
			gui.critical.Visible = true
			if gui.dimmer then
				gui.dimmer.Visible = true
				gui.dimmer.ZIndex = 40
			end
			if gui.decideLater then
				gui.decideLater.Visible = false
			end
		else
			gui.critical.Visible = showTrip
			if gui.dimmer then
				gui.dimmer.Visible = showTrip
				gui.dimmer.ZIndex = 40
			end
			if gui.decideLater then
				gui.decideLater.Visible = true
			end
			if showTrip then
				paintCritical(snapshot, trip)
			end
		end
	end
	if gui.walkOffer then
		local returning = snapshot.tutorial ~= true and (snapshot.roundsCompleted or 0) > 0
		gui.walkOffer.Visible = returning and snapshot.walkthroughOffer == true and not walkOfferHidden and not showTrip
	end
	local showCoach = snapshot.tutorial == true or replayCoach
	if showCoach and not coachDismissed and coachStep == 0 then
		coachStep = 1
		reportFunnel("step", 1)
	end
	if coachStep == 4 and snapshot.phase == "RealTime" and (snapshot.hourIndex or 0) >= 1 then
		tutorialNote("hourCleared")
	end
	if coachStep == 4 and snapshot.phase == "Summary" then
		tutorialNote("next")
	end
	refreshTutorial(snapshot)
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
	gui.root = root

	local face = Instance.new("Frame")
	face.Name = "Faceplate"
	face.Active = false
	face.BackgroundColor3 = COLOR.bg
	face.Position = UDim2.fromOffset(8, 8)
	face.Size = UDim2.new(1, -16, 1, -132)
	face.Parent = root
	corner(face, 12)
	gui.faceStroke = stroke(face, COLOR.line)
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
	gui.phaseName = label(home, "Day ahead", 13, COLOR.muted, Enum.Font.GothamBold)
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
	gui.profitMeter = meter
	label(meter, "Market-day profit", 13, COLOR.muted, Enum.Font.GothamBold).Size = UDim2.new(0.48, -8, 0, 18)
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
	gui.gt = label(meter, "", 13, COLOR.muted, Enum.Font.GothamMedium)
	gui.gt.Position = UDim2.new(0.5, 8, 1, -36)
	gui.gt.Size = UDim2.new(0.5, -12, 0, 16)
	gui.heat = label(meter, "", 13, COLOR.muted, Enum.Font.GothamMedium)
	gui.heat.Position = UDim2.new(0.5, 8, 1, -18)
	gui.heat.Size = UDim2.new(0.5, -12, 0, 16)

	local status = Instance.new("TextButton")
	status.AutoButtonColor = true
	status.BackgroundColor3 = COLOR.green
	status.FontFace = SANS_BOLD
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

	local viewToggle = metalButton(home, Strings.Button.advancedView)
	viewToggle.LayoutOrder = 8
	viewToggle.Size = UDim2.new(1, 0, 0, 44)
	viewToggle.MouseButton1Click:Connect(function()
		gui.advancedView = not gui.advancedView
		if lastSnapshot then
			apply(lastSnapshot)
		end
	end)
	gui.viewToggle = viewToggle

	local train = Instance.new("Frame")
	train.Name = "PlantTrain"
	train.BackgroundColor3 = COLOR.card
	train.Size = UDim2.new(1, 0, 0, 64)
	train.LayoutOrder = 9
	train.Parent = home
	corner(train, 10)
	stroke(train, COLOR.line)
	gui.train = train
	local compact = Instance.new("Frame")
	compact.Name = "Compact"
	compact.BackgroundTransparency = 1
	compact.Size = UDim2.fromScale(1, 1)
	compact.Parent = train
	gui.compactTrain = compact
	gui.gtTrain = label(compact, "GT  0 MW", 14, COLOR.text, Enum.Font.GothamBold)
	gui.gtTrain.Position = UDim2.fromOffset(10, 8)
	gui.gtTrain.Size = UDim2.new(0.3, 0, 0, 18)
	gui.hrsgTrain = label(compact, "HRSG", 14, COLOR.text, Enum.Font.GothamBold)
	gui.hrsgTrain.Position = UDim2.new(0.35, 0, 0, 8)
	gui.hrsgTrain.Size = UDim2.new(0.3, 0, 0, 18)
	gui.hrsgTrain.TextXAlignment = Enum.TextXAlignment.Center
	gui.stTrain = label(compact, "ST  0 MW", 14, COLOR.text, Enum.Font.GothamBold)
	gui.stTrain.Position = UDim2.new(0.7, -10, 0, 8)
	gui.stTrain.Size = UDim2.new(0.3, 0, 0, 18)
	gui.stTrain.TextXAlignment = Enum.TextXAlignment.Right
	local process = Instance.new("Frame")
	process.Name = "Process"
	process.BackgroundTransparency = 1
	process.Visible = false
	process.Size = UDim2.new(1, -16, 1, -16)
	process.Position = UDim2.fromOffset(8, 8)
	process.Parent = train
	gui.process = process
	local processTitle = label(process, "Plant train  ·  Gas turbine to grid", 14, COLOR.text, Enum.Font.GothamBold)
	processTitle.Size = UDim2.new(1, 0, 0, 18)
	local function processBox(captionText: string, xScale: number): (TextLabel, TextLabel)
		local card = Instance.new("Frame")
		card.BackgroundColor3 = COLOR.raised
		card.Position = UDim2.new(xScale, 0, 0, 26)
		card.Size = UDim2.new(0.24, -6, 0, 84)
		card.Parent = process
		corner(card, 8)
		stroke(card, COLOR.line)
		local caption = label(card, captionText, 13, COLOR.text, Enum.Font.GothamBold)
		caption.Position = UDim2.fromOffset(8, 8)
		caption.Size = UDim2.new(1, -12, 0, 18)
		local value = label(card, "—", 16, COLOR.gold, Enum.Font.GothamBold)
		value.Position = UDim2.fromOffset(8, 30)
		value.Size = UDim2.new(1, -12, 0, 22)
		local state = label(card, "Off", 13, COLOR.muted, Enum.Font.GothamMedium)
		state.Position = UDim2.fromOffset(8, 54)
		state.Size = UDim2.new(1, -12, 0, 18)
		return value, state
	end
	gui.gtBox, gui.gtState = processBox("Gas turbine", 0)
	gui.hrsgBox, gui.hrsgState = processBox("HRSG", 0.25)
	gui.stBox, gui.stState = processBox("Steam turbine", 0.5)
	gui.gridBox, gui.gridState = processBox("Grid export", 0.75)
	local legend = label(
		process,
		"Fuel gas  ·  HP steam  ·  LP steam  ·  Condensate  ·  Electric",
		13,
		COLOR.muted,
		Enum.Font.GothamMedium
	)
	legend.Position = UDim2.fromOffset(0, 118)
	legend.Size = UDim2.new(1, 0, 0, 18)
	gui.fuelLine = label(process, "Fuel gas  — MMBtu/h", 13, COLOR.gold, Enum.Font.GothamBold)
	gui.fuelLine.Position = UDim2.fromOffset(0, 140)
	gui.fuelLine.Size = UDim2.new(1, 0, 0, 18)
	local dotRow = Instance.new("Frame")
	dotRow.BackgroundTransparency = 1
	dotRow.Position = UDim2.fromOffset(10, 36)
	dotRow.Size = UDim2.new(1, -20, 0, 16)
	dotRow.Parent = compact
	for index = 1, 8 do
		local dot = Instance.new("Frame")
		dot.Name = "Flow"
		dot.BackgroundColor3 = COLOR.amber
		dot.Size = UDim2.fromOffset(8, 8)
		dot.Position = UDim2.new((index - 1) / 8, 0, 0.5, -4)
		dot.Parent = dotRow
		corner(dot, 4)
		table.insert(flowDots, dot)
	end
	local trend = label(home, "Trends  —", 13, COLOR.muted, Enum.Font.GothamMedium)
	trend.Size = UDim2.new(1, 0, 0, 20)
	trend.LayoutOrder = 9
	trend.TextWrapped = true
	gui.trend = trend
	local strips = Instance.new("Frame")
	strips.Name = "TrendStrips"
	strips.BackgroundTransparency = 1
	strips.Size = UDim2.new(1, 0, 0, 228)
	strips.LayoutOrder = 9
	strips.Visible = false
	strips.Parent = home
	gui.trendStrips = strips
	local stripLayout = Instance.new("UIListLayout")
	stripLayout.Padding = UDim.new(0, 6)
	stripLayout.Parent = strips
	gui.priceBars = {}
	gui.bidBars = {}
	gui.outBars = {}
	gui.profitBars = {}
	local function strip(captionText: string, which: string)
		local card = Instance.new("Frame")
		card.BackgroundColor3 = COLOR.card
		card.Size = UDim2.new(1, 0, 0, 72)
		card.Parent = strips
		corner(card, 8)
		stroke(card, COLOR.line)
		local caption = label(card, captionText, 13, COLOR.muted, Enum.Font.GothamBold)
		caption.Position = UDim2.fromOffset(8, 4)
		caption.Size = UDim2.new(1, -16, 0, 14)
		local plot = Instance.new("Frame")
		plot.BackgroundTransparency = 1
		plot.Position = UDim2.fromOffset(8, 20)
		plot.Size = UDim2.new(1, -16, 1, -26)
		plot.Parent = card
		local bars = {}
		for index = 1, 24 do
			local bar = Instance.new("Frame")
			bar.BorderSizePixel = 0
			bar.AnchorPoint = Vector2.new(0, 1)
			bar.Position = UDim2.fromScale((index - 1) / 24, 1)
			bar.Size = UDim2.new(1 / 24, -1, 0, 0)
			bar.Parent = plot
			table.insert(bars, bar)
		end
		if which == "output" then
			gui.bidBars = bars
			for index = 1, 24 do
				local bar = Instance.new("Frame")
				bar.BorderSizePixel = 0
				bar.BackgroundColor3 = COLOR.green
				bar.AnchorPoint = Vector2.new(0, 1)
				bar.Position = UDim2.new((index - 1) / 24, 2, 1, 0)
				bar.Size = UDim2.new(1 / 48, -1, 0, 0)
				bar.ZIndex = 2
				bar.Parent = plot
				table.insert(gui.outBars, bar)
			end
		elseif which == "profit" then
			gui.profitBars = bars
		else
			gui.priceBars = bars
		end
	end
	strip("Real-time price", "price")
	strip("Output vs bid", "output")
	strip("Profit vs best day", "profit")
	local goals = label(home, "Goals  —", 13, COLOR.muted, Enum.Font.GothamMedium)
	goals.Size = UDim2.new(1, 0, 0, 108)
	goals.LayoutOrder = 10
	goals.TextWrapped = true
	gui.goals = goals

	local yard = metalButton(home, Strings.Button.walkYard)
	yard.LayoutOrder = 11
	yard.Size = UDim2.new(1, 0, 0, 44)
	yard.MouseButton1Click:Connect(function()
		hud = HudPolicy.reduce(hud, { kind = "close" })
		refreshChrome()
	end)

	local grid = Instance.new("Frame")
	grid.BackgroundTransparency = 1
	grid.Size = UDim2.new(1, 0, 0, 300)
	grid.LayoutOrder = 12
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
	gui.bidButton = sectionButton(Strings.Button.bidding, 1, function()
		if lastSnapshot then
			openBidding()
		end
	end)
	local alarmsButton = sectionButton(Strings.Button.alarms, 2, function()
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
	gui.alarmButton = alarmsButton
	gui.summaryButton = sectionButton(Strings.Button.summary, 3, function()
		if lastSnapshot then
			openSummary(lastSnapshot)
		end
	end)
	sectionButton(Strings.Button.leaderboard, 4, function()
		if lastSnapshot then
			openLeaderboard(lastSnapshot)
		end
	end)
	sectionButton(Strings.Button.howToPlay, 5, openHelp)
	sectionButton(Strings.Button.supporter, 6, function()
		if lastSnapshot then
			openSupporter(lastSnapshot)
		end
	end)
	sectionButton(Strings.Button.settings, 7, function()
		openSettings()
	end)

	local panel = Instance.new("Frame")
	panel.Name = "Section"
	panel.Visible = false
	panel.BackgroundTransparency = 1
	panel.Position = UDim2.fromOffset(12, 12)
	panel.Size = UDim2.new(1, -24, 1, -24)
	panel.Parent = face
	gui.panel = panel
	local back = metalButton(panel, Strings.Button.home)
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

	local critical = Instance.new("Frame")
	critical.Name = "CriticalAlarm"
	critical.Visible = false
	critical.AnchorPoint = Vector2.new(0.5, 0.5)
	critical.Position = UDim2.fromScale(0.5, 0.5)
	critical.Size = UDim2.fromOffset(640, 400)
	critical.BackgroundColor3 = Color3.fromRGB(28, 18, 20)
	critical.ZIndex = 42
	critical.Parent = root
	corner(critical, 16)
	local criticalStroke = stroke(critical, COLOR.red)
	criticalStroke.Thickness = 2
	gui.critical = critical
	gui.criticalTitle = label(critical, "UNIT TRIP · GT", 22, COLOR.white, Enum.Font.GothamBold)
	gui.criticalTitle.Position = UDim2.fromOffset(20, 16)
	gui.criticalTitle.Size = UDim2.new(1, -40, 0, 28)
	gui.criticalTitle.ZIndex = 43
	gui.criticalReport = label(critical, "", 15, COLOR.text, Enum.Font.GothamMedium)
	gui.criticalReport.Position = UDim2.fromOffset(20, 50)
	gui.criticalReport.Size = UDim2.new(1, -40, 0, 36)
	gui.criticalReport.TextWrapped = true
	gui.criticalReport.ZIndex = 43
	gui.criticalClock = label(critical, "", 14, COLOR.gold, Enum.Font.GothamBold)
	gui.criticalClock.Position = UDim2.fromOffset(20, 90)
	gui.criticalClock.Size = UDim2.new(1, -40, 0, 20)
	gui.criticalClock.ZIndex = 43
	local criticalChoices = Instance.new("Frame")
	criticalChoices.BackgroundTransparency = 1
	criticalChoices.Position = UDim2.fromOffset(20, 120)
	criticalChoices.Size = UDim2.new(1, -40, 1, -168)
	criticalChoices.ZIndex = 43
	criticalChoices.Parent = critical
	gui.criticalChoices = criticalChoices
	local later = metalButton(critical, "Decide later")
	gui.decideLater = later
	later.Size = UDim2.fromOffset(140, 36)
	later.Position = UDim2.new(1, -160, 1, -48)
	later.ZIndex = 43
	later.MouseButton1Click:Connect(function()
		local alarm = if lastSnapshot then findAlarm(lastSnapshot, "UnitTrip") else nil
		if alarm then
			tripHidden = alarm.id
		end
		critical.Visible = false
		if gui.dimmer then
			gui.dimmer.Visible = false
		end
	end)

	local dimmer = Instance.new("Frame")
	dimmer.Name = "Dimmer"
	dimmer.Visible = false
	dimmer.Active = false
	dimmer.BackgroundColor3 = Color3.new(0, 0, 0)
	dimmer.BackgroundTransparency = 0.45
	dimmer.Size = UDim2.fromScale(1, 1)
	dimmer.ZIndex = 20
	dimmer.Parent = root
	gui.dimmer = dimmer

	local offer = Instance.new("Frame")
	offer.Name = "WalkthroughOffer"
	offer.Visible = false
	offer.AnchorPoint = Vector2.new(0.5, 0)
	offer.Position = UDim2.new(0.5, 0, 0, 72)
	offer.Size = UDim2.fromOffset(520, 88)
	offer.BackgroundColor3 = Color3.fromRGB(28, 33, 39)
	offer.ZIndex = 36
	offer.Parent = root
	corner(offer, 12)
	stroke(offer, COLOR.line)
	local offerText = label(offer, Strings.Button.walkthroughOffer, 16, COLOR.text, Enum.Font.GothamBold)
	offerText.Position = UDim2.fromOffset(16, 12)
	offerText.Size = UDim2.new(1, -32, 0, 24)
	offerText.ZIndex = 37
	local take = metalButton(offer, Strings.Button.walkthroughYes)
	take.Position = UDim2.fromOffset(16, 44)
	take.Size = UDim2.fromOffset(140, 32)
	take.ZIndex = 37
	local skipOffer = metalButton(offer, Strings.Button.walkthroughNo)
	skipOffer.Position = UDim2.fromOffset(168, 44)
	skipOffer.Size = UDim2.fromOffset(140, 32)
	skipOffer.ZIndex = 37
	take.MouseButton1Click:Connect(function()
		walkOfferHidden = true
		offer.Visible = false
		if hintEvent then
			hintEvent:FireServer("walkthroughOffer")
		end
		coachDismissed = false
		coachStep = 1
		replayCoach = true
		reviewedBlocks = {}
		resetPractice()
		reportFunnel("step", 1)
		refreshTutorial(lastSnapshot)
	end)
	skipOffer.MouseButton1Click:Connect(function()
		walkOfferHidden = true
		offer.Visible = false
		if hintEvent then
			hintEvent:FireServer("walkthroughOffer")
		end
	end)
	gui.walkOffer = offer

	local hint = Instance.new("Frame")
	hint.Name = "Hint"
	hint.Visible = false
	hint.BackgroundColor3 = Color3.fromRGB(244, 236, 214)
	hint.Position = UDim2.fromOffset(12, 12)
	hint.Size = UDim2.new(1, -24, 0, 96)
	hint.ZIndex = 28
	hint.Parent = root
	corner(hint, 12)
	stroke(hint, COLOR.gold)
	gui.hint = hint
	gui.hintText = label(hint, "", 15, COLOR.ink, Enum.Font.GothamMedium)
	gui.hintText.Position = UDim2.fromOffset(12, 8)
	gui.hintText.Size = UDim2.new(1, -24, 0, 40)
	gui.hintText.TextWrapped = true
	gui.hintText.ZIndex = 29
	local hintDismiss = metalButton(hint, Strings.Hint.dismiss)
	hintDismiss.Size = UDim2.fromOffset(120, 44)
	hintDismiss.Position = UDim2.new(1, -132, 1, -50)
	hintDismiss.ZIndex = 29
	hintDismiss.MouseButton1Click:Connect(function()
		local id = hint:GetAttribute("HintId")
		if hintEvent and typeof(id) == "string" and id ~= "" then
			hintEvent:FireServer(id)
		end
		hint.Visible = false
	end)

	local coach = Instance.new("Frame")
	coach.Visible = false
	coach.BackgroundColor3 = Color3.fromRGB(244, 236, 214)
	coach.AnchorPoint = Vector2.new(0.5, 1)
	coach.Position = UDim2.new(0.5, 0, 1, -88)
	coach.Size = UDim2.new(1, -32, 0, 148)
	coach.ZIndex = 30
	coach.Parent = root
	corner(coach, 12)
	stroke(coach, COLOR.gold)
	gui.coach = coach
	gui.coachCount = label(coach, "Step 1 of 6", 13, COLOR.ink, Enum.Font.GothamBold)
	gui.coachCount.Position = UDim2.fromOffset(12, 8)
	gui.coachCount.Size = UDim2.new(1, -24, 0, 16)
	gui.coachCount.ZIndex = 31
	gui.coachText = label(coach, "", 16, COLOR.ink, Enum.Font.GothamBold)
	gui.coachText.Position = UDim2.fromOffset(12, 26)
	gui.coachText.Size = UDim2.new(1, -24, 0, 36)
	gui.coachText.TextWrapped = true
	gui.coachText.ZIndex = 31
	gui.coachBody = label(coach, "", 13, Color3.fromRGB(40, 36, 24), Enum.Font.GothamMedium)
	gui.coachBody.Position = UDim2.fromOffset(12, 62)
	gui.coachBody.Size = UDim2.new(1, -24, 0, 40)
	gui.coachBody.TextWrapped = true
	gui.coachBody.ZIndex = 31
	gui.coachWait = label(coach, "", 13, COLOR.greenDeep, Enum.Font.GothamBold)
	gui.coachWait.Position = UDim2.fromOffset(12, 108)
	gui.coachWait.Size = UDim2.new(1, -148, 0, 18)
	gui.coachWait.ZIndex = 31
	local skip = Instance.new("TextButton")
	skip.BackgroundTransparency = 1
	skip.FontFace = SANS_BOLD
	skip.TextSize = 14
	skip.TextColor3 = COLOR.ink
	skip.Text = Strings.Coach.skip
	skip.BackgroundColor3 = COLOR.gold
	skip.BackgroundTransparency = 0
	skip.Size = UDim2.fromOffset(132, 44)
	skip.Position = UDim2.new(1, -144, 1, -48)
	corner(skip, 8)
	skip.ZIndex = 31
	skip.Parent = coach
	skip.MouseButton1Click:Connect(function()
		if coachStep == 6 then
			tutorialNote("finish")
		else
			tutorialNote("skip")
		end
	end)
	gui.coachSkip = skip
	local nextStepButton = metalButton(coach, Strings.Coach.next)
	nextStepButton.Visible = false
	nextStepButton.Size = UDim2.fromOffset(100, 44)
	nextStepButton.Position = UDim2.new(1, -256, 1, -48)
	nextStepButton.BackgroundColor3 = COLOR.amber
	nextStepButton.TextColor3 = COLOR.ink
	nextStepButton.ZIndex = 31
	nextStepButton.MouseButton1Click:Connect(function()
		tutorialNote("next")
	end)
	gui.coachNext = nextStepButton

	local reopen = metalButton(root, Strings.Button.hmi)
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

	local function collapse()
		hud = HudPolicy.reduce(hud, { kind = "close" })
		refreshChrome()
	end
	local function expand()
		hud = HudPolicy.reduce(hud, { kind = "toggle" })
		if not hud.panelOpen then
			hud = HudPolicy.reduce(hud, { kind = "toggle" })
		end
		refreshChrome()
	end
	gui.desk = DesktopFace.build(face, {
		walk = collapse,
		open = expand,
		investigate = function()
			if lastSnapshot and (lastSnapshot.statusKind == "derated" or alarmCount(lastSnapshot) > 0) then
				openRadio(lastSnapshot)
			elseif
				lastSnapshot and (lastSnapshot.statusKind == "tripped" or lastSnapshot.statusKind == "restarting")
			then
				tripHidden = ""
				apply(lastSnapshot)
			end
		end,
		bidding = function()
			if lastSnapshot then
				openBidding()
			end
		end,
		alarms = function()
			if lastSnapshot then
				openAlarms(lastSnapshot)
			end
		end,
		summary = function()
			if lastSnapshot then
				openSummary(lastSnapshot)
			end
		end,
		leaderboard = function()
			if lastSnapshot then
				openLeaderboard(lastSnapshot)
			end
		end,
		help = openHelp,
		supporter = function()
			if lastSnapshot then
				openSupporter(lastSnapshot)
			end
		end,
		settings = openSettings,
		choose = choose,
	})
	gui.bidButton = gui.desk.bid
	for _, dot in gui.desk.flow do
		table.insert(flowDots, dot)
	end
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
	local hintRemote = folder:WaitForChild(Net.DismissHint, 10)
	local debugRemote = folder:WaitForChild(Net.DebugForce, 10)
	local advanceRemote = folder:WaitForChild(Net.Advance, 10)
	if state and state:IsA("RemoteEvent") then
		setEvent = setRemote :: RemoteEvent
		responseEvent = responseRemote :: RemoteEvent
		dismissEvent = dismissRemote :: RemoteEvent
		hintEvent = hintRemote :: RemoteEvent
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
		if processed then
			return
		end
		if input.KeyCode ~= Enum.KeyCode.H and input.KeyCode ~= Enum.KeyCode.Tab then
			return
		end
		hud = HudPolicy.reduce(hud, { kind = "toggle" })
		refreshChrome()
	end)

	local baseCamera: CFrame? = nil
	RunService.Heartbeat:Connect(function(dt: number)
		refreshChrome()
		local faceOpen = gui.face ~= nil and gui.face.Visible
		if not faceOpen then
			shownProfit = targetProfit
		else
			shownProfit = Settings.shownProfit(shownProfit, targetProfit, dt, Settings.reducedMotion)
			if gui.profit then
				local text = Format.money(shownProfit)
				if UiBudget.changed(gui.profit.Text, text) then
					gui.profit.Text = text
					gui.profit.TextColor3 = if shownProfit > 1
						then COLOR.green
						elseif shownProfit < -1 then COLOR.red
						else COLOR.dim
					if gui.desk and gui.desk.profit then
						gui.desk.profit.Text = text
						gui.desk.profit.TextColor3 = if shownProfit > 0
							then COLOR.green
							elseif shownProfit < 0 then COLOR.red
							else Color3.fromRGB(127, 139, 152)
						gui.desk.stripProfit.Text = text
						gui.desk.stripProfit.TextColor3 = gui.desk.profit.TextColor3
					end
				end
			end
		end
		local phoneTrain = gui.compactTrain == nil or gui.compactTrain.Visible
		local deskTrain = gui.desk ~= nil and gui.desk.root.Visible
		local trainVisible = phoneTrain or deskTrain
		if faceOpen and UiBudget.tickFlow(true, trainVisible) then
			local outputMW = 0
			if lastSnapshot and typeof(lastSnapshot.outputMW) == "number" then
				outputMW = lastSnapshot.outputMW
			end
			local pace = Settings.flowPace(outputMW, Settings.reducedMotion)
			flowOffset = (flowOffset + dt * pace) % 1
			for index, dot in flowDots do
				if dot:GetAttribute("DesktopFlow") == true then
					local hold = Settings.reducedMotion or outputMW < 1
					if not hold then
						local along = ((index - 1) / 8 + flowOffset) % 1
						if dot:GetAttribute("FlowAxis") == "Y" then
							dot.Position = UDim2.new(0.5, -3, along, 0)
						else
							dot.Position = UDim2.new(along, 0, 0.5, -3)
						end
					end
				else
					dot.Position = UDim2.new(((index - 1) / 8 + flowOffset) % 1, 0, 0.5, -4)
				end
			end
		end
		if faceOpen and gui.coach and gui.coach.Visible then
			placePointer()
			local pulse = if gui.ring then gui.ring:FindFirstChild("Pulse") else nil
			if pulse and pulse:IsA("UIStroke") then
				if Settings.reducedMotion then
					pulse.Transparency = 0.15
				else
					pulse.Transparency = 0.15 + 0.55 * math.abs(math.sin(os.clock() * 3))
				end
			end
		end
		if faceOpen and Settings.reducedMotion then
			if gui.priceValue then
				gui.priceValue.TextTransparency = 0
			end
			if gui.statusBox then
				gui.statusBox.BackgroundTransparency = 0
			end
		elseif faceOpen and lastSnapshot and lastSnapshot.priceSpiked == true and gui.priceValue then
			local pulse = 0.55 + 0.45 * math.abs(math.sin(os.clock() * 4))
			gui.priceValue.TextTransparency = 1 - pulse
		elseif faceOpen and gui.priceValue then
			gui.priceValue.TextTransparency = 0
		end
		if faceOpen and not Settings.reducedMotion and lastStatus == "TRIPPED" and gui.statusBox then
			local flash = 0.35 + 0.65 * math.abs(math.sin(os.clock() * 6))
			gui.statusBox.BackgroundTransparency = 1 - flash
		elseif faceOpen and gui.statusBox and not Settings.reducedMotion then
			gui.statusBox.BackgroundTransparency = 0
		end
		local camera = Workspace.CurrentCamera
		if camera and not Settings.reducedMotion then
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

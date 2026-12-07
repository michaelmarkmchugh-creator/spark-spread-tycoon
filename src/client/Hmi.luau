--!strict
-- Operator HMI: day-ahead offers, real-time meter, alarms, and the round timer.
-- No paid buttons. Every alarm response is a free server action.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local function loadModule(parent: Instance, name: string): any
	local child = parent:WaitForChild(name)
	if not child:IsA("ModuleScript") then
		error("[Spark Spread] Missing module " .. name)
	end
	return require(child)
end

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = loadModule(Shared, "Config")
local Format = loadModule(Shared, "Format")
local HudPolicy = loadModule(Shared, "HudPolicy")
local Net = loadModule(Shared, "Net")
local PlantModel = loadModule(Shared, "PlantModel")

local Hmi = {}

local COLOR = {
	bg = Color3.fromRGB(14, 18, 24),
	panel = Color3.fromRGB(22, 28, 38),
	raised = Color3.fromRGB(32, 40, 54),
	line = Color3.fromRGB(58, 72, 92),
	text = Color3.fromRGB(236, 240, 245),
	muted = Color3.fromRGB(154, 168, 186),
	amber = Color3.fromRGB(255, 176, 46),
	ink = Color3.fromRGB(28, 18, 4),
	green = Color3.fromRGB(62, 214, 140),
	red = Color3.fromRGB(232, 86, 86),
	redDeep = Color3.fromRGB(92, 28, 32),
	calm = Color3.fromRGB(18, 48, 36),
}

local HEADER_H = 78
local PHASE_H = 56
local COMPACT_H = 56
local THUMB_GAP = 150
local HOURS = Config.Round.MarketHours

local selectedHour = 1
local schedule: { number } = {}
local cardOpen = false
local autoOpened = false
local dismissedSent = false
local lastAlarmSig = ""
local alarmMinimizedSig = ""
local dismissedAlarms: { [string]: boolean } = {}
local updateWarned = false
local lastSnapshot: any = nil
local hud = HudPolicy.initial()

local gui: { [string]: any } = {}

local setEvent: RemoteEvent
local responseEvent: RemoteEvent
local dismissEvent: RemoteEvent
local debugEvent: RemoteEvent

local function corner(parent: Instance, radius: number)
	local item = Instance.new("UICorner")
	item.CornerRadius = UDim.new(0, radius)
	item.Parent = parent
end

local function stroke(parent: Instance, color: Color3)
	local item = Instance.new("UIStroke")
	item.Color = color
	item.Thickness = 1
	item.Transparency = 0.35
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
	item.RichText = false
	item.Parent = parent
	return item
end

local function button(parent: Instance, text: string, width: number): TextButton
	local item = Instance.new("TextButton")
	item.Size = UDim2.fromOffset(width, 28)
	item.BackgroundColor3 = COLOR.raised
	item.Font = Enum.Font.GothamMedium
	item.TextSize = 14
	item.TextColor3 = COLOR.text
	item.Text = text
	item.AutoButtonColor = true
	item.Parent = parent
	corner(item, 6)
	return item
end

local function isLocked(snapshot: any, hour: number): boolean
	if snapshot == nil then
		return true
	end
	if snapshot.phase == "Summary" or snapshot.phase == "Boot" then
		return true
	end
	if snapshot.phase == "RealTime" and hour <= snapshot.hourIndex then
		return true
	end
	return false
end

local function placeChrome()
	local open = hud.panelOpen
	gui.header.Visible = open
	gui.phase.Visible = open
	gui.scroll.Visible = open
	gui.scroll.Active = open
	gui.compact.Visible = not open
	local y = 8
	if open then
		gui.header.Position = UDim2.fromOffset(8, y)
		gui.header.Size = UDim2.new(1, -16, 0, HEADER_H)
		y = y + HEADER_H + 6
		gui.phase.Position = UDim2.fromOffset(8, y)
		gui.phase.Size = UDim2.new(1, -16, 0, PHASE_H)
		y = y + PHASE_H + 6
	else
		gui.compact.Position = UDim2.fromOffset(8, y)
		gui.compact.Size = UDim2.new(1, -16, 0, COMPACT_H)
		y = y + COMPACT_H + 6
	end
	if gui.notice.Visible then
		gui.notice.Position = UDim2.fromOffset(8, y)
		gui.notice.Size = UDim2.new(1, -16, 0, 28)
		y = y + 34
	end
	if gui.alarmChip.Visible then
		gui.alarmChip.Position = UDim2.fromOffset(8, y)
		y = y + 34
	end
	if gui.alarm.Visible then
		gui.alarm.Position = UDim2.fromOffset(8, y)
		y = y + gui.alarm.Size.Y.Offset + 6
	end
	if open then
		gui.scroll.Position = UDim2.fromOffset(8, y)
		gui.scroll.Size = UDim2.new(1, -16, 1, -(y + THUMB_GAP))
	end
end

local function refreshOverlay()
	local showSummary = hud.phase == "Summary" and not hud.summaryDismissed
	gui.summary.Visible = showSummary
	gui.dimmer.Visible = false
	gui.dimmer.Active = false
	gui.dimmer.Modal = false
	placeChrome()
end

local function togglePanel()
	hud = HudPolicy.reduce(hud, { kind = "toggle" })
	refreshOverlay()
end

local function paintCells(snapshot: any)
	for hour = 1, HOURS do
		local cell = gui.cells[hour]
		local forecastPrice = snapshot.forecast[hour] or 0
		local actualPrice = snapshot.actual[hour]
		local cleared = typeof(actualPrice) == "number" and actualPrice >= 0
		local mw = schedule[hour] or 0
		cell.nameLabel.Text = Format.hourName(hour)
		cell.mwLabel.Text = if mw <= 0 then "Off" else tostring(mw)
		cell.mwLabel.TextColor3 = if mw <= 0 then COLOR.muted else COLOR.text
		if cleared then
			cell.priceLabel.Text = Format.price(actualPrice)
			cell.priceLabel.TextColor3 = if actualPrice + 0.05 < forecastPrice then COLOR.amber else COLOR.green
		else
			cell.priceLabel.Text = Format.price(forecastPrice)
			cell.priceLabel.TextColor3 = COLOR.muted
		end
		local locked = isLocked(snapshot, hour)
		local current = snapshot.phase == "RealTime" and hour == snapshot.hourIndex
		if hour == selectedHour then
			cell.button.BackgroundColor3 = COLOR.raised
			cell.stroke.Color = COLOR.text
		elseif current then
			cell.button.BackgroundColor3 = COLOR.panel
			cell.stroke.Color = COLOR.amber
		elseif locked then
			cell.button.BackgroundColor3 = Color3.fromRGB(16, 20, 28)
			cell.stroke.Color = COLOR.line
		else
			cell.button.BackgroundColor3 = COLOR.panel
			cell.stroke.Color = COLOR.line
		end
	end
end

local function refreshEditor(snapshot: any)
	local hour = selectedHour
	local locked = isLocked(snapshot, hour)
	gui.editorTitle.Text = string.format("Hour %s offer", Format.hourName(hour))
	if not gui.offerBox:IsFocused() then
		local mw = schedule[hour] or 0
		gui.offerBox.Text = tostring(mw)
	end
	gui.offerBox.TextEditable = not locked
	for _, nudge in gui.nudges do
		nudge.Active = not locked
		nudge.AutoButtonColor = not locked
		nudge.TextTransparency = if locked then 0.45 else 0
	end
	local forecastPrice = snapshot.forecast[hour] or 0
	local actualPrice = snapshot.actual[hour]
	if locked and typeof(actualPrice) == "number" and actualPrice >= 0 then
		gui.editorHint.Text = string.format(
			"Cleared at %s. Day-ahead had forecast %s. This hour is locked.",
			Format.price(actualPrice),
			Format.price(forecastPrice)
		)
	elseif locked then
		gui.editorHint.Text = "This hour is locked."
	else
		gui.editorHint.Text = string.format(
			"Day-ahead offer. Forecast %s. 0 MW is offline and burns no fuel. 1–%d MW runs at minimum load (%d).",
			Format.price(forecastPrice),
			Config.Plant.MinimumLoadMW - 1,
			Config.Plant.MinimumLoadMW
		)
	end
end

local function sendHour(hour: number, mw: number)
	if setEvent == nil or lastSnapshot == nil or isLocked(lastSnapshot, hour) then
		return
	end
	local sanitized = PlantModel.sanitizeOffer(mw)
	schedule[hour] = sanitized
	if lastSnapshot then
		paintCells(lastSnapshot)
		refreshEditor(lastSnapshot)
	end
	setEvent:FireServer({
		kind = "hour",
		hour = hour,
		mw = mw,
	})
end

local function alarmSignature(alarms: { any }): string
	local chunks = {}
	for _, alarm in alarms do
		table.insert(chunks, alarm.id)
		table.insert(chunks, alarm.text)
		table.insert(chunks, if alarm.urgent then "1" else "0")
		local responses = if typeof(alarm.responses) == "table" then alarm.responses else {}
		for _, response in responses do
			if typeof(response) == "table" then
				table.insert(chunks, tostring(response.id))
				table.insert(chunks, tostring(response.label))
				table.insert(chunks, tostring(response.cost))
				table.insert(chunks, tostring(response.impact))
				table.insert(chunks, tostring(response.detail))
				table.insert(chunks, tostring(response.badge))
			end
		end
	end
	return table.concat(chunks, "\n")
end

local apply: (raw: any) -> ()

local function rebuildAlarms(alarms: { any })
	local pending = {}
	for _, alarm in alarms do
		if typeof(alarm) == "table" and dismissedAlarms[alarm.id] ~= true then
			table.insert(pending, alarm)
		end
	end
	local signature = alarmSignature(pending)
	local urgent = false
	for _, alarm in pending do
		if alarm.urgent then
			urgent = true
		end
	end
	if #pending == 0 then
		gui.alarm.Visible = false
		gui.alarmChip.Visible = false
		lastAlarmSig = ""
		alarmMinimizedSig = ""
		return
	end
	if alarmMinimizedSig ~= "" and signature ~= alarmMinimizedSig then
		alarmMinimizedSig = ""
	end
	local minimized = signature == alarmMinimizedSig
	if not HudPolicy.showAlarm(false, minimized) then
		gui.alarm.Visible = false
		gui.alarmChip.Visible = true
		lastAlarmSig = signature
		return
	end
	gui.alarmChip.Visible = false
	gui.alarm.Visible = true
	gui.alarm.BackgroundColor3 = if urgent then COLOR.redDeep else Color3.fromRGB(72, 48, 16)
	if signature == lastAlarmSig then
		return
	end
	alarms = pending
	lastAlarmSig = signature
	for _, child in gui.alarm:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	local y = 8
	for _, alarm in alarms do
		local responses = if typeof(alarm.responses) == "table" then alarm.responses else {}
		local choices = {}
		for _, response in responses do
			if
				typeof(response) == "table"
				and typeof(response.id) == "string"
				and typeof(response.label) == "string"
			then
				table.insert(choices, response)
			end
		end
		local rowHeight = 40 + math.max(#choices, 1) * 62
		local row = Instance.new("Frame")
		row.Name = "AlarmRow"
		row.BackgroundTransparency = 1
		row.Size = UDim2.new(1, -16, 0, rowHeight)
		row.Position = UDim2.fromOffset(8, y)
		row.Parent = gui.alarm
		y = y + rowHeight + 6

		local text = label(row, alarm.text, 15, COLOR.text, Enum.Font.GothamMedium)
		text.Size = UDim2.new(1, -64, 0, 36)
		text.TextWrapped = true
		text.TextYAlignment = Enum.TextYAlignment.Top
		local hide = button(row, "Hide", 56)
		hide.AnchorPoint = Vector2.new(1, 0)
		hide.Position = UDim2.fromScale(1, 0)
		hide.Size = UDim2.fromOffset(56, 24)
		hide.MouseButton1Click:Connect(function()
			alarmMinimizedSig = signature
			gui.alarm.Visible = false
			gui.alarmChip.Visible = true
			refreshOverlay()
		end)

		for index, response in choices do
			local choice = Instance.new("Frame")
			choice.BackgroundTransparency = 1
			choice.Position = UDim2.fromOffset(0, 38 + (index - 1) * 62)
			choice.Size = UDim2.new(1, 0, 0, 58)
			choice.Parent = row

			local action = button(choice, response.label, 10)
			action.Size = UDim2.new(0.58, -6, 0, 32)
			action.Position = UDim2.fromOffset(0, 0)
			action.TextSize = 16
			action.TextTruncate = Enum.TextTruncate.AtEnd
			action.BackgroundColor3 = COLOR.text
			action.TextColor3 = if urgent then COLOR.redDeep else COLOR.ink
			local pad = Instance.new("UIPadding")
			pad.PaddingLeft = UDim.new(0, 12)
			pad.PaddingRight = UDim.new(0, 12)
			pad.Parent = action

			local badge = if typeof(response.badge) == "string" then response.badge else ""
			local impactNumber = if typeof(response.impact) == "number" then response.impact else 0
			local readout = if badge ~= "" then badge else Format.impact(impactNumber)
			local readoutColor = COLOR.green
			if badge ~= "" then
				readoutColor = COLOR.red
			elseif impactNumber < 0 then
				readoutColor = COLOR.amber
			end
			local cost = label(choice, readout, 18, readoutColor, Enum.Font.GothamBold)
			cost.Size = UDim2.new(0.42, 0, 0, 32)
			cost.AnchorPoint = Vector2.new(1, 0)
			cost.Position = UDim2.fromScale(1, 0)
			cost.TextXAlignment = Enum.TextXAlignment.Right

			local detailText = if typeof(response.detail) == "string" then response.detail else ""
			if detailText ~= "" then
				local detail =
					label(choice, detailText, 13, if badge ~= "" then COLOR.amber else COLOR.muted, Enum.Font.Gotham)
				detail.Position = UDim2.fromOffset(0, 34)
				detail.Size = UDim2.new(1, 0, 0, 22)
				detail.TextXAlignment = Enum.TextXAlignment.Left
				detail.TextTruncate = Enum.TextTruncate.AtEnd
			end

			local scenarioId = alarm.id
			local responseId = response.id
			action.MouseButton1Click:Connect(function()
				dismissedAlarms[scenarioId] = true
				if responseEvent ~= nil then
					responseEvent:FireServer({
						scenarioId = scenarioId,
						responseId = responseId,
					})
				end
				if lastSnapshot ~= nil then
					apply(lastSnapshot)
				end
			end)
		end
	end
	gui.alarm.Size = UDim2.new(1, -16, 0, math.max(y, 8))
end

local function showTutorialPage()
	local pages = Config.Tutorial
	local page = pages[gui.pageIndex]
	if page == nil then
		gui.tutorial.Visible = false
		cardOpen = false
		return
	end
	gui.tutorialTitle.Text = page.Title
	gui.tutorialBody.Text = page.Body
	gui.tutorialCount.Text = string.format("%d / %d", gui.pageIndex, #pages)
	gui.tutorialNext.Text = if gui.pageIndex >= #pages then "Close" else "Next"
end

local function closeTutorial()
	cardOpen = false
	gui.tutorial.Visible = false
	if not dismissedSent and dismissEvent ~= nil then
		dismissedSent = true
		dismissEvent:FireServer()
	end
end

local function phaseCopy(snapshot: any): string
	local simple = snapshot.simpleHud == true
	if snapshot.phase == "DayAhead" then
		if simple then
			return "DAY-AHEAD  ·  Pick how hard to run in each part of the day. This plan already follows the forecast."
		end
		return "DAY-AHEAD  ·  The four parts of the day are filled in. Run that plan, or open advanced bidding for each hour."
	end
	if snapshot.phase == "RealTime" then
		if simple then
			return string.format(
				"REAL-TIME  ·  Hour %d of %d. Profit is the price times your megawatts, minus fuel.",
				snapshot.hourIndex,
				snapshot.marketHours
			)
		end
		return string.format(
			"REAL-TIME  ·  Hour %d of %d is clearing now. Profit this hour is price × actual MW, minus fuel. Past hours are locked.",
			snapshot.hourIndex,
			snapshot.marketHours
		)
	end
	if snapshot.phase == "Summary" then
		return "MARKET DAY COMPLETE  ·  Next day-ahead starts when the timer ends."
	end
	return "Starting the market day."
end

local advancedOpen = false
local chosenLevels: { [string]: string } = {}

local function sendPlan()
	if setEvent == nil or lastSnapshot == nil then
		return
	end
	local levels: { [string]: string } = {}
	for _, block in PlantModel.blocks() do
		local chosen = chosenLevels[block.id]
		if chosen == nil or PlantModel.levelMW(chosen) == nil then
			chosen = PlantModel.inferBlockLevel(schedule, block.firstHour, block.lastHour)
		end
		levels[block.id] = chosen
	end
	setEvent:FireServer({
		kind = "blocks",
		levels = levels,
	})
end

local function paintPlan(snapshot: any)
	for _, block in PlantModel.blocks() do
		local inferred = PlantModel.inferBlockLevel(schedule, block.firstHour, block.lastHour)
		local chosen = chosenLevels[block.id]
		local chosenMW = if chosen ~= nil then PlantModel.levelMW(chosen) else nil
		local matches = chosenMW ~= nil
		local sawEditable = false
		for hour = block.firstHour, block.lastHour do
			if not isLocked(snapshot, hour) then
				sawEditable = true
				if schedule[hour] ~= chosenMW then
					matches = false
				end
			end
		end
		if not matches or not sawEditable then
			chosen = inferred
		end
		chosenLevels[block.id] = chosen
		local priceSum = 0
		local priceCount = 0
		local locked = true
		for hour = block.firstHour, block.lastHour do
			priceSum = priceSum + (snapshot.forecast[hour] or 0)
			priceCount = priceCount + 1
			if not isLocked(snapshot, hour) then
				locked = false
			end
		end
		local forecastLabel = gui.blockForecast[block.id]
		if forecastLabel then
			local average = if priceCount > 0 then priceSum / priceCount else 0
			forecastLabel.Text = block.hint .. "  ·  forecast about " .. Format.price(average)
		end
		local buttons = gui.blockButtons[block.id]
		if buttons then
			for _, levelId in PlantModel.levelOrder() do
				local pill = buttons[levelId]
				if pill then
					local on = levelId == chosen
					pill.BackgroundColor3 = if on then COLOR.amber else COLOR.raised
					pill.TextColor3 = if on then COLOR.ink else COLOR.text
					pill.Active = not locked
					pill.AutoButtonColor = not locked
					pill.TextTransparency = if locked then 0.45 else 0
				end
			end
		end
	end
	if snapshot.phase == "DayAhead" then
		gui.runPlan.Text = "Run this plan"
	elseif snapshot.phase == "RealTime" then
		gui.runPlan.Text = "Update remaining hours"
	else
		gui.runPlan.Text = "Offers are closed"
	end
	local canRun = snapshot.phase == "DayAhead" or snapshot.phase == "RealTime"
	gui.runPlan.Active = canRun
	gui.runPlan.AutoButtonColor = canRun
	gui.runPlan.BackgroundTransparency = if canRun then 0 else 0.4
end

apply = function(raw: any)
	if typeof(raw) ~= "table" or typeof(raw.phase) ~= "string" then
		return
	end
	if typeof(raw.forecast) ~= "table" or typeof(raw.actual) ~= "table" or typeof(raw.schedule) ~= "table" then
		return
	end
	local snapshot = raw
	lastSnapshot = snapshot
	for hour = 1, HOURS do
		local mw = 0
		if typeof(snapshot.schedule) == "table" and typeof(snapshot.schedule[hour]) == "number" then
			mw = snapshot.schedule[hour]
		end
		schedule[hour] = mw
	end

	gui.waiting.Visible = false
	gui.phase.Text = phaseCopy(snapshot)
	gui.dayClock.Text = Format.clock(snapshot.roundSecondsLeft or 0)
	local phaseLabel = "THIS HOUR"
	if snapshot.phase == "DayAhead" then
		phaseLabel = "WINDOW"
	elseif snapshot.phase == "Summary" then
		phaseLabel = "NEXT DAY"
	end
	gui.phaseClock.Text = string.format("%s  %s", Format.clock(snapshot.phaseSecondsLeft or 0), phaseLabel)
	local scale = snapshot.timeScale or 1
	gui.scaleLabel.Visible = snapshot.debug == true and scale > 1.01
	gui.scaleLabel.Text = string.format("DEBUG %g×", scale)

	local simple = snapshot.simpleHud == true
	gui.mascotFrame.Visible = not simple
	gui.mascot.Text = if typeof(snapshot.mascotText) == "string" then snapshot.mascotText else Config.Ui.MascotCalm
	gui.mascotFrame.BackgroundColor3 = if snapshot.mascot == "alert" then COLOR.redDeep else COLOR.calm

	gui.supporter.Visible = snapshot.supporter == true

	local profit = snapshot.profit or 0
	gui.profit.Text = Format.money(profit)
	gui.profit.TextColor3 = if profit >= 0 then COLOR.green else COLOR.red
	if snapshot.bestProfit ~= nil and snapshot.bestProfit >= 0 then
		gui.best.Text = "Personal best  " .. Format.money(snapshot.bestProfit)
	else
		gui.best.Text = "No personal best yet"
	end
	if snapshot.hasClearedHour then
		local last = snapshot.lastProfit or 0
		gui.lastHour.Text = string.format(
			"Last hour  %s    revenue %s    fuel %s",
			Format.deltaMoney(last),
			Format.money(snapshot.lastRevenue or 0),
			Format.money(snapshot.lastFuel or 0)
		)
		gui.lastHour.TextColor3 = if last >= 0 then COLOR.green else COLOR.red
	else
		gui.lastHour.Text = "No hour has cleared yet. Fuel is not burning."
		gui.lastHour.TextColor3 = COLOR.muted
	end

	gui.output.Text = Format.mw(snapshot.outputMW or 0)
	gui.split.Text = string.format("GT %.0f   ·   ST %.0f", snapshot.gtMW or 0, snapshot.stMW or 0)
	if (snapshot.heatRate or 0) > 0 then
		gui.heat.Text = "Heat rate  " .. Format.grouped(snapshot.heatRate) .. " Btu/kWh"
	else
		gui.heat.Text = "Heat rate  —"
	end

	gui.priceCaption.Text = if snapshot.priceIsActual then "REAL-TIME PRICE" else "DAY-AHEAD FORECAST"
	gui.price.Text = Format.price(snapshot.price or 0)
	gui.price.TextColor3 = if snapshot.priceSpiked then COLOR.amber else COLOR.text
	gui.spike.Visible = snapshot.priceSpiked == true
	gui.ambient.Text = string.format("%d°F ambient", math.floor((snapshot.ambientF or 0) + 0.5))
	gui.split.Visible = not simple
	gui.heat.Visible = not simple
	gui.lastHour.Visible = not simple
	gui.best.Visible = not simple
	gui.ambient.Visible = not simple
	gui.status.Visible = not simple
	gui.meter.Size = UDim2.new(1, 0, 0, if simple then 158 else 206)

	gui.status.Text = if typeof(snapshot.statusLine) == "string" then snapshot.statusLine else ""

	local notice = if typeof(snapshot.notice) == "string" then snapshot.notice else ""
	gui.notice.Visible = notice ~= ""
	gui.notice.Text = "  " .. notice

	local alarms = if typeof(snapshot.alarms) == "table" then snapshot.alarms else {}
	rebuildAlarms(alarms)
	paintCells(snapshot)
	refreshEditor(snapshot)

	local offerHint = "Day-ahead: lock MW against the forecast. Real-time will pay the actual price."
	if snapshot.phase == "RealTime" then
		offerHint =
			"Real-time: this hour pays actual price × MW, minus fuel. Edits apply to hours that have not cleared."
	elseif snapshot.phase == "Summary" then
		offerHint = "Offers are closed until the next day-ahead window."
	end
	gui.offerHint.Text = offerHint
	paintPlan(snapshot)

	local showPlan = snapshot.phase == "DayAhead" or (snapshot.phase == "RealTime" and not simple)
	gui.plan.Visible = showPlan
	local advancedUnlocked = snapshot.advancedUnlocked == true
	gui.advancedToggle.Visible = advancedUnlocked
	gui.advancedHint.Visible = advancedUnlocked and not advancedOpen
	gui.offers.Visible = advancedUnlocked and advancedOpen
	gui.advancedToggle.Text = if advancedOpen then "Hide hourly grid" else "Advanced bidding"

	gui.debugRow.Visible = snapshot.debug == true

	if snapshot.tutorial == true and not autoOpened and snapshot.phase ~= "Summary" then
		autoOpened = true
		cardOpen = true
		gui.pageIndex = 1
		showTutorialPage()
	end
	gui.tutorial.Visible = cardOpen and snapshot.phase ~= "Summary"

	hud = HudPolicy.reduce(hud, { kind = "phase", phase = snapshot.phase })
	gui.summaryProfit.Text = Format.money(profit)
	gui.summaryProfit.TextColor3 = if profit >= 0 then COLOR.green else COLOR.red
	gui.summaryDetail.Text = string.format(
		"Revenue %s    ·    Fuel %s",
		Format.money(snapshot.revenueTotal or 0),
		Format.money(snapshot.fuelTotal or 0)
	)
	gui.summaryNote.Text = if typeof(snapshot.leaderboardNote) == "string" then snapshot.leaderboardNote else ""
	gui.summaryTimer.Text = "Next day-ahead in  " .. Format.clock(snapshot.phaseSecondsLeft or 0)
	gui.compactProfit.Text = Format.money(profit)
	gui.compactProfit.TextColor3 = if profit >= 0 then COLOR.green else COLOR.red
	gui.compactOutput.Text = Format.mw(snapshot.outputMW or 0)
	gui.compactPrice.Text = Format.price(snapshot.price or 0)
	gui.compactClock.Text = Format.clock(snapshot.roundSecondsLeft or 0)
	refreshOverlay()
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
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.Parent = playerGui
	gui.screen = screen

	local root = Instance.new("Frame")
	root.Name = "Root"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.Active = false
	root.Parent = screen
	gui.root = root

	local compact = Instance.new("Frame")
	compact.Name = "CompactHud"
	compact.BackgroundColor3 = COLOR.panel
	compact.BorderSizePixel = 0
	compact.Active = false
	compact.Visible = false
	compact.Parent = root
	corner(compact, 10)
	stroke(compact, COLOR.line)
	gui.compact = compact
	gui.compactProfit = label(compact, "$0", 20, COLOR.green, Enum.Font.GothamBold)
	gui.compactProfit.Position = UDim2.fromOffset(10, 0)
	gui.compactProfit.Size = UDim2.new(0.3, -8, 1, 0)
	gui.compactOutput = label(compact, "0 MW", 16, COLOR.text, Enum.Font.GothamBold)
	gui.compactOutput.Position = UDim2.fromScale(0.3, 0)
	gui.compactOutput.Size = UDim2.fromScale(0.18, 1)
	gui.compactPrice = label(compact, "$0.00", 16, COLOR.text, Enum.Font.GothamMedium)
	gui.compactPrice.Position = UDim2.fromScale(0.48, 0)
	gui.compactPrice.Size = UDim2.fromScale(0.2, 1)
	gui.compactClock = label(compact, "15:00", 16, COLOR.amber, Enum.Font.GothamBold)
	gui.compactClock.Position = UDim2.fromScale(0.68, 0)
	gui.compactClock.Size = UDim2.fromScale(0.14, 1)
	gui.compactClock.TextXAlignment = Enum.TextXAlignment.Right
	local hmiButton = button(compact, "HMI", 52)
	hmiButton.AnchorPoint = Vector2.new(1, 0.5)
	hmiButton.Position = UDim2.new(1, -8, 0.5, 0)
	hmiButton.MouseButton1Click:Connect(togglePanel)

	local header = Instance.new("Frame")
	header.BackgroundColor3 = COLOR.panel
	header.BorderSizePixel = 0
	header.Active = false
	header.Parent = root
	corner(header, 10)
	stroke(header, COLOR.line)
	gui.header = header

	local left = Instance.new("Frame")
	left.BackgroundTransparency = 1
	left.Position = UDim2.fromOffset(12, 8)
	left.Size = UDim2.new(0.46, -12, 1, -16)
	left.Parent = header

	local title = label(left, string.upper(Config.GameName), 20, COLOR.text, Enum.Font.GothamBold)
	title.Size = UDim2.new(1, -130, 0, 26)

	local chip = Instance.new("Frame")
	chip.BackgroundColor3 = COLOR.amber
	chip.Position = UDim2.new(1, -120, 0, 2)
	chip.Size = UDim2.fromOffset(118, 22)
	chip.Parent = left
	corner(chip, 5)
	local chipText = label(chip, Config.Ui.EarlyAccessLabel, 12, COLOR.ink, Enum.Font.GothamBold)
	chipText.Size = UDim2.fromScale(1, 1)
	chipText.TextXAlignment = Enum.TextXAlignment.Center

	local subtitle = label(left, Config.GameSubtitle, 14, COLOR.muted, Enum.Font.Gotham)
	subtitle.Position = UDim2.fromOffset(0, 28)
	subtitle.Size = UDim2.new(1, -120, 0, 18)

	local help = button(left, "How to play", 110)
	help.Position = UDim2.fromOffset(0, 48)
	help.BackgroundColor3 = COLOR.amber
	help.TextColor3 = COLOR.ink
	help.MouseButton1Click:Connect(function()
		cardOpen = true
		gui.pageIndex = 1
		showTutorialPage()
		gui.tutorial.Visible = lastSnapshot == nil or lastSnapshot.phase ~= "Summary"
	end)

	local supporter =
		label(left, "★ " .. Config.Ui.SupporterLabel .. "  ·  cosmetic", 12, COLOR.amber, Enum.Font.GothamBold)
	supporter.Position = UDim2.fromOffset(120, 48)
	supporter.Size = UDim2.new(1, -120, 0, 28)
	supporter.Visible = false
	gui.supporter = supporter

	local mascotFrame = Instance.new("Frame")
	mascotFrame.BackgroundColor3 = COLOR.calm
	mascotFrame.Position = UDim2.new(0.48, 0, 0, 8)
	mascotFrame.Size = UDim2.new(0.26, -8, 1, -16)
	mascotFrame.Parent = header
	corner(mascotFrame, 8)
	gui.mascotFrame = mascotFrame
	local mascot = label(mascotFrame, Config.Ui.MascotCalm, 14, COLOR.text, Enum.Font.GothamMedium)
	mascot.Size = UDim2.new(1, -12, 1, 0)
	mascot.Position = UDim2.fromOffset(6, 0)
	mascot.TextWrapped = true
	mascot.TextXAlignment = Enum.TextXAlignment.Center
	gui.mascot = mascot

	local timerFrame = Instance.new("Frame")
	timerFrame.BackgroundTransparency = 1
	timerFrame.Position = UDim2.new(0.74, 0, 0, 6)
	timerFrame.Size = UDim2.new(0.26, -10, 1, -12)
	timerFrame.Parent = header
	gui.dayClock = label(timerFrame, "15:00", 28, COLOR.amber, Enum.Font.GothamBold)
	gui.dayClock.Size = UDim2.new(1, 0, 0, 32)
	gui.dayClock.TextXAlignment = Enum.TextXAlignment.Right
	local dayCaption = label(timerFrame, "DAY LEFT", 11, COLOR.muted, Enum.Font.GothamBold)
	dayCaption.Position = UDim2.fromOffset(0, 30)
	dayCaption.Size = UDim2.new(1, 0, 0, 14)
	dayCaption.TextXAlignment = Enum.TextXAlignment.Right
	gui.phaseClock = label(timerFrame, "1:30 WINDOW", 14, COLOR.text, Enum.Font.GothamMedium)
	gui.phaseClock.Position = UDim2.fromOffset(0, 46)
	gui.phaseClock.Size = UDim2.new(1, 0, 0, 18)
	gui.phaseClock.TextXAlignment = Enum.TextXAlignment.Right
	gui.scaleLabel = label(timerFrame, "", 12, COLOR.amber, Enum.Font.GothamBold)
	gui.scaleLabel.Position = UDim2.fromOffset(0, 0)
	gui.scaleLabel.Size = UDim2.fromOffset(80, 16)
	gui.scaleLabel.Visible = false

	local phaseBar = label(root, "", 15, COLOR.text, Enum.Font.GothamMedium)
	phaseBar.BackgroundColor3 = Color3.fromRGB(36, 44, 62)
	phaseBar.BackgroundTransparency = 0
	phaseBar.TextWrapped = true
	phaseBar.TextXAlignment = Enum.TextXAlignment.Left
	phaseBar.Active = false
	phaseBar.TextYAlignment = Enum.TextYAlignment.Center
	local phasePad = Instance.new("UIPadding")
	phasePad.PaddingLeft = UDim.new(0, 12)
	phasePad.PaddingRight = UDim.new(0, 80)
	phasePad.Parent = phaseBar
	corner(phaseBar, 8)
	gui.phase = phaseBar
	local closePanel = button(phaseBar, "Close", 64)
	closePanel.AnchorPoint = Vector2.new(1, 0.5)
	closePanel.Position = UDim2.new(1, -8, 0.5, 0)
	closePanel.ZIndex = 2
	closePanel.MouseButton1Click:Connect(function()
		hud = HudPolicy.reduce(hud, { kind = "close" })
		refreshOverlay()
	end)

	local notice = label(root, "", 14, COLOR.amber, Enum.Font.GothamMedium)
	notice.BackgroundColor3 = Color3.fromRGB(48, 36, 16)
	notice.BackgroundTransparency = 0
	notice.Visible = false
	notice.Active = false
	notice.TextTruncate = Enum.TextTruncate.AtEnd
	corner(notice, 6)
	gui.notice = notice

	local alarm = Instance.new("Frame")
	alarm.BackgroundColor3 = COLOR.redDeep
	alarm.BorderSizePixel = 0
	alarm.Visible = false
	alarm.Active = false
	alarm.Parent = root
	corner(alarm, 8)
	gui.alarm = alarm

	local alarmChip = button(root, "Alarm", 72)
	alarmChip.Visible = false
	alarmChip.BackgroundColor3 = COLOR.redDeep
	alarmChip.TextColor3 = COLOR.text
	alarmChip.MouseButton1Click:Connect(function()
		alarmMinimizedSig = ""
		if lastSnapshot ~= nil then
			apply(lastSnapshot)
		end
	end)
	gui.alarmChip = alarmChip

	local scroll = Instance.new("ScrollingFrame")
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 6
	scroll.ScrollBarImageColor3 = COLOR.line
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	scroll.Active = false
	scroll.Visible = false
	scroll.Parent = root
	gui.scroll = scroll

	local content = Instance.new("Frame")
	content.BackgroundTransparency = 1
	content.Size = UDim2.new(1, -4, 0, 0)
	content.AutomaticSize = Enum.AutomaticSize.Y
	content.Parent = scroll
	local contentLayout = Instance.new("UIListLayout")
	contentLayout.Padding = UDim.new(0, 10)
	contentLayout.SortOrder = Enum.SortOrder.LayoutOrder
	contentLayout.Parent = content

	local meter = Instance.new("Frame")
	meter.BackgroundColor3 = COLOR.panel
	meter.Size = UDim2.new(1, 0, 0, 206)
	meter.LayoutOrder = 1
	meter.Parent = content
	gui.meter = meter
	corner(meter, 10)
	stroke(meter, COLOR.line)

	local function column(xScale: number, widthScale: number): Frame
		local frame = Instance.new("Frame")
		frame.BackgroundTransparency = 1
		frame.Position = UDim2.new(xScale, 12, 0, 10)
		frame.Size = UDim2.new(widthScale, -18, 0, 148)
		frame.Parent = meter
		return frame
	end

	local profitCol = column(0, 0.42)
	label(profitCol, "MARKET-DAY PROFIT", 12, COLOR.muted, Enum.Font.GothamBold).Size = UDim2.new(1, 0, 0, 16)
	gui.profit = label(profitCol, "$0", 40, COLOR.green, Enum.Font.GothamBold)
	gui.profit.Position = UDim2.fromOffset(0, 18)
	gui.profit.Size = UDim2.new(1, 0, 0, 48)
	gui.lastHour = label(profitCol, "No hour has cleared yet. Fuel is not burning.", 13, COLOR.muted, Enum.Font.Gotham)
	gui.lastHour.Position = UDim2.fromOffset(0, 70)
	gui.lastHour.Size = UDim2.new(1, 0, 0, 36)
	gui.lastHour.TextWrapped = true
	gui.lastHour.TextYAlignment = Enum.TextYAlignment.Top
	gui.best = label(profitCol, "No personal best yet", 13, COLOR.muted, Enum.Font.Gotham)
	gui.best.Position = UDim2.fromOffset(0, 112)
	gui.best.Size = UDim2.new(1, 0, 0, 20)

	local outputCol = column(0.42, 0.28)
	label(outputCol, "CURRENT OUTPUT", 12, COLOR.muted, Enum.Font.GothamBold).Size = UDim2.new(1, 0, 0, 16)
	gui.output = label(outputCol, "0 MW", 32, COLOR.text, Enum.Font.GothamBold)
	gui.output.Position = UDim2.fromOffset(0, 22)
	gui.output.Size = UDim2.new(1, 0, 0, 40)
	gui.split = label(outputCol, "GT 0   ·   ST 0", 14, COLOR.text, Enum.Font.Gotham)
	gui.split.Position = UDim2.fromOffset(0, 66)
	gui.split.Size = UDim2.new(1, 0, 0, 20)
	gui.heat = label(outputCol, "Heat rate  —", 13, COLOR.muted, Enum.Font.Gotham)
	gui.heat.Position = UDim2.fromOffset(0, 90)
	gui.heat.Size = UDim2.new(1, 0, 0, 20)

	local priceCol = column(0.70, 0.30)
	gui.priceCaption = label(priceCol, "DAY-AHEAD FORECAST", 12, COLOR.muted, Enum.Font.GothamBold)
	gui.priceCaption.Size = UDim2.new(1, 0, 0, 16)
	gui.price = label(priceCol, "$0.00", 32, COLOR.text, Enum.Font.GothamBold)
	gui.price.Position = UDim2.fromOffset(0, 22)
	gui.price.Size = UDim2.new(1, 0, 0, 40)
	local per = label(priceCol, "per MWh", 14, COLOR.muted, Enum.Font.Gotham)
	per.Position = UDim2.fromOffset(0, 64)
	per.Size = UDim2.new(1, 0, 0, 18)
	gui.spike = label(priceCol, "PRICE SPIKE", 13, COLOR.amber, Enum.Font.GothamBold)
	gui.spike.Position = UDim2.fromOffset(0, 84)
	gui.spike.Size = UDim2.new(1, 0, 0, 16)
	gui.spike.Visible = false
	gui.ambient = label(priceCol, "72°F ambient", 13, COLOR.muted, Enum.Font.Gotham)
	gui.ambient.Position = UDim2.fromOffset(0, 104)
	gui.ambient.Size = UDim2.new(1, 0, 0, 18)

	gui.status = label(meter, "", 14, COLOR.text, Enum.Font.Gotham)
	gui.status.Position = UDim2.fromOffset(12, 162)
	gui.status.Size = UDim2.new(1, -24, 0, 36)
	gui.status.TextWrapped = true
	gui.status.TextYAlignment = Enum.TextYAlignment.Top

	local plan = Instance.new("Frame")
	plan.Name = "DayPlan"
	plan.BackgroundColor3 = COLOR.panel
	plan.Size = UDim2.fromScale(1, 0)
	plan.AutomaticSize = Enum.AutomaticSize.Y
	plan.LayoutOrder = 2
	plan.Parent = content
	corner(plan, 10)
	stroke(plan, COLOR.line)
	gui.plan = plan
	local planLayout = Instance.new("UIListLayout")
	planLayout.Padding = UDim.new(0, 8)
	planLayout.SortOrder = Enum.SortOrder.LayoutOrder
	planLayout.Parent = plan
	local planPad = Instance.new("UIPadding")
	planPad.PaddingTop = UDim.new(0, 12)
	planPad.PaddingBottom = UDim.new(0, 12)
	planPad.PaddingLeft = UDim.new(0, 12)
	planPad.PaddingRight = UDim.new(0, 12)
	planPad.Parent = plan

	local titleRow = Instance.new("Frame")
	titleRow.BackgroundTransparency = 1
	titleRow.Size = UDim2.new(1, 0, 0, 22)
	titleRow.LayoutOrder = 1
	titleRow.Parent = plan
	local planTitle = label(titleRow, "Today's plan", 18, COLOR.text, Enum.Font.GothamBold)
	planTitle.Size = UDim2.fromScale(0.38, 1)
	local outputLevel = label(titleRow, "OUTPUT LEVEL", 12, COLOR.muted, Enum.Font.GothamBold)
	outputLevel.Position = UDim2.fromScale(0.38, 0)
	outputLevel.Size = UDim2.fromScale(0.62, 1)
	outputLevel.TextXAlignment = Enum.TextXAlignment.Right
	local planHint = label(
		plan,
		"Four parts of the day. Off, Low, Medium, or Max. Press Run this plan when it looks right.",
		14,
		COLOR.muted,
		Enum.Font.Gotham
	)
	planHint.Size = UDim2.new(1, 0, 0, 36)
	planHint.TextWrapped = true
	planHint.LayoutOrder = 2

	gui.blockButtons = {}
	gui.blockForecast = {}
	local order = 3
	for _, block in PlantModel.blocks() do
		local row = Instance.new("Frame")
		row.BackgroundTransparency = 1
		row.Size = UDim2.new(1, 0, 0, 64)
		row.LayoutOrder = order
		row.Parent = plan
		order = order + 1

		local nameLabel = label(row, block.name, 16, COLOR.text, Enum.Font.GothamBold)
		nameLabel.Size = UDim2.new(0.38, -6, 0, 24)
		local forecastLabel = label(row, block.hint, 13, COLOR.muted, Enum.Font.Gotham)
		forecastLabel.Position = UDim2.fromOffset(0, 26)
		forecastLabel.Size = UDim2.new(0.38, -6, 0, 20)
		forecastLabel.TextTruncate = Enum.TextTruncate.AtEnd
		gui.blockForecast[block.id] = forecastLabel

		local pills = Instance.new("Frame")
		pills.BackgroundTransparency = 1
		pills.Position = UDim2.fromScale(0.38, 0.5)
		pills.AnchorPoint = Vector2.new(0, 0.5)
		pills.Size = UDim2.fromScale(0.62, 0.56)
		pills.Parent = row
		local pillLayout = Instance.new("UIListLayout")
		pillLayout.FillDirection = Enum.FillDirection.Horizontal
		pillLayout.Padding = UDim.new(0, 6)
		pillLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
		pillLayout.VerticalAlignment = Enum.VerticalAlignment.Center
		pillLayout.Parent = pills

		gui.blockButtons[block.id] = {}
		for _, levelId in PlantModel.levelOrder() do
			local pill = button(pills, levelId, 72)
			pill.Size = UDim2.new(0.25, -5, 1, 0)
			pill.TextSize = 13
			pill.TextTruncate = Enum.TextTruncate.AtEnd
			gui.blockButtons[block.id][levelId] = pill
			local capturedBlock = block
			local capturedLevel = levelId
			pill.MouseButton1Click:Connect(function()
				if lastSnapshot == nil then
					return
				end
				local mw = PlantModel.levelMW(capturedLevel)
				if mw == nil then
					return
				end
				local changed = false
				for hour = capturedBlock.firstHour, capturedBlock.lastHour do
					if not isLocked(lastSnapshot, hour) then
						schedule[hour] = mw
						changed = true
					end
				end
				if not changed then
					return
				end
				chosenLevels[capturedBlock.id] = capturedLevel
				paintPlan(lastSnapshot)
				paintCells(lastSnapshot)
				sendPlan()
			end)
		end
	end

	local runPlan = Instance.new("TextButton")
	runPlan.Size = UDim2.new(1, 0, 0, 48)
	runPlan.BackgroundColor3 = COLOR.amber
	runPlan.Font = Enum.Font.GothamBold
	runPlan.TextSize = 20
	runPlan.TextColor3 = COLOR.ink
	runPlan.Text = "Run this plan"
	runPlan.AutoButtonColor = true
	runPlan.LayoutOrder = order
	runPlan.Parent = plan
	corner(runPlan, 8)
	gui.runPlan = runPlan
	runPlan.MouseButton1Click:Connect(function()
		sendPlan()
		hud = HudPolicy.reduce(hud, { kind = "runPlan" })
		refreshOverlay()
	end)
	order = order + 1

	local advancedToggle = button(plan, "Advanced bidding", 180)
	advancedToggle.LayoutOrder = order
	advancedToggle.Visible = false
	gui.advancedToggle = advancedToggle
	advancedToggle.MouseButton1Click:Connect(function()
		if lastSnapshot == nil or lastSnapshot.advancedUnlocked ~= true then
			return
		end
		advancedOpen = not advancedOpen
		apply(lastSnapshot)
	end)
	order = order + 1

	local advancedHint =
		label(plan, "You finished a day. Hour-by-hour offers are optional.", 13, COLOR.muted, Enum.Font.Gotham)
	advancedHint.Size = UDim2.new(1, 0, 0, 18)
	advancedHint.LayoutOrder = order
	advancedHint.Visible = false
	gui.advancedHint = advancedHint

	local offers = Instance.new("Frame")
	offers.Name = "AdvancedOffers"
	offers.BackgroundColor3 = COLOR.panel
	offers.Size = UDim2.fromScale(1, 0)
	offers.AutomaticSize = Enum.AutomaticSize.Y
	offers.LayoutOrder = 3
	offers.Visible = false
	offers.Parent = content
	gui.offers = offers
	corner(offers, 10)
	stroke(offers, COLOR.line)
	local offersLayout = Instance.new("UIListLayout")
	offersLayout.Padding = UDim.new(0, 8)
	offersLayout.SortOrder = Enum.SortOrder.LayoutOrder
	offersLayout.Parent = offers
	local offersPad = Instance.new("UIPadding")
	offersPad.PaddingTop = UDim.new(0, 12)
	offersPad.PaddingBottom = UDim.new(0, 12)
	offersPad.PaddingLeft = UDim.new(0, 12)
	offersPad.PaddingRight = UDim.new(0, 12)
	offersPad.Parent = offers

	local offerTitle = label(offers, "Hourly MW offers", 18, COLOR.text, Enum.Font.GothamBold)
	offerTitle.Size = UDim2.new(1, 0, 0, 24)
	offerTitle.LayoutOrder = 1
	gui.offerHint = label(offers, "", 14, COLOR.muted, Enum.Font.Gotham)
	gui.offerHint.Size = UDim2.new(1, 0, 0, 36)
	gui.offerHint.TextWrapped = true
	gui.offerHint.LayoutOrder = 2

	local presets = Instance.new("Frame")
	presets.BackgroundTransparency = 1
	presets.Size = UDim2.new(1, 0, 0, 30)
	presets.LayoutOrder = 3
	presets.Parent = offers
	local presetLayout = Instance.new("UIListLayout")
	presetLayout.FillDirection = Enum.FillDirection.Horizontal
	presetLayout.Padding = UDim.new(0, 8)
	presetLayout.Parent = presets
	local function addPreset(text: string, id: string)
		local preset = button(presets, text, 132)
		preset.MouseButton1Click:Connect(function()
			if setEvent == nil then
				return
			end
			setEvent:FireServer({ kind = "preset", preset = id })
		end)
	end
	addPreset("Recommended", "Recommended")
	addPreset("Full load", "FullLoad")
	addPreset("Eco", "Eco")
	addPreset("Off overnight", "OfflineOvernight")

	local grid = Instance.new("Frame")
	grid.BackgroundTransparency = 1
	grid.Size = UDim2.fromScale(1, 0)
	grid.LayoutOrder = 4
	grid.Parent = offers
	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellSize = UDim2.fromOffset(104, 84)
	gridLayout.CellPadding = UDim2.fromOffset(6, 6)
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = grid
	gridLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
		grid.Size = UDim2.new(1, 0, 0, gridLayout.AbsoluteContentSize.Y)
	end)

	gui.cells = {}
	for hour = 1, HOURS do
		local cellButton = Instance.new("TextButton")
		cellButton.Name = string.format("Hour%02d", hour)
		cellButton.BackgroundColor3 = COLOR.panel
		cellButton.Text = ""
		cellButton.AutoButtonColor = true
		cellButton.LayoutOrder = hour
		cellButton.Parent = grid
		corner(cellButton, 8)
		local cellStroke = stroke(cellButton, COLOR.line)
		local nameLabel = label(cellButton, Format.hourName(hour), 12, COLOR.muted, Enum.Font.GothamBold)
		nameLabel.Position = UDim2.fromOffset(8, 4)
		nameLabel.Size = UDim2.new(1, -12, 0, 16)
		local mwLabel = label(cellButton, "0", 20, COLOR.text, Enum.Font.GothamBold)
		mwLabel.Position = UDim2.fromOffset(8, 22)
		mwLabel.Size = UDim2.new(1, -12, 0, 28)
		local priceLabel = label(cellButton, "$0.00", 13, COLOR.muted, Enum.Font.Gotham)
		priceLabel.Position = UDim2.fromOffset(8, 54)
		priceLabel.Size = UDim2.new(1, -12, 0, 18)
		gui.cells[hour] = {
			button = cellButton,
			nameLabel = nameLabel,
			mwLabel = mwLabel,
			priceLabel = priceLabel,
			stroke = cellStroke,
		}
		local captured = hour
		cellButton.MouseButton1Click:Connect(function()
			selectedHour = captured
			if lastSnapshot then
				paintCells(lastSnapshot)
				refreshEditor(lastSnapshot)
			end
		end)
	end
	grid.Size = UDim2.new(1, 0, 0, gridLayout.AbsoluteContentSize.Y)

	local editor = Instance.new("Frame")
	editor.BackgroundTransparency = 1
	editor.Size = UDim2.new(1, 0, 0, 78)
	editor.LayoutOrder = 5
	editor.Parent = offers
	local editorTitleRow = Instance.new("Frame")
	editorTitleRow.BackgroundTransparency = 1
	editorTitleRow.Size = UDim2.new(1, 0, 0, 18)
	editorTitleRow.Parent = editor
	gui.editorTitle = label(editorTitleRow, "Hour offer", 14, COLOR.text, Enum.Font.GothamBold)
	gui.editorTitle.Size = UDim2.fromScale(0.55, 1)
	local editorLevel = label(editorTitleRow, "OUTPUT LEVEL", 12, COLOR.muted, Enum.Font.GothamBold)
	editorLevel.Position = UDim2.fromScale(0.55, 0)
	editorLevel.Size = UDim2.fromScale(0.45, 1)
	editorLevel.TextXAlignment = Enum.TextXAlignment.Right

	local controls = Instance.new("Frame")
	controls.BackgroundTransparency = 1
	controls.Position = UDim2.fromOffset(0, 22)
	controls.Size = UDim2.new(0.55, -6, 0, 30)
	controls.Parent = editor
	local controlLayout = Instance.new("UIListLayout")
	controlLayout.FillDirection = Enum.FillDirection.Horizontal
	controlLayout.Padding = UDim.new(0, 6)
	controlLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	controlLayout.Parent = controls

	local levelGroup = Instance.new("Frame")
	levelGroup.BackgroundTransparency = 1
	levelGroup.Position = UDim2.new(0.55, 0, 0, 22)
	levelGroup.Size = UDim2.new(0.45, 0, 0, 30)
	levelGroup.Parent = editor
	local levelLayout = Instance.new("UIListLayout")
	levelLayout.FillDirection = Enum.FillDirection.Horizontal
	levelLayout.Padding = UDim.new(0, 6)
	levelLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	levelLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	levelLayout.Parent = levelGroup

	gui.nudges = {}
	local function addNudge(text: string, delta: number?, special: string?)
		local host = if special then levelGroup else controls
		local nudge = button(host, text, if special then 72 else 44)
		if special then
			nudge.Size = UDim2.new(0.33, -4, 1, 0)
			nudge.TextSize = 13
			nudge.TextTruncate = Enum.TextTruncate.AtEnd
		end
		table.insert(gui.nudges, nudge)
		nudge.MouseButton1Click:Connect(function()
			if special == "zero" then
				sendHour(selectedHour, 0)
			elseif special == "min" then
				sendHour(selectedHour, Config.Plant.MinimumLoadMW)
			elseif special == "full" then
				sendHour(selectedHour, Config.Plant.NameplateMW)
			elseif delta then
				local base = tonumber(gui.offerBox.Text) or schedule[selectedHour] or 0
				sendHour(selectedHour, base + delta)
			end
		end)
	end
	addNudge("−" .. tostring(Config.Ui.OfferStepMW), -Config.Ui.OfferStepMW, nil)
	addNudge("−" .. tostring(Config.Ui.OfferNudgeMW), -Config.Ui.OfferNudgeMW, nil)

	local offerBox = Instance.new("TextBox")
	offerBox.Size = UDim2.fromOffset(72, 28)
	offerBox.BackgroundColor3 = COLOR.bg
	offerBox.Font = Enum.Font.GothamBold
	offerBox.TextSize = 16
	offerBox.TextColor3 = COLOR.text
	offerBox.Text = "0"
	offerBox.ClearTextOnFocus = false
	offerBox.Parent = controls
	corner(offerBox, 6)
	stroke(offerBox, COLOR.line)
	gui.offerBox = offerBox
	offerBox.FocusLost:Connect(function()
		local typed = tonumber(offerBox.Text)
		if typed then
			sendHour(selectedHour, typed)
		elseif lastSnapshot then
			refreshEditor(lastSnapshot)
		end
	end)

	addNudge("+" .. tostring(Config.Ui.OfferNudgeMW), Config.Ui.OfferNudgeMW, nil)
	addNudge("+" .. tostring(Config.Ui.OfferStepMW), Config.Ui.OfferStepMW, nil)
	addNudge("Offline", nil, "zero")
	addNudge("Min", nil, "min")
	addNudge("Full", nil, "full")

	gui.editorHint = label(editor, "", 13, COLOR.muted, Enum.Font.Gotham)
	gui.editorHint.Position = UDim2.fromOffset(0, 56)
	gui.editorHint.Size = UDim2.new(1, 0, 0, 20)
	gui.editorHint.TextTruncate = Enum.TextTruncate.AtEnd

	local debugRow = Instance.new("Frame")
	debugRow.BackgroundTransparency = 1
	debugRow.Size = UDim2.new(1, 0, 0, 30)
	debugRow.Visible = false
	debugRow.LayoutOrder = 6
	debugRow.LayoutOrder = 4
	debugRow.Parent = content
	gui.debugRow = debugRow
	local debugLayout = Instance.new("UIListLayout")
	debugLayout.FillDirection = Enum.FillDirection.Horizontal
	debugLayout.Padding = UDim.new(0, 8)
	debugLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	debugLayout.Parent = debugRow
	local debugLabel = label(debugRow, "STUDIO", 12, COLOR.amber, Enum.Font.GothamBold)
	debugLabel.Size = UDim2.fromOffset(64, 28)
	local function addForce(text: string, id: string)
		local force = button(debugRow, text, 120)
		force.MouseButton1Click:Connect(function()
			if debugEvent == nil then
				return
			end
			debugEvent:FireServer({ scenarioId = id })
		end)
	end
	addForce("Force filter", "CloggedFuelGasFilter")
	addForce("Force heat", "HeatWave")
	addForce("Force trip", "UnitTrip")

	local waiting = label(root, "Bringing the unit online…", 18, COLOR.text, Enum.Font.GothamMedium)
	waiting.AnchorPoint = Vector2.new(0.5, 0.5)
	waiting.Position = UDim2.fromScale(0.5, 0.55)
	waiting.Size = UDim2.fromOffset(360, 40)
	waiting.TextXAlignment = Enum.TextXAlignment.Center
	waiting.ZIndex = 5
	gui.waiting = waiting

	local dimmer = Instance.new("TextButton")
	dimmer.Size = UDim2.fromScale(1, 1)
	dimmer.BackgroundColor3 = Color3.new(0, 0, 0)
	dimmer.BackgroundTransparency = 0.45
	dimmer.Text = ""
	dimmer.AutoButtonColor = false
	dimmer.Visible = false
	dimmer.Active = false
	dimmer.Modal = false
	dimmer.ZIndex = 8
	dimmer.Parent = root
	gui.dimmer = dimmer

	local summary = Instance.new("Frame")
	summary.AnchorPoint = Vector2.new(0.5, 0.5)
	summary.Position = UDim2.fromScale(0.5, 0.5)
	summary.Size = UDim2.fromOffset(460, 280)
	summary.BackgroundColor3 = COLOR.panel
	summary.Visible = false
	summary.Active = false
	summary.ZIndex = 9
	summary.Parent = root
	corner(summary, 12)
	stroke(summary, COLOR.amber)
	gui.summary = summary
	local summaryTitle = label(summary, "MARKET DAY COMPLETE", 14, COLOR.amber, Enum.Font.GothamBold)
	summaryTitle.Position = UDim2.fromOffset(20, 16)
	summaryTitle.Size = UDim2.new(1, -40, 0, 20)
	summaryTitle.ZIndex = 9
	gui.summaryProfit = label(summary, "$0", 42, COLOR.green, Enum.Font.GothamBold)
	gui.summaryProfit.Position = UDim2.fromOffset(20, 44)
	gui.summaryProfit.Size = UDim2.new(1, -40, 0, 52)
	gui.summaryProfit.ZIndex = 9
	gui.summaryDetail = label(summary, "", 16, COLOR.text, Enum.Font.Gotham)
	gui.summaryDetail.Position = UDim2.fromOffset(20, 104)
	gui.summaryDetail.Size = UDim2.new(1, -40, 0, 24)
	gui.summaryDetail.ZIndex = 9
	gui.summaryNote = label(summary, "", 15, COLOR.muted, Enum.Font.Gotham)
	gui.summaryNote.Position = UDim2.fromOffset(20, 140)
	gui.summaryNote.Size = UDim2.new(1, -40, 0, 72)
	gui.summaryNote.TextWrapped = true
	gui.summaryNote.TextYAlignment = Enum.TextYAlignment.Top
	gui.summaryNote.ZIndex = 9
	gui.summaryTimer = label(summary, "", 16, COLOR.amber, Enum.Font.GothamBold)
	gui.summaryTimer.Position = UDim2.fromOffset(20, 216)
	gui.summaryTimer.Size = UDim2.new(1, -40, 0, 24)
	gui.summaryTimer.ZIndex = 9
	summary.Size = UDim2.fromOffset(460, 312)
	local continueDay = button(summary, "Continue", 120)
	continueDay.Position = UDim2.fromOffset(20, 258)
	continueDay.Size = UDim2.fromOffset(140, 32)
	continueDay.BackgroundColor3 = COLOR.amber
	continueDay.TextColor3 = COLOR.ink
	continueDay.ZIndex = 9
	continueDay.MouseButton1Click:Connect(function()
		hud = HudPolicy.reduce(hud, { kind = "dismissSummary" })
		refreshOverlay()
	end)

	local tutorial = Instance.new("Frame")
	tutorial.AnchorPoint = Vector2.new(0.5, 0)
	tutorial.Position = UDim2.new(0.5, 0, 0, 150)
	tutorial.Size = UDim2.fromOffset(440, 168)
	tutorial.BackgroundColor3 = Color3.fromRGB(28, 34, 46)
	tutorial.Visible = false
	tutorial.Active = false
	tutorial.ZIndex = 12
	tutorial.Parent = root
	corner(tutorial, 12)
	stroke(tutorial, COLOR.amber)
	gui.tutorial = tutorial
	gui.pageIndex = 1
	gui.tutorialTitle = label(tutorial, "", 20, COLOR.amber, Enum.Font.GothamBold)
	gui.tutorialTitle.Position = UDim2.fromOffset(16, 12)
	gui.tutorialTitle.Size = UDim2.new(1, -120, 0, 28)
	gui.tutorialTitle.ZIndex = 12
	gui.tutorialCount = label(tutorial, "", 13, COLOR.muted, Enum.Font.Gotham)
	gui.tutorialCount.Position = UDim2.new(1, -90, 0, 16)
	gui.tutorialCount.Size = UDim2.fromOffset(74, 20)
	gui.tutorialCount.TextXAlignment = Enum.TextXAlignment.Right
	gui.tutorialCount.ZIndex = 12
	gui.tutorialBody = label(tutorial, "", 15, COLOR.text, Enum.Font.Gotham)
	gui.tutorialBody.Position = UDim2.fromOffset(16, 46)
	gui.tutorialBody.Size = UDim2.new(1, -32, 0, 64)
	gui.tutorialBody.TextSize = 20
	gui.tutorialBody.TextWrapped = true
	gui.tutorialBody.TextYAlignment = Enum.TextYAlignment.Top
	gui.tutorialBody.ZIndex = 12

	local back = button(tutorial, "Back", 80)
	back.Position = UDim2.fromOffset(16, 122)
	back.ZIndex = 12
	back.MouseButton1Click:Connect(function()
		if gui.pageIndex > 1 then
			gui.pageIndex = gui.pageIndex - 1
			showTutorialPage()
		end
	end)
	local skip = button(tutorial, "Skip", 80)
	skip.Position = UDim2.fromOffset(104, 122)
	skip.ZIndex = 12
	skip.MouseButton1Click:Connect(closeTutorial)
	gui.tutorialNext = button(tutorial, "Next", 90)
	gui.tutorialNext.Position = UDim2.fromOffset(330, 122)
	gui.tutorialNext.BackgroundColor3 = COLOR.amber
	gui.tutorialNext.TextColor3 = COLOR.ink
	gui.tutorialNext.ZIndex = 12
	gui.tutorialNext.MouseButton1Click:Connect(function()
		local pages = Config.Tutorial
		if gui.pageIndex >= #pages then
			closeTutorial()
		else
			gui.pageIndex = gui.pageIndex + 1
			showTutorialPage()
		end
	end)

	placeChrome()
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
		gui.waiting.Text = "The plant systems did not start. Leave and rejoin."
		return
	end
	local state = folder:WaitForChild(Net.State, 10)
	local setRemote = folder:WaitForChild(Net.SetSchedule, 10)
	local responseRemote = folder:WaitForChild(Net.ScenarioResponse, 10)
	local dismissRemote = folder:WaitForChild(Net.DismissTutorial, 10)
	local debugRemote = folder:WaitForChild(Net.DebugForce, 10)
	if
		state == nil
		or setRemote == nil
		or responseRemote == nil
		or dismissRemote == nil
		or debugRemote == nil
		or not state:IsA("RemoteEvent")
		or not setRemote:IsA("RemoteEvent")
		or not responseRemote:IsA("RemoteEvent")
		or not dismissRemote:IsA("RemoteEvent")
		or not debugRemote:IsA("RemoteEvent")
	then
		gui.waiting.Text = "The plant systems did not start. Leave and rejoin."
		return
	end
	setEvent = setRemote
	responseEvent = responseRemote
	dismissEvent = dismissRemote
	debugEvent = debugRemote

	state.OnClientEvent:Connect(function(payload)
		local ok, err = pcall(apply, payload)
		if not ok and not updateWarned then
			updateWarned = true
			warn("[Spark Spread] HMI update failed: " .. tostring(err))
		end
	end)

	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.Keyboard then
			return
		end
		if input.KeyCode == Enum.KeyCode.H or input.KeyCode == Enum.KeyCode.Tab then
			togglePanel()
		end
	end)
end

return Hmi

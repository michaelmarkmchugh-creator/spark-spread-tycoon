--!strict
-- Physical best-day board. Session scores paint immediately so a Studio
-- playtest updates the board even when DataStores are disabled. A successful
-- OrderedDataStore read replaces that with the global list, keeping any
-- higher score from this server so the board does not lag a fresh post.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local function loadModule(parent: Instance, name: string): any
	local child = parent:WaitForChild(name)
	if not child:IsA("ModuleScript") then
		error("[Spark Spread] Missing module " .. name)
	end
	return require(child)
end

local Config = loadModule(ReplicatedStorage:WaitForChild("Shared"), "Config")
local Format = loadModule(ReplicatedStorage:WaitForChild("Shared"), "Format")
local Persistence = loadModule(script.Parent, "Persistence")

local Leaderboard = {}

type Row = {
	userId: number,
	name: string,
	profit: number,
}

local session: { [number]: Row } = {}
local dailySession: { [number]: Row } = {}
local lifeSession: { [number]: Row } = {}
local dailyGlobal: { Row } = {}
local lifeGlobal: { Row } = {}
local nameCache: { [number]: string } = {}
local listFrame: Frame? = nil
local footerLabel: TextLabel? = nil
local emptyLabel: TextLabel? = nil

local function shortName(name: string): string
	if #name > 18 then
		return string.sub(name, 1, 17) .. "…"
	end
	return name
end

local function resolveName(userId: number): string
	local cached = nameCache[userId]
	if cached then
		return cached
	end
	local known = session[userId]
	if known then
		nameCache[userId] = known.name
		return known.name
	end
	local online = Players:GetPlayerByUserId(userId)
	if online then
		nameCache[userId] = online.DisplayName
		return online.DisplayName
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	if ok and typeof(name) == "string" and name ~= "" then
		nameCache[userId] = name
		return name
	end
	return "Player " .. tostring(userId)
end

local function sessionRows(): { Row }
	local list = {}
	for _, row in session do
		table.insert(list, row)
	end
	return list
end

local function merge(globalRows: { Row }, localRows: { Row }): { Row }
	local byId: { [number]: Row } = {}
	for _, row in globalRows do
		byId[row.userId] = row
	end
	for _, row in localRows do
		local existing = byId[row.userId]
		if existing == nil or row.profit > existing.profit then
			byId[row.userId] = row
		end
	end
	local list = {}
	for _, row in byId do
		table.insert(list, row)
	end
	return list
end

local function sortRows(rows: { Row }): { Row }
	table.sort(rows, function(a, b)
		if a.profit == b.profit then
			return a.name < b.name
		end
		return a.profit > b.profit
	end)
	return rows
end

local function render(rows: { Row }, footerText: string)
	local list = listFrame
	local footer = footerLabel
	local empty = emptyLabel
	if list == nil or footer == nil or empty == nil then
		return
	end
	for _, child in list:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	local ordered = sortRows(rows)
	empty.Visible = #ordered == 0
	for index, row in ordered do
		if index > 10 then
			break
		end
		local line = Instance.new("Frame")
		line.Name = "Row"
		line.BackgroundTransparency = if index % 2 == 0 then 0.9 else 0.94
		line.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		line.Size = UDim2.new(1, 0, 0, 32)
		line.LayoutOrder = index
		line.Parent = list

		local here = Players:GetPlayerByUserId(row.userId) ~= nil
		local rank = Instance.new("TextLabel")
		rank.BackgroundTransparency = 1
		rank.Size = UDim2.fromOffset(36, 32)
		rank.Font = Enum.Font.GothamBold
		rank.TextSize = 16
		rank.TextXAlignment = Enum.TextXAlignment.Center
		rank.TextColor3 = Color3.fromRGB(255, 176, 46)
		rank.Text = tostring(index)
		rank.Parent = line

		local nameLabel = Instance.new("TextLabel")
		nameLabel.BackgroundTransparency = 1
		nameLabel.Position = UDim2.fromOffset(40, 0)
		nameLabel.Size = UDim2.new(1, -180, 1, 0)
		nameLabel.Font = Enum.Font.GothamMedium
		nameLabel.TextSize = 16
		nameLabel.TextXAlignment = Enum.TextXAlignment.Left
		nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
		nameLabel.TextColor3 = if here then Color3.fromRGB(255, 214, 120) else Color3.fromRGB(236, 240, 245)
		nameLabel.Text = shortName(row.name)
		nameLabel.Parent = line

		local money = Instance.new("TextLabel")
		money.BackgroundTransparency = 1
		money.AnchorPoint = Vector2.new(1, 0)
		money.Position = UDim2.new(1, -8, 0, 0)
		money.Size = UDim2.fromOffset(140, 32)
		money.Font = Enum.Font.GothamBold
		money.TextSize = 16
		money.TextXAlignment = Enum.TextXAlignment.Right
		money.TextColor3 = Color3.fromRGB(62, 214, 140)
		money.Text = Format.money(row.profit)
		money.Parent = line
	end
	footer.Text = footerText
end

local function ensureBoard(): BasePart
	local existing = workspace:FindFirstChild("Leaderboard")
	if existing and existing:IsA("BasePart") then
		return existing
	end
	local board = Instance.new("Part")
	board.Name = "Leaderboard"
	board.Anchored = true
	board.CanCollide = true
	board.Material = Enum.Material.Metal
	board.Color = Color3.fromRGB(16, 18, 24)
	board.Size = Vector3.new(18, 12, 0.8)
	board.Parent = workspace
	return board
end

local function build()
	local board = ensureBoard()
	board.CFrame = CFrame.lookAt(Vector3.new(36, 7.2, -22), Vector3.new(0, 5, 0))

	local existing = board:FindFirstChild("BoardGui")
	if existing then
		existing:Destroy()
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "BoardGui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Parent = board

	local root = Instance.new("Frame")
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundColor3 = Color3.fromRGB(14, 18, 24)
	root.BorderSizePixel = 0
	root.Parent = gui

	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Position = UDim2.fromOffset(16, 12)
	title.Size = UDim2.new(1, -32, 0, 36)
	title.Font = Enum.Font.GothamBold
	title.TextSize = 28
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextColor3 = Color3.fromRGB(255, 176, 46)
	title.Text = "BEST MARKET DAY"
	title.Parent = root

	local subtitle = Instance.new("TextLabel")
	subtitle.BackgroundTransparency = 1
	subtitle.Position = UDim2.fromOffset(16, 48)
	subtitle.Size = UDim2.new(1, -32, 0, 22)
	subtitle.Font = Enum.Font.Gotham
	subtitle.TextSize = 16
	subtitle.TextXAlignment = Enum.TextXAlignment.Left
	subtitle.TextColor3 = Color3.fromRGB(154, 168, 186)
	subtitle.Text = "Profit  ·  one plant  ·  " .. Config.Ui.EarlyAccessLabel
	subtitle.Parent = root

	local list = Instance.new("Frame")
	list.Name = "Rows"
	list.BackgroundTransparency = 1
	list.Position = UDim2.fromOffset(12, 80)
	list.Size = UDim2.new(1, -24, 1, -130)
	list.Parent = root
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 4)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	listFrame = list

	local empty = Instance.new("TextLabel")
	empty.BackgroundTransparency = 1
	empty.Size = UDim2.new(1, 0, 0, 40)
	empty.Font = Enum.Font.Gotham
	empty.TextSize = 16
	empty.TextWrapped = true
	empty.TextXAlignment = Enum.TextXAlignment.Left
	empty.TextColor3 = Color3.fromRGB(154, 168, 186)
	empty.Text = "No market days posted yet."
	empty.Parent = list
	emptyLabel = empty

	local footer = Instance.new("TextLabel")
	footer.BackgroundTransparency = 1
	footer.AnchorPoint = Vector2.new(0, 1)
	footer.Position = UDim2.new(0, 16, 1, -10)
	footer.Size = UDim2.new(1, -32, 0, 24)
	footer.Font = Enum.Font.Gotham
	footer.TextSize = 14
	footer.TextXAlignment = Enum.TextXAlignment.Left
	footer.TextColor3 = Color3.fromRGB(154, 168, 186)
	footer.Text = ""
	footer.Parent = root
	footerLabel = footer
end

function Leaderboard.record(userId: number, displayName: string, profit: number)
	if userId == 0 or profit <= 0 then
		return
	end
	local name = if displayName ~= "" then displayName else "Player"
	nameCache[userId] = name
	local previous = session[userId]
	if previous and previous.profit >= profit then
		previous.name = name
		return
	end
	session[userId] = { userId = userId, name = name, profit = profit }
	render(sessionRows(), "This server")
	task.spawn(function()
		Leaderboard.refreshGlobal()
	end)
end

function Leaderboard.refreshGlobal()
	local fetched = Persistence.topScores()
	if fetched == nil then
		render(sessionRows(), "This server — DataStores unavailable. Enable Studio API access to save.")
		return
	end
	local named: { Row } = {}
	for _, row in fetched do
		table.insert(named, {
			userId = row.userId,
			name = resolveName(row.userId),
			profit = row.profit,
		})
	end
	local combined = merge(named, sessionRows())
	local dayName = Config.dataStoreName("DailyPrefix") .. os.date("!%Y%m%d")
	local fetchedDay = Persistence.topOrdered(dayName)
	if fetchedDay then
		dailyGlobal = {}
		for _, row in fetchedDay do
			table.insert(dailyGlobal, {
				userId = row.userId,
				name = resolveName(row.userId),
				profit = row.profit,
			})
		end
	end
	local fetchedLife = Persistence.topOrdered(Config.dataStoreName("Lifetime"))
	if fetchedLife then
		lifeGlobal = {}
		for _, row in fetchedLife do
			table.insert(lifeGlobal, {
				userId = row.userId,
				name = resolveName(row.userId),
				profit = row.profit,
			})
		end
	end
	if #combined == 0 then
		render(combined, "Global best market days")
		return
	end
	render(combined, "Global best market days")
end

local function remember(
	bucket: { [number]: Row },
	userId: number,
	displayName: string,
	profit: number,
	replace: boolean
)
	if userId == 0 or profit <= 0 then
		return
	end
	local name = if displayName ~= "" then displayName else "Player"
	nameCache[userId] = name
	local previous = bucket[userId]
	if previous and not replace and previous.profit >= profit then
		previous.name = name
		return
	end
	if previous and replace and previous.profit >= profit then
		previous.name = name
		return
	end
	bucket[userId] = { userId = userId, name = name, profit = profit }
end

function Leaderboard.recordDay(userId: number, displayName: string, profit: number)
	remember(dailySession, userId, displayName, profit, false)
	task.spawn(function()
		local day = os.date("!%Y%m%d")
		Persistence.submitOrdered(Config.dataStoreName("DailyPrefix") .. day, userId, profit)
	end)
end

function Leaderboard.recordLife(userId: number, displayName: string, total: number)
	remember(lifeSession, userId, displayName, total, true)
	task.spawn(function()
		Persistence.submitOrdered(Config.dataStoreName("Lifetime"), userId, total)
	end)
end

local function rowsOf(bucket: { [number]: Row }): { Row }
	local list = {}
	for _, row in bucket do
		table.insert(list, row)
	end
	table.sort(list, function(a, b)
		return a.profit > b.profit
	end)
	return list
end

function Leaderboard.boards(): { best: { Row }, daily: { Row }, lifetime: { Row } }
	local function byProfit(rows: { Row }): { Row }
		table.sort(rows, function(a, b)
			return a.profit > b.profit
		end)
		return rows
	end
	return {
		best = byProfit(sessionRows()),
		daily = byProfit(merge(dailyGlobal, rowsOf(dailySession))),
		lifetime = byProfit(merge(lifeGlobal, rowsOf(lifeSession))),
	}
end

function Leaderboard.start()
	build()
	render({}, "Finish a market day to post a profit.")
	task.spawn(function()
		Leaderboard.refreshGlobal()
	end)
end

return Leaderboard

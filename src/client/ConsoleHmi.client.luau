--!strict
-- Copies the live readout onto the control-room console screens.
-- The plant is scanned once. A label is rewritten only when its text changes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local UiBudget = require(Shared:WaitForChild("UiBudget"))

local WORDS = {
	standby = "Standby",
	running = "Running",
	derated = "Derated",
	off = "Off",
	tripped = "Tripped",
	restarting = "Restarting",
}

local boards: { SurfaceGui } = {}

local function collect()
	table.clear(boards)
	local plant = Workspace:FindFirstChild("Plant")
	if plant == nil then
		return
	end
	for _, desc in plant:GetDescendants() do
		if desc.Name == "ConsoleHmi" and desc:IsA("SurfaceGui") then
			table.insert(boards, desc)
		end
	end
end

local function setText(gui: SurfaceGui, name: string, text: string)
	local label = gui:FindFirstChild(name, true)
	if label and label:IsA("TextLabel") and UiBudget.changed(label.Text, text) then
		label.Text = text
	end
end

local function paint(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	if #boards == 0 then
		collect()
	end
	if #boards == 0 then
		return
	end
	local kind = if typeof(payload.statusKind) == "string" then payload.statusKind else "standby"
	local word = WORDS[kind] or "Standby"
	local mw = math.floor((payload.outputMW or 0) + 0.5)
	local priceText = "$—/MWh"
	if typeof(payload.price) == "number" then
		priceText = string.format("$%.2f/MWh", payload.price)
	end
	local detail = string.format("%s · %d MW", word, mw)
	local output = string.format("Output %d MW", mw)
	for _, gui in boards do
		setText(gui, "Status", word)
		setText(gui, "Detail", detail)
		setText(gui, "Output", output)
		setText(gui, "Price", priceText)
	end
end

local folder = ReplicatedStorage:WaitForChild(Net.Folder, 20)
if folder and folder:IsA("Folder") then
	local state = folder:WaitForChild(Net.State, 10)
	if state and state:IsA("RemoteEvent") then
		state.OnClientEvent:Connect(function(payload)
			pcall(paint, payload)
		end)
	end
end

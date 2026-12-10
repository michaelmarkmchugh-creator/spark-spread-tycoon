--!strict
-- Copies the live readout onto the control-room console screens.
-- Each player sees their own market day. The boards start at Standby.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))

local WORDS = {
	standby = "Standby",
	running = "Running",
	derated = "Derated",
	off = "Off",
	tripped = "Tripped",
	restarting = "Restarting",
}

local function paint(payload: any)
	local plant = Workspace:FindFirstChild("Plant")
	if plant == nil or typeof(payload) ~= "table" then
		return
	end
	local kind = if typeof(payload.statusKind) == "string" then payload.statusKind else "standby"
	local word = WORDS[kind] or "Standby"
	local mw = math.floor((payload.outputMW or 0) + 0.5)
	local price = payload.price
	local priceText = "$—/MWh"
	if typeof(price) == "number" then
		priceText = string.format("$%.2f/MWh", price)
	end
	for _, desc in plant:GetDescendants() do
		if desc.Name == "ConsoleHmi" and desc:IsA("SurfaceGui") then
			local status = desc:FindFirstChild("Status", true)
			local detail = desc:FindFirstChild("Detail", true)
			local output = desc:FindFirstChild("Output", true)
			local priceLabel = desc:FindFirstChild("Price", true)
			if status and status:IsA("TextLabel") then
				status.Text = word
			end
			if detail and detail:IsA("TextLabel") then
				detail.Text = string.format("%s · %d MW", word, mw)
			end
			if output and output:IsA("TextLabel") then
				output.Text = string.format("Output %d MW", mw)
			end
			if priceLabel and priceLabel:IsA("TextLabel") then
				priceLabel.Text = priceText
			end
		end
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

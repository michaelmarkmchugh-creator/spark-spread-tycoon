-- Headless Spark Spread session.
-- Boots src/server/Main.server.luau, then the client entry, on a fake DataModel.
-- Player actions call the same RemoteEvent handlers the HMI fires.

local fs = require("@lune/fs")
local luau = require("@lune/luau")

local Runtime = {}

local ROOT = string.match(debug.info(1, "s"), "^(.*)/scripts/verify/runtime$")
if not ROOT then
	error("Could not locate the project root")
end

local function vec3(x, y, z)
	local self = { X = x or 0, Y = y or 0, Z = z or 0 }
	return setmetatable(self, {
		__index = function(_, key)
			if key == "Magnitude" then
				return math.sqrt(self.X * self.X + self.Y * self.Y + self.Z * self.Z)
			end
			return nil
		end,
		__add = function(a, b)
			return vec3(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
		end,
		__sub = function(a, b)
			return vec3(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
		end,
		__mul = function(a, b)
			if type(b) == "number" then
				return vec3(a.X * b, a.Y * b, a.Z * b)
			end
			return a.X * b.X + a.Y * b.Y + a.Z * b.Z
		end,
	})
end

local function vec2(x, y)
	return { X = x or 0, Y = y or 0 }
end

local function cframe(x, y, z)
	local self = { X = x or 0, Y = y or 0, Z = z or 0 }
	self.Position = vec3(self.X, self.Y, self.Z)
	return setmetatable(self, {
		__mul = function(a, b)
			return cframe(a.X + (b.X or 0), a.Y + (b.Y or 0), a.Z + (b.Z or 0))
		end,
	})
end

local CFrame = {
	new = function(a, b, c)
		if type(a) == "table" and a.X ~= nil and b == nil then
			return cframe(a.X, a.Y, a.Z)
		end
		return cframe(tonumber(a) or 0, tonumber(b) or 0, tonumber(c) or 0)
	end,
	Angles = function()
		return cframe(0, 0, 0)
	end,
	lookAt = function(from)
		return cframe(from.X, from.Y, from.Z)
	end,
}

local Vector3 = {
	new = function(x, y, z)
		return vec3(tonumber(x) or 0, tonumber(y) or 0, tonumber(z) or 0)
	end,
	zero = vec3(0, 0, 0),
}

local Vector2 = {
	new = function(x, y)
		return vec2(tonumber(x) or 0, tonumber(y) or 0)
	end,
}

local Color3 = {
	fromRGB = function(r, g, b)
		return { R = (r or 0) / 255, G = (g or 0) / 255, B = (b or 0) / 255 }
	end,
	new = function(r, g, b)
		return { R = r or 0, G = g or 0, B = b or 0 }
	end,
}

local UDim = {
	new = function(scale, offset)
		return { Scale = scale or 0, Offset = offset or 0 }
	end,
}

local function udim2(sx, ox, sy, oy)
	return { X = { Scale = sx or 0, Offset = ox or 0 }, Y = { Scale = sy or 0, Offset = oy or 0 } }
end

local UDim2 = {
	new = udim2,
	fromScale = function(x, y)
		return udim2(x, 0, y, 0)
	end,
	fromOffset = function(x, y)
		return udim2(0, x, 0, y)
	end,
}

local Enum = setmetatable({}, {
	__index = function(container, name)
		local group = setmetatable({}, {
			__index = function(members, member)
				local value = { EnumType = name, Name = member }
				rawset(members, member, value)
				return value
			end,
		})
		rawset(container, name, group)
		return group
	end,
})

local function signal()
	local listeners = {}
	local self = {}
	function self:Connect(fn)
		table.insert(listeners, fn)
		return {
			Disconnect = function()
				for index, item in listeners do
					if item == fn then
						table.remove(listeners, index)
						break
					end
				end
			end,
		}
	end
	function self:Fire(...)
		for _, fn in listeners do
			fn(...)
		end
	end
	return self
end

local GUI = {
	Frame = true,
	TextLabel = true,
	TextButton = true,
	TextBox = true,
	ScrollingFrame = true,
	ScreenGui = true,
	BillboardGui = true,
	SurfaceGui = true,
	ImageLabel = true,
	ImageButton = true,
	ViewportFrame = true,
}
local PARTS = { Part = true, WedgePart = true, TrussPart = true, SpawnLocation = true, MeshPart = true, Seat = true }

local function instance(className: string)
	local inst = {
		ClassName = className,
		Name = className,
		_children = {},
		_props = {},
		_attrs = {},
		_path = nil,
	}
	if GUI[className] or className == "UIListLayout" or className == "UIGridLayout" then
		inst._props.AbsoluteSize = vec2(1280, 720)
		inst._props.AbsolutePosition = vec2(0, 0)
		inst._props.AbsoluteContentSize = vec2(0, 0)
		inst._props.Text = ""
		inst._props.Visible = true
	end
	if className == "TextButton" or className == "ImageButton" then
		inst._click = signal()
		inst._props.MouseButton1Click = inst._click
		inst._props.Activated = signal()
	end
	if className == "RemoteEvent" then
		inst._server = signal()
		inst._client = signal()
		inst._props.OnServerEvent = inst._server
		inst._props.OnClientEvent = inst._client
	end
	local function find(name: string, recursive: boolean?)
		for _, child in inst._children do
			if child.Name == name then
				return child
			end
			if recursive then
				local nested = child:FindFirstChild(name, true)
				if nested ~= nil then
					return nested
				end
			end
		end
		return nil
	end
	local methods = {}
	function methods:FindFirstChild(name: string, recursive: boolean?)
		return find(name, recursive)
	end
	function methods:WaitForChild(name: string)
		local found = find(name, false)
		if found == nil then
			error("WaitForChild missed " .. inst.Name .. "." .. tostring(name))
		end
		return found
	end
	function methods:GetChildren()
		local copy = {}
		for _, child in inst._children do
			table.insert(copy, child)
		end
		return copy
	end
	function methods:GetDescendants()
		local out = {}
		local function walk(node)
			for _, child in node._children do
				table.insert(out, child)
				walk(child)
			end
		end
		walk(inst)
		return out
	end
	function methods:IsA(class: string)
		if class == inst.ClassName or class == "Instance" then
			return true
		end
		if class == "BasePart" and PARTS[inst.ClassName] then
			return true
		end
		if class == "GuiObject" and GUI[inst.ClassName] then
			return true
		end
		if class == "GuiButton" and (inst.ClassName == "TextButton" or inst.ClassName == "ImageButton") then
			return true
		end
		if
			class == "LayerCollector"
			and (inst.ClassName == "ScreenGui" or inst.ClassName == "SurfaceGui" or inst.ClassName == "BillboardGui")
		then
			return true
		end
		if class == "Player" and inst.ClassName == "Player" then
			return true
		end
		return false
	end
	function methods:Destroy()
		inst.Parent = nil
	end
	function methods:SetAttribute(key: string, value: any)
		inst._attrs[key] = value
	end
	function methods:GetAttribute(key: string)
		return inst._attrs[key]
	end
	function methods:GetPropertyChangedSignal(_name: string)
		return signal()
	end
	function methods:FindFirstChildOfClass(class: string)
		for _, child in inst._children do
			if child:IsA(class) then
				return child
			end
		end
		return nil
	end
	function methods:FindFirstChildWhichIsA(class: string, recursive: boolean?)
		for _, child in inst._children do
			if child:IsA(class) then
				return child
			end
			if recursive then
				local nested = child:FindFirstChildWhichIsA(class, true)
				if nested then
					return nested
				end
			end
		end
		return nil
	end
	function methods:ClearAllChildren()
		inst._children = {}
	end
	function methods:Clone()
		return instance(inst.ClassName)
	end
	function methods:IsDescendantOf(ancestor)
		local current = inst._props.Parent
		while type(current) == "table" do
			if current == ancestor then
				return true
			end
			current = current._props and current._props.Parent
		end
		return false
	end
	if className == "RemoteEvent" then
		function methods:FireServer(...)
			if inst._session then
				table.insert(inst._session.serverCalls, { name = inst.Name })
			end
			local player = inst._session and inst._session.localPlayer
			if player ~= nil then
				inst._server:Fire(player, ...)
			else
				inst._server:Fire(...)
			end
		end
		function methods:FireClient(player, payload)
			table.insert(inst._session.clientEvents, { name = inst.Name, player = player, payload = payload })
			inst._client:Fire(payload)
		end
	end
	return setmetatable(inst, {
		__index = function(_, key)
			if methods[key] ~= nil then
				return methods[key]
			end
			if key == "Position" and inst._props.CFrame ~= nil then
				return inst._props.CFrame.Position
			end
			local value = inst._props[key]
			if value ~= nil then
				return value
			end
			return nil
		end,
		__newindex = function(_, key, value)
			if key == "Name" then
				inst.Name = value
				return
			end
			if key == "Parent" then
				local old = inst._props.Parent
				if type(old) == "table" and type(old._children) == "table" then
					for index, child in old._children do
						if child == inst then
							table.remove(old._children, index)
							break
						end
					end
				end
				inst._props.Parent = value
				if type(value) == "table" and type(value._children) == "table" then
					table.insert(value._children, inst)
				end
				if
					inst.ClassName == "Player"
					and type(value) == "table"
					and value.Name == "Players"
					and value._added
				then
					value._added:Fire(inst)
				end
				return
			end
			inst._props[key] = value
		end,
	})
end

function Runtime.boot()
	local clock = 0
	local parked = {}
	local pumping = false

	local function resume(co, ...)
		local ok, yielded = coroutine.resume(co, ...)
		if not ok then
			error(debug.traceback(co, tostring(yielded)))
		end
		if coroutine.status(co) == "suspended" then
			local delay = if type(yielded) == "number" then yielded else 0
			table.insert(parked, { co = co, untilClock = clock + delay })
		end
	end

	local taskApi = {
		spawn = function(fn, ...)
			local args = { ... }
			local co = coroutine.create(function()
				fn(table.unpack(args))
			end)
			resume(co)
		end,
		defer = function(fn, ...)
			local args = { ... }
			local co = coroutine.create(function()
				fn(table.unpack(args))
			end)
			table.insert(parked, { co = co, untilClock = clock })
		end,
		wait = function(seconds: number?)
			return coroutine.yield(seconds or 0)
		end,
		delay = function(seconds: number, fn)
			local co = coroutine.create(fn)
			table.insert(parked, { co = co, untilClock = clock + seconds })
		end,
	}

	local function pump(seconds: number)
		local target = clock + seconds
		local guard = 0
		pumping = true
		while guard < 200000 do
			guard = guard + 1
			local nextAt = nil
			for _, item in parked do
				if item.untilClock <= target and (nextAt == nil or item.untilClock < nextAt) then
					nextAt = item.untilClock
				end
			end
			if nextAt == nil then
				clock = target
				break
			end
			clock = nextAt
			local due = {}
			local stay = {}
			for _, item in parked do
				if item.untilClock <= clock + 1e-9 then
					table.insert(due, item)
				else
					table.insert(stay, item)
				end
			end
			parked = stay
			for _, item in due do
				resume(item.co)
			end
			if clock >= target - 1e-9 and #due == 0 then
				break
			end
		end
		pumping = false
		return guard
	end

	local session = {
		clientEvents = {},
		serverCalls = {},
		remoteCalls = {},
		warnings = {},
	}

	local services = {}
	local function service(name: string)
		local found = services[name]
		if found == nil then
			found = instance(name)
			found.Name = name
			services[name] = found
		end
		return found
	end

	local workspace = service("Workspace")
	local terrain = instance("Terrain")
	terrain.Name = "Terrain"
	terrain.Parent = workspace
	workspace.Terrain = terrain
	local camera = instance("Camera")
	camera.Name = "Camera"
	camera.CFrame = cframe(0, 5, 0)
	camera.ViewportSize = vec2(1280, 720)
	camera.Parent = workspace
	workspace.CurrentCamera = camera

	local replicated = service("ReplicatedStorage")
	local shared = instance("Folder")
	shared.Name = "Shared"
	shared.Parent = replicated
	for _, file in fs.readDir(ROOT .. "/src/shared") do
		if string.sub(file, -5) == ".luau" then
			local mod = instance("ModuleScript")
			mod.Name = string.gsub(file, "%.luau$", "")
			mod._path = ROOT .. "/src/shared/" .. file
			mod.Parent = shared
		end
	end

	local server = service("ServerScriptService")
	local serverFolder = instance("Folder")
	serverFolder.Name = "Server"
	serverFolder.Parent = server
	for _, file in fs.readDir(ROOT .. "/src/server") do
		if string.sub(file, -5) == ".luau" then
			local className = "ModuleScript"
			local modName = string.gsub(file, "%.luau$", "")
			if string.find(modName, ".server", 1, true) then
				className = "Script"
				modName = string.gsub(modName, "%.server$", "")
			end
			local mod = instance(className)
			mod.Name = modName
			mod._path = ROOT .. "/src/server/" .. file
			mod.Parent = serverFolder
		end
	end

	local starterPlayer = service("StarterPlayer")
	local starterScripts = instance("Folder")
	starterScripts.Name = "StarterPlayerScripts"
	starterScripts.Parent = starterPlayer
	for _, file in fs.readDir(ROOT .. "/src/client") do
		if string.sub(file, -5) == ".luau" then
			local className = "ModuleScript"
			local modName = string.gsub(file, "%.luau$", "")
			if string.find(modName, ".client", 1, true) then
				className = "LocalScript"
				modName = string.gsub(modName, "%.client$", "")
			end
			local mod = instance(className)
			mod.Name = modName
			mod._path = ROOT .. "/src/client/" .. file
			mod.Parent = starterScripts
		end
	end

	local players = service("Players")
	players._added = signal()
	players.PlayerAdded = players._added
	players.PlayerRemoving = signal()
	function players:GetPlayers()
		return players:GetChildren()
	end

	local runService = service("RunService")
	runService.Heartbeat = signal()
	function runService:IsStudio()
		return false
	end

	local dataStore = service("DataStoreService")
	function dataStore:GetDataStore()
		error("DataStores are off")
	end
	function dataStore:GetOrderedDataStore()
		error("DataStores are off")
	end

	local market = service("MarketplaceService")
	function market:UserOwnsGamePassAsync()
		error("Marketplace unavailable")
	end

	local lighting = service("Lighting")
	local starterGui = service("StarterGui")
	function starterGui:SetCoreGuiEnabled() end
	local userInput = service("UserInputService")
	userInput.InputBegan = signal()
	userInput.TouchEnabled = false
	userInput.KeyboardEnabled = true
	local tween = service("TweenService")
	function tween:Create()
		local completed = signal()
		return {
			Play = function()
				completed:Fire()
			end,
			Cancel = function() end,
			Completed = completed,
		}
	end

	local game = {
		PlaceId = 0,
		JobId = "verify",
		GetService = function(_, name: string)
			return service(name)
		end,
	}

	local loaded = {}
	local function makeEnv(scriptInst)
		local function customRequire(target)
			if type(target) ~= "table" or type(target._path) ~= "string" then
				error("Unsupported require of " .. tostring(type(target) == "table" and target.Name or target))
			end
			if loaded[target._path] ~= nil then
				return loaded[target._path]
			end
			local env = makeEnv(target)
			local chunk = luau.load(fs.readFile(target._path), {
				debugName = target._path,
				environment = env,
			})
			local result = chunk()
			loaded[target._path] = result
			return result
		end
		local env = setmetatable({
			game = game,
			workspace = workspace,
			script = scriptInst,
			Instance = {
				new = function(className: string)
					local created = instance(className)
					created._session = session
					return created
				end,
			},
			Vector3 = Vector3,
			Vector2 = Vector2,
			CFrame = CFrame,
			Color3 = Color3,
			UDim2 = UDim2,
			UDim = UDim,
			Enum = Enum,
			Font = {
				new = function()
					return { Family = "BuilderSans", Weight = "Medium", Style = "Normal" }
				end,
			},
			task = taskApi,
			os = setmetatable({
				clock = function()
					return clock
				end,
				time = function()
					return 1_700_000_000 + math.floor(clock)
				end,
			}, { __index = os }),
			require = customRequire,
			warn = function(...)
				local text = ""
				for index, part in { ... } do
					if index > 1 then
						text = text .. " "
					end
					text = text .. tostring(part)
				end
				table.insert(session.warnings, text)
			end,
		}, { __index = getfenv() })
		return env
	end

	local main = serverFolder:FindFirstChild("Main")
	if main == nil then
		error("Main server script is missing")
	end
	local mainEnv = makeEnv(main)
	local mainChunk = luau.load(fs.readFile(main._path), { debugName = main._path, environment = mainEnv })
	mainChunk()
	pump(0.05)

	local player = instance("Player")
	player.Name = "VerifyPlayer"
	player.DisplayName = "Verify Player"
	player.UserId = 42
	player._session = session
	player.Chatted = signal()
	player.CharacterAdded = signal()
	local playerGui = instance("PlayerGui")
	playerGui.Name = "PlayerGui"
	playerGui.Parent = player
	session.localPlayer = player
	player.Parent = players
	pump(0.2)

	local client = starterScripts:FindFirstChild("Main")
	players.LocalPlayer = player
	local clientError = nil
	if client then
		local ok, err = pcall(function()
			local env = makeEnv(client)
			local chunk = luau.load(fs.readFile(client._path), { debugName = client._path, environment = env })
			chunk()
		end)
		if not ok then
			clientError = tostring(err)
			table.insert(session.warnings, "client failed: " .. clientError)
		end
	end
	pump(0.3)

	local function matches(child, name: string): boolean
		if child.Name == name then
			return true
		end
		local text = child.Text
		if type(text) ~= "string" then
			return false
		end
		local trimmed = string.gsub(text, "^%s+", "")
		return trimmed == name or text == name
	end

	local function findNamed(rootInst, name: string)
		if matches(rootInst, name) then
			return rootInst
		end
		for _, child in rootInst:GetDescendants() do
			if matches(child, name) then
				return child
			end
		end
		return nil
	end

	local function click(name: string): boolean
		local button = findNamed(playerGui, name)
		if button == nil or button._click == nil then
			return false
		end
		button._click:Fire()
		pump(0.05)
		return true
	end

	local function texts()
		local out = {}
		for _, child in playerGui:GetDescendants() do
			if type(child.Text) == "string" and child.Text ~= "" then
				table.insert(out, child.Text)
			end
		end
		return out
	end

	local function latestState()
		local last = nil
		for _, event in session.clientEvents do
			if event.name == "State" and type(event.payload) == "table" then
				last = event.payload
			end
		end
		return last
	end

	return {
		pump = pump,
		click = click,
		texts = texts,
		latestState = latestState,
		warnings = session.warnings,
		clientEvents = session.clientEvents,
		serverCalls = session.serverCalls,
		clientError = clientError,
		player = player,
		playerGui = playerGui,
		findNamed = function(name: string)
			return findNamed(playerGui, name)
		end,
		labelState = function(text: string)
			local label = findNamed(playerGui, text)
			if label == nil then
				return nil
			end
			local parent = label.Parent
			return {
				visible = label.Visible ~= false,
				parentVisible = parent == nil or parent.Visible ~= false,
				text = label.Text,
			}
		end,
		remotes = function()
			local folder = replicated:FindFirstChild("SparkRemotes")
			if folder == nil then
				return {}
			end
			local names = {}
			for _, child in folder:GetChildren() do
				table.insert(names, child.Name)
			end
			table.sort(names)
			return names
		end,
		shutdown = function()
			server:SetAttribute("SparkRoundToken", "stopped")
			local round = serverFolder:FindFirstChild("RoundService")
			if round then
				round:SetAttribute("SparkRoundToken", "stopped")
			end
			pump(1)
		end,
	}
end

return Runtime

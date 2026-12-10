-- Builds the yard against a fake DataModel so the part budget can be checked without Studio.

local fs = require("@lune/fs")
local luau = require("@lune/luau")

local SOURCE = debug.info(1, "s")
local ROOT = string.match(SOURCE, "^(.*)/tests/plant%-count$")
if not ROOT then
	error("Could not locate the project root from " .. SOURCE)
end

local function vec(x: number, y: number, z: number)
	local self = { X = x, Y = y, Z = z }
	return setmetatable(self, {
		__index = function(_, key)
			if key == "Magnitude" then
				return math.sqrt(self.X * self.X + self.Y * self.Y + self.Z * self.Z)
			end
			if key == "Unit" then
				local mag = math.sqrt(self.X * self.X + self.Y * self.Y + self.Z * self.Z)
				if mag < 1e-8 then
					error("unit of a zero vector")
				end
				return vec(self.X / mag, self.Y / mag, self.Z / mag)
			end
			if key == "Lerp" then
				return function(a, b, t)
					return vec(a.X + (b.X - a.X) * t, a.Y + (b.Y - a.Y) * t, a.Z + (b.Z - a.Z) * t)
				end
			end
			return nil
		end,
		__add = function(a, b)
			return vec(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
		end,
		__sub = function(a, b)
			return vec(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
		end,
		__mul = function(a, b)
			if type(a) == "number" then
				return vec(b.X * a, b.Y * a, b.Z * a)
			end
			if type(b) == "number" then
				return vec(a.X * b, a.Y * b, a.Z * b)
			end
			return a.X * b.X + a.Y * b.Y + a.Z * b.Z
		end,
		__div = function(a, b)
			return vec(a.X / b, a.Y / b, a.Z / b)
		end,
		__unm = function(a)
			return vec(-a.X, -a.Y, -a.Z)
		end,
	})
end

local function cframe(x: number, y: number, z: number)
	local self = { X = x, Y = y, Z = z }
	self.Position = vec(x, y, z)
	return setmetatable(self, {
		__mul = function(a, b)
			return cframe(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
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
	lookAt = function(from, _to, _up)
		return cframe(from.X, from.Y, from.Z)
	end,
}

local Vector3 = {
	new = function(x, y, z)
		return vec(tonumber(x) or 0, tonumber(y) or 0, tonumber(z) or 0)
	end,
}

local Color3 = {
	fromRGB = function(r, g, b)
		return { R = r, G = g, B = b }
	end,
}

local Vector2 = {
	new = function(x, y)
		return { X = tonumber(x) or 0, Y = tonumber(y) or 0 }
	end,
}

local UDim = {
	new = function(scale, offset)
		return { Scale = tonumber(scale) or 0, Offset = tonumber(offset) or 0 }
	end,
}

local UDim2 = {
	new = function(sx, ox, sy, oy)
		return { sx, ox, sy, oy }
	end,
	fromScale = function(x, y)
		return { x, 0, y, 0 }
	end,
	fromOffset = function(x, y)
		return { 0, x, 0, y }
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

local function instance(className: string)
	local inst = {
		ClassName = className,
		Name = className,
		_children = {},
		_props = {},
		_attrs = {},
	}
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
	local methods = {
		FindFirstChild = function(_, name: string, recursive: boolean?)
			return find(name, recursive)
		end,
		WaitForChild = function(_, name: string)
			local found = find(name, false)
			if found == nil then
				error("WaitForChild missed " .. inst.Name .. "." .. name)
			end
			return found
		end,
		GetChildren = function()
			local copy = {}
			for _, child in inst._children do
				table.insert(copy, child)
			end
			return copy
		end,
		GetDescendants = function()
			local out = {}
			local function walk(node)
				for _, child in node._children do
					table.insert(out, child)
					walk(child)
				end
			end
			walk(inst)
			return out
		end,
		IsA = function(_, class: string)
			if class == inst.ClassName or class == "Instance" then
				return true
			end
			local parts = { Part = true, WedgePart = true, TrussPart = true, SpawnLocation = true }
			if class == "BasePart" and parts[inst.ClassName] == true then
				return true
			end
			return false
		end,
		Destroy = function()
			inst.Parent = nil
		end,
		SetAttribute = function(_, key: string, value: any)
			inst._attrs[key] = value
		end,
		GetAttribute = function(_, key: string)
			return inst._attrs[key]
		end,
		Clear = function() end,
	}
	return setmetatable(inst, {
		__index = function(_, key)
			if methods[key] ~= nil then
				return methods[key]
			end
			if key == "Position" and inst._props.CFrame ~= nil then
				return inst._props.CFrame.Position
			end
			return inst._props[key]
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
				return
			end
			inst._props[key] = value
		end,
	})
end

local loaded: { [string]: any } = {}
local useInlineTask = false
local startupWarnings: { string } = {}

local function loadFile(path: string, scriptInst: any): any
	if loaded[path] ~= nil then
		return loaded[path]
	end
	local workspace = scriptInst._workspace
	local game = scriptInst._game
	local function customRequire(target: any): any
		if type(target) ~= "table" or type(target.Name) ~= "string" then
			error("Unsupported require")
		end
		local name = target.Name
		if name == "TickerBoard" or name == "YardGrade" or name == "Strings" or name == "ControlRoom" then
			return loadFile(ROOT .. "/src/shared/" .. name .. ".luau", target)
		end
		if name == "YardDetail" or name == "Operator" or name == "Yard" or name == "World" or name == "Boot" then
			return loadFile(ROOT .. "/src/server/" .. name .. ".luau", target)
		end
		error("Unsupported module " .. name)
	end
	local envFields = {
		game = game,
		workspace = workspace,
		script = scriptInst,
		Instance = {
			new = function(className: string)
				return instance(className)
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
		require = customRequire,
	}
	if useInlineTask then
		envFields.task = {
			spawn = function(fn: () -> ())
				fn()
			end,
		}
		envFields.warn = function(...)
			local parts = { ... }
			local text = ""
			for index, part in parts do
				if index > 1 then
					text = text .. " "
				end
				text = text .. tostring(part)
			end
			table.insert(startupWarnings, text)
		end
	end
	local env = setmetatable(envFields, {
		__index = getfenv(),
	})
	local chunk = luau.load(fs.readFile(path), {
		debugName = path,
		environment = env,
	})
	local result = chunk()
	loaded[path] = result
	return result
end

local function count(): {
	parts: number,
	names: { [string]: number },
	texts: { [string]: boolean },
	classes: { [string]: number },
	instances: number,
}
	loaded = {}
	local workspace = instance("Workspace")
	local terrain = instance("Terrain")
	terrain.Name = "Terrain"
	terrain.Parent = workspace
	workspace.Terrain = terrain
	local base = instance("Part")
	base.Name = "Baseplate"
	base.Size = vec(300, 20, 300)
	base.CFrame = cframe(0, -10, 0)
	base.Parent = workspace
	local spawn = instance("SpawnLocation")
	spawn.Name = "SpawnLocation"
	spawn.Size = vec(12, 1, 12)
	spawn.CFrame = cframe(4, 0.5, 14)
	spawn.Parent = workspace

	local replicated = instance("ReplicatedStorage")
	local shared = instance("Folder")
	shared.Name = "Shared"
	shared.Parent = replicated
	local ticker = instance("ModuleScript")
	ticker.Name = "TickerBoard"
	ticker.Parent = shared
	local grade = instance("ModuleScript")
	grade.Name = "YardGrade"
	grade.Parent = shared
	local strings = instance("ModuleScript")
	strings.Name = "Strings"
	strings.Parent = shared
	local room = instance("ModuleScript")
	room.Name = "ControlRoom"
	room.Parent = shared

	local server = instance("Folder")
	server.Name = "Server"
	local detail = instance("ModuleScript")
	detail.Name = "YardDetail"
	detail.Parent = server
	local yardScript = instance("ModuleScript")
	yardScript.Name = "Yard"
	yardScript.Parent = server

	local services = { ReplicatedStorage = replicated }
	local game = {
		GetService = function(_, name: string)
			local found = services[name]
			if found == nil then
				found = instance(name)
				services[name] = found
			end
			return found
		end,
	}
	yardScript._workspace = workspace
	yardScript._game = game
	detail._workspace = workspace
	detail._game = game
	ticker._workspace = workspace
	ticker._game = game
	grade._workspace = workspace
	grade._game = game
	strings._workspace = workspace
	strings._game = game

	local yard = loadFile(ROOT .. "/src/server/Yard.luau", yardScript)
	local handles = yard.build()
	local names: { [string]: number } = {}
	local texts: { [string]: boolean } = {}
	local classes: { [string]: number } = {}
	local parts = 0
	local instances = 0
	for _, child in handles.model:GetDescendants() do
		instances = instances + 1
		classes[child.ClassName] = (classes[child.ClassName] or 0) + 1
		if child:IsA("BasePart") then
			parts = parts + 1
			names[child.Name] = (names[child.Name] or 0) + 1
		elseif child:IsA("TextLabel") and type(child.Text) == "string" then
			texts[child.Text] = true
		end
	end
	return { parts = parts, names = names, texts = texts, classes = classes, instances = instances }
end

local function startup(): { parts: number, storeCalls: number, marketCalls: number, warnings: { string } }
	useInlineTask = true
	startupWarnings = {}
	loaded = {}
	local workspace = instance("Workspace")
	local terrain = instance("Terrain")
	terrain.Name = "Terrain"
	terrain.Parent = workspace
	workspace.Terrain = terrain
	local base = instance("Part")
	base.Name = "Baseplate"
	base.Size = vec(300, 20, 300)
	base.CFrame = cframe(0, -10, 0)
	base.Parent = workspace

	local replicated = instance("ReplicatedStorage")
	local shared = instance("Folder")
	shared.Name = "Shared"
	shared.Parent = replicated
	for _, name in { "TickerBoard", "YardGrade", "Strings", "ControlRoom" } do
		local mod = instance("ModuleScript")
		mod.Name = name
		mod.Parent = shared
	end

	local server = instance("Folder")
	server.Name = "Server"
	local names = { "YardDetail", "Operator", "Yard", "World", "Boot" }
	local scripts: { [string]: any } = {}
	for _, name in names do
		local mod = instance("ModuleScript")
		mod.Name = name
		mod.Parent = server
		scripts[name] = mod
	end

	local storeCalls = 0
	local marketCalls = 0
	local lighting = instance("Lighting")
	local runService = instance("RunService")
	runService.Heartbeat = {
		Connect = function()
			return { Disconnect = function() end }
		end,
	}
	local dataStore = instance("DataStoreService")
	dataStore.GetDataStore = function()
		storeCalls = storeCalls + 1
		error("DataStore unavailable")
	end
	dataStore.GetOrderedDataStore = function()
		storeCalls = storeCalls + 1
		error("DataStore unavailable")
	end
	local market = instance("MarketplaceService")
	market.UserOwnsGamePassAsync = function()
		marketCalls = marketCalls + 1
		error("Marketplace unavailable")
	end
	local services = {
		ReplicatedStorage = replicated,
		Lighting = lighting,
		RunService = runService,
		DataStoreService = dataStore,
		MarketplaceService = market,
	}
	local game = {
		GetService = function(_, name: string)
			local found = services[name]
			if found == nil then
				error("unexpected service " .. name)
			end
			return found
		end,
		PlaceId = 0,
	}
	for _, mod in scripts do
		mod._workspace = workspace
		mod._game = game
	end
	for _, child in shared:GetChildren() do
		child._workspace = workspace
		child._game = game
	end

	local world = loadFile(ROOT .. "/src/server/World.luau", scripts.World)
	local boot = loadFile(ROOT .. "/src/server/Boot.luau", scripts.Boot)
	boot.start(world, {
		start = function()
			if workspace:FindFirstChild("Plant") == nil then
				error("world was not built before DataStores")
			end
			game:GetService("DataStoreService"):GetDataStore("SST_PlayerProfile_v1")
		end,
	}, {
		start = function()
			game:GetService("MarketplaceService"):UserOwnsGamePassAsync(1, 0)
		end,
	})

	local plant = workspace:FindFirstChild("Plant")
	local parts = 0
	if plant then
		for _, child in plant:GetDescendants() do
			if child:IsA("BasePart") then
				parts = parts + 1
			end
		end
	end
	useInlineTask = false
	return { parts = parts, storeCalls = storeCalls, marketCalls = marketCalls, warnings = startupWarnings }
end

return {
	count = count,
	startup = startup,
}

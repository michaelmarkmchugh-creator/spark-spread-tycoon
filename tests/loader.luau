-- Loads src/shared modules under Lune by satisfying script.Parent requires.
-- Not part of the Roblox place.

local fs = require("@lune/fs")
local luau = require("@lune/luau")

local SOURCE = debug.info(1, "s")
local ROOT = string.match(SOURCE, "^(.*)/tests/loader$")
if not ROOT then
	error("Could not locate the project root from " .. SOURCE)
end
local SHARED = ROOT .. "/src/shared"

local baseEnv = getfenv()
local cache: { [string]: any } = {}
local loading: { [string]: boolean } = {}

local function loadModule(path: string): any
	if cache[path] ~= nil then
		return cache[path]
	end
	if loading[path] then
		error("Cyclic require: " .. path)
	end
	if not fs.isFile(path) then
		error("Missing module " .. path)
	end
	loading[path] = true
	local dir = string.match(path, "^(.*)/") or SHARED

	local function fakeModule(childPath: string)
		return { __sstPath = childPath }
	end

	local parent = {}
	setmetatable(parent, {
		__index = function(_, key)
			if key == "WaitForChild" or key == "FindFirstChild" then
				return function(_, childName: string)
					return fakeModule(dir .. "/" .. childName .. ".luau")
				end
			end
			if type(key) == "string" then
				return fakeModule(dir .. "/" .. key .. ".luau")
			end
			return nil
		end,
	})

	local function customRequire(target: any): any
		if type(target) == "table" and type(target.__sstPath) == "string" then
			return loadModule(target.__sstPath)
		end
		if type(target) == "string" then
			return require(target)
		end
		error("Unsupported require target")
	end

	local env = setmetatable({
		require = customRequire,
		script = {
			Name = string.match(path, "([^/]+)%.luau$") or "Module",
			Parent = parent,
			ClassName = "ModuleScript",
		},
	}, {
		__index = baseEnv,
	})

	local chunk = luau.load(fs.readFile(path), {
		debugName = path,
		environment = env,
	})
	local result = chunk()
	loading[path] = nil
	cache[path] = result
	return result
end

return function(name: string): any
	return loadModule(SHARED .. "/" .. name .. ".luau")
end

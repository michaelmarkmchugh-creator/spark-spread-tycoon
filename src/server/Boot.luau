--!strict
-- Startup order. The yard is built before anything else. Each later subsystem
-- runs on its own thread, and a failure is warned instead of leaving an empty map.

local Boot = {}

local function guard(label: string, fn: () -> ())
	local ok, err = pcall(fn)
	if not ok then
		warn("[Spark Spread] " .. label .. " failed: " .. tostring(err))
	end
end

function Boot.start(world: any, roundService: any, leaderboard: any)
	guard("World", function()
		world.start()
	end)
	task.spawn(function()
		guard("Leaderboard", function()
			leaderboard.start()
		end)
	end)
	task.spawn(function()
		guard("Round", function()
			roundService.start()
		end)
	end)
end

return Boot

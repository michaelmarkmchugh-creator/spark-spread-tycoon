--!strict
-- First-session notes. The three sentences stay in Config.Tutorial.
-- shouldShow is the only gate: unseen means show, seen means stay quiet.
-- Replay from How to play does not go through this check.

local Config = require(script.Parent:WaitForChild("Config"))

local Tutorial = {}

Tutorial.stepIds = { "plan", "market", "score" }

function Tutorial.shouldShow(tutorialSeen: boolean): boolean
	return tutorialSeen ~= true
end

function Tutorial.step(index: number): { Title: string, Body: string }?
	local page = Config.Tutorial[index]
	if page == nil then
		return nil
	end
	return page
end

return Tutorial

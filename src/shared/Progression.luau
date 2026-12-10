--!strict
-- Aims for the first week of play.
-- Each one stays done. Nothing resets, nothing expires, and skipping a day
-- does not take a goal away. There is no streak and no timer.

local Config = require(script.Parent:WaitForChild("Config"))
local Strings = require(script.Parent:WaitForChild("Strings"))

local Progression = {}

export type AimView = {
	id: string,
	title: string,
	detail: string,
	done: boolean,
	mark: string,
}

local AIMS = {
	{ id = "personal_best", title = Strings.Aim.personalBest, detail = Strings.Aim.personalBestDetail },
	{ id = "no_outage", title = Strings.Aim.clean, detail = Strings.Aim.cleanDetail },
	{ id = "afternoon_max", title = Strings.Aim.afternoon, detail = Strings.Aim.afternoonDetail },
	{ id = "offline_overnight", title = Strings.Aim.overnight, detail = Strings.Aim.overnightDetail },
	{ id = "accurate", title = Strings.Aim.accurate, detail = Strings.Aim.accurateDetail },
	{ id = "five_days", title = Strings.Aim.five, detail = Strings.Aim.fiveDetail },
}

local function savedSet(list: { string }?): { [string]: boolean }
	local set: { [string]: boolean } = {}
	if typeof(list) ~= "table" then
		return set
	end
	for _, id in list do
		if typeof(id) == "string" then
			set[id] = true
		end
	end
	return set
end

function Progression.afternoonMax(schedule: { number }, outputByHour: { number }): boolean
	local nameplate = Config.Plant.NameplateMW
	local cleared = outputByHour[18]
	if typeof(cleared) ~= "number" or cleared < 0 then
		return false
	end
	for hour = 13, 18 do
		local offered = schedule[hour] or 0
		if offered < nameplate - 0.5 then
			return false
		end
		local made = outputByHour[hour]
		if typeof(made) == "number" and made >= 0 and made < nameplate * 0.85 then
			return false
		end
	end
	return true
end

function Progression.offlineOvernight(schedule: { number }, profit: number, fullDay: boolean): boolean
	if not fullDay or profit <= 0 then
		return false
	end
	for hour = 1, 6 do
		if (schedule[hour] or 0) > 0.5 then
			return false
		end
	end
	return true
end

function Progression.view(list: { string }?, today: { [string]: boolean }): { AimView }
	local saved = savedSet(list)
	local views: { AimView } = {}
	local invited = false
	for _, aim in AIMS do
		local done = saved[aim.id] == true or today[aim.id] == true
		local mark = Strings.Aim.later
		if done then
			mark = Strings.Aim.done
		elseif not invited then
			mark = Strings.Aim.invite
			invited = true
		end
		table.insert(views, {
			id = aim.id,
			title = aim.title,
			detail = aim.detail,
			done = done,
			mark = mark,
		})
	end
	return views
end

function Progression.cardText(views: { AimView }): string
	local lines = { Strings.Aim.card }
	for _, aim in views do
		table.insert(lines, string.format("%s · %s", aim.title, aim.mark))
	end
	return table.concat(lines, "\n")
end

return Progression

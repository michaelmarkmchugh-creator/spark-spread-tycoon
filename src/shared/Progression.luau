--!strict
-- Aims for the first week of play.
-- Each one stays done. Nothing resets, nothing expires, and skipping a day
-- does not take a goal away. There is no streak and no timer.

local Config = require(script.Parent:WaitForChild("Config"))

local Progression = {}

export type AimView = {
	id: string,
	title: string,
	detail: string,
	done: boolean,
	mark: string,
}

local AIMS = {
	{
		id = "personal_best",
		title = "Personal best",
		detail = "Beat your best day. The record only goes up.",
	},
	{
		id = "no_outage",
		title = "Clean day",
		detail = "Finish a day with no trip.",
	},
	{
		id = "afternoon_max",
		title = "Afternoon peak at Max",
		detail = "Hold Max through hours 13 to 18.",
	},
	{
		id = "offline_overnight",
		title = "Offline overnight",
		detail = "Take hours 1 to 6 Off and still finish in the green.",
	},
	{
		id = "accurate",
		title = "Close to the offer",
		detail = "Deliver at least 95% of the megawatts you offered.",
	},
	{
		id = "five_days",
		title = "Five shifts",
		detail = "Finish five market days, on whatever days you play.",
	},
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
		local mark = "Later"
		if done then
			mark = "Done"
		elseif not invited then
			mark = "When you want"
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
	local lines = { "Goals  Optional. No penalty for skipping." }
	for _, aim in views do
		table.insert(lines, string.format("%s · %s", aim.title, aim.mark))
	end
	return table.concat(lines, "\n")
end

return Progression

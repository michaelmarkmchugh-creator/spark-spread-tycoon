--!strict
-- A scripted trip used only by tutorial step 5.
-- Resolving it never changes profit, goals, stats, or Clean day.

local TutorialPractice = {}

export type Result = {
	profitDelta: number,
	goalsChanged: boolean,
	cleanDayChanged: boolean,
	statsChanged: boolean,
	explanation: string,
	action: string,
}

function TutorialPractice.card(): { title: string, subline: string, choices: { { id: string, label: string } } }
	return {
		title = "ALARM · PRACTICE TRIP",
		subline = "Training only. No cost, no effect on goals or profit.",
		choices = {
			{ id = "HotRestart", label = "Hot restart" },
			{ id = "InvestigateFirst", label = "Investigate first" },
			{ id = "BypassTrip", label = "Bypass trip in DCS" },
		},
	}
end

function TutorialPractice.resolve(choice: string): Result
	local meaning = {
		HotRestart = "In a real trip, hot restart is online in about 2 hours and can trip again.",
		InvestigateFirst = "In a real trip, investigating stays offline longer, then starts clean.",
		BypassTrip = "In a real trip, bypass is the risky call and can wreck the day.",
	}
	local line = meaning[choice] or meaning.HotRestart
	return {
		profitDelta = 0,
		goalsChanged = false,
		cleanDayChanged = false,
		statsChanged = false,
		explanation = line .. " Practice only: profit and goals stay the same.",
		action = "alarmChoice",
	}
end

return TutorialPractice

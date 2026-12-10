--!strict
-- Today's goal chips. Lifetime achievements do not mark today on track.

local GoalChips = {}

function GoalChips.mark(
	goalId: string,
	state: {
		phase: string,
		hour: number,
		profit: number,
		best: number,
		produced: boolean,
		tripped: boolean,
		savedDone: boolean,
		savedMark: string,
	}
): string
	if goalId == "personal_best" or goalId == "no_outage" then
		if not state.produced then
			return "NOT YET"
		end
		if goalId == "no_outage" then
			if state.tripped then
				return "BEHIND"
			end
			if state.phase == "Summary" then
				return "ON TRACK"
			end
			return "NOT YET"
		end
		local pace = if state.best > 0 then state.best * (state.hour / 24) else 0
		if state.profit < 0 or (state.best > 0 and state.profit + 0.5 < pace) then
			return "BEHIND"
		end
		if state.best > 0 and state.profit + 0.5 < state.best then
			return "AT RISK"
		end
		return "ON TRACK"
	end
	if state.savedDone or state.savedMark == "Done" then
		return "ON TRACK"
	end
	if state.savedMark == "When you want" then
		return "AT RISK"
	end
	return "NOT YET"
end

return GoalChips

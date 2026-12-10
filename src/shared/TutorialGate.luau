--!strict
-- Six action-gated steps. A step moves only when its action happens.
-- Skip from any step ends the tutorial.

local TutorialGate = {}

function TutorialGate.advance(step: number, action: string, reviewed: number): number
	if action == "skip" or (step == 6 and action == "finish") then
		return 0
	end
	if step == 1 and action == "openBidding" then
		return 2
	end
	if step == 2 and action == "review" and reviewed >= 4 then
		return 3
	end
	if step == 3 and action == "runPlan" then
		return 4
	end
	if step == 4 and action == "hourCleared" then
		return 5
	end
	if step == 5 and action == "alarmChoice" then
		return 6
	end
	return step
end

return TutorialGate

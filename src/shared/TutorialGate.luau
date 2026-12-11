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
	if step == 2 and action == "looksGood" then
		return 3
	end
	if step == 2 and action == "runPlan" then
		return 4
	end
	if step == 2 and action == "review" and reviewed >= 4 then
		return 3
	end
	if step == 3 and action == "runPlan" then
		return 4
	end
	if step == 4 and (action == "hourCleared" or action == "next") then
		return 5
	end
	if step == 5 and action == "alarmChoice" then
		return 6
	end
	return step
end

-- An action the player can take on this step. None of these wait on a random alarm.
function TutorialGate.completes(step: number): string
	if step == 1 then
		return "openBidding"
	end
	if step == 2 then
		return "looksGood"
	end
	if step == 3 then
		return "runPlan"
	end
	if step == 4 then
		return "next"
	end
	if step == 5 then
		return "alarmChoice"
	end
	if step == 6 then
		return "finish"
	end
	return "skip"
end

function TutorialGate.target(step: number): string
	if step == 1 then
		return "bidding"
	end
	if step == 2 then
		return "looksGood"
	end
	if step == 3 then
		return "runPlan"
	end
	if step == 4 then
		return "profit"
	end
	if step == 5 then
		return "practiceCard"
	end
	if step == 6 then
		return "summary"
	end
	return "profit"
end

return TutorialGate

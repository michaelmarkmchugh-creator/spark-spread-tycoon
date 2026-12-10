--!strict
-- One event when an empty bid from day 4 on takes the auto plan.
-- The client logs it the same way as TutorialFunnel: a name, a dollar value,
-- and the day index in a custom field. A bad payload is dropped.

local AutoPlanAnalytics = {}

export type Event = {
	name: string,
	value: number,
	dayIndex: number,
}

function AutoPlanAnalytics.event(dayIndex: number, gap: number): Event?
	if typeof(dayIndex) ~= "number" or dayIndex ~= dayIndex or dayIndex < 4 then
		return nil
	end
	if typeof(gap) ~= "number" or gap ~= gap or gap < 0 then
		return nil
	end
	return {
		name = "AutoPlan",
		value = math.floor(gap + 0.5),
		dayIndex = math.floor(dayIndex),
	}
end

return AutoPlanAnalytics

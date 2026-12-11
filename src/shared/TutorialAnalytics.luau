--!strict
-- Names for the tutorial funnel. The client logs these with AnalyticsService.
-- A bad step is dropped so a stray remote cannot invent events.

local TutorialAnalytics = {}

export type FunnelEvent = {
	name: string,
	value: number,
	action: string,
}

function TutorialAnalytics.event(action: string, step: number): FunnelEvent?
	if action ~= "step" and action ~= "skip" and action ~= "finish" then
		return nil
	end
	if typeof(step) ~= "number" or step ~= step or step < 1 or step > 6 then
		return nil
	end
	return {
		name = "TutorialFunnel",
		value = math.floor(step),
		action = action,
	}
end

return TutorialAnalytics

--!strict
-- When the full HMI covers the yard. A snapshot must not open it again.
-- Day-ahead starts it open. Run this plan closes it. The day-ahead window
-- ending closes it even if nobody clicked. Hour ticks, alarms, and real-time
-- updates leave it where the player put it.

local HudPolicy = {}

export type State = {
	phase: string,
	panelOpen: boolean,
	summaryDismissed: boolean,
}

export type Event = {
	kind: string,
	phase: string?,
}

function HudPolicy.initial(): State
	return {
		phase = "",
		panelOpen = false,
		summaryDismissed = false,
	}
end

function HudPolicy.reduce(state: State, event: Event): State
	if event.kind == "runPlan" or event.kind == "close" then
		return {
			phase = state.phase,
			panelOpen = false,
			summaryDismissed = state.summaryDismissed,
		}
	end
	if event.kind == "toggle" then
		if state.phase == "Summary" and not state.summaryDismissed then
			return {
				phase = state.phase,
				panelOpen = false,
				summaryDismissed = true,
			}
		end
		return {
			phase = state.phase,
			panelOpen = not state.panelOpen,
			summaryDismissed = state.summaryDismissed,
		}
	end
	if event.kind == "dismissSummary" then
		return {
			phase = state.phase,
			panelOpen = state.panelOpen,
			summaryDismissed = true,
		}
	end
	if event.kind == "alarm" then
		return {
			phase = state.phase,
			panelOpen = state.panelOpen,
			summaryDismissed = state.summaryDismissed,
		}
	end
	if event.kind ~= "phase" then
		return state
	end
	local nextPhase = if typeof(event.phase) == "string" then event.phase else state.phase
	local panel = state.panelOpen
	local summaryDismissed = state.summaryDismissed
	if nextPhase ~= state.phase then
		if nextPhase == "DayAhead" or nextPhase == "Boot" then
			panel = true
			summaryDismissed = false
		elseif state.phase == "DayAhead" or state.phase == "Boot" then
			panel = false
		end
		if nextPhase == "Summary" then
			panel = false
			summaryDismissed = false
		end
	end
	return {
		phase = nextPhase,
		panelOpen = panel,
		summaryDismissed = summaryDismissed,
	}
end

-- The full plan panel is the only layer that covers the yard.
function HudPolicy.blocksWorld(state: State): boolean
	return state.panelOpen
end

-- A choice or a Hide click takes the banner down. It does not come back on the next tick.
function HudPolicy.showAlarm(chose: boolean, minimized: boolean): boolean
	return not chose and not minimized
end

return HudPolicy

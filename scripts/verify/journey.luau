-- Player journey: the six tutorial steps, through the same clicks and remotes.

local fs = require("@lune/fs")
local serde = require("@lune/serde")

local Journey = {}

local function countCalls(session, name: string): number
	local count = 0
	for _, call in session.serverCalls do
		if call.name == name then
			count = count + 1
		end
	end
	return count
end

function Journey.tutorial(session): { ok: boolean, evidence: { [string]: any } }
	local evidence = {
		journey = "tutorial",
		steps = {},
		gotchas = {
			"The 3D yard does not build in this harness. YardDetail divides a Vector3, and the fake Vector3 is a table, so World.start warns and the map is empty. The HMI journey does not need the yard.",
		},
		unverified = {
			"Roblox rendering, UIScale, and whether a button is actually on screen",
			"Studio-only chat commands and the published TEST place",
			"DataStore writes succeeding against a live store (this run sees the real 'DataStores are off' warning)",
		},
	}
	local function step(name: string, ok: boolean, detail: any)
		table.insert(evidence.steps, { name = name, ok = ok, detail = detail })
		return ok
	end

	local before = session.latestState()
	local ready = before ~= nil and before.phase == "DayAhead" and before.tutorial == true
	step(
		"day-ahead snapshot before any click",
		ready,
		before and { phase = before.phase, tutorial = before.tutorial } or "no snapshot"
	)
	if not ready then
		evidence.ok = false
		return { ok = false, evidence = evidence }
	end

	local opened = session.click("Bidding") or session.click("BIDDING")
	step("open bidding", opened, "clicked the Bidding button")
	local accepted = session.click("Looks good")
	step("looks good without editing a level", accepted, "clicked Looks good")
	local profitBeforeRun = session.latestState()
	local ran = session.click("Run this plan")
	local scheduled = countCalls(session, "SetSchedule")
	step("run this plan fires SetSchedule", ran and scheduled >= 1, { clicked = ran, setSchedule = scheduled })

	session.pump(130)
	local mid = session.latestState()
	local hourOk = mid ~= nil and mid.phase == "RealTime" and (mid.hourIndex or 0) >= 1
	step("hour 1 clears through waitPhase", hourOk, mid and {
		phase = mid.phase,
		hourIndex = mid.hourIndex,
		statusKind = mid.statusKind,
		outputMW = mid.outputMW,
		profit = mid.profit,
	} or "no snapshot")
	evidence.market = mid

	local responsesBefore = countCalls(session, "ScenarioResponse")
	local profitAtPractice = mid and mid.profit or 0
	local practiced = session.click("Hot restart")
	local responsesAfter = countCalls(session, "ScenarioResponse")
	local afterPractice = session.latestState()
	local profitSame = afterPractice ~= nil and afterPractice.profit == profitAtPractice
	step("practice hot restart stays on the client", practiced and responsesAfter == responsesBefore and profitSame, {
		clicked = practiced,
		scenarioResponses = responsesAfter,
		profitBefore = profitAtPractice,
		profitAfter = afterPractice and afterPractice.profit,
	})

	local finished = session.click("Finish")
	local dismissed = countCalls(session, "DismissTutorial")
	local done = session.latestState()
	local coach = session.labelState("Step 6 of 6")
	step("finish dismisses the tutorial", finished and dismissed >= 1 and done ~= nil and done.tutorial == false, {
		clicked = finished,
		dismiss = dismissed,
		tutorial = done and done.tutorial,
		coach = coach,
	})

	evidence.serverCalls = {}
	local tally = {}
	for _, call in session.serverCalls do
		tally[call.name] = (tally[call.name] or 0) + 1
	end
	evidence.serverCalls = tally
	evidence.warnings = session.warnings
	evidence.profitBeforeRun = profitBeforeRun and profitBeforeRun.profit or nil

	local ok = true
	for _, item in evidence.steps do
		if item.ok ~= true then
			ok = false
		end
	end
	evidence.ok = ok
	if not fs.isDir("verify-evidence") then
		fs.writeDir("verify-evidence")
	end
	fs.writeFile("verify-evidence/tutorial-journey.json", serde.encode("json", evidence, true))
	return { ok = ok, evidence = evidence }
end

function Journey.starting(session): { ok: boolean, evidence: { [string]: any } }
	local before = session.latestState()
	local evidence = {
		journey = "starting",
		ok = false,
		gotchas = {},
	}
	if before == nil or before.phase ~= "DayAhead" then
		table.insert(
			evidence.gotchas,
			"Starting needs a fresh day-ahead session. Launch again; do not reuse a session that already cleared an hour."
		)
		if not fs.isDir("verify-evidence") then
			fs.writeDir("verify-evidence")
		end
		fs.writeFile("verify-evidence/starting-journey.json", serde.encode("json", evidence, true))
		return { ok = false, evidence = evidence }
	end
	local opened = session.click("Bidding") or session.click("BIDDING")
	local picked = session.click("Max")
	local ran = session.click("Run this plan")
	session.pump(130)
	local mid = session.latestState()
	local offer = mid and mid.schedule and mid.schedule[1] or 0
	local ok = opened
		and picked
		and ran
		and mid ~= nil
		and mid.phase == "RealTime"
		and mid.statusKind == "starting"
		and offer > 0
	evidence.ok = ok
	evidence.detail = {
		opened = opened,
		pickedMax = picked,
		ran = ran,
		phase = mid and mid.phase,
		hourIndex = mid and mid.hourIndex,
		statusKind = mid and mid.statusKind,
		outputMW = mid and mid.outputMW,
		hour1Offer = offer,
		statusLine = mid and mid.statusLine,
	}
	if not ok then
		table.insert(
			evidence.gotchas,
			"Hour 1 did not come up STARTING. The first Max button is Overnight; if that pill is not the one that was clicked, this journey fails closed."
		)
	end
	fs.writeFile("verify-evidence/starting-journey.json", serde.encode("json", evidence, true))
	return { ok = ok, evidence = evidence }
end

return Journey
